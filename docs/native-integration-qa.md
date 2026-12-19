# Native integration and remaining acceptance

Phase 18 adds `mobile/integration_test/native_learning_test.dart`, using the
Flutter SDK's integration test dev dependency. The existing learning,
durable-evidence, content and SQLite safety contracts accept an optional test
registrar; their assertions and default VM/browser execution are preserved.
Integration registration uses `testWidgets` so failures reach the SDK runner.

The actual Flutter3.27 release device artifact also contains the native
`integration_test.framework`; a dev dependency does not guarantee native binary
exclusion on this SDK. Production `lib` does not import the Dart test binding.
Inspection of the pinned SDK plugin shows local method-channel test-result and
explicit screenshot handlers, with no network API or automatic capture. This
is a component-inventory observation, not a claim of native runtime privacy
certification. Its packaging/licensing remains in professional release review;
do not describe the framework as absent from release artifacts.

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

Local analysis passes; all 669 VM tests, 377 Chrome tests, 377 Edge tests and
90 Node tooling tests pass. Formatting checks 238 Dart files. The source audit
inventories 141 application sources and 67 hosted packages with zero tripwire
findings; license/security approval remains separate.

The actual macOS lock artifact from [dispatch 50378899527](https://github.com/abyhai/fidel/actions/runs/50378899527)
on `9f2e905a5bd61b71819cfc44a4b00f35020488f0` was reviewed. Its only changes
are the SDK `integration_test` pod, relative source and generated checksum;
all existing pod versions/checksums and the Podfile checksum are preserved.
The exact proposed lock SHA-256 is
`c21ea44cc14ceead91c570252efb559569d76749e32c9f8323424dc945a76ada`.
The [captured diff](evidence/phase18-native/actual-sdk-lock.patch) is retained.
The first strict iOS run failed at deployment resolution as expected before
this lock was committed. All 43 integration cases and three native metadata tests pass on iOS18.5 at exact source `123c38669624dc2651f609601e0495509c640bdb`; [actual results](phases-12-19-handoff.md).
The first locked run passed the simulator build and all three native metadata
tests, then failed before Dart execution because Xcode used a cloned simulator
while Flutter required the selected original device to be booted. CI now
explicitly checks its state, boots it, waits for readiness and confirms Flutter
can see that exact device before running the suite. No test was skipped or
assertion weakened to address this infrastructure failure.
All 43 cases also pass on Android API35 x86_64 at `4be23e19c99d09323625b25a81c52108f6859851`, including real file reopen/isolation/backup and assessed UI. Actual runtime SQLite is 3.49.0 on Android and 3.49.2 on iOS. Existing debug builds and
browser walkthroughs do not establish physical-device or release acceptance.

## Required manual/device matrix

The [purchase recovery follow-up](purchase-restart-recovery.md) expands the
suite to 44 cases on exact source `825eb60b745ee0f2bd109e2e6b106aad44b7e6bc`.
All 44 pass on each Android API35 and iOS26.2, including a real native pending
marker roundtrip/controller recreation with a synthetic store. Both report
SQLite3.51.1. It does not execute a real payment, process kill or OS-backup restore.

A separate `native-integration.yml` workflow prepares an Android API 35 x86_64
emulator run of the same 43 integration cases. It uses a pinned emulator action,
records the exact device/source/SDK and runtime SQLite version, and preserves
strict source/lock checks. All 43 hosted Android cases passed; [actual logs](evidence/phases12-19/android-43-cases.txt).
The temporary local VM probe passes all 43 registrations and the assessed UI
case, but has no native integration plugin and is not simulator/device evidence.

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
