# Finco: start everything (database, backend, emulator, app) with one command.
# Usage: double-click start.bat, or run  .\start.ps1  in PowerShell.

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$sdk = "$env:LOCALAPPDATA\Android\Sdk"
$adb = "$sdk\platform-tools\adb.exe"
$emulator = "$sdk\emulator\emulator.exe"
$avd = 'Medium_Phone'
$package = 'com.vildan.finco'
$apk = "$env:USERPROFILE\Downloads\Finco.apk"

function Step($msg) { Write-Host "`n>> $msg" -ForegroundColor Cyan }

# 1. Database
Step 'Database'
$pg = Get-Service postgresql-x64-18 -ErrorAction SilentlyContinue
if (-not $pg) {
    Write-Host 'PostgreSQL service not found.' -ForegroundColor Red
} elseif ($pg.Status -ne 'Running') {
    try { Start-Service postgresql-x64-18; Write-Host 'PostgreSQL started.' }
    catch { Write-Host 'PostgreSQL is stopped. Run this script as Administrator once to start it.' -ForegroundColor Yellow }
} else { Write-Host 'PostgreSQL is running.' }

# 2. Backend (own window, stays open)
Step 'Backend'
$busy = Get-NetTCPConnection -LocalPort 8000 -State Listen -ErrorAction SilentlyContinue
if ($busy) {
    Write-Host 'Backend already running on port 8000.'
} else {
    Start-Process powershell -ArgumentList '-NoExit', '-Command',
        "`$host.UI.RawUI.WindowTitle='Finco backend'; cd '$root\backend'; uv run uvicorn app.main:app --host 0.0.0.0 --port 8000"
    Write-Host 'Backend window opened.'
}

# 3. Emulator
Step 'Emulator'
$running = (& $adb devices) -match 'emulator-\d+\s+device'
if ($running) {
    Write-Host 'Emulator already running.'
} else {
    Start-Process $emulator -ArgumentList '-avd', $avd, '-no-boot-anim'
    Write-Host 'Waiting for the phone to boot...'
    & $adb wait-for-device
    while ((& $adb shell getprop sys.boot_completed 2>$null) -ne '1') { Start-Sleep 2 }
    Write-Host 'Phone is ready.'
}

# 4. App
Step 'App'
$installed = (& $adb shell pm list packages $package) -match $package
if (-not $installed) {
    if (Test-Path $apk) {
        Write-Host 'Installing Finco...'
        & $adb install $apk | Out-Null
    } else {
        Write-Host "Finco is not installed and $apk was not found." -ForegroundColor Red
        exit 1
    }
}
& $adb shell "monkey -p $package -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1"

Write-Host "`nFinco is running. Close the 'Finco backend' window and the emulator to stop." -ForegroundColor Green
