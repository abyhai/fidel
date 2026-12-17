# Remaining development requirements and roadmap

Audited baseline 2026-12-17: main `061a49fccc2854ea723567da1bc6d2bea0f864cd` includes the redesign and merged PR22 playbook. Local Flutter analysis and all 53 tests pass; the non-writing format check reports 25 older files requiring formatting. PR21 is an unexecuted manual artifact-generation proposal, not imported wrappers; supersede it through the audited Phase02 plan. Bundled fonts/licenses, original mascot/scenery, retained responsive navigation, 231 glyphs, basic matching/train/word building (8 words), SQLite profiles/progress, matching practice/report, entitlement policy and the lockfile already exist. Preserve them. Permanent native/web configuration, approved audio, complete localization and device/release evidence remain incomplete. See the [current audit](current-implementation-audit.md) and [implementation status](implementation-status.md) for exact source, CI and validation boundaries.

Use AGENTS.md first, then one phase prompt at a time. Reconcile PR21 rather than blindly merge. Prioritize browser preview, native baseline, learning journey and shared evidence before game expansion. P0 phases 00–02; P1 03–14; P2 15; 16–19 mandatory before relevant commercial release. Track acceptance evidence, not arbitrary completion percentages.

Phase 00 merged in [PR #23](https://github.com/abyhai/fidel/pull/23); PR #21 was closed as superseded. Phase 01 now supplies the committed Flutter browser target, transactional IndexedDB, shared contracts and scoped offline caching. Local validation: 70 native tests, 31 browser tests per Chrome/Edge, 26 Node tests, both web builds and actual navigation/refresh/origin-stopped offline smoke pass; see [browser evidence](browser-preview.md). Its PR must pass exact-head CI before merge. Phase 02 uses the owner's approved `com.fidelkids.app` identifiers for both platforms. Detailed-history retention has been requested for Phase 04; that privacy decision remains pending.

- [x] [Phase 00 — Repository reconciliation and technical audit](prompts/00-repository-audit.md)
- [x] [Phase 01 — Actual Flutter browser preview](prompts/01-browser-preview.md)
- [ ] [Phase 02 — Permanent native configuration and reproducible builds](prompts/02-native-configuration.md)
- [ ] [Phase 03 — Onboarding and continuous learning](prompts/03-learning-journey.md)
- [ ] [Phase 04 — Shared learning session and evidence](prompts/04-learning-evidence.md)
- [ ] [Phase 05 — Curriculum and Fidel intelligence](prompts/05-fidel-intelligence.md)
- [ ] [Phase 06 — Native Amharic pronunciation](prompts/06-audio-engine.md)
- [ ] [Phase 07 — Extensible educational game framework](prompts/07-game-framework.md)
- [ ] [Phase 08 — Complete educational game collection](prompts/08-educational-games.md)
- [ ] [Phase 09 — Reading Academy and Story Forest](prompts/09-reading-academy.md)
- [ ] [Phase 10 — Adaptive learning and mastery](prompts/10-adaptive-learning.md)
- [ ] [Phase 11 — Adventure quests and motivation](prompts/11-adventure-quests.md)
- [ ] [Phase 12 — Premium UI/UX refinement](prompts/12-premium-ui-ux.md)
- [ ] [Phase 13 — Parent and Teacher Academy](prompts/13-parent-teacher-academy.md)
- [ ] [Phase 14 — Complete bilingual localization](prompts/14-localization.md)
- [ ] [Phase 15 — Content management and expansion](prompts/15-content-management.md)
- [ ] [Phase 16 — Lifetime purchase integration](prompts/16-lifetime-purchase.md)
- [ ] [Phase 17 — Privacy, security and child safety](prompts/17-privacy-security.md)
- [ ] [Phase 18 — Comprehensive QA and family beta](prompts/18-quality-assurance.md)
- [ ] [Phase 19 — Commercial release preparation](prompts/19-commercial-release.md)

## Reusable prompts
See [agent workflow prompts](prompts/agent-workflows.md). Update implementation-status.md with exact commits, evidence, blockers and next phase after every milestone.
