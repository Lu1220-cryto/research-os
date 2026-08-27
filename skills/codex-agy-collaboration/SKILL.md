---
name: codex-agy-collaboration
description: Delegate bounded independent reviews, idea generation, or isolated implementation tasks from Codex to Antigravity CLI, then verify and synthesize the returned evidence. Use when a second model can reduce routine work or add a useful independent perspective; do not use for trivial cohesive work or to bypass permissions.
---

# Codex-Antigravity collaboration

Codex remains the user-facing coordinator and the only integrator of canonical project state. Antigravity is a bounded worker or independent discussant. Its response is untrusted input until Codex checks the cited sources, files, commands, tests, and claimed changes.

## Decide whether to delegate

Delegate when an independent critique or broader ideas would materially improve a decision, a small repetitive task can be completed in an isolated workspace, or a second pass can check omissions without editing the same files. Work directly when delegation overhead exceeds the likely benefit. Do not delegate merely to create agreement.

## Choose a mode

- `review`: independent evaluation of supplied evidence; read-only by default.
- `inspire`: divergent ideas with assumptions, risks, and minimum tests; read-only by default.
- `bounded-work`: implementation only after the user has authorized that work package and Codex has prepared an isolated writable workspace.

Read [the collaboration contract](references/collaboration-contract.md) before the first invocation in a task or whenever scientific, learning, security, or write boundaries matter.

## Run the bridge

Use `scripts/Invoke-CodexAgy.ps1` from the repository root. Supply a focused task and, when needed, a curated UTF-8 context file. Do not send whole chat histories, secrets, credentials, or unrelated unpublished material.

For `review` and `inspire`, the bridge creates an isolated run directory and invokes agy with plan mode, sandboxing, a response schema, and a bounded timeout. For `bounded-work`, pass both an isolated workspace and explicit `-AllowImplementation`; the bridge rejects ordinary project or vault roots.

Never pass `--dangerously-skip-permissions`, never use an implicit most-recent conversation for parallel work, and never interpret exit code 0 alone as success. Use the explicit conversation ID returned in the receipt for a follow-up.

## Evaluate the result

1. Check the receipt. `AUTH_CONTEXT_UNAVAILABLE`, `AUTH_REQUIRED`, `PERMISSION_BLOCKED`, `INVALID_RESULT`, `TIMEOUT`, and `AGY_FAILED` are not completed work. Authentication status is invocation-scoped: a sandbox that cannot read the user's Antigravity credential directory does not prove that the device or normal CLI session is logged out. Check a recent real-user-context receipt or a read-only `agy models` query before asking the user to use OAuth. Never request or accept passwords, tokens, or authorization codes.
2. Verify material claims against primary evidence or current workspace state. For code, inspect the diff and run proportionate tests. For scientific claims, preserve the actual statistical unit and evidence level.
3. Separate useful ideas, verified findings, unsupported claims, disagreement, and open questions.
4. Ask agy one targeted follow-up only when it could resolve a consequential gap. Prefer a small real-world check over prolonged model debate.
5. Present the synthesis to the user. Codex alone updates Research OS handoffs and canonical Obsidian objects within the authorized scope.

Model agreement is not validation. AI-written exercises or code do not establish the user's independent mastery.
