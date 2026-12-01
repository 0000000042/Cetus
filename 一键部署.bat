@echo off
chcp 65001 >nul
title Cetus - one-click install
if exist "%~dp0tools\run_source.ps1" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run_source.ps1" %*
  if errorlevel 1 pause
  exit /b
)
echo ==================================================
echo    Cetus  one-click install / update
echo    No Python, no admin rights needed. Just wait.
echo ==================================================
echo.
set "PS1=%~dp0deploy.ps1"
if exist "%PS1%" goto run
set "PS1=%TEMP%\Cetus_deploy.ps1"
if exist "%PS1%" del /q "%PS1%"
echo Downloading installer script...
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/0000000042/Cetus/releases/latest/download/deploy.ps1' -OutFile '%PS1%'"
if not exist "%PS1%" (
  echo.
  echo Download failed. Check your internet connection and run this file again.
  exit /b 1
)
:run
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
set "INSTALL_EXIT=%ERRORLEVEL%"
if not "%INSTALL_EXIT%"=="0" pause
exit /b %INSTALL_EXIT%
