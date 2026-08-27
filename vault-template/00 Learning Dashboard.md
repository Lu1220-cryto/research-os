---
type: index
status: active
review_state: pending-review
created: 2026-08-17
updated: 2026-08-23
cssclasses:
  - project-dashboard
tags:
  - dashboard
  - learning
  - ai4s
---

# 🎓 学习主控台

> 与科研项目主控台平行的学习卡片墙。数据只来自 `00_Learning/Weeks` 中 `type: learning-week` 的周卡；12 周示例路线在 [[00_Learning/Cycle_12W|12 周周期总纲]]。
>
> **总原则：每个学习池最多 4 个 P0；按精力拉取、不按星期派课；忙碌日无需补打卡，同一时刻只保留一个未收尾会话；上轮未通过项先占下一池对应槽位，绝不增加第 5 个 P0。**

```dataviewjs
const NOW = Date.now();
const DAY = 86400000;
const TODAY = new Date();
TODAY.setHours(0, 0, 0, 0);
const TODAY_TS = TODAY.getTime();

const STATUS_META = {
  active:   { label: "当前池", icon: "🚀", cls: "pd-st-active" },
  extended: { label: "弹性延续", icon: "↪️", cls: "pd-st-inbox" },
  done:     { label: "已完成", icon: "✅", cls: "pd-st-done" },
  planned:  { label: "未开始", icon: "📥", cls: "pd-st-inbox" },
  other:    { label: "状态待规范", icon: "⚠️", cls: "pd-st-invalid" }
};

const BASE_CSS = `
:where(.ld-root){--ld-gap:14px;--ld-radius:12px}
:where(.ld-summary){display:flex;flex-wrap:wrap;gap:10px;margin:6px 0 16px}
:where(.ld-summary-item){background:var(--background-secondary);border:1px solid var(--background-modifier-border);border-radius:10px;padding:8px 12px;font-size:.82em;color:var(--text-muted);min-width:96px}
:where(.ld-summary-item b){display:block;margin-top:2px;font-size:1.3em;color:var(--text-normal)}
:where(.ld-summary-item.is-warn){border-color:rgba(230,126,34,.55)}
:where(.ld-summary-item.is-warn b){color:#e67e22}
:where(.ld-alert){background:rgba(230,126,34,.09);border:1px solid rgba(230,126,34,.45);border-radius:10px;padding:10px 14px;margin:0 0 16px;color:var(--text-normal);font-size:.9em}
:where(.ld-filter-bar){display:flex;flex-wrap:wrap;gap:8px;margin:0 0 18px}
:where(.ld-filter-btn){background:var(--background-secondary);border:1px solid var(--background-modifier-border);color:var(--text-muted);border-radius:999px;padding:4px 12px;font-size:.85em;cursor:pointer}
:where(.ld-filter-btn:hover){color:var(--text-normal);border-color:var(--interactive-accent)}
:where(.ld-filter-btn.is-active){background:var(--interactive-accent);color:var(--text-on-accent);border-color:var(--interactive-accent)}
:where(.ld-section){margin-bottom:22px}
:where(.ld-section-title){font-weight:700;margin-bottom:8px;font-size:1.02em;color:var(--text-normal)}
:where(.ld-grid){display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:var(--ld-gap);align-items:stretch}
:where(.ld-card){display:flex;flex-direction:column;gap:8px;background:var(--background-secondary);border:1px solid var(--background-modifier-border);border-radius:var(--ld-radius);padding:14px;cursor:pointer;box-sizing:border-box;min-width:0}
:where(.ld-card:hover){border-color:var(--interactive-accent)}
:where(.ld-card-head){display:flex;flex-wrap:wrap;gap:6px}
:where(.ld-badge){font-size:.74em;font-weight:600;padding:2px 8px;border-radius:999px;border:1px solid transparent}
:where(.ld-badge-cycle){background:color-mix(in srgb,var(--interactive-accent) 15%,transparent);color:var(--interactive-accent)}
:where(.ld-badge-overdue){background:rgba(231,76,60,.16);color:#e74c3c}
:where(.ld-card-title){font-size:1.08em;font-weight:700;color:var(--text-normal);line-height:1.25}
:where(.ld-row){font-size:.88em;line-height:1.4}
:where(.ld-label){display:block;font-size:.72em;font-weight:600;text-transform:uppercase;letter-spacing:.05em;color:var(--text-muted);margin-bottom:2px}
:where(.ld-focus){color:var(--text-muted);display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
:where(.ld-next){border-left:3px solid var(--interactive-accent);background:var(--background-primary);border-radius:6px;padding:7px 10px}
:where(.ld-next-text){color:var(--text-normal);font-weight:600;display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
:where(.ld-progress){display:flex;align-items:center;gap:8px}
:where(.ld-progress-track){flex:1;height:6px;background:var(--background-modifier-border);border-radius:999px;overflow:hidden}
:where(.ld-progress-fill){height:100%;background:var(--interactive-accent);border-radius:999px}
:where(.ld-progress-num){min-width:34px;text-align:right;font-size:.78em;color:var(--text-muted)}
:where(.ld-meta){display:flex;flex-wrap:wrap;gap:8px 12px;margin-top:auto;padding-top:8px;border-top:1px solid var(--background-modifier-border);font-size:.78em;color:var(--text-muted)}
:where(.ld-copy){margin-top:6px;background:transparent;border:1px solid var(--interactive-accent);color:var(--interactive-accent);border-radius:8px;padding:6px 10px;font-size:.82em;cursor:pointer}
:where(.ld-copy:hover){background:var(--interactive-accent);color:var(--text-on-accent)}
:where(.ld-copy.is-copied){background:rgba(46,204,113,.14);border-color:#2ecc71;color:#2ecc71}
:where(.ld-empty){padding:22px;border:1px dashed var(--background-modifier-border);border-radius:var(--ld-radius);color:var(--text-muted);font-size:.9em}
@media (max-width:600px){:where(.ld-grid){grid-template-columns:1fr}}
`;

function esc(s) {
  return String(s ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#039;");
}

function tsOf(v) {
  if (v === null || v === undefined) return null;
  if (typeof v === "object") {
    if (typeof v.ts === "number") return v.ts;
    const vv = v.valueOf();
    if (typeof vv === "number" && !Number.isNaN(vv)) return vv;
  }
  const t = Date.parse(String(v));
  return Number.isNaN(t) ? null : t;
}

function fmtDate(v) {
  const ts = tsOf(v);
  if (!ts) return "—";
  const d = new Date(ts);
  const pad = n => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

function numOf(p, key, fallback) {
  const n = Number(p[key]);
  return Number.isFinite(n) ? n : fallback;
}

function isDone(p) {
  if (typeof p.completed === "boolean") return p.completed;
  return String(p.completed).toLowerCase() === "true";
}

function dayDiff(ts) {
  return Math.round((ts - TODAY_TS) / DAY);
}

function weekStatus(p) {
  if (isDone(p)) return "done";
  const start = tsOf(p.week_start);
  const due = tsOf(p.due);
  const declared = String(p.status || "").toLowerCase();
  if (declared === "active") return due && due < TODAY_TS ? "extended" : "active";
  if (declared === "planned" && start && start > NOW) return "planned";
  if (due && due < TODAY_TS) return "extended";
  return "active";
}

function statusMeta(p) {
  const key = weekStatus(p);
  return STATUS_META[key] || STATUS_META.other;
}

function progressOf(p) {
  const total = numOf(p, "p0_total", 4);
  const done = numOf(p, "p0_done", 0);
  const pct = total > 0 ? Math.round((done / total) * 100) : 0;
  return { done, total, pct };
}

function cardHtml(p) {
  const st = statusMeta(p);
  const pr = progressOf(p);
  const due = tsOf(p.due);
  const left = due ? dayDiff(due) : null;
  const dueText = !due ? "无建议窗口" : left === 0 ? "建议窗口今天结束" : left > 0 ? `建议窗口还剩 ${left} 天` : `建议窗口已过 ${-left} 天，可继续`;
  const ss = sessionStats(p);
  const focus = p.focus || "（本周焦点未填写）";
  const next = p.next_action || "（缺 next_action，任务池结算时补齐）";
  return `
  <div class="ld-card" data-path="${esc(p.file.path)}">
    <div class="ld-card-head">
      <span class="ld-badge ${st.cls}">${st.icon} ${st.label}</span>
      <span class="ld-badge ld-badge-cycle">🎓 ${esc(p.cycle || "AI4S")}</span>
      ${st.label === "弹性延续" ? `<span class="ld-badge ld-badge-overdue">无需补打卡</span>` : ""}
    </div>
    <div class="ld-card-title">W${String(p.week_number ?? "?").padStart(2, "0")} · ${esc(p.file.name)}</div>
    <div class="ld-row">
      <span class="ld-label">🎯 本周焦点</span>
      <div class="ld-focus">${esc(focus)}</div>
    </div>
    <div class="ld-row ld-next">
      <span class="ld-label">✅ 唯一下一步</span>
      <div class="ld-next-text">${esc(next)}</div>
    </div>
    <div class="ld-progress">
      <div class="ld-progress-track"><div class="ld-progress-fill" style="width:${pr.pct}%"></div></div>
      <span class="ld-progress-num">${pr.done}/${pr.total} · ${pr.pct}%</span>
    </div>
    <div class="ld-meta">
      <span>📅 ${fmtDate(p.week_start)} → ${fmtDate(p.week_end)}</span>
      <span>⏳ ${dueText}</span>
      <span>🧾 周结算 ${esc(p.closure_state || "open")}</span>
      <span>🧩 会话 ${ss.processed} 已处理 / ${ss.open} 未收尾</span>
      <span>🕓 ${fmtDate(p.updated)}</span>
    </div>
    <button class="ld-copy" data-path="${esc(p.file.path)}">🤖 复制 DeepSeek 陪练 Prompt</button>
  </div>`;
}

function briefFor(p) {
  const st = statusMeta(p);
  const pr = progressOf(p);
  const roll = Array.isArray(p.rollover) ? p.rollover.map(x => `  - ${x}`).join("\n") : (p.rollover ? `  - ${p.rollover}` : "  （无）");
  return [
    `【学习周】W${p.week_number}｜${p.week_start} → ${p.week_end}`,
    `【周卡文件】${p.file.path}`,
    `【周期】${p.cycle || "AI4S-12W-DEMO"}`,
    `【状态】${st.label}（completed=${isDone(p)}）`,
    `【P0 完成】${pr.done}/${pr.total}`,
    `【本周焦点】${p.focus || "（未填写）"}`,
    `【唯一下一步】${p.next_action || "（未填写）"}`,
    `【滚动 backlog】\n${roll}`,
    "",
    "【DeepSeek 陪练协议】",
    "你是我的学习教练与代码审查员。长期方向：单细胞/空间组学、AI for Science、生物医学计算、能独立审查 AI 生成的代码与统计结论。",
    "1. 本周最多只允许推进 4 个 P0：数学/统计、Python/工程、方法原理、真实科研交付；如果超过一周可完成范围，主动删减。",
    "2. 不直接给完整答案；数学概念至少给 3 道从基础到科研情境的题，先让我作答。",
    "3. Python 任务必须先让我独立写，再做 code review；要求明确输入/输出、边界条件、pytest、最小可复现实例。",
    "4. 所有统计分析必须追问：observation unit 是什么？biological replicate 是什么？model assumptions 是什么？是否存在 leakage / confounding / pseudoreplication？",
    "5. 不允许因为代码能运行就认为分析正确。",
    "6. 周结束时按周卡四个 P0 与证据要求逐项闭卷；答不出的标为 rollover/repeat 并占下一周对应槽位，不要自动判定完成。",
    "",
    "这是本周任务卡正文："
  ].join("\n");
}

async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
  } catch (e) {
    const ta = document.createElement("textarea");
    ta.value = text;
    ta.style.position = "fixed";
    ta.style.opacity = "0";
    document.body.appendChild(ta);
    ta.select();
    document.execCommand("copy");
    document.body.removeChild(ta);
  }
}

const pages = dv.pages('"00_Learning/Weeks"')
  .where(p => p.type === "learning-week")
  .array();

const sessions = dv.pages('"00_Learning/Daily"')
  .where(p => p.type === "learning-day")
  .array();

function sessionStats(p) {
  const own = sessions.filter(s => Number(s.week_number) === Number(p.week_number));
  const processed = own.filter(s => String(s.feedback_processed).toLowerCase() === "true").length;
  const open = own.filter(s => String(s.feedback_processed).toLowerCase() !== "true" && String(s.status).toLowerCase() !== "abandoned").length;
  return { processed, open };
}

const order = { extended: 0, active: 1, done: 2, planned: 3 };
pages.sort((a, b) => {
  const ao = order[weekStatus(a)] ?? 9;
  const bo = order[weekStatus(b)] ?? 9;
  if (ao !== bo) return ao - bo;
  return (Number(a.week_number) || 0) - (Number(b.week_number) || 0);
});

const byPath = new Map(pages.map(p => [p.file.path, p]));
const container = dv.container;
container.classList.add("ld-root");
let filter = "all";

function render() {
  const counts = { all: pages.length, extended: 0, active: 0, done: 0, planned: 0 };
  for (const p of pages) counts[weekStatus(p)] = (counts[weekStatus(p)] || 0) + 1;
  const current = pages.find(p => ["active", "extended"].includes(weekStatus(p))) || null;
  const extended = pages.filter(p => weekStatus(p) === "extended");
  const cycleDone = pages.filter(p => isDone(p)).length;

  let html = `<style>${BASE_CSS}</style>`;

  if (extended.length) {
    html += `<div class="ld-alert">↪️ <b>当前任务池已超出建议窗口，但这不是失败。</b>${extended.map(p => ` W${p.week_number}（P0 ${numOf(p,"p0_done",0)}/${numOf(p,"p0_total",4)}）`).join("、")}。继续拉取当前池即可，无需补指南或补打卡。</div>`;
  }

  html += `
  <div class="ld-summary">
    <div class="ld-summary-item">📦 已建周卡 <b>${pages.length}</b></div>
    <div class="ld-summary-item ${extended.length ? "is-warn" : ""}">↪️ 弹性延续 <b>${counts.extended || 0}</b></div>
    <div class="ld-summary-item">🚀 当前周 <b>${current ? "W" + String(current.week_number).padStart(2, "0") : "—"}</b></div>
    <div class="ld-summary-item">✅ 已完成周 <b>${counts.done || 0}</b></div>
    <div class="ld-summary-item">🎓 12 周进度 <b>${Math.round(cycleDone / 12 * 100)}%</b></div>
  </div>
  <div class="ld-filter-bar">`;

  const filters = [["all", "全部"], ["extended", "弹性延续"], ["active", "当前池"], ["done", "已完成"], ["planned", "未开始"]];
  for (const [key, label] of filters) {
    if (key !== "all" && !counts[key]) continue;
    html += `<button class="ld-filter-btn ${filter === key ? "is-active" : ""}" data-filter="${key}">${label} · ${counts[key] || 0}</button>`;
  }
  html += `</div>`;

  const shown = filter === "all" ? pages : pages.filter(p => weekStatus(p) === filter);
  if (!shown.length) {
    html += `<div class="ld-empty">当前筛选下没有学习周卡。上一池经用户批准结算后，用 [[00_Learning/Templates/学习周卡模板|学习周卡模板]] 生成下一池。</div>`;
  } else {
    for (const key of ["extended", "active", "done", "planned"]) {
      const group = shown.filter(p => weekStatus(p) === key);
      if (!group.length) continue;
      const meta = STATUS_META[key];
      html += `
      <div class="ld-section">
        <div class="ld-section-title">${meta.icon} ${meta.label} · ${group.length}</div>
        <div class="ld-grid">${group.map(cardHtml).join("")}</div>
      </div>`;
    }
  }

  container.innerHTML = html;

  container.querySelectorAll(".ld-filter-btn").forEach(btn => {
    btn.addEventListener("click", () => {
      filter = btn.dataset.filter;
      render();
    });
  });

  container.querySelectorAll(".ld-card").forEach(card => {
    card.addEventListener("click", e => {
      if (e.target.closest(".ld-copy")) return;
      dv.app.workspace.openLinkText(card.dataset.path, "", false);
    });
  });

  container.querySelectorAll(".ld-copy").forEach(btn => {
    btn.addEventListener("click", async e => {
      e.stopPropagation();
      const p = byPath.get(btn.dataset.path);
      const weekText = await dv.io.load(p.file.path);
      await copyText(briefFor(p) + "\n\n" + (weekText || ""));
      btn.textContent = "✅ 已复制，可粘贴给 DeepSeek";
      btn.classList.add("is-copied");
      setTimeout(() => {
        btn.textContent = "🤖 复制 DeepSeek 陪练 Prompt";
        btn.classList.remove("is-copied");
      }, 1800);
    });
  });
}

render();
```

## 📦 当前开放池任务（按需推进）

```dataview
TASK
FROM "00_Learning/Weeks"
WHERE !completed
SORT due ASC
GROUP BY file.link
```

## 每周系统提醒

- **Windows 计划任务**：每周一 09:00 运行 `00_Learning/Reminder/check_learning_week.ps1`。
- 它只汇报唯一开放的四 P0 任务池；建议窗口已过时使用中性“弹性延续”，不报错、不补打卡。
- 安装 / 测试 / 卸载：[[00_Learning/Reminder/README|学习提醒脚本说明]]。

## 今日学习闭环

```dataview
TABLE WITHOUT ID
  file.link AS "今日指南",
  lane AS "今日泳道",
  capacity_min AS "分钟",
  feedback_state AS "反馈",
  review_decision AS "回顾决定",
  week_closure_decision AS "周结算",
  next_week_request AS "下一周",
  updated AS "更新"
FROM "00_Learning/Daily"
WHERE type = "learning-day" AND date = date(today)
```

> 如果这里为空，表示今天是 Rest / Standby，属于正常状态。有空时双击 `00_Learning/Automation/拉取下一个学习会话.cmd`；完成反馈后可以当天继续拉取。周结算必须显式双击 `拉取周结算会话.cmd`，系统不会因日期自动触发或代填结论。

## 到期回顾

```dataview
TABLE WITHOUT ID
  file.link AS "回顾主题",
  review_due AS "到期",
  review_round AS "轮次",
  source_ref AS "来源"
FROM "00_Learning/Reviews"
WHERE type = "learning-review-item"
  AND status = "active"
  AND completed = false
  AND review_due <= date(today)
SORT review_due ASC
```

## 快速入口

- [[00 Today|Today｜科研与学习日总控台]]
- [[00_Learning/Automation/README|学习日循环与周结算使用说明]]
- [[00_Learning/Cycle_12W|12 周周期总纲]]
- [[00_System/Dashboard_学习监督台|学习监督台（表格 + 闭卷验收）]]
- [[00_Learning/Templates/学习周卡模板|学习周卡模板]]
- [[00 Dashboard|科研项目主控台]]
- [[00_System/知识对象与属性规范_v1|知识对象与属性规范 v1]]

## 使用规则

1. **一池一张卡**：用户批准结算后由 `New-LearningWeek.ps1` 从周期总纲建立下一池；不要预建 12 张周卡。`week_start / week_end / due` 是建议窗口，不是学习许可门。
2. **短状态由专责脚本写回**：用户填写逐项 P0 与决定；`Close-LearningWeek.ps1` 计算 `p0_done`、`completed`、`closure_state`、`rollover` 和 `next_week_decision`。
3. **科研交付优先**：周卡里的 P0-4 必须推进真实科研对象（manuscript、figure、decision、analysis-run），不能把“优化 dashboard / Research OS”算作交付。
4. **弹性延续**：`due` 已过且 `completed: false` 只表示建议窗口已过；继续当前池，不制造红色欠债。结算时未通过项仍占下一池原泳道。
5. **日反馈决定回顾**：Chat 可以建议复习主题，但只有用户明确选择 `schedule` 才创建回顾卡；四项分数用于提醒，不替用户做决定。
