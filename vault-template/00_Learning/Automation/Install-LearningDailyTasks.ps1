[CmdletBinding()]
param(
    [string]$MorningAt = "08:30",
    [string]$EveningAt = "20:30"
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$reminderScript = Join-Path $scriptRoot "Invoke-LearningReminder.ps1"
if (-not (Test-Path -LiteralPath $reminderScript -PathType Leaf)) { throw "Reminder script not found: $reminderScript" }

$taskPath = "\Obsidian\"
$principal = New-ScheduledTaskPrincipal `
    -UserId ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name) `
    -LogonType Interactive `
    -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

$definitions = @(
    [PSCustomObject]@{ Name = "Obsidian Learning Daily Guide"; Mode = "Morning"; At = $MorningAt; Description = "弹性拉取模式晨间静默检查；不自动生成学习会话。" },
    [PSCustomObject]@{ Name = "Obsidian Learning Daily Feedback"; Mode = "Evening"; At = $EveningAt; Description = "仅汇总已拉取但未收尾的学习会话；无会话时静默。" }
)

foreach ($definition in $definitions) {
    $arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}" -Mode {1}' -f $reminderScript, $definition.Mode
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arguments
    $trigger = New-ScheduledTaskTrigger -Daily -At $definition.At
    Register-ScheduledTask -TaskPath $taskPath -TaskName $definition.Name -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description $definition.Description -Force | Out-Null
}

foreach ($definition in $definitions) {
    $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $definition.Name
    $info = Get-ScheduledTaskInfo -TaskPath $taskPath -TaskName $definition.Name
    Write-Output ("TASK={0}; STATE={1}; NEXT={2}" -f $task.TaskName, $task.State, $info.NextRunTime)
}
