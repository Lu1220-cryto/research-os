---
type: system
status: active
review_state: pending-review
created: 2026-08-19
updated: 2026-08-23
tags:
  - learning
  - automation
  - daily-loop
---

# 学习日循环与周结算自动化

这套脚本把唯一开放的学习周卡当作四个 P0 的任务池，在你有空时才拉取学习会话：

```text
唯一开放 learning-week（4-P0 池）
  → 按需学习会话（可跨天续办、同日顺序多个）
  → 与 Chat 诊断/练习/迁移
  → 你填写今日反馈
  → 系统给出复习建议
  → 你决定 schedule / no-review / defer
  → 已批准主题进入 Reviews
  → 到期主题进入后续按需会话
  → 任意日期显式拉取周结算会话并逐项验收四个 P0
  → 你批准周结算与下一周决定
  → 周卡写回并派生下一周
```

## 最简单的用法

1. 有空时双击 `拉取下一个学习会话.cmd`（旧入口 `打开今日学习指南.cmd` 仍可用）；
2. 在 Obsidian `00 Today` 中复制今日 Chat 学习指南；
3. 学完后把 Chat 总结和自己的判断写进“今日反馈”；
4. 把四项分数改为 `0–4`，并把 `feedback_state:: complete`；
5. 由你填写 `review_decision:: schedule`、`no-review` 或 `defer`；
6. 双击 `提交今日反馈并安排回顾.cmd`。只有 `schedule` 会创建回顾卡；完成后当天可以再次拉取下一 P0。

忙碌日不运行任何命令即可。没有 Daily 文件就是合法的 `Rest / Standby`，不是缺失或失败。已经拉取但未完成的会话会保留原文件，第二天默认入口会先打开它，不会静默新建重复会话。

显式选择泳道时，可在 PowerShell 或 `cmd` 中传入：

```powershell
& "C:\ResearchVault\00_Learning\Automation\打开今日学习指南.cmd" PythonEngineering
```

允许值包括 `MathStatistics`、`PythonEngineering`、`BioinformaticsMethod`、`ResearchTransfer`。显式选择只决定本次拉取哪个 P0，不会自动判定 P0 已掌握。

多个复习主题使用 `|` 分隔：

```text
review_topics:: 条件概率 | 伪重复 | FDR
```

## 任意日期周结算与下一任务池

只有你显式双击 `拉取周结算会话.cmd` 才会生成专用 `ClosedBookReview` 会话；星期日或 `week_end` 不会自动触发。它会：

- 读取周卡四个 P0 的任务与验收证据；
- 把容量内的到期回顾放进闭卷考核，其余明确标记为“容量顺延”，不会静默消失；
- 要求 Chat 只提供逐项建议，不替你填写掌握结论。

完成闭卷学习与本会话反馈后，在周结算会话中人工填写：

```text
p0_1_result:: pass / rollover / repeat
p0_1_evidence:: pass 时填写具体文件、笔记、测试或 Decision
p0_1_reason:: rollover / repeat 时填写原因
...其余 P0 同理...
week_closure_decision:: approve / defer / repeat / blocked
next_week_request:: create / hold
```

先运行 `提交今日反馈并安排回顾.cmd`，确保结算会话反馈已经处理；同一任务池的其他已拉取会话也必须已处理，或由你明确标为 `status: abandoned` 并写明原因。`review_decision=defer` 会阻断结算。随后再双击：

1. `完成本周结算.cmd`：校验四项结果并写回当前任务池；
2. `生成下周学习周卡.cmd`：仅在上一池已完成用户批准的结算、且 `next_week_decision=create` 时，从 12 周总纲派生下一池。

可以在建议窗口结束前提前结算，也可以在窗口结束后延后结算。日期只记录 `early / within-window / late` 审计语义，不决定是否允许结算；新任务池一经生成就是唯一开放池，可以立即拉取。

`approve` 的含义是“批准这次周结算”，不等于四项全通过。未通过项会占用下一周对应泳道，下一周始终只有四个 P0，不会膨胀成第五项。两个 PowerShell 脚本默认都是预览模式，只有上述 `.cmd` 明确传入 `-Apply` 才写文件。

`pass` 的机械门当前只要求填写非空 evidence 引用/说明；脚本不会用自由文本假装完成证据内容审查。文件是否存在、答案/代码是否真的达到验收标准，仍由你在闭卷表现和人工审阅中判断。

同一 P0 连续两个任务池 rollover 时，系统会提高 `count` 并输出重新缩小任务的警告，但不会擅自改题或阻断后续任务池推进。

## 每日提醒

双击 `安装每日学习提醒.cmd` 后建立两个当前用户计划任务：

- 08:30 `Obsidian Learning Daily Guide`：静默记录 `ON_DEMAND_IDLE`，不创建文件、不弹催学通知；
- 20:30 `Obsidian Learning Daily Feedback`：无会话时静默返回 `REST_DAY`；只有已经拉取但未收尾的会话才汇总提醒，已明确 `schedule/no-review` 的会话可安全逐个处理。

任务只处理 `C:\ResearchVault\00_Learning`，不修改科研 Current State、Decision、分析结果或 NAS。

查看任务：

```powershell
Get-ScheduledTask -TaskPath "\Obsidian\" | Where-Object TaskName -like "Obsidian Learning Daily*"
```

卸载：

```powershell
Unregister-ScheduledTask -TaskPath "\Obsidian\" -TaskName "Obsidian Learning Daily Guide" -Confirm:$false
Unregister-ScheduledTask -TaskPath "\Obsidian\" -TaskName "Obsidian Learning Daily Feedback" -Confirm:$false
```

## 设计边界

- 系统只提供复习建议，最终决定属于用户；
- `schedule` 是明确授权，晚间任务可以据此建立回顾卡；
- `defer` 不创建卡，也不假装已经决定；
- 学习会话是派生行动页，不是第二张 learning-week；
- `week_start / week_end / due` 是建议窗口；唯一开放池由 `completed: false` 与 `closure_state: open` 决定；
- 同一时刻默认只保留一个未收尾会话；显式选择其他泳道可以新开，但周结算前必须逐个收尾或明确 abandoned；
- 每个新会话有独立 `session_id`；其 Review ID 继承 session ID，同日多个会话不会互相吞掉回顾主题；
- 回顾卡只存需要重新检索的高价值知识点，不把所有笔记强行卡片化。
- `Process-LearningFeedback.ps1` 只写 Daily / Reviews，不写 Weeks；
- `Close-LearningWeek.ps1` 只执行用户批准的周结算；它受控写入 Week frontmatter/结算块，并在显式 closure session 写一个 managed audit 回链，不写 Reviews、科研对象或 NAS；
- `New-LearningWeek.ps1` 只从周期总纲和上一周 rollover 派生下一周，不覆盖既有周卡。
