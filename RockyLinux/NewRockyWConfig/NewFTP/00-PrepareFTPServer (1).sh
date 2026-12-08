#!/usr/bin/env bash
# Prepare the separate FTP Rocky Linux clone using root Config.sh.
set -euo pipefail
if (( EUID != 0 )); then echo 'Run with sudo.' >&2; exit 1; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Config.sh"
HOST_FQDN="${1:-${FTP_SERVER_HOSTNAME}.${DOMAIN}}"
CONNECTION="${2:-}"
if [[ -z "$CONNECTION" ]]; then
  mapfile -t wired_connections < <(nmcli -t -f NAME,TYPE connection show | awk -F: '$2=="802-3-ethernet" {print $1}')
  if (( ${#wired_connections[@]} != 1 )); then
    nmcli connection show
    echo 'Cannot choose a unique Ethernet profile. Supply the profile as argument 2.' >&2
    exit 1
  fi
  CONNECTION="${wired_connections[0]}"
fi
nmcli -g connection.id connection show "$CONNECTION" >/dev/null
hostnamectl set-hostname "$HOST_FQDN"
nmcli connection modify "$CONNECTION" ipv4.method auto ipv4.addresses '' ipv4.gateway '' ipv4.dns '' ipv4.ignore-auto-dns no ipv4.ignore-auto-routes no
if ! nmcli connection up "$CONNECTION"; then
  echo 'DHCP activation failed. Check hopper DHCP scope and VMware LAN segment.' >&2
  exit 1
fi
echo '=== Hostname / IPv4 / default gateway / DNS ==='
hostname; ip -4 address show; ip -4 route show default; nmcli -f IP4.DNS device show
echo 'Write down the FTP server DHCP address; use it for DNS registration and client testing.'
