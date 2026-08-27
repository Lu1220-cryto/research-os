[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [Parameter(Mandatory = $true)]
    [string]$ProjectName,

    [string]$Alias = "",
    [string]$VaultRoot,
    [string]$ResearchOsRoot,
    [switch]$Apply
)

# Research OS project scaffold generator.
# Scope: creates ONLY the adapter directory under research_os/projects/<PROJECT_ID>/.
# It never writes to project_registry.yaml, the Obsidian vault, or the NAS/Synology roots.
# Default mode is DRY-RUN; pass -Apply to create the adapter files.
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($ResearchOsRoot)) {
    $ResearchOsRoot = Split-Path -Parent $scriptDir
}
$ResearchOsRoot = [System.IO.Path]::GetFullPath($ResearchOsRoot)
if (-not (Test-Path -LiteralPath (Join-Path $ResearchOsRoot "project_registry.yaml") -PathType Leaf)) {
    throw "ResearchOsRoot is not a Research OS control plane (project_registry.yaml missing): $ResearchOsRoot"
}
if ([string]::IsNullOrWhiteSpace($VaultRoot)) {
    $VaultRoot = Join-Path $ResearchOsRoot "vault-template"
}

if ($ProjectId -notmatch '^[A-Z0-9][A-Z0-9_-]{1,63}$') {
    throw "ProjectId must match ^[A-Z0-9][A-Z0-9_-]{1,63}$ (uppercase identifier, e.g. DEMO_PROJECT). Got: $ProjectId"
}
if ([string]::IsNullOrWhiteSpace($ProjectName)) {
    throw "ProjectName is required."
}

