# Work Package State Machine（统一枚举与迁移表）

> 本文件是 `research_os/schemas/work_package.schema.json` 的可读说明，是工程 lane 状态机的唯一定义来源。图、脚本、测试和 HANDOFF 必须引用同一份枚举，不得新增别名（如 `planning`）。

## 1. 状态枚举

```text
主流程:
proposed      提案已生成，等待用户批准
approved      用户已在 Decision 选择批准
planned       输入与设计冻结指针可解析，计划已定
dry_run       只读演练完成（或正在做 dry-run 记录）
verified      dry-run 输出核验通过
applied       应用完成（仅 scope+actions 白名单内）
handed_off    HANDOFF/SYSTEM_STATE 已更新，验收通过
pm_review     等待 PM 审查（仅声明 PM gate 的包）
closed        关闭（证据已落盘）

异常/等待:
blocked          外部阻塞（如 H5AD gate）；必填 blocked_reason
failed           执行失败（不等于 blocked）
cancelled        用户主动取消
superseded       被新工作包替代
needs_user_input 等待用户输入（不等于 blocked）
stale            超过 lease/审查期未更新
retry_pending    失败后等待重试授权
rejected         用户在 proposed 阶段驳回
```

## 2. 迁移表

| 迁移 | 允许条件 |
| --- | --- |
| `proposed → approved` | 用户在 Decision 选择批准；`authorization[]` 记录事实 |
| `approved → planned` | 输入存在；设计冻结指针可解析；gate_check PASS |
| `planned → dry_run` | 动作全部在 scope+actions 白名单内 |
| `dry_run → verified` | dry-run 输出核验通过（人审或登记脚本） |
| `verified → applied` | gate_check PASS；Amber 需 Decision 显式包含动作；Red 需会话内再次确认 |
| `applied → handed_off` | 验收标准全部 PASS；HANDOFF/SYSTEM_STATE 已更新；Git commit 存在 |
| `handed_off → pm_review` | 包声明 PM gate 或涉及科学 claim/waiver |
| `handed_off → closed` | 无 PM gate；证据已落盘 |
| `failed → retry_pending` | 用户授权重试 |
| `retry_pending → approved` | 用户明确重新批准，`attempt+1` |
| 任意 → `blocked` | 新外部阻塞；`blocked_reason` 必填 |
| 任意 → `needs_user_input` | 等待用户输入；与 blocked 语义不同，不得混用 |
| 任意 → `cancelled/superseded/stale` | 由用户或新工作包显式标记 |

## 3. 规则

1. `queue/<package_id>.json` 是工作包工程状态的唯一权威；它可以落后于 HANDOFF，但冲突时执行方必须转 `needs_user_input`，禁止静默覆盖。
2. `history[]` 只追加，不覆盖；每次迁移必须记录 `at/from/to/by/reason`。
3. L1.2 启用 queue 写入前，任何脚本不得写生产 `queue/`。
4. 测试断言：`failed → retry_pending → approved` 合法；`planning` 不是合法状态。
