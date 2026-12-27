#!/usr/bin/env bash
# regen-examples.sh - Interactively regenerate the example dashboards on the project site.
#
# Usage:
#   tools/regen-examples.sh              # list runs and their order
#   tools/regen-examples.sh <run-id>     # run one session (e.g. law-firm)
#   tools/regen-examples.sh all          # run every session, pausing between
#   tools/regen-examples.sh restore      # put your personal config/dist back
#
# Each run: backs up your personal files (once), stages the example's
# config + design system at the repo root, cleans dist/, and launches the
# agent CLI. You paste the printed prompt, verify the result in a browser,
# run /export to save the transcript into the repo root, and exit the CLI.
# The script then copies index.html, screenshots, and the transcript back
# into the example directory under the right names.

set -euo pipefail
cd "$(dirname "$0")/.."

BACKUP=.regen-backup

# The examples live on the gh-pages branch, not here: a fresh clone of main
# must not contain finished dashboards for an agent to copy. Check that
# branch out beside this repo (git worktree add ../portail-site gh-pages)
# or point PORTAIL_EXAMPLES at wherever its examples/ directory is.
EX="${PORTAIL_EXAMPLES:-../portail-site/examples}"
[[ -d "$EX" ]] || { echo "No examples directory at $EX -- see the comment above EX in this script." >&2; exit 1; }

# id | agent | example dir | design system zip ("" = none) | output suffix
# The zip path is relative to the repo root; a leading ~ is expanded. The
# default-ds variant's design system is intentionally not part of this repo:
# the DEFAULT_DS_ZIP token means "take the path from the DEFAULT_DS_ZIP
# environment variable" at run time.
# Suffix "" -> index.html, screenshot.png, transcript.txt; "-design-system"
# -> the -design-system names.
RUNS=(
  "default|gemini|$EX/default||"
  "default-ds|claude|$EX/default|DEFAULT_DS_ZIP|-design-system"
  "cyberpunk-gaming|gemini|$EX/cyberpunk-gaming|$EX/cyberpunk-gaming/neon_frame_design_system.zip|"
  "organic-coop|claude|$EX/organic-coop|$EX/organic-coop/verdant_table_design_system.zip|"
  "law-firm|gemini|$EX/law-firm|$EX/law-firm/whitmore_and_associates_design_system.zip|"
  "minimalist-hifi|claude|$EX/minimalist-hifi|$EX/minimalist-hifi/klangstuhl_design_system.zip|"
)

# Gemini CLI regression: without an explicit model flag it only offers
# older 2.5-era models. Pin the current one.
GEMINI_ARGS=(--model gemini-3.1-pro)

PROMPT_PLAIN="Let's create a dashboard for my homelab.  I've included the list of services and preferences in the config directory."
PROMPT_DS="Let's create a dashboard for my homelab.  I've included the list of services and preferences in the config directory.  Please use the design system at @design_system.zip"
PROMPT_DEFAULT_DS="Let's create a dashboard for my homelab.  I've included the list of services and preferences; please use the design system at @design_system.zip ."

backup_personal() {
    [[ -d "$BACKUP" ]] && return 0
    mkdir -p "$BACKUP"
    for f in config/preferences.yaml config/services.yaml config/deploy.yaml \
             dist/index.html dist/screenshot.png design_system.zip; do
        [[ -f "$f" ]] && { mkdir -p "$BACKUP/$(dirname "$f")"; cp "$f" "$BACKUP/$f"; }
    done
    echo "Backed up personal config/dist to $BACKUP/"
}

restore_personal() {
    if [[ ! -d "$BACKUP" ]]; then
        echo "No $BACKUP/ directory - nothing to restore."
        exit 1
    fi
    # Files absent from the backup were absent before the runs: remove them.
    for f in config/preferences.yaml config/services.yaml config/deploy.yaml \
             dist/index.html dist/screenshot.png design_system.zip; do
        if [[ -f "$BACKUP/$f" ]]; then
            cp "$BACKUP/$f" "$f"
            echo "restored $f"
        else
            rm -f "$f"
        fi
    done
    rm -rf "$BACKUP"
    echo "Personal files restored. Rebuild with: docker compose up -d --build"
}

list_runs() {
    echo "Run order (tools/regen-examples.sh <run-id>):"
    local i=1 shown
    for run in "${RUNS[@]}"; do
        IFS='|' read -r id agent dir zip suffix <<< "$run"
        shown="$zip"
        [[ "$zip" == "DEFAULT_DS_ZIP" ]] && shown="${DEFAULT_DS_ZIP:-\$DEFAULT_DS_ZIP (currently unset)}"
        printf "  %d. %-18s %-7s %s%s\n" "$i" "$id" "$agent" "$dir" \
            "$([[ -n "$shown" ]] && echo "  (ds: $shown)")"
        i=$((i+1))
    done
    echo ""
    echo "Then: tools/regen-examples.sh restore   # when all runs are done"
}

