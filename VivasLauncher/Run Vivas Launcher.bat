@echo off
title Vivas Launcher
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0VivasLauncher.ps1"
if errorlevel 1 pause
