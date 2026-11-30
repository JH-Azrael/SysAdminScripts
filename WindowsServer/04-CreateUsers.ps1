. "$PSScriptRoot\Common.ps1"
Assert-Administrator
Confirm-Config
Import-Module ActiveDirectory
$domain = Get-ADDomain
if ($domain.DNSRoot -ine $Config.DomainName) { throw 'Domain mismatch.' }
$standardPassword = Read-Host "Password for $($Config.StandardUser)" -AsSecureString
$adminPassword = Read-Host "Password for $($Config.AdminUser)" -AsSecureString
foreach ($user in @(@{Name=$Config.StandardUser;Password=$standardPassword},@{Name=$Config.AdminUser;Password=$adminPassword})) {
    $existing = Get-ADUser -Identity $user.Name -ErrorAction SilentlyContinue
    if (-not $existing) {
        New-ADUser -Name $user.Name -SamAccountName $user.Name -UserPrincipalName "$($user.Name)@$($Config.DomainName)" -AccountPassword $user.Password -Enabled $true -Path $domain.UsersContainer
    } else {
        Set-ADAccountPassword -Identity $user.Name -NewPassword $user.Password -Reset
        Enable-ADAccount -Identity $user.Name
        Set-ADUser -Identity $user.Name -UserPrincipalName "$($user.Name)@$($Config.DomainName)"
    }
}
Add-ADGroupMember -Identity 'Domain Admins' -Members $Config.AdminUser -ErrorAction Stop
# Ensure standard account is NOT in Domain Admins.
if (Get-ADGroupMember -Identity 'Domain Admins' | Where-Object SamAccountName -EQ $Config.StandardUser) {
    Remove-ADGroupMember -Identity 'Domain Admins' -Members $Config.StandardUser -Confirm:$false
}
Get-ADUser -Identity $Config.StandardUser -Properties Enabled,UserPrincipalName | Select-Object SamAccountName,Enabled,UserPrincipalName
Get-ADUser -Identity $Config.AdminUser -Properties Enabled,UserPrincipalName | Select-Object SamAccountName,Enabled,UserPrincipalName
Get-ADGroupMember 'Domain Admins' | Where-Object SamAccountName -EQ $Config.AdminUser | Select-Object Name,SamAccountName
