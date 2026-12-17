# Implementation status

Last audited main: `061a49fccc2854ea723567da1bc6d2bea0f864cd` (2026-12-17). Current milestone: **Phase 00 — repository reconciliation and technical audit**. See the [audit](current-implementation-audit.md) for the exact source/CI boundaries and [roadmap](remaining-development-roadmap.md) for requirements. Completion records acceptance evidence; it is not a release-readiness percentage.

| Phase | Status | Implemented scope / remaining acceptance | Evidence |
| --- | --- | --- | --- |
| 00 | Complete | Fresh inventory, baseline, UI inspection and PR #21 supersession decision; delivered through the audit PR. No app migration. | [Audit](current-implementation-audit.md), [baseline results](evidence/phase-00/baseline-results.json) |
| 01 | Partial | Ignored interactive preview exists. Commit web wrappers/contracts and durable validated IndexedDB/SQLite Web; verify Chrome/Edge, refresh, failures, offline and CI. | [Browser findings](current-implementation-audit.md), [provider](../mobile/lib/core/storage/profile_providers.dart) |
| 02 | Partial | SDK pin/lockfile/build bootstrap exist. Permanent platform projects, final identifier approval, current native builds and reproducibility enforcement remain. | [Lockfile](../mobile/pubspec.lock), [native workflow](../.github/workflows/native-build.yml) |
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
| 18 | Partial | 53 baseline tests and actual Flutter captures pass. Current platform E2E, physical accessibility/device matrix, educator and supervised beta evidence remain. | [Baseline test output](evidence/phase-00/flutter-tests.txt), [QA requirements](prompts/18-quality-assurance.md) |
| 19 | Blocked | Release gates are documented; final IDs/signing, approved content/privacy/commercial evidence and owner release approval are pending. | [Release readiness](release-readiness.md), [release requirements](prompts/19-commercial-release.md) |

## Current results and limitations

- Flutter 3.27.4 / Dart 3.6.2: analysis passes and **53 tests pass** on audited main. The non-writing format check fails on 25 older files; see [format evidence](evidence/phase-00/format-check.txt). No source files were reformatted during the audit.
- Latest inspected Flutter CI passed on `9be4579`; `061a49f` changes only planning documents. The older successful Android/iOS CI is not proof for the current candidate. Exact run URLs are in the audit.
- Current UI was rendered with the committed capture helper into ignored audit artifacts. Existing committed design captures remain the reference. A widget capture is not a physical-device, screen-reader or family-beta result.
- PR #21 has no executed checks and adds only a manual generation workflow/review note. Its lockfile-missing claim is stale; supersede it with Phase 02 rather than merging unchanged.
- The currently running browser preview is an ignored experimental copy with localStorage. It does not complete Phase 01. Production native SQLite and existing data remain authoritative.

## Next milestone and decisions

Next: **Phase 01 — Actual Flutter browser preview**, after the Phase 00 PR review/check/merge. Use the documented repository interfaces and a durable IndexedDB/SQLite Web backend, retaining native SQLite and the premium UI. No public Pages deployment is approved.

Final platform identifiers have been requested from the owner for Phase 02. Continue independent approved engineering while that decision is pending; do not declare final identifiers approved by inference. Later content, native-speaker/educator, privacy, commercial, device/beta and release dependencies are tracked in the audit and phase prompts.
