@echo off
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Process-LearningFeedback.ps1" -Apply
if errorlevel 1 pause
