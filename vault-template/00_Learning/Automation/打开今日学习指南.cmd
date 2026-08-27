@echo off
chcp 65001 >nul
set "LEARNING_LANE=%~1"
if "%LEARNING_LANE%"=="" set "LEARNING_LANE=NextUnfinished"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0New-LearningDay.ps1" -Lane "%LEARNING_LANE%" -Apply -Open
if errorlevel 1 pause
