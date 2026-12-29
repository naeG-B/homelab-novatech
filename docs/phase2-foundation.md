# Phase 2: File Server Configuration & AGDLP Permissions Implementation

- **Initial target / prototype server:** `FS-01` (`192.168.10.3`) — dedicated file server, currently offline (RAM constraint)
- **Active validation host:** `DC-01` (`192.168.10.2`) — temporarily hosts the validated departmental shares
- **Domain:** `novatech.local`

> ℹ️ **Architecture evolution (documented trade-off):** This phase was first built on `FS-01` using a single root repository `C:\CompanyData` exposed as one SMB share named `CompanyData`. Because the 16 GB host cannot keep `FS-01`, `DC-01` and `CL-01` online at the same time, active validation was moved to `DC-01`, and the storage model was deliberately refined from *one root share with subfolders* into *separate departmental shares* under `C:\Shares` (Financeiro, RH, TI, Vendas, Publico). Separate shares make per-department GPO drive mapping and Item-Level Targeting (Phase 3) clearer and avoid mixing share-path and file-system-path semantics. Both the historical prototype and the current validated model are documented below; neither is presented as a production recommendation, since file services should run on a dedicated server isolated from the Domain Controller.

## 1. Domain Join & Network Validation (FS-01 prototype)

Before configuring storage, `FS-01` was static-configured and joined to the `novatech.local` domain. Connectivity and Active Directory integration were validated via ICMP, DNS lookups, and ADUC verification.

- **Static IP:** `192.168.10.3/24`
- **Gateway:** `192.168.10.1`
- **DNS:** `192.168.10.2` (`DC-01`)

```powershell
# Connectivity & DNS Lookup Verification
ping 192.168.10.2
nslookup novatech.local
```

### Evidence & Documentation

![FS-01 Network Configuration and Connectivity Validation](../screenshots/f2-05-fs01-network-validation.png)

**Figure 2.1:** Connectivity and DNS resolution validation from FS-01.

![FS-01 Computer Object in Active Directory Users and Computers](../screenshots/f2-03-aduc-fs01-computer.png)

**Figure 2.2:** FS-01 computer object visible in Active Directory Users and Computers.

## 2. Storage Architecture — Prototype vs. Active Validation

### 2.1 Historical prototype on FS-01 (single root share, offline)

The first design centralized all departments under one repository and exposed a single share:

```text
C:\CompanyData
├── Financeiro
├── RH
├── TI
├── Vendas
└── Publico
```

```powershell
# Directory Provisioning (FS-01 prototype)
New-Item -Path "C:\CompanyData" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Financeiro" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\RH" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\TI" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Vendas" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Publico" -ItemType Directory -ErrorAction SilentlyContinue

# Single root share (FS-01 prototype)
New-SmbShare -Name "CompanyData" -Path "C:\CompanyData" -FullAccess "Everyone"
```

![FS-01 CompanyData SMB Share Creation and Directory Structure](../screenshots/f2-06-fs01-companydata-share.png)

**Figure 2.3:** CompanyData SMB share successfully created and visible via Computer Management.

### 2.2 Active validation on DC-01 (separate departmental shares)

For the validated model, each department is exposed as its own SMB share rooted at `C:\Shares\<Dept>`, while the share-level permission stays broad (`Everyone Full Control`) so that granular control is delegated entirely to NTFS — the recommended SMB/NTFS separation pattern.

```powershell
# Directory + share provisioning (DC-01 active validation)
$Base = "C:\Shares"
$Depts = @("Financeiro","RH","TI","Vendas","Publico")

foreach ($D in $Depts) {
    $Path = Join-Path $Base $D
    New-Item -Path $Path -ItemType Directory -Force | Out-Null
    if (-not (Get-SmbShare -Name $D -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $D -Path $Path -FullAccess "Everyone"
    }
}
```

![DC-01 Departmental SMB Shares under C:\Shares](../screenshots/f2-10-dc01-smb-shares.png)

