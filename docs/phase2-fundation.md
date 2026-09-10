# Phase 2: File Server Configuration & AGDLP Permissions Implementation

**Target Server:** `FS-01` (`192.168.10.3`)
**Domain:** `novatech.local`
**Parent Directory:** `docs/phase2-fundation.md`

---

## 1. Domain Join & Network Validation

Before configuring storage and shares, `FS-01` was static-configured and joined to the `novatech.local` domain. Connectivity and active directory integration were validated via ICMP, DNS lookups, and ADUC verification.

* **Static IP:** `192.168.10.3/24`
* **Gateway:** `192.168.10.1`
* **DNS:** `192.168.10.2` (`DC-01`)

```powershell
# Connectivity & DNS Lookup Verification
ping 192.168.10.2
nslookup novatech.local
```

### Evidence & Documentation

![Network & Domain Join Validation](../screenshots/fs01-server-manager-ping-nslookup.png)
*Figure 2.1: Connectivity and DNS resolution validation from FS-01.*

![FS-01 Joined in ADUC](../screenshots/fs01-network-domain-join-validation.png)
*Figure 2.2: FS-01 computer object visible in Active Directory Users and Computers.*

---

## 2. File System Architecture & SMB Shares

To establish centralized data storage, a root repository `C:\CompanyData` was created along with dedicated subfolders for each department.

### Local Directory Tree

```text
C:\CompanyData
├── Financeiro
├── RH
├── TI
├── Vendas
└── Publico
```

### SMB Share Configuration

Following security best practices, the SMB share was configured with Full Control for Everyone at the Share level, delegating granular access control to the NTFS file system level.

```powershell
# Directory Provisioning
New-Item -Path "C:\CompanyData" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Financeiro" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\RH" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\TI" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Vendas" -ItemType Directory -ErrorAction SilentlyContinue
New-Item -Path "C:\CompanyData\Publico" -ItemType Directory -ErrorAction SilentlyContinue

# Share Creation
New-SmbShare -Name "CompanyData" -Path "C:\CompanyData" -FullAccess "Everyone"
```

### Evidence & Documentation

![SMB Shares Created](../screenshots/fs01-shares-created.png)
*Figure 2.3: CompanyData SMB share successfully created and visible via Computer Management.*

---

## 3. Group Nesting (AGDLP Core Step)

The core of the AGDLP model lies in nesting: Global Groups (which contain the actual user **A**ccounts) are added as members of Domain Local Groups (which hold the **P**ermissions on the resource). This step links the `GRP_<Dept>_RW` global groups to their corresponding `DL_<Dept>_Modify` domain local groups.

```powershell
# --- GROUP NESTING (Global Group inside Domain Local Group) ---
Add-ADGroupMember -Identity "DL_Financeiro_Modify" -Members "GRP_Financeiro_RW"
Add-ADGroupMember -Identity "DL_RH_Modify"         -Members "GRP_RH_RW"
Add-ADGroupMember -Identity "DL_TI_Modify"         -Members "GRP_TI_RW"
Add-ADGroupMember -Identity "DL_Vendas_Modify"     -Members "GRP_Vendas_RW"
```

### Evidence & Documentation

![Group Nesting Validation](../screenshots/fs01-group-nesting-aduc.png)
*Figure 2.4: ADUC "Members" tab of `DL_Financeiro_Modify` showing `GRP_Financeiro_RW` nested inside it, confirming the Global-to-Domain-Local relationship.*

---

## 4. NTFS Access Control Lists (ACLs) & Security Model (AGDLP)

Access control was implemented following the **pure AGDLP strategy** (Account → Global Group → Domain Local Group → Permission). Permission inheritance was broken on all departmental subdirectories to enforce the Principle of Least Privilege (PoLP), and NTFS permissions were assigned to Domain Local groups rather than directly to Global groups.

### Root Folder Configuration (C:\CompanyData)

```powershell
# --- ROOT CONFIGURATION (C:\CompanyData) ---
$Acl = Get-Acl "C:\CompanyData"
$Acl.SetAccessRuleProtection($true, $false)  # Remove inheritance
$Rule = New-Object System.Security.AccessControl.FileSystemAccessRule("NOVATECH\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow")
$Acl.AddAccessRule($Rule)
$Rule = New-Object System.Security.AccessControl.FileSystemAccessRule("NOVATECH\Domain Users", "ReadAndExecute", "ContainerInherit, ObjectInherit", "None", "Allow")
$Acl.AddAccessRule($Rule)
Set-Acl -Path "C:\CompanyData" -AclObject $Acl
```

