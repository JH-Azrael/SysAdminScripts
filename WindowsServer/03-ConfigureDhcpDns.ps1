# Run on the domain controller AFTER the promotion reboot.
. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
if ($Config.PrefixLength -ne 24) { throw 'This script currently implements /24 reverse zones and scopes only. Review changes for a different prefix.' }
Import-Module ActiveDirectory,DhcpServer,DnsServer
$domain = Get-ADDomain
if ($domain.DNSRoot -ine $Config.DomainName) { throw "This server belongs to $($domain.DNSRoot), not $($Config.DomainName)." }
$serverFqdn = "$($Config.ServerName).$($Config.DomainName)"
$serverIP = $Config.ServerIP
$scopeID = $Config.NetworkPrefix
$known = @(Get-DhcpServerInDC -ErrorAction Stop)
if (-not ($known | Where-Object { $_.DnsName -ieq $serverFqdn -or $_.IPAddress -eq $serverIP })) {
    Add-DhcpServerInDC -DnsName $serverFqdn -IPAddress $serverIP
}
$scope = Get-DhcpServerv4Scope -ScopeId $scopeID -ErrorAction SilentlyContinue
if (-not $scope) {
    Add-DhcpServerv4Scope -Name "Exam-$($Config.DomainName)" -StartRange $Config.ScopeStart -EndRange $Config.ScopeEnd -SubnetMask '255.255.255.0' -LeaseDuration (New-TimeSpan -Hours $Config.LeaseHours) -State Active
} else {
    if ($scope.StartRange.IPAddressToString -ne $Config.ScopeStart -or $scope.EndRange.IPAddressToString -ne $Config.ScopeEnd) {
        throw 'Existing scope has a different range. Review it manually instead of changing a live scope.'
    }
    Set-DhcpServerv4Scope -ScopeId $scopeID -LeaseDuration (New-TimeSpan -Hours $Config.LeaseHours) -State Active
}
Set-DhcpServerv4OptionValue -ScopeId $scopeID -Router $Config.GatewayIP -DnsServer $Config.ServerIP -DnsDomain $Config.DomainName
Set-Service DHCPServer -StartupType Automatic
Start-Service DHCPServer -ErrorAction SilentlyContinue
$netOctets = $Config.NetworkPrefix.Split('.')
$reverseZone = "$($netOctets[2]).$($netOctets[1]).$($netOctets[0]).in-addr.arpa"
# Example: 192.168.82.0/24 => 82.168.192.in-addr.arpa
if (-not (Get-DnsServerZone -Name $reverseZone -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -NetworkId "$($Config.NetworkPrefix)/24" -ReplicationScope Domain -DynamicUpdate Secure
}
Set-ExamDnsRecord -HostName $Config.ServerName -IPAddress $Config.ServerIP -ZoneName $Config.DomainName -ReverseZone $reverseZone
Set-ExamDnsRecord -HostName $Config.GatewayName -IPAddress $Config.GatewayIP -ZoneName $Config.DomainName -ReverseZone $reverseZone
Write-Host 'DHCP and initial DNS setup complete. Configure clients, then run script 05 to register their actual leased IPs.'
Get-DhcpServerv4Scope -ScopeId $scopeID | Format-List
Get-DhcpServerv4OptionValue -ScopeId $scopeID | Format-Table
