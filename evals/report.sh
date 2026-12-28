#!/usr/bin/env bash
# report.sh - Summarize a set of runs.
#
# Usage: evals/report.sh <run-name>
#
# Reads every <agent>__<scenario>/ under $PORTAIL_EVAL_ROOT/<run-name>/ and
# writes, next to them:
#   summary.json   one object per run: meta + checks + token usage
#   summary.md     the same as a table
#   gallery.html   every run's desktop and mobile screenshot on one page
#   <cell>/transcript.txt   the agent's event stream as readable text
#
# Judge scores (evals/criteria.md, scored from the screenshots by someone
# other than the agent that made them) are read from <cell>/judge.json when
# present: {"score": 0-14, "notes": "..."}.

set -euo pipefail
EVAL_ROOT="${PORTAIL_EVAL_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/portail-evals}"
RUN="$EVAL_ROOT/${1:?usage: report.sh <run-name>}"
[[ -d "$RUN" ]] || { echo "No such run: $RUN" >&2; exit 1; }

usage() {  # tokens + turns from either harness's event stream
    local t="$1/transcript.jsonl"
    if jq -e -s 'any(.[]; .type=="result")' "$t" >/dev/null 2>&1; then
        jq -c -s 'map(select(.type=="result")) | last | {
            turns: .num_turns, cost_usd: .total_cost_usd,
            input_tokens: ((.usage.input_tokens // 0) + (.usage.cache_read_input_tokens // 0) + (.usage.cache_creation_input_tokens // 0)),
            output_tokens: .usage.output_tokens, finished: (.subtype == "success") }' "$t"
    else
        jq -c -s '[.[] | select(.type=="step_finish")] | {
            turns: length, cost_usd: null,
            input_tokens: (map((.part.tokens.input // 0) + (.part.tokens.cache.read // 0)) | add // 0),
            output_tokens: (map((.part.tokens.output // 0) + (.part.tokens.reasoning // 0)) | add // 0),
            finished: ((last.part.reason // "") == "stop") }' "$t" 2>/dev/null || echo '{}'
    fi
}

readable() {  # event stream -> plain text transcript
    local t="$1/transcript.jsonl"
    jq -r '
      def clip(n): tostring | if length > n then .[0:n] + " …[" + (length-n|tostring) + " more chars]" else . end;
      if .type == "assistant" then
        (.message.content[]? |
          if .type == "text" then "\n● " + .text
          elif .type == "tool_use" then "\n  ⎿ " + .name + " " + (.input | tojson | clip(600))
          else empty end)
      elif .type == "user" then
        (.message.content | if type == "array" then .[] else empty end |
          select(.type == "tool_result") |
          "     → " + ((.content | if type == "array" then (map(.text? // "[image]") | join(" ")) else (. // "") end) | clip(800)))
      elif .type == "result" then "\n━━ finished: " + (.subtype // "") + ", " + ((.num_turns // 0)|tostring) + " turns"
      elif .type == "text" then "\n● " + .part.text
      elif .type == "tool_use" then
        "\n  ⎿ " + .part.tool + " " + (.part.state.input | tojson | clip(600)) +
        "\n     → " + ((.part.state.output // .part.state.error // "") | clip(800))
      else empty end' "$t" > "$1/transcript.txt" 2>/dev/null || true
}

ROWS=()
for cell in "$RUN"/*__*/; do
    cell="${cell%/}"
    [[ -f "$cell/meta.json" && -f "$cell/result.json" ]] || continue
    readable "$cell"
    judge='null'; [[ -f "$cell/judge.json" ]] && judge="$(cat "$cell/judge.json")"
    ROWS+=("$(jq -c -n --slurpfile m "$cell/meta.json" --slurpfile r "$cell/result.json" \
        --argjson u "$(usage "$cell")" --argjson j "$judge" --arg dir "$(basename "$cell")" \
        '{dir:$dir} + $m[0] + {checks:$r[0], usage:$u, judge:$j}')")
done
printf '%s\n' "${ROWS[@]}" | jq -s 'sort_by(.scenario, .agent)' > "$RUN/summary.json"

{
echo "| Scenario | Agent | Time | Turns | Tokens in/out | Services | One file | Broken assets | Breakpoints | Served | Console errs | Self-score | Judge |"
echo "|---|---|---|---|---|---|---|---|---|---|---|---|---|"
jq -r '.[] | [
    .scenario, .agent,
    (if .timed_out then "TIMEOUT" else "\(.seconds/60|floor)m\(.seconds%60)s" end),
    (.usage.turns // "-"),
    "\(((.usage.input_tokens // 0)/1000)|round)k / \(((.usage.output_tokens // 0)/1000)|round)k",
    (if .checks.index_exists then "\(.checks.services.names_found)/\(.checks.services.expected)" +
        (if .checks.discovery then " (found \(.checks.discovery.found)/\(.checks.discovery.expected))" else "" end)
     else "NO OUTPUT" end),
    (if (.checks.single_file.stray_files + .checks.single_file.local_refs) == 0 then "yes" else "NO" end),
    "\(.checks.remote_assets.broken)/\(.checks.remote_assets.total)",
    .checks.html.distinct_breakpoints,
    (if .checks.workflow.container_serving_output then "yes" else "NO" end),
    (.checks.html.console_errors // "-"),
    (.checks.workflow.self_eval_of_14 // "-"),
    (.judge.score // "-")
  ] | "| " + (map(tostring) | join(" | ")) + " |"' "$RUN/summary.json"
} > "$RUN/summary.md"

{
cat <<'EOF'
<!doctype html><meta charset="utf-8"><title>portail eval gallery</title>
<style>
 body{font:14px system-ui;background:#16181d;color:#e8e8e8;margin:24px}
 h2{margin:36px 0 10px;border-bottom:1px solid #333;padding-bottom:6px}
 .row{display:flex;gap:16px;flex-wrap:wrap}
 figure{margin:0;background:#1e2128;border:1px solid #333;border-radius:8px;padding:10px}
 figcaption{margin-bottom:8px}
 figcaption b{color:#C8FF3E}
 img{display:block;border-radius:4px}
 .d{width:520px}.m{height:366px}
 .pair{display:flex;gap:8px;align-items:flex-start}
 small{color:#999}
</style><h1>portail eval gallery</h1>
EOF
jq -r 'group_by(.scenario)[] | "<h2>" + .[0].scenario + "</h2><div class=row>" +
   (map("<figure><figcaption><b>" + .agent + "</b> <small>" + .model + " · " + (.seconds|tostring) + "s" +
        (if .judge then " · judge " + (.judge.score|tostring) + "/14" else "" end) +
        "</small></figcaption><div class=pair><a href=\"" + .dir + "/shots/full.png\"><img class=d src=\"" + .dir +
        "/shots/desktop.png\"></a><img class=m src=\"" + .dir + "/shots/mobile.png\"></div></figure>") | join("")) +
   "</div>"' "$RUN/summary.json"
} > "$RUN/gallery.html"

cat "$RUN/summary.md"
echo
echo "gallery: $RUN/gallery.html"
