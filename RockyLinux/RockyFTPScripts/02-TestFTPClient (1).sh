#!/usr/bin/env bash
# Lab 05, Activity 3: test FTP logins from the assigned Linux client.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo 'Usage: bash 02-TestFTPClient.sh FTP_SERVER_FQDN_OR_IP' >&2
  echo 'Example: bash 02-TestFTPClient.sh ftp-server.jensenhuang.com' >&2
  exit 1
fi
server=$1

sudo dnf install -y lftp
hostname
whoami
date

echo
printf 'First, test the named account. Enter its password at the lftp prompt.\n'
printf 'At the lftp prompt, run: ls -a  ;  get welcome.txt  ;  exit\n'
read -r -p 'Press Enter to open the galileo FTP session... ' _
lftp -u galileo "ftp://$server"

echo
printf 'Next, test anonymous access. Enter a bogus email address if prompted for a password.\n'
printf 'At the lftp prompt, run: ls -a  ;  exit\n'
read -r -p 'Press Enter to open the anonymous FTP session... ' _
lftp -u anonymous "ftp://$server"

echo 'Check that both directory listings worked and that welcome.txt was downloaded.'
