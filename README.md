# NSSA-221 Final Practical: Scripts and Instructions

This repository contains automation scripts and command-line reference files for the NSSA-221 final practical.

**Important:** Follow the assigned practical instructions. The values below are from the practice practical. If the actual exam assigns different settings, update `Config.psd1` before running the scripts.

## Practice Practical Configuration

| Device              | Hostname  | IP address     |
| ------------------- | --------- | -------------- |
| pfSense             | cuda      | 192.168.82.254 |
| Windows Server 2025 | hopper    | 192.168.82.1   |
| Windows 11          | geforce   | DHCP           |
| Rocky Linux         | blackwell | DHCP           |

- Domain: `jensenhuang.com`
- Subnet: `192.168.82.0/24`
- Subnet mask: `255.255.255.0`
- Gateway: `192.168.82.254`
- DNS server: `192.168.82.1`
- DHCP range: `192.168.82.11` to `192.168.82.200`
- DHCP lease duration: 8 hours
- Standard domain account: `gpu.user`
- Domain administrator: `gpu.admin`

---

# PART I: INFRASTRUCTURE (60 POINTS)

## Step 1: VMware and pfSense

Create four linked clones on `T:\`. Connect all guest machines to the same LAN segment.

### Configure pfSense VMware adapters

1. Open pfSense VM Settings.
2. Set Network Adapter 1 to NAT for WAN.
3. Set Network Adapter 2 to the shared LAN Segment.
4. Record the adapters' MAC addresses if needed to identify WAN and LAN.
5. Power on pfSense.

### Configure pfSense interfaces

From the pfSense console:

1. Select `1) Assign Interfaces`.
2. Answer No when prompted for VLAN configuration.
3. Assign WAN to the NAT adapter.
4. Assign LAN to the LAN Segment adapter.
5. Confirm the assignments.

Next:

1. Select `2) Set interface(s) IP address`.
2. Choose the LAN interface.
3. Enter `192.168.82.254`.
4. Enter subnet prefix `24`.
5. Leave the LAN without an upstream gateway.
6. Skip IPv6 configuration.
7. Do not enable the pfSense LAN DHCP server.

WAN should obtain its address automatically through VMware NAT.

### pfSense hostname

Required settings:

- Hostname: `cuda`
- Domain: `jensenhuang.com`
- FQDN: `cuda.jensenhuang.com`

Check the current hostname using pfSense console option `8) Shell`:

```sh
hostname
```

Configure the hostname and domain through the approved pfSense console or configuration method. DNS records on Windows Server do not change pfSense's actual hostname.

### Verify pfSense internet access

From the pfSense console, select `7) Ping host`.

Ping:

```text
8.8.8.8
```

Do not proceed until pfSense can reach the network as required.

---

## Step 2: Windows Server Initial Configuration

Machine: `hopper`

Open PowerShell as Administrator.

### Identify the adapter

```powershell
Get-NetAdapter
```

Our practice adapter was `Ethernet0`.

### Assign the static IP

```powershell
New-NetIPAddress -InterfaceAlias "Ethernet0" -IPAddress 192.168.82.1 -PrefixLength 24 -DefaultGateway 192.168.82.254
```

### Set temporary DNS for Git installation

Before Active Directory DNS is installed:

```powershell
Set-DnsClientServerAddress -InterfaceAlias "Ethernet0" -ServerAddresses 8.8.8.8
```

Verify:

```powershell
ipconfig /all
ping 192.168.82.254
ping 8.8.8.8
```

If Windows shows a `169.254.x.x` address, the correct static IP has not been configured.

---

## Step 3: Install Git on Windows Server

```powershell
winget install --id Git.Git -e --source winget
```

If Git installs but `git --version` is not recognized, either reopen PowerShell or run:

```powershell
$env:Path += ";C:\Program Files\Git\cmd"
```

Verify:

```powershell
git --version
```

Clone the repository:

```powershell
git clone https://github.com/JH-Azrael/SysAdminScripts.git
```

Enter it:

```powershell
cd SysAdminScripts
```

List the files:

```powershell
dir
```

### Git installation troubleshooting

If WinGet reports:

`Failed when opening source: data required by the source is missing`

Check DNS:

```powershell
Get-DnsClientServerAddress -InterfaceAlias "Ethernet0" -AddressFamily IPv4
```

If it returns `{}`, temporarily configure DNS:

```powershell
Set-DnsClientServerAddress -InterfaceAlias "Ethernet0" -ServerAddresses 8.8.8.8
```

Then retry the installation.

Resetting and updating WinGet sources did not resolve our practice issue because DNS was missing.

---

## Step 4: Configure Windows Server Scripts

Locate `Config.psd1`:

```powershell
Get-ChildItem -Recurse -Filter Config.psd1
```

Open it:

```powershell
notepad .\Config.psd1
```

Check the domain, hostnames, addresses, subnet, and DHCP range.

Before Active Directory promotion, restore the server's DNS setting:

```powershell
Set-DnsClientServerAddress -InterfaceAlias "Ethernet0" -ServerAddresses 192.168.82.1
```

### Script 01: Prepare Server

```powershell
.\WindowsServer\01-PrepareServer.ps1
```

Check the hostname, IP, gateway, and DNS.

Restart if the hostname changes.

### Script 02: Promote Domain Controller

```powershell
.\WindowsServer\02-PromoteDomain.ps1
```

Enter the Directory Services Restore Mode password when requested.

After promotion and restart, verify:

```powershell
Get-ADDomain
```

Expected domain:

```text
jensenhuang.com
```

**Promotion troubleshooting:** The earlier script incorrectly stopped when it detected the NTDS service. NTDS existing alone does not prove that domain controller promotion succeeded.

Check:

```powershell
(Get-CimInstance Win32_ComputerSystem).DomainRole
```

Values 4 or 5 indicate a domain controller.

If the promotion script has failed, inspect its error before retrying. The manual promotion command for this practice is:

```powershell
Install-ADDSForest -DomainName "jensenhuang.com" -InstallDNS
```

Do not proceed to DHCP configuration until promotion succeeds.

### Script 03: Configure DHCP and DNS

```powershell
.\WindowsServer\03-ConfigureDhcpDns.ps1
```

Verify the DHCP scope:

```powershell
Get-DhcpServerv4Scope
```

Expected:

- Scope ID: `192.168.82.0`
- Name: `jensenhuang.com`
- State: Active

Check DHCP authorization:

```powershell
Get-DhcpServerInDC
```

Expected server: `hopper.jensenhuang.com`

If no DHCP scope appears, investigate script 03 and DHCP configuration. Restarting Windows Server does not create a missing scope.

### Script 04: Create AD Users

```powershell
.\WindowsServer\04-CreateUsers.ps1
```

Create:

- `gpu.user`, standard Domain Users account
- `gpu.admin`, member of Domain Admins

Passwords must satisfy the domain password policy.

During practice, the policy was:

- Minimum length: 7
- Complexity: Enabled
- Password history: 24

Verify:

```powershell
Get-ADUser -Filter * | Select-Object SamAccountName
```

```powershell
Get-ADGroupMember "Domain Admins"
```

If an account is missing, investigate account creation before attempting group membership.

---

## Step 5: Windows 11 Configuration

Machine: `geforce`

Confirm that the VM is connected to the same LAN segment.

Open PowerShell as Administrator.

### Install Git and clone scripts

```powershell
winget install --id Git.Git -e --source winget
```

If Git is not recognized:

```powershell
$env:Path += ";C:\Program Files\Git\cmd"
```

```powershell
git clone https://github.com/JH-Azrael/SysAdminScripts.git
```

```powershell
cd SysAdminScripts
```

### Allow PowerShell scripts

Use the command employed during practice:

```powershell
Set-ExecutionPolicy Bypass
```

Confirm the prompt if necessary.

### Script 01: Prepare Windows Client

```powershell
.\WindowsClient\01-PrepareClient.ps1
```

Restart if the hostname changes.

Verify DHCP:

```powershell
ipconfig /all
```

Expected gateway: `192.168.82.254`

Expected DNS: `192.168.82.1`

### Script 02: Join Domain

```powershell
.\WindowsClient\02-JoinDomain.ps1
```

Use `gpu.admin@jensenhuang.com` when prompted for domain credentials.

Restart the Windows client.

### Verify Domain Sign-In

Sign in as:

```text
gpu.user@jensenhuang.com
```

Run:

```powershell
whoami /upn
```

Repeat with:

```text
gpu.admin@jensenhuang.com
```

### Script 03: Verify Windows Client

```powershell
.\WindowsClient\03-VerifyClient.ps1
```

### Windows Update Disabler Reference

Repository:

```powershell
git clone https://github.com/tsgrgo/windows-update-disabler.git
```

Cloning alone does not disable updates. Review the repository's instructions before running its contents. This is a separate troubleshooting resource, not an automatic part of the practical scripts.

---

## Step 6: Rocky Linux Configuration

Machine: `blackwell`

Check the network adapter:

```bash
nmcli device status
```

Our practice adapter was `ens160`.

Install Git:

```bash
sudo dnf install -y git
```

Clone the repository:

```bash
git clone https://github.com/JH-Azrael/SysAdminScripts.git
```

Enter it:

```bash
cd SysAdminScripts
```

### Script 01: Configure Rocky

```bash
sudo bash RockyLinux/01-configure-rocky.sh blackwell jensenhuang.com
```

If needed, supply the NetworkManager connection name as the third argument.

Check the assigned address:

```bash
ip -4 addr
```

Check NetworkManager:

```bash
nmcli device status
```

Check saved connections:

```bash
nmcli connection show
```

If the script reports:

`IP configuration could not be reserved`

Rocky was unable to obtain an address. Check whether Windows Server DHCP has an active scope and is authorized before changing Rocky's network settings.

### Script 02: Verify Rocky

```bash
bash RockyLinux/02-verify-rocky.sh jensenhuang.com hopper 192.168.82.1
```

Confirm connectivity:

```bash
ping -c 4 hopper.jensenhuang.com
```

---

## Step 7: Complete Windows Server DNS

Return to `hopper` after both clients have received their DHCP addresses.

### Inspect DHCP leases

```powershell
Get-DhcpServerv4Lease -ScopeId 192.168.82.0
```

If two leases share a hostname, compare the active client's IP and MAC address with the lease Client IDs before deleting anything.

To remove a confirmed obsolete lease:

```powershell
Remove-DhcpServerv4Lease -IPAddress OLD_IP
```

### Script 05: Register Client DNS Records

```powershell
.\WindowsServer\05-RegisterClientDns.ps1
```

### Script 06: Verify Windows Server

```powershell
.\WindowsServer\06-VerifyServer.ps1
```

### Final DNS and Connectivity Checks

On Windows Server:

```powershell
nslookup cuda.jensenhuang.com
nslookup 192.168.82.254
nslookup geforce.jensenhuang.com
nslookup blackwell.jensenhuang.com
ping geforce.jensenhuang.com
ping blackwell.jensenhuang.com
```

On Windows 11:

```powershell
nslookup hopper.jensenhuang.com
nslookup 192.168.82.1
```

### Fix Windows 11 Incoming Ping

If `hopper` cannot ping `geforce` despite correct DNS, check the firewall on `geforce`.

```powershell
Get-NetConnectionProfile
```

```powershell
Get-NetFirewallRule -Name FPS-ICMP4-ERQ-In | Select-Object Name,Enabled,Profile
```

If needed, enable the existing ICMPv4 inbound rule and include the Domain profile:

```powershell
Enable-NetFirewallRule -Name FPS-ICMP4-ERQ-In
```

```powershell
Set-NetFirewallRule -Name FPS-ICMP4-ERQ-In -Profile Domain,Private,Public
```

Then repeat the ping from `hopper`.

### Part I Completion

Before sign-off, verify that:

- All four VMs are on `T:\`.
- Hostnames and network settings are correct.
- AD DS, DNS, and DHCP function correctly.
- Both Windows domain accounts can sign in.
- Forward and reverse DNS work.
- Required connectivity checks succeed.

---

# PART II: FTP SERVER (20 POINTS)

Chosen activity: Configure and Test an FTP Server.

This section is based on Lab 5's FTP activity. Follow the actual exam instructions if the assigned settings differ.

## Step 1: Run FTP Server Setup

On the assigned Rocky Linux FTP server:

```bash
sudo bash PartII-FTP/01-SetupFTPServer.sh
```

The script is intended to:

1. Install `vsftpd`.
2. Create the required FTP account, `galileo`.
3. Prompt for its password.
4. Configure authenticated and anonymous access required by the lab.
5. Configure passive ports `30000–30100`.
6. Create `/var/ftp/welcome.txt`.
7. Configure the required firewall rules.
8. Start and enable `vsftpd`.

Keep the password you assign to `galileo` available for the FTP test.

## Step 2: Verify FTP Service

On the FTP server:

```bash
sudo systemctl status vsftpd
```

Check the configuration file:

```bash
sudo cat /etc/vsftpd/vsftpd.conf
```

## Step 3: Test FTP From the Client

Run on the Rocky Linux machine assigned as the FTP client:

```bash
bash PartII-FTP/02-TestFTPClient.sh SERVER_IP
```

Replace `SERVER_IP` with the actual FTP server IP address.

Test authenticated login using `galileo` and the password you assigned.

Typical FTP commands:

```text
ls -a
get welcome.txt
exit
```

Then test anonymous access as required by the lab.

Verify that the file downloads successfully and that directory listings work.

### FTP Troubleshooting

On the server:

```bash
sudo systemctl status vsftpd
```

```bash
sudo firewall-cmd --list-all
```

Check the FTP configuration:

```bash
sudo grep -E 'anonymous_enable|local_enable|pasv_' /etc/vsftpd/vsftpd.conf
```

FTP uses TCP port 21 for the control connection and the configured passive port range for data connections.

---

# PART III: BASH ONE-LINERS AND CRON (20 POINTS)

## Bash One-Liner Reference

Useful commands:

- `head -n 5 FILE`: First five lines
- `grep -i`: Case-insensitive matching
- `grep -v`: Exclude matching lines
- `cut -d: -f1`: Extract first colon-separated field
- `sort`: Sort lines
- `uniq -c`: Count adjacent repeated lines
- `sort -nr`: Sort numbers in descending order
- `wc -l`: Count lines
- `awk`: Process fields
- `sed`: Replace or transform text

### AWK Basics

- `$0`: Complete line
- `$1`, `$2`, `$3`: Fields
- `NF`: Number of fields
- `$i`: Field indicated by variable `i`
- `$(i+1)`: Field immediately after position `i`
- `&&`: Logical AND
- `>=`: Greater than or equal to
- `<=`: Less than or equal to
- `break`: Stop a loop

### Example: Inclusive Numeric Range

```bash
awk '$2 >= 10 && $2 <= 20 {print $0}' sample.txt
```

### Example: Find the Field After CMD

```bash
head -n 5 syslog.log | awk '{for (i=1; i<NF; i++) if ($i=="CMD") {print $3, $(i+1); break}}'
```

### Practice 1: Count Entries by Hour

```bash
awk '{split($3,t,":"); if (t[1]+0>=1 && t[1]+0<=3) print}' syslog.log | wc -l
```

### Practice 2: Failed Root Logins by Source Port

```bash
awk '/Failed password for root/ {for(i=1;i<NF;i++) if($i=="port" && $(i+1)>=20000 && $(i+1)<=30000) {for(j=1;j<NF;j++) if($j=="from") {print $3,$(j+1),$(i+1); break}; break}}' syslog.log
```

### Practice 3: Extract Invalid-User IP Addresses

```bash
awk '/Failed password for invalid user/ {for(i=1;i<NF;i++) if($i=="from") {print $(i+1); break}}' syslog.log
```

### Practice 4: Five Most Frequent Source IPs

```bash
awk '/Failed password for/ {for(i=1;i<NF;i++) if($i=="from") {print $(i+1); break}}' syslog.log | sort | uniq -c | sort -nr | head -n 5
```

### Practice 5: Filter Source Ports From 30000 to 40000

```bash
awk '/Failed password for/ {for(i=1;i<NF;i++) if($i=="port") {p=$(i+1); if(p>=30000 && p<=40000) print $3,p; break}}' syslog.log
```

These examples assume the supplied practice log's field layout. Check the actual file before using the same patterns on another log.

---

## Cron Scheduling

Cron format:

```text
MINUTE HOUR DAY MONTH WEEKDAY COMMAND
```

Field order:

1. Minute: 0–59
2. Hour: 0–23
3. Day of month: 1–31
4. Month: 1–12
5. Day of week: 0–7, Sunday is 0 or 7
6. Command to execute

### Scheduling Symbols

- `*`: Every possible value
- `*/5`: Every five units
- `1-5`: Range from 1 through 5
- `1,3,5`: Specific listed values

### Examples

Every minute:

```cron
* * * * * /usr/bin/bash /home/student/task.sh
```

Every five minutes:

```cron
*/5 * * * * /usr/bin/bash /home/student/task.sh
```

Every day at 2 AM:

```cron
0 2 * * * /usr/bin/bash /home/student/task.sh
```

Monday through Friday at 9 AM:

```cron
0 9 * * 1-5 /usr/bin/bash /home/student/task.sh
```

### Where to Put Cron Jobs

For a user cron job, edit that user's crontab:

```bash
crontab -e
```

View the installed entries:

```bash
crontab -l
```

For root's crontab:

```bash
sudo crontab -e
```

System-wide cron entries can also use `/etc/crontab` or files under `/etc/cron.d/`. These require an additional username field between the schedule and command.

Example system-wide format:

```cron
*/5 * * * * root /usr/bin/bash /path/script.sh
```

**Do not put the username field in an ordinary user crontab opened using `crontab -e`.**

### Verify Cron

```bash
sudo systemctl status crond
```

Test the command manually first.

For reliable execution, use full paths and redirect output:

```cron
*/5 * * * * /usr/bin/bash /home/student/task.sh >> /home/student/task.log 2>&1
```

- `>>`: Append standard output
- `2>&1`: Send standard error to the same destination

Check the log after the scheduled job runs.

---

# FINAL EXAM REMINDERS

- Use only the assigned exam settings.
- No web browsers or generative AI during the practical.
- Git command-line use has been approved by the instructor.
- Install software using the permitted operating-system package managers.
- Do not add configurations or features that the instructions do not require.
- Confirm each script succeeds before proceeding.
- Allow required restarts to finish.
- Verify the results rather than relying only on script completion messages.
- Request instructor sign-off for completed activitie

# NSSA-221 Part I Practical Scripts

These files automate **only Part I** (four machines, Active Directory, DHCP, DNS, domain join, verification). No Part II tasks, Bash one-liners, or cron jobs are included.

**Important:** These are preparation templates, not scripts tested on your class VMs. Test each stage on disposable linked clones before the exam. The values in `Config.psd1` are the instructor's **practice** values, not guaranteed exam settings. All Windows scripts must run in Windows PowerShell **as Administrator**. You are responsible for checking your actual assignment.

## Instructor practice settings

- Domain: `jensenhuang.com`
- pfSense: `cuda.jensenhuang.com`, LAN `192.168.82.254/24`, WAN DHCP on NAT, **LAN DHCP disabled**
- Windows Server 2025: `hopper.jensenhuang.com`, `192.168.82.1/24`, gateway `192.168.82.254`, DNS `192.168.82.1`
- Windows 11: `geforce.jensenhuang.com`, DHCP
- Rocky Linux: `blackwell.jensenhuang.com`, DHCP
- DHCP range: `192.168.82.11` to `192.168.82.200`, 8-hour lease
- AD accounts: `gpu.user` as a regular user, `gpu.admin` as a Domain Admin

## Download from Git (instructor-approved method)

Create a GitHub repository for this folder, then clone using a command line **on each VM** when it has working outbound internet:

```powershell
winget install --id Git.Git -e --source winget
git clone https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
cd YOUR-REPOSITORY
```

If `winget` or Git isn't available on Windows Server, test and confirm the approved installation method *before* the practical. GitHub hosting does not eliminate the need to verify networking/internet reachability. On Rocky:

```bash
sudo dnf install -y git
git clone https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
cd YOUR-REPOSITORY
```

Do not commit passwords, tokens or real credentials. The scripts prompt for account passwords.

## Execution order

1. **Manual:** Restart BENCH, clean T:, create linked clones on T:, connect the three guests and pfSense LAN to the same VMware LAN segment; connect pfSense WAN to lab NAT. Configure pfSense LAN address, and **disable pfSense LAN DHCP**.
2. Edit `Config.psd1` with assigned values. These scripts implement a **/24** subnet, like the supplied practice; other prefix lengths require manual adaptation.
3. On Windows Server, run `WindowsServer\01-PrepareServer.ps1` (specify `-AdapterAlias 'Ethernet0'` if there are multiple up adapters). **Reboot if renamed**.
4. On Windows Server, run `WindowsServer\02-PromoteDomain.ps1`. Enter the DSRM password. **Domain controller promotion reboots the machine.**
5. On Windows Server after promotion, run `WindowsServer\03-ConfigureDhcpDns.ps1` and `WindowsServer\04-CreateUsers.ps1`.
6. On Windows 11, run `WindowsClient\01-PrepareClient.ps1`; **reboot if renamed**. Then run `WindowsClient\02-JoinDomain.ps1` and enter `gpu.admin@jensenhuang.com` credentials (or assigned equivalent). **Reboot after joining**.
7. On Rocky Linux, run `sudo bash RockyLinux/01-configure-rocky.sh blackwell jensenhuang.com` (adjust arguments). If multiple active connections, specify the NetworkManager connection name as the **third** argument.
8. Back on Windows Server, run `WindowsServer\05-RegisterClientDns.ps1` **after both clients have DHCP leases**. If hostname data in leases is missing, inspect `Get-DhcpServerv4Lease -ScopeId 192.168.82.0`, then pass verified `-WindowsIP` and `-LinuxIP` explicitly. This script registers both A and PTR records, along with records for server/pfSense created in script 03.
9. Run `WindowsServer\06-VerifyServer.ps1`, `WindowsClient\03-VerifyClient.ps1`, and `bash RockyLinux/02-verify-rocky.sh jensenhuang.com hopper 192.168.82.1`.
10. **Manual:** Sign in as **both** AD users on Windows 11, run `whoami /upn` for each, demonstrate the standard user's account, check computer account in AD, and have instructor sign off.

You can run Windows PowerShell scripts from their relative paths in the cloned repository:

```powershell
.\WindowsServer\01-PrepareServer.ps1
.\WindowsServer\02-PromoteDomain.ps1
.\WindowsServer\03-ConfigureDhcpDns.ps1
.\WindowsServer\04-CreateUsers.ps1
.\WindowsServer\05-RegisterClientDns.ps1
.\WindowsServer\06-VerifyServer.ps1
```

For Windows 11 use the `WindowsClient` folder instead.

If local PowerShell execution policy blocks a script, check `Get-ExecutionPolicy -List` and follow the instructor's approved procedure; do not change institutional policy without permission.

## What these scripts intentionally do NOT do

- Create VMware linked clones or configure pfSense: those remain manual.
- Guess DHCP leases or blindly assign static client IPs: the assignment requires the *actual* DHCP addresses.
- Skip reboot or sign-in checks.
- Set up anything for Part II or III.

## Verify before sign-off

- All four linked clones saved on T: and connected to the right VM network.
- Windows Server hostname, static IP, gateway and own DNS address correct.
- AD DS, DNS, DHCP installed; forest/domain correct and scope authorized/active.
- pfSense DHCP disabled; both clients get address, DNS, gateway via **Windows DHCP**.
- Forward A and reverse PTR records resolve for cuda, hopper, geforce, blackwell.
- `gpu.admin` is a Domain Admin and `gpu.user` is not.
- Windows 11 joined to domain; both users can sign in, `whoami /upn` correct.
- Cross-machine pings and `nslookup 192.168.82.1` successful.
