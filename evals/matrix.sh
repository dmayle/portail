#!/usr/bin/env bash
# matrix.sh - Run many agents against many scenarios.
#
# Usage: evals/matrix.sh <run-name> [agents] [scenarios]
#   agents, scenarios: comma-separated ids; default is all of them.
#
# Hosted agents (harness "claude") each get their own lane and run in
# parallel. Local agents (harness "opencode") share one lane and run one
# after another: they usually share one GPU, and swapping models mid-run
# would only measure the swap. Cells that already exist are skipped, so a
# stopped matrix can be resumed by running the same command again.

set -uo pipefail
cd "$(dirname "$0")/.."
RUN="${1:?usage: matrix.sh <run-name> [agents] [scenarios]}"
EVAL_ROOT="${PORTAIL_EVAL_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/portail-evals}"

ALL_AGENTS=$(cat evals/agents.conf evals/agents.local.conf 2>/dev/null | grep -v '^\s*#' | grep -v '^\s*$' | cut -d'|' -f1 | paste -sd,)
ALL_SCEN=$(for d in evals/scenarios/*/; do [[ -f "$d/prompt.txt" ]] && basename "$d"; done | paste -sd,)
IFS=',' read -ra AGENTS <<< "${2:-$ALL_AGENTS}"
IFS=',' read -ra SCEN   <<< "${3:-$ALL_SCEN}"

harness_of() { cat evals/agents.conf evals/agents.local.conf 2>/dev/null | awk -F'|' -v id="$1" '$1==id{print $2}' | tail -1; }

lane() {  # run the given agents, one after another, over every scenario
    local a s
    for a in "$@"; do for s in "${SCEN[@]}"; do
        if [[ -e "$EVAL_ROOT/$RUN/${a}__${s}" ]]; then echo "skip (exists): $a x $s"; continue; fi
        evals/run.sh "$a" "$s" "$RUN" 2>&1 | grep -v '^checked:' || true
    done; done
}

LOCAL=(); PIDS=()
for a in "${AGENTS[@]}"; do
    if [[ "$(harness_of "$a")" == "opencode" ]]; then LOCAL+=("$a"); else lane "$a" & PIDS+=($!); sleep 3; fi
done
if [[ ${#LOCAL[@]} -gt 0 ]]; then lane "${LOCAL[@]}" & PIDS+=($!); fi
wait "${PIDS[@]}"

# The mock discovery stack is shared by every run that asked for it.
docker compose -p portail-mocks -f docker-compose.test.yml -f evals/mock-lab.yml down >/dev/null 2>&1 || true
evals/report.sh "$RUN"