**Figure 2.6** DC-01 `Get-SmbShare` output showing the five departmental shares (`Financeiro`, `RH`, `TI`, `Vendas`, `Publico`) with their `C:\Shares\*` paths, alongside the default administrative/system shares.

## 3. Group Provisioning & AGDLP Nesting

The AGDLP model links identities to resources through two group layers: **Global Groups** (`GRP_<Dept>_RW`) hold the user accounts, and **Domain Local Groups** (`DL_<Dept>_Modify`) hold the NTFS permissions on the resource. Global groups are nested inside the matching domain local groups. Group creation is written conditionally so the script is idempotent and reproducible.

```powershell
Import-Module ActiveDirectory

$Depts = @("Financeiro","RH","TI","Vendas")   # Publico uses Domain Users (read-only), no DL

foreach ($D in $Depts) {
    $GG = "GRP_${D}_RW"
    $DL = "DL_${D}_Modify"

    if (-not (Get-ADGroup -Filter "Name -eq '$GG'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $GG -GroupScope Global -GroupCategory Security `
            -Path "OU=Groups,DC=novatech,DC=local"
    }
    if (-not (Get-ADGroup -Filter "Name -eq '$DL'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $DL -GroupScope DomainLocal -GroupCategory Security `
            -Path "OU=Groups,DC=novatech,DC=local"
    }
    # Nesting: Global Group inside Domain Local Group (idempotent)
    if (-not (Get-ADGroupMember -Identity $DL | Where-Object { $_.Name -eq $GG })) {
        Add-ADGroupMember -Identity $DL -Members $GG
    }
}
```

> Adjust `-Path "OU=Groups,..."` to the actual OU where your security groups live.

### Evidence & Documentation

![ADUC Group Nesting showing AGDLP implementation](../screenshots/f2-02-aduc-agdlp-nesting.png)

**Figure 2.4:** ADUC "Members" tab of `DL_Financeiro_Modify` showing `GRP_Financeiro_RW` nested inside it, confirming the Global-to-Domain-Local relationship.

![AGDLP Group Nesting Validation via PowerShell](../screenshots/f2-01-agdlp-nesting.png)

**Figure 2.7:** CLI cross-check of the same nesting from the server: `Get-ADGroupMember -Identity "DL_Financeiro_Modify"` returning `GRP_Financeiro_RW` (complements the GUI evidence in Figure 2.4).

## 4. NTFS Access Control Lists (ACLs) & Security Model (AGDLP)

Access control follows the pure AGDLP strategy (Account → Global Group → Domain Local Group → Permission). Inheritance is broken on every departmental folder to enforce the Principle of Least Privilege, and NTFS permissions are assigned to **Domain Local** groups rather than directly to Global groups. The function below also explicitly preserves `NT AUTHORITY\SYSTEM` and `BUILTIN\Administrators`, so breaking inheritance never locks the server out of its own data — a production-safety detail the first prototype omitted.

```powershell
function Set-AGDLPFolderAcl {
    param([string]$FolderPath, [string]$DeptName, [switch]$ReadOnly)

    $Acl = Get-Acl $FolderPath
    $Acl.SetAccessRuleProtection($true, $false)   # break inheritance, do not copy old rules

    # Always preserve system/admin access
    foreach ($Principal in @("NT AUTHORITY\SYSTEM","BUILTIN\Administrators")) {
        $r = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $Principal,"FullControl","ContainerInherit, ObjectInherit","None","Allow")
        $Acl.AddAccessRule($r)
    }

    if ($ReadOnly) {
        # Publico: read & execute for all authenticated domain users
        $r = New-Object System.Security.AccessControl.FileSystemAccessRule(
            "NOVATECH\Domain Users","ReadAndExecute","ContainerInherit, ObjectInherit","None","Allow")
        $Acl.AddAccessRule($r)
    } else {
        # Departments: Modify via the Domain Local group (pure AGDLP)
        $DL = "NOVATECH\DL_${DeptName}_Modify"
        $r = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $DL,"Modify","ContainerInherit, ObjectInherit","None","Allow")
        $Acl.AddAccessRule($r)
    }

    Set-Acl -Path $FolderPath -AclObject $Acl
    Write-Host "AGDLP ACL applied to $FolderPath" -ForegroundColor Green
}

