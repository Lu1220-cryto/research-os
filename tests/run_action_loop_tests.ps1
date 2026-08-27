[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $testsRoot))
$vaultRoot = [System.IO.Path]::GetFullPath((Join-Path $researchOsRoot "vault-template"))
$tmpRoot = [System.IO.Path]::GetFullPath((Join-Path $testsRoot "tmp\action-loop"))
$expectedPrefix = $testsRoot.TrimEnd('\') + "\"
if (-not $tmpRoot.StartsWith($expectedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe tmp path: $tmpRoot" }
$generator = Join-Path $vaultRoot "00_Learning\Automation\New-LearningDay.ps1"
$processor = Join-Path $vaultRoot "00_Learning\Automation\Process-LearningFeedback.ps1"
$results = @()

function Assert-Test {
    param([string]$Name, [bool]$Condition, [string]$Detail)
    $status = if ($Condition) { "PASS" } else { "FAIL" }
    $script:results += [PSCustomObject]@{ Status = $status; Name = $Name; Detail = $Detail }
    Write-Output ("[{0}] {1}: {2}" -f $status, $Name, $Detail)
}

function Invoke-Script {
    param([string]$ScriptPath, [string[]]$Arguments)
    $output = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ScriptPath @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    return [PSCustomObject]@{ ExitCode = $LASTEXITCODE; Output = $output; Text = ($output -join [Environment]::NewLine) }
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

try {
    if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
    New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

    $weekText = @"
---
type: learning-week
status: active
review_state: pending-review
week_number: 1
week_start: 2026-08-17
week_end: 2026-08-23
due: 2026-08-23
completed: false
p0_total: 4
p0_done: 0
focus: "Probability, Python, pseudoreplication, research delivery"
next_action: "Complete four W01 outcomes"
---

# W01

## P0-1 Math
**Task**: derive probability and solve a new problem
- [ ] explain expectation

## P0-2 Python
**Task**: write a function and tests
- [ ] write tests

## P0-3 Bioinformatics
**Task**: explain sample-level inference and pseudoreplication
- [ ] identify the observation unit

## P0-4 Research
**Task**: close one real research decision
- [ ] link evidence

## Sunday Review
- [ ] closed-book test
"@
    Write-Utf8Bom (Join-Path $tmpRoot "00_Learning\Weeks\W01.md") $weekText

    $projectText = @"
---
type: project
status: active
review_state: pending-review
project: test-project
stage: active-stage
next_action: "Choose the analysis branch"
next_review: 2026-08-19
blocked_by: []
updated: 2026-08-19
---
"@
    Write-Utf8Bom (Join-Path $tmpRoot "02_Projects\Project.md") $projectText

    $dueReview = @"
---
type: learning-review-item
item_id: REV-OLD-01
root_item_id: REV-OLD-01
status: active
review_state: pending-review
topic: "Bayes theorem"
review_due: 2026-08-18
review_round: 1
completed: false
---
"@
    Write-Utf8Bom (Join-Path $tmpRoot "00_Learning\Reviews\REV-OLD-01.md") $dueReview

    $generated = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-19", "-Lane", "BioinformaticsMethod", "-Apply")
    $dailyPath = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Daily") -Filter "2026-08-19_*.md" -File | Select-Object -First 1).FullName
    Assert-Test "daily guide generated" ($generated.ExitCode -eq 0 -and $dailyPath -and (Test-Path -LiteralPath $dailyPath)) "exit=$($generated.ExitCode); path=$dailyPath"
    $dailyText = Get-Content -LiteralPath $dailyPath -Raw -Encoding UTF8
    Assert-Test "guide binds active pool and explicit lane" ($dailyText.Contains("lane: BioinformaticsMethod") -and $dailyText.Contains("p0_slot: P0-3") -and $dailyText.Contains("sample-level inference")) "explicit lane overrides calendar and records its P0 slot"
    Assert-Test "guide binds due review and research context" ($dailyText.Contains("Bayes theorem") -and $dailyText.Contains("Choose the analysis branch")) "due review and active project next_action are projected"
    Assert-Test "guide contains Chat and feedback contracts" ($dailyText.Contains("CHAT_PROMPT_START") -and $dailyText.Contains("feedback_state:: pending") -and $dailyText.Contains("review_decision:: pending")) "copyable prompt and user decision fields exist"

    $hashBefore = (Get-FileHash -LiteralPath $dailyPath -Algorithm SHA256).Hash
    $again = Invoke-Script $generator @("-VaultRoot", $tmpRoot, "-Date", "2026-08-19", "-Lane", "BioinformaticsMethod", "-Apply")
    $hashAfter = (Get-FileHash -LiteralPath $dailyPath -Algorithm SHA256).Hash
    Assert-Test "open session generation is idempotent" ($again.Text.Contains("RESULT=OPEN_SESSION_EXISTS") -and $hashBefore -eq $hashAfter) "existing feedback is not overwritten"

    $pending = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19")
    Assert-Test "pending feedback stays pending" ($pending.ExitCode -eq 0 -and $pending.Text.Contains("RECOMMENDATION=INCOMPLETE_SCORES") -and $pending.Text.Contains("RESULT=NEEDS_FEEDBACK")) "system does not infer a user decision"

    $incompleteScoresText = Set-Inline $dailyText "feedback_state" "complete"
    Write-Utf8Bom $dailyPath $incompleteScoresText
    $incompleteScores = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19", "-Apply")
    Assert-Test "complete label cannot bypass missing scores" ($incompleteScores.Text.Contains("RESULT=NEEDS_COMPLETE_SCORES") -and -not $incompleteScores.Text.Contains("RESULT=COMPLETED")) "all four 0-4 scores are required before processing"

    $deferredText = $dailyText
    $deferredText = Set-Inline $deferredText "feedback_state" "complete"
    $deferredText = Set-Inline $deferredText "concept_score" "3"
    $deferredText = Set-Inline $deferredText "problem_solving_score" "3"
    $deferredText = Set-Inline $deferredText "research_transfer_score" "3"
    $deferredText = Set-Inline $deferredText "independence_score" "3"
    $deferredText = Set-Inline $deferredText "review_decision" "defer"
    Write-Utf8Bom $dailyPath $deferredText
    $deferred = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19", "-Apply")
    Assert-Test "Deferred review decision blocks daily processing" ($deferred.Text.Contains("RESULT=NEEDS_USER_DECISION") -and -not $deferred.Text.Contains("RESULT=COMPLETED")) "week closure cannot bypass an unresolved daily review decision"

    $dailyText = Set-Inline $dailyText "feedback_state" "complete"
    $dailyText = Set-Inline $dailyText "concept_score" "2"
    $dailyText = Set-Inline $dailyText "problem_solving_score" "1"
    $dailyText = Set-Inline $dailyText "research_transfer_score" "3"
    $dailyText = Set-Inline $dailyText "independence_score" "2"
    $dailyText = Set-Inline $dailyText "review_decision" "schedule"
    $dailyText = Set-Inline $dailyText "review_after_days" "3"
    $dailyText = Set-Inline $dailyText "review_topics" "Conditional probability | Pseudoreplication"
    $dailyText = Set-Inline $dailyText "review_reason" "weak independent recall"
    Write-Utf8Bom $dailyPath $dailyText

    $dryRun = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19")
    $preApplyNew = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Reviews") -Filter "REV-LS-W1-20260819-01-*.md" -File -ErrorAction SilentlyContinue).Count
    Assert-Test "weak mastery recommends review without auto-write" ($dryRun.Text.Contains("RECOMMENDATION=REVIEW_RECOMMENDED") -and $dryRun.Text.Contains("RESULT=DRY_RUN_REVIEW_SCHEDULED") -and $preApplyNew -eq 0) "dry-run honors user schedule but creates nothing"

    $applied = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19", "-Apply")
    $newItems = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Reviews") -Filter "REV-LS-W1-20260819-01-*.md" -File | Sort-Object Name)
    Assert-Test "user-approved topics enter review queue" ($applied.ExitCode -eq 0 -and $applied.Text.Contains("RESULT=REVIEW_SCHEDULED") -and $newItems.Count -eq 2) "two topics create two deterministic review items"
    $firstReviewText = Get-Content -LiteralPath $newItems[0].FullName -Raw -Encoding UTF8
    Assert-Test "review due date and retrieval contract are correct" ($firstReviewText.Contains("review_due: 2026-08-22") -and $firstReviewText.Contains("feedback_state:: pending") -and $firstReviewText.Contains("先闭卷")) "3-day review is inspectable and reusable"
    $processedDay = Get-Content -LiteralPath $dailyPath -Raw -Encoding UTF8
    Assert-Test "processed day records completion" ($processedDay.Contains("feedback_processed: true") -and $processedDay.Contains("status: done") -and $processedDay.Contains("completed: true")) "daily feedback closure is durable"

    $repeat = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $dailyPath, "-Date", "2026-08-19", "-Apply")
    $afterRepeat = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Reviews") -Filter "REV-LS-W1-20260819-01-*.md" -File).Count
    Assert-Test "feedback processing is idempotent" ($repeat.ExitCode -eq 0 -and $afterRepeat -eq 2) "rerun does not duplicate review items"

    $secondPath = $newItems[1].FullName
    $secondText = Get-Content -LiteralPath $secondPath -Raw -Encoding UTF8
    $secondText = Set-Inline $secondText "feedback_state" "complete"
    $secondText = Set-Inline $secondText "concept_score" "4"
    $secondText = Set-Inline $secondText "problem_solving_score" "4"
    $secondText = Set-Inline $secondText "research_transfer_score" "3"
    $secondText = Set-Inline $secondText "independence_score" "4"
    $secondText = Set-Inline $secondText "review_decision" "no-review"
    Write-Utf8Bom $secondPath $secondText
    $noReview = Invoke-Script $processor @("-VaultRoot", $tmpRoot, "-Path", $secondPath, "-Date", "2026-08-22", "-Apply")
    $r2Count = @(Get-ChildItem -LiteralPath (Join-Path $tmpRoot "00_Learning\Reviews") -Filter "*-R2.md" -File -ErrorAction SilentlyContinue).Count
    Assert-Test "user can close a strong review" ($noReview.Text.Contains("RECOMMENDATION=REVIEW_OPTIONAL") -and $noReview.Text.Contains("RESULT=COMPLETED_NO_REVIEW") -and $r2Count -eq 0) "recommendation never overrides no-review"

    $failCount = @($results | Where-Object Status -eq "FAIL").Count
    Write-Output ("ACTION_LOOP_TEST_SUMMARY: TESTS={0}; FAIL={1}" -f $results.Count, $failCount)
    if ($failCount -gt 0) { exit 2 }
    exit 0
} finally {
    if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
}
