# Phase 07 — Extensible educational game framework

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Define GameDefinition, registry, configuration, session, question generator, difficulty, hints, evaluator, result and evidence recorder. Migrate existing engines incrementally. Share age-specific choices/length, curriculum selection, feedback, progress, pause/restart/exit, completion, offline and accessibility. Inject seeded randomness; evaluate Flame only if necessary.

## Acceptance criteria
New game registers without unrelated changes; existing games remain functional and record appropriate evidence; deterministic tests; developer guide.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
