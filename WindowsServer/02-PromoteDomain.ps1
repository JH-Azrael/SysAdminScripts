# Installs roles, creates a NEW AD forest, and requires a reboot.
. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
if ($env:COMPUTERNAME -ine $Config.ServerName) { throw "Hostname must be $($Config.ServerName). Run script 01 and restart first." }
Import-Module ServerManager
Install-WindowsFeature -Name AD-Domain-Services,DNS,DHCP -IncludeManagementTools | Out-Host
Import-Module ADDSDeployment
if (Get-Service NTDS -ErrorAction SilentlyContinue) {
    throw 'NTDS service already exists. Do not try to create a second forest; inspect the current domain.'
}
$pwd = Read-Host 'Enter a Directory Services Restore Mode (DSRM) password' -AsSecureString
Write-Warning 'Domain controller promotion will reboot the server. After logging in, run script 03.'
Install-ADDSForest -DomainName $Config.DomainName -InstallDNS:$true -SafeModeAdministratorPassword $pwd -Force
