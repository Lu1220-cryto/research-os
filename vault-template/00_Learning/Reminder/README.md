---
type: system
status: active
review_state: ai-draft
created: 2026-08-17
updated: 2026-08-23
tags:
  - learning
  - reminder
  - scheduled-task
---

# 学习周提醒脚本说明

## 行为

每周一 09:00，Windows 计划任务 `\Obsidian\Obsidian Learning Weekly Reminder` 运行 `check_learning_week.ps1`：

- 扫描 `00_Learning/Weeks/*.md` 中 `type: learning-week` 的周卡；
- 查找唯一 `completed: false` 的开放学习池，不再按日期猜测当前周；
- `due` 已过只显示“建议窗口已过，可继续”，不产生红色欠债或补打卡要求；
- 若检测到多个开放池，才提示状态冲突；
- 只通知，不修改周卡；运行日志写入同目录 `reminder_runs.log`。

## 安装

最简单：在文件管理器里双击 `install_weekly_reminder.cmd`。

或者在 Windows PowerShell 中执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ResearchVault\00_Learning\Reminder\install_weekly_reminder.ps1"
```

## 测试（会真的弹一条通知）

双击 `test_weekly_reminder.cmd`，或执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ResearchVault\00_Learning\Reminder\check_learning_week.ps1"
```

## 查看 / 卸载

```powershell
schtasks /Query /TN "\Obsidian\Obsidian Learning Weekly Reminder"
schtasks /Delete /TN "\Obsidian\Obsidian Learning Weekly Reminder" /F
```

## 边界

- 系统通知依赖当前用户已登录 Windows；关机/未登录时不会补发。
- 如果 vault 路径迁移，先卸载旧任务，再在新路径重新安装。
- Obsidian 内的 [[../../00 Learning Dashboard|00 Learning Dashboard]] 同样把建议窗口过期显示为中性的“弹性延续”；学习是否掌握仍只由你的闭卷表现和周结算决定。
