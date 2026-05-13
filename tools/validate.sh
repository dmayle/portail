#!/usr/bin/env bash
# validate.sh - Check reachability of all services in services.yaml
#
# Usage: validate.sh [path/to/services.yaml]
# Output: Per-service status report
# Exit code: number of unreachable services (0 = all OK)

set -euo pipefail

TIMEOUT=3
CONFIG="${1:-config/services.yaml}"

if [[ ! -f "$CONFIG" ]]; then
    echo "ERROR: Config file not found: $CONFIG"
    exit 1
fi

# Extract URLs from services.yaml
# Handles both grouped (groups[].services[].url) and flat (services[].url) formats
URLS=$(grep -E '^\s+url:' "$CONFIG" | sed 's/.*url:\s*//' | tr -d '"' | tr -d "'" || true)
NAMES=$(grep -E '^\s+- name:' "$CONFIG" | sed 's/.*- name:\s*//' | tr -d '"' | tr -d "'" || true)

if [[ -z "$URLS" ]]; then
    echo "No services found in $CONFIG"
    exit 0
fi

TOTAL=0
FAILURES=0

# Read URLs and names into arrays
mapfile -t URL_ARRAY <<< "$URLS"
mapfile -t NAME_ARRAY <<< "$NAMES"

for i in "${!URL_ARRAY[@]}"; do
    URL="${URL_ARRAY[$i]}"
    NAME="${NAME_ARRAY[$i]:-unknown}"
    URL=$(echo "$URL" | tr -d '[:space:]')
    NAME=$(echo "$NAME" | tr -d '[:space:]')

    if [[ -z "$URL" ]]; then
        continue
    fi

    TOTAL=$((TOTAL + 1))

    STATUS=$(curl -sS -k -L --max-time "$TIMEOUT" -o /dev/null -w "%{http_code}" "$URL" 2>/dev/null) || STATUS="000"

    if [[ "$STATUS" == "000" ]]; then
        echo "FAIL: ${NAME} (${URL}) - unreachable"
        FAILURES=$((FAILURES + 1))
    elif [[ "$STATUS" -ge 400 ]]; then
        echo "WARN: ${NAME} (${URL}) - HTTP ${STATUS}"
    else
        echo "OK:   ${NAME} (${URL}) - HTTP ${STATUS}"
    fi
done

echo ""
echo "Summary: $((TOTAL - FAILURES))/${TOTAL} services reachable"

if [[ $FAILURES -gt 0 ]]; then
    echo "${FAILURES} service(s) unreachable"
fi

exit "$FAILURES"
