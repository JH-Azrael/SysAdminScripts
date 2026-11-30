# Run AFTER both clients have DHCP leases. Never guess client IPs.
param([string]$WindowsIP,[string]$LinuxIP)
. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
if ($Config.PrefixLength -ne 24) { throw 'This script currently supports /24 reverse zones only.' }
Import-Module DhcpServer,DnsServer
$netOctets = $Config.NetworkPrefix.Split('.')
$reverseZone = "$($netOctets[2]).$($netOctets[1]).$($netOctets[0]).in-addr.arpa"
$leases = @(Get-DhcpServerv4Lease -ScopeId $Config.NetworkPrefix -ErrorAction Stop)
function Find-LeaseIP([string]$hostname) {
    $matches = @($leases | Where-Object {
        $raw = [string]$_.HostName
        (($raw -split '\.')[0] -ieq $hostname) -and $_.AddressState -match '^Active'
    })
    if ($matches.Count -eq 1) { return $matches[0].IPAddress.IPAddressToString }
    if ($matches.Count -gt 1) { throw "Multiple active leases for $hostname. Specify the IP explicitly." }
    throw "No uniquely identified active lease for $hostname. Use Get-DhcpServerv4Lease -ScopeId $($Config.NetworkPrefix), then pass -WindowsIP or -LinuxIP."
}
if (-not $WindowsIP) { $WindowsIP = Find-LeaseIP $Config.WindowsClientName }
if (-not $LinuxIP) { $LinuxIP = Find-LeaseIP $Config.LinuxClientName }
foreach ($ip in @($WindowsIP,$LinuxIP)) {
    if (-not ($leases | Where-Object { $_.IPAddress.IPAddressToString -eq $ip -and $_.AddressState -match '^Active' })) {
        throw "IP $ip has no active lease in the configured scope. Check clients and DHCP first."
    }
}
if ($WindowsIP -eq $LinuxIP) { throw 'Both clients cannot use the same IP address.' }
Set-ExamDnsRecord -HostName $Config.WindowsClientName -IPAddress $WindowsIP -ZoneName $Config.DomainName -ReverseZone $reverseZone
Set-ExamDnsRecord -HostName $Config.LinuxClientName -IPAddress $LinuxIP -ZoneName $Config.DomainName -ReverseZone $reverseZone
Write-Host 'Client A and PTR records created or verified.'
