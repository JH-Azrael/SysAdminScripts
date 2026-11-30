$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot '..\Config.psd1')
Write-Host '=== Identity (run this while signed in as EACH domain user) ==='
whoami /upn
Write-Host '=== Network ==='
ipconfig /all
Write-Host '=== Forward resolution ==='
nslookup "$($config.ServerName).$($config.DomainName)" $config.ServerIP
Write-Host '=== Reverse resolution ==='
nslookup $config.ServerIP $config.ServerIP
Write-Host '=== Connectivity ==='
ping -n 2 "$($config.ServerName).$($config.DomainName)"
