#!/usr/bin/env bash
# Prepare the separate Rocky Linux FTP server from the practice practical.
# Set hostname ftp-server.jensenhuang.com and obtain network settings via DHCP.
set -euo pipefail

if (( EUID != 0 )); then
  echo 'Run with sudo: sudo bash PartII-FTP/00-PrepareFTPServer.sh' >&2
  exit 1
fi

HOST_FQDN="${1:-ftp-server.jensenhuang.com}"
CONNECTION="${2:-}"

if [[ -z "$CONNECTION" ]]; then
  mapfile -t wired_connections < <(nmcli -t -f NAME,TYPE connection show | awk -F: '$2=="802-3-ethernet" {print $1}')
  if (( ${#wired_connections[@]} != 1 )); then
    echo 'Could not uniquely select an Ethernet connection.' >&2
    echo 'Run: nmcli connection show' >&2
    echo 'Then: sudo bash PartII-FTP/00-PrepareFTPServer.sh ftp-server.jensenhuang.com "CONNECTION NAME"' >&2
    exit 1
  fi
  CONNECTION="${wired_connections[0]}"
fi

nmcli -g connection.id connection show "$CONNECTION" >/dev/null || {
  echo "No saved NetworkManager connection named: $CONNECTION" >&2; exit 1;
}

printf 'Configuring hostname: %s\n' "$HOST_FQDN"
hostnamectl set-hostname "$HOST_FQDN"

printf 'Enabling DHCP on NetworkManager connection: %s\n' "$CONNECTION"
nmcli connection modify "$CONNECTION" \
  ipv4.method auto \
  ipv4.addresses '' \
  ipv4.gateway '' \
  ipv4.dns '' \
  ipv4.ignore-auto-dns no \
  ipv4.ignore-auto-routes no

printf 'Activating connection. Requires the Windows Server DHCP scope to exist.\n'
if ! nmcli connection up "$CONNECTION"; then
  echo 'NetworkManager could not activate the connection.' >&2
  echo 'Check the VMware LAN segment and Windows Server DHCP scope/authorization.' >&2
  exit 1
fi

printf '\n--- Hostname ---\n'
hostname
printf '\n--- IPv4 addresses ---\n'
ip -4 address show
printf '\n--- Default route ---\n'
ip -4 route show default
printf '\n--- DNS assigned to active device ---\n'
nmcli -f IP4.DNS device show

if ! ip -4 address show scope global | grep -q 'inet 192\.168\.82\.'; then
  echo 'WARNING: No 192.168.82.x address found. Verify the actual exam subnet.' >&2
fi
printf '\nPreparation finished. The FTP server still needs the vsftpd setup script.\n'
