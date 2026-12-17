# Phase 06 — Native Amharic pronunciation

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Create versioned manifest and recording script for glyphs, words, instructions, phrases, sentences and stories; require native-speaker review, rights and consent. Implement reusable offline audio service, replay/stop/interruption/lifecycle/disposal, separate narration/effects/music, volume/mute, no overlap, missing asset states and browser support. Validate paths and formats; gate audio games on approved recordings.

## Acceptance criteria
Approved recordings play offline on devices; rapid taps and route changes safe; missing assets do not crash; no unverified synthesized pronunciation represented as approved; report recording dependency if unavailable.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
