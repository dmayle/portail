#!/usr/bin/env bash
# build.sh - Assemble and validate the dist/ directory
#
# Usage: build.sh
# Validates that the generated site exists and reports file sizes.

set -euo pipefail

DIST_DIR="dist"

# Ensure dist directory exists
mkdir -p "$DIST_DIR"

# Check for index.html
if [[ ! -f "$DIST_DIR/index.html" ]]; then
    echo "ERROR: $DIST_DIR/index.html not found"
    echo "Generate the dashboard first (see AGENTS.md section 5)"
    exit 1
fi

# Check that index.html is not empty
if [[ ! -s "$DIST_DIR/index.html" ]]; then
    echo "ERROR: $DIST_DIR/index.html is empty"
    exit 1
fi

# Report file sizes
echo "Build contents:"
echo "---"
find "$DIST_DIR" -type f -exec ls -lh {} \; | awk '{print $5, $NF}'
echo "---"

# Total size
TOTAL=$(du -sh "$DIST_DIR" | cut -f1)
echo "Total dist/ size: $TOTAL"

# Basic HTML validation
if ! grep -q '<!DOCTYPE html>' "$DIST_DIR/index.html" 2>/dev/null && \
   ! grep -q '<!doctype html>' "$DIST_DIR/index.html" 2>/dev/null; then
    echo "WARNING: index.html may be missing DOCTYPE declaration"
fi

# Single-file rule (AGENTS.md section 5): the dashboard must be one
# self-contained index.html. Screenshots and the repo placeholder are
# tooling artifacts, not served assets.
STRAY=$(find "$DIST_DIR" -mindepth 1 \
    ! -name 'index.html' ! -name 'screenshot*.png' ! -name '.placeholder' | sort)
if [[ -n "$STRAY" ]]; then
    echo ""
    echo "WARNING: dist/ contains files besides index.html:"
    echo "$STRAY"
    echo "The output must be a single self-contained index.html (AGENTS.md section 5)."
    echo "Inline these assets into index.html and delete the stray files."
fi

echo ""
echo "Build OK."