# Applied to the active validation shares on DC-01
foreach ($D in @("Financeiro","RH","TI","Vendas")) {
    Set-AGDLPFolderAcl -FolderPath "C:\Shares\$D" -DeptName $D
}
Set-AGDLPFolderAcl -FolderPath "C:\Shares\Publico" -DeptName "Publico" -ReadOnly
```

> The identical logic was first executed against the `C:\CompanyData` tree on `FS-01` during the prototype stage.

### Evidence & Documentation

![PowerShell NTFS ACL Application Output](../screenshots/f2-04-ps-ntfs-acl.png)

**Figure 2.5:** NTFS ACLs successfully applied to departmental folders, confirmed via PowerShell output.

![NTFS ACL on Financeiro showing Modify for DL_Financeiro_Modify](../screenshots/f2-11-acl-financeiro.png)

**Figure 2.8** `Get-Acl C:\Shares\Financeiro` rendered with readable rights, confirming NTFS Modify assigned to the Domain Local group `NOVATECH\DL_Financeiro_Modify` (pure AGDLP), with FullControl preserved for SYSTEM and Administrators. All entries show IsInherited: False, evidencing that inheritance was explicitly broken on the folder.

![NTFS ACL on Publico showing ReadAndExecute for Domain Users](../screenshots/f2-12-acl-publico.png)

**Figure 2.9** `Get-Acl C:\Shares\Publico` showing `ReadAndExecute` on `NOVATECH\Domain Users` plus `FullControl` on `SYSTEM`/`Administrators`.

## 5. Permissions Matrix Summary (active validation on DC-01)

| Local path | SMB share | Share-level permission | NTFS principal (AGDLP) | NTFS access |
| --- | --- | --- | --- | --- |
| `C:\Shares\Financeiro` | `Financeiro` | Everyone (Full Control) | `NOVATECH\DL_Financeiro_Modify` (contains `GRP_Financeiro_RW`) | Modify |
| `C:\Shares\RH` | `RH` | Everyone (Full Control) | `NOVATECH\DL_RH_Modify` (contains `GRP_RH_RW`) | Modify |
| `C:\Shares\TI` | `TI` | Everyone (Full Control) | `NOVATECH\DL_TI_Modify` (contains `GRP_TI_RW`) | Modify |
| `C:\Shares\Vendas` | `Vendas` | Everyone (Full Control) | `NOVATECH\DL_Vendas_Modify` (contains `GRP_Vendas_RW`) | Modify |
| `C:\Shares\Publico` | `Publico` | Everyone (Full Control) | `NOVATECH\Domain Users` | Read & Execute |
| *(all folders)* | — | — | `NT AUTHORITY\SYSTEM` / `BUILTIN\Administrators` | Full Control |

> **Historical prototype (FS-01, offline):** a single `CompanyData` root share over `C:\CompanyData`, with the same NTFS/AGDLP logic applied to its subfolders. Retained here as design history, not as the current validated state.

### 6. AGDLP Access Validation (Positive & Negative)

A permission model is only proven when it is tested from the **end-user** perspective, not just read off the ACL. The following validation procedure **is executed** on `CL-01` (after ensuring the test accounts carry the correct group membership on `DC-01`, per this phase's action steps) to confirm that AGDLP grants access to authorized members and **denies** it to everyone else.

### 6.0 Membership precondition (verify on the client token)
Group membership is resolved at logon, so any membership change on `DC-01` requires a full **logoff/logon** on `CL-01` (Kerberos token caching — the same lesson carried into Phase 3). Confirm the logged-on token actually contains the expected Global Group SID before testing access:

```cmd
whoami /groups | findstr /i "GRP_"
```

If the expected `GRP_<Dept>_RW` SID is missing, assign the membership on `DC-01` and log off/on before continuing.

### 6.1 Positive validation — authorized user writes to its department
Using `lmendes` (member of `GRP_Financeiro_RW` → nested in `DL_Financeiro_Modify`):

```cmd
whoami /groups | findstr /i "GRP_Financeiro_RW"
net use F: \\DC-01\Financeiro
echo validation-probe > F:\financeiro-write-test.txt
dir F:
```

Expected: the group SID is present in the token, the drive mounts, and the write succeeds — confirming `Modify` is effectively granted through the nested chain.

![CL-01 Positive Access Validation and Token Verification](../screenshots/f2-07-cl01-positive-validation.png)

**Figure 2.10** `CL-01` terminal/File Explorer showing `lmendes` successfully creating and listing `financeiro-write-test.txt` on `F:`.

### 6.2 Negative validation — unauthorized user is denied
Using a test account from a **different** department (e.g. an `RH` user that belongs to `GRP_RH_RW` but **not** to `GRP_Financeiro_RW`), attempting the same resource:

```cmd
net use X: \\DC-01\Financeiro
dir X:
echo probe > X:\should-denied.txt
```

Expected: the write attempt returns **Access Denied**, proving that NTFS `Modify` is restricted to `DL_Financeiro_Modify` and is **not** leaked to other departments. Choosing a user who *does* have access elsewhere (rather than a no-access account) is what makes this a meaningful isolation test. This negative test is what elevates the model from "configured" to "verified".

![CL-01 Negative Access Validation - RH User Denied on Financeiro Share](../screenshots/f2-08-cl01-negative-validation.png)

**2.11** `CL-01` terminal showing the **Access Denied** result when the non-Financeiro user tries to access/write `\\DC-01\Financeiro`.

![CL-01 Public Share Read-Only Validation](../screenshots/f2-09-cl01-publico-readonly.png)

**2.12** `CL-01` terminal showing successful listing of `P:\` (`ReadAndExecute`) alongside a denied write attempt (`UnauthorizedAccessException`), confirming the read-only NTFS model of the `Publico` share from the end-user perspective.

### 6.3 Public share behavior
`Publico` is read-only for all authenticated users: any domain user can list/read it, but write attempts are denied because only `ReadAndExecute` is granted at NTFS.

```powershell
net use P: \\DC-01\Publico
dir P:
"probe" | Out-File P:\should-denied.txt
# Expected: Access Denied (ReadAndExecute only, no Modify)

