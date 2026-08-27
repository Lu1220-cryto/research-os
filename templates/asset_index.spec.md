---
template_role: adapter-only
authoritative_system: Research OS + Obsidian
---

# ASSET_INDEX.csv 规范（资产索引）

`ASSET_INDEX.csv` 是项目结果资产的机器可读最小索引，供 `research_os/scripts/verify_nas_propagation.ps1` 只读核验“本地权威 → 同步副本 → NAS 远端”各层传播。它不是科学记录，也不替代 Obsidian 的资产索引或 finding。

## 最小列（按此顺序）

| 列 | 必填 | 说明 |
| --- | --- | --- |
| `run_id` | 是 | 与 minimal provenance sidecar 的 `run_id` 一致 |
| `project_id` | 是 | 与 `project_registry.yaml` 一致 |
| `asset` | 是 | 人读资产名，例如 `Figure_01` |
| `kind` | 是 | `file` 或 `directory` |
| `local_path` | 是 | 本地权威路径（相对路径相对于 CSV 所在目录解析） |
| `sync_copy_path` | 否 | `C:\ResearchSync\...` 等本地同步镜像路径；给了就会被核验 |
| `nas_remote_path` | 否 | File Station 视角的远端路径，例如 `/05_论文与成果/Research_OS_Demo/Figure_01.png`；给了且提供 `-Sid` 时做 Web API 核验 |
| `size_bytes` | 否 | 文件字节数；填写后与各层实际大小比对 |
| `sha256` | 否 | 仅冻结/归档时填写；只有 `-ComputeHash` 才计算 |
| `review_state` | 否 | 沿用 Obsidian 的 `ai-draft / ai-reviewed / human-reviewed / pending-review / not-applicable` |
| `notes` | 否 | 一句话备注，不写凭据 |

## 规则

1. `local_path` 永远指向权威源；NAS 副本只是传播层，不反向成为权威。
2. 每个真实 analysis-run 完成且资产通过本地核验后，才允许增加一行并把资产放入现有同步任务的项目子目录。
3. `sha256` 不默认填写（`no_bulk_hashing` 策略）；冻结交付包或对方明确要求时再填。
4. 本 CSV 不存放密码、QuickConnect 凭据、token 或 `_sid`。
5. 相对路径按 CSV 文件所在目录解析；跨盘路径写绝对路径。

## 模板

见同目录 `asset_index.csv`。先复制为 `projects/<PROJECT_ID>/runs/<RUN_ID>/ASSET_INDEX.csv` 再填写，不要直接修改模板。
