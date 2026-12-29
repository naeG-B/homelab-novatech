# Phase 1: Foundation (Windows Server, AD DS, DNS, DHCP & Automation)

## 1. Environment Specifications

- **VM Name:** DC-01
- **OS:** Windows Server 2022 Standard Evaluation (Desktop Experience)
- **RAM:** 2560 MB (2.5 GB)
- **vCPU:** 2 Cores
- **Disk:** 50 GB (Dynamic)
- **Network Mode:** NAT Network (`Rede-Corporativa`)
- **IP Address:** 192.168.10.2 /24
- **Gateway:** 192.168.10.1
- **DNS:** 127.0.0.1 (Loopback)
- **Domain:** novatech.local
- **NetBIOS Name:** NOVATECH
- **Static Client IP (CL-01):** `192.168.10.50` — assigned in the operating system, outside the DHCP pool

> ℹ️ **Localization Note:** Object identifiers (OUs, AD Groups, and SMB directories) are named using local Portuguese department conventions (`Financeiro`, `RH`, `TI`, `Vendas`, `Publico`) to simulate a regional subsidiary deployment, while technical documentation adheres to international English standards. The provisioning dataset follows the same local convention and is stored as `usuarios-novatech.csv`.

## 2. Step 1: VM Provisioning & OS Installation

- Configured a dedicated NAT Network (`Rede-Corporativa`) with range `192.168.10.0/24` on VirtualBox.
- Created VM `DC-01` with 2 vCPUs and 2.5 GB RAM.
- Installed Windows Server 2022 Standard Evaluation with Desktop Experience (GUI).

![VirtualBox VM Hardware Specifications](../screenshots/f1-01-vm-specs.png)

## 3. Step 2: Server Identity & Static IP Configuration

- Renamed the server hostname to `DC-01`.
- Configured static IPv4 address parameters on the primary network adapter:
  - **IP Address:** `192.168.10.2`
  - **Subnet Mask:** `255.255.255.0`
  - **Default Gateway:** `192.168.10.1`
  - **Primary DNS:** `127.0.0.1` (Loopback for local DNS role)

### Evidence & Documentation

![Static IP Configuration](../screenshots/f1-02-ip-static.png)

- **Figure 1.1:** Static IPv4 address and DNS server assignment.

![Server Hostname and Workgroup Configuration](../screenshots/f1-03-server-identity.png)

- **Figure 1.2:** Server hostname changed to DC-01.

## 4. Step 3: Active Directory Domain Services (AD DS) & Forest Creation

- Installed the Active Directory Domain Services (AD DS) and DNS Server roles on `DC-01`.
- Promoted the server to a Primary Domain Controller, initializing a new Active Directory forest named `novatech.local`.
- Configured Directory Services Restore Mode (DSRM) credentials and confirmed NetBIOS domain name assignment as `NOVATECH`.
- **Forest & Domain Functional Level:** `Windows Server 2016`

  This level was selected intentionally instead of raising it to the maximum supported by Windows Server 2022. Every capability used across the project (fine-grained password policies, group Managed Service Accounts, modern AD audit hooks) is already available at the 2016 level, so a higher functional level would add no functional value to a single-domain, single-DC lab. Keeping the level at 2016 also preserves downgrade/rollback flexibility and broad client compatibility, which is the documented trade-off for this environment.

![AD Forest and Domain Functional Level at Windows Server 2016](../screenshots/f1-11-functional-level.png)

  **Figure 1.10** Functional-level evidence: run `Get-ADForest -Identity novatech.local | Select-Object ForestMode` and `Get-ADDomain -Identity novatech.local | Select-Object DomainMode` (or a screenshot of the domain properties showing Windows Server 2016), confirming the deliberate 2016 baseline described above.

- Validated automatic DNS zone creation and Global Catalog (GC) designation.

### Evidence & Documentation

![AD DS Role Installation Wizard](../screenshots/f1-04-add-roles.png)

