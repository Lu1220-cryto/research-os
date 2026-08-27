[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $testsRoot))
$vaultRoot = [System.IO.Path]::GetFullPath((Join-Path $researchOsRoot "vault-template"))
$tmpRoot = [System.IO.Path]::GetFullPath((Join-Path $testsRoot "tmp\flexible-learning"))
$expectedPrefix = $testsRoot.TrimEnd('\') + "\"
if (-not $tmpRoot.StartsWith($expectedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe tmp path: $tmpRoot" }

$generator = Join-Path $vaultRoot "00_Learning\Automation\New-LearningDay.ps1"
$processor = Join-Path $vaultRoot "00_Learning\Automation\Process-LearningFeedback.ps1"
$closer = Join-Path $vaultRoot "00_Learning\Automation\Close-LearningWeek.ps1"
$reminder = Join-Path $vaultRoot "00_Learning\Automation\Invoke-LearningReminder.ps1"
$results = @()

function Assert-Test {
    param([string]$Name, [bool]$Condition, [string]$Detail)
    $status = if ($Condition) { "PASS" } else { "FAIL" }
    $script:results += [PSCustomObject]@{ Status = $status; Name = $Name; Detail = $Detail }
    Write-Output ("[{0}] {1}: {2}" -f $status, $Name, $Detail)
}

function Invoke-Script {
    param([string]$ScriptPath, [string[]]$Arguments)
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $output = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ScriptPath @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = $oldPreference
    return [PSCustomObject]@{ ExitCode = $exitCode; Output = $output; Text = ($output -join [Environment]::NewLine) }
}

function Write-Utf8Bom {
    param([string]$Path, [string]$Text)
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, [System.Text.UTF8Encoding]::new($true))
}

function Set-Inline {
    param([string]$Text, [string]$Key, [string]$Value)
    return [regex]::Replace($Text, '(?m)^' + [regex]::Escape($Key) + '::[^\r\n]*$', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) ($Key + ":: " + $Value) }, 1)
}

function Set-Frontmatter {
    param([string]$Text, [string]$Key, [string]$Value)
    $fm = [regex]::Match($Text, '\A---[ \t]*\r?\n(.*?)\r?\n---(?:\r?\n|\z)', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    if (-not $fm.Success) { throw "frontmatter missing" }
    $body = $fm.Groups[1].Value
    $pattern = '(?m)^' + [regex]::Escape($Key) + ':[^\r\n]*$'
    if ([regex]::IsMatch($body, $pattern)) {
        $body = [regex]::Replace($body, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) ($Key + ": " + $Value) }, 1)
    } else {
        $body = $body.TrimEnd() + "`r`n" + $Key + ": " + $Value
    }
    return "---`r`n" + $body + "`r`n---`r`n" + $Text.Substring($fm.Index + $fm.Length)
}

function Complete-Session {
    param([string]$Path, [string]$Topic)
    $text = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    foreach ($pair in @{
        feedback_state = "complete"; concept_score = "3"; problem_solving_score = "3";
        research_transfer_score = "3"; independence_score = "3"; review_decision = "schedule";
        review_after_days = "3"; review_topics = $Topic; review_reason = "targeted retrieval"
    }.GetEnumerator()) { $text = Set-Inline $text $pair.Key $pair.Value }
    Write-Utf8Bom $Path $text
    return Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $Path, "-Date", "2026-08-23", "-Apply")
}

try {
    if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot "00_Learning\Weeks") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot "00_Learning\Daily") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot "00_Learning\Reviews") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $tmpRoot "00_Learning\Automation") -Force | Out-Null

    $week = @"
---
type: learning-week
status: active
review_state: pending-review
schedule_mode: flexible-pull
window_semantics: suggested
week_number: 2
week_start: 2026-08-24
week_end: 2026-08-30
due: 2026-08-30
completed: false
closure_state: open
p0_total: 4
p0_done: 0
focus: "flexible pool fixture"
next_action: "pull on demand"
rollover: ["P0-1|source=W1|result=rollover|reason=math gap|count=1", "P0-4|source=W1|result=rollover|reason=delivery gap|count=1"]
---

# W02

## P0-1｜数学 / 统计
**任务**：finish math rollover
**验收证据**：closed-book note

## P0-2｜Python / 工程
**任务**：write vectorized code
**验收证据**：script and pytest

## P0-3｜方法拥有权
**任务**：explain overdispersion
**验收证据**：method note

## P0-4｜科研交付
**任务**：close one real decision
**验收证据**：approved decision

