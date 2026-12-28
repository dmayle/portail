#!/usr/bin/env bash
# discover.sh - Probe a host for homelab services
#
# Usage: discover.sh <host> [port1,port2,...]
# Output: One line per discovered port with status, title, and favicon info
#
# If a request ends up on a different host than the one probed, the line
# also carries redirected_to=<that host>. That almost always means a login
# portal (Authelia, Authentik, oauth2-proxy, Zitadel, Cloudflare Access):
# the title and favicon then describe the portal, not the service.

set -euo pipefail

TIMEOUT=2
DEFAULT_PORTS="80,443,8080,8443,3000,8096,9000,8123,32400,19999,9090,8989,7878,8686,6767,5055"

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <host> [port1,port2,...]"
    echo "  host    IP address or hostname to probe"
    echo "  ports   Comma-separated list of ports (default: common homelab ports)"
    exit 1
fi

HOST="$1"
PORTS="${2:-$DEFAULT_PORTS}"

# Check if host is reachable at all
if ! ping -c 1 -W "$TIMEOUT" "$HOST" &>/dev/null; then
    echo "HOST_UNREACHABLE: $HOST is not responding to ping"
    echo "  (Note: host may still have services if ICMP is blocked)"
fi

IFS=',' read -ra PORT_ARRAY <<< "$PORTS"
BODY=$(mktemp); trap 'rm -f "$BODY"' EXIT

for PORT in "${PORT_ARRAY[@]}"; do
    PORT=$(echo "$PORT" | tr -d '[:space:]')

    # Try HTTPS first for 443, HTTP for others
    if [[ "$PORT" == "443" ]]; then
        PROTO="https"
    else
        PROTO="http"
    fi

    URL="${PROTO}://${HOST}:${PORT}"

    # One request: status, where we ended up, and the body for the title.
    META=$(curl -sS -k -L --max-time "$TIMEOUT" -o "$BODY" -w "%{http_code} %{url_effective}" "$URL" 2>/dev/null) || META="000 "
    RESPONSE="${META%% *}"
    FINAL_URL="${META#* }"

    if [[ "$RESPONSE" == "000" ]]; then
        # Port not responding, skip
        continue
    fi

    # Get the page title
    TITLE=$(grep -ioP '(?<=<title>).*?(?=</title>)' "$BODY" 2>/dev/null | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' || echo "")

    # Check for favicon
    FAVICON="none"
    FAVICON_STATUS=$(curl -sS -k -L --max-time "$TIMEOUT" -o /dev/null -w "%{http_code}" "${URL}/favicon.ico" 2>/dev/null) || FAVICON_STATUS="000"
    if [[ "$FAVICON_STATUS" == "200" ]]; then
        FAVICON="${URL}/favicon.ico"
    fi

    # Did we land on another host? (login portal in front of the service)
    FINAL_HOST=$(sed -E 's#^[a-z]+://([^/:]+).*#\1#' <<< "$FINAL_URL")
    REDIRECT=""
    if [[ -n "$FINAL_HOST" && "$FINAL_HOST" != "$HOST" ]]; then
        REDIRECT=" redirected_to=${FINAL_HOST}"
    fi

    # Output structured line
    echo "FOUND: host=${HOST} port=${PORT} proto=${PROTO} status=${RESPONSE} title=\"${TITLE}\" favicon=${FAVICON}${REDIRECT}"
done
