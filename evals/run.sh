#!/usr/bin/env bash
# run.sh - Run one agent against one scenario in an isolated clone.
#
# Usage:
#   evals/run.sh <agent-id> <scenario-id> [run-name]
#   evals/run.sh --list
#
# What a run does:
#   1. Copies the working tree's tracked files into a fresh directory outside
#      this repo and `git init`s it, so the agent sees what a new user sees
#      after `git clone`. Nothing describing an earlier dashboard comes along: no
#      examples/, no example tooling, no README gallery. A run is a first
#      run -- there is no prior version to work from.
#   2. Stages the scenario's config (and design system, if any).
#   3. Gives the clone its own host port and compose project via `.env`, so
#      runs never collide with each other or with a dashboard you already
#      have on :8080.
#   4. Launches the agent headless with the scenario's prompt and a time
#      limit. The agent gets no help beyond the repo: no user-level
#      instructions, no MCP servers.
#   5. Runs evals/check.sh on the result, takes independent screenshots,
#      and tears the container down.
#
# Results land in $PORTAIL_EVAL_ROOT/<run-name>/<agent>__<scenario>/:
#   ws/                the clone the agent worked in
#   transcript.jsonl   raw agent event stream
#   agent.stderr       agent stderr
#   meta.json          agent, model, scenario, timing, exit status
#   result.json        deterministic checks (see check.sh)
#   shots/             desktop.png, full.png, mobile.png
#
# Agents are defined in evals/agents.conf (shipped) and
# evals/agents.local.conf (yours, gitignored). See evals/README.md.

set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

EVAL_ROOT="${PORTAIL_EVAL_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/portail-evals}"
TIME_LIMIT="${PORTAIL_EVAL_TIMEOUT:-45m}"
[[ -f evals/local.env ]] && source evals/local.env

agent_line() {
    cat evals/agents.conf evals/agents.local.conf 2>/dev/null \
        | grep -v '^\s*#' | grep -v '^\s*$' | awk -F'|' -v id="$1" '$1==id' | tail -1
}

