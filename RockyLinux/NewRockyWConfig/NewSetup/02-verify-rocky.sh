#!/usr/bin/env bash
# Verify existing Rocky client using root Config.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Config.sh"
DOMAIN_NAME="${1:-$DOMAIN}"
SERVER="${2:-$WINDOWS_SERVER_HOSTNAME}"
SERVERIP="${3:-$WINDOWS_SERVER_IP}"
echo '=== Hostname and networking ==='
hostnamectl --static
ip -4 address show
ip -4 route
nmcli -f IP4.DNS,IP4.DOMAIN device show
echo '=== Server DNS and ping ==='
getent ahostsv4 "${SERVER}.${DOMAIN_NAME}" || true
ping -c 2 "${SERVER}.${DOMAIN_NAME}" || true
echo '=== Reverse DNS lookup for server ==='
if command -v nslookup >/dev/null 2>&1; then
  nslookup "$SERVERIP" || true
else
  echo 'nslookup not installed.'
fi
