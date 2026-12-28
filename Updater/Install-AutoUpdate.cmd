@echo off
rem Makes Windows download the newest SixtySim stat weights every Tuesday and Friday.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-AutoUpdate.ps1"
echo.
pause
