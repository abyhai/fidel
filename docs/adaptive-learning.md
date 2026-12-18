# Adaptive learning and mastery

## Durable integration (Phase 10 engineering)

The foundation merged in PR #44 as `aff59d2a572e7ae485576144b585d12fb0c551f1`.
The follow-up connects skill-specific summaries, daily suggestions and practice.
Educational thresholds remain provisional; independent educator review and
physical-device acceptance remain explicit gates. No approved prerequisite or
confusion-pair curriculum has been supplied. This is engineering completion,
not a claim that these educational acceptance gates passed.

`LearnerEvidenceSummary` payload version **2** accepts exact legacy version-1
summaries, preserving activity totals and starting with empty per-target progress.
It never reconstructs dated or independent outcomes from legacy totals or old
sessions. SQLite schema 4 and IndexedDB database 3 retain their tables/stores.
The summary payload is the version fence: older readers reject version 2 rather
than dropping its fields. Unknown versions, malformed counters, rules tags,
target references and duplicate records fail closed.

Both repositories already write `summary.record(reduction)` inside the same
transaction as the receipt/session/legacy projection. The summary now folds
each non-replayed committed attempt into `RetainedSkillProgress`. A failed
transaction rolls back all projections. Replayed, rejected and pending answers
cannot advance it. Deleting a learner cascades the whole summary; re-adding the
ID cannot restore the old incarnation. Detail expiry removes sessions/receipts
after 90 days while retaining aggregate target counts, streak, stage, latest
observed/due timestamps and latest review-session/support-prompt cursors. These
constant-size cursors prevent repeated session/prompt credit; they are not a
list of dated sessions or selected answers. Recovery retains all counts.

My practice loads the active launch learner's durable summary behind existing
asynchronous storage, lifecycle, pending-write and learner-switch fences. It
uses an injected UTC day/seed to balance due/recovery targets and new matching
targets at the existing age defaults. On an empty new summary, existing legacy
due ordering remains a scheduling fallback without manufacturing skill evidence.
With two struggling prompts it offers the existing optional hint; displaying
the suggestion does not mark assistance, while actually requesting the hint
still commits sticky assistance through the existing driver/retry contract.

Home shows a daily practice count and adaptive review count, alongside explicitly
preserved legacy matching counts. Returning Home, app resume, explicit retry,
profile changes and committed evidence refresh the suggestion. No polling timer,
background service, daily child log or transmission is added. Storage failure
shows the existing retry state; there is no memory fallback. The per-glyph train
and tile-copy observations remain separate skills; they do not certify whole
words, family knowledge, reading or pronunciation.

`AdaptivePolicy` is immutable, versioned and provenance-bearing. Only exact-version
reviewed metadata can activate supplied prerequisite edges or confusion-pair
choices. Draft policies expose neither. The planner checks prerequisite cycles,
unknown edges and duplicates, and the matching engine can include reviewed
comparison glyphs even across families. The production policy is an empty draft;
test-only synthetic fixtures demonstrate approval gates and comparison selection.
Wrong target outcomes are **not** used to infer selected-answer pairs. No new
selected-answer data collection is authorized or implemented.

Actual font-loaded bilingual UI captures: [daily tablet](../design/previews/phase-10/daily-en-tablet.png),
[daily Amharic phone at 200%](../design/previews/phase-10/daily-am-phone-2x.png),
[hint tablet](../design/previews/phase-10/hint-en-tablet.png),
[hint Amharic phone at 200%](../design/previews/phase-10/hint-am-phone-2x.png).
Reproduce with `flutter test tool/capture_adaptive_test.dart` using synthetic
committed outcomes only. Native-speaker/educator review of new wording remains.

## Foundation checkpoint (historical)

