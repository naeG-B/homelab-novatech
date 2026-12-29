# 🏢 NovaTech Corporate Infrastructure & Security Homelab

![Status](https://img.shields.io/badge/Status-Phase_3_Completed-brightgreen?style=for-the-badge)
![Next](https://img.shields.io/badge/Next-Phase_4_Wazuh_SIEM_In_Progress-purple?style=for-the-badge)
![Environment](https://img.shields.io/badge/Environment-VirtualBox_Lab-blue?style=for-the-badge)
![Architecture](https://img.shields.io/badge/Architecture-Windows_Server_2022_%7C_Active_Directory_%7C_AD_CS_%7C_Wazuh_SIEM-0078D4?style=for-the-badge)

An enterprise-grade hybrid laboratory designed to simulate realistic IT infrastructure deployment, Identity & Access Management (IAM) automation, network service configuration, security baselining, PKI readiness, and centralized security monitoring (Wazuh SIEM) for a modern corporate environment (NovaTech Corp).

> ℹ️ **Resource-conscious design and architecture evolution:** The lab was initially prototyped on `FS-01` with a single root share (`CompanyData`). Because the 16 GB host cannot reliably run three VMs at once, `FS-01` is kept offline during active validation, and the storage model was refined on `DC-01` into separate departmental shares under `C:\Shares` (Financeiro, RH, TI, Vendas, Publico), which simplify GPO drive mapping and Item-Level Targeting. The Certificate Authority (AD CS Enterprise Root CA) is also hosted on `DC-01` purely as a lab trade-off. These are documented engineering decisions, not recommended production designs: in production, file services and PKI should run on dedicated, isolated servers, and the SIEM (Wazuh) on hardened analytics infrastructure.

## 🎯 Executive Overview & Project Goals

This project demonstrates practical skills in systems administration, network engineering, operational security, PowerShell automation, and security monitoring. The infrastructure is built incrementally across four implementation phases, moving from foundational identity services to access control, policy enforcement/hardening, and threat detection.

The main objective is to model a small enterprise Windows environment with a security-focused lifecycle:

1. Build a trusted identity foundation.
2. Enforce least-privilege access using AGDLP/RBAC.
3. Automate configuration and hardening through GPOs (and establish an internal PKI root).
4. Monitor, correlate, and detect suspicious security events using a lightweight Wazuh SIEM on the client workstation.

## 🚀 Environment Requirements

| Component | Version / Spec |
| --- | --- |
| Hypervisor | VirtualBox 7.x |
| DC-01 | Windows Server 2022 Standard (Evaluation), Desktop Experience — AD DS, DNS, DHCP, AD CS (Enterprise Root CA), temporary SMB validation shares (`C:\Shares`), Wazuh agent (Phase 4) |
| FS-01 | Windows Server 2022 Standard (Evaluation) — initial file-server prototype (`CompanyData`); currently offline due to RAM constraints |
| CL-01 | Windows Server 2022 Standard (Evaluation) — domain-joined member server acting as client and Wazuh SIEM host (manager + dashboard, Phase 4) |
| Minimum Host RAM | 16 GB (VMs run 2 at a time, ~2.5 GB each) |
| Network Mode | VirtualBox NAT Network (`192.168.10.0/24`) |

## 🗺️ Lab Architecture

```text
                       ┌─────────────────────────────┐
                       │   VirtualBox NAT Network     │
                       │       192.168.10.0/24        │
                       └──────────────┬──────────────┘
                                      │
           ┌──────────────────────────┼──────────────────────────┐
           │                          │                          │
 ┌─────────┴─────────┐      ┌─────────┴─────────┐      ┌─────────┴─────────┐
 │       DC-01       │      │       FS-01       │      │       CL-01       │
 │ Domain Controller │      │    File Server    │      │  Domain Client +  │
 │ AD DS / DNS / DHCP│      │   Offline / RAM   │      │     SIEM Host     │
 │   AD CS Root CA   │      │    constraint     │      │     (planned)     │
 │  SMB: C:\Shares   │      │                   │      │                   │
 │  192.168.10.2     │      │   192.168.10.3    │      │   192.168.10.50   │
 └───────────────────┘      └───────────────────┘      └───────────────────┘
```


### Current Lab State vs Target Architecture

| Component | Target production-like design | Current lab state | Reason |
| --- | --- | --- | --- |
| File server | `FS-01` as dedicated file server | `FS-01` offline; `DC-01` hosts validation shares | 16 GB RAM host cannot reliably run three VMs simultaneously |
| Share model / path | Departmental shares with AGDLP | Initial `FS-01` prototype used a single `CompanyData` root; current `DC-01` validation uses separate shares under `C:\Shares` | Separate shares simplify GPO drive mapping and Item-Level Targeting |
| Certificate Authority | Dedicated, isolated CA server | Enterprise Root CA on `DC-01` (root established; no entity certificates issued yet) | No spare VM available; documented trade-off |
| SIEM | Dedicated hardened analytics server | Wazuh manager + dashboard on `CL-01`, Wazuh agents on `DC-01`/`CL-01` (in progress) | Avoid adding a third always-on VM |

## ✅ Roadmap

- ✅ **Phase 1:** Foundation (Windows Server, AD DS, DNS, DHCP & Automation) — COMPLETED
- ✅ **Phase 2:** Corporate File Sharing, Access Control & AGDLP Security Model — COMPLETED
- ✅ **Phase 3:** Group Policy Objects (GPOs), Automated Mapping, Security Baselines & PKI Root — COMPLETED
- 🔄 **Phase 4:** Wazuh SIEM on CL-01, Security Auditing & Threat Detection — IN PROGRESS

## 🛠️ Infrastructure Highlights & Phase Breakdown

### Phase 1: Identity & Infrastructure Base (DC-01)
- **Primary Domain Controller:** `DC-01.novatech.local` (`192.168.10.2`).
- **Core Services:** Active Directory Domain Services (AD DS), DNS Server (with external forwarders), and DHCP Server (`Corporate-LAN` scope).
- **Automated IAM:** Provisioned Organizational Units (`TI`, `RH`, `Financeiro`, `Vendas`) and domain user accounts using a modular PowerShell script (`create-users.ps1`) integrated with CSV data sourcing.

### Phase 2: File Sharing & AGDLP Security Architecture (FS-01 initial prototype / DC-01 active validation)
- `FS-01` was initially configured as the dedicated file server, with a root repository `C:\CompanyData` and a single SMB share named `CompanyData`.
- Due to the 16 GB RAM limit, `FS-01` is currently offline and active validation moved to `DC-01`.
- On `DC-01`, the model was refined into separate departmental shares under `C:\Shares` (Financeiro, RH, TI, Vendas, Publico), which make GPO drive mapping and Item-Level Targeting clearer.
- Share-level permission is `Everyone Full Control`; granular control is enforced at the NTFS file system level.
- **Pure AGDLP:** users belong to Global Groups (`GRP_<Dept>_RW`), nested into Domain Local Groups (`DL_<Dept>_Modify`), and NTFS permissions are assigned to the Domain Local Groups. This was confirmed on `DC-01` via `Get-Acl` (e.g. `NOVATECH\DL_Financeiro_Modify` on `C:\Shares\Financeiro`, `NOVATECH\Domain Users` read-only on `C:\Shares\Publico`).

### Phase 3: GPOs, Automated Drive Mapping, Security Baselines & PKI Root (current validation on DC-01)
- `GPO_DriveMapping_Policy` is linked to the domain root to automate network drive assignment at user logon.
- `P:` maps to `\\DC-01\Publico` for authenticated users; `F:` maps to `\\DC-01\Financeiro` exclusively for `NOVATECH\GRP_Financeiro_RW` via Item-Level Targeting. Drive-map preferences use the `Update` action, keeping mappings idempotent across logon cycles (validated in GPMC; see Phase 3 §2).
- Because `FS-01` is offline, active mappings point to temporary shares on `DC-01`; migration to `FS-01` requires only UNC path updates in Group Policy Preferences.
- `GPO_Security_Baseline` enforces account lockout thresholds and an interactive logon warning banner.
- An AD CS Enterprise Root CA was installed on `DC-01` to establish an internal PKI baseline integrated with Active Directory (validated via `certutil -CAInfo`). Hosting the CA on a domain controller is a documented lab trade-off (discouraged in production); certificate issuance for concrete use-cases is a future hardening step.
- **Troubleshooting Evidence:** Kerberos token refresh behavior, UNC path syntax correction, and drive letter collision resolution are documented as real engineering lessons.
- **Advanced Audit Policy baseline (via GPO):** minimum subcategories enabled on `GPO_Security_Baseline` (Credential Validation, Security Group Management, Logon, Account Lockout, File Share, Detailed File Share, Directory Service Access) to feed Phase 4 SIEM correlation.
- With the audit baseline active, the telemetry required by Phase 4 (4624/4625, 4740, 4776, 4728/4732/4756, 5140/5145, 4662) is now being generated on `DC-01` and `CL-01`; Phase 4 collects, indexes, and correlates these events in Wazuh, completing the prevention → detection lifecycle of this lab.

### Phase 4: Wazuh SIEM & Security Monitoring (CL-01)
- **Wazuh platform selection:** open-source SIEM/XDR chosen for its low RAM footprint (manager + dashboard fit the `CL-01` budget), native Windows agent, built-in rule engine with MITRE ATT&CK mapping, and first-class Windows event log collection — the natural consumer of the Phase 3 Advanced Audit Policy baseline.
- **Deployment topology:** Wazuh manager + dashboard on `CL-01`; Wazuh agents enrolled on `DC-01` (and `CL-01` itself), shipping Windows Security events over TLS (port 1514) — no additional VM required.
- **Security Event Collection:** Windows Security event logs from domain assets are collected and indexed for analysis.
- **Detection scenarios mapped to Phases 2–3 controls:** failed logons (4625), credential validation failures (4776), account lockouts (4740 — fired by the §3.1 lockout threshold), privileged group changes (4728/4732/4756 — protecting the Phase 2 AGDLP model), SMB share access (5140/5145 — monitoring the Phase 2 shares), and AD object access (4662).
- **Operational Visibility:** dashboards and alerts are used to correlate Phase 3 hardening controls with actual endpoint behavior.
- **Security Lifecycle:** this phase closes the project loop by moving from prevention and access control toward detection, monitoring, and incident visibility.

## 📂 Project Structure

```text
homelab-novatech/
├── docs/
│   ├── phase1-foundation.md          # Phase 1 technical documentation
│   ├── phase2-foundation.md          # Phase 2 technical documentation (AGDLP & SMB)
│   ├── phase3-foundation.md          # Phase 3 documentation (GPOs, Baselines & PKI Root)
│   └── phase4-siem-monitoring.md     # Phase 4 documentation (SIEM & Detection - planned)
├── screenshots/                      # Evidence artifacts and verification proofs
├── scripts/
│   ├── create-users.ps1              # Automated AD user & OU provisioning script
│   └── usuarios-novatech.csv         # Data source for identity provisioning
└── README.md                         # Main lab overview
```


## 📄 Phase Documentation Shortcuts

- 📘 [Phase 1 Walkthrough — Foundation](docs/phase1-foundation.md)
- 📗 [Phase 2 Walkthrough — File Sharing & AGDLP](docs/phase2-foundation.md)
- 📙 [Phase 3 Walkthrough — GPOs, Drive Mapping & Hardening](docs/phase3-foundation.md)
- 📕 [Phase 4 Walkthrough — Wazuh SIEM & Security Monitoring](docs/phase4-siem-monitoring.md) *(in progress)*
- ⚙️ [User Provisioning Script (PowerShell)](scripts/create-users.ps1)

## 🛡️ Key Skills Demonstrated

- **Identity & Access Management (IAM):** AD DS forest initialization, OU topology design, CSV-driven PowerShell automation, and domain user provisioning.
- **Enterprise Security Architecture:** AGDLP / RBAC implementation, Global Group to Domain Local Group nesting, NTFS inheritance control, and Principle of Least Privilege enforcement.
- **Group Policy Automation & Hardening:** Domain-level GPO linking, GPO Preferences for drive mapping, Item-Level Targeting, account lockout policy, and interactive logon banner deployment.
- **Public Key Infrastructure (PKI) readiness:** AD CS Enterprise Root CA installed and integrated with Active Directory, with CRL publication validated via `certutil -CAInfo`.
- **Network Services & Storage Infrastructure:** Static IPv4 configuration, SMB share deployment, DNS forwarders, DHCP scope options, and UNC path standardization.
- **Security Monitoring & SIEM (Wazuh):** Windows Security event collection via Wazuh agents, log analysis, failed authentication tracking, account lockout detection, MITRE ATT&CK-mapped detection rules, and basic threat-hunting visibility.
- **Systems Automation & Troubleshooting:** PowerShell ACL management, execution policy handling, VirtualBox integration troubleshooting, Kerberos token refresh diagnosis, and UTF-8 encoding remediation.

## ⚖️ Known Limitations & Engineering Trade-offs

This lab is intentionally designed around a 16 GB RAM host. The following constraints are documented as engineering decisions, not hidden gaps:

- `FS-01` was initially configured as the dedicated file server, but it is currently kept offline to preserve host memory.
- Temporary SMB shares are hosted on `DC-01` for active validation. In a production environment, file services should be separated from domain controllers.
- The share layout evolved from a single `CompanyData` root (initial `FS-01` prototype) to separate departmental shares under `C:\Shares` (current `DC-01` validation); this was a deliberate refinement to support per-department GPO mapping and ILT.
- The Certificate Authority runs on `DC-01` only because no dedicated VM is available under the RAM limit. In production, AD CS should be isolated from domain controllers, as a compromised CA can compromise the entire forest.
- The Wazuh SIEM (manager + dashboard) runs on `CL-01` instead of a dedicated analytics VM to avoid exceeding available RAM. In production, security monitoring platforms should run on isolated and hardened infrastructure.
- A single Domain Controller simplifies the lab, but production environments should include redundancy, backup DCs, site awareness, and stricter role separation.
- Migration from `DC-01` temporary shares back to `FS-01` will require updating UNC paths in Group Policy Preferences and revalidating NTFS/SMB permissions.

## 🧪 Validation Approach

Each phase includes practical validation using a combination of:

- GUI evidence from Server Manager, GPMC, File Explorer, Certification Authorities console, and Event Viewer.
- CLI evidence using commands such as `whoami /groups`, `gpresult /r`, `net use`, `net accounts`, `Get-SmbShare`, `Get-SmbShareAccess`, `Get-Acl`, and `certutil -CAInfo`.
- PowerShell automation reports and scripted provisioning outputs.
- Wazuh dashboards and security event correlation as Phase 4 progresses.

This approach demonstrates not only that the environment was built, but that it was tested, troubleshot, and verified from both administrative and end-user perspectives.

## 📚 References

- Microsoft. (n.d.). *Active Directory Certificate Services overview*. Microsoft Learn. https://learn.microsoft.com/windows-server/networking/certify/adcs-overview
- Microsoft. (n.d.). *Security considerations for AD CS*. Microsoft Learn. https://learn.microsoft.com/windows-server/networking/certify/security-considerations-for-ad-cs
- Microsoft. (n.d.). *Server Message Block (SMB) overview*. Microsoft Learn. https://learn.microsoft.com/windows-server/storage/file-server/server-message-block-overview
- Microsoft. (n.d.). *Group Policy overview*. Microsoft Learn. https://learn.microsoft.com/windows-server/identity/ad-ds/group-policy/
- Wazuh. (n.d.). *Wazuh documentation*. https://documentation.wazuh.com