$targetRoot = [System.IO.Path]::GetFullPath((Join-Path $ResearchOsRoot ("projects\" + $ProjectId)))
$rootPrefix = $ResearchOsRoot.TrimEnd('\') + "\"
if (-not $targetRoot.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to write outside the Research OS control plane: $targetRoot"
}
if (Test-Path -LiteralPath $targetRoot) {
    throw "Project adapter already exists; refusing to overwrite: $targetRoot"
}

$configDir = Join-Path $targetRoot "configs"
$runsDir = Join-Path $targetRoot "runs"
$scriptsDir = Join-Path $targetRoot "scripts"
$srcDir = Join-Path $targetRoot "src"
$vaultRoot = $VaultRoot.Replace('\', '/').TrimEnd('/')

$files = [ordered]@{}

$files["project.yaml"] = @'
schema_version: "0.1"
project_id: "__PROJECT_ID__"
name: "__PROJECT_NAME__"
alias: "__ALIAS__"
status: "active"
routing_stage_snapshot: "p0_adapter_created"
routing_state_authoritative: false
routing_state_note: "Engineering convenience only; may lag behind the Obsidian Current State and cannot represent scientific progress."

authority:
  obsidian:
    vault_root: "__VAULT_ROOT__"
    project_home: "TODO: registered Obsidian Current State path (fill before first run)"
    project_hub: "TODO: registered Obsidian project hub path"
    legacy_entry: "TODO: optional legacy project entry"
    question_hub: "TODO: registered Obsidian question hub path"
    decision_record: "TODO: canonical Decision Record path (required before any frozen parameter)"
    analysis_runs: "TODO: registered Obsidian analysis-runs root"
    findings: "TODO: registered Obsidian findings root"
    workflow: "TODO: registered Obsidian AI workflow protocol"
  code:
    git_repo: "__CONTROL_PLANE__"
    git_status: "resolve repository root, HEAD and remotes at runtime"
    existing_script_root: "TODO: actual script root if one exists"
    project_adapter_root: "__PROJECT_ADAPTER_ROOT__"

storage:
  artifacts:
    local_sync_root: "TODO: user-owned sync root"
    project_local_path: "TODO: user-owned project sync path"
    remote_path: "TODO: user-owned remote project path"
    status: "not_created_pending_review"
    layout_proposal: "__CONTROL_PLANE__/templates/nas_artifact_layout_multiomics.md"
  communication:
    local_sync_root: "TODO: user-owned communication sync root"
    project_local_path: "TODO: user-owned communication project path"
    remote_path: "TODO: user-owned remote communication path"
    status: "not_created_pending_review"

research_os:
  control_plane: "__CONTROL_PLANE__"
  default_execution: "PLAN -> DRY RUN -> VERIFY -> APPLY"
  p0_apply_enabled: false
  scientific_boundary: "Pooled, module, correlation, literature-only and analogue-level evidence stay candidate or descriptive unless a registered design supports a stronger claim."
  raw_data_path: null
  dynamic_state_source: "Resolve current stage, next action and authorization from authority.obsidian.project_home and authority.obsidian.decision_record at runtime; do not copy them into project.yaml."

notes:
  - "This adapter does not move or rename existing Obsidian notes, scripts, or artifacts."
  - "Do not create a new Synology Drive task as part of this P0 setup."
  - "Do not fill frozen parameters until an Obsidian Decision Record or design freeze supplies them."
  - "Do not copy scientific decision_state or chosen_option into this file; record only a canonical Decision pointer."
'@

$files["AGENTS.md"] = @'
# __PROJECT_ID__ 操作约束

本文件继承 Research OS 根目录的 `AGENTS.md`。项目规则只能增加稳定限制，不能削弱科学权威、dry-run、非破坏性和验证要求。

Inheritance rule: Project AGENTS adds constraints, never weakens Root AGENTS; the stricter rule wins.

## 本项目尚未完成的人为登记项

- Obsidian Current State、总览、Question Hub 和 canonical Decision Record 的路径仍是 `TODO`；首次运行前必须由用户/PM 登记，不能由 AI 猜测。
- `configs/` 内只有“未冻结”占位；没有 Obsidian Decision Record / 设计冻结前，不得填写或使用任何计算参数。
- 项目 NAS 目录在 `project.yaml` 中保持 `not_created_pending_review`；创建目录属于 Amber 工作包，需要用户批准并走 `PLAN -> DRY RUN -> VERIFY -> APPLY`。

## 本项目允许与禁止

- 允许：只读定位数据、审计证据链、在 `research_os/projects/__PROJECT_ID__` 内维护适配文件、生成 Run Manifest sidecar。
- 不允许：移动/删除/覆盖既有数据或冻结产物；未批准创建 Synology 任务；未冻结参数运行分析；把 pooled/module/correlation/literature/analogue 证据升级为身份、因果、通讯或机制结论。
- 实际运行必须先在 `runs/` 留下 Run Manifest 或 minimal provenance sidecar；结果资产按已审核 NAS 布局放入现有同步任务的项目子目录，并单独核验传播。

## PM 交接要求

需要 PM review 的 checkpoint 才使用根级 PM_HANDOFF 字段模板；普通工作包更新根级 `HANDOFF.md` 与 `.project/SYSTEM_STATE.md`。
'@

$files["README.md"] = @'
# __PROJECT_ID__ project adapter

这个目录是 Research OS 的项目适配层，不是科学数据的搬迁目标。Obsidian 笔记、脚本和 analysis-run 继续留在原位置；本目录只保存项目配置、未冻结参数占位和运行元数据入口。

## 首次使用前必须人工完成

1. 在 `project_registry.yaml` 中合并 `registry_entry.yaml` 片段并核对路径。
2. 填写本目录 `project.yaml` 中的 `TODO` 权威路径（Obsidian Current State / Decision / runs / findings）。
3. 确认 NAS 目录命名并单独走 Amber 工作包创建；创建前保持 `not_created_pending_review`。

## 目录职责

```text
project.yaml       项目路径与边界
AGENTS.md          本项目的操作约束
registry_entry.yaml 待人工合并到 project_registry.yaml 的注册片段
configs/           已审阅的参数快照；P0 只放“未冻结”占位
runs/              Run Manifest 和轻量运行记录，不放大结果
src/               指向现有脚本/代码的说明，不复制旧代码
scripts/           项目级脚本说明
```

`project.yaml.routing_stage_snapshot` 只表示工程适配层状态，不是科研 stage；科研进度必须读取登记的 Obsidian Current State。
'@

$files["registry_entry.yaml"] = @'
# Manually merge the block below into research_os/project_registry.yaml under `projects:`.
# new_project.ps1 never edits the registry itself. Review every path before merging.
# - project_id: "__PROJECT_ID__"
#   name: "__PROJECT_NAME__"
#   alias: "__ALIAS__"
#   status: "active"
#   routing_stage_snapshot: "p0_adapter_created"
#   routing_state_authoritative: false
#   config: "__CONTROL_PLANE__/projects/__PROJECT_ID__/project.yaml"
#   obsidian:
#     vault_root: "__VAULT_ROOT__"
#     project_home: "TODO: registered Obsidian Current State path"
#     project_hub: "TODO: registered Obsidian project hub path"
#     legacy_entry: "TODO: optional legacy project entry"
#     question_hub: "TODO: registered Obsidian question hub path"
#     decision_record: "TODO: canonical Decision Record path"
#     analysis_runs: "TODO: registered Obsidian analysis-runs root"
#     findings: "TODO: registered Obsidian findings root"
#     workflow: "TODO: registered Obsidian AI workflow protocol"
#   code:
#     git_repo: "__CONTROL_PLANE__"
#     git_status: "resolve repository root, HEAD and remotes at runtime"
#     existing_script_root: "TODO: actual script root if one exists"
#     project_adapter_root: "__PROJECT_ADAPTER_ROOT__"
#   artifacts:
#     local_sync_root: "TODO: user-owned sync root"
#     project_local_path: "TODO: user-owned project sync path"
#     remote_path: "TODO: user-owned remote project path"
#     status: "not_created_pending_review"
#   communication:
#     local_sync_root: "TODO: user-owned communication sync root"
#     project_local_path: "TODO: user-owned communication project path"
#     remote_path: "TODO: user-owned remote communication path"
#     status: "not_created_pending_review"
'@

$files["configs\qc.yaml"] = @'
config_version: "0.1"
status: "not_frozen"
purpose: "Placeholder only. Do not treat this as an approved QC gate."
source_of_truth: "Obsidian Decision Record and analysis-run"
parameters: {}
notes:
  - "Record sample, animal, section, cell and replicate units explicitly before a new run."
  - "Do not silently change a previously frozen QC boundary."
'@

$files["configs\cnmf.yaml"] = @'
config_version: "0.1"
status: "not_frozen"
purpose: "Placeholder only. Do not run a factorization from this file until an Obsidian design freeze supplies parameters."
source_of_truth: "Obsidian Decision Record and analysis-run"
parameters: {}
notes:
  - "Frozen K and program naming must be read from the registered evidence record."
  - "P0 does not authorize a new factorization fit or a K/TopN grid."
'@

$files["runs\README.md"] = @'
# runs/

每个实际 analysis-run 在这里留下轻量机器旁车（minimal provenance sidecar 或 run manifest），不放大结果文件。

- 生成器：`research_os/scripts/new_run_manifest.ps1`（默认打印 JSON；显式 `-OutputPath` 才写文件）。
- 科学正文仍写在 Obsidian analysis-run；本目录不创建第二个科学记录。
'@

$files["scripts\README.md"] = @'
# scripts/

项目级脚本的说明或薄封装入口。P0 阶段优先复用 Obsidian 已登记的脚本根；不要把现有脚本复制进来形成第二份代码。
'@

$files["src\README.md"] = @'
# src/

指向实际代码仓库或脚本根的说明，不复制旧代码、不放数据。
'@

$replacements = @{
    "__PROJECT_ID__" = $ProjectId
    "__PROJECT_NAME__" = $ProjectName
    "__ALIAS__" = $Alias
    "__VAULT_ROOT__" = $vaultRoot
    "__CONTROL_PLANE__" = $ResearchOsRoot.Replace('\', '/').TrimEnd('/')
    "__PROJECT_ADAPTER_ROOT__" = $targetRoot.Replace('\', '/').TrimEnd('/')
}

$results = @()
foreach ($relativePath in $files.Keys) {
    $content = $files[$relativePath]
    foreach ($key in $replacements.Keys) {
        $content = $content.Replace($key, $replacements[$key])
    }
    $targetPath = Join-Path $targetRoot $relativePath
    $results += [PSCustomObject]@{
        Path = $targetPath
        Bytes = [System.Text.Encoding]::UTF8.GetByteCount($content)
    }
    if (-not $Apply) {
        Write-Output ("[DRY-RUN] would create: {0} ({1} bytes)" -f $targetPath, [System.Text.Encoding]::UTF8.GetByteCount($content))
    }
}

if (-not $Apply) {
    Write-Output ("[DRY-RUN] no files were written. Re-run with -Apply after review. Registry/Obsidian/NAS were not touched.")
    exit 0
}

New-Item -ItemType Directory -Path $configDir -Force | Out-Null
New-Item -ItemType Directory -Path $runsDir -Force | Out-Null
New-Item -ItemType Directory -Path $scriptsDir -Force | Out-Null
New-Item -ItemType Directory -Path $srcDir -Force | Out-Null

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
foreach ($relativePath in $files.Keys) {
    $content = $files[$relativePath]
    foreach ($key in $replacements.Keys) {
        $content = $content.Replace($key, $replacements[$key])
    }
    $targetPath = Join-Path $targetRoot $relativePath
    [System.IO.File]::WriteAllText($targetPath, $content, $utf8NoBom)
    Write-Output ("[APPLY] created: {0}" -f $targetPath)
}

Write-Output ("[APPLY] project adapter created under {0}" -f $targetRoot)
Write-Output "[NEXT] 1) review and merge projects/$ProjectId/registry_entry.yaml into project_registry.yaml; 2) fill TODO authority paths in project.yaml; 3) obtain user-approved Amber work package before creating NAS project directories."
exit 0
