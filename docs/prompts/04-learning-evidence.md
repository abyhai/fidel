# Phase 04 — Shared learning session and evidence

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Define versioned LearningSession, LearningActivity, LearningAttempt, LearningSkill, AssistanceLevel, AssessmentResult, SessionCompletion and CurriculumItemReference. Record unique attempt/session/learner/item IDs, skill, activity, correctness, assistance, attempt number, timestamp and curriculum version. Implement lifecycle, idempotency, transactions, retries, retention, repository contracts and migration without fabricated history. Integrate Detective, Train, personalized practice and Word Builder; separate exploration.

## Acceptance criteria
Existing aggregates survive migration; duplicate taps do not inflate evidence; wrong attempts retained; hints/retries not independent; deletion cascades; learner switch cannot misattribute; reports distinguish skills; migration/integration/widget tests.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
