# Phase 02 — Permanent native configuration and reproducible builds

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Review pinned SDK and existing pubspec.lock; commit reviewed Android/iOS wrappers if absent; remove machine paths, caches and secrets; configure icons, splash, display name, OS minimums and orientations; review provisional identifiers; update bootstrap and CI to use committed wrappers and enforce lockfile; document environments, signing and version policy.

## Acceptance criteria
Clean checkout resolves dependencies reproducibly; analyze/test, Android debug and iOS simulator builds pass; no secrets or store submission; owner approves final identifiers.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
