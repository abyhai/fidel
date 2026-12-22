# Implementation status

The owner authorized integrating the post-Phase11 review stack with the
[responsive adventure layout](adventure-map-layout.md). The earlier accepted
main baseline was `a87b85e10beb5e491395b6397dcba88513657130`.
[Exact source SHAs, validation and blockers](phases-12-19-handoff.md) preserve
the distinction between engineering integration and release acceptance.

Phases 00–04 are accepted through PRs #23/#24/#25/#26/#28/#29/[#30](https://github.com/abyhai/fidel/pull/30). The earlier framework foundation was `a9acee69fa1d79a7f3c185b78dd4d34ef83617c5`, including audio #32, framework #31, all four consumers #33/#36, explicit lifecycle API #35, browser guidance #34, visible controls #37 and live registry discovery #38. The Phase 05 reference foundation merged in #27; educational approval remains separate. OS-managed backups and 90-day detailed history followed by summaries are [owner-approved](privacy-decisions.md). Accepted in [PR #40](https://github.com/abyhai/fidel/pull/40), merged as `2ffc20609d4aedca48ec45df28446c55cc36661b`, after all six exact-head checks: 531 native tests, 277 each in Chrome/Edge with full activity/switch/offline walkthroughs, Android build and 3/3 iOS tests. Premium UI and existing local data are preserved. HTML ChoiceChip selected-state ARIA and physical-device/human accessibility QA remain documented limitations. Completion records acceptance, not a release-readiness percentage.

