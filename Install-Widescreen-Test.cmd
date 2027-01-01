@echo off
setlocal DisableDelayedExpansion
title Harikiri Saisei - Widescreen Test Setup
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0Installer\Widescreen\Install-WidescreenTest.ps1" %*
set "RESULT=%ERRORLEVEL%"
echo.
if not "%RESULT%"=="0" echo Setup stopped. Check the error and any build logs above.
pause
exit /b %RESULT%
