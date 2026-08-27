---
type: system
status: active
review_state: pending-review
created: 2026-08-27
updated: 2026-08-27
work_package: WP-CODEX-AGY-BRIDGE-01
---

# Codex-agy 协作桥 v0.1

## 目标

Codex 负责架构、AI 协作、上下文选择、结果验收、记忆与 HANDOFF；agy 承担独立评审、灵感发散，以及用户已授权且隔离良好的小型重复实现。

```text
用户目标与授权 -> Codex 最小任务包 -> agy 结构化结果
-> Codex 核验来源、文件、diff 与测试 -> 必要时一次定向追问
-> Codex 综合，并由单一维护者写正式状态
```

## 模式与默认权限

| 模式 | 用途 | agy 权限 | 完成证据 |
| --- | --- | --- | --- |
| `review` | 方法、架构、科研论证独立审查 | 隔离目录、plan、sandbox | 可核查 findings/evidence/limitations |
| `inspire` | idea 发散、替代方案、风险和最小验证 | 隔离目录、plan、sandbox | 候选 idea + 假设 + 淘汰/验证标准 |
| `bounded-work` | 简单、重复、可隔离的代码或文本任务 | 用户已授权；隔离 writable workspace；sandbox | diff/产物 + Codex 独立测试 |

`review` 与 `inspire` 只接收 curated context bundle。`bounded-work` 还必须显式传入 `-AllowImplementation`，且路径包含 `.codex-agy-workspaces` 或 `tests\tmp\codex-agy`；普通项目根和 canonical Obsidian 路径会被拒绝。

## 状态与证据

receipt 状态为：`DRY_RUN`、`COMPLETED`、`PARTIAL`、`WORKER_BLOCKED`、`AUTH_CONTEXT_UNAVAILABLE`、`AUTH_REQUIRED`、`PERMISSION_BLOCKED`、`TIMEOUT`、`INVALID_RESULT`、`AGY_FAILED`。只有 `COMPLETED` 且经过 Codex 验证的内容可以进入综合结论；进程退出码为 0 也不能覆盖权限拒绝或 schema 失败。

认证状态属于具体调用上下文。`AUTH_CONTEXT_UNAVAILABLE` 表示 Codex 沙箱无法读取用户已有的 Antigravity 凭据目录，不表示设备或正常 CLI 已退出登录；此时应先检查最近一次真实用户上下文 receipt，或只读运行 `agy models`，不能直接要求用户重新 OAuth。任何流程都不得索取密码、Token 或授权码。

agy 可能附加 `toolAction/toolSummary` 作为界面显示元数据；桥允许这两个可选字符串，但它们不算 evidence 或 verification。其他未知字段一律判为无效结果。

运行原始件默认进入用户临时目录，不进入 Git：task/context、stdout、stderr、worker result 和 receipt。receipt 保存准确 conversation ID，续接必须显式使用该 ID，不用 `--continue`。

## 权威边界

- agy 不写 Project Home、Current State、Decision、finding、学习 mastery、周结算或 Research OS HANDOFF/SYSTEM_STATE。
- 多模型一致不是科学验证；世界知识或文献说法仍需 Codex 回到原始来源核实。
- agy 不能扩大范围、再委派、跳过权限、处理凭据、对外发布或执行破坏性动作。
- Codex 对结果负责审查，不把 worker 自报测试当作已验证事实。
- L1.2 生产 queue 仍未授权；本桥不扫描 Inbox、不后台抢任务。

截至 2026-08-27，本机真实 Windows 用户上下文的 `agy models` 返回可用模型列表，且两次桥接调用已经 `COMPLETED`，因此当前状态为 `AGY_LOGGED_IN_VERIFIED`。只有后续真实用户上下文明确返回登录错误时，才需要用户自行通过 Antigravity 官方 OAuth 流程恢复登录；桥接脚本不代办，也不接收任何凭据。