```

## 7. Technical Note on the AGDLP Implementation

📌 **Note on the AGDLP Implementation:**
Unlike a simplified approach (which applies permissions directly to Global Groups), this lab implements AGDLP in its pure, scalable form. NTFS permissions were assigned to Domain Local Groups (`DL_<Dept>_Modify`), which in turn contain the Global Groups (`GRP_<Dept>_RW`). This architecture ensures that, in the future, the company could add users from external domains or forests without needing to reconfigure the ACLs directly, preserving resilience and the principle of least privilege.

## 8. Phase 2 Outcome & Migration Note

- The AGDLP chain (User → `GRP_<Dept>_RW` → `DL_<Dept>_Modify` → NTFS `Modify`) is **implemented and verified** on `DC-01`, with positive and negative access tests confirming least-privilege enforcement.
- Share-level permissions are intentionally broad (`Everyone Full Control`); all granular control lives at the NTFS layer, following SMB best practice.
- Inheritance is broken on every folder while `SYSTEM` and `Administrators` are explicitly preserved, preventing accidental lockout of the host.
- **Migration back to `FS-01`** (when RAM allows) reduces to: bring `FS-01` online, recreate the `C:\Shares\<Dept>` structure and shares, reapply the same `Set-AGDLPFolderAcl` logic, and update the UNC paths in the Phase 3 GPO Preferences from `\\DC-01\...` to `\\FS-01\...`. No change to groups or the permission model is required — which is precisely the scalability benefit AGDLP is designed to deliver.