- **Figure 1.3:** Completion of the AD DS role installation wizard.

![Domain Context Logon Prompt](../screenshots/f1-05-domain-logon.png)

- **Figure 1.4:** Server login prompt reflecting the domain context (`NOVATECH\Administrator`).

![Server Manager Roles Dashboard](../screenshots/f1-06-server-roles.png)

- **Figure 1.5:** Server Manager dashboard confirming active AD DS and DNS operational states.

## 5. Step 4: Active Directory User & OU Automation via PowerShell

- Designed an automated user provisioning script using PowerShell (`create-users.ps1`) and a structured CSV data source (`usuarios-novatech.csv`).
- Automated organizational structure creation by dynamically provisioning Organizational Units (OUs) based on corporate departments (`TI`, `RH`, `Financeiro`, `Vendas`).
- Configured user account attributes including:
  - SAM Account Names
  - User Principal Names (UPNs), formatted as `<user>@novatech.local`
  - Job titles
  - Department tags
  - Temporary default passwords
  - Forced password reset on first logon (`ChangePasswordAtLogon`)

### Post-Provisioning Validation

The following PowerShell checks were used to confirm that OUs, user objects, DNS integration, and core services were correctly provisioned:

```powershell
Get-WindowsFeature -Name AD-Domain-Services, DNS, DHCP
Get-Service DNS, DhcpServer
(Get-ADDomain).DNSRoot
(Get-ADDomainController).IsGlobalCatalog
Get-DnsServerForwarder
Get-DhcpServerv4Scope | Select-Object Name, State, StartRange, EndRange
```

Expected validation outcomes:

- AD DS, DNS, and DHCP roles installed.
- DNS and DHCP Server services running.
- Domain DNS root resolves to `novatech.local`.
- DC-01 is recognized as a Global Catalog server.
- External DNS forwarder is configured.
- DHCP scope `Corporate-LAN` is active.

### Evidence & Documentation

![PowerShell Script Execution for User and OU Provisioning](../screenshots/f1-07-ps-script-execution.png)

- **Figure 1.6:** Execution output of the PowerShell provisioning script confirming OU and user account creation.

![Active Directory Users and Computers showing Departmental OUs](../screenshots/f1-08-aduc-ous.png)

- **Figure 1.7:** Active Directory Users and Computers (`dsa.msc`) displaying the newly generated OUs and populated user objects.

## 6. Step 5: DHCP Server & DNS Forwarder Configuration

- Installed and authorized the DHCP Server role on `DC-01` within Active Directory.
- Created and activated a primary IPv4 scope named `Corporate-LAN`:
  - **Network ID:** `192.168.10.0/24`
  - **Dynamic Distribution Range:** `192.168.10.51` to `192.168.10.150`
  - **Excluded IP:** `192.168.10.50` (kept outside the dynamic range; statically assigned on `CL-01`)
  - **Subnet Mask:** `255.255.255.0`
- Provisioned essential DHCP Scope Options for network clients:
  - **Option 003 (Router / Default Gateway):** `192.168.10.1`
  - **Option 006 (DNS Servers):** `192.168.10.2` (`DC-01`)
  - **Option 015 (DNS Domain Name):** `novatech.local`
- **DNS External Forwarders:** Configured Google Public DNS (`8.8.8.8`) as external forwarder in DNS Manager (`dnsmgmt.msc`) to allow internal domain clients to resolve public internet domains while maintaining local Active Directory name resolution.

![DNS External Forwarder Configuration](../screenshots/f1-12-dns-forwarder.png)

**Figure 1.11** Active forwarder evidence: `Get-DnsServerForwarder` showing `8.8.8.8` — the exact configuration the security note above critiques as a lab-only convenience.


  > ⚠️ **DNS forwarder security note:** Google Public DNS (`8.8.8.8`) was used as the external forwarder to keep Internet name resolution simple in the lab. This is a convenience choice, not a production recommendation: an external forwarder leaks internal query patterns to a third-party resolver and bypasses corporate DNS filtering and logging. In a hardened environment, external forwarding should be restricted to approved internal or managed resolvers, with encrypted DNS transport (e.g., DoH/DoT) where supported, and paired with query logging so that Phase 4 can correlate suspicious name-resolution activity.

