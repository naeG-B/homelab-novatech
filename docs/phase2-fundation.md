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

## 3. NTFS Access Control Lists (ACLs) & Security Model

Access control was implemented following the AGDLP strategy. Permission inheritance was broken on all departmental subdirectories to enforce the Principle of Least Privilege (PoLP).

### Applied PowerShell Automation Script

```powershell
function Set-FolderPermissions ($FolderPath, $GroupName) {
    if (Test-Path $FolderPath) {
        $Acl = Get-Acl $FolderPath

        # Disable inheritance and purge inherited permissions
        $Acl.SetAccessRuleProtection($true, $false)

        # Domain Admins - Full Control
        $AdminRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            "NOVATECH\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow"
        )
        $Acl.AddAccessRule($AdminRule)

        # Security Group / Target Group - Modify Access
        $GroupRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            "NOVATECH\$GroupName", "Modify", "ContainerInherit, ObjectInherit", "None", "Allow"
        )
        $Acl.AddAccessRule($GroupRule)

        Set-Acl -Path $FolderPath -AclObject $Acl
        Write-Host "Permissions applied successfully: $FolderPath" -ForegroundColor Green
    }
}

# Execute explicit ACL mappings
Set-FolderPermissions -FolderPath "C:\CompanyData\Financeiro" -GroupName "GRP_Financeiro_RW"
Set-FolderPermissions -FolderPath "C:\CompanyData\RH"         -GroupName "GRP_RH_RW"
Set-FolderPermissions -FolderPath "C:\CompanyData\TI"         -GroupName "GRP_TI_RW"
Set-FolderPermissions -FolderPath "C:\CompanyData\Vendas"     -GroupName "GRP_Vendas_RW"
Set-FolderPermissions -FolderPath "C:\CompanyData\Publico"    -GroupName "Domain Users"
```

### Evidence & Documentation

![NTFS Permissions Applied](../screenshots/fs01-ntfs-permissions-applied.png)
*Figure 2.4: NTFS ACLs successfully applied to departmental folders, confirmed via PowerShell output.*

---

## 4. Permissions Matrix Summary

| Directory | SMB Share Permission | NTFS Access Group | Granted Access Level |
|---|---|---|---|
| `C:\CompanyData` | Everyone (Full Control) | Domain Admins, Domain Users | Read & Execute |
| `..\Financeiro` | Inherited (CompanyData) | Domain Admins, GRP_Financeiro_RW | Full Control / Modify |
| `..\RH` | Inherited (CompanyData) | Domain Admins, GRP_RH_RW | Full Control / Modify |
| `..\TI` | Inherited (CompanyData) | Domain Admins, GRP_TI_RW | Full Control / Modify |
| `..\Vendas` | Inherited (CompanyData) | Domain Admins, GRP_Vendas_RW | Full Control / Modify |
| `..\Publico` | Inherited (CompanyData) | Domain Admins, Domain Users | Full Control / Modify |