#!/usr/bin/env bash
# site.sh - Publish one run's results into the project site.
#
# Usage: evals/site.sh <run-name> <site-dir>
#
# The site lives on the gh-pages branch, checked out somewhere outside this
# tree (git worktree add ../portail-site gh-pages). This writes
# <site-dir>/results/: one page with every run's screenshot, judge score and
# cost, and each generated dashboard as a live page beside it.
#
# Transcripts are not published. The dashboards and this page are scanned
# for the home directory, user name, machine name and the local model
# endpoint before anything is written; a hit stops the build.

set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
EVAL_ROOT="${PORTAIL_EVAL_ROOT:-${XDG_CACHE_HOME:-$HOME/.cache}/portail-evals}"
RUN="$EVAL_ROOT/${1:?usage: site.sh <run-name> <site-dir>}"
SITE="${2:?usage: site.sh <run-name> <site-dir>}"
[[ -f "$RUN/summary.json" ]] || { echo "No summary.json in $RUN -- run evals/report.sh first" >&2; exit 1; }
[[ -d "$SITE" ]] || { echo "No such directory: $SITE" >&2; exit 1; }

# --- Leak scan -------------------------------------------------------------
PATTERNS=("$HOME" "$(id -un)" "$(hostname)")
if [[ -f "$REPO/evals/local.env" ]]; then
    host=$(sed -n 's#^PORTAIL_EVAL_OPENAI_BASEURL=[a-z]*://\([^:/]*\).*#\1#p' "$REPO/evals/local.env" | tail -1)
    [[ -n "$host" ]] && PATTERNS+=("$host" "${host#*.}")
