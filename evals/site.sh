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
<meta name="theme-color" content="#0F1014">
<link rel="icon" type="image/svg+xml" href="../favicon.svg">
<link rel="alternate icon" type="image/png" href="../favicon.png">
<link rel="stylesheet" href="../fonts/fonts.css">
<style>
:root {
  --bg-base:#0F1014; --bg-elev-1:#16171D; --bg-elev-2:#1D1F26; --bg-elev-3:#262931;
  --fg-1:#FAF8F3; --fg-2:#C2C6CE; --fg-3:#9499A5; --fg-4:#6C7180; --fg-inverse:#0F1014;
  --line-1:rgba(228,230,235,.08); --line-2:rgba(228,230,235,.14); --line-3:rgba(228,230,235,.24);
  --accent:#C8FF3E; --accent-hover:#D9FF6E; --accent-soft:rgba(200,255,62,.12);
  --warn:#FF9B3D; --danger:#FF2E88;
  --glow-acid:0 0 0 1px rgba(200,255,62,.40),0 0 24px -4px rgba(200,255,62,.55);
  --font-display:'Instrument Serif','Times New Roman',serif;
  --font-sans:'Geist',system-ui,-apple-system,'Segoe UI',sans-serif;
  --font-mono:'Geist Mono','JetBrains Mono',Menlo,monospace;
  --ease-out:cubic-bezier(.2,.8,.2,1);
  color-scheme:dark;
}
* { box-sizing:border-box; }
html { scroll-behavior:smooth; }
body { margin:0; background:var(--bg-base); color:var(--fg-2); font:400 15px/1.55 var(--font-sans); -webkit-font-smoothing:antialiased; }
body::before { content:""; position:fixed; inset:0; pointer-events:none; z-index:1; opacity:.025; mix-blend-mode:overlay;
  background-image:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='160' height='160'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='0.9' numOctaves='2' stitchTiles='stitch'/></filter><rect width='100%' height='100%' filter='url(%23n)'/></svg>"); }
a { color:var(--accent); text-underline-offset:3px; text-decoration-thickness:1px; }
:where(a,button):focus-visible { outline:2px solid var(--accent); outline-offset:3px; border-radius:4px; }
code, pre, .mono { font-family:var(--font-mono); }
code { font-size:.9em; color:var(--fg-1); }
.logo { font:700 22px/1 'JetBrains Mono',var(--font-mono); letter-spacing:-.04em; color:var(--fg-1); text-decoration:none; display:inline-flex; align-items:baseline; }
.logo .pr { color:var(--accent); font-weight:500; margin-right:.18em; }
.logo .g { position:relative; z-index:0; color:var(--fg-inverse); padding:0 .06em; margin:0 .02em; }
.logo .g::before { content:""; position:absolute; z-index:-1; inset:-.12em 0 -.1em 0; background:var(--accent); border-radius:.6em .6em 0 0; }
.logo .g::after { content:""; position:absolute; z-index:-1; left:-.24em; right:-.24em; top:calc(100% + .1em); height:.4em;
  background:linear-gradient(rgba(200,255,62,.62),rgba(200,255,62,.18) 55%,transparent); clip-path:polygon(.24em 0,calc(100% - .24em) 0,100% 100%,0 100%); }
.kicker { font:500 11px/1.4 var(--font-sans); text-transform:uppercase; letter-spacing:.08em; color:var(--fg-3); }
h2 { font:600 32px/1.15 var(--font-sans); letter-spacing:-.01em; color:var(--fg-1); margin:0 0 10px; }
.wrap { max-width:1560px; margin:0 auto; padding:0 40px 80px; position:relative; z-index:2; }
@media (max-width:760px) { .wrap { padding:0 20px 64px; } }
header.top { display:flex; justify-content:space-between; align-items:center; height:56px; margin-top:12px; }
nav { display:flex; align-items:center; }
nav a.ghl { display:inline-flex; align-items:center; gap:8px; }
nav a { margin-left:24px; color:var(--fg-3); text-decoration:none; font:500 14px/1 var(--font-sans); }
nav a:hover { color:var(--fg-1); }
h1 { font:italic 400 clamp(40px,6vw,72px)/1.02 var(--font-display); letter-spacing:-.02em; color:var(--fg-1); margin:56px 0 20px; }
h2 { font-size:22px; line-height:1.25; margin:64px 0 8px; }
.lede { max-width:68ch; font-size:17px; margin:0; }
.lede strong { color:var(--fg-1); font-weight:600; }
.prompt { margin:8px 0 20px; padding:12px 16px; border:1px solid var(--line-1); border-left:2px solid var(--accent); border-radius:4px; background:var(--bg-elev-1); max-width:90ch;
          font:400 13px/1.5 var(--font-mono); color:var(--fg-1); white-space:pre-wrap; }
.row { display:grid; grid-template-columns:repeat(auto-fill,minmax(230px,1fr)); gap:16px; }
.cell { background:var(--bg-elev-1); border:1px solid var(--line-1); border-radius:12px; overflow:hidden; display:flex; flex-direction:column; position:relative; transition:border-color 120ms var(--ease-out); }
.cell:hover { border-color:var(--line-2); }
.cell a.shot { display:block; border-bottom:1px solid var(--line-1); }
.cell img { display:block; width:100%; height:auto; }
.meta { padding:12px 16px 16px; font-size:13px; }
.who { display:flex; justify-content:space-between; align-items:baseline; gap:8px; }
.who b { font:600 17px/1.35 var(--font-sans); color:var(--fg-1); }
.score { font:500 13px/1 var(--font-mono); color:var(--fg-inverse); background:var(--accent); padding:4px 8px; border-radius:999px; white-space:nowrap; }
.score.mid { background:var(--warn); } .score.low { background:var(--danger); color:var(--fg-1); }
.model, .nums { color:var(--fg-3); font:400 11px/1.5 var(--font-mono); }
.note { margin:8px 0; color:var(--fg-2); }
.flag { color:var(--danger); }
table { border-collapse:collapse; margin:16px 0 0; font-size:15px; }
th,td { padding:8px 24px 8px 0; text-align:left; border-bottom:1px solid var(--line-1); }
td.n { font-family:var(--font-mono); color:var(--fg-1); }
th { font:500 11px/1.4 var(--font-sans); text-transform:uppercase; letter-spacing:.08em; color:var(--fg-3); }
footer { margin-top:72px; padding-top:24px; border-top:1px solid var(--line-1); color:var(--fg-3); font-size:13px; max-width:80ch; }
</style>
</head>
<body><div class="wrap">
<header class="top">
  <a class="logo" href="../" aria-label="portail"><span class="pr">~/</span>port<span class="g">ai</span>l</a>
  <nav><a href="../#examples">Examples</a><a class="ghl" href="https://github.com/dmayle/portail"><svg class="gh" viewBox="0 0 16 16" width="18" height="18" aria-hidden="true"><path fill="currentColor" d="M8 0c4.42 0 8 3.58 8 8a8.013 8.013 0 0 1-5.45 7.59c-.4.08-.55-.17-.55-.38 0-.27.01-1.13.01-2.2 0-.75-.25-1.23-.54-1.48 1.78-.2 3.65-.88 3.65-3.95 0-.88-.31-1.59-.82-2.15.08-.2.36-1.02-.08-2.12 0 0-.67-.22-2.2.82-.64-.18-1.32-.27-2-.27-.68 0-1.36.09-2 .27-1.53-1.03-2.2-.82-2.2-.82-.44 1.1-.16 1.92-.08 2.12-.51.56-.82 1.28-.82 2.15 0 3.06 1.86 3.75 3.64 3.95-.23.2-.44.55-.51 1.07-.46.21-1.61.55-2.31-.63-.15-.24-.6-.83-1.23-.82-.67.01-.27.38.01.53.34.19.73.9.82 1.13.16.45.68 1.31 2.69.94 0 .67.01 1.3.01 1.49 0 .21-.15.45-.55.38A7.995 7.995 0 0 1 0 8c0-4.42 3.58-8 8-8Z"/></svg>GitHub</a></nav>
</header>
<span class="kicker" style="display:block;margin-top:56px">Agent results</span>
<h1 style="margin-top:12px">One page, many agents</h1>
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
