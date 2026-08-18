# 01_export_simple.ps1 - SIMPLIFIED VERSION
param(
    [string]$WsusServer = "CHNW16WSUS01.BANKBAZAAR.NET",
    [int]$Port = 8530
)

$outDir = "C:\Temp\WSUSExport"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "WSUS Export - Running as: $env:USERDOMAIN\$env:USERNAME" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Cyan

# Load WSUS module
Write-Host "Loading UpdateServices module..." -ForegroundColor Gray
Import-Module UpdateServices -ErrorAction Stop
Write-Host "✅ Module loaded" -ForegroundColor Green

# Connect to WSUS
Write-Host "Connecting to WSUS: $WsusServer`:$Port..." -ForegroundColor Gray
try {
    $wsus = Get-WsusServer -Name $WsusServer -Port $Port -ErrorAction Stop
    Write-Host "✅ Connected!" -ForegroundColor Green
} catch {
    Write-Host "❌ Connection failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ""
    Write-Host "Trying SSL port 8531..." -ForegroundColor Yellow
    try {
        $wsus = Get-WsusServer -Name $WsusServer -Port 8531 -ErrorAction Stop
        Write-Host "✅ Connected via SSL!" -ForegroundColor Green
    } catch {
        Write-Host "❌ SSL also failed: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host ""
        Write-Host "Check:" -ForegroundColor Yellow
        Write-Host "1. hariharanj.a has WSUS permissions" -ForegroundColor Yellow
        Write-Host "2. WSUS service is running on $WsusServer" -ForegroundColor Yellow
        Write-Host "3. Firewall allows port $Port" -ForegroundColor Yellow
        exit 1
    }
}

# Get updates
Write-Host "Getting updates..." -ForegroundColor Gray
$updates = $wsus.GetUpdates()
Write-Host "✅ Found $($updates.Count) updates" -ForegroundColor Green

# Get computers
Write-Host "Getting computers..." -ForegroundColor Gray
$computers = $wsus.GetComputerTargets()
Write-Host "✅ Found $($computers.Count) computers" -ForegroundColor Green

# Save updates (simplified)
Write-Host "Saving updates to JSON..." -ForegroundColor Gray
$updates | Select-Object Title, IsApproved, IsDeclined, Severity, ProductTitle, 
    UpdateClassification, CreationDate, KnowledgeBaseArticles |
    ConvertTo-Json -Depth 3 | Out-File "$outDir\wsus-updates.json" -Encoding utf8

# Save computers (simplified)
Write-Host "Saving computers to JSON..." -ForegroundColor Gray
$computers | Select-Object FullDomainName, OSDescription, LastReportedStatusTime, 
    IsRebootRequired, IPAddress, OSVersion |
    ConvertTo-Json -Depth 3 | Out-File "$outDir\wsus-computers.json" -Encoding utf8

# Summary
$summary = @{
    TotalUpdates = $updates.Count
    TotalComputers = $computers.Count
    ExportDate = Get-Date -Format "yyyy-MM-dd"
    Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
}
$summary | ConvertTo-Json | Out-File "$outDir\wsus-summary.json" -Encoding utf8

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "✅ EXPORT COMPLETE!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Updates: $($updates.Count)" -ForegroundColor Gray
Write-Host "Computers: $($computers.Count)" -ForegroundColor Gray
Write-Host ""
Write-Host "Files saved to: $outDir" -ForegroundColor Cyan
Write-Host ""
Write-Host "Check files:" -ForegroundColor Gray
dir $outDir\*.json