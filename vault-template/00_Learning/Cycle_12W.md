---
type: learning-cycle
status: active
review_state: ai-draft
created: 2026-08-17
updated: 2026-08-17
cycle: "AI4S-12W-DEMO"
cycle_start: 2026-08-17
cycle_end: 2026-11-08
cycle_length: 12-weeks
review_day: Sunday
weeks_folder: "00_Learning/Weeks"
dashboard: "[[../00 Learning Dashboard|00 Learning Dashboard]]"
tags:
  - learning
  - ai4s
  - cycle
---

# AI4S 12 周学习周期总纲

> 本页是学习周期的唯一长规划；周执行只看 `00_Learning/Weeks` 中 `type: learning-week` 的当前周卡。目标不是补完计算机本科，而是建立**能独立定义问题、审查 AI、解释模型、验证结果**的能力。

## 0. 12 周后必须达到的能力

1. 不依赖 AI，写出并测试中等规模 Python 数据处理脚本；
2. 能解释概率、置信区间、假设检验、多重检验、回归；
3. 能解释矩阵乘法、秩、SVD、NMF，并从零实现 toy NMF；
4. 能解释 cNMF、DESeq2、GSEA、scVI 的核心统计/数学假设；
5. 能独立识别生物学重复、伪重复、数据泄漏、混杂；
6. 用 Git + pytest 建立最小可复现分析项目；
7. 完成至少一个“方法理解 + 独立实现 + 对照验证”的作品；
8. 把一个科研项目推进到英文 manuscript / preprint 级别；
9. 形成一个可公开展示的代码或 benchmark 项目。

## 1. 每周固定配额（每张周卡都是 4 个 P0）

| 泳道          |      时间 | 最低验收标准                                                                                                                                                   |
| ----------- | ------: | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A 数学/统计     | 2.5–3 h | 不用资料讲清概念；完成 3–5 题；Python 模拟验证；能连接科研场景                                                                                                                    |
| B Python/工程 |   2–3 h | 至少 1 个不依赖 AI 的函数；≥3 个 pytest；主动制造 1 个错误并定位；写清输入/输出/异常/边界                                                                                                 |
| C 方法拥有权     |   2–3 h | 对当前方法回答：输入、输出、数学模型、最关键假设、最常见失败模式、项目里哪里可能违反假设                                                                                                             |
| D 科研交付      |   最高优先级 | 每周留下一个真实 artifact：manuscript 段落、figure legend、analysis note、冻结脚本、test、benchmark、README、decision closure。禁止把“继续优化 dashboard / prompt / Research OS”当作科研交付 |

> 科研 deadline / 投稿周：A/B/C 减半，D 不停。

## 2. 12 周路线图

| Week            | 数学/统计                                                              | Python/工程                                                          | 方法原理                                                                          | 科研交付                                                    |
| --------------- | ------------------------------------------------------------------ | ------------------------------------------------------------------ | ----------------------------------------------------------------------------- | ------------------------------------------------------- |
| W1 08-17→08-23  | 条件概率、随机变量、期望、方差；Bernoulli/Binomial 模拟                              | 函数、返回值、异常、文件 IO；脱离 AI 重写一个短函数 + ≥5 pytest                          | 为什么单细胞必须区分 cell-level 与 sample-level inference                                | 关闭一个真实 checkpoint / decision；不新增系统工程                    |
| W2 08-24→08-30  | Bernoulli/Binomial/Poisson/Normal；sampling distribution；标准误 vs 标准差 | NumPy array、broadcasting、vectorization；手写 mean/variance 与 NumPy 对照 | UMI 为什么常用 Poisson / Negative Binomial；过度离散的含义                                 | manuscript Results 小节草稿或一套 figure legend                |
| W3 08-31→09-06  | 向量、矩阵、矩阵乘法、rank、dot product、linear combination                     | NumPy 矩阵运算；小矩阵手算与代码核对                                              | PCA/SVD 直觉；降维丢掉了什么                                                            | 给一个降维分析写“允许结论/禁止结论”                                     |
| W4 09-07→09-13  | NMF：X ≈ WH；非负约束；reconstruction error                               | NumPy 从零实现 toy NMF，与 sklearn NMF 对照                                | cNMF 中 usage / gene spectra / K / consensus；program loading ≠ regulatory edge | 对 frozen program 写方法答辩笔记                                |
| W5 09-14→09-20  | null/alternative、p-value、CI、Type I/II error、FDR/BH                 | 用模拟数据观察多重检验的 false positive                                        | scRNA 中“几万个细胞”为什么不等于几万个生物学重复                                                  | 审计一个现有 differential analysis 的统计单位                      |
| W6 09-21→09-27  | linear regression、coefficient、residual、confounder、interaction      | sklearn/statsmodels 做回归；构造 Simpson's paradox 示例                    | 为一个合成 multi-omics 关系图标出潜在混杂                                    | 写 synthetic multi-omics statistical analysis skeleton    |
| W7 09-28→10-04  | train/validation/test、data leakage、overfitting、bias–variance、CV    | sklearn 完成完整 binary classification toy project                     | precision/recall/F1、confusion matrix、accuracy 什么时候骗人                          | 检查一个旧分析是否存在数据泄漏风险                                       |
| W8 10-05→10-11  | tensor、loss、gradient、SGD/Adam、epoch/batch                          | 手写最小 PyTorch training loop；训练简单 MLP                                | gradient descent 在优化什么                                                        | 输出“传统统计模型 vs neural network”一页笔记                        |
| W9 10-12→10-18  | latent variable、encoder/decoder、reconstruction、KL 直觉、ELBO          | 实现或修改最小 VAE 示例                                                     | scVI 的 latent representation、library size、batch covariate、NB likelihood       | 写“scVI 什么时候不应被当作黑箱 batch correction”                    |
| W10 10-19→10-25 | fixed/random effect、repeated measures、pseudobulk、层级结构              | 模拟比较错误 cell-level test 与正确 sample-level analysis                   | cell / region / slice / sample / animal 五种统计单位的区别                             | 审计主项目所有主要 figure 的 inference unit                       |
| W11 10-26→11-01 | DAG、confounding、collider、mediation；association ≠ causation         | 为合成 multi-omics 问题构造 DAG                                        | 明确哪些实验才能把观察关联升级为因果主张                                             | 写“observational evidence → perturbation evidence”实验升级路线 |
| W12 11-02→11-08 | 闭卷复述 12 周核心概念                                                      | 整理 repo：README、environment、tests、small demo、复现说明                   | 方法答辩清单：哪些能独立解释、哪些还依赖 AI                                                       | manuscript/preprint 推进一个完整版本；写下一周期决策                    |

