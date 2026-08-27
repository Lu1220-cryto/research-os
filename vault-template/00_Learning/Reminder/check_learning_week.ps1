# Obsidian 学习周提醒：每周一 09:00 运行
# 规则：唯一 completed:false 的周卡是当前四 P0 任务池；日期只作建议窗口。
# 窗口已过时显示中性“弹性延续”，多个开放池才提示状态冲突。
# 仅通知，不修改任何 vault 文件（除 append 运行日志）。

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$vaultRoot  = Split-Path -Parent (Split-Path -Parent $scriptRoot)
$weekDir    = Join-Path $vaultRoot "00_Learning\Weeks"
$logPath    = Join-Path $scriptRoot "reminder_runs.log"

function Write-ReminderLog {
    param([string]$Message)
    try {
        $line = "{0} | {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message
        Add-Content -Path $logPath -Value $line -Encoding UTF8
    } catch {
        # 日志失败不能阻止通知
    }
}

$today = [datetime]::Today
$openWeeks = @()
$anyWeek = $false

if (Test-Path $weekDir) {
    $weekFiles = Get-ChildItem -Path $weekDir -Filter *.md -File | Sort-Object Name
    foreach ($file in $weekFiles) {
        try {
            $content = Get-Content -Path $file.FullName -Raw -Encoding UTF8
            $get = { param([string]$name)
                $m = [regex]::Match($content, "(?m)^$([regex]::Escape($name)):\s*(.+)$")
                if ($m.Success) { return $m.Groups[1].Value.Trim().Trim('"').Trim("'") }
                return $null
            }
            $completedText = (& $get "completed")
            $isCompleted = ($completedText -eq "true")
            $weekNum  = (& $get "week_number")
            $p0Done   = (& $get "p0_done")
            $p0Total  = (& $get "p0_total")
            $startText = (& $get "week_start")
            $endText   = (& $get "week_end")
            $dueText   = (& $get "due")

            $start = [datetime]::MinValue; $end = [datetime]::MinValue; $due = [datetime]::MinValue
            $startOk = $false; $endOk = $false; $dueOk = $false
            if ($startText) { $startOk = [datetime]::TryParse($startText, [ref]$start) }
            if ($endText)   { $endOk   = [datetime]::TryParse($endText, [ref]$end) }
            if ($dueText)   { $dueOk   = [datetime]::TryParse($dueText, [ref]$due) }

            $anyWeek = $true
            if (-not $isCompleted) {
                $openWeeks += [pscustomobject]@{
                    Week = if ($weekNum) { "W{0}" -f $weekNum } else { $file.BaseName }
                    Done = $p0Done
                    Total = $p0Total
                    Due = if ($dueOk) { $due.Date } else { $null }
                }
            }
        } catch {
            Write-ReminderLog "PARSE_WARN: $($file.Name) :: $($_.Exception.Message)"
        }
    }
}

if (-not $anyWeek) {
    $title = "Obsidian 学习提醒"
    $text  = "00_Learning\Weeks 里还没有学习周卡。请先打开 00 Learning Dashboard 并按模板创建 W01。"
    Write-ReminderLog "NO_WEEK_CARDS"
} elseif ($openWeeks.Count -gt 1) {
    $title = "Obsidian 学习提醒：任务池冲突"
    $text  = "检测到 $($openWeeks.Count) 个未结算学习池。请先在 Learning Dashboard 核对，系统不会按日期猜测当前周。"
    Write-ReminderLog ("MULTIPLE_OPEN_POOLS:{0}" -f (($openWeeks.Week) -join ','))
} elseif ($openWeeks.Count -eq 1) {
    $currentWeek = $openWeeks[0]
    $windowNote = if ($currentWeek.Due -and $currentWeek.Due -lt $today) { "建议窗口已过，但可继续当前池，无需补打卡。" } else { "日期是建议窗口，不限制今天是否学习。" }
    $title = "Obsidian 弹性学习池"
    $text  = "{0} 当前进度 P0 {1}/{2}。{3} 有空时拉取一个会话，忙时无需操作。" -f $currentWeek.Week, $currentWeek.Done, $currentWeek.Total, $windowNote
    Write-ReminderLog ("OPEN_POOL:{0}" -f $currentWeek.Week)
} else {
    $title = "Obsidian 学习提醒"
    $text  = "当前没有未结算学习池；如上一池已批准结算，可按需生成下一池。"
    Write-ReminderLog "NO_OPEN_POOL"
}

try {
    Add-Type -AssemblyName System.Windows.Forms | Out-Null
    Add-Type -AssemblyName System.Drawing | Out-Null
    $notify = New-Object System.Windows.Forms.NotifyIcon
    $notify.Icon = [System.Drawing.SystemIcons]::Information
    $notify.BalloonTipTitle = $title
    $notify.BalloonTipText  = $text
    $notify.BalloonTipIcon  = "Info"
    $notify.Visible = $true
    $notify.ShowBalloonTip(15000)
    Start-Sleep -Seconds 3
    $notify.Dispose()
} catch {
    Write-ReminderLog ("NOTIFY_FAIL: {0}" -f $_.Exception.Message)
}
