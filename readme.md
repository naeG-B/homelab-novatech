# 🏢 NovaTech Corporate Infrastructure & Security Homelab

![Project Status](https://img.shields.io/badge/Status-Phase_3_In_Progress-yellow?style=for-the-badge)
![Environment](https://img.shields.io/badge/Environment-VirtualBox_Lab-blue?style=for-the-badge)
![Target Architecture](https://img.shields.io/badge/Architecture-Windows_Server_2022_%7C_Active_Directory-0078D4?style=for-the-badge)

An enterprise-grade hybrid laboratory designed to simulate realistic IT infrastructure deployment, Identity & Access Management (IAM) automation, network service configuration, and security baselining for a modern corporate environment (**NovaTech Corp**).

> ℹ️ **Resource-conscious design:** VMs are intentionally run in pairs (max. 2 simultaneously) to accommodate lab execution on a 16GB RAM host — reflecting a common real-world constraint of resource-conscious infrastructure planning.

---

## 🎯 Executive Overview & Project Goals

This project demonstrates practical skills in systems administration, network engineering, operational security, and PowerShell automation. The infrastructure is built incrementally across three distinct implementation phases, moving from basic operational identity to security enforcement and threat detection.

---

## 🚀 Environment Requirements

| Component | Version / Spec |
|---|---|
| Hypervisor | VirtualBox 7.x |
| DC-01 / FS-01 | Windows Server 2022 Standard (Evaluation), Desktop Experience |
| CL-01 | Windows 10/11 Pro |
| Minimum Host RAM | 16 GB (VMs run 2 at a time, ~2.5 GB each) |
| Network Mode | VirtualBox NAT Network (`192.168.10.0/24`) |

---

## 🗺️ Lab Architecture & Roadmap

```text
                        ┌───────────────────────────┐
                        │   VirtualBox NAT Network  │
                        │      192.168.10.0/24      │
                        └─────────────┬─────────────┘
                                      │
           ┌──────────────────────────┼──────────────────────────┐
           │                          │                          │
 ┌─────────┴─────────┐      ┌─────────┴─────────┐      ┌─────────┴─────────┐
 │       DC-01       │      │       FS-01       │      │       CL-01       │
 │  Domain Controller│      │    File Server    │      │   Domain Client   │
 │  (Win Server 22)  │      │  (Win Server 22)  │      │    (Windows 10)   │
 │   192.168.10.2    │      │   192.168.10.3    │      │   192.168.10.50   │
 └───────────────────┘      └───────────────────┘      └───────────────────┘
```

- ✅ **Phase 1:** Foundation (Windows Server, AD DS, DNS, DHCP & Automation) — **COMPLETED**
- ✅ **Phase 2:** Corporate File Sharing, Access Control & AGDLP Security Model — **COMPLETED**
- 🔄 **Phase 3:** Group Policy Objects (GPOs), Automated Mapping & Security Auditing — **In Progress**

---

## 🛠️ Infrastructure Highlights & Phase Breakdown

### Phase 1: Identity & Infrastructure Base (DC-01)
- **Primary Domain Controller:** `DC-01.novatech.local` (`192.168.10.2`).
- **Core Services:** Active Directory Domain Services (AD DS), DNS Server (with external forwarders), and DHCP Server (`Corporate-LAN` scope).
- **Automated IAM:** Provisioned Organizational Units (`TI`, `RH`, `Financeiro`, `Vendas`) and domain user accounts using a modular PowerShell script (`create-users.ps1`) integrated with CSV data sourcing.

### Phase 2: File Server & AGDLP Security Architecture (FS-01)
- **Dedicated File Server:** `FS-01.novatech.local` (`192.168.10.3`) joined to the domain.
- **Centralized Data Repository:** Configured root share `C:\CompanyData` with departmental subdirectories (`Financeiro`, `RH`, `TI`, `Vendas`, `Publico`).
- **Pure AGDLP Implementation:** Enforced strict separation of access control by nesting Global Groups (`GRP_<Dept>_RW`) into Domain Local Groups (`DL_<Dept>_Modify`).
- **Automated Access Control Lists (ACLs):** Scripted PowerShell automation to break NTFS inheritance and enforce the Principle of Least Privilege (PoLP) across all departmental folders.

---

## 📂 Project Structure

```text
homelab-novatech/
├── docs/
│   ├── phase1-fundation.md     # Detailed Phase 1 technical documentation
│   ├── phase2-fundation.md     # Detailed Phase 2 technical documentation (AGDLP & SMB)
│   └── phase3-fundation.md     # Phase 3 documentation (GPOs & Security - coming soon)
├── screenshots/                # Evidence artifacts and verification proofs
├── scripts/
│   ├── create-users.ps1        # Automated AD user & OU provisioning script
│   └── usuarios-novatech.csv   # Data source for identity provisioning
└── README.md                   # Main lab overview
```

---

## 📄 Phase Documentation Shortcuts

- 📘 [Detailed Phase 1 Walkthrough & Screenshots](docs/phase1-fundation.md)
- 📘 [Detailed Phase 2 Walkthrough & Screenshots](docs/phase2-fundation.md)
- ⚙️ [User Provisioning Script (PowerShell)](scripts/create-users.ps1)

---

## 🛡️ Key Skills Demonstrated

- **Identity & Access Management (IAM):** AD DS Forest initialization, OU topology design, CSV-driven PowerShell automation.
- **Enterprise Security Architecture:** Implementation of pure AGDLP (Account → Global Group → Domain Local Group → Permission) logic, NTFS inheritance breaking, and Principle of Least Privilege (PoLP) enforcement.
- **Network Services & Storage Infrastructure:** Static IPv4 configurations, SMB share deployment (Everyone - Full Control delegated to NTFS), loopback DNS configuration, DHCP Scope options (003, 006, 015).
- **Systems Automation & Troubleshooting:** Advanced PowerShell ACL management (`Get-Acl`, `Set-Acl`), execution policy handling, VirtualBox Guest Integration driver mounting, UTF-8 character encoding remediation.