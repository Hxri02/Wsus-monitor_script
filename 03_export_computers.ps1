<#
.SYNOPSIS
    STEP 3 - Exports detailed computer update status from WSUS

.USAGE
    .\03_export_computers.ps1
    .\03_export_computers.ps1 -WsusServer "WSUS-SERVER" -Port 8530
#>

param(
    [string]$WsusServer = "localhost",
    [int]$Port = 8530,
    [string]$OutFile = "C:\Temp\WSUSExport\wsus-computers.json"
)

Import-Module UpdateServices -ErrorAction Stop

$outDir = Split-Path $OutFile -Parent
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

Write-Host "Connecting to WSUS..." -ForegroundColor Cyan
try {
    $wsus = Get-WsusServer -Name $WsusServer -Port $Port -ErrorAction Stop
} catch {
    Write-Error "Could not connect to WSUS server: $($_.Exception.Message)"
    exit 1
}

Write-Host "Getting computers..." -ForegroundColor Cyan
$computers = $wsus.GetComputerTargets()

$result = @()
$i = 0
foreach ($comp in $computers) {
    $i++
    Write-Progress -Activity "Processing computers" -Status $comp.FullDomainName -PercentComplete (($i / $computers.Count) * 100)
    
    try {
        $updateStatus = $comp.GetUpdateInstallationInfo()
        
        $installed = ($updateStatus | Where-Object { $_.InstallationState -eq "Installed" }).Count
        $missing = ($updateStatus | Where-Object { $_.InstallationState -eq "NotInstalled" }).Count
        $failed = ($updateStatus | Where-Object { $_.InstallationState -eq "Failed" }).Count
        $pendingReboot = ($updateStatus | Where-Object { $_.InstallationState -eq "InstalledPendingReboot" }).Count
        
        # Critical missing
        $criticalMissing = $updateStatus | Where-Object {
            $_.InstallationState -eq "NotInstalled" -and
            $_.Update.UpdateClassification.Title -match "Security|Critical"
        }
        
        # Compliance
        $total = $installed + $missing + $failed
        $compliance = if ($total -gt 0) {
            [math]::Round(($installed / $total) * 100, 1)
        } else { 100 }
        
        $result += [PSCustomObject]@{
            hostname         = $comp.FullDomainName
            os               = $comp.OSDescription
            osVersion        = $comp.OSVersion
            osArchitecture   = $comp.OSArchitecture
            ipAddress        = $comp.IPAddress
            lastReported     = $comp.LastReportedStatusTime.ToString("yyyy-MM-dd HH:mm")
            installedUpdates = $installed
            missingUpdates   = $missing
            criticalMissing  = $criticalMissing.Count
            failedUpdates    = $failed
            pendingReboot    = $pendingReboot
            isRebootRequired = $comp.IsRebootRequired
            compliancePercent = $compliance
            updateGroup      = ($comp.GetComputerTargetGroups().Name -join "; ")
            lastSyncTime     = $comp.LastSyncTime.ToString("yyyy-MM-dd HH:mm")
        }
    } catch {
        Write-Warning "Error processing $($comp.FullDomainName): $($_.Exception.Message)"
        # Still add computer without status
        $result += [PSCustomObject]@{
            hostname         = $comp.FullDomainName
            os               = $comp.OSDescription
            osVersion        = $comp.OSVersion
            osArchitecture   = $comp.OSArchitecture
            ipAddress        = $comp.IPAddress
            lastReported     = $comp.LastReportedStatusTime.ToString("yyyy-MM-dd HH:mm")
            installedUpdates = 0
            missingUpdates   = 0
            criticalMissing  = 0
            failedUpdates    = 0
            pendingReboot    = 0
            isRebootRequired = $comp.IsRebootRequired
            compliancePercent = 0
            updateGroup      = ""
            lastSyncTime     = $comp.LastSyncTime.ToString("yyyy-MM-dd HH:mm")
        }
    }
}
Write-Progress -Activity "Processing computers" -Completed

if ($result.Count -eq 0) {
    "[]" | Out-File -FilePath $OutFile -Encoding utf8
} else {
    ConvertTo-Json -InputObject $result -Depth 6 | Out-File -FilePath $OutFile -Encoding utf8
}

Write-Host ""
Write-Host "Done. Exported $($result.Count) computers." -ForegroundColor Green
Write-Host "File: $OutFile" -ForegroundColor Green
Write-Host ""
Write-Host "Nothing was modified in WSUS." -ForegroundColor Gray