| Phase | Status | Implemented scope / remaining acceptance | Evidence |
| --- | --- | --- | --- |
| 00 | Complete | Fresh inventory, baseline, UI inspection and PR #21 supersession decision; delivered through the audit PR. No app migration. | [Audit](current-implementation-audit.md), [baseline results](evidence/phase-00/baseline-results.json) |
| 01 | Complete | Actual browser target, validated transactional IndexedDB, native preservation and scoped offline caching. Local/source review and all six exact-head CI checks passed; PR #24 merged. No public deployment. | [Browser evidence](browser-preview.md), [merged PR #24](https://github.com/abyhai/fidel/pull/24) |
| 02 | Complete | Permanent projects, approved IDs/policy, branding, real Mac lock and reproducible CI. Local 113 native/39 Node tests; all six current checks, 3/3 hosted iOS tests and clean-source gate passed. PR #25 merged. Physical/release QA remain later phases. | [Native configuration](native-configuration.md), [final CI](evidence/phase-02/approved-final/ci-checks.json) |
| 03 | Complete | Bilingual character-led setup, preferences, migrations, Home and recovery preserved through reconciliation; 175 native/104 each browser tests and all six exact-head checks pass, including 3/3 iOS tests. PR #26 merged; rebuilt preview visibly loaded in Chrome. | [Journey](learning-journey.md), [merged CI](evidence/phase-03/merged-ci.json), [PR #26](https://github.com/abyhai/fidel/pull/26) |
| 04 | Complete | Models/adapters/game integration merged in PRs #28/#29/#30 after all six exact-head checks. Current CI passes 253 native/149 each browser tests, both full four-game/report/offline smokes and 3/3 iOS tests; local analysis/115-file format/39 Node guards and inspected captures pass. | [Game integration](game-learning-evidence.md), [accepted CI](evidence/phase-04-games/merged-ci.json), [results](evidence/phase-04-games/results.json) |
| 05 | Partial | Existing 33/231/7 reference foundation merged in PR #27 after independent review, local 90 native/51 each browser tests and six exact-head checks. Full educational intelligence/content approvals remain; all 271 bundled records stay draft. | [Curriculum foundation](curriculum-foundation.md), [CI evidence](evidence/phase-05-foundation/ci-checks.json) |
| 06 | Partial | Shared lazy service/transport, review manifest, bundle gate and route/tab/mute/lifecycle ownership accepted in PR #32 after 316 native/211 each browser tests, both full app/offline flows and all six checks including 3/3 iOS tests. No recordings are approved; media/device acceptance remains gated under owner instruction. | [Audio foundation](offline-audio-service.md), [accepted CI](evidence/phase-06/merged-ci.json) |
| 07 | Complete | Framework, all four consumers, controls, registry discovery and coordinated Family/Chooser learner switching accepted through PR #40. 531 native/277 each browser tests, full offline flows and all six checks including 3/3 iOS pass. | [Acceptance trace](game-framework-acceptance.md), [PR #40](https://github.com/abyhai/fidel/pull/40) |
| 08 | Partial | Balloon visual-plan foundation merged in PR #42 after all six exact-head checks; six portable cases and 17 focused local tests pass with clean analysis/159-file formatting. Playable integration remains. Basic Detective, Train and word building work, including repeated glyphs. Remaining/advanced games and approved asset-dependent modes remain. | [Balloon scope and validation](balloon-visual-foundation.md), [word builder tests](../mobile/test/word_builder_test.dart), [game tests](../mobile/test/game_screen_test.dart) |
| 09 | Partial | Catalog/reader slice merged in PR #43: draft provenance/review gates, categories/display controls and guarded offline Story Forest. Eight inherited words/art preserved; no approved passages. Reviewed progression/audio/comprehension, sequencing and assessed reading evidence remain. | [Reading architecture](reading-academy.md), [Phase 09 handoff](phase-09-handoff.md) |
| 10 | Partial | Engineering merged in #44/#45 (`808fa7d`) after six exact-head checks: retained skill summaries, daily/practice plans, recovery/hint offers and reviewed prerequisite/confusion configuration. Legacy data preserved. Production policy remains empty draft; independent educational threshold/policy/translation review and physical-device acceptance remain. | [Adaptive architecture and provisional rules](adaptive-learning.md), [validation/handoff](phase-10-handoff.md) |
| 11 | Partial | Engineering implemented: optional age-sized daily quests, four-world map and original Treasure Island, completion-derived stars/collectibles/badges, companion reactions and restart-safe current-day aggregates. Merged in PR #46 as `a87b85e10beb5e491395b6397dcba88513657130` after all six exact-head checks; human/device QA remains. | [Adventure architecture](adventure-quests.md), [handoff and validation](phase-11-handoff.md) |
| 12 | Partial | Premium bright UI, original art/icons, fonts and responsive/reduced-motion regressions are delivered. Checked Play controls, hidden-tab focus exclusion and scrollable landscape/large-text status panels now have regressions and actual captures; [refinement evidence](phase-12-refinement.md). Physical-device and human accessibility review remains. | [Design gallery](../design/premium-preview.html), [UI evidence](current-implementation-audit.md) |
| 13 | Partial | Profile management, preferences and four distinct activity/skill summaries exist. [Family slice](phase-13-family-tools.md) adds actual weekly/target observations, varied gate, age editing and validated transactional summary copy/paste backup. [Teacher slice](phase-13-teacher-tools.md) adds a draft curriculum browser, provisional per-learner starting points and original printable Ethiopic PDFs with local export. Reviewed placement/lesson policy and device/human validation remain. | [Family area](../mobile/lib/features/profiles/profile_screen.dart), [report](../mobile/lib/features/profiles/learning_report_screen.dart) |
| 14 | Partial | Persistent language and bilingual setup/child helpers exist. [Central catalog and route engineering](bilingual-localization.md) adds the bilingual catalog, strict placeholders/plurals/review checks, localized Family/dialog/semantic copy and retained language changes. Native-speaker and device review remains. | [Strings](../mobile/lib/core/localization/fidel_strings.dart), [journey](learning-journey.md) |
| 15 | Partial | [Shared package schemas and local maintainer CLI](content-packages.md) implement bounded data validation, stable IDs and exact review evidence. [Runtime storage](content-runtime.md) adds transactional activation/recovery/rollback; [gated teacher import/lesson practice](teacher-content-lessons.md) is implemented. Other authored-kind runtime consumers and human/device review remain. | [Content-management requirements](prompts/15-content-management.md) |
| 16 | Blocked | Entitlement policy/contracts exist. Owner selected [free sample plus lifetime unlock](commerce-decisions.md); [parent flow/orchestration](lifetime-purchase-flow.md) is implemented with an explicitly unavailable default gateway. Price, store IDs/sandbox access, official adapters and trusted verification/cache remain pending. | [Entitlement policy](../mobile/lib/core/entitlements/lifetime_entitlement.dart), [gateway](../mobile/lib/core/entitlements/purchase_gateway.dart) |
| 17 | Partial | [Source/dependency/asset and development-binary audit](privacy-security-review.md), redacted browser request checks and factual parent data information are implemented. [SQLite connection hardening](sqlite-connection-safety.md) adds layered safeguards. Current store toolchains and the compatible SQLite3.51.1 follow-up pass native/release checks. Later native maintenance, reviewed disclosures and physical backup/device/legal evidence remain. | [Privacy inventory](privacy-data-inventory.md) |
| 18 | Partial | All 43 real SQLite/UI integration cases pass on Android API35 and iOS18.5; 669 VM/377 each browser regressions and all required Phase18 checks pass. Physical-device, accessibility, educator and supervised beta evidence remain. | [Native QA architecture and matrix](native-integration-qa.md), [QA requirements](prompts/18-quality-assurance.md) |
| 19 | Blocked | API36/Xcode26.3/SDK26.2 builds, 43-case native integration and unsigned AAB/device-app audits pass on the exact toolchain candidate. Signing, content/privacy/commerce/device evidence and owner release approval remain blocked. | [Toolchain and owner package](release-toolchain.md), [release requirements](prompts/19-commercial-release.md) |