## Sunday Review
"@
    $weekPath = Join-Path $tmpRoot "00_Learning\Weeks\W02.md"
    Write-Utf8Bom $weekPath $week

    $restMorning = Invoke-Script $reminder @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Mode", "Morning", "-NoNotify")
    $restEvening = Invoke-Script $reminder @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Mode", "Evening", "-NoNotify")
    Assert-Test "Morning is on-demand and creates nothing" ($restMorning.Text.Contains("RESULT=ON_DEMAND_IDLE") -and @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -File).Count -eq 0) "morning automation no longer pushes a guide"
    Assert-Test "Busy day is a neutral rest day" ($restEvening.Text.Contains("RESULT=REST_DAY")) "no session is not an error"

    $first = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Apply")
    $s01 = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "*S01*" -File | Select-Object -First 1).FullName
    $s01Text = Get-Content -LiteralPath $s01 -Raw -Encoding UTF8
    Assert-Test "Future suggested window does not block pull" ($first.Text.Contains("RESULT=CREATED") -and $s01Text.Contains("week_number: 2")) "W02 can start before week_start"
    Assert-Test "NextUnfinished prioritizes rollover" ($s01Text.Contains("p0_slot: P0-1") -and $s01Text.Contains("session_id: LS-W2-20260823-01")) "first untouched rollover slot is recommended"

    $again = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-24", "-Apply")
    Assert-Test "Open session resumes across days" ($again.Text.Contains("RESULT=OPEN_SESSION_EXISTS") -and $again.Text.Contains($s01)) "default pull does not duplicate unfinished work"

    $second = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Lane", "PythonEngineering", "-Apply")
    $s02 = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "*S02*" -File | Select-Object -First 1).FullName
    $s02Text = Get-Content -LiteralPath $s02 -Raw -Encoding UTF8
    Assert-Test "Explicit lane can create a second same-day session" ($second.Text.Contains("RESULT=CREATED") -and $s02Text.Contains("p0_slot: P0-2")) "user choice overrides Auto while preserving both files"
    Assert-Test "Same-day session identities are unique" ($s01 -ne $s02 -and $s01Text.Contains("session_id: LS-W2-20260823-01") -and $s02Text.Contains("session_id: LS-W2-20260823-02")) "S01 and S02 cannot overwrite each other"

    $p1 = Complete-Session $s01 "math retrieval"
    $p2 = Complete-Session $s02 "python retrieval"
    $reviewNames = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Reviews") -File | Select-Object -ExpandProperty Name)
    Assert-Test "Each session feedback processes independently" ($p1.Text.Contains("RESULT=REVIEW_SCHEDULED") -and $p2.Text.Contains("RESULT=REVIEW_SCHEDULED")) "both sessions close without writing Week"
    Assert-Test "Same-day Review IDs inherit session identity" (($reviewNames -contains "REV-LS-W2-20260823-01-01.md") -and ($reviewNames -contains "REV-LS-W2-20260823-02-01.md")) "review topics cannot silently collide"
    $weekAfterSessions = Get-Content -LiteralPath $weekPath -Raw -Encoding UTF8
    Assert-Test "Session scores do not imply P0 mastery" ($weekAfterSessions.Contains("p0_done: 0") -and $weekAfterSessions.Contains("completed: false")) "Week remains the user-approved mastery authority"

    $third = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Apply")
    $s03 = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "*S03*" -File | Select-Object -First 1).FullName
    $s03Text = Get-Content -LiteralPath $s03 -Raw -Encoding UTF8
    Assert-Test "NextUnfinished advances deterministically" ($third.Text.Contains("RESULT=CREATED") -and $s03Text.Contains("p0_slot: P0-4")) "remaining rollover slot precedes new P0-3"

    $late = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-09-05", "-Lane", "BioinformaticsMethod")
    Assert-Test "Suggested window expiry does not block pull" ($late.Text.Contains("RESULT=DRY_RUN") -and $late.Text.Contains("p0_slot: P0-3")) "late work stays in the same open pool"

    $closure = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23", "-Lane", "SundayReview", "-Apply")
    $closurePath = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "*ClosedBookReview*" -File | Select-Object -First 1).FullName
    $closureText = Get-Content -LiteralPath $closurePath -Raw -Encoding UTF8
    Assert-Test "Closure is explicit and date-independent" ($closure.Text.Contains("RESULT=CREATED") -and $closureText.Contains("session_kind: week-closure") -and $closureText.Contains("closure_timing: early")) "week_end does not create closure implicitly"
    $closureAgain = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-24", "-Lane", "SundayReview", "-Apply")
    Assert-Test "Closure session is idempotent before week close" ($closureAgain.Text.Contains("RESULT=CLOSURE_SESSION_EXISTS") -and @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "*ClosedBookReview*" -File).Count -eq 1) "a processed-or-open closure source is never duplicated"

    foreach ($pair in @{
        feedback_state = "complete"; concept_score = "3"; problem_solving_score = "3"; research_transfer_score = "3";
        independence_score = "3"; review_decision = "no-review"; week_closure_decision = "approve"; next_week_request = "create";
        p0_1_result = "pass"; p0_1_evidence = "math evidence"; p0_2_result = "pass"; p0_2_evidence = "python evidence";
        p0_3_result = "rollover"; p0_3_reason = "method needs retrieval"; p0_4_result = "rollover"; p0_4_reason = "decision still open"
    }.GetEnumerator()) { $closureText = Set-Inline $closureText $pair.Key $pair.Value }
    Write-Utf8Bom $closurePath $closureText
    $closureProcessed = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $closurePath, "-Date", "2026-08-23", "-Apply")
    $blocked = Invoke-Script $closer @("-VaultRoot", $tmpRoot, "-WeekPath", $weekPath, "-SundayPath", $closurePath, "-Date", "2026-08-23")
    Assert-Test "Open ordinary session blocks early closure" ($closureProcessed.Text.Contains("RESULT=COMPLETED_NO_REVIEW") -and $blocked.Text.Contains("RESULT=OPEN_SESSIONS_BLOCK_CLOSURE") -and $blocked.Text.Contains($s03)) "unresolved work cannot disappear during closure"

    $abandoned = Set-Frontmatter (Get-Content -LiteralPath $s03 -Raw -Encoding UTF8) "status" "abandoned"
    Write-Utf8Bom $s03 $abandoned
    $abandonBlocked = Invoke-Script $closer @("-VaultRoot", $tmpRoot, "-WeekPath", $weekPath, "-SundayPath", $closurePath, "-Date", "2026-08-23")
    Assert-Test "Abandoned session requires user reason" ($abandonBlocked.Text.Contains("RESULT=ABANDONED_SESSION_REQUIRES_REASON")) "abandoned is explicit, not silent data loss"
    $abandoned = Set-Inline (Get-Content -LiteralPath $s03 -Raw -Encoding UTF8) "abandon_reason" "switched to explicit weekly closure"
    Write-Utf8Bom $s03 $abandoned
    $earlyDryRun = Invoke-Script $closer @("-VaultRoot", $tmpRoot, "-WeekPath", $weekPath, "-SundayPath", $closurePath, "-Date", "2026-08-23")
    Assert-Test "Early closure passes only explicit user gates" ($earlyDryRun.Text.Contains("RESULT=DRY_RUN") -and $earlyDryRun.Text.Contains("COMPUTED_P0_DONE=2")) "two pass results do not become four"

    $legacyPath = Join-Path $tmpRoot "00_Learning\Daily\2026-08-22_学习指南.md"
    $legacy = @"
