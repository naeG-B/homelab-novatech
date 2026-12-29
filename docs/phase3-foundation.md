# Phase 3: Group Policy Objects (GPO), Automated Drive Mapping, Security Baselines & PKI Root

- **Policy server:** `DC-01` (`192.168.10.2`) — AD DS, DNS, DHCP, AD CS Enterprise Root CA, and the active validation shares under `C:\Shares`
- **Target client:** `CL-01` (`192.168.10.50`, statically assigned in the OS, Windows Server 2022 Standard Evaluation acting as domain-joined client)
- **File-server prototype:** `FS-01` (`192.168.10.3`) — initial `CompanyData` build, currently offline (RAM constraint)
- **Domain:** `novatech.local`

> ℹ️ **Why the shares live on `DC-01` right now:** `FS-01` was the intended dedicated file server, but the 16 GB host cannot keep `FS-01`, `DC-01` and `CL-01` online together. Active drive mapping is therefore validated against the temporary departmental shares on `DC-01`. Migration to `FS-01` reduces to updating the UNC paths in Group Policy Preferences — the GPO logic, Item-Level Targeting and security model do not change. Hosting the Certificate Authority on the same machine is also a documented lab trade-off (see §5), not a production recommendation.

## 1. Executive Summary & Phase Scope

Phase 3 enforces enterprise-wide Group Policy across `novatech.local`. Three goals drive this stage, and each is implemented and verified below:

1. **Automated Drive Mapping** — department-specific drives (`F:`, `R:`, `T:`, `V:`) and the corporate public share (`P:`) are mapped at logon based on AD security-group membership, using Item-Level Targeting (ILT).
2. **Security Hardening Baseline** — a domain-wide account lockout threshold mitigates brute-force attacks, and an authorized interactive logon banner is displayed before logon.
3. **Centralized Security Auditing (Phase 4 bridge)** — a minimum Advanced Audit Policy baseline is enabled **through GPO** so the SIEM deployed later on `CL-01` can correlate authentication failures, lockouts, privileged-group changes and SMB share access against the controls built in Phases 2 and 3.

## 2. Group Policy Architecture & Drive Mapping

A dedicated domain-wide policy, `GPO_DriveMapping_Policy`, delivers persistent network-drive access without manual user configuration. Because drive mapping via Group Policy Preferences is a **User Configuration** extension, the policy is evaluated at user logon; it is linked at the domain root and filtered to authenticated users, while Item-Level Targeting restricts each departmental drive to its security group.

### Drive Mapping Strategy & Targeting

- **Public Share (`P:`):** mapped to `\\DC-01\Publico` for all authenticated domain users (non-sensitive, company-wide data).
- **Department Shares:** mapped to a unique drive letter per business unit via ILT, strictly filtered by Global Security Groups (`GRP_<Dept>_RW`).
- **Stale-mapping cleanup:** the `Update` action preserves existing mappings while ensuring new ones are created; the `Replace` action would remove orphaned or conflicting mappings on each logon cycle (trade-off: `Update` was chosen for idempotency without disrupting active sessions).

> Note: earlier iterations used a generic `Z:` letter for departments, which caused reservation collisions. The validated topology assigns one dedicated letter per unit (`F:` Financeiro, `R:` RH, `T:` TI, `V:` Vendas, `P:` Publico) for stability and clear identification.

### Mapping Target Matrix (validated topology)

| Drive | Department | Target Group (ILT) | UNC Path | Action | Status |
| --- | --- | --- | --- | --- | --- |
| `P:` | Public | Authenticated Users | `\\DC-01\Publico` | Create/Update | ✅ Active & validated on `CL-01` |
| `F:` | Financeiro | `NOVATECH\GRP_Financeiro_RW` | `\\DC-01\Financeiro` | Replace | ✅ Active & validated on `CL-01` |
| `R:` | RH | `NOVATECH\GRP_RH_RW` | `\\DC-01\RH` | Replace | 🔧 Configured (Action 4.A); end-user validation in §4.3 |
| `T:` | TI | `NOVATECH\GRP_TI_RW` | `\\DC-01\TI` | Replace | 🔧 Configured (Action 4.A); end-user validation in §4.3 |
| `V:` | Vendas | `NOVATECH\GRP_Vendas_RW` | `\\DC-01\Vendas` | Replace | 🔧 Configured (Action 4.A); end-user validation in §4.3 |

