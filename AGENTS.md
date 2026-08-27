# Research OS public-edition agent rules

This repository is an engineering control plane and reference implementation. It is not the scientific source of truth for any user's project.

## Stable authority boundary

- Actual data and reproducible runs outrank notes, dashboards and AI summaries.
- Canonical scientific Current State, Decisions, findings and claims belong in the user's own vault or project system, not this repository.
- Project adapters contain paths and machine-readable contracts; they do not become a second scientific state.
- AI-generated scientific content remains draft/pending review until a human approves it.
- Learning scores may generate suggestions, but only the user may schedule review or declare mastery.

## Execution boundary

- Read-only review and tests may run directly.
- Local, reversible changes inside this repository may be implemented and verified.
- External publication, permissions, credentials, destructive actions, expensive computation and writes to a real vault/NAS require explicit user authorization.
- Preserve dry-run defaults and fail closed on ambiguous project selection or unsupported gate syntax.

## Public repository hygiene

- Use only synthetic examples.
- Never commit personal absolute paths, credentials, private server identifiers, unpublished data or internal handoffs.
- Do not add generated `status_panel.html`, logs, temporary test roots, receipts or runtime state.
