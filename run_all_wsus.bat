@echo off
echo ========================================
echo WSUS Dashboard - Complete Setup v2
echo ========================================
echo.

echo Step 1: Export WSUS data (as hariharanj.a)
echo RUN THIS MANUALLY FIRST in a separate window:
echo   runas /user:BANKBAZAAR\hariharanj.a powershell.exe
echo   Then run: cd C:\Users\t-hariharan.j\Downloads\WSUS-Monitor\scripts
echo   Then run: .\01_export_simple.ps1
echo.
echo Press any key after Step 1 completes...
pause

echo.
echo Step 2: Merging updates into dashboard...
cd C:\Users\t-hariharan.j\Downloads\WSUS-Monitor\scripts
if exist "C:\Temp\WSUSExport\wsus-updates.json" (
    python 02_merge_updates.py --json "C:\Temp\WSUSExport\wsus-updates.json" --summary "C:\Temp\WSUSExport\wsus-summary.json" --dashboard "..\dashboard\WSUS_Dashboard.html" --output "..\dashboard\WSUS_Dashboard.html"
) else (
    echo ERROR: wsus-updates.json not found - Step 1 didn't complete!
    pause
    exit /b 1
)

echo.
echo Step 3: Merging computers into dashboard...
if exist "C:\Temp\WSUSExport\wsus-computers.json" (
    python 04_merge_computers.py --json "C:\Temp\WSUSExport\wsus-computers.json" --dashboard "..\dashboard\WSUS_Dashboard.html" --output "..\dashboard\WSUS_Dashboard.html"
) else (
    echo ERROR: wsus-computers.json not found - Step 1 didn't complete!
    pause
    exit /b 1
)

echo.
echo Step 4: Merging dashboard data...
python 07_merge_dashboard.py --computers "C:\Temp\WSUSExport\wsus-computers.json" --updates "C:\Temp\WSUSExport\wsus-updates.json" --dashboard "..\dashboard\WSUS_Dashboard.html" --output "..\dashboard\WSUS_Dashboard.html"

echo.
echo Step 5: Check for changes (as hariharanj.a)
echo RUN THIS MANUALLY in the hariharanj.a PowerShell window:
echo   cd C:\Users\t-hariharan.j\Downloads\WSUS-Monitor\scripts
echo   .\08_check_changes.ps1
echo.

echo Step 6: Merging activity log...
if exist "C:\Temp\WSUSExport\activity-log.json" (
    python 09_merge_activity.py --json "C:\Temp\WSUSExport\activity-log.json" --dashboard "..\dashboard\WSUS_Dashboard.html" --output "..\dashboard\WSUS_Dashboard.html"
) else (
    echo No activity log yet (first run)
)

echo.
echo ========================================
echo ✅ COMPLETE! Opening dashboard...
echo ========================================
start C:\Users\t-hariharan.j\Downloads\WSUS-Monitor\dashboard\WSUS_Dashboard.html
pause