@echo off
chcp 65001 > nul
cd /d "%~dp0"
echo Resetting settings and restarting...
powershell.exe -ExecutionPolicy Bypass -File "%~dp0ScreenshotSync.ps1" -Reset
pause
