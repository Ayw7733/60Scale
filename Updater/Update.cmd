@echo off
rem Downloads the newest SixtySim stat weights. Then in game: /reload, /ssscale, Add New Pawn Scales.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-SixtySimPawn.ps1"
echo.
pause
