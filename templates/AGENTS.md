# Research OS project instructions

> **Engineering reference template only.** The active root/project `AGENTS.md` files are authoritative for this workspace. Copy and adapt this text only when a new project is explicitly created; do not use it to bypass root governance.

Before using this template, read the user's vault-level constitution and the Research OS root `AGENTS.md`. Keep current Stage, Decision state, blockers and next action out of generated project instructions.

## Before work

1. Read the project `project.yaml` and resolve the `project_id` in `project_registry.yaml`.
2. Read the registered Obsidian Project Home / Current State and the latest relevant Decision Record.
3. Read the relevant analysis-run or finding note before touching a result.
4. Inspect the code/script status. Do not assume the vault's empty `.git` directory is a usable Git repository.
5. Run the health check in its default read-only mode.

## Authority and evidence

- Scientific questions, hypotheses, current state, evidence boundaries, and decisions live in Obsidian.
- Code, parameters, and version information live in the explicitly recorded code root or Git repository.
- Large figures, tables, manuscript files, and presentation artifacts belong in the approved NAS artifact path.
- Raw mentor feedback belongs in the communication path; after review, distill it into a Decision Record and the Project Home.
- AI chat is not an authority source.

## Do not

- Do not move, rename, delete, or overwrite existing data or frozen artifacts without an explicit apply step.
- Do not create another Synology Drive task as part of a project setup.
- Do not commit raw data, large result directories, credentials, or runtime environments to Git.
- Do not silently change a frozen K, gene set, QC gate, sample unit, or statistical unit.
- Do not turn a module/program, correlation, pooled result, literature relation, or candidate analogue into a cell identity, binding, causality, communication, synergy, or active mechanism claim.
- Do not treat a local sync folder as a real-time database or as proof that remote propagation has completed.

## After work

1. Validate the changed files and preserve existing user edits.
2. Write a Run Manifest for an actual analysis execution; manifests store provenance, not giant outputs.
3. Record the script/config, input and output locations, status, uncertainties, and next action.
4. Put large artifacts only in the approved NAS artifact layout after the path has been reviewed.
5. Update Obsidian evidence/finding/Current State only when a real, reviewed state change occurred.

The default sequence is:

```text
PLAN -> DRY RUN -> VERIFY -> APPLY
```

P0 scripts implement only the first three stages. An apply operation must be explicit and separately reviewed.
