---
template_role: adapter-only
authoritative_system: Obsidian + Research OS
canonical_template: none
---

# 多组学长程课题 NAS 结果资产布局（适配模板）

> 这是**新项目**创建资产目录时使用的适配模板，不代表任何目录已经创建。实际创建同步或远端目录属于 Amber 工作包：用户批准 → `PLAN -> DRY RUN -> VERIFY -> APPLY` → 核验传播。

## 目的

让一个涵盖 RNA 转录组、单细胞、脂质组学和湿实验的长程课题，在 NAS 上按**证据泳道**而不是按工具零散堆放，最终可串成稿件资产包。

## 建议布局

```text
<PROJECT_DIR>/
├─ 00_PROJECT/
│  ├─ README.md
│  ├─ ASSET_INDEX.csv          # 按 research_os/templates/asset_index.spec.md 维护
│  └─ RUN_MANIFESTS/           # 轻量 sidecar 副本；Obsidian analysis-run 仍是权威
├─ 01_manuscript/
│  ├─ drafts/
│  ├─ figures_final/
│  └─ claims/                  # claim-evidence 矩阵（每行可回链 run/finding/figure）
├─ 02_figures/
│  ├─ transcriptomics/
│  ├─ single_cell/
│  ├─ lipidomics/
│  ├─ wet_lab/
│  └─ integration/
├─ 03_results/
│  ├─ transcriptomics/
│  │  ├─ processed_tables/
│  │  └─ differential/
│  ├─ single_cell/
│  │  ├─ cNMF/
│  │  ├─ trajectory/
│  │  └─ spatial/
│  ├─ lipidomics/
│  │  ├─ normalized/
│  │  └─ differential/
│  ├─ wet_lab/
│  │  ├─ qpcr/
│  │  ├─ imaging/
│  │  └─ functional/
│  └─ integration/
│     ├─ cross_omics/
│     └─ claim_evidence/
├─ 04_methods/
│  ├─ transcriptomics/
│  ├─ single_cell/
│  ├─ lipidomics/
│  └─ wet_lab/
├─ 05_code_release/
├─ 06_submission/
└─ 99_archive/
   ├─ frozen_inputs/
   └─ delivered_bundles/       # 交付 tar.gz + SHA256SUMS，按 stage7 交付模式
```

## 放什么

- `00_PROJECT`：项目说明、资产索引、Run Manifest 轻量副本；不放科学 Current State 副本。
- `02_figures`：经人工检查、可汇报/投稿的 PNG/PDF/SVG；每张图回链 analysis-run 与 finding。
- `03_results`：冻结汇总表、统计输出和可复核结果；不放全部中间缓存。每个泳道只放该泳道 canonical 输出。
- `04_methods`：方法说明、参数快照（QC 门、frozen K、脂质归一化/内标、protocol 版本）和环境说明。
- `05_code_release`：交付/复现用的代码快照；不等于把环境和原始数据塞进 Git。
- `06_submission`：投稿版稿件、补充材料、最终 PPT/PDF。
- `99_archive`：冻结输入和已交付 bundle（含 SHA256SUMS）；与生产级独立备份分离。

## 湿实验处理与上传边界

- 原始记录先由人/仪器系统归档并保留独立备份；上传 NAS 前完成 protocol 版本和样本编号核对。
- 只有经过 QC 和人工确认的 processed 结果才进 `03_results/wet_lab/`；未审阅原始图像不默认批量上传。
- 样本/动物/切片/复孔等统计单位在方法快照中显式记录，冻结后不得静默变更。

## 跨组学整合边界

- 每个泳道先有 canonical 输出与 finding，再做 `03_results/integration/`；整合本身是一个新的 analysis-run。
- 整合资产必须携带 claim-evidence 矩阵（`schemas/claim_evidence.schema.json`），逐条标明 evidence_level、limitation 和 cannot_claim。
- 不得把 pooled/module/correlation/literature-only/analogue 证据自动升级为身份、因果、通讯或机制结论。

## 明确不放

- 密码、QuickConnect 凭据、token、`_sid` 或任何登录信息。
- 未审阅的原始大数据副本（除非导师明确指定且有许可）。
- 能在本地重新生成、又没有作为结果资产登记的临时缓存。
- 不能说明来源、统计单位或参数的“最终图”。