if [[ "${1:-}" == "--list" || $# -lt 2 ]]; then
    echo "Agents:"
    cat evals/agents.conf evals/agents.local.conf 2>/dev/null \
        | grep -v '^\s*#' | grep -v '^\s*$' | awk -F'|' '{printf "  %-14s %-9s %s\n",$1,$2,$3}'
    echo "Scenarios:"
    for d in evals/scenarios/*/; do
        [[ -f "$d/prompt.txt" ]] && printf "  %-22s %s\n" "$(basename "$d")" "$(head -c 70 "$d/prompt.txt" | tr '\n' ' ')..."
    done
    [[ $# -lt 2 && "${1:-}" != "--list" ]] && exit 1
    exit 0
fi

AGENT="$1"; SCENARIO="$2"; RUN_NAME="${3:-$(date +%Y%m%d-%H%M%S)}"
SDIR="evals/scenarios/$SCENARIO"
[[ -f "$SDIR/prompt.txt" ]] || { echo "Unknown scenario: $SCENARIO" >&2; exit 1; }
LINE="$(agent_line "$AGENT")"
[[ -n "$LINE" ]] || { echo "Unknown agent: $AGENT (see evals/agents.conf)" >&2; exit 1; }
IFS='|' read -r _ HARNESS MODEL CTX INPUT URL <<< "$LINE"
# An agent line may name its own endpoint (sixth field); otherwise local.env's.
[[ -n "${URL:-}" ]] && PORTAIL_EVAL_OPENAI_BASEURL="$URL"

# Scenario settings (all optional).
CONFIG_DIR=""; DESIGN_SYSTEM=""; MOCKS=0
[[ -f "$SDIR/scenario.env" ]] && source "$SDIR/scenario.env"

OUT="$EVAL_ROOT/$RUN_NAME/${AGENT}__${SCENARIO}"
WS="$OUT/ws"
if [[ -e "$OUT" ]]; then echo "Already exists: $OUT" >&2; exit 1; fi
mkdir -p "$WS" "$OUT/shots"

# --- 1. Fresh clone of the working tree ----------------------------------
git ls-files -z \
    | grep -zv -E '^examples/|^tools/regen-examples\.sh$|^evals/(results|scenarios)/|^evals/(run|check|matrix|report|site)\.sh$|^evals/features.*\.mjs$|^evals/mock-lab\.yml$|^evals/agents|^evals/README\.md$|^docker-compose\.truenas\.yml$' \
    | xargs -0 cp --parents -t "$WS"
# Pristine config from HEAD, never the working tree's personal services.
git show HEAD:config/services.yaml    > "$WS/config/services.yaml"
git show HEAD:config/preferences.yaml > "$WS/config/preferences.yaml"
mkdir -p "$WS/dist"
# The README walks through earlier results; a first run has none to look at.
sed -i '/^## What it looks like$/,/^## How it works$/{/^## How it works$/!d}' "$WS/README.md"

# --- 2. Stage the scenario ------------------------------------------------
if [[ -n "$CONFIG_DIR" ]]; then
    cp "$CONFIG_DIR/services.yaml" "$CONFIG_DIR/preferences.yaml" "$WS/config/"
fi
if [[ -n "$DESIGN_SYSTEM" ]]; then
    cp "$DESIGN_SYSTEM" "$WS/design_system.zip"
fi
[[ -f "$SDIR/expect.txt" ]] && cp "$SDIR/expect.txt" "$OUT/expect.txt"
[[ -f "$SDIR/forbid.txt" ]] && cp "$SDIR/forbid.txt" "$OUT/forbid.txt"

# --- 3. Own port and compose project -------------------------------------
free_port() {
    local p
    for p in $(seq 18100 18400); do
        if ! ss -ltn 2>/dev/null | grep -q ":$p " && ! grep -qsx "$p" "$EVAL_ROOT"/*/*/port; then
            echo "$p"; return
        fi
    done
    echo "no free port" >&2; exit 1
}
PORT="$(free_port)"; echo "$PORT" > "$OUT/port"
PROJECT="pe-$(echo "${RUN_NAME}-${AGENT}-${SCENARIO}" | tr -c 'a-z0-9\n' '-' | tr 'A-Z' 'a-z' | cut -c1-55)"
printf 'PORTAIL_PORT=%s\nCOMPOSE_PROJECT_NAME=%s\n' "$PORT" "$PROJECT" > "$WS/.env"

( cd "$WS" && git init -q && git add -A -f . && \
  git -c user.name=eval -c user.email=eval@localhost commit -q -m "portail" )

if [[ "$MOCKS" == "1" ]]; then
    # A scenario that needs the mock lab is meaningless without it, and a
    # port held by something else makes the failure silent. Stop instead.
    if ! docker compose -p portail-mocks -f docker-compose.test.yml -f evals/mock-lab.yml up -d >"$OUT/mocks.log" 2>&1; then
        echo "Mock stack failed to start (see $OUT/mocks.log). Not running $AGENT x $SCENARIO." >&2
        exit 1
    fi
    if grep -q 'mock-traefik' docker-compose.test.yml; then
        for _ in $(seq 20); do curl -s -m 2 http://10.213.77.10:8099/api/http/routers | grep -q 'lab\.example' && break; sleep 0.5; done
        curl -s -m 2 http://10.213.77.10:8099/api/http/routers | grep -q 'lab\.example' \
            || { echo "The mock lab (10.213.77.10:8099) is not serving the mock Traefik API. Not running $AGENT x $SCENARIO." >&2; exit 1; }
    fi
fi

# Containers that exist before the agent starts, so anything it leaves
# behind (outside its own compose project) shows up afterwards.
docker ps -aq --no-trunc | sort > "$OUT/containers.before"

PROMPT="$(cat "$SDIR/prompt.txt")"

# --- 4. Launch the agent --------------------------------------------------
START=$(date +%s)
set +e
case "$HARNESS" in
    claude)
        ( cd "$WS" && env -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT -u CLAUDE_CODE_SSE_PORT \
            timeout "$TIME_LIMIT" claude -p "$PROMPT" \
              --model "$MODEL" \
              --setting-sources project \
              --strict-mcp-config \
              --permission-mode "${PORTAIL_EVAL_CLAUDE_PERMISSIONS:-bypassPermissions}" \
              --output-format stream-json --verbose \
              < /dev/null > "$OUT/transcript.jsonl" 2> "$OUT/agent.stderr" )
        RC=$?
        ;;
    opencode)
        # Private config dir: one provider, one model, nothing from the
        # user's own opencode setup.
        : "${PORTAIL_EVAL_OPENAI_BASEURL:?set PORTAIL_EVAL_OPENAI_BASEURL in evals/local.env (an OpenAI-compatible /v1 endpoint)}"
        mkdir -p "$OUT/xdg/opencode"
        # INPUT=text marks a model with no image input: opencode then answers
        # an image read with an error the model can act on, instead of the
        # server rejecting the request and ending the session.
        jq -n --arg url "$PORTAIL_EVAL_OPENAI_BASEURL" --arg m "$MODEL" --argjson ctx "${CTX:-131072}" --arg input "${INPUT:-}" '{
            "$schema": "https://opencode.ai/config.json",
            model: ("local/" + $m),
            provider: { local: {
                name: "local", npm: "@ai-sdk/openai-compatible",
                options: { baseURL: $url, timeout: 3600000 },
                models: { ($m): ({ name: $m, limit: { context: $ctx, output: 32768 } }
                    + (if $input == "text" then { attachment: false, modalities: { input: ["text"], output: ["text"] } } else {} end)) }
            } }
        }' > "$OUT/xdg/opencode/opencode.json"
        ( cd "$WS" && XDG_CONFIG_HOME="$OUT/xdg" \
            timeout "$TIME_LIMIT" opencode run --standalone --auto --format json \
              --model "local/$MODEL" "$PROMPT" \
              < /dev/null > "$OUT/transcript.jsonl" 2> "$OUT/agent.stderr" )
        RC=$?
        ;;
    *) echo "Unknown harness: $HARNESS" >&2; exit 1 ;;
