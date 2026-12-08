#!/usr/bin/env bash
# Configure existing Rocky client hostname and DHCP using root Config.sh.
set -euo pipefail
if (( EUID != 0 )); then echo 'Run with sudo.' >&2; exit 1; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Config.sh"
HOSTNAME_SHORT="${1:-$ROCKY_CLIENT_HOSTNAME}"
DOMAIN_NAME="${2:-$DOMAIN}"
FQDN="${HOSTNAME_SHORT}.${DOMAIN_NAME}"
CONN="${3:-}"
if [[ -z "$CONN" ]]; then
  mapfile -t CONNS < <(nmcli -t -f NAME,TYPE connection show | awk -F: '$2=="802-3-ethernet" {print $1}')
  if (( ${#CONNS[@]} != 1 )); then
    nmcli connection show
    echo 'Cannot choose a unique Ethernet profile. Supply its name as argument 3.' >&2
    exit 1
  fi
  CONN="${CONNS[0]}"
fi
printf 'Set hostname %s and enable DHCP on "%s"? Type YES: ' "$FQDN" "$CONN"
read -r answer
[[ "$answer" == YES ]] || { echo 'Cancelled'; exit 1; }
hostnamectl set-hostname "$FQDN"
nmcli connection modify "$CONN" ipv4.method auto ipv4.addresses '' ipv4.gateway '' ipv4.dns '' ipv4.dns-search "$DOMAIN_NAME" ipv4.ignore-auto-dns no
nmcli connection up "$CONN"
echo '=== Hostname / DHCP / DNS ==='
hostname; ip -4 address show; nmcli -f IP4.DNS,IP4.DOMAIN,IP4.GATEWAY device show