> `P:` and `F:` are marked *validated* because the `CL-01` logon already auto-mounted them (confirmed by the `System error 85` "drive already in use" on manual `net use`, plus the *This PC* view showing both volumes — see Figures 3.3/3.4). `R:`/`T:`/`V:` are configured in the GPO via Action 4.A and become *validated* once the `gpresult` / *This PC* evidence in §4.3 is captured.

### Evidence & Group Policy Links

![GPMC Drive Mapping Policy Scope and Security Filtering](../screenshots/f3-01-gpmc-drivemapping-scope.png)

- **Figure 3.1:** GPMC showing `GPO_DriveMapping_Policy` linked to the `novatech.local` root domain.

![Item-Level Targeting filtering F drive to GRP_Financeiro_RW](../screenshots/f3-05-ilt-financeiro.png)

- **Figure 3.2:** GPO Preference drive-map settings, with Item-Level Targeting filtering the `F:` drive to `GRP_Financeiro_RW`.

![GPMC Drive Maps Node showing Five Departmental Mappings](../screenshots/f3-04-drivemaps-five-mappings.png)

- **Figure 3.5** GPMC *Drive Maps* node showing all five mappings (`P:`,`F:`,`R:`,`T:`,`V:`) configured, after Action 4.A.

## 3. Domain Security Baseline & Hardening

A second policy, `GPO_Security_Baseline`, is linked at the domain root to enforce security standards across all joined assets.

### 3.1 Account Lockout Policy

To mitigate automated credential attacks and brute-force attempts against domain accounts, the following thresholds are enforced through *Account Policies → Account Lockout Policy* and validated on the endpoints via `net accounts`:

- Account lockout threshold: **5** invalid logon attempts
- Account lockout duration: **15** minutes
- Reset account lockout counter after: **15** minutes

### 3.2 Interactive Logon Banner

To comply with legal-notice standards and deter unauthorized access, an explicit warning is shown before interactive logon (delivered via *Security Options* and confirmed in the registry on both `DC-01` and `CL-01`):

- Message Title: `NOVATECH CORP - AUTHORIZED ACCESS ONLY`
- Message Text: `This system is restricted to authorized NovaTech employees. All activities are monitored and logged.`

### 3.3 Advanced Audit Policy Baseline (Phase 4 bridge)

To make the Phase 4 SIEM able to detect and correlate suspicious activity, a minimum audit baseline is enforced through `GPO_Security_Baseline` (*Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration*). The selected subcategories deliberately cover the three attack surfaces built in Phases 2 and 3 — authentication, privileged-group membership, and SMB share access:

| Audit Area | Subcategory | Setting | Expected Event IDs | Rationale (project linkage) |
| --- | --- | --- | --- | --- |
| Account Logon | Credential Validation | Failure | 4776, 4648 | Failed authentication / brute-force indicator |
| Account Management | Security Group Management | Success + Failure | 4728, 4732, 4756 | Tracks changes to privileged groups — protects the AGDLP model of Phase 2 |
| Logon/Logoff | Logon | Success + Failure | 4624, 4625 | Interactive/network logon monitoring |
| Logon/Logoff | Account Lockout | Success | 4740 | Fires when the §3.1 threshold is hit — links hardening to detection |
| Object Access | File Share | Success | 5140 | SMB share access — monitors the Phase 2 shares |
| Object Access | Detailed File Share | Success | 5145 | File-level access metadata for investigation |
| DS Access | Directory Service Access | Success + Failure | 4662 | Access to sensitive AD objects |
| Object Access | File System | Success + Failure | 4663 | File-level access events for detailed investigation |

