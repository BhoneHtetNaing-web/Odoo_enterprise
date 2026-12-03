# ============================================================
# ENTERPRISE IT OPERATIONS
# Network Health & Troubleshooting
# Version: 1.1.0
# Read-only diagnostic - no network configuration changes
# ============================================================

$ErrorActionPreference = "Continue"

$ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ReportPath = Join-Path $ProjectRoot "reports"

New-Item -ItemType Directory -Path $ReportPath -Force |
Out-Null

$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$Results = @()

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " ENTERPRISE NETWORK HEALTH DIAGNOSTICS" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. Adapter Information
$Adapters = Get-NetAdapter

foreach ($Adapter in $Adapters) {

    $IPConfig = Get-NetIPConfiguration `
        -InterfaceIndex $Adapter.ifIndex `
        -ErrorAction SilentlyContinue

    $IPv4 = Get-NetIPAddress `
        -InterfaceIndex $Adapter.ifIndex `
        -AddressFamily IPv4 `
        -ErrorAction SilentlyContinue |
    Where-Object {
        $_.IPAddress -notlike "127.*"
    } |
    Select-Object -First 1

    $Gateway = $IPConfig.IPv4DefaultGateway.NextHop |
    Select-Object -First 1

    $DHCP = Get-CimInstance Win32_NetworkAdapterConfiguration |
    Where-Object {
        $_.InterfaceIndex -eq $Adapter.ifIndex
    } |
    Select-Object -First 1

    if ($Adapter.Status -ne "Up") {
        $IPStatus = "Disconnected - Check Physical Link"
    }
    elseif (!$IPv4) {
        $IPStatus = "No IPv4 Address"
    }
    elseif ($IPv4.IPAddress -like "169.254.*") {
        $IPStatus = "APIPA - Investigate DHCP"
    }
    else {
        $IPStatus = "OK"
    }

    if ($IPv4.IPAddress -like "169.254.*") {
        $IPStatus = "APIPA - DHCP Investigation Required"
    }
    elseif (!$IPv4) {
        $IPStatus = "No IPv4 Address"
    }
    elseif ($Adapter.Status -ne "Up") {
        $IPStatus = "Adapter Not Connected"
    }

    $Results += [pscustomobject]@{
        Adapter   = $Adapter.Name
        Status    = $Adapter.Status
        LinkSpeed = $Adapter.LinkSpeed
        IPv4      = $IPv4.IPAddress
        DHCP      = $DHCP.DHCPEnabled
        Gateway   = $Gateway
        IPStatus  = $IPStatus
    }
}

Write-Host "`n[1] Network Adapters" -ForegroundColor Yellow
$Results | Format-Table -AutoSize

# 2. Active Default Gateway
$ActiveConfigs = Get-NetIPConfiguration |
Where-Object {
    $_.IPv4DefaultGateway
}

$GatewayTests = @()

foreach ($Config in $ActiveConfigs) {

    $GatewayIP = $Config.IPv4DefaultGateway.NextHop

    $Ping = Test-Connection `
        -ComputerName $GatewayIP `
        -Count 2 `
        -Quiet `
        -ErrorAction SilentlyContinue

    $GatewayTests += [pscustomobject]@{
        Interface = $Config.InterfaceAlias
        Gateway   = $GatewayIP
        Reachable = [bool]$Ping
    }
}

Write-Host "`n[2] Gateway Connectivity" -ForegroundColor Yellow
$GatewayTests | Format-Table -AutoSize

# 3. DNS Resolution
$DNSResult = $null

try {
    $DNSResult = Resolve-DnsName `
        -Name "microsoft.com" `
        -Type A `
        -DnsOnly `
        -ErrorAction Stop |
    Select-Object -First 1

    $DNSStatus = "PASS"
}
catch {
    $DNSStatus = "FAIL"
}

Write-Host "`n[3] DNS Resolution: $DNSStatus" -ForegroundColor Yellow

# 4. Internet HTTPS Connectivity
$InternetTest = Test-NetConnection `
    -ComputerName "www.microsoft.com" `
    -Port 443 `
    -WarningAction SilentlyContinue

$InternetStatus = if ($InternetTest.TcpTestSucceeded) {
    "PASS"
}
else {
    "FAIL"
}

Write-Host "[4] Internet HTTPS: $InternetStatus" -ForegroundColor Yellow

# 5. Generate Recommendations
$Recommendations = @()

foreach ($Result in $Results) {

    if ($Result.IPStatus -like "APIPA*") {
        $Recommendations += "$($Result.Adapter): Check Ethernet cable, switch port and DHCP availability."
    }

    if ($Result.Status -ne "Up") {
        $Recommendations += "$($Result.Adapter): Adapter is not connected."
    }
}

if ($DNSStatus -eq "FAIL") {
    $Recommendations += "Investigate DNS server configuration and DNS connectivity."
}

if ($InternetStatus -eq "FAIL") {
    $Recommendations += "Investigate gateway, firewall, proxy and outbound TCP 443 connectivity."
}

if ($Recommendations.Count -eq 0) {
    $Recommendations += "No immediate network issues detected by these checks."
}

# 6. Export Report
$Report = [pscustomobject]@{
    Metadata        = [pscustomobject]@{
        Computer    = $env:COMPUTERNAME
        Technician  = $env:USERNAME
        GeneratedAt = (Get-Date).ToString("o")
        Version     = "1.1.0"
    }

    Adapters        = @($Results)
    GatewayTests    = @($GatewayTests)

    Connectivity    = [pscustomobject]@{
        DNS   = $DNSStatus
        HTTPS = $InternetStatus
    }

    Recommendations = @($Recommendations)
}

$OutputFile = Join-Path $ReportPath `
    "Network-$env:COMPUTERNAME-$Timestamp.json"

$Report | ConvertTo-Json -Depth 6 |
Set-Content -Path $OutputFile -Encoding UTF8

Write-Host "`n[5] Recommendations" -ForegroundColor Yellow

$Recommendations | ForEach-Object {
    Write-Host "- $_"
}

Write-Host "`nReport: $OutputFile" -ForegroundColor Green
Write-Host "Network diagnostics completed." -ForegroundColor Green