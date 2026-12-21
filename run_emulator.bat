@echo off
rem Double-click to run the app on the virtual phone (Android emulator).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_emulator.ps1" %*
pause
