<#
.SYNOPSIS
    Phase 2 Automation Script - File Server Provisioning & Pure AGDLP Security Model.

.DESCRIPTION
    This script automates the Phase 2 infrastructure of the NovaTech homelab project:
    1. Creates the departmental folder structure under C:\CompanyData.
    2. Creates the SMB share (Everyone - Full Control, delegating real access control to NTFS).
    3. Nests the Global Groups (GRP_<Dept>_RW) inside their corresponding Domain Local
       Groups (DL_<Dept>_Modify), implementing the AGDLP model in its pure form
       (Account -> Global Group -> Domain Local Group -> Permission).
    4. Applies NTFS permissions to the root folder, departmental folders, and the
       public read-only folder.

.NOTES
    Target Server : FS-01 (novatech.local)
    Author        : NovaTech Homelab Project
    Requires      : Active Directory PowerShell module, and the following AD objects
                    already created beforehand:
                      - Domain Local groups:  DL_Financeiro_Modify, DL_RH_Modify,
                                               DL_TI_Modify, DL_Vendas_Modify
                      - Global groups:        GRP_Financeiro_RW, GRP_RH_RW,
                                               GRP_TI_RW, GRP_Vendas_RW
    Usage         : Run this script with an account that has Domain Admin privileges
                    directly on FS-01, after the domain join has been completed.
#>

# ============================================================
# 0. VARIABLES
# ============================================================
$RootPath      = "C:\CompanyData"
$Departments   = @("Financeiro", "RH", "TI", "Vendas")
$PublicFolder  = "Publico"
$DomainNetbios = "NOVATECH"

# ============================================================
# 1. DIRECTORY PROVISIONING
# ============================================================
Write-Host "`n[1/4] Creating directory structure..." -ForegroundColor Cyan

New-Item -Path $RootPath -ItemType Directory -ErrorAction SilentlyContinue | Out-Null

foreach ($Dept in $Departments) {
    New-Item -Path "$RootPath\$Dept" -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
}
New-Item -Path "$RootPath\$PublicFolder" -ItemType Directory -ErrorAction SilentlyContinue | Out-Null

Write-Host "Directory structure created under $RootPath." -ForegroundColor Green

# ============================================================
# 2. SMB SHARE CREATION
# ============================================================
Write-Host "`n[2/4] Creating SMB share..." -ForegroundColor Cyan

# Share-level permission is intentionally permissive (Everyone - Full Control);
# real access control is enforced at the NTFS level (step 4), following the
# recommended best practice of separating Share vs. NTFS permission layers.
if (-not (Get-SmbShare -Name "CompanyData" -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name "CompanyData" -Path $RootPath -FullAccess "Everyone" | Out-Null
    Write-Host "SMB share 'CompanyData' created successfully." -ForegroundColor Green
} else {
    Write-Host "SMB share 'CompanyData' already exists, skipping creation." -ForegroundColor Yellow
}

# ============================================================
# 3. GROUP NESTING (AGDLP CORE STEP)
# ============================================================
Write-Host "`n[3/4] Nesting Global Groups into Domain Local Groups (AGDLP)..." -ForegroundColor Cyan

foreach ($Dept in $Departments) {
    $DLGroup  = "DL_${Dept}_Modify"
    $GRPGroup = "GRP_${Dept}_RW"

    try {
        Add-ADGroupMember -Identity $DLGroup -Members $GRPGroup -ErrorAction Stop
        Write-Host "  -> $GRPGroup nested inside $DLGroup." -ForegroundColor Green
    } catch {
        Write-Host "  -> Skipped $DLGroup <- $GRPGroup (already nested or group not found): $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

# ============================================================
# 4. NTFS PERMISSIONS (ACLs)
# ============================================================
Write-Host "`n[4/4] Applying NTFS permissions..." -ForegroundColor Cyan

function Set-RootAndPublicPermissions {
    param($FolderPath)

    $Acl = Get-Acl $FolderPath
    $Acl.SetAccessRuleProtection($true, $false)  # Remove inheritance

    $AdminRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        "$DomainNetbios\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow"
    )
    $Acl.AddAccessRule($AdminRule)

    $UsersRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        "$DomainNetbios\Domain Users", "ReadAndExecute", "ContainerInherit, ObjectInherit", "None", "Allow"
    )
    $Acl.AddAccessRule($UsersRule)

    Set-Acl -Path $FolderPath -AclObject $Acl
    Write-Host "  -> Read-only baseline permissions applied to: $FolderPath" -ForegroundColor Green
}

function Set-DepartmentFolderPermissions {
    param($FolderPath, $DeptName)

    if (-not (Test-Path $FolderPath)) {
        Write-Host "  -> Path not found, skipping: $FolderPath" -ForegroundColor Yellow
        return
    }

    $Acl = Get-Acl $FolderPath
    $Acl.SetAccessRuleProtection($true, $false)  # Remove inheritance

    $AdminRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        "$DomainNetbios\Domain Admins", "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow"
    )
    $Acl.AddAccessRule($AdminRule)

    # Domain Local group holds the actual permission (pure AGDLP)
    $DLGroup   = "$DomainNetbios\DL_${DeptName}_Modify"
    $GroupRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        $DLGroup, "Modify", "ContainerInherit, ObjectInherit", "None", "Allow"
    )
    $Acl.AddAccessRule($GroupRule)

    Set-Acl -Path $FolderPath -AclObject $Acl
    Write-Host "  -> AGDLP permissions applied to: $FolderPath (using $DLGroup)" -ForegroundColor Green
}

# Root folder (C:\CompanyData) - baseline read-only for Domain Users
Set-RootAndPublicPermissions -FolderPath $RootPath

# Departmental folders - Modify access via Domain Local groups
foreach ($Dept in $Departments) {
    Set-DepartmentFolderPermissions -FolderPath "$RootPath\$Dept" -DeptName $Dept
}

# Publico folder - read-only for all domain users
Set-RootAndPublicPermissions -FolderPath "$RootPath\$PublicFolder"

Write-Host "`nPhase 2 provisioning completed successfully." -ForegroundColor Cyan
