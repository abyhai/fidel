# Phase 15 — Content management and expansion

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Version curriculum packages for glyphs, rules, exceptions, vocabulary, images, audio, reading, questions, game config, translations, prerequisites and provenance. Local editor/CLI for draft/edit/preview/review/approve/reject/version/import/export. Evaluate separate Next.js/Supabase admin only with approval; separate learner data. Validate schema, references, assets, compatibility and review state; rollback; no executable downloaded content.

## Acceptance criteria
Authorized maintainer adds reviewed lesson without Flutter code changes; invalid packages rejected; stable progress references; offline known-good package.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
