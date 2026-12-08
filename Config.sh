#!/usr/bin/env bash
# NSSA-221 Rocky Linux settings. EDIT THIS FILE FOR EXAM-ASSIGNED VALUES.
# Keep Windows Config.psd1 consistent with these values.
DOMAIN='jensenhuang.com'
ROCKY_CLIENT_HOSTNAME='blackwell'
FTP_SERVER_HOSTNAME='ftp-server'
WINDOWS_SERVER_HOSTNAME='hopper'
WINDOWS_SERVER_IP='192.168.82.1'
# Leave blank to supply the actual FTP server DHCP IP as script 02's argument.
FTP_SERVER_ADDRESS=''
FTP_USERNAME='galileo'
FTP_PASSIVE_MIN=30000
FTP_PASSIVE_MAX=30100
