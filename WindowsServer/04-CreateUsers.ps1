# NSSA-221 Practice Practical, Part I: required Active Directory users.
# Run on hopper after successful domain controller promotion.
. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
Import-Module ActiveDirectory -ErrorAction Stop

$domain = Get-ADDomain -ErrorAction Stop
if ($domain.DNSRoot -ine $Config.DomainName) {
    throw "Domain mismatch. Expected $($Config.DomainName), got $($domain.DNSRoot)."
}

function Ensure-PracticalUser {
    param([Parameter(Mandatory)][string]$UserName)

    $account = Get-ADUser -Filter { SamAccountName -eq $UserName } -ErrorAction Stop
    if (-not $account) {
        # Create the account first, then set its password. This makes it clear
        # whether account creation or password complexity caused a failure.
        New-ADUser -Name $UserName `
            -SamAccountName $UserName `
            -UserPrincipalName "$UserName@$($Config.DomainName)" `
            -Path $domain.UsersContainer `
            -ErrorAction Stop
        $account = Get-ADUser -Identity $UserName -ErrorAction Stop
        Write-Host "Created $UserName."

        while ($true) {
            $password = Read-Host "Password for $UserName" -AsSecureString
            try {
                Set-ADAccountPassword -Identity $account -Reset `
                    -NewPassword $password -ErrorAction Stop
                break
            }
            catch {
                Write-Warning "Password was rejected for ${UserName}: $($_.Exception.Message)"
                Write-Host 'Enter a password that meets the domain policy.'
            }
        }
        Enable-ADAccount -Identity $account -ErrorAction Stop
    }
    else {
        Write-Host "$UserName already exists; keeping its existing password."
    }

    $verified = Get-ADUser -Identity $UserName -Properties Enabled,UserPrincipalName -ErrorAction Stop
    if (-not $verified.Enabled) {
        throw "$UserName is disabled. Set a valid password and enable this account before proceeding."
    }
    if ($verified.UserPrincipalName -ine "$UserName@$($Config.DomainName)") {
        Set-ADUser -Identity $UserName -UserPrincipalName "$UserName@$($Config.DomainName)" -ErrorAction Stop
        $verified = Get-ADUser -Identity $UserName -Properties Enabled,UserPrincipalName -ErrorAction Stop
    }
    Write-Host "Verified $($verified.UserPrincipalName) (enabled)."
}

Ensure-PracticalUser -UserName $Config.StandardUser
Ensure-PracticalUser -UserName $Config.AdminUser

$admins = @(Get-ADGroupMember -Identity 'Domain Admins' -ErrorAction Stop)
if ($admins.SamAccountName -notcontains $Config.AdminUser) {
    Add-ADGroupMember -Identity 'Domain Admins' -Members $Config.AdminUser -ErrorAction Stop
}

$admins = @(Get-ADGroupMember -Identity 'Domain Admins' -ErrorAction Stop)
if ($admins.SamAccountName -notcontains $Config.AdminUser) {
    throw "$($Config.AdminUser) was not added to Domain Admins."
}
if ($admins.SamAccountName -contains $Config.StandardUser) {
    throw "$($Config.StandardUser) is a Domain Admin, but must remain a standard user."
}
Write-Host "Verified $($Config.AdminUser) is a Domain Admin and $($Config.StandardUser) is not."
