#!/usr/bin/env bash
# Configure vsftpd on NEW Rocky FTP server; settings from root Config.sh.
set -euo pipefail
if (( EUID != 0 )); then echo 'Run with sudo.' >&2; exit 1; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/Config.sh"
[[ "$FTP_USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo 'Invalid FTP_USERNAME' >&2; exit 1; }
[[ "$FTP_PASSIVE_MIN" =~ ^[0-9]+$ && "$FTP_PASSIVE_MAX" =~ ^[0-9]+$ ]] || { echo 'Invalid passive port values' >&2; exit 1; }
(( FTP_PASSIVE_MIN >= 1024 && FTP_PASSIVE_MAX <= 65535 && FTP_PASSIVE_MIN <= FTP_PASSIVE_MAX )) || { echo 'Invalid passive port range' >&2; exit 1; }
config=/etc/vsftpd/vsftpd.conf
backup=/etc/vsftpd/vsftpd.conf.bak
echo 'Installing vsftpd...'
dnf install -y vsftpd
if [[ ! -f "$backup" ]]; then cp -a "$config" "$backup"; fi
if ! id "$FTP_USERNAME" >/dev/null 2>&1; then
  useradd -m "$FTP_USERNAME"
fi
printf 'Set the FTP password for %s:\n' "$FTP_USERNAME"
passwd "$FTP_USERNAME"
# Preserve the original Lab 5 directives; substitute configured passive ports.
python3 - "$config" "$FTP_PASSIVE_MIN" "$FTP_PASSIVE_MAX" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
settings = {
    'anonymous_enable': 'YES',
    'local_enable': 'YES',
    'write_enable': 'YES',
    'local_root': '/var/ftp',
    'local_umask': '022',
    'anon_upload_enable': 'NO',
    'xferlog_enable': 'YES',
    'xferlog_std_format': 'YES',
    'xferlog_file': '/var/log/xferlog',
    'pasv_enable': 'YES',
    'pasv_min_port': sys.argv[2],
    'pasv_max_port': sys.argv[3],
    'ssl_enable': 'NO',
}
seen = set()
out = []
for line in p.read_text().splitlines(keepends=True):
    stripped = line.strip()
    if stripped.startswith('#') or '=' not in stripped:
        out.append(line)
        continue
    key = stripped.split('=', 1)[0].strip()
    if key not in settings:
        out.append(line)
    elif key not in seen:
        out.append(f'{key}={settings[key]}\n')
        seen.add(key)
for key, val in settings.items():
    if key not in seen:
        out.append(f'{key}={val}\n')
p.write_text(''.join(out))
PY
echo 'FTP sample data' > /var/ftp/welcome.txt
chmod 644 /var/ftp/welcome.txt
firewall-cmd --permanent --add-service=ftp
firewall-cmd --permanent --add-port="${FTP_PASSIVE_MIN}-${FTP_PASSIVE_MAX}/tcp"
firewall-cmd --reload
systemctl enable --now vsftpd
systemctl restart vsftpd
echo '=== FTP listener ==='
ss -ltnp 'sport = :21'
printf 'FTP ready. Test %s and anonymous access from the Rocky client.\n' "$FTP_USERNAME"
