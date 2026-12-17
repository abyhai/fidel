# Reviewed offline audio foundation

This incremental Phase 06 change replaces separate widget players with one
application-owned, lazy `just_audio` 0.9.46 transport. The compiled recording
manifest and bundle inventory remain **empty**. All 231 existing core-glyph
recording-plan paths remain available to maintainers; Listen still says
“Recording coming soon.” No recording, synthesized pronunciation, microphone,
remote source, music asset or approval is added.

## Manifest and approval boundary

`audio_manifest.dart` defines exact String schema `"1"` and content snapshot
`fidel-audio-1`. Entries reference an existing snapshot-qualified glyph, language
`am`, narration purpose, canonical `assets/audio/...mp3` path, format, byte length,
SHA-256 and provenance. Rights, consent, native-speaker and educator evidence
must identify the same content version and bytes before an approved entry can
resolve. Unknown fields/versions, unsupported targets/purposes, duplicates and
noncanonical/remote paths fail closed.

`PlayableAudio` has a private constructor. Resolution also requires matching
build-validated inventory facts. These structured records neither authenticate
a reviewer nor prove that their evidence is sufficient; approval must come from
the owner and actual reviewers. An audio review does not automatically approve
a curriculum snapshot or lesson. Words, instructions, phrases, sentences and
stories need reviewed text/IDs and recordings before their target types are
added. No IDs or teaching/pronunciation rules for them are invented here.

The development validator reads Flutter's generated asset inventory and actual
bytes, checking canonical paths, registration, reviewed hash/length and a narrow
MP3 header/frame plausibility subset. It recognizes supported ID3 headers and
consecutive Layer III frame boundaries; it does not decode sound or establish
linguistic accuracy. Its field checks follow the [MPEG header reference](https://samples.ffmpeg.org/A-codecs/sf/mpeg_header.html)
and [ID3 structure](https://raw.githubusercontent.com/id3/ID3v2.4/master/id3v2.40-structure.txt).
The existing `crypto` development dependency stays out of product imports.
Runtime inventory comparison is not runtime cryptographic verification.

`test/support/audio_asset_validation.dart` is the single development-only
implementation, re-exported by `tool/validate_audio_assets.dart`. The pinned
browser unit-test compiler cannot resolve a relative implementation outside
`test/`; this arrangement preserves one implementation and all byte assertions.

## Playback, cancellation and ownership

`OfflineAudioService` owns the transport and exposes typed immutable states.
Each request replaces prior intent immediately, then waits for the single stop
and cancellation barrier before loading. Native/plugin allocation happens only
when a resolved asset is loaded. With today's empty catalog, opening screens,
muting, navigating and disposing do not allocate a player.

The transport observes the playback-lifetime future outside the load worker;
waiting for a whole recording inside that queue would prevent rapid replacement.
Generation checks reject late loads, playback completions and errors. Volume
updates serialize and use the latest finite value in 0..1. Failed stop poisons
the service and attempts disposal; new playback stays disabled and the UI asks
the grown-up to reopen the app. Recoverable load/play errors offer retry.

An opaque owner token prevents an old widget's stop/disposal from stopping a
newer owner. A separate ephemeral context generation invalidates retained
callbacks synchronously on route, tab, learner, glyph, mute and lifecycle
changes. No learner identifier or playback history is stored in that controller.
The shell signals visibility explicitly for its retained `IndexedStack` tabs;
route state and ticker visibility provide additional guards. Mute and returning
from inactive/hidden/paused/detached state never automatically replay a request.
Existing plugin interruption handling remains in use; physical behavior still
needs actual media and device QA.

Narration, effects and music have distinct purpose values. This snapshot enables
reviewed narration only. New effect/music assets, mixing policies and category
controls are remaining Phase 06 work. The existing persisted global sound
preference and original custom sound/stop icons are preserved.

## Validation boundary

The integrated native suite passes **316 tests**; **211 each** pass in actual
Chrome and Edge. Focused coverage includes 24 service/transport cases and 19
button/app/catalog cases, with real SQLite app-context tests. Whole analysis and
130-file formatting pass. Normal CanvasKit and test-entry HTML release builds
pass. Actual Chrome/Edge acceptance reads the real generated bundle, plays all
four existing activities, inspects reports, preserves siblings across reloads
and reloads with the origin stopped. Both browsers observe zero media requests.
The [validation record](evidence/phase-06/results.json) preserves source hashes,
commands, counts, final bundle revisions and the scope of focused refinements.

Controlled fakes cover rapid replacement, pending cancellation, delayed errors,
owner retirement, volume ordering, app/route/tab/glyph changes, saved mute,
disposal, terminal errors and bilingual unavailable states. Header-shaped test
bytes and synthetic review records are not recordings or human approvals.

Seven byte/inventory contracts run in the browser unit suite. The real generated
bundle check runs in the native integration test and the actual browser app
smoke, with a positive control that reads a real bundled mascot's nonempty bytes.
Flutter 3.27's browser unit runner does not serve the generated app asset bundle;
it cannot be used as evidence for that I/O. No timeout is increased and no empty
fallback substitutes for the real integration check. Browser app acceptance also
requires zero approved recordings and zero observed media requests, including
after a full origin-stopped offline reload.

The browser wrapper now waits for its spawned process's actual exit, separately
from the DevTools close acknowledgement. Teardown evidence records that exit
before removing the isolated synthetic profile. Existing app assertions and
profile containment checks remain enforced. This is test tooling; it never
attaches to or terminates the family's running browser.

## Recording handoff and remaining gates

This engineering slice merged through PR #32 at `b8ff833` after all six exact-head
checks, 316 native tests, 211 each browser tests and 3/3 iOS tests passed.
[Accepted CI](evidence/phase-06/merged-ci.json) is separate from the still-gated
recording and physical-device playback requirements.

Use [the existing recording plan](../mobile/lib/core/audio/pronunciation_catalog.dart)
as the core-glyph inventory, retaining stable Unicode filenames and references.
The owner confirmed that reviewed materials are not yet available and authorized
continued engineering with these features gated. A later recording handoff must
identify the native speaker/educator, approved sources, rights and consent
references. Keep draft takes outside compiled asset directories. Review
the actual recording and target association, record exact-byte/version evidence,
then generate/validate bundle facts before enabling any Listen action.

Future recorded words/instructions/stories require reviewed content identities
first. Device/browser decoding, audibility, route/focus interruptions, real
offline playback and audio-dependent games must be tested with those approved
assets. The present empty gate certifies their absence; it does not certify media
playback. Full Phase 06 remains **partial**, and commercial release remains gated
by the broader [release requirements](release-readiness.md).
