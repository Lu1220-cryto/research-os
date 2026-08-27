# Research OS architecture

Research OS coordinates AI-assisted research and deliberate learning without turning chat history into a database.

## Six planes

```mermaid
flowchart LR
    Q[Questions and hypotheses] --> K[Knowledge plane]
    K --> P[Action and learning plane]
    P --> E[Execution plane]
    E --> A[Asset plane]
    A --> K
    K --> R[Human review plane]
    O[Observability plane] --> K
    O --> P
    O --> E
    O --> A
```

### Knowledge plane

Stores canonical scientific state, decisions, evidence, findings, limitations and the unique next action. Obsidian is a convenient implementation, but the contract does not require it.

### Action and learning plane

Projects the smallest executable next action. Learning uses a flexible four-P0 pool, pull-based sessions, user feedback, explicit review decisions and explicit pool closure.

### Execution plane

Stores project adapters, schemas, work packages, execution gates, run manifests, scripts and tests. Execution records do not silently upgrade scientific claims.

### Asset plane

Distinguishes the authoritative local source, a synchronized copy and optional remote visibility. A sync PASS proves propagation only.

### Human review plane

The user controls project priority, approval, review scheduling and destructive actions. Mentors and reviewers contribute domain judgement. AI can propose and audit but cannot approve itself.

### Observability plane

Provides health checks, a static status panel and handoff documents. Every dashboard is a projection; source files remain authoritative.

## Bounded autonomy

- **Green:** read-only inspection, tests, dry runs and reversible local engineering work.
- **Amber:** one explicit approval for a bounded package such as a real vault write, compute run, asset propagation or remote creation.
- **Red:** immediate confirmation before destructive operations, credential/permission changes or publication of sensitive material.

## Evidence boundary

- Replication is defined by the study design, not the number of cells or observations.
- Correlation, enrichment, module scores and co-expression do not by themselves prove identity, causality, binding, communication or therapeutic effect.
- Missing source text, sample metadata or design conditions remain unknown rather than being filled from general knowledge.
- An engineering test proves only its named engineering invariant.

## Adoption criterion

The system should be judged by reduced recovery time, fewer lost decisions, reproducible outputs, independent closed-book performance and real research deliverables—not by the number of dashboards or forms.
