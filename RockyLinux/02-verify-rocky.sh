#!/usr/bin/env bash
set -euo pipefail
DOMAIN="${1:-jensenhuang.com}"
SERVER="${2:-hopper}"
SERVERIP="${3:-192.168.82.1}"
echo '=== Hostname and networking ==='
hostnamectl --static
ip -4 address show
ip route
nmcli -f IP4.DNS,IP4.DOMAIN device show
echo '=== DNS and ping ==='
getent ahostsv4 "${SERVER}.${DOMAIN}" || true
ping -c 2 "${SERVER}.${DOMAIN}" || true
echo '=== Reverse DNS ==='
if command -v nslookup >/dev/null 2>&1; then nslookup "$SERVERIP" "$SERVERIP"; else echo 'nslookup not installed; use getent/host if available.'; fi
