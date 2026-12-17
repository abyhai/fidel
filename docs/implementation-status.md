# Implementation status

Phase 00 merged through [PR #23](https://github.com/abyhai/fidel/pull/23), and Phase 01 through [PR #24](https://github.com/abyhai/fidel/pull/24), merge `0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1` (2026-12-17). Current milestone: **Phase 02 — permanent native configuration and reproducible builds**. See the [audit](current-implementation-audit.md) for the original source/CI boundaries and [roadmap](remaining-development-roadmap.md) for requirements. Completion records acceptance evidence; it is not a release-readiness percentage.

| Phase | Status | Implemented scope / remaining acceptance | Evidence |
| --- | --- | --- | --- |
| 00 | Complete | Fresh inventory, baseline, UI inspection and PR #21 supersession decision; delivered through the audit PR. No app migration. | [Audit](current-implementation-audit.md), [baseline results](evidence/phase-00/baseline-results.json) |
| 01 | Complete | Committed browser target, shared contracts, validated IndexedDB, native preservation, scoped offline cache and Chrome/Edge runtime tests. Local/cross-review and six exact-head CI checks passed; PR #24 merged. No public deployment. | [Browser architecture and validation](browser-preview.md), [Chrome evidence](evidence/phase-01/chrome-smoke.json), [Edge evidence](evidence/phase-01/edge-smoke.json) |
| 02 | Partial | Permanent projects, approved IDs, branding and lock/config CI implemented; Android debug and unsigned iOS build pass. Genuine Mac lock/integration captured and imported. Corrected native test, locked clean rerun and owner OS-backup decision remain pending; draft PR #25. | [Native configuration](native-configuration.md), [initial CI evidence](evidence/phase-02/initial-native-ci.json) |
| 03 | Partial | Profiles and retained tabs work; first-run flow, durable preferences/learner/companion and process recovery remain. | [Profiles](../mobile/lib/features/profiles/profile_screen.dart), [navigation tests](../mobile/test/session_navigation_test.dart) |
| 04 | Not started | Aggregate matching data exists, but the shared versioned session/attempt/skill evidence layer and migration are not implemented. | [Current SQLite schema](../mobile/lib/core/storage/profile_database.dart) |
| 05 | Partial | 33 families/231 glyphs and order exploration exist. Stable versioned references, review/provenance validation and reviewed intelligence content remain. | [Catalog](../mobile/lib/core/curriculum/fidel_catalog.dart), [catalog tests](../mobile/test/fidel_catalog_test.dart) |
| 06 | Blocked | Recording plan/playback scaffolding exist; approved native recordings and review/rights evidence are absent. Shared audio lifecycle still needs implementation. | [Pronunciation catalog](../mobile/lib/core/audio/pronunciation_catalog.dart) |
| 07 | Partial | Pure matching/train/building engines exist; shared registry/configuration/evaluator/session/evidence framework remains. | [Matching](../mobile/lib/core/games/matching_game.dart), [Train](../mobile/lib/core/games/family_train.dart) |
| 08 | Partial | Basic Detective, Train and word building work, including repeated glyphs. Remaining/advanced games and approved asset-dependent modes remain. | [Word builder tests](../mobile/test/word_builder_test.dart), [game tests](../mobile/test/game_screen_test.dart) |
| 09 | Partial | Eight illustrated words and word building exist. Reviewed progression, phrases/sentences/stories/comprehension and reading evidence remain. | [Vocabulary](../mobile/lib/core/reading/vocabulary.dart), [Reading](../mobile/lib/features/reading/reading_screen.dart) |
| 10 | Partial | Provisional independent streak/spacing and age-based plans exist. Cross-session skill history, reviewed thresholds and richer adaptation remain. | [Mastery](../mobile/lib/core/progress/mastery.dart), [practice plan](../mobile/lib/core/progress/practice_plan.dart) |
| 11 | Partial | Three worlds, companion/high-five and decorative stars exist. Persistent evidence-based quests, maps, achievements and idempotent rewards remain. | [Home](../mobile/lib/features/home/adventure_home.dart), [celebration](../mobile/lib/core/design/celebration_frame.dart) |
| 12 | Partial | Premium bright UI, original art/icons, fonts and responsive/reduced-motion regressions are delivered. Complete device/keyboard/screen-reader/landscape refinement incrementally. | [Design gallery](../design/premium-preview.html), [UI evidence](current-implementation-audit.md) |
| 13 | Partial | Profile management and honest matching report exist. Cross-skill history, varied grown-up gate, preferences, backup and teacher tools remain. | [Family area](../mobile/lib/features/profiles/profile_screen.dart), [report](../mobile/lib/features/profiles/learning_report_screen.dart) |
| 14 | Partial | Navigation and child-screen bilingual helpers exist. Centralized full localization, persistent language and native-speaker review remain. | [Strings](../mobile/lib/core/localization/fidel_strings.dart) |
| 15 | Not started | Compiled Dart content exists; versioned content packages and maintainer review/import/export/rollback tooling are absent. | [Content-management requirements](prompts/15-content-management.md) |
| 16 | Blocked | Entitlement policy/contracts exist. Owner commercial decisions, store IDs/sandbox access and trusted store integration are pending. | [Entitlement policy](../mobile/lib/core/entitlements/lifetime_entitlement.dart), [gateway](../mobile/lib/core/entitlements/purchase_gateway.dart) |
| 17 | Partial | Preliminary inventory/minimal profiles/deletion integrity exist. Binary/browser/network/retention/backup review and accurate reviewed disclosures remain. | [Privacy inventory](privacy-data-inventory.md) |
| 18 | Partial | 70 native tests, 31 browser tests per Chrome/Edge and scoped offline/runtime smoke pass. Current native device E2E, physical accessibility/device matrix, educator and supervised beta evidence remain. | [Browser evidence](browser-preview.md), [QA requirements](prompts/18-quality-assurance.md) |
| 19 | Blocked | Release gates are documented; final IDs/signing, approved content/privacy/commercial evidence and owner release approval are pending. | [Release readiness](release-readiness.md), [release requirements](prompts/19-commercial-release.md) |

## Current results and limitations

- Flutter 3.27.4 / Dart 3.6.2: Phase 00's 53-test baseline is preserved. Phase 01 passes analysis, **70 native tests**, **31 browser tests per Chrome/Edge**, both release builds and real offline reload. Changed/new Dart files pass formatting; unrelated formatting debt remains for Phase 02. See [the current browser record](browser-preview.md) and original [audit format evidence](evidence/phase-00/format-check.txt).
- All six Phase 01 exact-head checks passed on `8c3da6765b9b93e5e71d70392f182d031bde706d`, then PR #24 merged at `0a8f43a`. Links are in the [browser record](browser-preview.md). Those Android/iOS jobs generated temporary projects; they do not certify the new permanent Phase 02 candidate.
- Current UI was rendered with the committed capture helper into ignored audit artifacts. Existing committed design captures remain the reference. A widget capture is not a physical-device, screen-reader or family-beta result.
- PR #21 had no executed checks and added only a manual generation workflow/review note. It was closed without merge as superseded by the audited Phase 02 plan; its lockfile-missing claim was stale.
- The reviewed production-entry browser build was served and opened locally at `http://127.0.0.1:4872/fidel/`. It uses IndexedDB, separately from mobile SQLite. The earlier ignored localStorage experiment remains untouched as reference; its data is not silently imported. No public deployment is claimed.

## Next milestone and decisions

In progress: **Phase 02 — permanent native configuration**, following Phase 01's passed exact-head checks and merge. Retain native SQLite, the premium UI and the new web contracts. No public Pages deployment is approved.

The owner explicitly approved `com.fidelkids.app` for both Android and iOS on 2026-12-17. Later content, native-speaker/educator, privacy, commercial, device/beta and release dependencies remain tracked in the audit and phase prompts.

Phase 04 detailed-history retention has been requested from the owner. Until answered, do not infer approval for a retention duration or enable newly collected detailed history under an invented policy.

The owner has also been asked whether native learning data should be excluded from automatic OS backups. Keep that privacy decision pending and native release gated; do not infer approval from template defaults.
