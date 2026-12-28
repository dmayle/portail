#!/usr/bin/env bash
# screenshot.sh - Capture a screenshot of the running dashboard
#
# Usage: screenshot.sh [url] [output_path]
#
# Defaults:
#   url:         http://localhost:$PORTAIL_PORT (from env or .env; 8080 if unset)
#   output_path: dist/screenshot.png
#
# Requires headless Chrome (preferred) or Firefox.
# The dashboard container must be running before calling this script.

set -euo pipefail

# Host port: PORTAIL_PORT from the environment, else from .env (the same
# place docker compose reads it), else 8080.
if [[ -z "${PORTAIL_PORT:-}" && -f .env ]]; then
    PORTAIL_PORT=$(sed -n 's/^PORTAIL_PORT=//p' .env | tail -1 | tr -d "\"' ")
fi
URL="${1:-http://localhost:${PORTAIL_PORT:-8080}}"
OUTPUT="${2:-dist/screenshot.png}"
WINDOW_SIZE="1280,900"
WAIT_SECONDS=3

mkdir -p "$(dirname "$OUTPUT")"

# Find a browser
find_chrome() {
    for cmd in google-chrome google-chrome-stable chromium chromium-browser; do
        if command -v "$cmd" &>/dev/null; then
            echo "$cmd"
            return 0
        fi
    done
    return 1
}

find_firefox() {
    if command -v firefox &>/dev/null; then
        echo "firefox"
        return 0
    fi
    return 1
}

# Wait for the URL to become reachable
wait_for_url() {
    local retries=10
    while (( retries > 0 )); do
        if curl -sf -o /dev/null "$URL" 2>/dev/null; then
            return 0
        fi
        sleep 1
        (( retries-- ))
    done
    echo "ERROR: $URL not reachable after 10 seconds" >&2
    return 1
}

echo "Waiting for $URL ..."
wait_for_url

if CHROME=$(find_chrome); then
    echo "Using $CHROME for screenshot"
    # Small delay to let any final resources load
    sleep "$WAIT_SECONDS"
    "$CHROME" \
        --headless \
        --disable-gpu \
        --no-sandbox \
        --screenshot="$OUTPUT" \
        --window-size="$WINDOW_SIZE" \
        --hide-scrollbars \
        "$URL" 2>/dev/null
elif FIREFOX=$(find_firefox); then
    echo "Using $FIREFOX for screenshot (fallback)"
    sleep "$WAIT_SECONDS"
    "$FIREFOX" --headless --screenshot "$OUTPUT" --window-size="${WINDOW_SIZE//,/x}" "$URL" 2>/dev/null
else
    echo "ERROR: No headless browser found. Install Chrome or Firefox." >&2
    echo "Screenshot skipped -- visual verification not available." >&2
    exit 1
fi

if [[ -f "$OUTPUT" ]]; then
    SIZE=$(du -h "$OUTPUT" | cut -f1)
    echo "Screenshot saved: $OUTPUT ($SIZE)"
else
    echo "ERROR: Screenshot file was not created" >&2
    exit 1
fi
