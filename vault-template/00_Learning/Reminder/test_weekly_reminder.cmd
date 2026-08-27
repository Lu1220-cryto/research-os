@echo off
echo Running reminder test (a Windows notification should appear)...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0check_learning_week.ps1"
echo.
pause
