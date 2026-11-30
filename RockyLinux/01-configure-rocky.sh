#!/usr/bin/env bash
# Practice defaults; use arguments for different assigned hostnames/domains.
set -euo pipefail
HOSTNAME_SHORT="${1:-blackwell}"
DOMAIN="${2:-jensenhuang.com}"
FQDN="${HOSTNAME_SHORT}.${DOMAIN}"
if [[ "${EUID}" -ne 0 ]]; then echo 'Run with sudo.' >&2; exit 1; fi
printf 'Setting hostname %s and enabling IPv4 DHCP. Continue? (YES): ' "$FQDN"
read -r answer
[[ "$answer" == YES ]] || { echo 'Cancelled'; exit 1; }
mapfile -t CONNS < <(nmcli -t -f NAME,DEVICE connection show --active | awk -F: '$2 != "" && $2 != "lo" && $2 !~ /^docker/ {print $1}')
if [[ ${#CONNS[@]} -ne 1 ]]; then
    nmcli connection show --active
    echo 'Multiple/no active connections. Supply exact connection name as third argument.' >&2
    if [[ -z "${3:-}" ]]; then exit 1; fi
fi
CONN="${3:-${CONNS[0]:-}}"
[[ -n "$CONN" ]] || { echo 'No connection selected' >&2; exit 1; }
hostnamectl set-hostname "$FQDN"
nmcli connection modify "$CONN" ipv4.method auto ipv4.addresses '' ipv4.gateway '' ipv4.dns '' ipv4.dns-search "$DOMAIN" ipv4.ignore-auto-dns no
nmcli connection up "$CONN"
echo '=== DHCP address and DNS ==='
ip -4 address show
nmcli -f IP4.DNS,IP4.DOMAIN,IP4.GATEWAY device show
printf 'Check the DHCP server, gateway, and DNS above.\n'
