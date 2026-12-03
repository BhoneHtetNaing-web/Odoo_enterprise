# ============================================================
# ENTERPRISE IT OPERATIONS
# Workstation Health Check
# Version: 1.0.0
# Platform: Windows 11 / PowerShell 5.1+
# Purpose: IT Technician Workstation Diagnostics
# ============================================================

$ErrorActionPreference = "Stop"

# Project paths
$ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ReportPath = Join-Path $ProjectRoot "reports"

if (!(Test-Path $ReportPath)) {
    New-Item -ItemType Directory -Path $ReportPath -Force |
        Out-Null
}

$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$ComputerName = $env:COMPUTERNAME

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " ENTERPRISE IT WORKSTATION DIAGNOSTICS" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

try {
    # 1. Operating System
    $OS = Get-CimInstance Win32_OperatingSystem

    # 2. Computer System
    $System = Get-CimInstance Win32_ComputerSystem

    # 3. Processor
    $CPU = Get-CimInstance Win32_Processor |
        Select-Object -First 1

    # 4. Memory
    $TotalRAM = [math]::Round(
        $System.TotalPhysicalMemory / 1GB, 2
    )

    $FreeRAM = [math]::Round(
        $OS.FreePhysicalMemory / 1MB, 2
    )

    $UsedRAM = [math]::Round(
        $TotalRAM - $FreeRAM, 2
    )

    # 5. Disk Information
    $Disks = Get-CimInstance Win32_LogicalDisk `
        -Filter "DriveType=3" |
        ForEach-Object {
            $FreeGB = [math]::Round($_.FreeSpace / 1GB, 2)
            $TotalGB = [math]::Round($_.Size / 1GB, 2)

            [pscustomobject]@{
                Drive       = $_.DeviceID
                TotalGB     = $TotalGB
                FreeGB      = $FreeGB
                UsedPercent = if ($_.Size -gt 0) {
                    [math]::Round(
                        (($_.Size - $_.FreeSpace) / $_.Size) * 100, 2
                    )
                } else { 0 }
            }
        }

    # 6. Network Adapters
    $Network = Get-NetIPConfiguration |
        Where-Object {
            $_.IPv4Address -or $_.IPv4DefaultGateway
        } |
        ForEach-Object {
            [pscustomobject]@{
                Interface = $_.InterfaceAlias
                IPv4      = if ($_.IPv4Address) {
                    ($_.IPv4Address.IPAddress -join ", ")
                } else { "N/A" }
                Gateway   = if ($_.IPv4DefaultGateway) {
                    ($_.IPv4DefaultGateway.NextHop -join ", ")
                } else { "N/A" }
                DNS       = if ($_.DNSServer) {
                    ($_.DNSServer.ServerAddresses -join ", ")
                } else { "N/A" }
            }
        }

    # 7. System Uptime
    $Uptime = (Get-Date) - $OS.LastBootUpTime

    # 8. Build Report
    $Report = [pscustomobject]@{
        ReportMetadata = [pscustomobject]@{
            GeneratedAt = (Get-Date).ToString("o")
            Computer    = $ComputerName
            Technician  = $env:USERNAME
            ToolVersion = "1.0.0"
        }

        OperatingSystem = [pscustomobject]@{
            Name         = $OS.Caption
            Version      = $OS.Version
            Build        = $OS.BuildNumber
            Architecture = $OS.OSArchitecture
        }

        Hardware = [pscustomobject]@{
            Manufacturer = $System.Manufacturer
            Model        = $System.Model
            Processor    = $CPU.Name
            LogicalCores = $CPU.NumberOfLogicalProcessors
            TotalRAMGB   = $TotalRAM
            UsedRAMGB    = $UsedRAM
            FreeRAMGB    = $FreeRAM
        }

        Storage = @($Disks)

        Network = @($Network)

        SystemStatus = [pscustomobject]@{
            LastBootTime = $OS.LastBootUpTime
            UptimeDays   = [math]::Round($Uptime.TotalDays, 2)
            UptimeHours  = [math]::Round($Uptime.TotalHours, 2)
        }
    }

    # 9. Export JSON
    $FileName = "Health-$ComputerName-$Timestamp.json"
    $OutputFile = Join-Path $ReportPath $FileName

    $Report | ConvertTo-Json -Depth 6 |
        Set-Content -Path $OutputFile -Encoding UTF8

    # 10. Display Results
    Write-Host "`n[OK] System Information Collected" -ForegroundColor Green

    Write-Host "`nComputer: $ComputerName"
    Write-Host "OS: $($OS.Caption)"
    Write-Host "CPU: $($CPU.Name)"
    Write-Host "RAM: $TotalRAM GB"
    Write-Host "Uptime: $([math]::Round($Uptime.TotalHours, 2)) Hours"

    Write-Host "`nStorage:" -ForegroundColor Yellow
    $Disks | Format-Table -AutoSize

    Write-Host "`nNetwork:" -ForegroundColor Yellow
    $Network | Format-Table -AutoSize

    Write-Host "`nReport saved: $OutputFile" -ForegroundColor Green

}
catch {
    Write-Host "`n[ERROR] Diagnostic failed!" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

Write-Host "`nDiagnostic completed successfully." -ForegroundColor Green