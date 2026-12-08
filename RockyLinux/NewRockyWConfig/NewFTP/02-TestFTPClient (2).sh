#!/usr/bin/env bash
# Test FTP from EXISTING Rocky client using root Config.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Config.sh"
if (( $# > 1 )); then
  echo 'Usage: bash PartII-FTP/02-TestFTPClient.sh [SERVER_IP_OR_FQDN]' >&2
  exit 1
fi
server="${1:-${FTP_SERVER_ADDRESS:-}}"
if [[ -z "$server" ]]; then
  echo 'FTP server address is not configured.' >&2
  echo 'Find its IP on ftp-server: ip -4 addr' >&2
  echo 'Then run: bash PartII-FTP/02-TestFTPClient.sh ACTUAL_SERVER_IP' >&2
  echo 'Or set FTP_SERVER_ADDRESS in Config.sh.' >&2
  exit 1
fi
sudo dnf install -y lftp
hostname; whoami; date
echo
printf 'Named FTP login (%s). At lftp prompt: ls -a ; get welcome.txt ; exit\n' "$FTP_USERNAME"
read -r -p 'Press Enter to open named FTP session... ' _
lftp -u "$FTP_USERNAME" "ftp://$server"
echo
printf 'Anonymous FTP login. At lftp prompt: ls -a ; exit\n'
read -r -p 'Press Enter to open anonymous FTP session... ' _
lftp -u anonymous "ftp://$server"
echo 'To verify the download on this client, run: cat welcome.txt'
