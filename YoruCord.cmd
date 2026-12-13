@echo off
setlocal
title YoruCord Launcher
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0YoruCord.ps1" %*
set "yoruExit=%ERRORLEVEL%"
if not "%yoruExit%"=="0" if "%~1"=="" pause
exit /b %yoruExit%