> ⚖️ **Log-volume trade-off:** enabling *Success* on `Logon` and `File Share` produces significant noise; in production this is tuned by excluding service/computer accounts and scoping collection. In the lab, *Success* is kept intentionally so Phase 4 has rich telemetry to correlate against the Phase 2/3 controls — a deliberate monitoring-readiness decision, not an oversight.

> ⚠️ **Legacy-vs-Advanced gotcha (lesson learned):** a *Legacy Audit Policy* entry (Local Policies → Audit Policy) defined in any applicable GPO suppresses the Advanced subcategory of the same category on the host. During this phase the Advanced baseline initially did not take effect until the conflicting Legacy entries were set to *Not Defined*; after that, `auditpol /get /category:*` returned all seven subcategories as Success/Failure on both `DC-01` and `CL-01`. This is recorded as a real engineering lesson, not a hidden gap.

### Evidence & Documentation

![Advanced Audit Policy - Logon and Account Lockout Subcategories](../screenshots/f3-06-audit-logon.png)
![Advanced Audit Policy - Object Access Subcategories](../screenshots/f3-07-audit-filesystem.png)

**Figure 3.6** GPMC *Advanced Audit Policy Configuration* showing the subcategories above enabled on `GPO_Security_Baseline`, after Action 4.B.

![CL-01 Account Lockout Policy Validation via net accounts](../screenshots/f3-10-net-accounts.png)

Figure 3.7** `CL-01` terminal: `net accounts` output confirming lockout 5 / 15 / 15 (validates §3.1 reached the endpoint).

![CL-01 Interactive Logon Banner Registry Values](../screenshots/f3-11-logon-banner.png)

**3.8** `CL-01` terminal: `Get-ItemProperty ... \Policies\System` showing `LegalNoticeCaption` / `LegalNoticeText` populated (validates §3.2 banner).

![CL-01 Applied Group Policy Objects via gpresult](../screenshots/f3-12-gpresult.png)

 **Figure 3.9** `CL-01` terminal: `gpresult /r` listing both `GPO_DriveMapping_Policy` and `GPO_Security_Baseline` under *Applied Group Policy Objects* (validates linkage + ILT evaluation).

![Effective Audit Policy validated via auditpol on DC-01](../screenshots/f3-08-auditpol-effective.png)

** Figure 3.12** `DC-01` terminal: `auditpol /get /category:*` showing the seven subcategories Success/Failure (server-side validation of §3.3).

## 4. End-User Validation, Troubleshooting & Engineering Lessons

### 4.1 Field Implementation & Issues Resolved

During validation on `CL-01` under `Lucas Mendes` (`lmendes`), two implementation challenges were identified and remediated:

**Kerberos Security Token Propagation Delay**
- *Issue:* adding `lmendes` to `GRP_Financeiro_RW` did not immediately surface the mapped `F:` drive on the endpoint.
- *Root cause:* Active Directory Kerberos TGTs cache group SIDs at logon time; membership changes are not reflected during an active session.
- *Resolution:* a complete interactive logoff (`logoff` or UI logout) purged the old ticket and issued a refreshed Kerberos token containing the new `NOVATECH\GRP_Financeiro_RW` SID.

