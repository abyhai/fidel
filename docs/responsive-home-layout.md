# Responsive Home layout review

Owner-requested refinement from main `135716d96cc700204f66341eece32edfbb48166f`.
The live `/fidel/` preview placed both progress panels before the illustrated
learning choices, and used an uneven three-plus-one arrangement for four cards.

Home now places the four learning destinations directly after the welcome.
Wide content uses four columns, tablets and regular phones use two, and narrow
content below 300px or text larger than 131% uses one. The original direct
Little Life shortcuts stay at the top so all four remain visible in one tap on
390×844 phones. Practice and trail panels follow the learning choices and share
a row when space permits. The existing palette, scenery, companions, fonts,
learning callbacks, progress definitions and local storage remain unchanged.

The large-text welcome stacks its heading and companion. The shared shell uses
bottom navigation when height is below 600px or text exceeds 131%, preventing the
fixed rail content from crowding short landscapes. The same keyed learning
subtree survives navigation changes. This introduces no new learning evidence,
curriculum, translations, dependencies, persisted fields or network endpoints.

Automated coverage exercises English/Amharic at 320×640, 1000×360, 1024×768 and
1440×1000 with normal and 200% text; every learning card's actual InkWell must
remain reachable. Additional tests check the balanced desktop row and retained
Learn state through portrait/short-landscape/portrait transitions. Existing
phone shortcut visibility and navigation regressions are retained.

Actual Flutter captures use bundled fonts and original decoded mascot assets;
see [the capture gallery](../design/previews/home-layout/README.md). Demonstration
learners have no completed activity history. Regenerate with
`flutter test tool/capture_home_layout_test.dart` from `mobile`.

## Local validation

- Isolated main plus this change: all 739 Flutter tests pass; formatting passes
  across all 262 Dart files. The existing discovery integration test passes.
- Isolated and working-tree Flutter analysis pass. Actual bundled-font capture generation
  passes, producing ten phone/tablet/desktop/large-text/landscape images; five
  representative images are committed to the gallery.
- The combined working-tree release web build passes, caches 41 offline assets,
  and is served at the existing `/fidel/` URL. The new layout was visually
  confirmed after closing/reopening the owned browser tab to activate the
  waiting offline-worker update. No learner records were cleared.
- All 12 planning-document guard tests and all 14 offline-finalizer/server tests
  pass; the planning-document link/status checker passes.
- The pre-existing local Play/Train edits remain outside this change. With
  those edits present, the full suite reports 737 passes and one failure: the
  discovery test expects five mascot images while the edited cards render
  seven. Its assertions were not changed. The isolated candidate passes it.

The local Android build result is pending. No Android
device is attached; Android/iOS integration and builds require hosted/native
evidence before acceptance. Physical-device, screen-reader and supervised
child/family usability acceptance remain pending. This is a focused Phase 12
refinement, not release approval.
