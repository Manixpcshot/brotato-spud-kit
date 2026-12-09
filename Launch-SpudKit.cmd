@echo off
setlocal
powershell.exe -NoLogo -NoProfile -File "%~dp0Launch-SpudKit.ps1" %*
set "result=%errorlevel%"
if not "%result%"=="0" pause
exit /b %result%
