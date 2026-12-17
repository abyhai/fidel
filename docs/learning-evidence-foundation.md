# Shared learning evidence: pure foundation

This records the original incremental Phase 04 domain foundation merged in
PR #28. The subsequent [durable adapter slice](durable-learning-evidence.md)
implements migrations, transactions and approved 90-day expiry; game/report
integration remains separate. In the original foundation, production screens, game
engines, repository interfaces, SQLite, IndexedDB and existing aggregates remain
unchanged. No production code imports these types. Nothing in this slice starts
collecting sessions or attempts, sets a retention period, or changes mastery.

## Implemented boundary

`core/learning/learning_evidence.dart` defines immutable schema-1 sessions,
activities, attempts, assessment results and completion summaries. IDs are
explicit; sessions bind one learner, activity and curriculum snapshot. Timestamps
use UTC milliseconds. Sequence numbers determine ordering; a clock correction
does not become an ability or speed judgment. Strict decoding rejects unknown
fields/versions, inconsistent counts, unsupported skills and malformed IDs.
Unshipped wire `schemaVersion` and activity `rulesVersion` tags use the exact
String `"1"`; numeric tags are rejected consistently on Dart VM and JavaScript.
Counts and revisions accept finite integral numeric values, normalize to integers
and remain within the JavaScript safe-integer range. Timestamps use the narrower
supported DateTime range. Deployed database schema/record tags are unchanged.

The shared `CurriculumItemReference` comes from the existing-catalog Phase 05
foundation. References include a snapshot version and stable glyph identifier,
such as `fidel-core-1` / `fidel.glyph.u1200`. Syntax validation alone neither
resolves catalog membership nor approves educational content. These assessed
tasks target glyph references. Stable vocabulary identities are deferred; no
word IDs or linguistic rules are invented here.

The observable skills are visual matching (Detective and personalized practice),
family-order sequencing (Train), and visible-word tile sequencing (Word Builder).
The last activity does not establish independent spelling, reading comprehension
or pronunciation. Exploration has no assessed skill and cannot create an assessed
session or attempt. No mastery threshold or review interval is included.

`LearningSessionLifecycle` is a pure, immutable state machine. It supports active,
paused, interrupted, completed and abandoned states, and binds its original
learner throughout. Hints and observed incorrect choices latch support for the
current prompt. Support resets only after that prompt resolves and a new prompt
begins. An incorrect first choice remains an incorrect outcome; a later correct
retry is assisted. A storage retry of the same correct submission remains
independent if no hint or incorrect choice occurred.

One observed submission remains pending until its exact receipt is acknowledged.
It cannot advance the prompt, add a second child attempt, or be replaced by a new
answer while pending. Transport retries return that same assessed record, with
the same ID, sequence, ordinal and timestamp. Raw selected answers, free text,
recordings and gesture payloads are not stored in these models. Completion is
derived only after all planned prompts have committed correct outcomes; wrong
outcomes remain in the in-memory conformance state. Interruption and abandonment
are distinct from completion.

`EvidenceCommitContract` is an immutable in-memory conformance value, not a
durable repository. Exact replay returns the earlier receipt without adding
evidence. Reused IDs with changed evidence, stale/gapped sequences, reused prompt
ordinals, changed prompt targets and mismatched learner/session/activity/version
are conflicts. A retry cannot forget earlier wrong choices or hints. The
lifecycle controls availability; this value separately checks binding, ordering
and replay. It promises no persistence or cross-process transaction by itself.

## Durable implementation under the approved policy

The future adapter operation must load the bound session inside one write
transaction, validate its lifecycle/revision and resolve the curriculum reference
against its original immutable snapshot, check the
attempt's unique key and semantic equality, append the assessed outcome, update
the prompt/session state and matching projection when applicable, then return
the committed receipt. A matching replay returns its existing receipt and makes
no projection update. A conflicting replay fails without mutation. UI receives
an acknowledgement before advancing and retries an ambiguous result with the
same command ID. Hints and terminal commands need equivalent durable ordering
and replay protection when integrated.

SQLite should use the existing connection and transaction boundary. IndexedDB
should transact over profiles, sessions, attempt/receipt state and affected
projections together. Session, attempt and receipt deletion must cascade for a
deleted learner. A later active-learner switch cannot rebind an existing session.
No backend, telemetry, new framework or executable curriculum content is needed.

