# Changelog

## 2026-12-17 — Phase 03 learning journey (in progress)

- Added Buna-led bilingual setup, grown-up settings, age-band and companion selection without requesting names/photos/accounts.
- Persisted active learner, language, per-learner companion, sound and reduced motion in the existing repositories. Transactional SQLite schema 3 and IndexedDB database version 2 migrations preserve original profiles and matching aggregates.
- Added honest Home matching recommendations and retained committed-state recovery. Learner changes reset their uncommitted game/reading state while within-learner tabs and responsive navigation remain stable; pushed practice keeps its original learner binding.
- Added migration, concurrency, controller, restart, failed-save, assistance, navigation, localization and large-text regressions, plus actual onboarding captures. Analysis, all 87-file formatting, 132 native tests, 61 per browser, 37 Node tests, both web builds and real Chrome/Edge onboarding/reload/offline checks pass. Independent source and screenshot review passed. Stacked PR/base acceptance remains pending; see [journey evidence](docs/learning-journey.md).

## 2026-12-17 — Phase 02 native foundation (in progress)

- Imported reviewed Android/iOS projects with approved `com.fidelkids.app` identifiers, matching Fidel launcher/launch-screen branding and the existing responsive orientation support.
- Added verified Gradle 8.3 launchers/distribution checksum, locked-wrapper bootstrap/config checks and native CI using committed projects, Java 17 and reviewed Mac tools. Imported the genuine Mac CocoaPods lock/integration and added checksum/line-ending guards. All six exact-head CI checks pass, including clean locked Mac integration and 2/2 native metadata tests.
- Added a reproducible 34-asset brand manifest and opaque RGB iOS icons, supplied the platform Cupertino font, and reconciled remaining Dart formatting debt while preserving learning/storage behavior.
- Documented development version `0.3.0+2`, unsigned native validation and pending OS-backup policy. No production signing or release is approved. See [native acceptance status](docs/native-configuration.md).

## 2026-12-17 — Phase 01 browser foundation

- Added the actual Flutter web wrapper, matching Fidel brand icons, local renderer assets and `/fidel/` base-path build configuration.
- Introduced a shared learning repository and conditional factories. Native SQLite retains its filename/schema; the browser uses validated, transactional IndexedDB with conflict rejection, cascading deletion and visible retryable failures.
- Added shared storage contracts, browser corruption/concurrency/lifecycle tests, provider lifecycle tests, isolated Chrome/Edge smoke automation and browser CI.
- Added a loopback preview server and reviewed offline build finalization that isolates caches by scope/build without touching learning records.
- Preserved the premium UI, bundled fonts, existing activities and honest missing-pronunciation state. Browser profiles remain separate from native data and the earlier ignored preview.
- Fixed retrying a later-closed storage connection in practice, reports and Family, preserving the session's learner and avoiding question advancement after a failed save.
- Local validation passed: analysis, enforced lockfile, 70 native tests, 31 browser tests per Chrome/Edge, 26 Node tests, both release builds, actual CanvasKit navigation and origin-stopped offline refresh. Source cross-review and all six exact-head CI checks passed; PR #24 merged. See [the browser record](docs/browser-preview.md). Public deployment is not part of this change.

## 2026-12-17 — Phase 00 repository reconciliation

- Audited main `061a49fccc2854ea723567da1bc6d2bea0f864cd`, open PR #21, existing workflows, app source, tests and actual Flutter renders.
- Recorded the 53-test passing baseline, successful analysis, and 25-file formatting debt without altering app behavior or the premium redesign.
- Added an evidence-backed [implementation audit](docs/current-implementation-audit.md) and [status tracker](docs/implementation-status.md); reconciled historical font, illustration, workflow and test claims.
- Added dependency-free planning-document validation and regression tests for phase inventories, local links and completion/evidence consistency, with CI.
- Identified the ignored browser preview and permanent native configuration as the next foundation work. Public deployment, educational approval, commercial decisions and release remain separately gated.
