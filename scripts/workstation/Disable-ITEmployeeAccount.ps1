# ============================================================
# ENTERPRISE IT OPERATIONS
# Employee Offboarding
# Version: 1.0.0
# Security: Controlled Account Deactivation
# ============================================================

$ErrorActionPreference = "Stop"

$Username = "lab.employee01"
$EmployeeID = "EMP-2026-001"
$Reason = "Employee Resignation"

$ProjectRoot = Split-Path -Parent (
    Split-Path -Parent $PSScriptRoot
)

$LogDirectory = Join-Path $ProjectRoot "logs"
$LogFile = Join-Path $LogDirectory "employee-offboarding.jsonl"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " EMPLOYEE OFFBOARDING" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. Verify Administrator Privileges

$Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

$IsAdmin = $Principal.IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (!$IsAdmin) {
    Write-Host "[ERROR] Run as Administrator." -ForegroundColor Red
    exit 1
}

# 2. Verify Employee Account

$Employee = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue

if (!$Employee) {
    Write-Host "[ERROR] Employee account not found." -ForegroundColor Red
    exit 1
}

if (!$Employee.Enabled) {
    Write-Host "[WARNING] Account is already disabled." -ForegroundColor Yellow
    exit 0
}

# 3. Confirmation

Write-Host "`nEmployee: $Username" -ForegroundColor Yellow
Write-Host "Employee ID: $EmployeeID"
Write-Host "Reason: $Reason"

$Confirmation = Read-Host "`nConfirm account deactivation? (YES/NO)"

if ($Confirmation -cne "YES") {
    Write-Host "[CANCELLED] No changes made." -ForegroundColor Yellow
    exit 0
}

# 4. Disable Account

try {

    Disable-LocalUser -Name $Username -ErrorAction Stop

    # 5. Verify Account Status

    $UpdatedEmployee = Get-LocalUser -Name $Username

    if ($UpdatedEmployee.Enabled) {
        throw "Account disable verification failed."
    }

    # 6. Create Audit Record

    New-Item -ItemType Directory `
        -Path $LogDirectory -Force | Out-Null

    $AuditRecord = [PSCustomObject]@{
        Timestamp = (Get-Date).ToString("o")
        EmployeeID = $EmployeeID
        Username = $Username
        Action = "Account Disabled"
        Reason = $Reason
        PreviousStatus = "Enabled"
        CurrentStatus = "Disabled"
        Technician = $env:USERNAME
        Result = "Success"
    }

    $AuditRecord |
        ConvertTo-Json -Compress |
        Add-Content -Path $LogFile -Encoding UTF8

    # 7. Final Report

    Write-Host "`n=== OFFBOARDING RESULT ===" -ForegroundColor Cyan

    Get-LocalUser -Name $Username |
        Format-List Name, Enabled, Description

    Write-Host "[SUCCESS] Account deactivated." -ForegroundColor Green
    Write-Host "[SUCCESS] Audit record saved." -ForegroundColor Green
    Write-Host "Audit: $LogFile"

}
catch {

    Write-Host "[ERROR] Offboarding failed." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red

    exit 1
}