### Departmental Folders — Applied PowerShell Automation Script (AGDLP)

```powershell
function Set-FolderPermissions {
    param($FolderPath, $DeptName)
    if (Test-Path $FolderPath) {
        # Remove inheritance
        $Acl = Get-Acl $FolderPath
        $Acl.SetAccessRuleProtection($true, $false)

        # Domain Admins - Full Control
        $AdminRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            "NOVATECH\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow"
        )
        $Acl.AddAccessRule($AdminRule)

        # DOMAIN LOCAL (DL) GROUP - MODIFY (PURE AGDLP!)
        $DLGroup = "NOVATECH\DL_${DeptName}_Modify"
        $GroupRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $DLGroup, "Modify", "ContainerInherit, ObjectInherit", "None", "Allow"
        )
        $Acl.AddAccessRule($GroupRule)

        Set-Acl -Path $FolderPath -AclObject $Acl
        Write-Host "AGDLP permissions applied to: $FolderPath (using $DLGroup)" -ForegroundColor Green
    }
}

# Applied to each department
Set-FolderPermissions -FolderPath "C:\CompanyData\Financeiro" -DeptName "Financeiro"
Set-FolderPermissions -FolderPath "C:\CompanyData\RH" -DeptName "RH"
Set-FolderPermissions -FolderPath "C:\CompanyData\TI" -DeptName "TI"
Set-FolderPermissions -FolderPath "C:\CompanyData\Vendas" -DeptName "Vendas"
```

### Publico Folder Configuration (Read-Only)

```powershell
# --- PUBLICO FOLDER CONFIGURATION (Read-Only) ---
$Acl = Get-Acl "C:\CompanyData\Publico"
$Acl.SetAccessRuleProtection($true, $false)
$Rule = New-Object System.Security.AccessControl.FileSystemAccessRule("NOVATECH\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow")
$Acl.AddAccessRule($Rule)
$Rule = New-Object System.Security.AccessControl.FileSystemAccessRule("NOVATECH\Domain Users", "ReadAndExecute", "ContainerInherit, ObjectInherit", "None", "Allow")
$Acl.AddAccessRule($Rule)
Set-Acl -Path "C:\CompanyData\Publico" -AclObject $Acl
```

### Evidence & Documentation

![NTFS Permissions Applied](../screenshots/fs01-ntfs-permissions-applied.png)
*Figure 2.5: NTFS ACLs successfully applied to departmental folders, confirmed via PowerShell output.*

---

## 5. Permissions Matrix Summary

| Directory | SMB Share Permission | NTFS Group (AGDLP) | Access Level |
|---|---|---|---|
| `C:\CompanyData` | Everyone (Full Control) | `NOVATECH\Domain Admins` / `NOVATECH\Domain Users` | Full Control / Read & Execute (List) |
| `..\Financeiro` | Inherited | `NOVATECH\DL_Financeiro_Modify` (contains `GRP_Financeiro_RW`) | Modify |
| `..\RH` | Inherited | `NOVATECH\DL_RH_Modify` (contains `GRP_RH_RW`) | Modify |
| `..\TI` | Inherited | `NOVATECH\DL_TI_Modify` (contains `GRP_TI_RW`) | Modify |
| `..\Vendas` | Inherited | `NOVATECH\DL_Vendas_Modify` (contains `GRP_Vendas_RW`) | Modify |
| `..\Publico` | Inherited | `NOVATECH\Domain Users` | Read & Execute |

---

## 6. Technical Note on the AGDLP Implementation

📌 **Note on the AGDLP Implementation:**
Unlike a simplified approach (which applies permissions directly to Global Groups), this lab implements AGDLP in its pure, scalable form. NTFS permissions were assigned to Domain Local Groups (`DL_<Dept>_Modify`), which in turn contain the Global Groups (`GRP_<Dept>_RW`). This architecture ensures that, in the future, the company could add users from external domains or forests without needing to reconfigure the ACLs directly, preserving resilience and the principle of least privilege.