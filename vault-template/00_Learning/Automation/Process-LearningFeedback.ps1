[CmdletBinding()]
param(
    [string]$Path,
    [datetime]$Date = (Get-Date),
    [string]$VaultRoot,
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
$dailyRoot = Join-Path $learningRoot "Daily"
$reviewRoot = Join-Path $learningRoot "Reviews"
$processDate = $Date.Date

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

function Escape-YamlDoubleQuoted {
    param([string]$Value)
    return ($Value -replace '\\', '\\' -replace '"', '\"')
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
    $newBlock = "---`r`n" + $frontmatter + "`r`n---`r`n"
    return $newBlock + $Text.Substring($match.Index + $match.Length)
}

if ([string]::IsNullOrWhiteSpace($Path)) {
    $candidates = @()
    if (Test-Path -LiteralPath $dailyRoot -PathType Container) {
        foreach ($file in (Get-ChildItem -LiteralPath $dailyRoot -Filter *.md -File)) {
            try {
                $candidateText = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
                $candidateFm = (Get-FrontmatterMatch $candidateText $file.FullName).Groups[1].Value
                if ((Get-Scalar $candidateFm "type") -ne "learning-day") { continue }
                $processed = (Get-Scalar $candidateFm "feedback_processed").ToLowerInvariant() -eq "true"
                $status = (Get-Scalar $candidateFm "status").ToLowerInvariant()
                if ($processed -or $status -eq "abandoned") { continue }
                $sourceDate = Get-Scalar $candidateFm "date"
                $ordinal = 0
                if (-not [int]::TryParse((Get-Scalar $candidateFm "session_ordinal"), [ref]$ordinal)) { $ordinal = 1 }
                $feedback = (Get-InlineField $candidateText "feedback_state").ToLowerInvariant()
                $decision = (Get-InlineField $candidateText "review_decision").ToLowerInvariant()
                $ready = $feedback -eq "complete" -and $decision -in @("schedule", "no-review")
                $candidates += [PSCustomObject]@{ File = $file; Date = $sourceDate; Ordinal = $ordinal; Ready = $ready }
            } catch { }
        }
    }
    if ($candidates.Count -eq 0) {
        Write-Output "RESULT=NO_OPEN_SESSION"
        exit 0
    }
    $todayText = $processDate.ToString("yyyy-MM-dd")
    $preferred = @($candidates | Where-Object { $_.Date -eq $todayText -and $_.Ready } | Sort-Object Ordinal -Descending)
    if ($preferred.Count -eq 0) { $preferred = @($candidates | Where-Object { $_.Date -eq $todayText } | Sort-Object Ordinal -Descending) }
    if ($preferred.Count -eq 0) { $preferred = @($candidates | Sort-Object @{ Expression = { $_.Date }; Descending = $true }, @{ Expression = { $_.Ordinal }; Descending = $true }) }
    $Path = $preferred[0].File.FullName
}
$Path = [System.IO.Path]::GetFullPath($Path)
if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Feedback source not found: $Path" }
$rootPrefix = $learningRoot.TrimEnd('\') + "\"
if (-not $Path.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Feedback source must stay inside 00_Learning: $Path"
}

$text = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
$frontmatterMatch = Get-FrontmatterMatch $text $Path
$frontmatter = $frontmatterMatch.Groups[1].Value
$sourceType = Get-Scalar $frontmatter "type"
if ($sourceType -ne "learning-day" -and $sourceType -ne "learning-review-item") {
    throw "Unsupported feedback source type: $sourceType"
}

$feedbackState = (Get-InlineField $text "feedback_state").ToLowerInvariant()
$decision = (Get-InlineField $text "review_decision").ToLowerInvariant()
$reviewAfterText = Get-InlineField $text "review_after_days"
$reason = Get-InlineField $text "review_reason"
$scoreKeys = @("concept_score", "problem_solving_score", "research_transfer_score", "independence_score")
$scores = @()
$scoresComplete = $true
foreach ($key in $scoreKeys) {
    $score = 0
    $raw = Get-InlineField $text $key
    if (-not [int]::TryParse($raw, [ref]$score) -or $score -lt 0 -or $score -gt 4) {
        $scoresComplete = $false
    } else {
        $scores += $score
    }
}
$recommendation = if (-not $scoresComplete) {
    "INCOMPLETE_SCORES"
} elseif (@($scores | Where-Object { $_ -le 2 }).Count -gt 0) {
    "REVIEW_RECOMMENDED"
} else {
    "REVIEW_OPTIONAL"
}

Write-Output "SOURCE_TYPE=$sourceType"
Write-Output "SOURCE_PATH=$Path"
Write-Output "RECOMMENDATION=$recommendation"
Write-Output "USER_DECISION=$decision"

if ($feedbackState -ne "complete") {
    Write-Output "RESULT=NEEDS_FEEDBACK"
    exit 0
}
if (-not $scoresComplete) {
    Write-Output "RESULT=NEEDS_COMPLETE_SCORES"
    exit 0
}
if ($decision -eq "pending" -or $decision -eq "" -or $decision -eq "defer") {
    Write-Output "RESULT=NEEDS_USER_DECISION"
    exit 0
}
if ($decision -ne "schedule" -and $decision -ne "no-review") {
    throw "review_decision must be schedule, no-review, or defer"
}

$reviewAfterDays = 0
if ($decision -eq "schedule") {
    if (-not [int]::TryParse($reviewAfterText, [ref]$reviewAfterDays) -or $reviewAfterDays -lt 1 -or $reviewAfterDays -gt 365) {
        throw "review_after_days must be an integer from 1 to 365 when review_decision=schedule"
    }
}

$topics = @()
$sourceDate = Get-Scalar $frontmatter "date"
$sourceBase = [System.IO.Path]::GetFileNameWithoutExtension($Path)
$round = 0
$rootItemId = ""
if ($sourceType -eq "learning-day") {
    $topicText = Get-InlineField $text "review_topics"
    $topics = @($topicText -split '[|；;]' | ForEach-Object { $_.Trim() } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $round = 0
    $sessionId = Get-Scalar $frontmatter "session_id"
} else {
    $topic = Get-Scalar $frontmatter "topic"
    if (-not [string]::IsNullOrWhiteSpace($topic)) { $topics = @($topic) }
    $roundText = Get-Scalar $frontmatter "review_round"
    [void][int]::TryParse($roundText, [ref]$round)
    $rootItemId = Get-Scalar $frontmatter "root_item_id"
}

if ($decision -eq "schedule" -and $topics.Count -eq 0) {
    throw "At least one review topic is required when review_decision=schedule"
}

$createdPaths = @()
if ($decision -eq "schedule") {
    if ($Apply -and -not (Test-Path -LiteralPath $reviewRoot -PathType Container)) { New-Item -ItemType Directory -Path $reviewRoot -Force | Out-Null }
    for ($i = 0; $i -lt $topics.Count; $i++) {
        $topic = $topics[$i]
        if ($sourceType -eq "learning-day") {
            $dayId = if (-not [string]::IsNullOrWhiteSpace($sessionId)) {
                $sessionId -replace '[^A-Za-z0-9-]', '-'
            } elseif ($sourceDate) {
                $sourceDate.Replace('-', '')
            } else {
                $processDate.ToString("yyyyMMdd")
            }
            $itemId = "REV-{0}-{1:00}" -f $dayId, ($i + 1)
            $itemRound = 1
            $itemRootId = $itemId
            $sourceLink = "[[../Daily/$sourceBase]]"
        } else {
            if ([string]::IsNullOrWhiteSpace($rootItemId)) { $rootItemId = Get-Scalar $frontmatter "item_id" }
            $itemRound = $round + 1
            $itemId = "{0}-R{1}" -f $rootItemId, $itemRound
            $itemRootId = $rootItemId
            $sourceLink = "[[$sourceBase]]"
        }
        $reviewDue = $processDate.AddDays($reviewAfterDays).ToString("yyyy-MM-dd")
        $targetPath = Join-Path $reviewRoot ($itemId + ".md")
        $yamlTopic = Escape-YamlDoubleQuoted $topic
        $yamlReason = Escape-YamlDoubleQuoted $reason
        $reviewContent = @"
---
type: learning-review-item
item_id: $itemId
root_item_id: $itemRootId
status: active
review_state: pending-review
topic: "$yamlTopic"
source_ref: "$sourceLink"
review_due: $reviewDue
review_interval_days: $reviewAfterDays
review_round: $itemRound
completed: false
created: $($processDate.ToString("yyyy-MM-dd"))
updated: $($processDate.ToString("yyyy-MM-dd"))
tags:
  - learning-review
  - spaced-review
---

# 回顾｜$topic｜第 $itemRound 轮

> 来源：$sourceLink
>
> 安排原因：$reason
>
> 原则：先闭卷回忆，再看来源；先做新题或新情境迁移，再判断是否掌握。

## 回顾指南

1. 不看资料，用自己的话解释“$topic”。
2. 写出关键公式、假设、输入输出或判断边界。
3. 完成一道新题、一个最小代码例子，或一个生信科研迁移判断。
4. 回看来源，列出遗漏和错误。
5. 根据真实表现决定关闭或继续安排，而不是因为“看懂答案”就结束。

## 回顾反馈

- 闭卷时能想起什么：
- 新题 / 新情境表现：
- 仍然错误或模糊：
- 对当前科研的迁移：

feedback_state:: pending
concept_score:: pending
problem_solving_score:: pending
research_transfer_score:: pending
independence_score:: pending
review_decision:: pending
review_after_days:: 7
review_topics:: $topic
review_reason::
"@
        if ($Apply) {
            if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
                $existingReview = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8
                $existingFm = (Get-FrontmatterMatch $existingReview $targetPath).Groups[1].Value
                if ((Get-Scalar $existingFm "source_ref") -ne $sourceLink) { throw "Review ID collision for $targetPath" }
            } else {
                [System.IO.File]::WriteAllText($targetPath, $reviewContent, [System.Text.UTF8Encoding]::new($true))
                $createdPaths += $targetPath
            }
        } else {
            $createdPaths += $targetPath
        }
        Write-Output "REVIEW_PATH=$targetPath"
    }
}

if ($Apply) {
    $text = Set-FrontmatterScalar $text "feedback_processed" "true"
    $text = Set-FrontmatterScalar $text "status" "done"
    $text = Set-FrontmatterScalar $text "completed" "true"
    $text = Set-FrontmatterScalar $text "completed_at" $processDate.ToString("yyyy-MM-dd")
    $text = Set-FrontmatterScalar $text "updated" $processDate.ToString("yyyy-MM-dd")
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($true))
}

if ($decision -eq "no-review") {
    Write-Output $(if ($Apply) { "RESULT=COMPLETED_NO_REVIEW" } else { "RESULT=DRY_RUN_NO_REVIEW" })
} else {
    Write-Output $(if ($Apply) { "RESULT=REVIEW_SCHEDULED" } else { "RESULT=DRY_RUN_REVIEW_SCHEDULED" })
}
