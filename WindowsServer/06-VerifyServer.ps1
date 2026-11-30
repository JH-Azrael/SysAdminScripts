. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Import-Module ActiveDirectory,DhcpServer,DnsServer
Write-Host '=== Domain ==='
Get-ADDomain | Select-Object DNSRoot,PDCEmulator
Write-Host '=== DHCP scope and leases ==='
Get-DhcpServerv4Scope -ScopeId $Config.NetworkPrefix | Format-Table
Get-DhcpServerv4Lease -ScopeId $Config.NetworkPrefix | Select-Object IPAddress,HostName,AddressState | Format-Table
Write-Host '=== AD accounts and joined client ==='
Get-ADUser $Config.StandardUser | Select-Object SamAccountName,Enabled
Get-ADUser $Config.AdminUser | Select-Object SamAccountName,Enabled
Get-ADComputer -Identity $Config.WindowsClientName -ErrorAction SilentlyContinue | Select-Object Name,DNSHostName
Write-Host '=== Forward and reverse DNS ==='
foreach ($hostName in @($Config.GatewayName,$Config.ServerName,$Config.WindowsClientName,$Config.LinuxClientName)) {
    $fqdn = "$hostName.$($Config.DomainName)"
    try {
        $a = Resolve-DnsName -Name $fqdn -Type A -Server $Config.ServerIP -ErrorAction Stop |
            Where-Object Type -EQ A | Select-Object -First 1
        Write-Host "$fqdn = $($a.IPAddress)"
        Resolve-DnsName -Name $a.IPAddress -Type PTR -Server $Config.ServerIP -ErrorAction Stop |
            Where-Object Type -EQ PTR | Select-Object Name,NameHost | Format-Table
    } catch { Write-Warning "DNS failed for ${fqdn}: $_" }
}
