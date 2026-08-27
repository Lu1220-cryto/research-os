[CmdletBinding()]
param(
    [string]$PreviousWeekPath,
    [string]$VaultRoot,
    [datetime]$Date = (Get-Date),
    [switch]$Apply
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($VaultRoot)) {
    $learningRootFromScript = Split-Path -Parent $scriptRoot
    $VaultRoot = Split-Path -Parent $learningRootFromScript
}
$VaultRoot = [System.IO.Path]::GetFullPath($VaultRoot)
$learningRoot = Join-Path $VaultRoot "00_Learning"
$weekRoot = Join-Path $learningRoot "Weeks"
$templatePath = Join-Path $learningRoot "Templates\学习周卡模板.md"
$cyclePath = Join-Path $learningRoot "Cycle_12W.md"

function Get-FrontmatterMatch {
    param([string]$Text, [string]$Source)
    $match = [regex]::Match($Text, '\A---[ \t]*\r?\n(.*?)\r?\n---(?:\r?\n|\z)', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    if (-not $match.Success) { throw "YAML frontmatter missing: $Source" }
    return $match
}

function Get-Scalar {
    param([string]$Text, [string]$Key)
    $pattern = '(?m)^[ \t]*' + [regex]::Escape($Key) + '[ \t]*:[ \t]*([^\r\n]*?)[ \t]*\r?$'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) { return "" }
    $value = $match.Groups[1].Value.Trim()
    if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) {
        $value = $value.Substring(1, $value.Length - 2)
    }
    return $value
}

function Get-SectionText {
    param([string]$Text, [int]$P0)
    $pattern = '(?ms)^##[ \t]+P0-' + $P0 + '\b[^\r\n]*\r?\n(.*?)(?=^##[ \t]+|\z)'
    $match = [regex]::Match($Text, $pattern)
    if ($match.Success) { return $match.Groups[1].Value.Trim() }
    return ""
}