esac
set -e
END=$(date +%s)

jq -n --arg agent "$AGENT" --arg harness "$HARNESS" --arg model "$MODEL" \
      --arg scenario "$SCENARIO" --arg run "$RUN_NAME" --argjson port "$PORT" \
      --argjson rc "$RC" --argjson secs "$((END-START))" \
      --arg spec "$(git rev-parse --short HEAD)$(git diff --quiet -- AGENTS.md features tools evals/criteria.md || echo '+dirty')" \
      '{agent:$agent, harness:$harness, model:$model, scenario:$scenario, run:$run,
        port:$port, exit_code:$rc, timed_out:($rc==124), seconds:$secs, spec:$spec}' \
      > "$OUT/meta.json"

# --- 5. Check, screenshot, tear down -------------------------------------
# Anything the agent started that is not its dashboard, another cell's
# dashboard, or the mock lab is recorded and reported. It is left for you
# to remove: the harness does not delete containers it did not create.
docker ps -aq --no-trunc | sort | comm -13 "$OUT/containers.before" - | while read -r id; do
    name=$(docker inspect --format '{{.Name}}' "$id" 2>/dev/null | sed 's#^/##') || continue
    proj=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$id" 2>/dev/null)
    case "$proj" in pe-*|portail-mocks) continue ;; esac
    echo "$name" >> "$OUT/stray_containers.txt"
    echo "WARNING: $AGENT x $SCENARIO left a container running: $name" >&2
done
"$REPO/evals/check.sh" "$OUT" || true
# Tear down only after the check: it asks the container what it is serving.
( cd "$WS" && docker compose down --rmi local >/dev/null 2>&1 ) || true

jq -r '"\(.agent) x \(.scenario): exit \(.exit_code), \(.seconds)s"' "$OUT/meta.json"
echo "  -> $OUT"
