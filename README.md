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
