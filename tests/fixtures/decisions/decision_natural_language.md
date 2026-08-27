---
type: decision
status: approved
review_state: pending-review
created: 2026-08-15
updated: 2026-08-15
decision_question: Test fixture: natural-language gate must never be inferred as pass.
decision_state: approved
chosen_option: approve-by-prose
blocked_by:
  - explicit user review of the prose
activation_condition:
  - 用户明确选择某选项
tags:
  - decision
  - test-fixture
---

# Natural-language gate fixture

This Decision has no execution_gate block. gate_check.ps1 must return BLOCK: UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX and must not read the prose to infer a pass.
