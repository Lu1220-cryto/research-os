# Codex-agy collaboration contract

## Task brief

Every delegation states `objective`, `mode`, allowed reads/writes/commands/network, curated context, non-goals, observable acceptance criteria, and required evidence, limitations, changes, and verification fields.

## Persistent authority

- Obsidian owns scientific Current State, Decisions, findings, review state, and the unique project next action.
- Research OS owns engineering paths, manifests, tests, checkpoints, and handoffs.
- Codex is the coordinator and canonical-state integrator for this workflow.
- agy is a worker or discussant. It does not approve its own work, update canonical state, decide learning mastery, or expand the work package.

## Review and inspiration

Provide the smallest sufficient UTF-8 context bundle. Require assumptions and uncertainties to be explicit. For ideas, request novelty plus a minimum falsification test; do not reward quantity alone. For research, require sources or mark claims as unverified.

## Bounded implementation

Use only an isolated workspace whose path contains `.codex-agy-workspaces` or `tests\tmp\codex-agy`. The user must have authorized the underlying work package. Codex owns final diff review, tests, integration, and handoff. No credentials, external publication, destructive action, canonical scientific writes, NAS changes, or further delegation are allowed unless separately authorized.

## Stop conditions

Stop for missing authentication, an unavailable credential context, permission denial, timeout, invalid structured output, missing required evidence, scope conflict, or an unavailable authoritative input. `AUTH_CONTEXT_UNAVAILABLE` means the invoking sandbox could not access the existing user credential store; it is not evidence that the device is logged out. Verify in the real user context before asking for OAuth, and never request passwords, tokens, or authorization codes. Do not silently substitute a model, source, path, or task. Keep at most two substantive agy turns for one delegation unless the user requests an extended discussion.
