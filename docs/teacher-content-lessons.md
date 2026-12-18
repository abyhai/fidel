# Gated package controls and reviewed lesson practice

The third Phase 15 slice connects [package authoring](content-packages.md) and
[isolated offline storage](content-runtime.md) to the grown-up-unlocked Teacher
area. No production lesson/review evidence is bundled. A local maintainer can
author a supported reviewed lesson, export its package, and have an adult import
and practice it without changing Flutter code. Review records are supplied by
the author, not authenticated or certified by the application.

## Adult controls

Teacher → Lesson packages explicitly pastes from the OS clipboard or accepts
bounded text. It never reads the clipboard automatically. Preview validates the
entire package and displays identity/version, record count, draft/approved/rejected
state, provenance, reviewer/evidence/date and lesson titles. A draft cannot be
activated. Activation revalidates compatibility/reviews/runtime capabilities and
requires confirmation before committing to the separate content database.
Rollback also requires confirmation. Export sends only public package content
and review metadata to the existing parent-chosen local document destination.
The generated filename is bounded even for the longest legal package ID.

Malformed/unsupported imports preserve the current content and learner history.
Storage errors expose retry; there is no ephemeral-success fallback. A recovered
previous/bundled selection is identified. These controls are an adult interaction,
not authentication, legal consent or protection from another device user.

The CLI now also supports `rollback current.json --previous-file=known-good.json
--out=rollback.json`: both inputs must be reviewed/compatible, same package, and
the previous version must be older. It exports that earlier immutable snapshot;
it does not alter an app database. App rollback still selects only its validated
retained previous snapshot and preserves the version high-water marks. CLI
import now explicitly checks app/engine compatibility; inspection can still
show future-compatible authoring records without activating them.

## Learning and isolation

Teacher reference status uses the validated active package overlay when present.
Only globally and individually reviewed lessons for the current learner's age
are offered. Another selected report learner cannot silently receive a round:
the adult must select that learner in Family first. Each lesson route binds its
learner, lesson ID and exact package hash. Explicit Start checks current storage
again; a changed package/learner rejects launch before creating a session.

Practice reuses the existing visual-matching round, driver, receipt gates,
assistance, lifecycle, retry, profile-switch and guarded-exit behavior. It records
only the existing stable glyph/skill IDs. The plan is bounded by the lesson target
count and age defaults (2/3/4 choices and at most 3/5/7 targets). Optional reviewed
visual-matching config can reduce those limits; its declared items must include
the lesson targets. The engine never exhausts the reviewed list and falls through
to random new targets. Existing adaptive practice retains its previous behavior.

A running round captures its configuration; changing a content package does not
rewrite its targets/evidence or relabel the learner. A subsequent start rechecks
the package hash. Hints remain assisted and cannot increase independent mastery.
Browsing/import/export/rollback never creates observations or achievements.

All package interface copy joins the existing bilingual draft catalog (419
messages, zero human-reviewed translations at this slice). No external
translation service, AI, backend or executable content was added.

## Verification and limits

The native suite passed **648 tests** before the final rollback-availability
control guard. The final **35 affected native tests** passed after that guard.
Focused tests include bilingual
320px/200% import/preview/cancel/confirmation/rollback, exact unchanged learner
archive, disabled draft activation, stale learner/package rejection with zero
sessions, actual hinted lesson completion with zero independent and one assisted
answer, package change during a running round, bounded target/age config and CLI
rollback. The existing teacher/PDF tests also passed. Analysis is clean, 227 Dart
files format unchanged, the offline lockfile reproduces and 78 Node tests pass.
Final production and isolated smoke web builds passed and finalized 41 offline
assets each. Chrome and Edge passed the full production/setup, four-activity,
teacher/PDF/package, switch/restart and origin-stopped offline walkthroughs.
Both portable browser suites pass 367 tests. [Four actual package captures](../design/previews/phase-15/README.md)
and [validation logs/results](evidence/phase-15-teacher/results.json) record the
observed behavior; physical-device validation remains pending.

Phase 15 remains partial for runtime consumers of the other authored kinds
(reading/media/vocabulary/rules/exceptions/translations/prerequisite policies and
additional games). Such packages fail activation explicitly. Real educational,
media/license and translation approval, physical device import/export/storage
and process-kill QA remain outstanding. No synthetic test reviewer is a
production educational approval and no sandbox/store test is implied here.
