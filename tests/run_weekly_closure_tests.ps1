[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $testsRoot))
$vaultRoot = [System.IO.Path]::GetFullPath((Join-Path $researchOsRoot "vault-template"))
$tmpRoot = [System.IO.Path]::GetFullPath((Join-Path $testsRoot "tmp\weekly-closure"))
$expectedPrefix = $testsRoot.TrimEnd('\') + "\"
if (-not $tmpRoot.StartsWith($expectedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe tmp path: $tmpRoot" }
$generator = Join-Path $vaultRoot "00_Learning\Automation\New-LearningDay.ps1"
$processor = Join-Path $vaultRoot "00_Learning\Automation\Process-LearningFeedback.ps1"
$closer = Join-Path $vaultRoot "00_Learning\Automation\Close-LearningWeek.ps1"
$weekGenerator = Join-Path $vaultRoot "00_Learning\Automation\New-LearningWeek.ps1"
$sourceTemplate = Join-Path $vaultRoot "00_Learning\Templates\学习周卡模板.md"
$sourceCycle = Join-Path $vaultRoot "00_Learning\Cycle_12W.md"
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
    $pattern = '(?m)^' + [regex]::Escape($Key) + '::[^\r\n]*$'
    return [regex]::Replace($Text, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) ($Key + ":: " + $Value) }, 1)
}

function New-BaseFixture {
    param([string]$Root, [string]$Rollover = "[]", [string]$NextDecision = "pending", [bool]$Completed = $false, [string]$ClosureState = "open", [int]$P0Done = 0, [string]$WeekEnd = "2026-08-23")
    New-Item -ItemType Directory -Path (Join-Path $Root "00_Learning\Weeks") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $Root "00_Learning\Daily") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $Root "00_Learning\Reviews") -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $Root "00_Learning\Templates") -Force | Out-Null
    Copy-Item -LiteralPath $sourceTemplate -Destination (Join-Path $Root "00_Learning\Templates\学习周卡模板.md")
    Copy-Item -LiteralPath $sourceCycle -Destination (Join-Path $Root "00_Learning\Cycle_12W.md")
    $completedText = if ($Completed) { "true" } else { "false" }
    $statusText = if ($Completed) { "done" } else { "active" }
    $reviewState = if ($Completed) { "user-approved" } else { "pending-review" }
    $weekText = @"
---
type: learning-week
status: $statusText
review_state: $reviewState
created: 2026-08-17
updated: 2026-08-17
cycle: "AI4S-12W-2026-08-17"
week_number: 1
week_start: 2026-08-17
week_end: $WeekEnd
due: $WeekEnd
completed: $completedText
closure_state: $ClosureState
p0_total: 4
p0_done: $P0Done
focus: "Probability, Python, pseudoreplication, research delivery"
next_action: "Complete four W01 outcomes"
blocked_by: []
rollover: $Rollover
next_week_decision: $NextDecision
---

# W01

## P0-1｜数学 / 统计
**任务**：derive probability and solve a new problem
**验收证据**：math notes and simulation

## P0-2｜Python / 工程
**任务**：write a function and tests
**验收证据**：script, pytest, debug log

## P0-3｜方法拥有权
**任务**：explain sample-level inference and pseudoreplication
**验收证据**：method note

## P0-4｜科研交付
**任务**：close one real research decision
**验收证据**：approved decision

## Sunday Review
"@
    Write-Utf8Bom (Join-Path $Root "00_Learning\Weeks\W01.md") $weekText
}

