# Research OS

Research OS is a Windows-first, Obsidian-friendly reference implementation for running long-lived research and learning workflows with AI assistants without making chat history the source of truth.

It combines six planes:

1. **Knowledge** — canonical scientific state, decisions, findings, evidence and limitations in Obsidian.
2. **Action** — a lightweight Today view plus flexible pull-based learning sessions.
3. **Execution** — project adapters, work-package gates, run manifests and reproducibility sidecars.
4. **Assets** — explicit local/sync/remote roles for reviewed figures, tables, manuscripts and presentations.
5. **Review** — user, mentor and AI review with evidence-proportional claims.
6. **Observability** — health checks, a static status panel and handoff documents.

The system is intentionally local-first. It does not upload data, run a background agent queue, store credentials, or infer scientific approval or learning mastery.

## What is included

- JSON Schemas for projects, work packages, execution gates, run manifests, provenance and claim/evidence records;
- PowerShell tools for project scaffolding, inbox preview, gate checks, run manifests, artifact verification and a static status panel;
- an optional Codex-to-Antigravity collaboration bridge with bounded modes and structured receipts;
- an Obsidian vault template containing flexible on-demand learning sessions, review decisions and explicit week closure;
- deterministic regression tests for the learning loop, work-package gates and collaboration bridge;
- a fully synthetic `DEMO_PROJECT` adapter.

## What is deliberately excluded

- real research projects, scientific results, datasets and accessions;
- personal Obsidian notes, live Current State files and internal handoffs;
- NAS addresses, QuickConnect IDs, credentials, tokens and session IDs;
- generated dashboards, logs, runtime receipts and temporary files;
- the private development repository history.

## Quick start

Requirements:

- Windows 10/11;
- PowerShell 5.1 or PowerShell 7;
- Git;
- Obsidian is optional but recommended for the vault template.

Clone the repository and run the read-only health check:

```powershell
git clone https://github.com/Lu1220-cryto/research-os.git
cd research-os
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\health_check.ps1
```

Generate the static status panel:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_status_panel.ps1
Start-Process .\status_panel.html
```

To try the learning workflow, open `vault-template` as a temporary Obsidian vault or copy its contents into a test vault. Do not merge it into an important vault before reviewing the paths and templates.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\vault-template\00_Learning\Automation\New-LearningDay.ps1" -VaultRoot ".\vault-template"
```

The command above is a dry run by default. Add `-Apply` only after reviewing the proposed session.

## Core invariants

- Scientific truth stays in actual data, reproducible runs and reviewed scientific objects—not dashboards or chat summaries.
- AI-generated scientific text remains a draft until a human reviews it.
- Cells, nuclei, spots or repeated measurements are not biological replicates.
- Engineering `PASS` proves only the engineering gate that was tested.
- A completed learning session is an attempt, not proof of mastery.
- Review scheduling, P0 pass/rollover decisions and destructive actions remain user-controlled.
- Sync is propagation, not an independent backup and not scientific approval.

## Flexible learning loop

The weekly card is a four-P0 capacity pool, not a rigid Monday-to-Sunday timetable.

```text
open four-P0 pool
  -> pull one session on demand
  -> learn and record feedback
  -> user decides schedule / no-review / defer
  -> pull another session or rest
  -> explicitly close the pool with evidence
  -> create the next pool
```

Busy days are neutral `Rest / Standby`. An unfinished session is resumed rather than copied to a new day. Multiple sessions on one day receive independent IDs, and their review items cannot overwrite one another.

## Repository layout

```text
.project/                 public demo system state
docs/                     architecture and workflow contracts
examples/DEMO_PROJECT/    synthetic project adapter
schemas/                  machine-readable contracts
scripts/                  control-plane tools
skills/                   optional AI collaboration skill source
templates/                generic sidecars and adapter templates
tests/                    deterministic regression suites
vault-template/           Obsidian learning/action template
```

## Project status

This public repository is a sanitized reference edition derived from a locally validated system. It is not a hosted SaaS product, a laboratory information-management system, a clinical tool or an autonomous scientific decision maker.

See [ARCHITECTURE.md](ARCHITECTURE.md), [SECURITY.md](SECURITY.md) and [CONTRIBUTING.md](CONTRIBUTING.md) before adapting it to real projects.

## License

MIT License. See [LICENSE](LICENSE).
