# Run as local administrator. If rename is needed, restart before script 02.
param([string]$AdapterAlias)
$ErrorActionPreference = 'Stop'
$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot '..\Config.psd1')
$principal = [Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
Write-Host "Practice client: $($config.WindowsClientName) | Domain: $($config.DomainName) | DHCP DNS: $($config.ServerIP)"
if ((Read-Host 'Type YES if config is correct') -cne 'YES') { throw 'Cancelled.' }
if ($AdapterAlias) { $nic = Get-NetAdapter -Name $AdapterAlias -ErrorAction Stop }
else {
    $choices = @(Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.HardwareInterface })
    if ($choices.Count -ne 1) { $choices | Format-Table; throw 'Select the LAN adapter with -AdapterAlias.' }
    $nic = $choices[0]
}
Set-NetIPInterface -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -Dhcp Enabled
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ResetServerAddresses
ipconfig /renew
if ($env:COMPUTERNAME -ine $config.WindowsClientName) {
    Rename-Computer -NewName $config.WindowsClientName -Force
    Write-Warning 'Restart Windows, then run 02-JoinDomain.ps1.'
} else { Write-Host 'Hostname correct. Proceed to 02-JoinDomain.ps1.' }
ipconfig /all
