<#
.SYNOPSIS
    STEP 8 - Detects WSUS changes: new updates, approval changes

.USAGE
    .\08_check_changes.ps1
#>

param(
    [string]$WsusServer = "localhost",
    [int]$Port = 8530,
    [string]$SnapshotFile = "C:\Temp\WSUSExport\wsus-snapshot.json",
    [string]$ActivityLogFile = "C:\Temp\WSUSExport\activity-log.json",
    [int]$MaxLogEntries = 300
)

Import-Module UpdateServices -ErrorAction Stop

$outDir = Split-Path $SnapshotFile -Parent
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

$checkTime = Get-Date
$timeLabel = $checkTime.ToString("yyyy-MM-dd HH:mm")

Write-Host "[$timeLabel] Checking WSUS changes..." -ForegroundColor Cyan

try {
    $wsus = Get-WsusServer -Name $WsusServer -Port $Port -ErrorAction Stop
} catch {
    Write-Error "Could not connect to WSUS server: $($_.Exception.Message)"
    exit 1
}

# Get current updates snapshot - only security and critical updates
$updates = $wsus.GetUpdates() | Where-Object {
    $_.UpdateClassification.Title -match "Security|Critical" -or
    $_.IsApproved -or $_.IsDeclined
}

$current = @()
foreach ($u in $updates) {
    $current += [PSCustomObject]@{
        UpdateId       = $u.Id.UpdateId.ToString()
        Title          = $u.Title
        IsApproved     = $u.IsApproved
        IsDeclined     = $u.IsDeclined
        IsSuperseded   = $u.IsSuperseded
        Classification = $u.UpdateClassification.Title
        Severity       = $u.MSRSeverity
        ApprovalStatus = if ($u.IsDeclined) { "Declined" } elseif ($u.IsApproved) { "Approved" } else { "Not Approved" }
    }
}

$newEvents = @()

if (-not (Test-Path $SnapshotFile)) {
    Write-Host "First run - creating baseline" -ForegroundColor Yellow
} else {
    try {
        $previous = Get-Content $SnapshotFile -Raw | ConvertFrom-Json
        $prevById = @{}
        foreach ($p in $previous) { $prevById[$p.UpdateId] = $p }
        
        $currentIds = @{}
        foreach ($c in $current) {
            $currentIds[$c.UpdateId] = $true
            
            if (-not $prevById.ContainsKey($c.UpdateId)) {
                $newEvents += [PSCustomObject]@{
                    time       = $timeLabel
                    type       = "new_update"
                    icon       = "fa-plus-circle"
                    color      = "accent"
                    policyName = $c.Title
                    msg        = "New update published: '$($c.Title)' (Classification: $($c.Classification), Severity: $($c.Severity))"
                    affectedOUs = @()
                }
            } else {
                $p = $prevById[$c.UpdateId]
                if ($p.IsApproved -ne $c.IsApproved -or $p.IsDeclined -ne $c.IsDeclined) {
                    $statusChange = if ($c.IsDeclined) { "Declined" } elseif ($c.IsApproved) { "Approved" } else { "Not Approved" }
                    $prevStatus = if ($p.IsDeclined) { "Declined" } elseif ($p.IsApproved) { "Approved" } else { "Not Approved" }
                    $newEvents += [PSCustomObject]@{
                        time       = $timeLabel
                        type       = "approval_change"
                        icon       = "fa-check-circle"
                        color      = "success"
                        policyName = $c.Title
                        msg        = "'$($c.Title)' approval changed from '$prevStatus' to '$statusChange'"
                        affectedOUs = @()
                    }
                }
                # Check if superseded status changed
                if ($p.IsSuperseded -ne $c.IsSuperseded) {
                    $newEvents += [PSCustomObject]@{
                        time       = $timeLabel
                        type       = "superseded_change"
                        icon       = "fa-exchange-alt"
                        color      = "warning"
                        policyName = $c.Title
                        msg        = "'$($c.Title)' is now $(if ($c.IsSuperseded) { 'superseded by a newer update' } else { 'no longer superseded' })"
                        affectedOUs = @()
                    }
                }
            }
        }
        
        foreach ($p in $previous) {
            if (-not $currentIds.ContainsKey($p.UpdateId)) {
                $newEvents += [PSCustomObject]@{
                    time       = $timeLabel
                    type       = "update_removed"
                    icon       = "fa-trash"
                    color      = "danger"
                    policyName = $p.Title
                    msg        = "Update removed/expired from WSUS: '$($p.Title)'"
                    affectedOUs = @()
                }
            }
        }
    } catch {
        Write-Warning "Could not read previous snapshot: $($_.Exception.Message)"
        Write-Host "Creating new baseline..." -ForegroundColor Yellow
    }
}

if ($newEvents.Count -eq 0) {
    Write-Host "No changes detected" -ForegroundColor Gray
} else {
    Write-Host "Detected $($newEvents.Count) changes:" -ForegroundColor Green
    foreach ($e in $newEvents) {
        Write-Host "  - $($e.msg)" -ForegroundColor Green
    }
}

# Save snapshot
if ($current.Count -eq 0) { "[]" } else {
    ConvertTo-Json -InputObject $current -Depth 4
} | Out-File -FilePath $SnapshotFile -Encoding utf8

# Update activity log
$existingLog = @()
if (Test-Path $ActivityLogFile) {
    try {
        $existingLog = @(Get-Content $ActivityLogFile -Raw | ConvertFrom-Json)
    } catch { $existingLog = @() }
}
$combined = @($newEvents) + $existingLog
if ($combined.Count -gt $MaxLogEntries) {
    $combined = $combined[0..($MaxLogEntries - 1)]
}
if ($combined.Count -eq 0) { "[]" } else {
    ConvertTo-Json -InputObject $combined -Depth 4
} | Out-File -FilePath $ActivityLogFile -Encoding utf8

Write-Host "Snapshot saved: $SnapshotFile" -ForegroundColor Gray
Write-Host "Activity log ($($combined.Count) total entries): $ActivityLogFile" -ForegroundColor Gray