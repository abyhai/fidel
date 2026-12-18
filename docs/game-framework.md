# Shared game framework

The foundation merged through PR #31 at `144349d` after all six exact-head checks,
353 native tests, 248 each browser tests, both full app/offline flows and 3/3 iOS
tests passed. [Accepted CI](evidence/phase-07-foundation/merged-ci.json) includes
the reconciled audio foundation. Full Phase 07 remains partial as described below.

Phase 07 is **partial**. This slice adds a registry, shared matching configuration,
seeded engine factories, immutable prompt snapshots, pure evaluation and
receipt-gated adapters. Detective and My practice now consume those adapters
through the [matching integration](matching-framework-integration.md), while
the existing evidence driver remains the sole writer. Train and Word Builder
are also migrated through [PR #36](https://github.com/abyhai/fidel/pull/36), accepted
after all six checks, 401 native/263 each browser and 3/3 iOS tests. Premium art
and controls are preserved.
`PracticePlan` delegates its existing choices and length getters to the same
shared defaults. Detective now uses those age defaults with manual 2–4 choice
overrides and existing same-family distractors. Its hints and draft translations still
need educator review; existing visual gameplay has no audio dependency. The
older in-memory-only description is superseded by the shared durable evidence
driver already used by these screens.

No new game, lesson, linguistic rule, recording, framework dependency, database
schema, stored seed or child-data field is introduced. [Registry-driven
presentation](game-presentation-catalog.md) now supplies the existing Play menu and
Read header, with guarded local destination construction; PR #38 is accepted after
six checks, 452 native/277 each browser tests, both builds/full app flows and 3/3
iOS tests. [Visible pause/restart/exit controls](game-lifecycle-controls.md) are
also accepted in PR #37. The [learner-switch API](learner-switch-coordination.md)
passes 494 native/277 each browser tests on the combined base, but actual
AppShell/Family/Chooser integration remains. This foundation alone does not complete the Phase 07 acceptance
criteria or establish release readiness.

## Modules and contracts

`core/games/framework/game_registry.dart` defines an immutable `GameRegistry` and
`GameDefinition`. A definition has a local presentation/engine ID, an explicit
existing `LearningActivity`, and a round factory accepting configuration,
`Random` and a UTC clock. Duplicate IDs, invalid registrations, exploration as
an assessed task, wrong configuration types and mismatched factory activities
fail visibly. Built-in registrations are `detective`, `personalized-practice`,
`family-train` and `word-builder`.

A definition ID is **not** a new persisted activity or skill. A visual variant
can deliberately map to an appropriate existing task. A genuinely new assessed
task must add its related activity/skill contract, strict codecs, evidence
semantics and tests. Adding an arbitrary registry string cannot bypass those
requirements. This library adds no remote content loading or plugin execution.

`game_configuration.dart` shares the existing matching defaults:

| Age band | Choices | Prompts |
| --- | ---: | ---: |
| Toddler, ages 2–3 | 2 | 3 |
| Preschool, ages 4–5 | 3 | 5 |
| Early reader, ages 6–7 | 4 | 7 |

Explicit matching overrides retain the existing engine's 2–4 choice range and
positive length. This is configuration, not adaptive difficulty or a new mastery
threshold. Review references retain supplied order, deduplicate and resolve only
to the existing versioned glyph inventory. That inventory's draft metadata does
not become an approved lesson, beginner sequence, structural rule or
pronunciation.

Train always presents one complete seven-order family. Word Builder remains
copying the visible glyph sequence; repeated letters keep separate tile indices.
Its configuration validates glyph membership without inventing stable vocabulary
IDs or approving a word's meaning. Production callers should select from the
existing `vocabulary` list, as the current screen does. Synthetic duplicate-tile
strings occur only in tests. Word copying evidence remains
`LearningSkill.wordTileSequencing`, not reading, spelling or comprehension.

`game_round.dart` wraps the existing `MatchingSession`, `FamilyTrain` and
`WordBuilder`. It does not replace `LearningSession`, `LearningAttempt`,
`AssessmentResult`, `SessionCompletion` or `EvidenceGameDriver`.

- `currentPrompt` returns an immutable snapshot with the existing `slot.N` prompt
  identity, target reference and displayed controls. Repeated tiles have unique
  control IDs; already-used controls remain present but disabled.
- `evaluate(choiceId, prompt: capturedPrompt)` returns a transient evaluation or
  `null` for invalid, disabled or stale controls. It changes no engine state and
  assigns no assistance category.
- `bind(committed)` accepts one fresh, acknowledged session with matching
  activity, curriculum and planned count. A round cannot switch its learner or
  rebind after invalidation.
- `acknowledgeAnswer` and `acknowledgeHint` require the driver's committed
  envelope. They check the binding, original start time, revision/sequence,
  expected new commands, prompt, target, result and support. A final answer also
  requires its completion receipt. Wrong outcomes do not advance; transport
  retries do not manufacture assistance. Hints and wrong outcomes invalidate
  earlier callback snapshots.
- `advance()` retains Matching's explicit Next step. Train and Word Builder
  advance their slot only when an answer is acknowledged.

The adapter retains a small current checkpoint: original issue/binding, session
revision, prompt support bits, scalar counts and optional completion summary.
It does not keep another attempt list or command/receipt history. Repository and
driver remain responsible for full history validation, actual I/O, exact retries,
learner incarnations, expiry maintenance and cross-window reconciliation. These
shape checks cannot authenticate a database write: never feed a pure reducer's
output into a production acknowledgement as if it were committed storage.

## Integrating one consumer

Create a candidate round with an injected random source and clock. Generate no
session by merely browsing a route. On explicit Start, call the existing
`EvidenceGameDriver.start` with the definition's activity and candidate's planned
count. Bind and publish the candidate only in the successful callback.

For an answer, capture both the round and its current prompt:

```dart
final expectedRound = round;
final prompt = expectedRound.currentPrompt!;
final evaluated = expectedRound.evaluate(choiceId, prompt: prompt);
if (evaluated == null) return;
await driver.answer(
  promptId: prompt.id,
  target: prompt.targetGlyph,
  correct: evaluated.correct,
  onCommitted: () {
    if (!mounted || !identical(round, expectedRound)) return;
    final committed = driver.session;
    if (committed == null || driver.requiresNewRound) {
      expectedRound.invalidate();
      return;
    }
    try {
      expectedRound.acknowledgeAnswer(evaluated, committed: committed);
    } on StateError {
      expectedRound.invalidate();
      // Set an explicit local "start a new round" error state here.
      // The outcome is already committed; do not issue another write.
    }
    setState(() {});
  },
);
```

Keep the existing busy, pending-write, learner-removal and stale-callback guards
around this bridge. Render pending/error/Retry save from `GameEvidenceStatus`.
The driver's successful callback runs after its storage transaction/error
handler. Catch binding/acknowledgement invariant errors in this consumer bridge,
invalidate the candidate and render an explicit new-round state rather than
letting an exception escape or submitting another assessed outcome.
Do not create a second retry queue, call legacy aggregate writes, optimistically
advance, or submit a fresh answer while an exact command is pending. Hints use
the equivalent driver's hint callback; unsupported hints are not submitted.
Matching's answered state deliberately has no new `currentPrompt` until Next.
Keep at most the one answered prompt snapshot for its disabled feedback view,
discard it on advance/invalidation, and use the round's fresh prompt for new
wrong/hint retry interactions. This adds no persisted history.

Call `round.invalidate()` when its driver expires, requires a new round, loses
its learner, or is disposed/replaced. It clears the binding, cached prompt,
counts and summary and releases the engine; late acknowledgements are rejected.
The injected clock also checks the original absolute 90-day deadline before
reading round views, evaluation or acknowledgement. Repeated access or a clock
moving backwards cannot resurrect an invalidated round. A local clock cannot
prove real-world elapsed time. The driver and repository retain their existing
monotonic-clock and maintenance responsibilities.

Do not automatically complete or abandon sessions from widget disposal. The
[explicit lifecycle API](game-lifecycle-api.md) is accepted in PR #35; the visible
controls use those existing durable commands and keep normal route/tab actions
separate from persistence. Explicit learner switching still needs coordinated
retry/retirement before root-view replacement.

## Registering and testing a definition

Pass a new definition in the application's composition list; the registry does
not require editing unrelated engines. Its factory must return a `GameRound`
mapped to its declared existing activity. New custom adapters implement the
documented engine hooks and use the inherited evaluation/receipt gate; renderers
use the public round operations rather than calling engine hooks directly.
Register the corresponding renderer and bilingual/accessibility presentation in
the [typed presentation catalog](game-presentation-catalog.md). The existing Play
menu delegates guarded destination construction to those mappings; Word Builder
stays embedded in Read. A new presentation of an existing task needs no unrelated
screen edit. A genuinely new assessed activity still needs its intentional
evidence and compatibility contracts.

`SeededGameRandom` implements `Random` using specified Park–Miller integer steps,
rejection sampling for bounded integers and a 53-bit fractional construction. Its
integer products stay within JavaScript's exact range. Fixed raw and engine
vectors run unchanged on VM and actual browsers. A seed is an ephemeral factory
input, not a learner ID or an additional persisted field. All four current
consumers obtain their round through the injected registry/random/clock factories.

The pure suites cover age/API parity, references, immutable configuration and
prompts, registration, fixed random/engine traces, invalid and used controls,
stale callbacks, wrong/hint support, binding changes, receipt mismatch, ambiguous
replay, final completion gating, seven-order sequencing, duplicate tiles and
expiry/invalidation. Reducer fixtures test acknowledgement structure only; they
make no claim of database commits or reviewed educational content. The suites
are also registered in the existing top-level browser test entry.

Run focused tests from `mobile/`:

```text
flutter test --no-pub test/game_configuration_test.dart test/seeded_game_random_test.dart test/game_registry_test.dart test/game_round_test.dart
flutter test --no-pub --platform chrome --web-renderer html test/browser_repository_test.dart
```

The existing full suite, repository/browser contracts and production builds
remain applicable regression checks. Consumer migrations additionally need the
existing real-SQL failure tests, four-game browser flow, bilingual narrow-layout
checks and screenshots. No new media or physical-device result is claimed here.

The pure-source checkpoint `e33c93d` passes 37 focused cases, 290 full native
tests and 186 each in actual Chrome and Edge using the HTML test renderer.
Whole analysis, 123-file formatting and unchanged offline-enforced dependencies
pass. [Exact hashes, commands and logs](evidence/phase-07-foundation/results.json)
record that this original snapshot excludes the parallel audio branch. The
candidate now reconciles that audio foundation and retains every audio and
framework browser group. The original hosted Chrome unit suite passed 186
tests, but its older smoke wrapper missed report navigation; the reconciled
candidate uses the independently validated owned-page focus, stable-target and
actual-process-exit guards. [The CI diagnostic](evidence/phase-07-foundation/initial-ci-diagnostic.json)
records that failure rather than treating a blind retry as acceptance. Current
exact-head platform checks remain required before merge.