---
type: learning-day
status: active
date: 2026-08-22
week_number: 2
lane: MathStatistics
feedback_processed: false
---
feedback_state:: complete
concept_score:: 3
problem_solving_score:: 3
research_transfer_score:: 3
independence_score:: 3
review_decision:: no-review
review_after_days:: 3
review_topics::
review_reason::
"@
    Write-Utf8Bom $legacyPath $legacy
    $legacyResult = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $legacyPath, "-Date", "2026-08-23", "-Apply")
    Assert-Test "Legacy daily guide remains processable" ($legacyResult.Text.Contains("RESULT=COMPLETED_NO_REVIEW")) "old YYYY-MM-DD guide files require no migration"

    $secondPool = $week.Replace("week_number: 2", "week_number: 3").Replace("# W02", "# W03")
    Write-Utf8Bom (Join-Path $tmpRoot "00_Learning\Weeks\W03.md") $secondPool
    $ambiguous = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-23")
    Assert-Test "Multiple open pools fail closed" ($ambiguous.Text.Contains("RESULT=MULTIPLE_OPEN_POOLS") -and ($ambiguous.Output | Where-Object { $_ -like "OPEN_WEEK=*" }).Count -eq 2) "the system never guesses by date or filename"

    $todayText = Get-Content -LiteralPath (Join-Path $vaultRoot "00 Today.md") -Raw -Encoding UTF8
    $dashboardText = Get-Content -LiteralPath (Join-Path $vaultRoot "00 Learning Dashboard.md") -Raw -Encoding UTF8
    Assert-Test "Today renders a session collection" ($todayText.Contains("const todaySessions") -and -not $todayText.Contains("今天尚未生成学习指南")) "same-day sessions are not collapsed with find()"
    Assert-Test "Dashboard treats dates as suggested windows" ($dashboardText.Contains("弹性延续") -and $dashboardText.Contains("Rest / Standby") -and -not $dashboardText.Contains("未完成逾期")) "busy days and late pools are neutral projections"

    $failCount = @($results | Where-Object Status -eq "FAIL").Count
    Write-Output ("FLEXIBLE_LEARNING_TEST_SUMMARY: TESTS={0}; FAIL={1}" -f $results.Count, $failCount)
    if ($failCount -gt 0) { exit 2 }
    exit 0
} finally {
    if (-not $env:RESEARCH_OS_KEEP_TEST_TMP -and (Test-Path -LiteralPath $tmpRoot)) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
}