## Responsive Home layout follow-up

Owner-requested review on 2026-12-20: learning cards precede progress panels,
with four/two/one-column responsive layouts and a stacked large-text welcome.
Short landscape and large-text layouts use bottom navigation with retained
learning state. Existing direct Little Life shortcuts remain visible on phones.
See [layout evidence and validation boundaries](responsive-home-layout.md).

## Kitchen gallery follow-up

The owner's 2026-12-20 Kitchen screenshot prompted a focused picture-led
gallery: large original dish art, fully tappable cards, Buna's welcome, saved
recipe stickers, readable lock states and companion-led world selectors.
Age-specific play, recipe IDs, 3/6-star thresholds and reward transactions stay
unchanged. See [Kitchen layout evidence](kitchen-layout-refinement.md).

## Private mobile beta preparation

The [mobile store beta runbook](mobile-store-beta.md) tracks the latest
pending design candidate, optional local Android upload signing, iOS 13
deployment configuration and a separate iPad integration job. Signed
artifacts, developer-account access, hosted checks for this change, consent
and physical-device acceptance remain pending. All release gates are unchanged.

## Current results and limitations

- Explicit learner-switch foundation `cfd0183` passes 42 new in-memory SQLite cases, 93 existing lifecycle regressions and 473 native tests on its original base. Combined checkpoint `d6d99549` preserves all three API file hashes and passes 494 native/277 each actual browser tests, analysis, 154-file formatting, offline lock and a normal 41-asset release build. It does not yet register actual game owners or change selection UI; [exact boundaries](learner-switch-coordination.md). Hosted acceptance and actual live integration remain.
- Live catalog checkpoint `6462ee0` passes 452 native/277 each actual browser tests, analysis, 152-file formatting, unchanged offline lock, both 41-asset builds and both complete application/offline flows. Four font-loaded live-menu captures preserve the original hero, custom icons, two-card layout and English/Amharic narrow large-text behavior. Source checkpoint and later documentation-only reconciliation are recorded separately; [exact evidence](evidence/phase-07-discovery/integration/validation-results.json). All six checks passed in PR #38; explicit Family switch integration remains.
- Lifecycle controls source `ed7dc82` passes 431 native tests, clean analysis and 146-file formatting; both 41-asset release builds and actual Chrome/Edge four-game/report/offline flows pass. The 263-test repository/browser suite precedes the final narrow Train key correction; rebuilt full application flows verify that final accessibility fix in both browsers. The source also includes the bundled Ethiopic fallback correction and 24 accurately staged, font-loaded 320px/200% captures. Original failed runs remain recorded. All six checks passed in PR #37; the keyed learner-switch retry limitation is explicitly separate.
- Durable adapter checkpoint `11b2cba` passes 219 native tests, 149 each in actual Chrome/Edge, analysis, 106-file formatting and unchanged enforced offline dependencies. All 13 captured adapter/test hashes match the reconciled candidate; all six checks passed before PR #29 merged. That storage slice adds no game/report consumer; the separate integration was accepted in PR #30 after 253 native tests and six exact-head checks. [Evidence and limits](durable-learning-evidence.md).
- Phase 04's original pure-model checkpoint `6bb8e85` passed 23 focused/113 full native tests, 74 each browser tests, analysis, formatting and enforced lock. It had no production consumers. Subsequent accepted durable adapters and game integration use those types without changing their schema or historical evidence. [Original boundaries](learning-evidence-foundation.md).
- Phase 05 additive checkpoint `6e1ad58` passes 90 native tests, 51 each in actual Chrome/Edge, full analysis, six-file formatting, offline enforced unchanged lock and 26 Node tests. All 271 inherited items remain draft; no lessons, UI/storage changes or new collection. [Exact evidence](curriculum-foundation.md). These results use main as base and are separate from Phase 03's 132-test branch acceptance.
- Flutter 3.27.4 / Dart 3.6.2: Phase 00's 53-test baseline is preserved. Phase 01 originally passed 70 native/31 each browser tests, both release builds and real offline reload. Phase 02 resolved the original formatting debt; the original four-game integration checked 115 Dart files with zero changes, and the controls candidate checks 146. See the [browser record](browser-preview.md) and historical [audit format evidence](evidence/phase-00/format-check.txt).
- All six Phase 01 exact-head checks passed on `8c3da6765b9b93e5e71d70392f182d031bde706d`, then PR #24 merged at `0a8f43a`. Links are in the [browser record](browser-preview.md). Those Android/iOS jobs generated temporary projects; they do not certify the new permanent Phase 02 candidate.
- Current UI was rendered with the committed capture helper into ignored audit artifacts. Existing committed design captures remain the reference. A widget capture is not a physical-device, screen-reader or family-beta result.
- PR #21 had no executed checks and added only a manual generation workflow/review note. It was closed without merge as superseded by the audited Phase 02 plan; its lockfile-missing claim was stale.
- The rebuilt accepted onboarding entry is visibly loaded at `http://127.0.0.1:4873/fidel/`, using IndexedDB separately from mobile SQLite. The earlier 4872 preview and ignored localStorage experiment remain separate; their data is neither cleared nor silently imported. No public deployment is claimed.

