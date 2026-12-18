# Balloon visual foundation — Phase 08

This slice adds an immutable, ephemeral presentation plan for an existing
`MatchingQuestion`. It validates the target and every choice against the inherited
glyph inventory, requires two to four unique choices containing the target, and
preserves choice order with stationary `balloon-0` through `balloon-3` identities.
The IDs are local to the question; they are not receipt or durable prompt IDs.

The existing matching engine owns answers, hints, retries and independent counts.
Constructing or rebuilding a plan does not change those values. There is no timer,
new scoring model, activity registration, session reservation, storage migration,
audio, educational approval, or playable Balloon screen in this slice. No new
child data or dependency is introduced. Existing UI and native SQLite data remain
unchanged; screenshots are therefore not new acceptance evidence for this slice.

## Validation

Local Windows validation on 2026-12-18 uses CI-pinned Flutter 3.27.4 / Dart 3.6.2.
The original four foundation tests pass before changes. After extending coverage,
17 focused tests pass across `balloon_visual_plan_test.dart`,
`game_configuration_test.dart`, `seeded_game_random_test.dart`, and
`matching_game_test.dart`. Full Flutter analysis reports no issues.

The six foundation tests cover all age defaults, every explicit choice override,
short-session override, immutable choices, stable IDs on retry, fixed seed vectors,
preservation of assisted answers, and invalid inputs. They are also included in
the existing browser aggregate. Hosted CI must supply final native/browser and
platform evidence; local focused results do not substitute for those checks.

## Next slice and risks

Before playable integration, add the explicit `balloonPop` activity and distinct
report identity with backward-compatible SQLite 4→5 / IndexedDB 3→4 fences.
Preserve old payloads, reservations, exact receipt retries, learner generations,
summaries and 90-day retention. Validate inherited IndexedDB records inside the
upgrade transaction, and avoid recreating evidence in an existing SQLite schema-4
database. The native old-binary pre-lock race remains a documented compatibility
limit; a new in-lock check cannot repair an already distributed old process.

Only after that boundary passes may the shared framework launch a Balloon game.
Reviewed audio, structural rules, word meanings and formal tracing paths remain
gated. Phase 08 and commercial release remain incomplete.
