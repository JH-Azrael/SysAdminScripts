# Run after Windows client hostname is correct and DHCP/DNS are working.
$ErrorActionPreference = 'Stop'
$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot '..\Config.psd1')
$principal = [Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
if ($env:COMPUTERNAME -ine $config.WindowsClientName) { throw "Restart after renaming this client to $($config.WindowsClientName)." }
$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.PartOfDomain) { throw "Computer is already domain-joined to $($cs.Domain)." }
$dc = Resolve-DnsName "$($config.ServerName).$($config.DomainName)" -Type A -ErrorAction Stop
if (-not ($dc | Where-Object { $_.IPAddress -eq $config.ServerIP })) { throw 'Domain controller DNS address is not as expected.' }
Write-Host "Joining $($config.DomainName). Use $($config.AdminUser)@$($config.DomainName) credentials."
$cred = Get-Credential -UserName "$($config.AdminUser)@$($config.DomainName)" -Message 'Domain join credentials'
Add-Computer -DomainName $config.DomainName -Credential $cred -ErrorAction Stop
Write-Warning 'DOMAIN JOIN COMPLETE. Restart this Windows 11 computer, then sign in as BOTH exam accounts.'
