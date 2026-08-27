---
type: index
status: active
review_state: pending-review
created: 2026-08-19
updated: 2026-08-23
tags:
  - dashboard
  - today
  - action-plane
---

# 🎯 Today｜科研与学习日总控台

> 这里只做当天行动投影，不维护第二份科学状态。科研方向来自项目 Current State；周学习目标来自当前 learning-week；今日反馈和回顾决定来自当天 learning-day。

```dataviewjs
const today = dv.date("today");
const todayISO = today.toISODate();
const DAY = 86400000;

function asArray(v) {
  if (v === null || v === undefined || v === "") return [];
  if (Array.isArray(v)) return v;
  if (typeof v.array === "function") return v.array();
  return [v];
}

function text(v) {
  if (v === null || v === undefined) return "";
  if (typeof v === "object" && v.path) return v.path;
  return String(v);
}

function esc(v) {
  return text(v)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#039;");
}

function iso(v) {
  if (!v) return "";
  if (typeof v.toISODate === "function") return v.toISODate();
  return String(v).slice(0, 10);
}

function score(v) {
  const n = Number(v);
  return Number.isInteger(n) && n >= 0 && n <= 4 ? n : null;
}

const projects = dv.pages('"02_Projects"')
  .where(p => p.type === "project" && p.status === "active")
  .array()
  .sort((a, b) => {
    const ad = iso(a.next_review) || "9999-12-31";
    const bd = iso(b.next_review) || "9999-12-31";
    return ad.localeCompare(bd) || text(b.updated).localeCompare(text(a.updated));
  });

const learningDays = dv.pages('"00_Learning/Daily"')
  .where(p => p.type === "learning-day")
  .array();
const todaySessions = learningDays
  .filter(p => iso(p.date) === todayISO)
  .sort((a, b) => Number(a.session_ordinal || 1) - Number(b.session_ordinal || 1));
const openWeeks = dv.pages('"00_Learning/Weeks"')
  .where(p => p.type === "learning-week" && !p.completed && String(p.closure_state || "open") !== "user-approved")
  .array();
const activeWeek = openWeeks.length === 1 ? openWeeks[0] : null;
const openSessions = learningDays
  .filter(p => activeWeek && Number(p.week_number) === Number(activeWeek.week_number) && String(p.feedback_processed).toLowerCase() !== "true" && String(p.status).toLowerCase() !== "abandoned")
  .sort((a, b) => iso(a.date).localeCompare(iso(b.date)) || Number(a.session_ordinal || 1) - Number(b.session_ordinal || 1));
const carrySessions = openSessions.filter(p => iso(p.date) !== todayISO);
const dueReviews = dv.pages('"00_Learning/Reviews"')
  .where(p => p.type === "learning-review-item" && p.status === "active" && !p.completed && iso(p.review_due) && iso(p.review_due) <= todayISO)
  .array()
  .sort((a, b) => iso(a.review_due).localeCompare(iso(b.review_due)));

const overdueProjects = projects.filter(p => iso(p.next_review) && iso(p.next_review) < todayISO);
function recommendationFor(session) {
  const values = [session.concept_score, session.problem_solving_score, session.research_transfer_score, session.independence_score].map(score);
  if (!values.every(v => v !== null)) return { text: "等待本会话反馈", cls: "today-muted" };
  if (values.some(v => v <= 2)) return { text: "建议回顾：至少一项 ≤ 2；是否排期仍由你决定", cls: "today-warn" };
  return { text: "回顾可选：四项均 ≥ 3；请结合错误和科研迁移自行决定", cls: "today-good" };
}

const exceptions = [];
if (openWeeks.length > 1) exceptions.push(`检测到 ${openWeeks.length} 个开放学习池，需先消除状态冲突`);
if (overdueProjects.length) exceptions.push(`${overdueProjects.length} 个项目 next_review 已过期`);

const css = `
:where(.today-root){--gap:14px;--radius:12px}
:where(.today-summary){display:flex;flex-wrap:wrap;gap:10px;margin:8px 0 16px}
:where(.today-pill){background:var(--background-secondary);border:1px solid var(--background-modifier-border);border-radius:999px;padding:6px 11px;font-size:.82em}
:where(.today-alert){border:1px solid rgba(230,126,34,.55);background:rgba(230,126,34,.09);border-radius:var(--radius);padding:11px 14px;margin:0 0 18px}
:where(.today-section){margin:20px 0}
:where(.today-title){font-size:1.05em;font-weight:700;margin-bottom:8px}
:where(.today-grid){display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:var(--gap)}
:where(.today-card){background:var(--background-secondary);border:1px solid var(--background-modifier-border);border-radius:var(--radius);padding:14px;display:flex;flex-direction:column;gap:8px}
:where(.today-card h3){margin:0;font-size:1.02em}
:where(.today-next){background:var(--background-primary);border-left:3px solid var(--interactive-accent);border-radius:6px;padding:8px 10px;font-weight:600}
:where(.today-small){font-size:.82em;color:var(--text-muted);line-height:1.45}
:where(.today-actions){display:flex;flex-wrap:wrap;gap:8px;margin-top:auto}
:where(.today-btn){border:1px solid var(--interactive-accent);color:var(--interactive-accent);background:transparent;border-radius:8px;padding:5px 10px;cursor:pointer}
:where(.today-btn:hover){background:var(--interactive-accent);color:var(--text-on-accent)}
:where(.today-good){color:#2ecc71;font-weight:700}
:where(.today-warn){color:#e67e22;font-weight:700}
:where(.today-muted){color:var(--text-muted)}
@media(max-width:600px){:where(.today-grid){grid-template-columns:1fr}}
`;

const root = dv.container;
root.classList.add("today-root");
let html = `<style>${css}</style>
<div class="today-summary">
  <span class="today-pill">📅 ${todayISO}</span>
  <span class="today-pill">🧪 活跃科研项目 ${projects.length}</span>
  <span class="today-pill">🎓 ${activeWeek ? `W${activeWeek.week_number} · P0 ${activeWeek.p0_done}/${activeWeek.p0_total}` : "无活动学习周"}</span>
  <span class="today-pill">🧩 今日会话 ${todaySessions.length}</span>
  <span class="today-pill">🧵 未收尾会话 ${openSessions.length}</span>
  <span class="today-pill">🔁 到期回顾 ${dueReviews.length}</span>
</div>`;

if (exceptions.length) {
  html += `<div class="today-alert"><b>今天需要注意：</b><ul>${exceptions.map(x => `<li>${esc(x)}</li>`).join("")}</ul></div>`;
}

html += `<div class="today-section"><div class="today-title">① 今日科研候选｜只选一个深度主行动</div><div class="today-grid">`;
if (!projects.length) {
  html += `<div class="today-card">没有可解析的 active project。</div>`;
} else {
  for (const p of projects) {
    const blockers = asArray(p.blocked_by).map(text).filter(Boolean);
    const review = iso(p.next_review) || "未设置";
    html += `<div class="today-card" data-path="${esc(p.file.path)}">
      <h3>${esc(p.file.name)}</h3>
      <div class="today-small">复查：${esc(review)} · 更新：${esc(iso(p.updated) || "—")}</div>
      <div class="today-next">${esc(p.next_action || "缺 next_action")}</div>
      ${blockers.length ? `<div class="today-small today-warn">阻塞：${esc(blockers[0])}</div>` : `<div class="today-small today-good">当前未登记项目级阻塞</div>`}
      <div class="today-actions"><button class="today-btn open-note" data-path="${esc(p.file.path)}">打开项目</button></div>
    </div>`;
  }
}
html += `</div></div>`;

html += `<div class="today-section"><div class="today-title">② 弹性学习会话｜按需拉取 → Chat → 反馈 → 你决定是否回顾</div><div class="today-grid">`;
if (!todaySessions.length) {
  html += `<div class="today-card"><h3>Rest / Standby（正常）</h3><div class="today-small">今天尚未拉取学习会话，不是异常，也无需补打卡。有空时双击 <code>00_Learning/Automation/拉取下一个学习会话.cmd</code>；忙时保持空白即可。</div></div>`;
} else {
  for (const session of todaySessions) {
    const feedbackState = text(session.feedback_state || "pending").toLowerCase();
    const decisionState = text(session.review_decision || "pending").toLowerCase();
    const recommendation = recommendationFor(session);
    html += `<div class="today-card">
      <h3>${esc(session.file.name)}</h3>
      <div class="today-small">${esc(session.p0_slot || "legacy")} · ${esc(session.lane)} · ${esc(session.capacity_min)} 分钟 · S${esc(session.session_ordinal || 1)}</div>
      <div class="today-next">${activeWeek ? esc(activeWeek.focus || activeWeek.next_action) : "打开会话继续"}</div>
      <div class="${recommendation.cls}">${esc(recommendation.text)}</div>
      <div class="today-small">反馈：${esc(feedbackState)} · 你的回顾决定：${esc(decisionState)} · 已处理：${esc(session.feedback_processed || false)}</div>
      <div class="today-actions">
        <button class="today-btn open-note" data-path="${esc(session.file.path)}">打开会话</button>
        <button class="today-btn copy-chat" data-path="${esc(session.file.path)}">复制给 Chat</button>
      </div>
    </div>`;
  }
}
html += `</div></div>`;

if (carrySessions.length) {
  html += `<div class="today-section"><div class="today-title">②-B 跨天续办｜先收尾，再自动拉取下一 P0</div><div class="today-grid">`;
  for (const session of carrySessions) {
    html += `<div class="today-card"><h3>${esc(session.file.name)}</h3><div class="today-small">创建于 ${esc(iso(session.date))} · ${esc(session.p0_slot || "legacy")} · ${esc(session.lane)}</div><div class="today-actions"><button class="today-btn open-note" data-path="${esc(session.file.path)}">继续该会话</button></div></div>`;
  }
  html += `</div></div>`;
}

html += `<div class="today-section"><div class="today-title">③ 今日到期回顾｜先闭卷，再看来源</div><div class="today-grid">`;
if (!dueReviews.length) {
  html += `<div class="today-card"><div class="today-good">今天没有到期回顾项。</div></div>`;
} else {
  for (const r of dueReviews) {
    html += `<div class="today-card"><h3>${esc(r.topic || r.file.name)}</h3><div class="today-small">到期：${esc(iso(r.review_due))} · 第 ${esc(r.review_round || 1)} 轮</div><div class="today-actions"><button class="today-btn open-note" data-path="${esc(r.file.path)}">开始闭卷回顾</button></div></div>`;
  }
}
html += `</div></div>`;

root.innerHTML = html;

root.querySelectorAll(".open-note").forEach(btn => {
  btn.addEventListener("click", () => dv.app.workspace.openLinkText(btn.dataset.path, "", false));
});

root.querySelectorAll(".copy-chat").forEach(btn => {
  btn.addEventListener("click", async () => {
    const source = await dv.io.load(btn.dataset.path);
    const match = String(source || "").match(/<!-- CHAT_PROMPT_START -->\s*(?:```text|~~~text)\s*([\s\S]*?)\s*(?:```|~~~)\s*<!-- CHAT_PROMPT_END -->/);
    if (!match) {
      btn.textContent = "未找到 Chat 指南";
      return;
    }
    try {
      await navigator.clipboard.writeText(match[1].trim());
      btn.textContent = "✅ 已复制";
      setTimeout(() => btn.textContent = "复制给 Chat", 1800);
    } catch (e) {
      btn.textContent = "复制失败，请打开指南手工复制";
    }
  });
});
```

## 快速入口

- [[00 Dashboard|科研项目总控台]]
- [[00 Learning Dashboard|学习计划总控台]]
- [[00_Learning/Automation/README|每日学习闭环使用说明]]
- [[00_System/Dashboard_证据审查台|证据审查台]]
- [[research_os/HANDOFF|Research OS HANDOFF]]

## 每日 WIP 规则

1. 科研深度主行动最多 1 个；
2. 同一时刻默认最多 1 个未收尾学习会话；完成反馈后，同一天可以顺序拉取多个 P0；
3. 系统维护最多 1 个且不能挤占科研主行动；
4. 没有拉取会话的忙碌日无需解释；已经拉取但未完成的会话可跨天继续，不能被新指南静默覆盖。
