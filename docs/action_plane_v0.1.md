---
type: system
status: active
review_state: pending-review
created: 2026-08-19
updated: 2026-08-23
work_package: WP-LEARNING-FLEX-01
---

# Action Plane v0.3｜科研日入口与弹性学习会话

## 目标

把系统从“能看到状态”推进到“每天能开始、收尾并安排复习”，同时保持科学状态、学习周目标和工程执行状态各自唯一。

```text
Project Current State + 唯一开放 learning-week + due reviews
  → 00 Today 动态投影
  → 用户按需拉取 learning session
  → Chat 诊断 / 练习 / 迁移
  → 用户填写反馈
  → 系统生成复习建议
  → 用户决定 schedule / no-review / defer
  → 后续 learning-review-item
```

## 状态所有权

| 对象 | 回答的问题 | 权威范围 |
| --- | --- | --- |
| Project Current State | 科研项目现在到哪、方向性下一步是什么 | 科学项目状态 |
| learning-week | 当前四个 P0 任务池及最终结算结果是什么 | 学习池真值；日期只是建议窗口 |
| learning-day | 一次实际学习 session 做了什么、表现和回顾决定是什么 | 会话反馈；可跨天、同日多个 |
| learning-review-item | 哪个已批准知识点何时闭卷回顾 | 回顾排期 |
| `00 Today` | 今天需要注意和选择什么 | 只读派生视图 |
| Research OS work package | Agent 工程执行进行到哪 | 工程执行状态 |

任何一方不得反向把派生状态写成科学事实。

## 按需学习会话协议

每个已拉取会话必须包括：

1. 闭卷预检；
2. 与 Chat 的苏格拉底式对话；
3. 用户先完成的新题、代码或方法判断；
4. 单细胞/空间组学/统计推断的真实迁移；
5. exit ticket；
6. Chat 总结草稿与用户修正；
7. 四项 0–4 分反馈；
8. 用户回顾决定。

四项评分：

- `concept_score`：能否脱离资料解释概念和符号；
- `problem_solving_score`：能否完成新题、代码或推导；
- `research_transfer_score`：能否迁移到生信科研并说明边界；
- `independence_score`：是否在 AI 给答案前独立作答并发现错误。

推荐规则：任一项 `≤2` 时输出 `REVIEW_RECOMMENDED`；四项均 `≥3` 时输出 `REVIEW_OPTIONAL`。推荐不是授权，不能自动覆盖用户决定。

## 用户决定与回顾状态机

```text
feedback pending
  → feedback complete
  → defer                  # 尚未决定，不创建回顾
  → no-review              # 用户决定结束
  → schedule               # 创建一个或多个回顾项

review-item active
  → 闭卷回顾 + 新情境迁移
  → no-review              # 本轮关闭
  → schedule               # 创建下一轮，旧轮次保留为 done
```

## 弹性任务池与周结算扩展（v0.3）

`learning-week` 是唯一开放的四 P0 任务池。`week_start / week_end / due` 只保存建议窗口，不再决定用户今天能否学习；窗口前、窗口内和窗口后都能拉取。默认 `NextUnfinished` 先恢复未收尾会话，再优先推荐尚无 processed session 的 rollover 槽位；它只能判断“是否已尝试”，不能判断掌握。

新会话使用稳定 `session_id / session_ordinal / session_kind / p0_slot`。同一天可以顺序完成多个 session；同一时刻默认只保留一个未收尾 session。显式选择其他 Lane 可以并行开启，但周结算前必须逐个处理反馈，或由用户明确设置 `status: abandoned` 并填写 `abandon_reason`。旧 `YYYY-MM-DD_学习指南.md` 继续兼容，不批量迁移。

`ClosedBookReview` 只由用户显式拉取，不再由星期日或 `week_end` 自动触发。它读取四个 P0 的任务与验收证据，按容量选择到期回顾，其余保留为 active 并显式标记“容量顺延”。Chat 只给逐项建议，不能替用户填写掌握度或周结算决定。

三个写入职责必须分离：

```text
Process-LearningFeedback
  → 只处理 Daily / Review 反馈和用户批准的回顾排期

Close-LearningWeek
  → 读取已处理的显式 closure session 和四个用户确认的 P0 结果
  → pass 必须有非空 evidence 引用/说明；rollover / repeat 必须有原因
  → 写回 completed / closure_state / p0_done / rollover / next_week_decision
  → 在来源 closure session 写入 managed audit 回链；不写 Reviews / 科研对象 / NAS

New-LearningWeek
  → 只在上一周 completed=true、closure_state=user-approved、next_week_decision=create 时运行
  → 从 12 周总纲读取下一周四泳道
  → rollover 占对应槽位，总 P0 恒为 4
```

状态不变量：

- `completed: true` 只表示用户批准的任务池结算已经执行，不表示 4/4 全部掌握；
- `p0_done` 由四个显式 `result=pass` 计算，不能由总分或学习时长推断；
- `week_closure_decision` / `next_week_request` 是用户输入，`closure_state` / `completed` / `p0_done` / `rollover` 是脚本写回结果；
- `approve` 可以批准带 rollover 的结算；`p0_done < 3` 不阻断下一任务池，但 rollover 会占用新池槽位；
- evidence 当前是“非空引用/说明门”，目标存在性和内容质量仍由用户审阅，不能把测试描述成证据真实性验证；
- `review_decision=defer` 表示日反馈尚未处理完成并阻断周结算；只有 `schedule` 或 `no-review` 被处理后才可能继续；
- closure session 的时间预算按 `CapacityMinutes` 分成回顾/P0/科研判断/结算四部分；`closure_timing=early/within-window/late` 只作审计；
- 同一开放池若有未处理普通 session，则结算阻断；abandoned 没有用户原因同样阻断；
- Review ID 继承 session ID，因此同日多个会话不会静默覆盖回顾主题；
- 两个周脚本默认 dry-run，不覆盖已存在的周卡。

## 自动化

- 08:30：静默返回 `ON_DEMAND_IDLE`；不生成 session、不弹催学通知；
- 20:30：无会话返回 `REST_DAY` 且静默；只有存在未收尾 session 时汇总提醒；明确 `schedule/no-review` 的多个会话可逐个处理；
- 每周一 09:00：只汇报唯一开放任务池；建议窗口过期显示“弹性延续”，不报错；
- 每次运行写本地日志和最近状态；无网络、无凭据、无 NAS 写入。

## v0.1 验收

- PowerShell 5.1 语法解析通过；
- fixture 覆盖生成、幂等、反馈建议、用户决定、回顾排期和再次关闭；
- Today 页面从当前权威源动态读取；
- 真实当天指南生成且人工可读；
- 计划任务已安装，至少晨间任务实际返回 `LastTaskResult=0`；
- portfolio 状态面板保持 26/26 PASS；
- 日循环回归 14/14、周结算回归 20/20、弹性调度回归 21/21；覆盖窗口前后拉取、同日多 session、跨天续办、Review ID 隔离、开放池冲突、显式 closure、closure 幂等、abandoned 原因和 legacy 兼容；
- 不修改科研 Current State、Decision、analysis-run、finding 或 NAS。

## 升级条件

完成至少 10 个真实学习 session，并跨至少 2 个任务池后，只有满足以下事实才考虑 Action ledger、Calendar 或 GUI：

- 早晨选择仍持续超过 2 分钟；
- 手工复制/启动明显成为瓶颈；
- 今日 Top 1 完成或明确重排率达到 80% 左右；
- 日循环维护时间低于 10 分钟；
- 至少产生 2 个真实科研 artifact；
- 学习周至少 3/4 P0 通过闭卷和证据验收。
