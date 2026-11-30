$ErrorActionPreference = 'Stop'
$Config = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..\Config.psd1')
function Assert-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run this script in an elevated PowerShell window (Run as administrator).'
    }
}
function Get-LanAdapter {
    param([string]$AdapterAlias)
    if ($AdapterAlias) {
        $a = Get-NetAdapter -Name $AdapterAlias -ErrorAction Stop
        if ($a.Status -ne 'Up') { Write-Warning "Adapter '$AdapterAlias' is currently $($a.Status)." }
        return $a
    }
    $items = @(Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.HardwareInterface })
    if ($items.Count -ne 1) {
        Get-NetAdapter | Format-Table Name,Status,InterfaceDescription -AutoSize
        throw 'Could not uniquely identify the LAN adapter. Re-run with -AdapterAlias "YOUR_LAN_ADAPTER".'
    }
    return $items[0]
}
function Confirm-Config {
    Write-Host "Domain: $($Config.DomainName)  Server: $($Config.ServerName) ($($Config.ServerIP))  Gateway: $($Config.GatewayIP)"
    Write-Host "Network: $($Config.NetworkPrefix)/$($Config.PrefixLength)  DHCP: $($Config.ScopeStart)-$($Config.ScopeEnd)"
    $answer = Read-Host 'Do these values match your assignment? Type YES to continue'
    if ($answer -cne 'YES') { throw 'Stopped. Edit Config.psd1 and try again.' }
}
function Set-ExamDnsRecord {
    param([string]$HostName,[string]$IPAddress,[string]$ZoneName,[string]$ReverseZone)
    $existing = @(Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $HostName -RRType A -ErrorAction SilentlyContinue)
    foreach ($record in $existing) {
        if ($record.RecordData.IPv4Address.IPAddressToString -ne $IPAddress) {
            Remove-DnsServerResourceRecord -ZoneName $ZoneName -InputObject $record -Force
        }
    }
    $match = @(Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $HostName -RRType A -ErrorAction SilentlyContinue |
        Where-Object { $_.RecordData.IPv4Address.IPAddressToString -eq $IPAddress })
    if (-not $match) { Add-DnsServerResourceRecordA -ZoneName $ZoneName -Name $HostName -IPv4Address $IPAddress }
    # Reverse zone is derived from the /24 network used by this practical.
    $octets = $IPAddress.Split('.')
    $ptrLabel = $octets[3]
    $fqdn = "$HostName.$ZoneName."
    $ptrs = @(Get-DnsServerResourceRecord -ZoneName $ReverseZone -Name $ptrLabel -RRType PTR -ErrorAction SilentlyContinue)
    foreach ($record in $ptrs) {
        if ($record.RecordData.PtrDomainName.TrimEnd('.') -ine $fqdn.TrimEnd('.')) {
            Remove-DnsServerResourceRecord -ZoneName $ReverseZone -InputObject $record -Force
        }
    }
    $matchingPtr = @(Get-DnsServerResourceRecord -ZoneName $ReverseZone -Name $ptrLabel -RRType PTR -ErrorAction SilentlyContinue |
        Where-Object { $_.RecordData.PtrDomainName.TrimEnd('.') -ieq $fqdn.TrimEnd('.') })
    if (-not $matchingPtr) { Add-DnsServerResourceRecordPtr -ZoneName $ReverseZone -Name $ptrLabel -PtrDomainName $fqdn }
    Write-Host "A/PTR OK: $fqdn = $IPAddress"
}