function Get-TaskSummary {
    param([string]$Section)
    $match = [regex]::Match($Section, '(?m)^\*\*(?:任务|Task)\*\*[：:][ \t]*(.+)$', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($match.Success) { return $match.Groups[1].Value.Trim() }
    return "上一周 P0 任务"
}

function Get-EvidenceSummary {
    param([string]$Section)
    $match = [regex]::Match($Section, '(?ms)^\*\*(?:验收证据|Acceptance evidence)\*\*[：:][ \t]*(.*?)(?=^\*\*|\z)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) { return "沿用上一周验收证据要求" }
    $value = ($match.Groups[1].Value -replace '\r?\n+', ' ').Trim()
    if ([string]::IsNullOrWhiteSpace($value)) { return "沿用上一周验收证据要求" }
    return $value
}

function ConvertFrom-YamlFlowList {
    param([string]$Value)
    $trimmed = $Value.Trim()
    if ($trimmed -eq "" -or $trimmed -eq "[]") { return @() }
    if (-not ($trimmed.StartsWith('[') -and $trimmed.EndsWith(']'))) { throw "rollover must be a YAML flow list" }
    $items = @()
    foreach ($match in [regex]::Matches($trimmed, '"((?:\\.|[^"\\])*)"')) {
        $items += ($match.Groups[1].Value -replace '\\"', '"' -replace '\\\\', '\')
    }
    if ($items.Count -eq 0) { throw "rollover flow list could not be parsed" }
    return $items
}

function Escape-YamlDoubleQuoted {
    param([string]$Value)
    return ($Value -replace '\\', '\\' -replace '"', '\"')
}

function ConvertTo-YamlFlowList {
    param([string[]]$Values)
    if ($Values.Count -eq 0) { return "[]" }
    return "[" + (($Values | ForEach-Object { '"' + (Escape-YamlDoubleQuoted $_) + '"' }) -join ", ") + "]"
}

if (-not (Test-Path -LiteralPath $weekRoot -PathType Container)) { throw "Learning week directory not found: $weekRoot" }
if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) { throw "Learning week template not found: $templatePath" }
if (-not (Test-Path -LiteralPath $cyclePath -PathType Leaf)) { throw "Learning cycle not found: $cyclePath" }

if ([string]::IsNullOrWhiteSpace($PreviousWeekPath)) {
    $closedWeeks = @()
    foreach ($file in (Get-ChildItem -LiteralPath $weekRoot -Filter *.md -File)) {
        $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        try {
            $fm = (Get-FrontmatterMatch $text $file.FullName).Groups[1].Value
            $number = 0
            if ((Get-Scalar $fm "type") -eq "learning-week" -and (Get-Scalar $fm "completed").ToLowerInvariant() -eq "true" -and [int]::TryParse((Get-Scalar $fm "week_number"), [ref]$number)) {
                $closedWeeks += [PSCustomObject]@{ File = $file; Number = $number; Text = $text; Frontmatter = $fm }
            }
        } catch { }
    }
    if ($closedWeeks.Count -eq 0) {
        Write-Output "RESULT=BLOCKED"
        Write-Output "REASON=PREVIOUS_WEEK_NOT_APPROVED"
        exit 0
    }
    $selected = $closedWeeks | Sort-Object Number -Descending | Select-Object -First 1
    $PreviousWeekPath = $selected.File.FullName
}
$PreviousWeekPath = [System.IO.Path]::GetFullPath($PreviousWeekPath)
$weekPrefix = [System.IO.Path]::GetFullPath($weekRoot).TrimEnd('\') + "\"
if (-not $PreviousWeekPath.StartsWith($weekPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "PreviousWeekPath must stay inside $weekRoot" }
if (-not (Test-Path -LiteralPath $PreviousWeekPath -PathType Leaf)) { throw "Previous learning week not found: $PreviousWeekPath" }

$previousText = Get-Content -LiteralPath $PreviousWeekPath -Raw -Encoding UTF8
$previousFrontmatter = (Get-FrontmatterMatch $previousText $PreviousWeekPath).Groups[1].Value
if ((Get-Scalar $previousFrontmatter "type") -ne "learning-week") { throw "PreviousWeekPath must be a learning-week" }
if ((Get-Scalar $previousFrontmatter "completed").ToLowerInvariant() -ne "true" -or (Get-Scalar $previousFrontmatter "closure_state").ToLowerInvariant() -ne "user-approved" -or (Get-Scalar $previousFrontmatter "next_week_decision").ToLowerInvariant() -ne "create") {
    Write-Output "RESULT=BLOCKED"
    Write-Output "REASON=PREVIOUS_WEEK_NOT_APPROVED"
    exit 0
}

$previousNumber = 0
if (-not [int]::TryParse((Get-Scalar $previousFrontmatter "week_number"), [ref]$previousNumber) -or $previousNumber -lt 1) { throw "Invalid previous week_number" }
$nextNumber = $previousNumber + 1
$previousEnd = [datetime]::MinValue
if (-not [datetime]::TryParse((Get-Scalar $previousFrontmatter "week_end"), [ref]$previousEnd)) { throw "Invalid previous week_end" }
$nextStart = [datetime]::MinValue
$nextStartText = Get-Scalar $previousFrontmatter "next_week_start"
if ([string]::IsNullOrWhiteSpace($nextStartText)) {
    $nextStart = $previousEnd.Date.AddDays(1)
} elseif (-not [datetime]::TryParse($nextStartText, [ref]$nextStart)) {
    throw "Invalid previous next_week_start"
} else {
    $nextStart = $nextStart.Date
}
$nextEnd = $nextStart.AddDays(6)

$cycleText = Get-Content -LiteralPath $cyclePath -Raw -Encoding UTF8
$cycleRows = @()
foreach ($line in ($cycleText -split '\r?\n')) {
    if ($line -notmatch '^\s*\|') { continue }
    $cells = @($line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
    if ($cells.Count -eq 5 -and $cells[0] -match '^W(\d+)\b') {
        $rowNumber = [int]$Matches[1]
        if ($rowNumber -eq $nextNumber) { $cycleRows += ,$cells }
    }
}
if ($cycleRows.Count -ne 1) { throw "Cycle must contain exactly one five-column W$nextNumber row; found $($cycleRows.Count)" }
$cycleCells = $cycleRows[0]
for ($i = 1; $i -le 4; $i++) {
    if ([string]::IsNullOrWhiteSpace($cycleCells[$i])) { throw "Cycle W$nextNumber is missing lane $i" }
}

$rollover = ConvertFrom-YamlFlowList (Get-Scalar $previousFrontmatter "rollover")
if ($rollover.Count -gt 4) { throw "Previous rollover contains more than four P0 slots" }
$slotTasks = @{}
$slotEvidence = @{}
for ($i = 1; $i -le 4; $i++) {
    $sameSlot = @($rollover | Where-Object { $_ -match ('^P0-' + $i + '\|') })
    if ($sameSlot.Count -gt 1) { throw "Duplicate rollover entries for P0-$i" }
    if ($sameSlot.Count -eq 1) {
        $previousSection = Get-SectionText $previousText $i
        $slotTasks[$i] = "延续 W$previousNumber：$(Get-TaskSummary $previousSection)（$($sameSlot[0])）"
        $slotEvidence[$i] = Get-EvidenceSummary $previousSection
    } else {
        $slotTasks[$i] = $cycleCells[$i]
        $slotEvidence[$i] = "按本周任务产出可复查的独立作答、代码/测试、方法笔记或科研文件。"
    }
}

$template = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8
$focus = ($slotTasks.GetEnumerator() | Sort-Object Name | ForEach-Object { $_.Value }) -join "；"
$nextAction = "从 P0-1 开始；若有 rollover，优先完成对应槽位后再进入新内容"
$title = "W{0} 四泳道学习与能力验收" -f $nextNumber
$dateText = $nextStart.ToString("yyyy-MM-dd")
$content = $template
$replacements = [ordered]@{
    '{{date}}' = $dateText
    '{{week_number}}' = [string]$nextNumber
    '{{week_start}}' = $nextStart.ToString("yyyy-MM-dd")
    '{{week_end}}' = $nextEnd.ToString("yyyy-MM-dd")
    '{{due}}' = $nextEnd.ToString("yyyy-MM-dd")
    '{{focus}}' = $focus
    '{{next_action}}' = $nextAction
    '{{rollover}}' = (ConvertTo-YamlFlowList $rollover)
    '{{title}}' = $title
}
foreach ($pair in $replacements.GetEnumerator()) { $content = $content.Replace($pair.Key, $pair.Value) }
for ($i = 1; $i -le 4; $i++) {
    $sectionPattern = '(?ms)(^##[ \t]+P0-' + $i + '\b[^\r\n]*\r?\n)(.*?)(?=^##[ \t]+|\z)'
    $sectionMatch = [regex]::Match($content, $sectionPattern)
    if (-not $sectionMatch.Success) { throw "Template is missing P0-$i section" }
    $body = $sectionMatch.Groups[2].Value
    $body = [regex]::Replace($body, '(?m)^\*\*任务\*\*[：:][^\r\n]*$', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) "**任务**：$($slotTasks[$i])" }, 1)
    $body = [regex]::Replace($body, '(?m)^\*\*验收证据\*\*[：:][^\r\n]*$', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) "**验收证据**：$($slotEvidence[$i])" }, 1)
    $replacement = $sectionMatch.Groups[1].Value + $body
    $content = $content.Substring(0, $sectionMatch.Index) + $replacement + $content.Substring($sectionMatch.Index + $sectionMatch.Length)
}

$targetName = "W{0:D2}_{1}_学习周卡.md" -f $nextNumber, $nextStart.ToString("yyyy-MM-dd")
$targetPath = Join-Path $weekRoot $targetName
$otherWeekMatches = @()
foreach ($file in (Get-ChildItem -LiteralPath $weekRoot -Filter *.md -File)) {
    $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    try {
        $fm = (Get-FrontmatterMatch $text $file.FullName).Groups[1].Value
        if ((Get-Scalar $fm "type") -eq "learning-week" -and (Get-Scalar $fm "week_number") -eq [string]$nextNumber) { $otherWeekMatches += $file.FullName }
    } catch { }
}
if ($otherWeekMatches.Count -gt 0) {
    if ($otherWeekMatches.Count -eq 1 -and [System.IO.Path]::GetFullPath($otherWeekMatches[0]) -eq [System.IO.Path]::GetFullPath($targetPath)) {
        $existing = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8
        if ($existing.Trim() -eq $content.Trim()) {
            Write-Output "RESULT=EXISTS"
            Write-Output "WEEK_PATH=$targetPath"
            exit 0
        }
    }
    Write-Output "RESULT=CONFLICT"
    Write-Output "REASON=TARGET_WEEK_ALREADY_EXISTS"
    foreach ($item in $otherWeekMatches) { Write-Output "EXISTING_WEEK=$item" }
    exit 0
}

Write-Output "PREVIOUS_WEEK=$PreviousWeekPath"
Write-Output "NEXT_WEEK=W$nextNumber"
Write-Output "ROLLOVER_COUNT=$($rollover.Count)"
Write-Output "NEW_CURRICULUM_COUNT=$([Math]::Max(0, 4 - $rollover.Count))"
Write-Output "TOTAL_P0=4"
Write-Output "SCHEDULE_MODE=flexible-pull"
Write-Output "WINDOW_SEMANTICS=suggested"
foreach ($item in $rollover) {
    if ($item -match '\|count=(\d+)' -and [int]$Matches[1] -ge 2) {
        Write-Output "WARNING=REPEATED_ROLLOVER_REQUIRES_USER_RESCOPE:$item"
    }
}
Write-Output "WEEK_PATH=$targetPath"
if (-not $Apply) {
    Write-Output "RESULT=DRY_RUN"
    Write-Output $content
    exit 0
}

[System.IO.File]::WriteAllText($targetPath, $content, [System.Text.UTF8Encoding]::new($true))
Write-Output "RESULT=CREATED"