Base: main `dd7c41b3b3394a9163d517d31a88e5c362034cb5` (merged PR #43).
Rules: `adaptive.provisional.1`. Educational threshold review is **pending**.
This is a pure domain foundation, not Phase 10 acceptance or a new child-facing
mastery claim. Existing SQLite/IndexedDB, legacy aggregates, practice, reports,
game hints and the premium UI retain their existing behavior.

## Existing requirements preserved

`learning_evidence.dart` already separates three observed skills, hints, retries,
independent/assisted outcomes and exploration. The durable reducer/repositories
already handle acknowledged commits, replay, learner deletion and 90-day expiry.
Legacy `Mastery` and due-first `PracticePlan` already provide provisional matching
streaks and age defaults. None of these need replacement in this slice.

## Domain boundary

`SkillMasteryProjector` derives immutable state from supplied committed attempts,
keyed by skill and full versioned curriculum reference, scoped to one learner.
It does not read or mutate storage. The future repository consumer must enforce
expiry, current learner incarnation and acknowledged receipts before supplying
attempts. Passing old backup/detail records directly would violate that boundary.
Future timestamps are excluded. Exact duplicate attempt IDs are idempotent;
conflicting IDs fail explicitly. Ordering is UTC time, sequence, then ID.

The projector distinguishes observation counts from confidence: repeated success
on one prompt cannot advance the independent streak. An explicit retry ordinal,
assistance flag or previous failure on that session/prompt prevents independent
credit. Cross-skill, cross-version and cross-learner evidence never transfers.
There are no elapsed-answer-speed inputs, external AI or network calls.

`AdaptivePlanner` accepts a clock and `Random`. Use existing `SeededGameRandom`
for reproducible VM/browser results; candidates are canonically ordered before
random tie-breaking. It produces a bounded recommendation list and explainable
reason/support enums, without starting activities or writing evidence. Recreate
with the same seed/input for reproducibility; reusing one mutable random source
intentionally consumes its sequence. Recommendations are generated on request,
not cached or persisted as a daily history.

## Provisional rules for review

| Decision | Rule and rationale |
| --- | --- |
| Unseen | No available observations; never infer from legacy aggregates. |
| Developing | Available evidence without the following conditions. |
| Provisional | Three consecutive independent successes on distinct prompts; same-session practice does not establish spaced evidence. |
| Spaced evidence | Stage 3 or higher: independent successes in at least three distinct sessions, each at/after the previous due time. Describes only the observed skill. |
| Review intervals | First qualifying success: 1 day; subsequent qualifying sessions: 3, 7, 14, then 30 days. Same-session/early successes do not advance or postpone review. |
| Recovery | Incorrect or assisted outcome resets stage/streak, schedules 10 minutes later and retains cumulative independent/assisted/incorrect counts. Recovery never erases history. |
| Hint recommendation | Offer the activity's existing hint after two distinct struggling prompts since the last independent success. Repeated retries of one prompt count once; the suggestion does not generate an answer or evidence. |
| Plan size/choices | Existing toddler 3/2, preschool 5/3, early-reader 7/4 defaults. Small eligible pools produce shorter plans; no forced repeated targets. |
| Balance | Recovery first, then oldest due review; reserve one new-target slot if new and review pools both exist. Fill unused slots with new targets. No early review. |
| Prerequisites | Only explicit caller-supplied edges; require spaced evidence on every prerequisite. Reject duplicate targets, self-dependencies, unknown dependencies and cycles. No production prerequisite map is invented. |

These conservative engineering constants have automated boundary coverage, but
are not educator-approved thresholds. Human educational review must consider
age, fatigue, target equivalence across activities, review intervals, recovery,
balance and prerequisite policy before activating child-facing adaptations.
No global “mastered reading” label is exposed.

## Remaining reviewable PRs and risks

1. Add versioned per-target durable summaries to both repositories with additive
   migration, atomic receipt application, replay/deletion/expiry/restore tests and
   preserved legacy data. Existing activity totals cannot reconstruct per-item
   sessions. Do not retain dated child/session history indefinitely to implement
   spacing; document minimum summary fields in the privacy inventory. This
   projector conservatively forgets expired details and is not a durable summary.
2. Connect reviewed planning to My practice and daily Home recommendations, with
   asynchronous hydration, error/offline states, stale learner-switch fences,
   bilingual explanations, accessibility and actual UI screenshots. Validate
   matching targets separately from whole-family/whole-word sequencing tasks;
   per-glyph observations must not silently define a word/family prerequisite.
3. Add reviewed prerequisites and confusion-pair support. Current attempts
   deliberately omit selected-answer payloads: wrong answers identify a target,
   **not** a confusion pair. Do not fabricate pairs from failures. A separate
   minimized evidence/version/retention design and privacy review precede adding
   any fields. Apply existing game hints only after reviewed integration, and
   retain support flags through retries, pause, restart and recovery.
4. Review thresholds independently and validate native builds, browser flows,
   physical-device behavior and parent-report accuracy on the integrated head.

## Phase 09 audit

PR #43 is merged on this base; no open PRs existed at initial inspection.
Catalog provenance/review validation, categories, display controls, guarded
Story Forest navigation, offline pages and rereading are delivered. The eight
inherited words remain draft; the production passage library remains empty.
Reviewed expanded vocabulary/progression/stories and matching artwork, approved
tap-to-hear/audio timings/highlighting, picture comprehension, sentence/story
sequencing and distinct assessed reading/report evidence are still outstanding.
Engineering for these tasks needs content/version fences; it must not promote
drafts or equate browsing/visible tile copying with reading proficiency. Existing
[Phase 09 captures and evidence](reading-academy.md) remain relevant because this
slice changes no UI. Phase 09 remains partial.

## Validation

See [the focused handoff](phase-10-handoff.md) for actual results and limitations.
The portable regression group is included in `browser_repository_test.dart`, so
CI runs the same rules on Chrome and Edge, alongside existing repository and
reading regressions. No new framework, dependency, migration, storage field,
child data collection, translation or content approval is introduced.
