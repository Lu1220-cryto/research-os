@echo off
echo Installing Obsidian Learning Weekly Reminder...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_weekly_reminder.ps1"
echo.
pause
