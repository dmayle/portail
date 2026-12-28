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

# Extract name/url pairs from services.yaml.
# Handles both grouped (groups[].services[].url) and flat (services[].url)
# formats. Each url is paired with the most recent "- name:" line above it;
# a positional zip of all names against all urls would misalign on grouped
# configs, because group headers are "- name:" items with no url.
NAME_ARRAY=()
URL_ARRAY=()
CURRENT_NAME="unknown"
while IFS= read -r LINE; do
    if [[ "$LINE" =~ ^[[:space:]]*-[[:space:]]+name:[[:space:]]*(.*)$ ]]; then
        CURRENT_NAME="${BASH_REMATCH[1]}"
    elif [[ "$LINE" =~ ^[[:space:]]+url:[[:space:]]*(.*)$ ]]; then
        NAME_ARRAY+=("$CURRENT_NAME")
        URL_ARRAY+=("${BASH_REMATCH[1]}")
        CURRENT_NAME="unknown"
    fi
done < "$CONFIG"

if [[ ${#URL_ARRAY[@]} -eq 0 ]]; then
    echo "No services found in $CONFIG"
    exit 0
fi

TOTAL=0
FAILURES=0

# Strip leading/trailing whitespace and surrounding quotes
trim() { echo "$1" | sed -E "s/^[[:space:]\"']+//; s/[[:space:]\"']+\$//"; }

for i in "${!URL_ARRAY[@]}"; do
    URL=$(trim "${URL_ARRAY[$i]}")
    NAME=$(trim "${NAME_ARRAY[$i]:-unknown}")

    if [[ -z "$URL" ]]; then
        continue
    fi

    TOTAL=$((TOTAL + 1))

    META=$(curl -sS -k -L --max-time "$TIMEOUT" -o /dev/null -w "%{http_code} %{url_effective}" "$URL" 2>/dev/null) || META="000 "
    STATUS="${META%% *}"
    # Landing on a different host means a login portal answered, not the
    # service. The hostname exists and routes, which is all we can tell.
    FROM_HOST=$(sed -E 's#^[a-z]+://([^/:]+).*#\1#' <<< "$URL")
    TO_HOST=$(sed -E 's#^[a-z]+://([^/:]+).*#\1#' <<< "${META#* }")
    VIA=""
    [[ -n "$TO_HOST" && "$TO_HOST" != "$FROM_HOST" ]] && VIA=" (behind login at ${TO_HOST})"

    if [[ "$STATUS" == "000" ]]; then
        echo "FAIL: ${NAME} (${URL}) - unreachable"
        FAILURES=$((FAILURES + 1))
    elif [[ "$STATUS" -ge 400 ]]; then
        echo "WARN: ${NAME} (${URL}) - HTTP ${STATUS}"
    else
        echo "OK:   ${NAME} (${URL}) - HTTP ${STATUS}${VIA}"
    fi
done

echo ""
echo "Summary: $((TOTAL - FAILURES))/${TOTAL} services reachable"

if [[ $FAILURES -gt 0 ]]; then
    echo "${FAILURES} service(s) unreachable"
fi

exit "$FAILURES"
