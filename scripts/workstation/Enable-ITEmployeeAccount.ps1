# ============================================================
# ENTERPRISE IT OPERATIONS
# Employee Account Re-activation
# Version: 1.0.0
# Security: Least Privilege
# ============================================================

$ErrorActionPreference = "Stop"

$Username = "lab.employee01"
$EmployeeID = "EMP-2026-001"
$Reason = "Employee Reinstatement"

$ProjectRoot = Split-Path -Parent (
    Split-Path -Parent $PSScriptRoot
)

$LogDirectory = Join-Path $ProjectRoot "logs"
$LogFile = Join-Path $LogDirectory "employee-offboarding.jsonl"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " EMPLOYEE ACCOUNT RE-ACTIVATION" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. Administrator Verification

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

$IsAdmin = $Principal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (!$IsAdmin) {
    Write-Host "[ERROR] Run as Administrator." -ForegroundColor Red
    exit 1
}

# 2. Account Verification

$Employee = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue

if (!$Employee) {
    Write-Host "[ERROR] Employee account not found." -ForegroundColor Red
    exit 1
}

if ($Employee.Enabled) {
    Write-Host "[WARNING] Account is already enabled." -ForegroundColor Yellow
    exit 0
}

# 3. Confirmation

Write-Host "`nEmployee: $Username" -ForegroundColor Yellow
Write-Host "Employee ID: $EmployeeID"
Write-Host "Reason: $Reason"

$Confirmation = Read-Host "`nConfirm account re-activation? (YES/NO)"

if ($Confirmation -ine "YES") {
    Write-Host "[CANCELLED] No changes made." -ForegroundColor Yellow
    exit 0
}

# 4. Enable Account

try {

    Enable-LocalUser -Name $Username -ErrorAction Stop

    # 5. Verify Account Status

    $UpdatedEmployee = Get-LocalUser -Name $Username

    if (!$UpdatedEmployee.Enabled) {
        throw "Account re-activation verification failed."
    }

    # 6. Verify Least Privilege

    $AdminGroup = Get-LocalGroup -SID "S-1-5-32-544"

    $AdminMembers = Get-LocalGroupMember -Group $AdminGroup.Name

    $IsAdminMember = $AdminMembers |
        Where-Object { $_.SID.Value -eq $UpdatedEmployee.SID.Value }

    if ($IsAdminMember) {
        throw "Security violation: Employee has Administrator access."
    }

    # 7. Audit Record

    New-Item -ItemType Directory `
        -Path $LogDirectory -Force | Out-Null

    $AuditRecord = [PSCustomObject]@{
        Timestamp = (Get-Date).ToString("o")
        EmployeeID = $EmployeeID
        Username = $Username
        Action = "Account Re-activated"
        Reason = $Reason
        PreviousStatus = "Disabled"
        CurrentStatus = "Enabled"
        AccessLevel = "Standard User"
        AdministratorAccess = $false
        Technician = $env:USERNAME
        Result = "Success"
    }

    $AuditRecord |
        ConvertTo-Json -Compress |
        Add-Content -Path $LogFile -Encoding UTF8

    # 8. Final Report

    Write-Host "`n=== RE-ACTIVATION RESULT ===" -ForegroundColor Cyan

    Get-LocalUser -Name $Username |
        Format-List Name, Enabled, Description

    Write-Host "[SUCCESS] Account re-activated." -ForegroundColor Green
    Write-Host "[SUCCESS] Administrator access not granted." -ForegroundColor Green
    Write-Host "[SUCCESS] Audit record saved." -ForegroundColor Green

}
catch {

    Write-Host "[ERROR] Re-activation failed." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red

    exit 1
}