try {
    if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
    New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
    $case1 = Join-Path $tmpRoot "case1"
    New-BaseFixture $case1

    foreach ($i in 1..4) {
        $review = @"
---
type: learning-review-item
item_id: REV-DUE-0$i
status: active
topic: "Due topic $i"
review_due: 2026-08-23
completed: false
---
"@
        Write-Utf8Bom (Join-Path $case1 ("00_Learning\Reviews\REV-DUE-0{0}.md" -f $i)) $review
    }

    $sunday = Invoke-Script $generator @("-VaultRoot", $case1, "-Date", "2026-08-23", "-Lane", "SundayReview", "-Apply")
    $sundayPath = @(Get-ChildItem -LiteralPath (Join-Path $case1 "00_Learning\Daily") -Filter "*ClosedBookReview*" -File | Select-Object -First 1).FullName
    $sundayText = Get-Content -LiteralPath $sundayPath -Raw -Encoding UTF8
    Assert-Test "Sunday mode is week-end aware" ($sunday.ExitCode -eq 0 -and $sundayText.Contains("四个 P0 的本次验收合同") -and $sundayText.Contains("p0_4_result:: pending")) "week_end generates the specialized closure guide"
    Assert-Test "Sunday review capacity is explicit" ($sundayText.Contains("本次进入闭卷考核（2/4）") -and $sundayText.Contains("因容量顺延") -and $sundayText.Contains("Due topic 4")) "all due items are visible, but only two enter the 90-minute exam"
    Assert-Test "Sunday prompt uses evidence gates" ($sundayText.Contains("缺证据不能判 pass") -and $sundayText.Contains("不得替我填写最终字段")) "Chat can recommend but cannot close mastery"

    $case60 = Join-Path $tmpRoot "capacity60"
    New-BaseFixture $case60
    foreach ($i in 1..4) { Write-Utf8Bom (Join-Path $case60 ("00_Learning\Reviews\REV-C60-0{0}.md" -f $i)) "---`r`ntype: learning-review-item`r`nitem_id: REV-C60-0$i`r`nstatus: active`r`ntopic: Capacity 60 topic $i`r`nreview_due: 2026-08-23`r`ncompleted: false`r`n---`r`n" }
    $capacity60 = Invoke-Script $generator @("-VaultRoot", $case60, "-Date", "2026-08-23", "-Lane", "SundayReview", "-CapacityMinutes", "60")
    Assert-Test "Sunday 60-minute budget is parameterized" ($capacity60.Text.Contains("闭卷回顾（15 分钟）") -and $capacity60.Text.Contains("四个 P0 逐项验收（30 分钟）") -and $capacity60.Text.Contains("本次进入闭卷考核（1/4）")) "the flow totals 60 minutes and admits one due review"

    $case120 = Join-Path $tmpRoot "capacity120"
    New-BaseFixture $case120
    foreach ($i in 1..4) { Write-Utf8Bom (Join-Path $case120 ("00_Learning\Reviews\REV-C120-0{0}.md" -f $i)) "---`r`ntype: learning-review-item`r`nitem_id: REV-C120-0$i`r`nstatus: active`r`ntopic: Capacity 120 topic $i`r`nreview_due: 2026-08-23`r`ncompleted: false`r`n---`r`n" }
    $capacity120 = Invoke-Script $generator @("-VaultRoot", $case120, "-Date", "2026-08-23", "-Lane", "SundayReview", "-CapacityMinutes", "120")
    Assert-Test "Sunday 120-minute budget is parameterized" ($capacity120.Text.Contains("闭卷回顾（30 分钟）") -and $capacity120.Text.Contains("四个 P0 逐项验收（60 分钟）") -and $capacity120.Text.Contains("本次进入闭卷考核（3/4）") -and $capacity120.Text.Contains("Capacity 120 topic 4")) "the flow totals 120 minutes, admits three reviews, and keeps the single deferred item visible"

    $caseFriday = Join-Path $tmpRoot "friday-end"
    New-BaseFixture $caseFriday "[]" "pending" $false "open" 0 "2026-08-21"
    $fridayEnd = Invoke-Script $generator @("-VaultRoot", $caseFriday, "-Date", "2026-08-21")
    Assert-Test "week_end does not force closure" ($fridayEnd.Text.Contains("lane: MathStatistics") -and -not $fridayEnd.Text.Contains("四个 P0 的本次验收合同")) "closure is an explicit user action, not a calendar side effect"

    $weekPath = Join-Path $case1 "00_Learning\Weeks\W01.md"
    $weekHashBeforeFeedback = (Get-FileHash -LiteralPath $weekPath -Algorithm SHA256).Hash
    foreach ($field in @{
        feedback_state = "complete"; concept_score = "3"; problem_solving_score = "3"; research_transfer_score = "3"; independence_score = "3"; review_decision = "no-review"
    }.GetEnumerator()) { $sundayText = Set-Inline $sundayText $field.Key $field.Value }
    Write-Utf8Bom $sundayPath $sundayText
    $processed = Invoke-Script $processor @("-VaultRoot", $case1, "-Path", $sundayPath, "-Date", "2026-08-23", "-Apply")
    $weekHashAfterFeedback = (Get-FileHash -LiteralPath $weekPath -Algorithm SHA256).Hash
    Assert-Test "Daily processor cannot write Weeks" ($processed.Text.Contains("RESULT=COMPLETED_NO_REVIEW") -and $weekHashBeforeFeedback -eq $weekHashAfterFeedback) "Process-LearningFeedback remains Daily/Review scoped"

    $sundayText = Get-Content -LiteralPath $sundayPath -Raw -Encoding UTF8
    foreach ($i in 1..4) {
        $result = if ($i -eq 2) { "rollover" } else { "pass" }
        $evidence = if ($result -eq "pass") { "evidence-W01-P0-$i" } else { "" }
        $reason = if ($result -eq "pass") { "" } else { "independent code artifact incomplete" }
        $sundayText = Set-Inline $sundayText ("p0_{0}_result" -f $i) $result
        $sundayText = Set-Inline $sundayText ("p0_{0}_evidence" -f $i) $evidence
        $sundayText = Set-Inline $sundayText ("p0_{0}_reason" -f $i) $reason
    }
    $sundayText = Set-Inline $sundayText "week_closure_decision" "approve"
    $sundayText = Set-Inline $sundayText "next_week_request" "create"
    Write-Utf8Bom $sundayPath $sundayText

    $invalidText = Set-Inline $sundayText "p0_1_evidence" ""
    Write-Utf8Bom $sundayPath $invalidText
    $invalid = Invoke-Script $closer @("-VaultRoot", $case1, "-WeekPath", $weekPath, "-SundayPath", $sundayPath, "-Date", "2026-08-23")
    Assert-Test "Pass without evidence is blocked" ($invalid.Text.Contains("RESULT=INVALID_CLOSURE_INPUT") -and $invalid.Text.Contains("P0-1 pass requires evidence")) "per-P0 evidence is mandatory"
    Write-Utf8Bom $sundayPath $sundayText

    $weekHashBeforeDryRun = (Get-FileHash -LiteralPath $weekPath -Algorithm SHA256).Hash
    $dryRun = Invoke-Script $closer @("-VaultRoot", $case1, "-WeekPath", $weekPath, "-SundayPath", $sundayPath, "-Date", "2026-08-23")
    $weekHashAfterDryRun = (Get-FileHash -LiteralPath $weekPath -Algorithm SHA256).Hash
    Assert-Test "Week closure defaults to dry-run" ($dryRun.Text.Contains("COMPUTED_P0_DONE=3") -and $dryRun.Text.Contains("RESULT=DRY_RUN") -and $weekHashBeforeDryRun -eq $weekHashAfterDryRun) "preview computes three passes and performs no write"

    $applied = Invoke-Script $closer @("-VaultRoot", $case1, "-WeekPath", $weekPath, "-SundayPath", $sundayPath, "-Date", "2026-08-23", "-Apply")
    $closedWeek = Get-Content -LiteralPath $weekPath -Raw -Encoding UTF8
    Assert-Test "Approved closure writes consistent week state" ($applied.Text.Contains("RESULT=CLOSED") -and $closedWeek.Contains("completed: true") -and $closedWeek.Contains("closure_state: user-approved") -and $closedWeek.Contains("review_state: pending-review") -and -not $closedWeek.Contains("review_state: user-approved") -and $closedWeek.Contains("p0_done: 3") -and $closedWeek.Contains("next_week_decision: create")) "calendar closure is separate from 4/4 mastery and does not invent a review_state value"
    Assert-Test "Rollover and closure evidence are durable" ($closedWeek.Contains("P0-2|source=W1|result=rollover") -and $closedWeek.Contains("WEEK_CLOSURE_RESULT_START") -and $closedWeek.Contains("evidence-W01-P0-1")) "non-pass occupies one stable lane and pass evidence remains inspectable"
    $hasBareCr = [regex]::IsMatch($closedWeek, "`r(?!`n)")
    Assert-Test "Closure managed block preserves literal field names" (-not $hasBareCr -and $closedWeek.Contains("- next_week_decision：create") -and $closedWeek.Contains("- rollover：P0-2")) "PowerShell markdown backticks cannot split n/r-prefixed field names"
    $closeAgain = Invoke-Script $closer @("-VaultRoot", $case1, "-WeekPath", $weekPath, "-SundayPath", $sundayPath, "-Date", "2026-08-23", "-Apply")
    Assert-Test "Week closure is idempotent" ($closeAgain.Text.Contains("RESULT=ALREADY_CLOSED")) "second apply performs no duplicate write"

    $weekDryRun = Invoke-Script $weekGenerator @("-VaultRoot", $case1, "-PreviousWeekPath", $weekPath, "-Date", "2026-08-23")
    $w02Path = Join-Path $case1 "00_Learning\Weeks\W02_2026-08-23_学习周卡.md"
    Assert-Test "Next week defaults to dry-run" ($weekDryRun.Text.Contains("ROLLOVER_COUNT=1") -and $weekDryRun.Text.Contains("NEW_CURRICULUM_COUNT=3") -and $weekDryRun.Text.Contains("TOTAL_P0=4") -and -not (Test-Path -LiteralPath $w02Path)) "preview reserves the rollover slot without writing"
    $weekApply = Invoke-Script $weekGenerator @("-VaultRoot", $case1, "-PreviousWeekPath", $weekPath, "-Date", "2026-08-23", "-Apply")
    $w02Text = Get-Content -LiteralPath $w02Path -Raw -Encoding UTF8
    $p0HeadingCount = [regex]::Matches($w02Text, '(?m)^## P0-[1-4]\b').Count
    Assert-Test "W02 uses exactly four slots" ($weekApply.Text.Contains("RESULT=CREATED") -and $p0HeadingCount -eq 4 -and -not $w02Text.Contains("## P0-5")) "rollover never creates a fifth P0"
    Assert-Test "W02 combines rollover with Cycle source" ($w02Text.Contains("延续 W1：write a function and tests") -and $w02Text.Contains("Bernoulli/Binomial/Poisson/Normal") -and $w02Text.Contains("manuscript Results")) "P0-2 rolls over while untouched lanes use the W2 roadmap"
    $weekAgain = Invoke-Script $weekGenerator @("-VaultRoot", $case1, "-PreviousWeekPath", $weekPath, "-Date", "2026-08-24", "-Apply")
    Assert-Test "Week provisioning is idempotent" ($weekAgain.Text.Contains("RESULT=EXISTS")) "deterministic rerun does not overwrite W02"

    $case2 = Join-Path $tmpRoot "case2"
    New-BaseFixture $case2 '["P0-1|source=W1|result=rollover|reason=math gap|count=2", "P0-3|source=W1|result=repeat|reason=method gap|count=1"]' "create" $true "user-approved" 2
    $twoPass = Invoke-Script $weekGenerator @("-VaultRoot", $case2, "-PreviousWeekPath", (Join-Path $case2 "00_Learning\Weeks\W01.md"), "-Apply")
    $twoPassW02 = Get-Content -LiteralPath (Join-Path $case2 "00_Learning\Weeks\W02_2026-08-24_学习周卡.md") -Raw -Encoding UTF8
    Assert-Test "Two-pass week may still advance with bounded rollover" ($twoPass.Text.Contains("ROLLOVER_COUNT=2") -and $twoPass.Text.Contains("NEW_CURRICULUM_COUNT=2") -and [regex]::Matches($twoPassW02, '(?m)^## P0-[1-4]\b').Count -eq 4) "p0_done below three does not block the calendar, but two slots remain rollover"
    Assert-Test "Repeated rollover requests user re-scope" ($twoPass.Text.Contains("WARNING=REPEATED_ROLLOVER_REQUIRES_USER_RESCOPE:P0-1")) "the system warns without silently replacing or blocking the task"

    $case3 = Join-Path $tmpRoot "case3"
    New-BaseFixture $case3 "[]" "hold" $true "user-approved" 4
    $held = Invoke-Script $weekGenerator @("-VaultRoot", $case3, "-PreviousWeekPath", (Join-Path $case3 "00_Learning\Weeks\W01.md"), "-Apply")
    Assert-Test "User hold blocks next week" ($held.Text.Contains("RESULT=BLOCKED") -and $held.Text.Contains("PREVIOUS_WEEK_NOT_APPROVED")) "next_week_decision=create is a hard user gate"

    $failCount = @($results | Where-Object Status -eq "FAIL").Count
    Write-Output ("WEEKLY_CLOSURE_TEST_SUMMARY: TESTS={0}; FAIL={1}" -f $results.Count, $failCount)
    if ($failCount -gt 0) { exit 2 }
    exit 0
} finally {
    if (-not $env:RESEARCH_OS_KEEP_TEST_TMP -and (Test-Path -LiteralPath $tmpRoot)) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
}
