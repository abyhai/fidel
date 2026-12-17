# Learning evidence in games and parent reports

This Phase 04 integration connects the existing Detective, Family Train,
personalized practice and Word Builder to the [durable adapters](durable-learning-evidence.md).
It preserves the original engines, artwork, palette, fonts and finite
reduced-motion-aware celebrations. New educational content or mastery thresholds
are not introduced.

## Recording and educational boundaries

| Activity | Recorded task | Existing matching aggregate |
| --- | --- | --- |
| Detective | Match the visible target glyph; wrong answers and hints remain distinct. | No update. |
| My practice | Match a visible glyph using the existing age/due-review plan. | Updated atomically with each new outcome. |
| Family Train | Place the existing family's seven orders in sequence. | No update. |
| Word Builder | Copy each glyph of the word already visible on screen, including repeated tiles. | No update. |
| Library/word exploration | Browse and select existing content. | No session reservation, attempt or completion. |

Recording starts only after an explicit Start/Build action with a selected
learner. A round keeps that learner's ID. Selecting another learner never
rebinds an existing pushed route. Labels use the current committed profile order,
so deleting an earlier sibling cannot mislabel the bound learner. Removing the
bound learner clears its cached round and prevents stale controls from writing
to the replacement selection.

The report keeps four activity summaries separate: submitted/incorrect answers,
independent/assisted correct outcomes and completed rounds. Independent means no
hint or earlier incorrect outcome for that prompt; it is not a claim about
general ability. Copying tiles does not establish spelling from memory,
pronunciation or comprehension. Existing matching metrics, accuracy and due
review remain in their own section. New My practice outcomes appear in both that
aggregate and the activity card, so those sections must not be added together.
Earlier aggregate progress is preserved without inventing dated history.

## Acknowledgement, recovery and coordination

`EvidenceGameDriver` owns one visible round's exact pending issue/command.
Its callback changes the engine only after durable acknowledgement. A second tap
cannot replace pending work. A failed wrong answer must be confirmed before
another answer; a later correct answer remains assisted. Retrying transport for
the same independent correct answer does not become a new child attempt.

The final correct outcome and explicit finish both need acknowledgement before
showing completion. If finish succeeded but its reply was lost, the driver
replays the same retained command. Even after resume loads a terminal snapshot,
it validates the frozen finish payload; a different competing completion is a
conflict. A newer committed snapshot cannot be rolled back into an older game.

The provider bridge uses the same existing durable repository connection, with
no memory fallback. A shared synchronous busy guard coordinates game writes,
journey settings and report retries before reopening storage. Deferred resume
reads run when that guard releases. Disabled buttons also check fresh driver,
game, question, tile or selected-word context inside retained callbacks.

The driver observes application lifecycle independently of lazily built status
widgets. Resume reloads retained committed state without issuing a session.
Returning to tabs, resizing and changing language preserve a valid round;
switching the shell's learner resets its child-specific screens. Process restart
keeps saved preferences, aggregates, summaries and retained detail but starts a
fresh visual round. It does not reconstruct unrecorded questions or turn an
unfinished round into a completion. Explicit pause/restart/exit UX is further
shared-framework work in Phase 07; the durable lifecycle already distinguishes
pause, interruption, abandonment and completion.

## Ninety-day expiry

The [owner's policy](privacy-decisions.md) applies to in-memory detail too.
Before actions, on app resume and through a timer of at most one minute while running,
the driver drops expired envelopes, raw receipt-ID caches and pending closures.
The pending-start deadline is bounded even before an issue reply arrives. Late
replies cannot restore expired/disposed detail or advance the engine. A guarded
prune runs against the repository, then the child explicitly starts a fresh
round. Database pruning retains cumulative summaries until parent deletion.
An offline app cannot externally authenticate wall-clock accuracy, and older
OS-managed backup snapshots remain under device/account retention settings.
Platform suspension can defer timer work; resume and repository access reapply expiry.

## Validation status

The integrated native suite passes **253 tests** on the reconciled source,
including 13 driver cases, seven report cases, seven Detective/Train cases, five
new Reading cases and preserved/adapted recovery/navigation tests. Full analysis
and all **115 Dart files** pass formatting. Two offscreen progress assertions
were corrected to reveal their existing controls; advancement, outcome and
connection-safety assertions remain in place.

The final parent-facing coverage sentence was then checked with all seven report
widgets, whole analysis/formatting, both rebuilt entries and both complete browser
smokes. [Exact boundaries and hashes](evidence/phase-04-games/results.json),
[253-test suite](evidence/phase-04-games/native-tests-final.txt),
[report regressions](evidence/phase-04-games/report-tests-final.txt),
[analysis](evidence/phase-04-games/analyze-final.txt),
[format](evidence/phase-04-games/format-final.txt).

| Platform check | Actual result |
| --- | --- |
| Normal production build | CanvasKit release, local renderer, no test bridge. [Build](evidence/phase-04-games/production-build.txt). |
| Isolated acceptance build | HTML release test entry, separate origin/database. [Build](evidence/phase-04-games/smoke-build.txt). |
| Chrome 158.0.8127.108 | All four rounds, wrong/hint classification, report, legacy projection, sibling isolation, full reload and origin-stopped offline reload pass. [Result](evidence/phase-04-games/chrome-smoke.json). |
| Edge 159.0.4402.55 | The same complete interaction and offline checks pass. [Result](evidence/phase-04-games/edge-smoke.json). |
| Repository guards | All 39 Node planning/native/offline/server tests pass. [Output](evidence/phase-04-games/node-tests.txt). |

The browser runs verify zero reservations during exploration and exactly four
retained envelopes after four explicit starts. The earlier three matching
answers become nine only through six My practice outcomes; other activity
counts stay separate. All data is synthetic. Both runs report zero uncaught
JavaScript/Dart exceptions, loaded bundled fonts and disabled missing audio.
Both builds finalize 39 offline assets each. HTML is the pinned SDK's explicit
test renderer; the production CanvasKit entry independently passes real setup,
reload and navigation with its smoke bridge absent.

The [wide report](evidence/phase-04-games/learning-report.png),
[320px report](evidence/phase-04-games/learning-report-320.png),
[Detective](evidence/phase-04-games/detective-complete.png),
[practice](evidence/phase-04-games/practice-complete.png),
[Train](evidence/phase-04-games/train-complete.png) and
[word completion](evidence/phase-04-games/word-builder-complete.png) are actual
browser captures. The report and completion views were visually inspected;
the [gallery](../design/premium-preview.html) includes the new report layouts.
All six exact-head checks passed on `2dfc421`, and [PR #30](https://github.com/abyhai/fidel/pull/30)
merged at `f9218dcf8c776cf13aa8f6abe1f2188c7e3e1e4b`. Current CI passes 253 native,
149 each browser repository tests, both full game/offline smokes and 3/3 hosted
iOS tests; [accepted CI](evidence/phase-04-games/merged-ci.json). The earlier
[merged adapter record](evidence/phase-04-durable/merged-ci.json) separately
certifies that storage slice; it is not substituted for this UI acceptance.

Independent source review covers the driver, all four game screens, binding,
expiry, terminal receipt conflict and global reopen guards. Native-speaker copy
review, actual approved audio, physical-device/screen-reader testing, family beta
and release approval remain later roadmap requirements.
