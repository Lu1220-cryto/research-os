[CmdletBinding()]
param(
    [ValidateSet("Morning", "Evening")]
    [string]$Mode,
    [datetime]$Date = (Get-Date),
    [string]$VaultRoot,
    [switch]$NoNotify
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$vaultRootWasExplicit = $PSBoundParameters.ContainsKey("VaultRoot") -and -not [string]::IsNullOrWhiteSpace($VaultRoot)
if ([string]::IsNullOrWhiteSpace($VaultRoot)) {
    $learningRootFromScript = Split-Path -Parent $scriptRoot
    $VaultRoot = Split-Path -Parent $learningRootFromScript
}
$VaultRoot = [System.IO.Path]::GetFullPath($VaultRoot)
$dateText = $Date.Date.ToString("yyyy-MM-dd")
$dailyRoot = Join-Path $VaultRoot "00_Learning\Daily"
$dailyPath = ""
$stateRoot = if ($vaultRootWasExplicit) { Join-Path $VaultRoot "00_Learning\Automation" } else { $scriptRoot }
if (-not (Test-Path -LiteralPath $stateRoot -PathType Container)) { New-Item -ItemType Directory -Path $stateRoot -Force | Out-Null }
$logPath = Join-Path $stateRoot "learning_daily_runs.log"
$statePath = Join-Path $stateRoot "automation_state.json"
$generatorPath = Join-Path $scriptRoot "New-LearningDay.ps1"
$processorPath = Join-Path $scriptRoot "Process-LearningFeedback.ps1"

function Get-InlineField {
    param([string]$Text, [string]$Key)
    $match = [regex]::Match($Text, '(?m)^[ \t]*' + [regex]::Escape($Key) + '::[ \t]*([^\r\n]*?)[ \t]*$')
    if ($match.Success) { return $match.Groups[1].Value.Trim() }
    return ""
}

function Get-FrontmatterScalar {
    param([string]$Text, [string]$Key)
    $frontmatter = [regex]::Match($Text, '\A---[ \t]*\r?\n(.*?)\r?\n---(?:\r?\n|\z)', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    if (-not $frontmatter.Success) { return "" }
    $match = [regex]::Match($frontmatter.Groups[1].Value, '(?m)^[ \t]*' + [regex]::Escape($Key) + '[ \t]*:[ \t]*([^\r\n]*?)[ \t]*$')
    if (-not $match.Success) { return "" }
    return $match.Groups[1].Value.Trim().Trim('"').Trim("'")
}

function Write-RunLog {
    param([string]$Message)
    $line = "{0} | {1} | {2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Mode, $Message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Show-Reminder {
    param([string]$Title, [string]$Text)
    if ($NoNotify) { return }
    try {
        Add-Type -AssemblyName System.Windows.Forms | Out-Null
        Add-Type -AssemblyName System.Drawing | Out-Null
        $notify = New-Object System.Windows.Forms.NotifyIcon
        $notify.Icon = [System.Drawing.SystemIcons]::Information
        $notify.BalloonTipTitle = $Title
        $notify.BalloonTipText = $Text
        $notify.BalloonTipIcon = "Info"
        $notify.Visible = $true
        $notify.ShowBalloonTip(15000)
        Start-Sleep -Seconds 3
        $notify.Dispose()
    } catch {
        Write-RunLog ("NOTIFY_FAIL: " + $_.Exception.Message)
    }
}

function Write-AutomationState {
    param([string]$Result, [string]$Detail)
    $state = [ordered]@{
        updated_at = (Get-Date).ToString("o")
        mode = $Mode
        result = $Result
        detail = $Detail
        daily_path = $dailyPath.Replace('\', '/')
    }
    [System.IO.File]::WriteAllText($statePath, ($state | ConvertTo-Json -Depth 4), [System.Text.UTF8Encoding]::new($true))
}

try {
    if ($Mode -eq "Morning") {
        $detail = "弹性拉取模式：有空时手工拉取学习会话；忙碌日无需生成指南，也不记为失败。"
        Write-RunLog "ON_DEMAND_IDLE"
        Write-AutomationState "ON_DEMAND_IDLE" $detail
        Write-Output "RESULT=ON_DEMAND_IDLE"
        exit 0
    }

    $openSessions = @()
    if (Test-Path -LiteralPath $dailyRoot -PathType Container) {
        foreach ($file in (Get-ChildItem -LiteralPath $dailyRoot -Filter *.md -File)) {
            try {
                $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
                if ((Get-FrontmatterScalar $text "type") -ne "learning-day") { continue }
                if ((Get-FrontmatterScalar $text "feedback_processed").ToLowerInvariant() -eq "true") { continue }
                if ((Get-FrontmatterScalar $text "status").ToLowerInvariant() -eq "abandoned") { continue }
                $sourceDate = Get-FrontmatterScalar $text "date"
                if ($sourceDate -and $sourceDate -gt $dateText) { continue }
                $feedbackState = (Get-InlineField $text "feedback_state").ToLowerInvariant()
                $decision = (Get-InlineField $text "review_decision").ToLowerInvariant()
                $ready = $feedbackState -eq "complete" -and $decision -in @("schedule", "no-review")
                $openSessions += [PSCustomObject]@{ File = $file; Ready = $ready; Feedback = $feedbackState; Decision = $decision }
            } catch {
                Write-RunLog ("PARSE_WARN: " + $file.Name + " :: " + $_.Exception.Message)
            }
        }
    }

    if ($openSessions.Count -eq 0) {
        $detail = "今天没有待收尾学习会话；忙碌日或休息日是正常状态。"
        Write-RunLog "REST_DAY"
        Write-AutomationState "REST_DAY" $detail
        Write-Output "RESULT=REST_DAY"
        exit 0
    }

    $processedCount = 0
    foreach ($session in @($openSessions | Where-Object Ready)) {
        $output = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $processorPath -Path $session.File.FullName -Date $dateText -VaultRoot $VaultRoot -Apply 2>&1 | ForEach-Object { $_.ToString() })
        if ($LASTEXITCODE -ne 0) { throw ($output -join " | ") }
        $processedCount++
        $output | Write-Output
    }

    $remaining = @($openSessions | Where-Object { -not $_.Ready })
    if ($remaining.Count -eq 0) {
        $detail = "已安全处理 $processedCount 个你明确完成并作出回顾决定的学习会话。"
        Write-RunLog "DAY_CLOSED:$processedCount"
        Write-AutomationState "DAY_CLOSED" $detail
        Write-Output "RESULT=DAY_CLOSED"
        exit 0
    }

    $detail = "有 $($remaining.Count) 个已拉取会话尚未收尾；可继续原会话，不需要新建或补打卡。"
    $result = "OPEN_SESSIONS_NEED_ATTENTION"
    Write-RunLog ("${result}:$($remaining.Count)")
    $dailyPath = ($remaining.File.FullName -join ";")
    Write-AutomationState $result $detail
    Show-Reminder "学习日终收尾" $detail
    Write-Output "RESULT=$result"
    Write-Output "OPEN_SESSION_COUNT=$($remaining.Count)"
    foreach ($session in $remaining) { Write-Output "OPEN_SESSION=$($session.File.FullName)" }
} catch {
    $message = $_.Exception.Message
    Write-RunLog ("FAIL: " + $message)
    Write-AutomationState "FAIL" $message
    Show-Reminder "学习自动化失败" $message
    Write-Error $message
    exit 1
}
