# Phase 13 — Family tools and summary recovery

First reviewable slice, based on Phase 12 `674106068c9770451d70e6ca51b1df9b5eb5f499`
([PR #47](https://github.com/abyhai/fidel/pull/47)). Existing isolated profiles,
preferences, learner switching, deletion and activity reports are preserved.
Teacher curriculum, printable worksheets, placement and lesson tools remain the
next slice; this document does not mark Phase 13 complete.

## Data and transactions

`LearningArchiveRepository` is a separate local port implemented by the existing
SQLite and IndexedDB adapters. `LearningArchive` accepts only version 1 summary
backups with exact keys, at most 2 MiB UTF-8, eight unique profile IDs, supported
age/preferences, known glyphs, bounded integral counters, consistent learner
bindings and the existing validated evidence-summary payloads. Unknown versions,
fields, dangling references and malformed data fail before mutation. Archives
are not signed assessments; their contents never establish purchases.

Export reads profiles, settings, companions, legacy matching counters, cumulative
skill/activity progress and achievement summaries together in one transaction.
Detailed answers, sessions, reservations, purchase state and receipts are excluded.
Restore explicitly replaces all local learners in one transaction. It retains
destination database nonce/high-water counters, regenerates every learner
incarnation (including same-ID learners), reapplies current-day expiry and removes
old detail. Delayed requests cannot reuse pre-restore tickets. SQL rollback is
tested with an actual trigger fault after replacement starts; the original
profiles, settings and progress remain intact.

The journey controller holds the existing mutation guard during restore. On
success the shell resets its retained activity subtree and returns to Home;
unfinished games are disposed and cannot submit against the imported learner.
Regression coverage restores while a real unfinished reading activity is mounted.
There is no cloud sync, new database schema, raw database download or purchase grant.

## Family and reports

Unlocked Family controls expose age editing and summary copy/paste backup. Export
is an explicit OS clipboard action; restore requires preview/confirmation. The
UI explains that the text is unencrypted, excludes detailed history/purchases,
replaces existing learners and may leave copies in OS clipboard/device backups.
App deletion cannot erase those external copies. File sharing and encrypted
backup are not implemented in this slice. Both languages have retry/error copy;
native-speaker approval remains outstanding.

The grown-up challenge uses injected randomness with varied operands and shuffled
choices, stable while mounted. It is friction, not identity authentication or
verified parental consent. Tests and browser flows solve the displayed challenge;
no fixed production answer remains. Age editing keeps the profile ID and all
actual learning; the selected age affects subsequent default plans.

Reports retain existing lifetime activity/matching totals and add per-target
independent/assisted/incorrect evidence and provisional review stage. The legacy
three-match milestone is explicitly provisional. Weekly numbers use only actual
retained session timestamps within the trailing seven days (including the lower
boundary, excluding future observations). No totals create dated history.
Summary restores correctly have empty detail. Selected wrong answers are not
collected, so individual confusion pairs are explicitly unavailable. Reading
comprehension and pronunciation are not inferred from tile copying.

## Validation boundaries

Shared adapter contracts cover both SQLite and actual browser IndexedDB: summary
restart, independent profile restore, old-ticket fencing, empty backup, invalid
fields/version/references/limits and no mutation after invalid input. Native
tests also cover rollback and gated UI/age editing/unfinished-round restoration.
Portable tests cover injected challenges and dated weekly evidence boundaries.
Actual bundled-font captures include English tablet and Amharic 320px/200% views.
Exact local/hosted results are recorded with the PR; physical device backup,
clipboard behavior, screen readers and human translation review remain separate.

Local validation: 607 native tests pass before the final native-only history loader delegation; all 41 affected adapter/report/backup tests pass after it. All 339 tests pass in each Chrome/Edge, analysis is clean, 194 Dart files pass unchanged formatting, enforced offline dependencies and 62 Node tests pass. Final production/HTML builds pass (73.6s/48.3s), each with 41 offline assets; six actual captures pass. Both full browser production/activity/report/learner-switch/offline walkthrough results and exact source hashes are archived in [the evidence directory](evidence/phase-13-family/). Physical-device and human review remain unavailable, and teacher tools remain the next slice.