Migration must preserve every existing profile, preference and provisional
mastery row. Legacy aggregates are not converted into dated attempts, inferred
sessions, hints or completions. The reporting boundary must distinguish legacy
matching totals from newly recorded per-skill outcomes, and avoid adding an
event-derived count to an aggregate that already includes that same event.
The existing direct aggregate mutation API must be retired from production call
sites after all four activities use the atomic evidence path.

The owner approved **90 days for detailed answers/session records, then summary
progress only**, plus **OS-managed backups under parent/device settings** on
2026-12-17. See [the decision record](privacy-decisions.md). Collection/pruning is
authorized for the next adapter slice but is not implemented by these pure types.
The payload remains limited to required binding/reference/outcome/support/time
fields. Selected-wrong-item payloads are absent; adding optional collection
beyond this scope would need its own privacy review.

Within the approved policy, engineering must define and test receipt pruning,
the supported replay horizon, pending-work reconciliation and interruption
recovery. These implementation choices do not need separate owner approval.
Unlimited replay protection cannot be promised after its durable keys expire.
An unknown/expired session must reject submissions and must never be recreated
by an attempt command. Reopening an interrupted session must reconcile any
ambiguous receipt before a retry changes counts. Recovery may restore only
committed state available under the retention policy; it must not invent missing
answers or completion. Exact question-plan restoration is deferred until the
permitted retained data and integration boundary are defined.

## Acceptance status and validation

Implementation checkpoint: **`6bb8e8579be75506cc461ae181919cc1df9b4e29`**, based on
the reviewed Phase 05 reference code `6e1ad5894f94fd8e82517c97c53e25b65cc86a95`
and its documentation-only descendant `420e22a19ee1a3145a8a31bf686d2b2160b7aa8f`.
Validation ran on identical app/model/test source before that documentation-only
fast-forward. The [captured metadata](evidence/phase-04-foundation/metadata.json)
records the original test base, SDK and actual browser versions.

Model/lifecycle/idempotency tests use synthetic values only: version decoding,
immutable state, binding, observed support, wrong outcomes, transport retry
versus child retry, duplicate/conflicting commands and completion counts.
The new wire schema/rules tags are exact String `"1"`. Numeric count/revision/time
fields accept finite integral values and normalize them to integers within the
shared native/web safe bounds; timestamps have the narrower DateTime bound.

| Check | Actual local result |
| --- | --- |
| Focused domain suite | PASS, **23 tests**. [Output](evidence/phase-04-foundation/models-native-tests.txt). |
| Full native suite | PASS, **113 tests**, default concurrency, `flutter test --no-pub --reporter expanded`. [Output](evidence/phase-04-foundation/native-tests.txt). |
| Actual Chrome / Edge | PASS, **74 each**, retaining the earlier 51 assertions plus the same 23 new domain cases. HTML test renderer. [Chrome](evidence/phase-04-foundation/browser-chrome-tests.txt), [Edge](evidence/phase-04-foundation/browser-edge-tests.txt). |
| Analysis / formatting | PASS, no issues; eight changed/new Dart files, zero format changes. [Analysis](evidence/phase-04-foundation/analyze.txt), [format](evidence/phase-04-foundation/format.txt). |
| Dependency lock | PASS, offline enforced resolution with unchanged lock and dependencies. [Resolution](evidence/phase-04-foundation/pub-get.txt), [hash](evidence/phase-04-foundation/lock-hash.txt). |
| Planning documents | PASS, current link/status checker plus 12 guard regression tests. [Output](evidence/phase-04-foundation/planning-tests.txt). |
| Independent source review | Models, lifecycle, replay, privacy boundary, string tags and bounded cross-platform numeric decoding approved; no unresolved source blocker. |

Browser tools were Chrome 158.0.8127.108 and Edge 159.0.4402.55. All six exact-head
checks passed on `a7438a1`, and [PR #28](https://github.com/abyhai/fidel/pull/28)
merged at `dd043cce3e240d57276d57842623160f32eccc5d`. Android's initial dependency
fetch failure passed a targeted unchanged-head retry; no assertions/dependencies
changed. This slice adds no UI or platform integration and claims no physical
device, durable-store or commercial-release acceptance.

The [subsequent adapter slice](durable-learning-evidence.md) adds durable
migrations, transactions, pruning, cascades and native/browser integration tests.
Production game integration and per-skill reports remain; full Phase 04
acceptance is therefore incomplete.
