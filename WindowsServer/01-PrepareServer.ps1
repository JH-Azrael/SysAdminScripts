# Run BEFORE domain promotion. If renamed, restart and then run script 02.
param([string]$AdapterAlias)
. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
$a = Get-LanAdapter -AdapterAlias $AdapterAlias
Write-Host "Configuring LAN adapter: $($a.Name)"
Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -Dhcp Disabled
$existingIPs = @(Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -ne $Config.ServerIP -and $_.PrefixOrigin -ne 'WellKnown' })
foreach ($ip in $existingIPs) { Remove-NetIPAddress -InputObject $ip -Confirm:$false }
$target = Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -IPAddress $Config.ServerIP -ErrorAction SilentlyContinue
if (-not $target) {
    New-NetIPAddress -InterfaceIndex $a.ifIndex -IPAddress $Config.ServerIP -PrefixLength $Config.PrefixLength -DefaultGateway $Config.GatewayIP | Out-Null
} else {
    $route = Get-NetRoute -InterfaceIndex $a.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue
    if (-not ($route | Where-Object NextHop -EQ $Config.GatewayIP)) {
        foreach ($r in @($route)) { Remove-NetRoute -InputObject $r -Confirm:$false }
        New-NetRoute -InterfaceIndex $a.ifIndex -DestinationPrefix '0.0.0.0/0' -NextHop $Config.GatewayIP | Out-Null
    }
}
Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $Config.ServerIP
if ($env:COMPUTERNAME -ine $Config.ServerName) {
    Rename-Computer -NewName $Config.ServerName -Force
    Write-Warning 'RESTART REQUIRED: Restart-Computer, then run 02-PromoteDomain.ps1.'
} else { Write-Host 'Hostname already correct; proceed to 02-PromoteDomain.ps1.' }
Get-NetIPConfiguration -InterfaceIndex $a.ifIndex
