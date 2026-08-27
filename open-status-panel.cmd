@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\build_status_panel.ps1"
if errorlevel 1 pause
if exist "%~dp0status_panel.html" start "" "%~dp0status_panel.html"
