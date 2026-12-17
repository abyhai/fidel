# Changelog

## 2026-12-17 — Phase 01 browser foundation

- Added the actual Flutter web wrapper, matching Fidel brand icons, local renderer assets and `/fidel/` base-path build configuration.
- Introduced a shared learning repository and conditional factories. Native SQLite retains its filename/schema; the browser uses validated, transactional IndexedDB with conflict rejection, cascading deletion and visible retryable failures.
- Added shared storage contracts, browser corruption/concurrency/lifecycle tests, provider lifecycle tests, isolated Chrome/Edge smoke automation and browser CI.
- Added a loopback preview server and reviewed offline build finalization that isolates caches by scope/build without touching learning records.
- Preserved the premium UI, bundled fonts, existing activities and honest missing-pronunciation state. Browser profiles remain separate from native data and the earlier ignored preview.
- Fixed retrying a later-closed storage connection in practice, reports and Family, preserving the session's learner and avoiding question advancement after a failed save.
- Local validation passed: analysis, enforced lockfile, 70 native tests, 31 browser tests per Chrome/Edge, 26 Node tests, both release builds, actual CanvasKit navigation and origin-stopped offline refresh. Source cross-review passed; exact-head PR CI remains the merge gate. See [the browser record](docs/browser-preview.md). Public deployment is not part of this change.

## 2026-12-17 — Phase 00 repository reconciliation

- Audited main `061a49fccc2854ea723567da1bc6d2bea0f864cd`, open PR #21, existing workflows, app source, tests and actual Flutter renders.
- Recorded the 53-test passing baseline, successful analysis, and 25-file formatting debt without altering app behavior or the premium redesign.
- Added an evidence-backed [implementation audit](docs/current-implementation-audit.md) and [status tracker](docs/implementation-status.md); reconciled historical font, illustration, workflow and test claims.
- Added dependency-free planning-document validation and regression tests for phase inventories, local links and completion/evidence consistency, with CI.
- Identified the ignored browser preview and permanent native configuration as the next foundation work. Public deployment, educational approval, commercial decisions and release remain separately gated.
