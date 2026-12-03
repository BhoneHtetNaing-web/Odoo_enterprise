# ============================================================
# ENTERPRISE IT OPERATIONS
# Employee Account Provisioning
# Version: 1.0.0
# Environment: Windows 11 Pro
# Security: Least Privilege
# ============================================================

$ErrorActionPreference = "Stop"

$Username = "lab.employee01"
$FullName = "Lab Employee 01"
$Description = "EMP-2026-001 | Operations | IT Lab Account"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " EMPLOYEE ACCOUNT PROVISIONING" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. Verify Administrator Privileges

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()

$Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

$IsAdmin = $Principal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (!$IsAdmin) {
    Write-Host "[ERROR] Run PowerShell as Administrator." -ForegroundColor Red
    exit 1
}

# 2. Check Existing Account

$ExistingUser = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue

if ($ExistingUser) {
    Write-Host "[WARNING] Account already exists: $Username" -ForegroundColor Yellow
    exit 0
}

# 3. Request Secure Password

Write-Host "`nEnter a secure password for the lab account." -ForegroundColor Yellow

$Password = Read-Host "Password" -AsSecureString

$BSTR = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)

try {
    $PlainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($BSTR)

    if ($PlainPassword.Length -lt 12) {
        throw "Password must contain at least 12 characters."
    }
}
finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
    $PlainPassword = $null
}

# 4. Create Standard User

try {

    $NewUser = New-LocalUser `
        -Name $Username `
        -FullName $FullName `
        -Description $Description `
        -Password $Password `
        -ErrorAction Stop

    Write-Host "`n[OK] Account created." -ForegroundColor Green

    # 5. Verify Standard Users Membership

    $UsersGroup = Get-LocalGroup -SID "S-1-5-32-545"

    $Members = Get-LocalGroupMember `
        -Group $UsersGroup.Name

    $IsStandardMember = $Members |
        Where-Object { $_.SID.Value -eq $NewUser.SID.Value }

    if (!$IsStandardMember) {
        Add-LocalGroupMember `
            -Group $UsersGroup.Name `
            -Member $Username

        Write-Host "[OK] Standard Users membership assigned." -ForegroundColor Green
    }

    # 6. Verify No Administrator Membership

    $AdminGroup = Get-LocalGroup -SID "S-1-5-32-544"

    $AdminMembers = Get-LocalGroupMember `
        -Group $AdminGroup.Name

    $IsAdminMember = $AdminMembers |
        Where-Object { $_.SID.Value -eq $NewUser.SID.Value }

    if ($IsAdminMember) {
        Write-Host "[ERROR] Unexpected administrator membership!" -ForegroundColor Red
    }
    else {
        Write-Host "[OK] No local Administrator membership." -ForegroundColor Green
    }

    # 7. Export Provisioning Record

    $ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

    $LogDirectory = Join-Path $ProjectRoot "logs"

    New-Item -ItemType Directory -Path $LogDirectory -Force |
        Out-Null

    $AuditRecord = [pscustomobject]@{
        Timestamp = (Get-Date).ToString("o")
        EmployeeID = "EMP-2026-001"
        Username = $Username
        FullName = $FullName
        Department = "Operations"
        AccountStatus = "Created"
        AccessLevel = "Standard User"
        AdministratorAccess = [bool]$IsAdminMember
        Technician = $env:USERNAME
    }

    $LogFile = Join-Path $LogDirectory "account-provisioning.json"

    $AuditRecord |
        ConvertTo-Json -Depth 4 |
        Add-Content -Path $LogFile -Encoding UTF8

    Write-Host "`n=== PROVISIONING SUMMARY ===" -ForegroundColor Cyan

    Get-LocalUser -Name $Username |
        Format-List Name, FullName, Enabled, Description

    Write-Host "[SUCCESS] Provisioning completed." -ForegroundColor Green
    Write-Host "Audit: $LogFile" -ForegroundColor Green

}
catch {
    Write-Host "[ERROR] Provisioning failed." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
}
finally {
    $Password = $null
}