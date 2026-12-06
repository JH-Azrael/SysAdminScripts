
# 02-PromoteDomain.ps1
# Windows Server 2025 - Active Directory Domain Promotion
# Run AFTER 01-PrepareServer.ps1 and any required restart.

. "$PSScriptRoot\Common.ps1"

Assert-Administrator
Confirm-Config

# 1. Verify hostname
if ($env:COMPUTERNAME -ine $Config.ServerName) {
    throw "Incorrect hostname. Expected $($Config.ServerName). Run script 01 and restart."
}

# 2. Check whether server is already a domain controller
$role = [int](Get-CimInstance Win32_ComputerSystem).DomainRole

if ($role -eq 4 -or $role -eq 5) {
    Import-Module ActiveDirectory

    $existingDomain = Get-ADDomain -ErrorAction Stop

    if ($existingDomain.DNSRoot -ine $Config.DomainName) {
        throw "This server belongs to a different domain: $($existingDomain.DNSRoot)"
    }

    Write-Host "Domain $($Config.DomainName) already exists."
    Write-Host "Promotion is complete. Proceed to script 03."
    return
}

if ($role -ne 2) {
    throw "Unexpected DomainRole: $role. Server must be standalone before creating a new forest."
}

# 3. Verify static IP
$adapter = Get-LanAdapter

$ip = @(
    Get-NetIPAddress `
        -InterfaceIndex $adapter.ifIndex `
        -AddressFamily IPv4 |
    Where-Object {
        $_.IPAddress -eq $Config.ServerIP -and
        $_.PrefixLength -eq $Config.PrefixLength
    }
)

if (-not $ip) {
    throw "Incorrect server IP or subnet. Run 01-PrepareServer.ps1."
}

# 4. Verify DHCP is disabled on server adapter
$dhcp = (Get-NetIPInterface `
    -InterfaceIndex $adapter.ifIndex `
    -AddressFamily IPv4).Dhcp

if ($dhcp -ne 'Disabled') {
    throw "Server adapter must use a static IP, not DHCP."
}

# 5. Verify default gateway
$route = @(
    Get-NetRoute `
        -InterfaceIndex $adapter.ifIndex `
        -AddressFamily IPv4 `
        -DestinationPrefix '0.0.0.0/0' `
        -ErrorAction SilentlyContinue |
    Where-Object { $_.NextHop -eq $Config.GatewayIP }
)

if (-not $route) {
    throw "Default gateway is incorrect. Expected $($Config.GatewayIP)."
}

# 6. Verify DNS points to Windows Server
$dnsServers = @(
    (Get-DnsClientServerAddress `
        -InterfaceIndex $adapter.ifIndex `
        -AddressFamily IPv4).ServerAddresses
)

if ($dnsServers.Count -ne 1 -or
    $dnsServers[0] -ne $Config.ServerIP) {
    throw "DNS must point only to $($Config.ServerIP) before promotion."
}

# 7. Install required Windows Server roles
Import-Module ServerManager

$features = Install-WindowsFeature `
    -Name AD-Domain-Services,DNS,DHCP `
    -IncludeManagementTools

$features | Out-Host

if (-not $features.Success) {
    throw "Windows Server role installation failed."
}

# 8. Promote Windows Server
Import-Module ADDSDeployment

Write-Host "Pre-promotion checks passed."
Write-Host "Hostname: $($Config.ServerName)"
Write-Host "IP Address: $($Config.ServerIP)"
Write-Host "Gateway: $($Config.GatewayIP)"
Write-Host "Domain: $($Config.DomainName)"

$dsrmPassword = Read-Host `
    "Enter Directory Services Restore Mode password" `
    -AsSecureString

if ($dsrmPassword.Length -eq 0) {
    throw "A DSRM password is required."
}

Write-Warning "Windows Server will restart after successful promotion."

try {
    Install-ADDSForest `
        -DomainName $Config.DomainName `
        -InstallDNS:$true `
        -SafeModeAdministratorPassword $dsrmPassword `
        -Force `
        -ErrorAction Stop
}
catch {
    Write-Error "AD promotion failed: $($_.Exception.Message)"
    Write-Warning "Do not run script 03 until promotion succeeds."
    throw
}
