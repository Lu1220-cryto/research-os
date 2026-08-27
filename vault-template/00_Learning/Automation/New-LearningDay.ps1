[CmdletBinding()]
param(
    [datetime]$Date = (Get-Date),
    [string]$VaultRoot,
    [string]$WeekPath,
    [ValidateSet("Auto", "NextUnfinished", "MathStatistics", "PythonEngineering", "BioinformaticsMethod", "ResearchTransfer", "Integration", "SundayReview", "ClosedBookReview")]
    [string]$Lane = "NextUnfinished",
    [ValidateSet("", "P0-1", "P0-2", "P0-3", "P0-4", "ALL")]
    [string]$P0Slot = "",
    [ValidateRange(15, 720)]
    [int]$CapacityMinutes = 90,
    [switch]$Apply,
    [switch]$Open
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
$reviewRoot = Join-Path $learningRoot "Reviews"
$projectRoot = Join-Path $VaultRoot "02_Projects"
$targetDate = $Date.Date
$dateText = $targetDate.ToString("yyyy-MM-dd")

function Get-FrontmatterText {
    param([string]$Text, [string]$Source)
    $match = [regex]::Match($Text, '\A---[ \t]*\r?\n(.*?)\r?\n---(?:\r?\n|\z)', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    if (-not $match.Success) { throw "YAML frontmatter missing: $Source" }
    return $match.Groups[1].Value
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

function ConvertTo-DateOrNull {
    param([string]$Value)
    $parsed = [datetime]::MinValue
    if (-not [string]::IsNullOrWhiteSpace($Value) -and [datetime]::TryParse($Value, [ref]$parsed)) { return $parsed.Date }
    return $null
}

function Escape-YamlDoubleQuoted {
    param([string]$Value)
    return ($Value -replace '\\', '\\' -replace '"', '\"')
}

function Get-SectionText {
    param([string]$Text, [string]$HeadingPattern)
    $pattern = '(?ms)^##[ \t]+' + $HeadingPattern + '[^\r\n]*\r?\n(.*?)(?=^##[ \t]+|\z)'
    $match = [regex]::Match($Text, $pattern)
    if ($match.Success) { return $match.Groups[1].Value.Trim() }
    return ""
}

function Get-TaskSummary {
    param([string]$Section)
    $taskMatch = [regex]::Match($Section, '(?m)^\*\*(?:任务|Task)\*\*[：:][ \t]*(.+)$', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($taskMatch.Success -and -not [string]::IsNullOrWhiteSpace($taskMatch.Groups[1].Value)) {
        return $taskMatch.Groups[1].Value.Trim()
    }
    $items = @([regex]::Matches($Section, '(?m)^[ \t]*-[ \t]+\[[ ]\][ \t]+(.+)$') | ForEach-Object { $_.Groups[1].Value.Trim() } | Select-Object -First 3)
    if ($items.Count -gt 0) { return ($items -join "；") }
    return "按本周卡完成本泳道的最小可验证动作"
}

function Get-EvidenceSummary {
    param([string]$Section)
    $match = [regex]::Match($Section, '(?ms)^\*\*(?:验收证据|Acceptance evidence)\*\*[：:][ \t]*(.*?)(?=^\*\*|\z)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) { return "周卡未登记验收证据要求" }
    $value = ($match.Groups[1].Value -replace '(?m)^[ \t]*-[ \t]*', '' -replace '\r?\n+', '；').Trim(' ', '；')
    if ([string]::IsNullOrWhiteSpace($value)) { return "周卡未登记验收证据要求" }
    return $value
}

function Open-ObsidianFile {
    param([string]$Path)
    if (-not $Open -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $relative = $Path.Substring($VaultRoot.TrimEnd('\').Length + 1).Replace('\', '/')
    $vaultName = Split-Path -Leaf $VaultRoot
    $uri = "obsidian://open?vault={0}&file={1}" -f [uri]::EscapeDataString($vaultName), [uri]::EscapeDataString($relative)
    Start-Process $uri
}

if (-not (Test-Path -LiteralPath $weekRoot -PathType Container)) { throw "Learning week directory not found: $weekRoot" }

$openWeeks = @()
foreach ($file in (Get-ChildItem -LiteralPath $weekRoot -Filter *.md -File)) {
    $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    try {
        $fm = Get-FrontmatterText $text $file.FullName
        if ((Get-Scalar $fm "type") -ne "learning-week") { continue }
        if ((Get-Scalar $fm "completed").ToLowerInvariant() -eq "true") { continue }
        if ((Get-Scalar $fm "closure_state").ToLowerInvariant() -eq "user-approved") { continue }
        $start = ConvertTo-DateOrNull (Get-Scalar $fm "week_start")
        $end = ConvertTo-DateOrNull (Get-Scalar $fm "week_end")
        $number = 0
        [void][int]::TryParse((Get-Scalar $fm "week_number"), [ref]$number)
        $openWeeks += [PSCustomObject]@{ File = $file; Text = $text; Frontmatter = $fm; Start = $start; End = $end; Number = $number }
    } catch {
        Write-Warning $_.Exception.Message
    }
}
if (-not [string]::IsNullOrWhiteSpace($WeekPath)) {
    $resolvedWeekPath = [System.IO.Path]::GetFullPath($WeekPath)
    $weekPrefix = [System.IO.Path]::GetFullPath($weekRoot).TrimEnd('\') + "\"
    if (-not $resolvedWeekPath.StartsWith($weekPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { throw "WeekPath must stay inside $weekRoot" }
    $openWeeks = @($openWeeks | Where-Object { $_.File.FullName -eq $resolvedWeekPath })
}
if ($openWeeks.Count -eq 0) {
    Write-Output "RESULT=NO_OPEN_POOL"
    exit 0
}
if ($openWeeks.Count -gt 1) {
    Write-Output "RESULT=MULTIPLE_OPEN_POOLS"
    foreach ($item in ($openWeeks | Sort-Object Number)) { Write-Output "OPEN_WEEK=$($item.File.FullName)" }
    exit 0
}
$week = $openWeeks[0]
$weekNumber = Get-Scalar $week.Frontmatter "week_number"

$laneToP0 = @{
    MathStatistics = "P0-1"
    PythonEngineering = "P0-2"
    BioinformaticsMethod = "P0-3"
    ResearchTransfer = "P0-4"
}
$p0ToLane = @{
    "P0-1" = "MathStatistics"
    "P0-2" = "PythonEngineering"
    "P0-3" = "BioinformaticsMethod"
    "P0-4" = "ResearchTransfer"
}

$sessions = @()
if (Test-Path -LiteralPath $dailyRoot -PathType Container) {
    foreach ($file in (Get-ChildItem -LiteralPath $dailyRoot -Filter *.md -File)) {
        try {
            $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
            $fm = Get-FrontmatterText $text $file.FullName
            if ((Get-Scalar $fm "type") -ne "learning-day" -or (Get-Scalar $fm "week_number") -ne $weekNumber) { continue }
            $sessionLane = Get-Scalar $fm "lane"
            $slot = Get-Scalar $fm "p0_slot"
            if ([string]::IsNullOrWhiteSpace($slot) -and $laneToP0.ContainsKey($sessionLane)) { $slot = $laneToP0[$sessionLane] }
            $ordinal = 0
            if (-not [int]::TryParse((Get-Scalar $fm "session_ordinal"), [ref]$ordinal) -or $ordinal -lt 1) { $ordinal = 1 }
            $sessionDate = ConvertTo-DateOrNull (Get-Scalar $fm "date")
            $processed = (Get-Scalar $fm "feedback_processed").ToLowerInvariant() -eq "true"
            $sessionStatus = (Get-Scalar $fm "status").ToLowerInvariant()
            $sessions += [PSCustomObject]@{
                File = $file
                Lane = $sessionLane
                P0Slot = $slot
                Date = $sessionDate
                Ordinal = $ordinal
                Processed = $processed
                IsOpen = (-not $processed -and $sessionStatus -notin @("done", "abandoned"))
                Kind = Get-Scalar $fm "session_kind"
            }
        } catch {
            Write-Warning $_.Exception.Message
        }
    }
}

if ($Lane -eq "SundayReview") { $Lane = "ClosedBookReview" }
if ($Lane -eq "Auto") { $Lane = "NextUnfinished" }

if ($Lane -eq "NextUnfinished") {
    $openPoolSessions = @($sessions | Where-Object { $_.IsOpen } | Sort-Object Date, Ordinal -Descending)
    if ($openPoolSessions.Count -gt 0) {
        $existingPath = $openPoolSessions[0].File.FullName
        Write-Output "RESULT=OPEN_SESSION_EXISTS"
        Write-Output "DAILY_PATH=$existingPath"
        Open-ObsidianFile $existingPath
        exit 0
    }
    $rolloverText = Get-Scalar $week.Frontmatter "rollover"
    $p0Order = @()
    foreach ($slot in @("P0-1", "P0-2", "P0-3", "P0-4")) {
        if ($rolloverText -match [regex]::Escape($slot + "|")) { $p0Order += $slot }
    }
    foreach ($slot in @("P0-1", "P0-2", "P0-3", "P0-4")) {
        if ($slot -notin $p0Order) { $p0Order += $slot }
    }
    $nextSlots = @($p0Order | Where-Object { $candidate = $_; -not ($sessions | Where-Object { $_.Processed -and $_.P0Slot -eq $candidate }) } | Select-Object -First 1)
    if ($nextSlots.Count -eq 0) {
        Write-Output "RESULT=NEEDS_WEEKLY_REVIEW"
        Write-Output "WEEK_PATH=$($week.File.FullName)"
        exit 0
    }
    $P0Slot = [string]$nextSlots[0]
    $Lane = $p0ToLane[$P0Slot]
} elseif ($Lane -eq "ClosedBookReview") {
    $P0Slot = "ALL"
} elseif ($Lane -eq "Integration") {
    if ([string]::IsNullOrWhiteSpace($P0Slot)) { throw "Integration requires an explicit -P0Slot P0-1..P0-4" }
} else {
    $P0Slot = $laneToP0[$Lane]
}

if ($Lane -eq "ClosedBookReview") {
    $existingClosures = @($sessions | Where-Object { $_.Lane -eq "ClosedBookReview" } | Sort-Object Date, Ordinal -Descending)
    if ($existingClosures.Count -gt 0) {
        $existingPath = $existingClosures[0].File.FullName
        Write-Output "RESULT=CLOSURE_SESSION_EXISTS"
        Write-Output "DAILY_PATH=$existingPath"
        Open-ObsidianFile $existingPath
        exit 0
    }
}

$sameLaneOpen = @($sessions | Where-Object { $_.IsOpen -and $_.Lane -eq $Lane } | Sort-Object Date, Ordinal -Descending)
if ($sameLaneOpen.Count -gt 0) {
    $existingPath = $sameLaneOpen[0].File.FullName
    Write-Output "RESULT=OPEN_SESSION_EXISTS"
    Write-Output "DAILY_PATH=$existingPath"
    Open-ObsidianFile $existingPath
    exit 0
}

$sameDateSessions = @($sessions | Where-Object { $_.Date -and $_.Date -eq $targetDate })
$sessionOrdinal = 1
if ($sameDateSessions.Count -gt 0) { $sessionOrdinal = 1 + (($sameDateSessions | Measure-Object Ordinal -Maximum).Maximum) }
$sessionId = "LS-W{0}-{1}-{2:00}" -f ([int]$weekNumber), $targetDate.ToString("yyyyMMdd"), $sessionOrdinal
$safeSlot = if ($P0Slot -eq "ALL") { "ALL" } else { $P0Slot }
$fileSuffix = if ($Lane -eq "ClosedBookReview") { "周结算" } else { "学习会话" }
$outputPath = Join-Path $dailyRoot ("{0}_S{1:00}_{2}_{3}_{4}.md" -f $dateText, $sessionOrdinal, $safeSlot, $Lane, $fileSuffix)

$laneMeta = @{
    MathStatistics = [PSCustomObject]@{ Label = "数学 / 统计"; Heading = 'P0-1'; Goal = "理解概念、独立推导并用新题验证，而不是只看懂答案" }
    PythonEngineering = [PSCustomObject]@{ Label = "Python / 工程"; Heading = 'P0-2'; Goal = "先独立写代码和测试，再让 Chat 做 code review" }
    BioinformaticsMethod = [PSCustomObject]@{ Label = "生信方法拥有权"; Heading = 'P0-3'; Goal = "解释输入、模型、假设、统计单位和失败模式，并迁移到真实项目" }
    ResearchTransfer = [PSCustomObject]@{ Label = "科研迁移"; Heading = 'P0-4'; Goal = "把本周知识转化为一份真实科研判断或 artifact" }
    Integration = [PSCustomObject]@{ Label = "综合迁移"; Heading = 'P0-[1-4]'; Goal = "连接数学、代码、生信方法和真实科研问题" }
    ClosedBookReview = [PSCustomObject]@{ Label = "闭卷验收"; Heading = 'Sunday Review'; Goal = "不看资料回答、写代码并作科研方法判断" }
}
$meta = $laneMeta[$Lane]
$isSundayReview = ($Lane -eq "ClosedBookReview")
$sectionHeading = if ($Lane -eq "Integration") { $P0Slot } else { $meta.Heading }
$section = Get-SectionText $week.Text $sectionHeading
$taskSummary = Get-TaskSummary $section
$weekFocus = Get-Scalar $week.Frontmatter "focus"
$weekNextAction = Get-Scalar $week.Frontmatter "next_action"
$weekLink = "[[../Weeks/{0}|W{1} 学习周卡]]" -f $week.File.BaseName, $weekNumber

$dueReviews = @()
if (Test-Path -LiteralPath $reviewRoot -PathType Container) {
    foreach ($file in (Get-ChildItem -LiteralPath $reviewRoot -Filter *.md -File)) {
        $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        try {
            $fm = Get-FrontmatterText $text $file.FullName
            if ((Get-Scalar $fm "type") -ne "learning-review-item") { continue }
            if ((Get-Scalar $fm "completed").ToLowerInvariant() -eq "true") { continue }
            $due = ConvertTo-DateOrNull (Get-Scalar $fm "review_due")
            if ($due -and $due -le $targetDate) {
                $dueReviews += [PSCustomObject]@{ File = $file; Topic = (Get-Scalar $fm "topic"); Due = $due }
            }
        } catch {
            Write-Warning $_.Exception.Message
        }
    }
}
$sortedDueReviews = @($dueReviews | Sort-Object Due, @{ Expression = { $_.File.Name } })
$reviewCapacity = if ($isSundayReview) {
    [Math]::Max(0, [Math]::Min(3, [Math]::Floor(($CapacityMinutes * 0.25) / 10)))
} else {
    [Math]::Max(1, [Math]::Min(3, [Math]::Floor($CapacityMinutes / 30)))
}
$selectedReviews = @($sortedDueReviews | Select-Object -First $reviewCapacity)
$deferredReviews = @()
if ($sortedDueReviews.Count -gt $selectedReviews.Count) { $deferredReviews = @($sortedDueReviews | Select-Object -Skip $selectedReviews.Count) }
$selectedReviewList = if ($selectedReviews.Count -gt 0) {
    ($selectedReviews | ForEach-Object { "- [ ] [[../Reviews/{0}|{1}]]（到期 {2}；本次闭卷）" -f $_.File.BaseName, $_.Topic, $_.Due.ToString("yyyy-MM-dd") }) -join "`r`n"
} else {
    "- 今天没有到期回顾项。"
}
$deferredReviewList = if ($deferredReviews.Count -gt 0) {
    ($deferredReviews | ForEach-Object { "- [ ] [[../Reviews/{0}|{1}]]（容量顺延；仍保持 active）" -f $_.File.BaseName, $_.Topic }) -join "`r`n"
} else {
    "- 无。"
}
$reviewList = @"
### 本次进入闭卷考核（$($selectedReviews.Count)/$($sortedDueReviews.Count)）

$selectedReviewList

### 因容量顺延

$deferredReviewList
"@
$reviewPrompt = if ($selectedReviews.Count -gt 0) { ($selectedReviews.Topic -join "；") } else { "无到期回顾项" }
$deferredReviewPrompt = if ($deferredReviews.Count -gt 0) { ($deferredReviews.Topic -join "；") } else { "无" }

$p0AuditRows = @()
for ($i = 1; $i -le 4; $i++) {
    $p0Section = Get-SectionText $week.Text ("P0-" + $i)
    $p0AuditRows += [PSCustomObject]@{
        Id = "P0-$i"
        Task = Get-TaskSummary $p0Section
        Evidence = Get-EvidenceSummary $p0Section
    }
}
$p0AuditPage = ($p0AuditRows | ForEach-Object { "- **{0}**：{1}`r`n  - 验收证据：{2}" -f $_.Id, $_.Task, $_.Evidence }) -join "`r`n"
$p0AuditPrompt = ($p0AuditRows | ForEach-Object { "{0}｜任务：{1}｜证据要求：{2}" -f $_.Id, $_.Task, $_.Evidence }) -join "`r`n"

$researchContext = "当前没有可解析的 active project next_action；今天只做学习任务。"
if (Test-Path -LiteralPath $projectRoot -PathType Container) {
    $projects = @()
    foreach ($file in (Get-ChildItem -LiteralPath $projectRoot -Filter *.md -File)) {
        $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        try {
            $fm = Get-FrontmatterText $text $file.FullName
            if ((Get-Scalar $fm "type") -ne "project" -or (Get-Scalar $fm "status") -ne "active") { continue }
            $next = Get-Scalar $fm "next_action"
            if ([string]::IsNullOrWhiteSpace($next)) { continue }
            $review = ConvertTo-DateOrNull (Get-Scalar $fm "next_review")
            $projects += [PSCustomObject]@{ Name = $file.BaseName; Next = $next; Review = $review }
        } catch {
            Write-Warning $_.Exception.Message
        }
    }
    if ($projects.Count -gt 0) {
        $selectedProject = $projects | Sort-Object @{ Expression = { if ($_.Review) { $_.Review } else { [datetime]::MaxValue } } }, Name | Select-Object -First 1
        $researchContext = "{0}：{1}" -f $selectedProject.Name, $selectedProject.Next
    }
}

$guideMinutes = [Math]::Max(15, [Math]::Floor($CapacityMinutes * 0.15))
$dialogueMinutes = [Math]::Max(15, [Math]::Floor($CapacityMinutes * 0.40))
$practiceMinutes = [Math]::Max(10, [Math]::Floor($CapacityMinutes * 0.30))
$transferMinutes = [Math]::Max(5, $CapacityMinutes - $guideMinutes - $dialogueMinutes - $practiceMinutes)
$createdAt = (Get-Date).ToString("yyyy-MM-ddTHH:mm:sszzz")
$yamlTask = Escape-YamlDoubleQuoted $taskSummary
$yamlFocus = Escape-YamlDoubleQuoted $weekFocus
$sessionKind = if ($isSundayReview) { "week-closure" } else { "study" }
$closureTimingYaml = ""
if ($isSundayReview) {
    $closureTiming = if ($week.Start -and $targetDate -lt $week.Start) { "early" } elseif ($week.End -and $targetDate -gt $week.End) { "late" } elseif ($week.End -and $targetDate -lt $week.End) { "early" } else { "within-window" }
    $closureTimingYaml = "closure_timing: $closureTiming"
}

$learningFlow = @"
1. **闭卷预检（$guideMinutes 分钟）**：不看资料，写下你已经知道什么、最不确定什么。
2. **与 Chat 对话学习（$dialogueMinutes 分钟）**：让 Chat 逐步提问，不先给完整答案。
3. **独立练习（$practiceMinutes 分钟）**：完成一道新题、一个函数/测试，或一个方法判断；先独立作答。
4. **生信科研迁移（$transferMinutes 分钟）**：明确这个知识如何改变真实分析、统计单位、假设或结果解释。
"@
$sundayAuditSection = ""
$sundayFeedbackFields = ""
$coachProtocol = @"
1. 先用 2–3 个闭卷诊断问题检查我的真实起点；一次只问一小组，等我回答。
2. 数学/统计必须让我解释符号、推导关键一步并做至少一道新题；必要时再用 Python 模拟核对。
3. Python 必须让我先独立写函数或测试，再进行 code review；不要直接代写完整答案。
4. 生信方法必须追问输入、输出、统计单位、biological replicate、模型假设、混杂、伪重复、数据泄漏和常见失败模式。
5. 至少安排一次迁移题：把今天的知识用于当前真实科研问题，但不能把练习升级成未经证据支持的科学结论。
6. 我回答错误时，先指出错误类型和最小提示，再让我重答。
7. 结束前做 exit ticket：一个概念解释、一道新题/代码题、一个生信科研判断题。
8. 最后输出“今日学习总结草稿”，必须包含：学到什么、仍然模糊什么、典型错误、独立完成程度、科研迁移、建议以后回顾的知识点及理由。你只能提出复习建议，是否进入回顾队列由我决定。
"@
if ($isSundayReview) {
    $taskSummary = "完成四个 P0 的逐项闭卷验收、证据审计和用户周结算；不由 AI 自动判定掌握"
    $sundayReviewMinutes = [Math]::Floor($CapacityMinutes * 0.25)
    $sundayP0Minutes = [Math]::Floor($CapacityMinutes * 0.50)
    $sundayResearchMinutes = [Math]::Floor($CapacityMinutes * 0.15)
    $sundayClosureMinutes = $CapacityMinutes - $sundayReviewMinutes - $sundayP0Minutes - $sundayResearchMinutes
    $learningFlow = @"
1. **闭卷回顾（$sundayReviewMinutes 分钟）**：只考核“本次进入闭卷考核”的到期项；每项先检索，再做一个新情境迁移。
2. **四个 P0 逐项验收（$sundayP0Minutes 分钟）**：按周卡任务与证据要求逐项考试；缺证据不能判 pass。
3. **独立科研判断（$sundayResearchMinutes 分钟）**：完成一题代码/方法边界题，并说明统计单位、假设与失败模式。
4. **结算草稿（$sundayClosureMinutes 分钟）**：Chat 只给逐项建议；由你填写 P0 结果、证据/原因以及本周和下周决定。
"@
    $sundayAuditSection = @"
## 四个 P0 的本次验收合同

$p0AuditPage

> 容量不足时可以把 P0 标为 `rollover` 或 `repeat`，但不得静默判定通过，也不得把顺延的到期回顾标记为完成。
"@
    $sundayFeedbackFields = @"

### 可机器读取的周结算输入

> 这些是你的决定，不是 Chat 的自动评分。`pass` 填证据；`rollover` / `repeat` 填原因。

p0_1_result:: pending
p0_1_evidence::
p0_1_reason::
p0_2_result:: pending
p0_2_evidence::
p0_2_reason::
p0_3_result:: pending
p0_3_evidence::
p0_3_reason::
p0_4_result:: pending
p0_4_evidence::
p0_4_reason::
week_closure_decision:: pending
next_week_request:: pending

允许值：P0 结果为 `pass / rollover / repeat`；周结算为 `approve / defer / repeat / blocked`；下一周为 `create / hold`。
"@
    $coachProtocol = @"
1. 先考核本次选中的到期回顾；每项必须先让我闭卷检索，再给一个与原题不同的新情境。未选中的项目只是容量顺延，不得判完成。
2. 严格按下面四个 P0 合同逐项验收；一次只进行一个 P0，先让我作答，再给最小提示和一次重答机会：
$p0AuditPrompt
3. `pass` 必须能指出具体证据；缺少文件、笔记、测试或决定记录时，只能建议 `rollover` / `repeat`。
4. 数学必须包含符号解释、关键推导和新题；Python 必须先独立写函数/测试；生信方法必须检查统计单位、biological replicate、模型假设、混杂、伪重复和数据泄漏。
5. 不得根据聊天流畅度、学习时长或自我感觉替我判定掌握；也不得替我填写最终字段。
6. 最后只输出“周结算建议草稿”：逐项建议 result、证据缺口或原因、本周真正掌握、仍依赖 AI、建议回顾项。由我决定是否 approve 和 create 下一周。
"@
}

$content = @"
---
type: learning-day
session_id: $sessionId
session_ordinal: $sessionOrdinal
session_kind: $sessionKind
status: active
review_state: ai-draft
date: $dateText
week_number: $weekNumber
week_ref: "[[../Weeks/$($week.File.BaseName)]]"
lane: $Lane
p0_slot: $P0Slot
schedule_mode: flexible-pull
$closureTimingYaml
capacity_min: $CapacityMinutes
guide_state: generated
feedback_processed: false
created: $dateText
updated: $dateText
tags:
  - learning-day
  - daily-guide
---

# $dateText｜S$('{0:00}' -f $sessionOrdinal) 学习会话：$($meta.Label)

> 今日目标：$($meta.Goal)
>
> 今日任务：$taskSummary
>
> 本会话由系统按需生成；忙日可以不拉取，同日完成反馈后可以继续拉取下一会话。本周学习真值仍在 $weekLink。

## 今日上下文

- 本周焦点：$weekFocus
- 本周下一步：$weekNextAction
- 今日容量：$CapacityMinutes 分钟
- 科研迁移上下文：$researchContext

## 今日学习流程

$learningFlow

$sundayAuditSection

## 今日到期回顾

$reviewList

## 复制给 Chat 的今日学习指南

<!-- CHAT_PROMPT_START -->
~~~text
你是我的数理、生物信息学和科研能力教练。请围绕今天的唯一学习任务与我互动学习，不要一开始就给完整答案。

【日期】$dateText
【本周】W$weekNumber
【今日泳道】$($meta.Label)
【今日任务】$taskSummary
【本周焦点】$weekFocus
【科研迁移上下文】$researchContext
【今天到期回顾】$reviewPrompt
【因容量顺延】$deferredReviewPrompt
【时间预算】$CapacityMinutes 分钟

请严格执行：
$coachProtocol
~~~
<!-- CHAT_PROMPT_END -->

## 今日反馈

> 学习结束后，把 Chat 的总结和你自己的判断写在这里。四项分数均为 0–4：
> 0 完全不会；1 只能跟随；2 有提示能做；3 能独立完成；4 能解释、迁移并发现错误。
>
> 系统可以给出复习建议，但只有你填写 **review_decision:: schedule** 才会建立后续回顾卡。

### Chat 总结与我的修正

- 今天真正学会了：
- 仍然模糊：
- 典型错误 / 误解：
- 我独立完成的题目、代码或解释：
- 与生信科研的迁移：
- 证据文件 / 笔记：

### 可机器读取的今日反馈

feedback_state:: pending
concept_score:: pending
problem_solving_score:: pending
research_transfer_score:: pending
independence_score:: pending
review_decision:: pending
review_after_days:: 3
review_topics::
review_reason::
abandon_reason::

$sundayFeedbackFields

允许值：

- feedback_state：pending / complete
- review_decision：schedule / no-review / defer
- abandon_reason：仅当你明确把本会话 frontmatter 设为 `status: abandoned` 时必填
- 多个 review_topics 用竖线分隔，例如：条件概率 | 伪重复 | FDR

## 日终一句话

- 今天最重要的进步：
- 明天开始时的第一个动作：
"@

if (Test-Path -LiteralPath $outputPath -PathType Leaf) {
    Write-Output "RESULT=EXISTS"
    Write-Output "DAILY_PATH=$outputPath"
} elseif ($Apply) {
    if (-not (Test-Path -LiteralPath $dailyRoot -PathType Container)) { New-Item -ItemType Directory -Path $dailyRoot -Force | Out-Null }
    [System.IO.File]::WriteAllText($outputPath, $content, [System.Text.UTF8Encoding]::new($true))
    Write-Output "RESULT=CREATED"
    Write-Output "DAILY_PATH=$outputPath"
} else {
    Write-Output "RESULT=DRY_RUN"
    Write-Output "DAILY_PATH=$outputPath"
    Write-Output $content
}

Open-ObsidianFile $outputPath
