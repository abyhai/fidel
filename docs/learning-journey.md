# Onboarding and continuous learning

Phase 03 extends the existing premium application with character-led first run and durable local preferences. [PR #26](https://github.com/abyhai/fidel/pull/26) merged at `ec88c11fb307c486714e33dbea792ede3c31fbf8` after all six exact-head checks passed on `56d61e4`. The owner approved OS-managed backups and 90-day detailed history; [decisions](privacy-decisions.md) govern subsequent data work. This record distinguishes accepted development behavior from later release gates.

## First run and returning learners

Buna welcomes families through language, grown-up setup, age band and companion selection. The four steps retain choices after a failed save. Finishing creates the first learner, companion, preferences and active selection in one transaction. No name, photograph, birth date or account is requested. The existing grown-up arithmetic interaction is reused; it is not authentication.

English/Amharic, sound and gentler motion are local app preferences. Each learner has their own Buna, Tera or Anbessa companion. Restart restores the committed active learner. Existing families migrate to an explicit chooser; migration never guesses who is playing. Deleting the active learner clears selection. Deleting every learner keeps app preferences and setup completion, then offers grown-up Family controls to add another explorer.

The original palette, artwork, bundled fonts, tactile controls and responsive shell remain. Onboarding scrolls at narrow widths and large text sizes without reducing the user's text scale. OS reduced motion always wins; a saved preference may reduce motion further. Sound-off disables pronunciation and disposes any current player. The approved recording catalog is still empty, so missing recordings remain visibly unavailable.

## Architecture and migration

[`JourneyPreferencesRepository`](../mobile/lib/core/journey/journey_preferences_repository.dart) is a narrow domain contract implemented by the same connection as profiles and matching aggregates. `LearningRepository` includes it without replacing SQLite or adding another storage service. [`JourneySnapshot`](../mobile/lib/core/journey/journey_preferences.dart) validates an immutable view of ordered profiles, app settings and learner companions.

| Operation | Durable behavior |
| --- | --- |
| `loadJourney` | Consistent snapshot. A validly formatted dangling active ID is cleared to null; malformed records and unknown versions fail visibly. |
| `completeSetup` | First learner, companion, settings and selection in one transaction; rejects an already configured or nonempty family without duplication. |
| `patchAppPreferences` | Patches only supplied fields against latest committed settings so concurrent unrelated patches do not overwrite one another. |
| `selectActiveProfile` | Validates the selected learner in the transaction; null explicitly clears selection. |
| `setCompanion` | Validates the learner and changes only their companion. |
| Profile replacement/deletion | Browser retains conflict rejection. Both backends supply new-learner defaults, cascade companion/mastery deletion and clear deleted active selection atomically. |

Native SQLite retains **`fidel_profiles.sqlite` in the same application-support location**, migrating schema **0/1/2 to 3** transactionally. Profile order, age bands, matching counters, streaks and due dates survive, including legitimate zero-count or unscheduled native aggregates. No historical attempts are invented. New app and learner preferences use record version 1; foreign keys clear active selection and cascade companions on deletion.

Browser **`fidel_kids_learning_v1` migrates database version 1 to 2**. Existing `profiles` and `mastery` remain **record version 1**, separately from the database version. Two new preference stores also use record version 1. Validation and store creation share the version-change transaction: failure aborts the upgrade, preserving the earlier database and data. Mutations serialize across all four stores. Browser storage remains separate by profile/origin and separate from SQLite; no cloud sync or ignored-preview import is added.

Malformed/unsupported records and missing companions fail visibly. No recovery path deletes learning data, resets settings or substitutes an in-memory repository. Blocked-open timeouts, late-connection disposal and version-change handling remain covered.

## State, binding and recovery

[`JourneyController`](../mobile/lib/core/journey/journey_controller.dart) hydrates once and retains the last confirmed snapshot while saving or after failure. Retry reopens unavailable storage and reads saved state. Mutations publish only after repository success. Reloading never replays a deletion or invents an attempt.

The selected tab, visited screens and stable `IndexedStack` survive language/preferences and responsive breakpoint changes. Games and reading have learner-specific keys: changing learner starts fresh uncommitted game/reading state; returning to a tab or resizing within one learner retains it.

A pushed practice route keeps the immutable learner ID that began its round. It explains that binding after a switch and offers a fresh round. Deleted learners cannot receive writes. Saves precede question advancement. An observed wrong choice marks the local retry assisted even if storage fails; retrying a correct answer after storage failure alone remains independent. Failed writes create no synthetic evidence.

Process termination discards the unfinished in-memory round. Restart restores selected learner, preferences, companion and committed matching aggregates, then starts a fresh round. Interrupted rounds are not reconstructed as completed. Versioned session recovery and event idempotency remain Phase 04.

## Home and educational boundaries

Home uses only the selected learner's existing matching report and due list. No saved answers produces an invitation to a first letter game; otherwise it offers matching practice/due review and real aggregate counts. An in-memory revision refreshes the display after committed answers from Home or Games; it is not stored as history.

Browsing, reading exploration, decorative stars, high-fives and missing audio are not mastered skills. Existing game/reading completion is local UI state until shared skill-specific evidence is implemented. Matching thresholds and age-based practice plans are preserved.

## Validation and remaining gates

The reviewed implementation checkpoint is **`b4da4a8ad404d6f6fa86814ab9b76f38011d7a2d`**, based on `bfb51bb35e23a9e1c3cc72937a2c342aafdb2cc5`. Subsequent documentation adds its evidence without changing app source. [Structured local results](evidence/phase-03/results.json) record exact boundaries. PR CI remains a separate gate.

| Check | Actual local result |
| --- | --- |
| Analysis / formatting | PASS, no issues; all 87 Dart files, zero format changes. [Analysis](evidence/phase-03/analyze.txt), [format](evidence/phase-03/format.txt). |
| Native unit/widget/file-backed suite | PASS, **132 tests**, default concurrency, `flutter test --reporter expanded`. [Output](evidence/phase-03/native-tests.txt). |
| Browser repository tests | PASS, **61 each** in actual Chrome and Edge, HTML test renderer. [Chrome](evidence/phase-03/browser-chrome-tests.txt), [Edge](evidence/phase-03/browser-edge-tests.txt). |
| Node guards/automation | PASS, **37 tests**; planning, native configuration, offline worker and loopback server. [Output](evidence/phase-03/node-tests.txt), [native guard](evidence/phase-03/native-config.txt). |
| Dependency lock | PASS on the unchanged pubspec/lock pair; checked before the final UI-only fixes, with both blobs unchanged from the base. [Output](evidence/phase-03/pub-get.txt). |
| Builds / offline finalization | PASS, standard production CanvasKit and isolated HTML test entry, 39 cached assets each. [Production build](evidence/phase-03/production-build.txt), [test build](evidence/phase-03/smoke-build.txt), [production worker](evidence/phase-03/production-offline.txt), [test worker](evidence/phase-03/smoke-offline.txt). |
| Actual browser runtime | PASS in Chrome 158.0.8127.108 and Edge 159.0.4402.55: production onboarding, full reload and navigation; production seeding bridge absent; isolated preferences/companions/sibling selection persist through full reload and offline reload with the origin stopped. Fonts, missing-audio state, 320px rendering and no uncaught exceptions verified. [Chrome result](evidence/phase-03/chrome-smoke.json), [Edge result](evidence/phase-03/edge-smoke.json). |
| UI / recovery | PASS, actual capture helper and focused review regressions. Setup covered in English/Amharic at 2x text, failed writes preserve educational assistance, pending saves cannot be interrupted by retries, and another tab's completed setup can be explicitly reloaded without duplicates. [Captures](evidence/phase-03/design-capture.txt), [review regressions](evidence/phase-03/review-regressions.txt). |

Independent source review approved the final retry, learner-label and error-notice fixes without unresolved blockers. Coverage includes native migration, shared SQLite/IndexedDB contracts, browser rollback/concurrency, controller failures, setup/restart, deleted/missing learners, navigation retention, preferences, recommendations, sound-off and OS-plus-saved reduced motion.

The reconciled candidate at `65b06bbb678591cad90cfc3d3fb93661cf6fe5e1` includes merged native main and both pure foundations. Its identical journey behavior passes **175 native tests**, **99-file formatting**, analysis and enforced offline dependencies. [Tests](evidence/phase-03/integrated/native-tests.txt), [format](evidence/phase-03/integrated/format.txt), [analysis](evidence/phase-03/integrated/analyze.txt), [lock](evidence/phase-03/integrated/pub-get.txt). Final head `56d61e4` passed all six checks, **104 each** in Chrome/Edge and **3/3 hosted iOS tests** before merge; [accepted CI](evidence/phase-03/merged-ci.json).

Actual first-run, companion, Home and Family renders are in the [interactive gallery](../design/premium-preview.html). The [production Home](evidence/phase-03/production-home.png) and [320px browser render](evidence/phase-03/home-320.png) were visually inspected. These are Flutter renders/browser captures, not physical-device, screen-reader, educator or family-beta certification. The normal production entry was rebuilt from `56d61e4`, finalized with 39 offline assets, restarted at `http://127.0.0.1:4873/fidel/` (HTTP 200) and visibly loaded in the existing Chrome. Buna's welcome, original scenery and bilingual language choices were inspected. The earlier preview/data origin was preserved.

English/Amharic copy needs native-speaker review. Full localization remains Phase 14; some Family/error/report copy is English. Audio, educational approval, devices, final privacy review, signing and commercial release remain later requirements. OS-managed backups and 90-day detail retention are owner-approved. This phase adds no detailed collection or application-operated backup service; [durable adapters](durable-learning-evidence.md) have since merged in PR #29, followed by the separate [game integration](game-learning-evidence.md).
