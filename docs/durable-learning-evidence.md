# Durable local learning evidence

This records the storage slice merged in [PR #29](https://github.com/abyhai/fidel/pull/29),
beneath the [pure foundation](learning-evidence-foundation.md). The subsequent
[game/report integration](game-learning-evidence.md) is a separate change. The owner-approved policy is
**90 days of detailed sessions/answers, then cumulative progress only**;
[OS-managed backups](privacy-decisions.md) follow device-owner settings.

## Architecture and migration

`LearningEvidenceRepository` is a narrow capability implemented by the existing
SQLite and IndexedDB repositories, using their existing connections. No service,
dependency, background transmission or in-memory fallback is introduced.
`durable_evidence.dart` supplies the same strict codec and deterministic reducer
to both implementations.

SQLite retains `fidel_profiles.sqlite` and migrates schema **3 to 4**. IndexedDB
retains `fidel_kids_learning_v1` and migrates database **2 to 3**. Earlier supported
versions still migrate through the existing validated path. Four additive tables
or stores contain unlinked metadata, current learner incarnations, session
envelopes and cumulative summaries. Profile order, age bands, preferences,
companions and existing matching rows survive. Zero-count and unscheduled native
rows remain legitimate. No dated history is inferred from old aggregates.
New envelope tags are exact String `"1"`; deployed learning/preference record
tags remain numeric version 1. Unknown versions/corruption fail visibly.

| Operation | Contract |
| --- | --- |
| `prepareEvidenceSession` | Durably reserve one session identity against the current learner incarnation before returning its ticket. |
| `issueEvidenceSession` | Activate a retained reservation for one learner/activity/curriculum version; exact replay returns the same session. |
| `loadEvidenceSession` | Return only a retained live envelope; never reconstruct a missing or expired session. |
| `applyEvidenceCommand` | Validate binding, revision, curriculum membership and exact replay; atomically commit outcome, receipt, lifecycle, summary and applicable matching projection. |
| `evidenceSummary` | Return cumulative per-activity/per-skill counts without raw answers or dated session history. |
| `pruneEvidence` | Remove expired reservations/envelopes and their detail/receipts; retain summaries until learner deletion. |

One session envelope holds its committed prompts, attempts and receipts. A
command carries a deterministic ID and expected revision. An exact replay
returns the current committed snapshot without another count or projection;
changed payloads under the same ID and stale competing commands conflict.
Hints and prior wrong answers remain latched for that prompt. New no-op support
or interruption commands are rejected, while replaying the original receipt is
valid. Only explicit successful completion after committed correct outcomes
counts as completion. Pause, resume, interruption and abandonment remain distinct.

Only personalized practice updates the inherited matching aggregate, in the
same transaction as evidence. Detective visual matching, Train family-order
sequencing and copying visible word tiles have separate summaries. Adding new
practice counts to the matching aggregate would double-count overlapping data;
the next UI slice must keep those reporting boundaries explicit. None of these
skills establishes pronunciation, spelling from memory or comprehension.

## Retention, retries and deletion

The 90-day clock starts at reservation and is never extended by activation,
access or retry. Every operation reapplies expiry; opening a repository drains
all expired batches before returning it, including restored backups. Cleanup
commits independently before a subsequently rejected expired command, so a
failed submission cannot roll back expiry. A monotonic observed clock prevents
local clock rollback from reviving already observed expiry; an offline device
cannot verify wall-clock accuracy externally.

Receipts expire with their envelope. Unknown/expired tickets cannot issue or
recreate a session, and attempt commands cannot create one. A database nonce,
monotonic session ordinal and current profile-incarnation generation prevent
stale tickets from targeting a deleted/re-added learner. Only minimal unlinked
counters remain globally; no permanent per-child/event tombstones are retained.
Deletion atomically removes the learner's incarnation, sessions and summaries
alongside existing matching and companion data.

SQLite enables `secure_delete` for normal deleted cells. This is not a forensic
erasure guarantee and cannot erase older OS snapshots. Android/iCloud backup
retention belongs to the device/account owner. Physical backup/restore testing
and reviewed disclosures remain later requirements.

## Validation and remaining acceptance

Implementation checkpoint **`11b2cbaa6da0cdf9165596c7629e352ca1aa5e7f`** was
validated on base `7d2e71e5b575abd8927724bcc1b8040f57013de6` (reviewed journey
and merged pure foundations). Reconciliation checkpoint `a91a851d422d1967d0956dc56e569d264e382d2b`
adds the approved native policy and latest journey documentation; adapter/test
hashes are checked against the captured metadata. All six exact-head checks
passed on `9a32d5b`, and PR #29 merged at `c01507c98c73366beaab94b02fada68dfdc9efce`.
The [accepted CI record](evidence/phase-04-durable/merged-ci.json) includes 219
native tests, 149 each Chrome/Edge tests and 3/3 hosted iOS tests.

| Check | Actual local result |
| --- | --- |
| Full native suite | **219 passed**, including the earlier 175, file-backed migrations, rollback, multi-connection conflicts, cascades and expiry. [Output](evidence/phase-04-durable/native-tests.txt). |
| Actual Chrome / Edge | **149 each passed** in the HTML test renderer, including the earlier 104 and shared reducer/contracts plus browser migration, concurrency and rollback cases. [Chrome](evidence/phase-04-durable/chrome-tests.txt), [Edge](evidence/phase-04-durable/edge-tests.txt). |
| Analysis / format | No issues, **106 files**, zero changes. [Analysis](evidence/phase-04-durable/analyze.txt), [format](evidence/phase-04-durable/format.txt). |
| Dependencies | Enforced offline resolution, unchanged lock/dependencies. [Resolution](evidence/phase-04-durable/pub-get.txt), [source metadata](evidence/phase-04-durable/native-metadata.json). |
| Browser tools | Actual Chrome 158.0.8127.108 and Edge 159.0.4402.55. [Executable record](evidence/phase-04-durable/browser-executables.json), [browser source](evidence/phase-04-durable/browser-source.json). |

Regression coverage includes exact replay, conflicting two-tab submissions,
ambiguous acknowledgement semantics, atomic rollback after queued writes,
projection overflow, missing/future incarnation metadata, corrupt wrappers,
future tags, more than 64 expired restored reservations and delete/re-add fences.
Independent reducer/native/browser reviews found and corrected reservation,
validation and schema strictness issues before this checkpoint.

The next dedicated change connects explicit game starts, immutable learner
binding, acknowledgement before advancement, same-command retry, hint/wrong
classification and expiry-aware UI caches. It retires direct practice aggregate
writes and adds honest per-skill parent reports. Until that integration passes,
full Phase 04 remains **partial**. These tests do not certify physical devices,
human educational approval, actual OS backup behavior or commercial release.
