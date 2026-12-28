#!/usr/bin/env bash
# test-discovery.sh - Exercise discover.sh against a local mock homelab.
#
# Brings up docker-compose.test.yml (five nginx containers and a mock Traefik API pretending to
# be Jellyfin / Home Assistant / Portainer / Sonarr / Plex on their
# usual ports), runs discover.sh against localhost, then optionally
# tears the stack back down.
#
# Usage:
#   tools/test-discovery.sh          # bring up, probe, leave stack running
#   tools/test-discovery.sh --down   # tear down the stack and exit
#   tools/test-discovery.sh --clean  # probe, then tear down on exit
#
# Optional: add these lines to /etc/hosts so discover.sh accepts
# hostname-style probes too (each will resolve to localhost, so the
# discovery output is identical whichever name you use):
#
#   127.0.0.1  jellyfin.test home-assistant.test portainer.test sonarr.test plex.test

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_FILE="$HERE/docker-compose.test.yml"
CLEAN_AFTER=0

case "${1:-}" in
    --down)
        docker compose -f "$COMPOSE_FILE" down
        exit 0
        ;;
    --clean)
        CLEAN_AFTER=1
        ;;
    "")
        ;;
    *)
        echo "Usage: $0 [--down|--clean]" >&2
        exit 1
        ;;
esac

cleanup() {
    if (( CLEAN_AFTER )); then
        echo ""
        echo "Tearing down mock services ..."
        docker compose -f "$COMPOSE_FILE" down
    fi
}
trap cleanup EXIT

echo "Bringing up mock homelab services ..."
docker compose -f "$COMPOSE_FILE" up -d --wait 2>&1 | tail -8

echo ""
echo "Probing localhost (expecting 5 services on ports 8096/8123/9000/8989/32400) ..."
echo ""
"$HERE/tools/discover.sh" localhost

echo ""
if (( ! CLEAN_AFTER )); then
    echo "Mock stack is still running. Tear it down with:"
    echo "  $0 --down"
fi
