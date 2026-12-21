<#
Run the app on the virtual phone (Android emulator) — no real phone needed.

Usage (from the repository root):
    .\run_emulator.ps1            # start the "vidya_test" virtual phone and run the app
    .\run_emulator.ps1 -Cold      # full restart of the virtual phone (use if it acts strangely)
    .\run_emulator.ps1 -Avd other # use a different virtual phone

Or just double-click run_emulator.bat.

While the app runs:  r = hot reload,  R = hot restart,  q = quit.
#>
param(
    [string]$Avd = "vidya_test",
    [switch]$Cold
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { "$env:LOCALAPPDATA\Android\Sdk" }
$emulator = Join-Path $sdk "emulator\emulator.exe"
$adb = Join-Path $sdk "platform-tools\adb.exe"
if (-not (Test-Path $emulator)) { throw "Android emulator not found at $emulator. Install it from Android Studio > SDK Manager > SDK Tools > Android Emulator." }
if (-not (Test-Path $adb)) { throw "adb not found at $adb. Install Android SDK Platform-Tools from Android Studio > SDK Manager." }

function Get-EmulatorSerial {
    (& $adb devices) | Where-Object { $_ -match '^(emulator-\d+)\s+device$' } | ForEach-Object { $Matches[1] } | Select-Object -First 1
}

$serial = Get-EmulatorSerial
if (-not $serial) {
    Write-Host "Starting virtual phone '$Avd'..."
    $emuArgs = @("-avd", $Avd, "-netdelay", "none", "-netspeed", "full")
    if ($Cold) { $emuArgs += "-no-snapshot-load" }
    Start-Process -FilePath $emulator -ArgumentList $emuArgs | Out-Null

    $deadline = (Get-Date).AddMinutes(4)
    while (-not ($serial = Get-EmulatorSerial)) {
        if ((Get-Date) -gt $deadline) { throw "The virtual phone did not appear within 4 minutes." }
        Start-Sleep -Seconds 2
    }
    Write-Host "Waiting for Android to finish booting on $serial..."
    while ((& $adb -s $serial shell getprop sys.boot_completed 2>$null) -notmatch '1') {
        if ((Get-Date) -gt $deadline) { throw "The virtual phone did not finish booting within 4 minutes." }
        Start-Sleep -Seconds 2
    }
    # Unlock the screen so the app is visible straight away.
    & $adb -s $serial shell input keyevent 82 2>$null | Out-Null
} else {
    Write-Host "Virtual phone already running ($serial)."
}

Write-Host "Running the app on $serial  (r = hot reload, R = restart, q = quit)"
flutter run -d $serial @args
