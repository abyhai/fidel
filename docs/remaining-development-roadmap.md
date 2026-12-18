# Remaining development requirements and roadmap

Audited baseline 2026-12-17: main `061a49fccc2854ea723567da1bc6d2bea0f864cd` includes the redesign and merged PR22 playbook. Local Flutter analysis and all 53 tests pass; the non-writing format check reports 25 older files requiring formatting. PR21 is an unexecuted manual artifact-generation proposal, not imported wrappers; supersede it through the audited Phase02 plan. Bundled fonts/licenses, original mascot/scenery, retained responsive navigation, 231 glyphs, basic matching/train/word building (8 words), SQLite profiles/progress, matching practice/report, entitlement policy and the lockfile already exist. Preserve them. Permanent native/web configuration, approved audio, complete localization and device/release evidence remain incomplete. See the [current audit](current-implementation-audit.md) and [implementation status](implementation-status.md) for exact source, CI and validation boundaries.

Use AGENTS.md first, then one phase prompt at a time. Reconcile PR21 rather than blindly merge. Prioritize browser preview, native baseline, learning journey and shared evidence before game expansion. P0 phases 00–02; P1 03–14; P2 15; 16–19 mandatory before relevant commercial release. Track acceptance evidence, not arbitrary completion percentages.

Phases 00–04 are accepted through [PR #30](https://github.com/abyhai/fidel/pull/30), with all six exact-head checks, 253 native/149 each browser tests, full game/report/offline smokes and 3/3 iOS tests passed. The Phase 05 reference foundation remains partial. Shared offline audio and a pure game framework are the current engineering slices. Owner-approved IDs, OS-managed backups and 90-day detail retention are [recorded](privacy-decisions.md). Reviewed educational/audio and commercial/release gates remain separate.

- [x] [Phase 00 — Repository reconciliation and technical audit](prompts/00-repository-audit.md)
- [x] [Phase 01 — Actual Flutter browser preview](prompts/01-browser-preview.md)
- [x] [Phase 02 — Permanent native configuration and reproducible builds](prompts/02-native-configuration.md)
- [x] [Phase 03 — Onboarding and continuous learning](prompts/03-learning-journey.md)
- [x] [Phase 04 — Shared learning session and evidence](prompts/04-learning-evidence.md) — accepted through PRs #28/#29/#30; [full evidence](game-learning-evidence.md).
- [ ] [Phase 05 — Curriculum and Fidel intelligence](prompts/05-fidel-intelligence.md) — [reference/validation foundation](curriculum-foundation.md) merged in PR #27; educational content, approvals and remaining intelligence features still required.
- [ ] [Phase 06 — Native Amharic pronunciation](prompts/06-audio-engine.md) — [shared service/manifest foundation](offline-audio-service.md) accepted in #32 after 316 native/211 each browser tests and six checks. Approved recordings and actual device playback remain gated.
- [x] [Phase 07 — Extensible educational game framework](prompts/07-game-framework.md) — Accepted in [PR #40](https://github.com/abyhai/fidel/pull/40), merged as `2ffc20609d4aedca48ec45df28446c55cc36661b`, after all six exact-head checks: 531 native tests, 277 each in Chrome/Edge with full activity/switch/offline walkthroughs, Android build and 3/3 iOS tests. Premium UI and existing local data are preserved. HTML ChoiceChip selected-state ARIA and physical-device/human accessibility QA remain documented limitations.
- [ ] [Phase 08 — Complete educational game collection](prompts/08-educational-games.md) — started; [focused handoff](phase-08-handoff.md), Balloon visual foundation merged in PR #42; playable integration and remaining games pending.
- [ ] [Phase 09 — Reading Academy and Story Forest](prompts/09-reading-academy.md) — [catalog/reader slice](reading-academy.md) merged in PR #43; [focused handoff](phase-09-handoff.md). Reviewed content, audio, comprehension, sequencing and assessed reading remain outstanding.
- [ ] [Phase 10 — Adaptive learning and mastery](prompts/10-adaptive-learning.md) — [engineering merged](adaptive-learning.md) in #44/[#45](https://github.com/abyhai/fidel/pull/45): durable summaries, daily/practice plans, recovery, hint offers and reviewed-policy gates. All six exact-head checks passed. Human educational threshold/prerequisite/pair/wording review and physical-device acceptance remain; [handoff](phase-10-handoff.md).
- [ ] [Phase 11 — Adventure quests and motivation](prompts/11-adventure-quests.md) — [engineering implemented](adventure-quests.md): optional daily quests, original Treasure Island/map, actual completion-derived stars/badges/collectibles and restart-safe local progress. [Validation/handoff](phase-11-handoff.md); Merged in [PR #46](https://github.com/abyhai/fidel/pull/46) as `a87b85e10beb5e491395b6397dcba88513657130` after all six exact-head checks; human/device QA remains.
- [ ] [Phase 12 — Premium UI/UX refinement](prompts/12-premium-ui-ux.md) — [accessible refinement](phase-12-refinement.md): checked choice controls, hidden-tab focus exclusion, safe large-text/landscape status panels and actual captures; device/human review remains.
- [ ] [Phase 13 — Parent and Teacher Academy](prompts/13-parent-teacher-academy.md) — [Family slice](phase-13-family-tools.md): varied gate, age editing, actual weekly/target evidence and atomic summary backup; [teacher reference/printable sheet slice](phase-13-teacher-tools.md) implemented; reviewed placement/lessons and human/device validation remain.
- [ ] [Phase 14 — Complete bilingual localization](prompts/14-localization.md)
- [ ] [Phase 15 — Content management and expansion](prompts/15-content-management.md)
- [ ] [Phase 16 — Lifetime purchase integration](prompts/16-lifetime-purchase.md)
- [ ] [Phase 17 — Privacy, security and child safety](prompts/17-privacy-security.md)
- [ ] [Phase 18 — Comprehensive QA and family beta](prompts/18-quality-assurance.md)
- [ ] [Phase 19 — Commercial release preparation](prompts/19-commercial-release.md)

## Reusable prompts
See [agent workflow prompts](prompts/agent-workflows.md). Update implementation-status.md with exact commits, evidence, blockers and next phase after every milestone.
