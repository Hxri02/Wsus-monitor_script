<#
.SYNOPSIS
    STEP 5 - Exports users with their primary computer's update status
    Requires ActiveDirectory module.

.USAGE
    .\05_export_users.ps1
#>

param(
    [string]$OutFile = "C:\Temp\WSUSExport\wsus-users.json"
)

$outDir = Split-Path $OutFile -Parent
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}

# Check if ActiveDirectory module is available
if (-not (Get-Module ActiveDirectory -ListAvailable)) {
    Write-Warning "ActiveDirectory module not found. Skipping user export."
    "[]" | Out-File -FilePath $OutFile -Encoding utf8
    exit 0
}

Import-Module ActiveDirectory -ErrorAction Stop

Write-Host "Reading users from Active Directory..." -ForegroundColor Cyan

$users = Get-ADUser -Filter * -Properties DisplayName, Department, Title, LastLogonDate, PrimaryComputer, SamAccountName

$computerMapFile = "C:\Temp\WSUSExport\wsus-computers.json"
$computerMap = @{}
if (Test-Path $computerMapFile) {
    try {
        $computers = Get-Content $computerMapFile -Raw | ConvertFrom-Json
        foreach ($c in $computers) {
            $computerMap[$c.hostname] = $c
        }
        Write-Host "  Loaded $($computerMap.Count) computers from WSUS export." -ForegroundColor Gray
    } catch { }
}

$result = @()
$i = 0
foreach ($user in $users) {
    $i++
    Write-Progress -Activity "Processing users" -Status $user.DisplayName -PercentComplete (($i / $users.Count) * 100)
    
    $computerStatus = "Unknown"
    $missingUpdates = 0
    $compliance = 0
    
    if ($user.PrimaryComputer -and $computerMap.ContainsKey($user.PrimaryComputer)) {
        $comp = $computerMap[$user.PrimaryComputer]
        $computerStatus = if ($comp.compliancePercent -ge 95) { "Compliant" } else { "Needs Updates" }
        $missingUpdates = $comp.missingUpdates
        $compliance = $comp.compliancePercent
    }
    
    $result += [PSCustomObject]@{
        name = $user.DisplayName
        samAccountName = $user.SamAccountName
        department = $user.Department
        title = $user.Title
        lastLogon = if ($user.LastLogonDate) { $user.LastLogonDate.ToString("yyyy-MM-dd HH:mm") } else { "" }
        primaryComputer = $user.PrimaryComputer
        computerStatus = $computerStatus
        missingUpdates = $missingUpdates
        compliancePercent = $compliance
    }
}
Write-Progress -Activity "Processing users" -Completed

if ($result.Count -eq 0) {
    "[]" | Out-File -FilePath $OutFile -Encoding utf8
} else {
    ConvertTo-Json -InputObject $result -Depth 6 | Out-File -FilePath $OutFile -Encoding utf8
}

Write-Host "Done. Exported $($result.Count) users." -ForegroundColor Green
Write-Host "File: $OutFile" -ForegroundColor Green