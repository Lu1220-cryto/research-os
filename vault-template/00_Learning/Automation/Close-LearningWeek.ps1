[CmdletBinding()]
param(
    [string]$WeekPath,
    [Alias("ClosureSessionPath")]
    [string]$SundayPath,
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
$dailyRoot = Join-Path $learningRoot "Daily"
$today = $Date.Date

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

function Get-InlineField {
    param([string]$Text, [string]$Key)
    $pattern = '(?m)^[ \t]*' + [regex]::Escape($Key) + '::[ \t]*([^\r\n]*?)[ \t]*\r?$'
    $match = [regex]::Match($Text, $pattern)
    if ($match.Success) { return $match.Groups[1].Value.Trim() }
    return ""
}

function Set-FrontmatterScalar {
    param([string]$Text, [string]$Key, [string]$Value)
    $match = Get-FrontmatterMatch $Text "in-memory text"
    $frontmatter = $match.Groups[1].Value
    $linePattern = '(?m)^[ \t]*' + [regex]::Escape($Key) + '[ \t]*:[^\r\n]*\r?$'
    $newLine = $Key + ": " + $Value
    if ([regex]::IsMatch($frontmatter, $linePattern)) {
        $frontmatter = [regex]::Replace($frontmatter, $linePattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $newLine }, 1)
    } else {
        $frontmatter = $frontmatter.TrimEnd("`r", "`n") + "`r`n" + $newLine
    }
    return "---`r`n" + $frontmatter + "`r`n---`r`n" + $Text.Substring($match.Index + $match.Length)
}

function Escape-YamlDoubleQuoted {
    param([string]$Value)
    return ($Value -replace '\\', '\\' -replace '"', '\"')
}

function ConvertTo-YamlFlowList {
    param([string[]]$Values)
    if ($Values.Count -eq 0) { return "[]" }
    $quoted = @($Values | ForEach-Object { '"' + (Escape-YamlDoubleQuoted $_) + '"' })
    return "[" + ($quoted -join ", ") + "]"
}

function Set-ManagedBlock {
    param([string]$Text, [string]$StartMarker, [string]$EndMarker, [string]$Body)
    $block = $StartMarker + "`r`n" + $Body.TrimEnd() + "`r`n" + $EndMarker
    $pattern = [regex]::Escape($StartMarker) + '.*?' + [regex]::Escape($EndMarker)
    if ([regex]::IsMatch($Text, $pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)) {
        return [regex]::Replace($Text, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $block }, 1, [TimeSpan]::FromSeconds(2))
    }
    return $Text.TrimEnd() + "`r`n`r`n" + $block + "`r`n"
}