fi
leaks=0
for cell in "$RUN"/*__*/; do
    f="$cell/ws/dist/index.html"; [[ -f "$f" ]] || continue
    for p in "${PATTERNS[@]}"; do
        [[ ${#p} -ge 4 ]] || continue
        if grep -qiF -- "$p" "$f"; then echo "LEAK: '$p' in $f" >&2; leaks=1; fi
    done
done
if jq -r '.[].judge.notes // empty' "$RUN/summary.json" | grep -qiF -f <(printf '%s\n' "${PATTERNS[@]}" | awk 'length>=4'); then
    echo "LEAK: a judge note names something private" >&2; leaks=1
fi
[[ $leaks -eq 0 ]] || { echo "Refusing to build. Fix the above first." >&2; exit 1; }

# --- Copy dashboards and screenshots ---------------------------------------
OUT="$SITE/results"
rm -rf "$OUT"; mkdir -p "$OUT"
for cell in "$RUN"/*__*/; do
    name=$(basename "$cell")
    [[ -f "$cell/ws/dist/index.html" && -f "$cell/shots/desktop.png" ]] || continue
    mkdir -p "$OUT/$name"
    cp "$cell/ws/dist/index.html" "$OUT/$name/index.html"
    cp "$cell/shots/desktop.png" "$cell/shots/mobile.png" "$OUT/$name/"
done

# --- Scenario prompts --------------------------------------------------------
PROMPTS=$(for d in "$REPO"/evals/scenarios/*/; do
    jq -n --arg s "$(basename "$d")" --arg p "$(cat "$d/prompt.txt" 2>/dev/null)" '{($s): $p}'
done | jq -s add)

SPEC=$(jq -r '[.[].spec] | unique | join(", ")' "$RUN/summary.json")
DATE=$(date -u +%Y-%m-%d)

# --- The page ---------------------------------------------------------------
{
cat <<'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>portail: one page, many agents</title>
<meta name="description" content="The same instructions handed to different AI agents, and the dashboard each one built.">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Crect width='16' height='16' rx='3' fill='%23C8FF3E'/%3E%3C/svg%3E">
<style>
:root { --bg:#0f100c; --panel:#17180f; --line:#2b2d1f; --ink:#ecebdf; --dim:#a3a28f; --acc:#C8FF3E; }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--ink); font:16px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif; }
a { color:var(--acc); }
.wrap { max-width:1500px; margin:0 auto; padding:40px 24px 80px; }
h1,h2 { font-family:"Iowan Old Style",Palatino,"Palatino Linotype",Georgia,serif; font-weight:500; letter-spacing:-.01em; }
h1 { font-size:2.4rem; margin:.2em 0 .3em; }
h2 { font-size:1.5rem; margin:56px 0 4px; }
.back { font-size:.9rem; }
.lede { max-width:68ch; color:var(--dim); }
.lede strong { color:var(--ink); font-weight:600; }
.prompt { margin:8px 0 18px; padding:10px 14px; border-left:2px solid var(--acc); background:var(--panel); max-width:90ch;
          font:0.86rem/1.5 ui-monospace,SFMono-Regular,Menlo,Consolas,monospace; color:var(--ink); white-space:pre-wrap; }
.row { display:grid; grid-template-columns:repeat(auto-fill,minmax(250px,1fr)); gap:16px; }
.cell { background:var(--panel); border:1px solid var(--line); border-radius:8px; overflow:hidden; display:flex; flex-direction:column; }
.cell a.shot { display:block; border-bottom:1px solid var(--line); }
.cell img { display:block; width:100%; height:auto; }
.meta { padding:10px 12px 12px; font-size:.84rem; }
.who { display:flex; justify-content:space-between; align-items:baseline; gap:8px; }
.who b { font-size:.98rem; }
.score { font:600 .95rem ui-monospace,Menlo,Consolas,monospace; color:var(--acc); white-space:nowrap; }
.score.mid { color:#ffd166; } .score.low { color:#ff7a6b; }
.model, .nums { color:var(--dim); font:.76rem ui-monospace,Menlo,Consolas,monospace; }
.note { margin:6px 0 0; color:var(--ink); }
.flag { color:#ff7a6b; }
table { border-collapse:collapse; margin:18px 0 0; font-size:.92rem; }
th,td { padding:6px 14px 6px 0; text-align:left; border-bottom:1px solid var(--line); }
td.n { font-family:ui-monospace,Menlo,Consolas,monospace; }
th { color:var(--dim); font-weight:500; }
footer { margin-top:64px; color:var(--dim); font-size:.86rem; max-width:80ch; }
</style>
</head>
<body><div class="wrap">
<p class="back"><a href="../">&larr; portail</a></p>
<h1>One page, many agents</h1>
<p class="lede">portail is a page of instructions, not a program. This is what happened when the same page was handed to
different AI agents, each starting from a <strong>fresh clone with no earlier dashboard to copy</strong>.
Click a screenshot to open the dashboard that agent built. Scores are out of 14, given from the screenshots
by a judge, not by the agent that did the work.</p>
EOF

jq -r --argjson prompts "$PROMPTS" '
def esc: tostring | gsub("&";"&amp;") | gsub("<";"&lt;") | gsub(">";"&gt;") | gsub("\"";"&quot;");
def dur: "\(. / 60 | floor)m\(. % 60)s";
def k: if . == null then "?" elif . >= 1000000 then "\(. / 100000 | floor / 10)M" else "\(. / 1000 | floor)k" end;
def cls: if . == null then "" elif . >= 13 then "" elif . >= 11 then " mid" else " low" end;
def order: {"fable":0,"opus":1,"qwen4":2,"glimmer":3,"flash-next":4}[.] // 9;

# Score table
"<h2>Scores</h2><table><tr><th>Scenario</th>" +
  ([.[].agent] | unique | sort_by(order) | map("<th>\(esc)</th>") | join("")) + "</tr>" +
  (group_by(.scenario) | map(
     "<tr><td><a href=\"#\(.[0].scenario)\">\(.[0].scenario)</a></td>" +
     (sort_by(.agent | order) | map("<td class=\"n\">\(.judge.score // "-")</td>") | join("")) + "</tr>") | join("")) +
  "</table>",

# One section per scenario
(group_by(.scenario)[] |
  "<h2 id=\"\(.[0].scenario)\">\(.[0].scenario | esc)</h2>",
  "<div class=\"prompt\">\(($prompts[.[0].scenario] // "") | esc)</div>",
  "<div class=\"row\">",
  (sort_by(.agent | order)[] |
    "<div class=\"cell\"><a class=\"shot\" href=\"\(.dir)/\"><img loading=\"lazy\" src=\"\(.dir)/desktop.png\" alt=\"\(.agent | esc) dashboard for the \(.scenario | esc) scenario\"></a>" +
    "<div class=\"meta\"><div class=\"who\"><b>\(.agent | esc)</b><span class=\"score\(.judge.score | cls)\">\(.judge.score // "-")/14</span></div>" +
    "<div class=\"model\">\(.model | esc)</div>" +
    "<div class=\"nums\">\(.seconds | dur) &middot; \(.usage.turns // "?") turns &middot; \(.usage.input_tokens | k) in / \(.usage.output_tokens | k) out" +
      (if .checks.discovery then " &middot; found \(.checks.discovery.found)/\(.checks.discovery.expected)" else "" end) +
      " &middot; self-score \(.checks.workflow.self_eval_of_14 // "none")</div>" +
    (if .checks.isolation.clean == false then "<div class=\"nums flag\">touched something outside its clone</div>" else "" end) +
    "<p class=\"note\">\(.judge.notes // "" | esc)</p>" +
    "<div class=\"nums\"><a href=\"\(.dir)/mobile.png\">mobile</a></div></div></div>"),
  "</div>")
' "$RUN/summary.json"

cat <<EOF
<footer>
<p>Run of $DATE against spec <code>$SPEC</code>. Each agent ran headless in its own clone, on its own port,
with full shell access and no human in the loop. The harness is in <code>evals/</code> in the repository;
<code>evals/README.md</code> says how to run it against your own agent.</p>
</footer>
</div></body></html>
EOF
} > "$OUT/index.html"

echo "wrote $OUT/index.html ($(find "$OUT" -mindepth 1 -maxdepth 1 -type d | wc -l) dashboards)"