## Life-skills play expansion

The [Little Life Adventures requirements and initial slice](little-life-adventures.md)
cover informal kitchen, kindness and technology play alongside existing Fidel
literacy. The merged reward foundation saves unique, learner-specific play stars
in a separate bounded field of the existing summary alongside (not as) assessed
Fidel evidence. Saved stars unlock tiers, survive route exit, and participate
in existing backup/deletion transactions. The kitchen expansion adds six dishes
(nine total), age-specific three/five/six step play, visual counting, chef
milestones and grown-up meal ideas without collecting new child data.
The Kindness Garden expansion adds six original scenes (nine garden missions),
2/3/4 age-sized session lengths, alternative kind responses, contextual branches,
and flower rewards derived from saved flags. Nested ledger v3 keeps previous
v1/v2 sets compatible; no new child data or assessed evidence.
Technology expansion adds six projects (nine total), age-sized visual assembly,
patterns, editable offline robot programs, debugging and digital citizenship.
Home and Play expose direct mascot-led world shortcuts; mobile-first cards
stack at large text. Nested reward v4 extends the bounded ledger without changing
outer summary or storage schemas. Exact-head CI, physical device/family playtest,
reviewed bilingual content and further worlds remain follow-ups.

### PR #70 iOS simulator reliability

The iOS job on the prior PR head `6897e3d` timed out twice in the Flutter
integration step after successful Xcode builds, before the first named test
was reported. [Second attempt](https://github.com/abyhai/fidel/actions/runs/50518592678/attempts/2).
An earlier PR candidate passed the same 44-case native integration suite on
iOS; the timeout alone does not establish the cause or prove app-test failure.
The workflow now runs the three existing XCTest cases without parallel
simulator clones, shuts down their device, and creates a dedicated fresh
iPhone simulator using the reviewed iOS 26.2 runtime. Boot/readiness has its
own bounded step; the original 15-minute Flutter test budget starts only
after readiness. Verbose test output, boot logs and best-effort failure
diagnostics are kept in the existing native artifact. Only the created
integration device is deleted. No test filters, retries, relaxed assertions,
SDK changes or ignored failures are introduced.

Local YAML/bash syntax and mocked device lifecycle/failure propagation
checks passed; the new head still requires real hosted iOS and all other
required checks before integration.

### Word Safari language play

Merged PR #70 is `e023d28d`; all five workflows passed on its exact PR head
`528d926`, including the isolated iOS simulator job. Word Safari adds six
collections, age-specific picture/word selection and contextual sentence
completion, direct 2x2 phone shortcuts, bilingual review and saved
sticker milestones. The nested life-play ledger is now v5 (33 flags);
v1–v4, the outer summary/database/backup formats, and assessed evidence
remain unchanged. See [the play roadmap](little-life-adventures.md).
Draft content review, full hosted CI, physical-device and family usability
acceptance remain pending; math/science and culture/creative play are next.

## Next milestone and decisions

The [native maintenance assessment](native-maintenance-plan.md) records the
current SDK/binding constraints, scoped threat exposure and migration plan.
No SDK, OS-support, storage or security-approval change is implied.

Billing follow-up: [pending purchase restart recovery](purchase-restart-recovery.md)
persists a backup-excluded, data-minimal native duplicate-purchase guard and
blocks new requests on storage errors. Exact source `825eb60` passes all seven
checks: 678 VM, 377 each browser and 44 integration cases each Android/iOS,
plus native/unsigned release builds. Official store verification, secure
offline entitlement, sandbox and physical-device acceptance remain blocked.

Release follow-up: [candidate gate record](release-gate-record.md) adds a
machine-checked inventory of eleven blocked release gates. Final-package mode
requires matching source and reviewer/time/evidence metadata for every gate.
It is preparation only; no owner decision, review or device result is inferred.

Audio engineering, the framework, all four consumers, lifecycle API, browser guidance, visible controls and live registry discovery are merged after six exact-head checks. Phase 07 is accepted through PR #40. Phase 08 remains separate and partial; the owner directed the current Phase 09 catalog/reader slice, documented in phase-09-handoff.md. Preserve aggregates and premium interactions. Native-speaker/reviewed content dependencies remain tracked; no recordings or approvals are fabricated. No public Pages or store deployment is approved.

The owner explicitly approved `com.fidelkids.app` for both Android and iOS on 2026-12-17. Later content, native-speaker/educator, privacy, commercial, device/beta and release dependencies remain tracked in the audit and phase prompts.

The owner approved detailed answers/session records for 90 days, then summaries only, and OS-managed backups under parent/device settings. Implement these decisions without requesting repeat approval. OS snapshots have their own lifecycle; final disclosures and physical backup/restore evidence remain required.

The owner confirmed there are no reviewed materials yet and authorized continued engineering with unreviewed lessons and audio gated. This does not approve draft content, recordings or structural teaching rules.

## Final Phase 07 acceptance

Accepted in [PR #40](https://github.com/abyhai/fidel/pull/40), merged as `2ffc20609d4aedca48ec45df28446c55cc36661b`, after all six exact-head checks: 531 native tests, 277 each in Chrome/Edge with full activity/switch/offline walkthroughs, Android build and 3/3 iOS tests. Premium UI and existing local data are preserved. HTML ChoiceChip selected-state ARIA and physical-device/human accessibility QA remain documented limitations.

Earlier candidate/publication results below remain historical boundaries; final acceptance supersedes their pending wording. No new assessment content or release approval is implied.