## 3. 周卡生成规则（不要预建 12 张卡）

1. 每张周卡放在 `00_Learning/Weeks/`，`type: learning-week`；
2. frontmatter 必须含 `week_number`、`week_start`、`week_end`、`due`、`completed`、`p0_total: 4`、`p0_done`、`focus`、`next_action`、`rollover`；
3. 只有上一张周卡周日闭环后才创建下一张；
4. 上一张周卡 P0 < 3/4 完成时，未完成项写入新卡的 `rollover`，并且新卡不得增加到 5 个 P0；
5. 周卡正文按 [[00_Learning/Templates/学习周卡模板|学习周卡模板]] 生成，四个泳道各一个 P0。

字段语义：

- `completed: true` 表示该日历周已经完成用户确认的 Sunday closure，不表示 4/4 全部通过；
- `p0_done` 只记录有闭卷表现与证据支持、且由用户确认 `pass` 的 P0 数量；
- `closure_state: user-approved` 表示用户已经批准周结算；
- `week_closure_decision` 是用户输入；`closure_state`、`completed`、`p0_done` 和 `rollover` 由周结算脚本根据四个逐项结果写回；
- `pass` 必须填写非空 evidence_ref/说明，`rollover` / `repeat` 必须有原因；脚本只验证字段非空，证据目标存在性和内容质量由用户审阅；未通过或未验收的 P0 写入 `rollover`，在下一周占用对应泳道的一个槽位；
- `p0_done < 3` 时仍可建立下一周，但不得用新内容挤掉 rollover，也不得增加第 5 个 P0。
- `week_closure_decision: approve` 只表示用户批准本周结算，可以同时包含 rollover；它不等于 4/4 全部掌握。

## 4. DeepSeek 每周执行协议（可复制）

> 每周把 `00 Learning Dashboard` 卡片上的“复制 DeepSeek 陪练 Prompt”粘贴给 DeepSeek；不要让模型直接替你完成所有答案。

```text
你是我的学习教练与代码审查员。

我的长期方向是：单细胞/空间组学、AI for Science、生物医学计算，能独立审查 AI 生成的代码与统计结论。

本周我只允许推进 4 个任务：
- 一个数学/统计任务
- 一个 Python/工程任务
- 一个当前科研方法原理任务
- 一个真实科研交付

你的工作方式：
1. 先检查任务是否过量；如果超过一周可完成范围，主动删减。
2. 不直接给完整答案，优先让我先作答。
3. 每个数学概念至少给 3 道题，从基础到科研情境。
4. 每个 Python 任务必须让我先独立写，再做 code review；所有代码要求明确输入/输出、边界条件、pytest、最小可复现实例。
5. 所有统计分析必须追问：observation unit 是什么？biological replicate 是什么？model assumptions 是什么？是否存在 leakage / confounding / pseudoreplication？
6. 不允许因为代码能运行就认为分析正确。
7. 每周结束给我一次闭卷验收：5 个概念问题、1 个代码题、1 个科研方法判断题。如果我答不出来，标记为“未掌握”，下一周滚动，而不是自动判定完成。
```

## 5. 周日闭环

每张周卡底部按此格式执行，并回写 frontmatter：

```markdown
## Sunday Review

- 完成度：数学/统计 0/1；Python/工程 0/1；方法拥有权 0/1；科研交付 0/1
- 本周真正掌握：
- 仍然依赖 AI 的地方：
- AI 曾经给出的错误/幻觉：
- 我自己成功发现的错误：
- 下周滚动：
- 是否建立下一周：create / hold；未通过项先占对应泳道，本周不足 3/4 时不得用新内容挤掉 rollover
```

## 6. Backlog（不是本周任务）

- SQL：JOIN / index / unique constraint
- Docker
- FastAPI
- CI/CD
- GNN / knowledge graph embedding
- advanced Bayesian statistics
- system design
- LeetCode
- LLM RAG evaluation

只有本周 P0 完成，才允许从 backlog 搬运一个进下一周。

## 7. 学习时间预算

| 模块 | 时间 |
| --- | --- |
| 数学/统计 | 2.5–3 h |
| Python/工程 | 2–3 h |
| 方法原理 | 2–3 h |
| 周日闭卷验收 | 1 h |
| 合计 | 7.5–10 h |

科研项目本身不计入学习时间。

## 8. 评价指标

不要记录“今天学习了几小时”。真正 KPI：

- 独立完成的代码数量；
- 自己发现的 bug 数量；
- 能闭卷解释的方法数量；
- 能指出的统计假设数量；
- pytest 数量；
- 已关闭的科研 decision；
- manuscript 实际增加的段落 / figure / legend；
- 可复现 artifact 数量。

最终问题始终是：**如果 Codex / DeepSeek 今天不可用，我还能独立完成什么？**
