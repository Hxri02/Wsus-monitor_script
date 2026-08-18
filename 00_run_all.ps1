# 00_run_all.ps1 - Runs all steps as hariharanj.a

param(
    [string]$RunAsUser = "BANKBAZAAR\hariharanj.a"
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$dashboard = "..\dashboard\WSUS_Dashboard.html"
$outDir = "C:\Temp\WSUSExport"

# Check if running as the right user
$currentUser = "$env:USERDOMAIN\$env:USERNAME"

if ($currentUser -ne $RunAsUser) {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Running as: $currentUser" -ForegroundColor Yellow
    Write-Host "Required: $RunAsUser" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Restarting as $RunAsUser..." -ForegroundColor Cyan
    Write-Host "Enter password when prompted." -ForegroundColor Gray
    
    # Restart the entire script as the correct user
    $scriptPath = $MyInvocation.MyCommand.Path
    $arguments = "-NoExit -Command `"cd '$scriptDir'; & '$scriptPath' -RunAsUser '$RunAsUser'`""
    Start-Process -FilePath "runas.exe" -ArgumentList "/user:$RunAsUser `"powershell.exe $arguments`"" -Wait
    
    Write-Host "Done. Exiting." -ForegroundColor Gray
    exit 0
}

# If we get here, we're running as the correct user
Write-Host "✅ Running as: $currentUser" -ForegroundColor Green

# Define steps
function Run-Step($number, $description, $action) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " Step $number - $description" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    try {
        & $action
        if ($LASTEXITCODE -ne 0) {
            throw "Exited with code $LASTEXITCODE"
        }
    } catch {
        Write-Host ""
        Write-Host "STEP $number FAILED: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

# Run steps
Run-Step 1 "Export WSUS data" { .\01_export_wsus.ps1 -RunAsUser $RunAsUser }
Run-Step 2 "Merge updates into dashboard" { 
    python 02_merge_updates.py --json "$outDir\wsus-updates.json" --summary "$outDir\wsus-summary.json" --dashboard $dashboard --output $dashboard 
}
Run-Step 3 "Export computers" { .\03_export_computers.ps1 -RunAsUser $RunAsUser }
Run-Step 4 "Merge computers" { 
    python 04_merge_computers.py --json "$outDir\wsus-computers.json" --dashboard $dashboard --output $dashboard 
}
Run-Step 8 "Check for changes" { .\08_check_changes.ps1 -RunAsUser $RunAsUser }

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host " All steps complete!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Opening dashboard..." -ForegroundColor Gray
Start-Process $dashboard