![CL-01 Static IP Configuration outside DHCP Pool](../screenshots/f1-13-cl01-ipconfig.png)

  **Figure 1.12** Client addressing evidence: the `CL-01` `ipconfig /all` output showing `DHCP Enabled: No`, IPv4 `192.168.10.50`, and `DNS Servers: 192.168.10.2`.
  

  > ℹ️ **IP planning note (CL-01):** `192.168.10.50` is intentionally outside the dynamic distribution range (`192.168.10.51`–`192.168.10.150`) and was assigned **statically in the operating system** of the client (confirmed via `ipconfig /all` showing `DHCP Enabled: No`). This guarantees a stable, predictable endpoint address for domain-join and GPO validation without competing with the DHCP pool. The client's DNS is pointed at `192.168.10.2` (the Domain Controller), so internal name resolution for `novatech.local` is handled by AD-integrated DNS rather than by external forwarders — a deliberate design that keeps domain traffic inside the lab and makes the Phase 4 SIEM able to correlate client authentication against the DC's logs.

### Evidence & Documentation

![DHCP New Scope Wizard Completion](../screenshots/f1-09-dhcp-scope-wizard.png)

- **Figure 1.8:** Successful completion of the New Scope Wizard on DC-01.

![DHCP Scope Options Configuration](../screenshots/f1-10-dhcp-scope-options.png)

- **Figure 1.9:** DHCP console (`dhcpmgmt.msc`) displaying active Corporate-LAN scope and options.

## 7. Troubleshooting & Lessons Learned

### Issue 1: PowerShell Script Execution Policy Restriction

- **Symptom:** Running `.\create-users.ps1` was blocked with an execution policy error.
- **Root Cause:** Default Windows Server PowerShell execution policy restricts untrusted local script execution.
- **Resolution:** Temporarily set execution policy to `RemoteSigned` for the administrative session:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope Process
```

`RemoteSigned` was chosen over `Unrestricted` or `Bypass` to maintain a minimum security baseline — it still requires signature validation for scripts downloaded from external sources, while allowing locally created unsigned scripts (like this one) to execute.

### Issue 2: Clipboard & Guest Integration on Initial Setup

- **Symptom:** Inability to copy/paste configuration files and scripts directly into the guest VM filesystem.
- **Root Cause:** VirtualBox Guest Additions drivers were missing, disabling bidirectional shared clipboard functionality.
- **Resolution:** Mounted `VBoxGuestAdditions.iso` via VirtualBox optical drive, installed drivers on `DC-01`, and initiated system reboot. Alternatively, generated scripts directly using PowerShell stream redirectors (`Out-File -Encoding utf8`).

## 8. Phase 1 Completion Summary

Phase 1 establishes a fully functional, production-like infrastructure base:

- **Core Networking & Identity:** `DC-01` operates as the primary Domain Controller, Global Catalog, and DNS Server for `novatech.local`.
- **Automated IAM Baseline:** Organizational Units and user accounts provisioned through modular PowerShell scripts (`create-users.ps1`) backed by `usuarios-novatech.csv`.
- **Automated IP Addressing & Resolution:** DHCP server configured for dynamic IP assignment, with a statically assigned address for `CL-01` (outside the DHCP pool), and DNS forwarders ready for outbound internet traffic.
- **Security-Aware Automation:** Execution policy handling was performed using scoped `RemoteSigned` execution instead of globally weakening server security posture.
- **Single-DC baseline (documented limitation):** Phase 1 intentionally provisions one Domain Controller to fit the RAM budget. A production forest would require at least two DCs, site awareness, replication monitoring, and FSMO-role resilience; this gap is carried forward as a known trade-off rather than hidden.