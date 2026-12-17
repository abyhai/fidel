# Phase 16 — Lifetime purchase integration

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Preserve entitlement/gateway abstractions. Owner approves paid download vs free sample+nonconsumable, price and identifiers. Official store adapters, localized price, cancel/pending/interrupted flows, trusted verification, acknowledge/complete, restore, refunds/revocation/account changes, secure offline cache and parent-facing UI. Distinguish verification failure from no entitlement.

## Acceptance criteria
Sandbox purchase/restore/refund tests; no untrusted Boolean or callback grants access; no production credentials/billing; no unsupported cross-platform transfer promises; report unavailable sandbox dependencies.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
