# Native integration and remaining acceptance

Phase 18 adds `mobile/integration_test/native_learning_test.dart`, using the
Flutter SDK's development-only integration test plugin. The existing learning,
durable-evidence, content and SQLite safety contracts accept an optional test
registrar; their assertions and default VM/browser execution are preserved.
Integration registration uses `testWidgets` so failures reach the SDK runner.

Learning/content fixtures use actual SQLite connections in uniquely named
temporary directories. Reopen cases close and reopen files. Cleanup verifies
the resolved parent directory and fixture prefix before removing anything;
application-support databases and real learner profiles are never opened.
SQLite safety contracts also exercise real in-memory native connections. The
runtime SQLite version is printed rather than inferred from a package version.

The assessed UI case uses a fixed clock and injected random seed, two synthetic
profiles and reduced motion. It completes a hint-assisted answer, an answer
after an error and an independent answer, checks exact evidence and isolation,
then closes/reopens the database and remounts the application. No curriculum
review, pronunciation or ability judgment is inferred from this test.

The iOS workflow retains the production simulator app before the integration
build, runs existing native identity tests and then runs this Dart suite on the
selected simulator. The reviewed CocoaPods lock remains mandatory through
`pod install --deployment`. A manually dispatched, separate artifact-only job
can resolve a proposed lock for review; it cannot modify this repository or
turn a failing validation job into a pass.

## Evidence boundaries

Local analysis passes. Full regression and hosted native integration results
must be recorded after execution. The new SDK plugin requires an actual macOS
resolved lock; until committed, strict native validation is expected to fail.
There is no Android emulator execution claim yet. Existing debug builds and
browser walkthroughs do not establish physical-device or release acceptance.

## Required manual/device matrix

Record exact candidate SHA, device/OS, settings, steps, observed result and
defect reference for each executed case. Leave unexecuted entries pending.

| Target | Required observations | Current result |
| --- | --- | --- |
| Android phone and tablet | setup, all activities, offline/restart, profile isolation, deletion, summary restore, rotation, low memory, interruptions | Not run on physical devices |
| iPhone and iPad | same flows, OS-managed backup eligibility and actual restore, local PDF destination/cancellation | Not run on physical devices |
| TalkBack and VoiceOver | focus order, choice states, hints, dialogs, reports, large text and reduced motion | Human screen-reader review pending |
| Chrome and Edge | retained-route/profile/offline/error regressions | Existing automated evidence; rerun on final candidate |
| Store sandbox | purchase/cancel/pending/interruption/restore/reinstall/revocation | Blocked: official adapters, verification/cache design and store IDs |
| Curriculum and audio | educator/native-speaker review of exact content versions | No reviewed materials supplied |

## Supervised family beta protocol

Use consenting adults supervising each age band (2–3, 4–5, 6–7), a reviewed
candidate and an agreed brief session. Explain draft content and stop on
distress or fatigue. Collect only voluntary adult observations: anonymous
session code, age band, device/OS, activity, difficulty finding/understanding a
control, observed defect and requested improvement. Do not collect child names,
photos, recordings, contact details or exported learner histories. Keep adult
consent/contact handling separate and subject to the operator's privacy review.
No recruitment, transmission or beta completion is implied by this protocol.
Record findings and fixes against the exact candidate before acceptance.