function Resolve-LearningPath {
    param([string]$Path, [string]$ExpectedRoot, [string]$Label)
    $full = [System.IO.Path]::GetFullPath($Path)
    $prefix = [System.IO.Path]::GetFullPath($ExpectedRoot).TrimEnd('\') + "\"
    if (-not $full.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "$Label must stay inside $ExpectedRoot" }
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { throw "$Label not found: $full" }
    return $full
}

if ([string]::IsNullOrWhiteSpace($WeekPath)) {
    $weekCandidates = @()
    foreach ($file in (Get-ChildItem -LiteralPath $weekRoot -Filter *.md -File)) {
        try {
            $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
            $fm = (Get-FrontmatterMatch $text $file.FullName).Groups[1].Value
            if ((Get-Scalar $fm "type") -eq "learning-week" -and (Get-Scalar $fm "completed").ToLowerInvariant() -ne "true" -and (Get-Scalar $fm "closure_state").ToLowerInvariant() -ne "user-approved") {
                $weekCandidates += $file.FullName
            }
        } catch { }
    }
    if ($weekCandidates.Count -eq 0) {
        Write-Output "RESULT=NO_OPEN_POOL"
        exit 0
    }
    if ($weekCandidates.Count -gt 1) {
        Write-Output "RESULT=MULTIPLE_OPEN_POOLS"
        foreach ($item in $weekCandidates) { Write-Output "OPEN_WEEK=$item" }
        exit 0
    }
    $WeekPath = $weekCandidates[0]
}
$WeekPath = Resolve-LearningPath $WeekPath $weekRoot "WeekPath"
$weekText = Get-Content -LiteralPath $WeekPath -Raw -Encoding UTF8
$weekFrontmatter = (Get-FrontmatterMatch $weekText $WeekPath).Groups[1].Value
if ((Get-Scalar $weekFrontmatter "type") -ne "learning-week") { throw "WeekPath must be a learning-week" }
$expectedWeekNumber = Get-Scalar $weekFrontmatter "week_number"

if ([string]::IsNullOrWhiteSpace($SundayPath)) {
    $candidates = @()
    if (Test-Path -LiteralPath $dailyRoot -PathType Container) {
        foreach ($file in (Get-ChildItem -LiteralPath $dailyRoot -Filter *.md -File)) {
            $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
            try {
                $fm = (Get-FrontmatterMatch $text $file.FullName).Groups[1].Value
                $sourceDate = [datetime]::MinValue
                $dateOk = [datetime]::TryParse((Get-Scalar $fm "date"), [ref]$sourceDate)
                if ((Get-Scalar $fm "type") -eq "learning-day" -and (Get-Scalar $fm "lane") -eq "ClosedBookReview" -and (Get-Scalar $fm "week_number") -eq $expectedWeekNumber -and $dateOk -and $sourceDate.Date -le $today) {
                    $candidates += [PSCustomObject]@{ File = $file; Date = $sourceDate.Date; Text = $text; Frontmatter = $fm }
                }
            } catch { }
        }
    }
    if ($candidates.Count -eq 0) {
        Write-Output "RESULT=NO_CLOSURE_SESSION"
        Write-Output "WEEK_PATH=$WeekPath"
        exit 0
    }
    if ($candidates.Count -gt 1) {
        Write-Output "RESULT=AMBIGUOUS_CLOSURE_SESSION"
        foreach ($item in $candidates) { Write-Output "CLOSURE_SESSION=$($item.File.FullName)" }
        exit 0
    }
    $selected = $candidates | Sort-Object Date -Descending | Select-Object -First 1
    $SundayPath = $selected.File.FullName
}
$SundayPath = Resolve-LearningPath $SundayPath $dailyRoot "SundayPath"
$sundayText = Get-Content -LiteralPath $SundayPath -Raw -Encoding UTF8
$sundayFrontmatter = (Get-FrontmatterMatch $sundayText $SundayPath).Groups[1].Value
if ((Get-Scalar $sundayFrontmatter "type") -ne "learning-day" -or (Get-Scalar $sundayFrontmatter "lane") -ne "ClosedBookReview") {
    throw "SundayPath must be a ClosedBookReview learning-day"
}
$sessionKind = Get-Scalar $sundayFrontmatter "session_kind"
if (-not [string]::IsNullOrWhiteSpace($sessionKind) -and $sessionKind -ne "week-closure") { throw "Closure source must have session_kind=week-closure" }
$weekNumber = Get-Scalar $sundayFrontmatter "week_number"
if ((Get-Scalar $weekFrontmatter "week_number") -ne $weekNumber) { throw "SundayPath and WeekPath use different week_number values" }

$unresolvedSessions = @()
$invalidAbandonedSessions = @()
foreach ($file in (Get-ChildItem -LiteralPath $dailyRoot -Filter *.md -File)) {
    if ($file.FullName -eq $SundayPath) { continue }
    try {
        $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        $fm = (Get-FrontmatterMatch $text $file.FullName).Groups[1].Value
        if ((Get-Scalar $fm "type") -ne "learning-day" -or (Get-Scalar $fm "week_number") -ne $weekNumber) { continue }
        $processed = (Get-Scalar $fm "feedback_processed").ToLowerInvariant()
        $status = (Get-Scalar $fm "status").ToLowerInvariant()
        if ($status -eq "abandoned") {
            if ([string]::IsNullOrWhiteSpace((Get-InlineField $text "abandon_reason"))) { $invalidAbandonedSessions += $file.FullName }
            continue
        }
        if ($processed -ne "true") { $unresolvedSessions += $file.FullName }
    } catch { }
}
if ($invalidAbandonedSessions.Count -gt 0) {
    Write-Output "APPLY_ALLOWED=false"
    Write-Output "RESULT=ABANDONED_SESSION_REQUIRES_REASON"
    foreach ($item in $invalidAbandonedSessions) { Write-Output "ABANDONED_SESSION=$item" }
    exit 0
}
if ($unresolvedSessions.Count -gt 0) {
    Write-Output "APPLY_ALLOWED=false"
    Write-Output "RESULT=OPEN_SESSIONS_BLOCK_CLOSURE"
    foreach ($item in $unresolvedSessions) { Write-Output "OPEN_SESSION=$item" }
    exit 0
}

$results = @()
$rollover = @()
$errors = @()
$priorRolloverText = Get-Scalar $weekFrontmatter "rollover"
for ($i = 1; $i -le 4; $i++) {
    $result = (Get-InlineField $sundayText ("p0_{0}_result" -f $i)).ToLowerInvariant()
    $evidence = Get-InlineField $sundayText ("p0_{0}_evidence" -f $i)
    $reason = Get-InlineField $sundayText ("p0_{0}_reason" -f $i)
    if ($result -notin @("pass", "rollover", "repeat")) {
        $errors += "P0-$i result must be pass, rollover, or repeat"
    } elseif ($result -eq "pass" -and [string]::IsNullOrWhiteSpace($evidence)) {
        $errors += "P0-$i pass requires evidence"
    } elseif ($result -ne "pass" -and [string]::IsNullOrWhiteSpace($reason)) {
        $errors += "P0-$i $result requires a reason"
    }
    if ($result -eq "rollover" -or $result -eq "repeat") {
        $rolloverCount = 1
        $priorMatch = [regex]::Match($priorRolloverText, ('P0-' + $i + '\|[^"\r\n]*\|count=(\d+)'))
        if ($priorMatch.Success) { $rolloverCount = [int]$priorMatch.Groups[1].Value + 1 }
        $rollover += "P0-$i|source=W$weekNumber|result=$result|reason=$reason|count=$rolloverCount"
    }
    $results += [PSCustomObject]@{ Id = "P0-$i"; Result = $result; Evidence = $evidence; Reason = $reason }
}

$p0Done = @($results | Where-Object Result -eq "pass").Count
$closureDecision = (Get-InlineField $sundayText "week_closure_decision").ToLowerInvariant()
$nextWeekRequest = (Get-InlineField $sundayText "next_week_request").ToLowerInvariant()
$feedbackState = (Get-InlineField $sundayText "feedback_state").ToLowerInvariant()
$feedbackProcessed = (Get-Scalar $sundayFrontmatter "feedback_processed").ToLowerInvariant()
$scoresComplete = $true
foreach ($scoreKey in @("concept_score", "problem_solving_score", "research_transfer_score", "independence_score")) {
    $scoreValue = 0
    if (-not [int]::TryParse((Get-InlineField $sundayText $scoreKey), [ref]$scoreValue) -or $scoreValue -lt 0 -or $scoreValue -gt 4) { $scoresComplete = $false }
}

Write-Output "SOURCE_DAILY=$SundayPath"
Write-Output "WEEK_PATH=$WeekPath"
foreach ($item in $results) { Write-Output ("{0}_RESULT={1}" -f ($item.Id -replace '-', '_'), $item.Result) }
Write-Output "COMPUTED_P0_DONE=$p0Done"
Write-Output ("ROLLOVER=" + ($rollover -join "; "))
Write-Output "CLOSURE_DECISION=$closureDecision"
Write-Output "NEXT_WEEK_DECISION=$nextWeekRequest"

if ($feedbackState -ne "complete" -or $feedbackProcessed -ne "true" -or -not $scoresComplete) {
    Write-Output "APPLY_ALLOWED=false"
    Write-Output "RESULT=NEEDS_PROCESSED_FEEDBACK"
    exit 0
}
if ($closureDecision -ne "approve") {
    Write-Output "APPLY_ALLOWED=false"
    Write-Output "RESULT=NEEDS_USER_CLOSURE_APPROVAL"
    exit 0
}
if ($nextWeekRequest -ne "create" -and $nextWeekRequest -ne "hold") {
    Write-Output "APPLY_ALLOWED=false"
    Write-Output "RESULT=NEEDS_NEXT_WEEK_DECISION"
    exit 0
}
if ($errors.Count -gt 0) {
    Write-Output "APPLY_ALLOWED=false"
    foreach ($errorMessage in $errors) { Write-Output "VALIDATION_ERROR=$errorMessage" }
    Write-Output "RESULT=INVALID_CLOSURE_INPUT"
    exit 0
}

$existingCompleted = (Get-Scalar $weekFrontmatter "completed").ToLowerInvariant()
$existingClosure = (Get-Scalar $weekFrontmatter "closure_state").ToLowerInvariant()
if ($existingCompleted -eq "true" -or $existingClosure -eq "user-approved") {
    $existingP0Done = Get-Scalar $weekFrontmatter "p0_done"
    $existingNext = Get-Scalar $weekFrontmatter "next_week_decision"
    if ($existingCompleted -eq "true" -and $existingClosure -eq "user-approved" -and $existingP0Done -eq [string]$p0Done -and $existingNext -eq $nextWeekRequest) {
        Write-Output "APPLY_ALLOWED=false"
        Write-Output "RESULT=ALREADY_CLOSED"
        exit 0
    }
    Write-Output "EXISTING_COMPLETED=$existingCompleted"
    Write-Output "EXISTING_CLOSURE_STATE=$existingClosure"
    Write-Output "EXISTING_P0_DONE=$existingP0Done"
    Write-Output "EXISTING_NEXT_WEEK_DECISION=$existingNext"
    throw "Existing week closure conflicts with the requested closure; no overwrite performed"
}

Write-Output "APPLY_ALLOWED=true"
if (-not $Apply) {
    Write-Output "RESULT=DRY_RUN"
    exit 0
}

$dateText = $today.ToString("yyyy-MM-dd")
$decidedAt = (Get-Date).ToString("yyyy-MM-ddTHH:mm:sszzz")
$sourceLink = "[[../Daily/$([System.IO.Path]::GetFileNameWithoutExtension($SundayPath))]]"
$updatedWeek = $weekText
$updatedWeek = Set-FrontmatterScalar $updatedWeek "status" "done"
$updatedWeek = Set-FrontmatterScalar $updatedWeek "completed" "true"
$updatedWeek = Set-FrontmatterScalar $updatedWeek "closure_state" "user-approved"
$updatedWeek = Set-FrontmatterScalar $updatedWeek "p0_done" ([string]$p0Done)
$updatedWeek = Set-FrontmatterScalar $updatedWeek "rollover" (ConvertTo-YamlFlowList $rollover)
$updatedWeek = Set-FrontmatterScalar $updatedWeek "next_week_decision" $nextWeekRequest
$updatedWeek = Set-FrontmatterScalar $updatedWeek "closure_decided_at" ('"' + (Escape-YamlDoubleQuoted $decidedAt) + '"')
$updatedWeek = Set-FrontmatterScalar $updatedWeek "closure_source" ('"' + (Escape-YamlDoubleQuoted $sourceLink) + '"')
$closureTiming = Get-Scalar $sundayFrontmatter "closure_timing"
if ([string]::IsNullOrWhiteSpace($closureTiming)) {
    $weekStart = [datetime]::MinValue
    $weekEnd = [datetime]::MinValue
    [void][datetime]::TryParse((Get-Scalar $weekFrontmatter "week_start"), [ref]$weekStart)
    [void][datetime]::TryParse((Get-Scalar $weekFrontmatter "week_end"), [ref]$weekEnd)
    $closureTiming = if ($today -lt $weekEnd.Date) { "early" } elseif ($today -gt $weekEnd.Date) { "late" } else { "within-window" }
}
$updatedWeek = Set-FrontmatterScalar $updatedWeek "closure_timing" $closureTiming
if ($nextWeekRequest -eq "create") { $updatedWeek = Set-FrontmatterScalar $updatedWeek "next_week_start" $dateText }
$updatedWeek = Set-FrontmatterScalar $updatedWeek "updated" $dateText

$closureLines = @()
foreach ($item in $results) {
    $detail = if ($item.Result -eq "pass") { "证据：$($item.Evidence)" } else { "原因：$($item.Reason)" }
    $mark = if ($item.Result -eq "pass") { "x" } else { " " }
    $closureLines += "- [$mark] $($item.Id)：$($item.Result)；$detail"
}
$closureBody = @"
### 脚本写回的周结算结果

$($closureLines -join "`r`n")

- p0_done：$p0Done/4
- closure_state：user-approved
- week_closure_decision：approve（批准结算，不等于 4/4）
- next_week_decision：$nextWeekRequest
- rollover：$(if ($rollover.Count -gt 0) { $rollover -join '；' } else { '无' })
- closure_timing：$closureTiming
- 来源：$sourceLink
- 结算时间：$decidedAt
"@
$updatedWeek = Set-ManagedBlock $updatedWeek "<!-- WEEK_CLOSURE_RESULT_START -->" "<!-- WEEK_CLOSURE_RESULT_END -->" $closureBody

$updatedSunday = Set-FrontmatterScalar $sundayText "week_closure_processed" "true"
$updatedSunday = Set-FrontmatterScalar $updatedSunday "updated" $dateText
$dailyClosureBody = @"
## 周结算脚本结果

- 本周已按你的逐项决定结算；p0_done=$p0Done/4。
- 下一周决定：$nextWeekRequest。
- 权威周卡：[[../Weeks/$([System.IO.Path]::GetFileNameWithoutExtension($WeekPath))]]
"@
$updatedSunday = Set-ManagedBlock $updatedSunday "<!-- DAILY_WEEK_CLOSURE_START -->" "<!-- DAILY_WEEK_CLOSURE_END -->" $dailyClosureBody

[System.IO.File]::WriteAllText($WeekPath, $updatedWeek, [System.Text.UTF8Encoding]::new($true))
[System.IO.File]::WriteAllText($SundayPath, $updatedSunday, [System.Text.UTF8Encoding]::new($true))
Write-Output "RESULT=CLOSED"
