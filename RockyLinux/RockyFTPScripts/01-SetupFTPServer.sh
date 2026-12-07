#!/usr/bin/env bash
# Lab 05, Activity 3: configure plain FTP on the assigned Rocky Linux server.
set -euo pipefail

if (( EUID != 0 )); then
  echo 'Run as: sudo bash 01-SetupFTPServer.sh' >&2
  exit 1
fi

config=/etc/vsftpd/vsftpd.conf
backup=/etc/vsftpd/vsftpd.conf.bak

echo 'Installing vsftpd (Lab 05 Activity 3)...'
dnf install -y vsftpd

if [[ ! -f "$backup" ]]; then
  cp -a "$config" "$backup"
  echo "Saved original configuration to $backup"
else
  echo "Original configuration backup already exists: $backup"
fi

if ! id galileo >/dev/null 2>&1; then
  useradd -m galileo
  echo 'Created lab user galileo.'
else
  echo 'Lab user galileo already exists.'
fi

# The lab requires a password for galileo. No password is embedded in this script.
echo 'Enter a lab password for galileo when prompted:'
passwd galileo

# Change only the vsftpd settings explicitly listed in Lab 05 Activity 3.
# Replace existing directives and remove duplicate copies of those directives.
python3 - "$config" <<'PY'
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
    'pasv_min_port': '30000',
    'pasv_max_port': '30100',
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
firewall-cmd --permanent --add-port=30000-30100/tcp
firewall-cmd --reload

systemctl enable --now vsftpd
systemctl restart vsftpd

echo 'Checking FTP port 21:'
ss -ltnp 'sport = :21'
echo 'Server setup complete. Test both the galileo and anonymous logins using script 02 on a Linux client.'
