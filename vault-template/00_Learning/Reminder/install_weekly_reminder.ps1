# 安装“每周一 09:00”的 Obsidian 学习提醒计划任务（当前用户，不需要管理员）
# 用法：powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ResearchVault\00_Learning\Reminder\install_weekly_reminder.ps1"

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$checkScript = Join-Path $scriptRoot "check_learning_week.ps1"

if (-not (Test-Path $checkScript)) {
    throw "找不到提醒脚本：$checkScript"
}

$taskPath = "\Obsidian\"
$taskName = "Obsidian Learning Weekly Reminder"
$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $checkScript)
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 09:00
$principal = New-ScheduledTaskPrincipal `
    -UserId ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name) `
    -LogonType Interactive `
    -RunLevel Limited

Register-ScheduledTask `
    -TaskPath $taskPath `
    -TaskName $taskName `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Description "每周一汇报唯一开放的 Obsidian 四 P0 学习池；日期只作建议窗口。" `
    -Force | Out-Null

Write-Host "OK: 已安装计划任务 \Obsidian\$taskName（每周一 09:00）"
Write-Host "测试运行：powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$checkScript`""