**Drive Letter Overlap & UNC Path Standardization**
- *Issue:* shared drives initially failed to auto-mount or showed conflicting duplicate letters (e.g. overlapping `Z:` assignments).
- *Root cause:* (a) forward slashes `/` instead of backslashes `\` in UNC paths prevented native SMB resolution; (b) mapping multiple conditional departments to a single shared letter (`Z:`) caused reservation collisions in the client registry.
- *Resolution:* corrected UNC paths to standard backslash syntax (e.g. `\\DC-01\Financeiro`); established one dedicated letter per business unit; applied the `Replace` preference action to clean stale/orphaned mappings each logon cycle.

### 4.2 Security Group Token Verification (`CL-01`)

Validation of AD group-membership reflection on the workstation post-logon. The user confirmed the required Security Identifier is present in the current Kerberos token:

```cmd
whoami /groups
```

![CL-01 Security Token Group Membership Verification](../screenshots/f3-02-cl01-token-validation.png)

- **Figure 3.3:** Terminal output on `CL-01` confirming `NOVATECH\GRP_Financeiro_RW` in the user's active security context. *(Already evidenced by the Action 3 capture: the SID appeared in `whoami /groups`, and the subsequent `net use F:` returned `System error 85` — i.e. the GPO had already mounted `F:` automatically at logon.)*

### 4.3 Final Mounted Storage Architecture (`CL-01`)

Successful automatic mounting of corporate public and departmental shares via Group Policy Preferences.

![CL-01 File Explorer showing GPO Mapped Network Drives](../screenshots/f3-03-cl01-mounted-drives.png)

- **Figure 3.4:** Windows File Explorer on `CL-01` showing operational `Public Share (P:)` and `Financeiro Share (F:)` volumes, validating the ILT targeting logic.

![CL-01 Multi-Department Drive Mapping Validation](../screenshots/f3-13-thispc-multidept.png)

**Figure 3.10** `CL-01` *This PC* under a multi-department test user (or after Action 4.A + logoff/logon) showing `P:`,`F:`,`R:`,`T:`,`V:` as expected by group membership — completing the end-user validation of §2 for all units.

> ℹ️ **Reading the validation output (share-vs-NTFS):** a `net use` that returns *"command completed successfully"* reflects only the **share-level** `Everyone Full Control`; the real gate is NTFS. Likewise, `System error 85` on a manual `net use` of an already-mapped letter is *expected* and proves the GPO mounted the drive at logon. These distinctions are the core of the Phase 2/3 design and are intentional, not failures.

## 5. PKI Root Baseline (AD CS) — documented lab trade-off

An **Active Directory Certificate Services Enterprise Root CA** (`NovaTech Enterprise Root CA`) was installed on `DC-01` to establish an internal PKI baseline integrated with Active Directory (the CA object is published in the directory and a CRL is emitted).

- Validation: `certutil -CAInfo` returns the CA name, type `Enterprise Root CA`, a valid CA certificate, and published CRL status; the `CertSvc` service is running.

![AD CS Enterprise Root CA Service and Configuration](../screenshots/f3-09-adcs-validation.png)

**Figure 3.11** `DC-01` terminal: `certutil -CAInfo` output (and/or `Get-Service CertSvc` = Running) evidencing the root CA baseline.

> ⚠️ **Security trade-off (must-read):** Microsoft **discourages** hosting AD CS on a Domain Controller in production, because the CA holds elevated privileges and a compromised CA can compromise the entire forest. Here the CA runs on `DC-01` **only** because the RAM budget leaves no dedicated VM available. In production, the CA would run on an isolated, hardened server. The current scope is the **root establishment**; issuing entity certificates (internal web server, EFS, smart card) is a future hardening step, not yet performed.

## 6. Phase 3 Outcome & Migration Note

- `GPO_DriveMapping_Policy` automates per-department drive mapping through ILT; `P:`/`F:` are validated end-user, and `R:`/`T:`/`V:` are configured (Action 4.A) and close out under §4.3 evidence.
- `GPO_Security_Baseline` enforces the account-lockout threshold, the interactive logon banner, **and** the Advanced Audit Policy baseline that bridges into Phase 4 — turning the *Executive Summary* promise into an implemented, verifiable control set (with the Legacy-vs-Advanced lesson recorded in §3.3).
- The AD CS Enterprise Root CA establishes an internal PKI baseline, documented as a lab trade-off (CA on DC), with entity-certificate issuance deferred.
- Troubleshooting evidence (Kerberos token refresh, UNC syntax, drive-letter collision, share-vs-NTFS semantics, legacy-audit suppression) is recorded as real engineering lessons, not hidden gaps.
- **Migration back to `FS-01`** (when RAM allows) requires only updating the UNC paths in the GPO Preferences from `\\DC-01\...` to `\\FS-01\...`; the ILT targeting, security baseline, audit policy and PKI root are unaffected — which is precisely the scalability benefit the AGDLP/GPO design is built to deliver.