do_run() {
    local id="$1" agent="" dir="" zip="" suffix="" found=0
    for run in "${RUNS[@]}"; do
        IFS='|' read -r rid agent dir zip suffix <<< "$run"
        [[ "$rid" == "$id" ]] && { found=1; break; }
    done
    [[ $found -eq 1 ]] || { echo "Unknown run id: $id"; list_runs; exit 1; }

    local needs_ds=0
    [[ -n "$zip" ]] && needs_ds=1
    [[ "$zip" == "DEFAULT_DS_ZIP" ]] && zip="${DEFAULT_DS_ZIP:-}"
    zip="${zip/#\~/$HOME}"

    command -v "$agent" >/dev/null || { echo "ERROR: '$agent' CLI not found on PATH"; exit 1; }

    backup_personal

    # Stage the example's config; never leave your deploy.yaml in reach.
    cp "$dir/config/preferences.yaml" config/preferences.yaml
    cp "$dir/config/services.yaml"    config/services.yaml
    rm -f config/deploy.yaml

    # Stage (or clear) the design system slot at the repo root. Never bail
    # out mid-sequence over a missing zip -- ask for it instead.
    rm -f design_system.zip
    if [[ $needs_ds -eq 1 ]]; then
        while [[ -z "$zip" || ! -f "$zip" ]]; do
            [[ -n "$zip" ]] && echo "Design system not found: $zip"
            echo "Run '$id' needs a design system zip (not part of this repo)."
            read -r -e -p "Path to the zip (empty skips this run): " zip
            [[ -z "$zip" ]] && { echo "Skipped run '$id'."; return 1; }
            zip="${zip/#\~/$HOME}"
        done
        cp "$zip" design_system.zip
        echo "staged design system: $zip -> design_system.zip ($(du -h design_system.zip | cut -f1))"
    fi

    # Fresh dist for a from-scratch generation.
    find dist -mindepth 1 ! -name '.placeholder' -delete 2>/dev/null || true

    # Sessions unpack design systems into /tmp and don't clean up after
    # themselves; stale files there can leak a previous run's design system
    # into this one.
    rm -rf /tmp/design*system* /tmp/Design*System* 2>/dev/null || true

    # Pick the prompt.
    local prompt="$PROMPT_PLAIN"
    if [[ $needs_ds -eq 1 ]]; then
        prompt="$PROMPT_DS"
        [[ "$id" == "default-ds" ]] && prompt="$PROMPT_DEFAULT_DS"
    fi

    echo ""
    echo "================================================================"
    echo " Run: $id   agent: $agent   example: $dir"
    echo " Staged: config from $dir/config/ · design system: $([[ -f design_system.zip ]] && echo "design_system.zip in place" || echo none)"
    echo "================================================================"
    echo ""
    echo "Paste this prompt:"
    echo ""
    echo "    $prompt"
    echo ""
    # Best effort: also put it on the clipboard.
    if command -v wl-copy >/dev/null; then printf '%s' "$prompt" | wl-copy && echo "(copied to clipboard)";
    elif command -v xclip >/dev/null; then printf '%s' "$prompt" | xclip -selection clipboard && echo "(copied to clipboard)"; fi
    echo ""
    echo "In the session:  1. paste the prompt and let it generate"
    echo "                 2. check http://localhost:8080 in your browser"
    echo "                 3. /export the transcript to a .txt in the repo root"
    echo "                 4. exit the CLI to hand control back to this script"
    echo ""
    read -r -p "Press Enter to launch $agent... "

    touch .regen-stamp
    # The session's exit code doesn't gate the copy-back.
    if [[ "$agent" == "gemini" ]]; then
        "$agent" "${GEMINI_ARGS[@]}" || true
    else
        "$agent" || true
    fi
    echo ""

    # Collect the transcript: newest root-level .txt/.md created since launch.
    local transcript
    transcript=$(find . -maxdepth 1 \( -name '*.txt' -o -name '*.md' \) \
        -newer .regen-stamp ! -name 'README.md' ! -name 'AGENTS.md' \
        ! -name 'CLAUDE.md' ! -name 'GEMINI.md' -printf '%T@ %p\n' 2>/dev/null \
        | sort -rn | head -1 | cut -d' ' -f2-)
    rm -f .regen-stamp
    if [[ -z "$transcript" ]]; then
        read -r -e -p "No new transcript found in repo root. Path to transcript (empty to skip): " transcript
    fi

    # Copy the results back under the example's names.
    if [[ -f dist/index.html ]]; then
        cp dist/index.html "$dir/output/index${suffix}.html"
        echo "copied dist/index.html -> $dir/output/index${suffix}.html"
    else
        echo "WARNING: no dist/index.html was generated; nothing copied."
    fi
    if [[ -n "$suffix" ]]; then
        [[ -f dist/screenshot.png ]] && cp dist/screenshot.png "$dir/output/screenshot${suffix}.png" \
            && echo "copied screenshot -> $dir/output/screenshot${suffix}.png"
    else
        for s in dist/screenshot*.png; do
            [[ -f "$s" ]] && cp "$s" "$dir/output/$(basename "$s")" \
                && echo "copied $s -> $dir/output/$(basename "$s")"
        done
    fi
    if [[ -n "$transcript" && -f "$transcript" ]]; then
        mv "$transcript" "$dir/transcript${suffix}.txt"
        echo "moved $transcript -> $dir/transcript${suffix}.txt"
    else
        echo "NOTE: transcript skipped; copy it manually to $dir/transcript${suffix}.txt"
    fi

    echo ""
    echo "Run '$id' complete. When all runs are done: tools/regen-examples.sh restore"
}

case "${1:-}" in
    "")        list_runs ;;
    restore)   restore_personal ;;
    all)
        for run in "${RUNS[@]}"; do
            IFS='|' read -r id agent _ _ _ <<< "$run"
            read -r -p "Run '$id' ($agent)? [Y/n] " ans || ans=""
            case "$ans" in
                [nN]*) echo "(run '$id' skipped)"; continue ;;
            esac
            do_run "$id" || echo "(run '$id' skipped)"
        done
        echo "All runs complete. Now: tools/regen-examples.sh restore"
        ;;
    *)         do_run "$1" ;;
esac
