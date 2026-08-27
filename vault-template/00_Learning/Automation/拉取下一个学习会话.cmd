@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0New-LearningDay.ps1" -Lane NextUnfinished -Apply -Open
if errorlevel 1 pause
