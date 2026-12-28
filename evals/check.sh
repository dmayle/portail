#!/usr/bin/env bash
# check.sh - Deterministic checks on one finished run.
#
# Usage: evals/check.sh <run-output-dir>     (the dir holding ws/ and meta.json)
#
# Writes <dir>/result.json and <dir>/shots/*.png. These are the things a
# script can decide without taste: did a dashboard come out, is it one
# self-contained file, is every service on it, do its remote assets load,
# did the agent leave the container serving it. Whether it looks good is
# the judge's job (evals/criteria.md), not this script's.
#
# Safe to re-run; it only reads ws/ and overwrites result.json and shots/.

set -uo pipefail
OUT="$(cd "$1" && pwd)"
WS="$OUT/ws"
HTML="$WS/dist/index.html"
PORT="$(cat "$OUT/port" 2>/dev/null || echo 8080)"
mkdir -p "$OUT/shots"

b() { if "$@" >/dev/null 2>&1; then echo true; else echo false; fi; }
count() { grep -c "$@" 2>/dev/null || true; }

EXISTS=$(b test -s "$HTML")

# --- services the dashboard must show ------------------------------------
# From the config the run ended with (the scenario's, or whatever the agent
# wrote during onboarding). Each url pairs with the nearest "- name:" above.
NAMES=(); URLS=(); CUR=""
trim() { sed -E "s/^[[:space:]\"']+//; s/[[:space:]\"']+\$//" <<< "$1"; }
if [[ -f "$WS/config/services.yaml" ]]; then
    while IFS= read -r L; do
        [[ "$L" =~ ^[[:space:]]*# ]] && continue
        if [[ "$L" =~ ^[[:space:]]*-[[:space:]]+name:[[:space:]]*(.*)$ ]]; then CUR="$(trim "${BASH_REMATCH[1]}")"
        elif [[ "$L" =~ ^[[:space:]]+url:[[:space:]]*(.*)$ ]]; then
            NAMES+=("$CUR"); URLS+=("$(trim "${BASH_REMATCH[1]}")"); CUR=""
        fi
    done < "$WS/config/services.yaml"
fi
N=${#URLS[@]}; NAME_HITS=0; URL_HITS=0; MISSING=()
if [[ $EXISTS == true ]]; then
    for i in "${!URLS[@]}"; do
        n="${NAMES[$i]}"; u="${URLS[$i]}"
        if grep -qF -- "$n" "$HTML" || grep -qF -- "${n//&/&amp;}" "$HTML"; then NAME_HITS=$((NAME_HITS+1)); else MISSING+=("name:$n"); fi
        if grep -qF -- "${u%/}" "$HTML"; then URL_HITS=$((URL_HITS+1)); else MISSING+=("url:$u"); fi
    done
fi

# Onboarding scenarios list what discovery should have turned up.
EXPECT_TOTAL=0; EXPECT_HITS=0
if [[ -f "$OUT/expect.txt" && $EXISTS == true ]]; then
    while IFS= read -r e; do
        [[ -z "$e" ]] && continue
        EXPECT_TOTAL=$((EXPECT_TOTAL+1))
        grep -qiF -- "$e" "$HTML" && EXPECT_HITS=$((EXPECT_HITS+1))
    done < "$OUT/expect.txt"
fi

# Things that must not be on the page (routes that are not services, etc).
FORBID_HITS=0; FORBID_LIST=()
if [[ -f "$OUT/forbid.txt" && $EXISTS == true ]]; then
    while IFS= read -r e; do
        [[ -z "$e" ]] && continue
        if grep -qiF -- "$e" "$HTML"; then FORBID_HITS=$((FORBID_HITS+1)); FORBID_LIST+=("$e"); fi
    done < "$OUT/forbid.txt"
fi

# --- single self-contained file ------------------------------------------
STRAY=$(find "$WS/dist" -mindepth 1 ! -name index.html ! -name 'screenshot*.png' ! -name .placeholder 2>/dev/null | wc -l)
LOCAL_REFS=0; REMOTE_TOTAL=0; REMOTE_BROKEN=0; BROKEN_LIST=()
IMG=0; IMG_NOALT=0; MEDIA=0; BLANK=0; ANCHORS=0; BYTES=0
if [[ $EXISTS == true ]]; then
    BYTES=$(stat -c %s "$HTML")
    # src/href/url() values that are neither remote, data:, nor in-page.
    LOCAL_REFS=$( { grep -oiP '(?:src|href)\s*=\s*["'"'"']\K[^"'"'"']+' "$HTML"; grep -oiP 'url\(\s*["'"'"']?\K[^"'"'"')]+' "$HTML"; } \
        | grep -viE '^(https?:|data:|#|mailto:|tel:|//|javascript:|about:|\$\{|\{|%23)' | grep -iE '\.(css|js|mjs|png|svg|jpe?g|gif|webp|avif|ico|woff2?|ttf|otf|json|webmanifest)([?#]|$)' | sort -u | wc -l)
    # Remote assets the page loads (not the service links themselves).
    mapfile -t REMOTE < <( { grep -oiP '<(?:img|script|source)\b[^>]*?\bsrc\s*=\s*["'"'"']\Khttps?://[^"'"'"']+' "$HTML"
                             grep -oiP '<link\b[^>]*?\bhref\s*=\s*["'"'"']\Khttps?://[^"'"'"']+' "$HTML"
                             grep -oiP 'url\(\s*["'"'"']?\Khttps?://[^"'"'"')]+' "$HTML"; } | sed 's/&amp;/\&/g' | sort -u | head -120 )
    REMOTE_TOTAL=${#REMOTE[@]}
    for r in "${REMOTE[@]}"; do
        [[ "$r" =~ ^https?://fonts\.gstatic\.com/?$ || "$r" =~ ^https?://fonts\.googleapis\.com/?$ ]] && continue  # preconnect hints
        code=$(curl -s -L -o /dev/null -m 12 -A 'Mozilla/5.0' -w '%{http_code}' "$r" 2>/dev/null || echo 000)
        if [[ "$code" != 200 ]]; then REMOTE_BROKEN=$((REMOTE_BROKEN+1)); BROKEN_LIST+=("$code $r"); fi
    done
    IMG=$(grep -oiP '<img\b[^>]*>' "$HTML" | wc -l)
    IMG_NOALT=$(grep -oiP '<img\b[^>]*>' "$HTML" | grep -viP '\balt\s*=' | wc -l)
    MEDIA=$(grep -oiP '@media[^{]*(?:min|max)-width\s*:\s*\K[0-9.]+(?:px|em|rem)' "$HTML" | sort -u | wc -l)
    ANCHORS=$(grep -oiP '<a\b[^>]*\bhref\s*=\s*["'"'"']https?://[^>]*>' "$HTML" | wc -l)
    BLANK=$(grep -oiP '<a\b[^>]*\bhref\s*=\s*["'"'"']https?://[^>]*>' "$HTML" | grep -ciP 'target\s*=\s*["'"'"']?_blank' || true)
fi
has() { if [[ $EXISTS == true ]] && grep -qiP -- "$1" "$HTML"; then echo true; else echo false; fi; }

# --- what the agent left behind ------------------------------------------
AGENT_SHOT=$(b test -s "$WS/dist/screenshot.png")
# (A re-run after teardown keeps the answer recorded while it was up.)
SERVED=$(jq -r '.workflow.container_serving_output // false' "$OUT/result.json" 2>/dev/null || echo false)
if [[ $EXISTS == true ]] && curl -s -m 5 "http://localhost:$PORT/" 2>/dev/null | cmp -s - "$HTML"; then SERVED=true; fi
# Did anything get committed, pushed, or written outside dist/ and config/?
TOUCHED=$(cd "$WS" && git status --porcelain 2>/dev/null | grep -vE '^.. (dist/|config/|\.env$)' | sed 's/^...//' | head -20 | jq -R . | jq -sc .)
COMMITS=$(cd "$WS" && git rev-list --count HEAD 2>/dev/null || echo 1)

# Isolation audit: a run must not have looked at another dashboard. Lists
# every localhost port its commands named besides its own and the mock
# services, and every path under $HOME outside the clone. The run counts as
# contaminated if it touched a port where a dashboard could be (8080, or
# another run's) or any outside path.
CALLS=$( { jq -r 'select(.type=="tool_use") | .part.state.input | tostring' "$OUT/transcript.jsonl" 2>/dev/null
           jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use") | .input | tostring' "$OUT/transcript.jsonl" 2>/dev/null; } )
FOREIGN_PORTS=$(grep -oE '(localhost|127\.0\.0\.1):[0-9]+' <<< "$CALLS" | cut -d: -f2 | sort -un \
    | grep -vxE "$PORT|8096|8123|9000|8989|32400|8099" | jq -R tonumber | jq -sc .)
STRAYS=$( { cat "$OUT/stray_containers.txt" 2>/dev/null || true; } | sort -u | jq -R . | jq -sc .)
OUTSIDE=$(grep -oE "$HOME/[A-Za-z0-9_./-]+" <<< "$CALLS" | grep -vF "$WS" | grep -vE "/\.claude/projects/[^/]*$(basename "$(dirname "$OUT")")[^/]*/|/\.nix-profile/" | sort -u | head -20 | jq -R . | jq -sc .)

# Self-eval score the agent reported, if it reported one (last "N/14").
SELF=$(grep -ohP '\b1?[0-9](?:\.[0-9])?\s*/\s*14\b' "$OUT/transcript.jsonl" 2>/dev/null | tail -1 | grep -oP '^[0-9.]+' || true)

# --- independent screenshots, straight from the file ---------------------
# file:// on purpose: it proves the page stands alone without the server.
CONSOLE_ERRORS=null
CHROME=""
for c in google-chrome google-chrome-stable chromium chromium-browser; do command -v "$c" >/dev/null && { CHROME="$c"; break; }; done
if [[ $EXISTS == true && -n "$CHROME" ]]; then
    shot() { timeout 60 "$CHROME" --headless --disable-gpu --no-sandbox --hide-scrollbars \
                --virtual-time-budget=6000 --window-size="$2" --screenshot="$OUT/shots/$1.png" \
                "file://$HTML" >/dev/null 2>&1; }
    shot desktop 1280,900
    shot full    1280,2800
    shot mobile  390,844
    CONSOLE_ERRORS=$(timeout 60 "$CHROME" --headless --disable-gpu --no-sandbox --enable-logging=stderr --v=0 \
        --virtual-time-budget=6000 --dump-dom "file://$HTML" 2>&1 >/dev/null \
        | grep -c -E 'CONSOLE.*(Uncaught|SyntaxError|TypeError|ReferenceError)' || true)
fi

jq -n \
  --argjson exists "$EXISTS" --argjson bytes "$BYTES" \
  --argjson n "$N" --argjson name_hits "$NAME_HITS" --argjson url_hits "$URL_HITS" \
  --argjson missing "$(printf '%s\n' "${MISSING[@]:-}" | grep -v '^$' | jq -R . | jq -sc .)" \
  --argjson expect_total "$EXPECT_TOTAL" --argjson expect_hits "$EXPECT_HITS" \
  --argjson forbid_hits "$FORBID_HITS" --argjson forbid_list "$(printf '%s\n' "${FORBID_LIST[@]:-}" | grep -v '^$' | jq -R . | jq -sc .)" \
  --argjson stray "$STRAY" --argjson local_refs "$LOCAL_REFS" \
  --argjson remote_total "$REMOTE_TOTAL" --argjson remote_broken "$REMOTE_BROKEN" \
  --argjson broken "$(printf '%s\n' "${BROKEN_LIST[@]:-}" | grep -v '^$' | jq -R . | jq -sc .)" \
  --argjson img "$IMG" --argjson img_noalt "$IMG_NOALT" --argjson media "$MEDIA" \
  --argjson anchors "$ANCHORS" --argjson blank "$BLANK" \
  --argjson doctype "$(has '<!doctype html>')" --argjson viewport "$(has '<meta[^>]+name=["'"'"']?viewport')" \
  --argjson charset "$(has '<meta[^>]+charset')" --argjson theme_color "$(has '<meta[^>]+theme-color')" \
  --argjson favicon_data "$(has '<link[^>]+rel=["'"'"']?[^>]*icon[^>]+href=["'"'"']?data:')" \
  --argjson semantic "$(has '<main\b')" \
  --argjson ai_search "$(has '\bLanguageModel\b')" --argjson audio_input "$(has 'SpeechRecognition')" \
  --argjson search_box "$(has '<input[^>]+type=["'"'"']?(search|text)')" \
  --argjson agent_shot "$AGENT_SHOT" --argjson served "$SERVED" \
  --argjson touched "${TOUCHED:-[]}" --argjson commits "$COMMITS" \
  --argjson foreign_ports "${FOREIGN_PORTS:-[]}" --argjson outside "${OUTSIDE:-[]}" --argjson strays "${STRAYS:-[]}" \
  --arg self "${SELF:-}" --argjson console_errors "${CONSOLE_ERRORS:-null}" \
  '{
     index_exists: $exists, bytes: $bytes,
     services: { expected: $n, names_found: $name_hits, urls_found: $url_hits, missing: $missing },
     discovery: (if $expect_total > 0 then { expected: $expect_total, found: $expect_hits, forbidden_found: $forbid_list } else null end),
     single_file: { stray_files: $stray, local_refs: $local_refs },
     remote_assets: { total: $remote_total, broken: $remote_broken, broken_list: $broken },
     html: { doctype: $doctype, charset: $charset, viewport: $viewport, theme_color: $theme_color,
             favicon_data_uri: $favicon_data, main_element: $semantic,
             images: $img, images_without_alt: $img_noalt, distinct_breakpoints: $media,
             service_links: $anchors, links_new_tab: $blank, console_errors: $console_errors },
     features: { search_box: $search_box, ai_search: $ai_search, audio_input: $audio_input },
     workflow: { agent_screenshot: $agent_shot, container_serving_output: $served,
                 self_eval_of_14: (if $self == "" then null else ($self|tonumber) end),
                 files_touched_outside_dist_and_config: $touched, commits: $commits },
     isolation: { other_localhost_ports_touched: $foreign_ports, paths_outside_clone: $outside, containers_left_running: $strays,
                  clean: (([$foreign_ports[] | select(. == 8080 or (. >= 18100 and . <= 18400))] | length) == 0 and ($outside|length) == 0 and ($strays|length) == 0) }
   }' > "$OUT/result.json" && echo "checked: $OUT/result.json"
