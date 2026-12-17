# Fidel experience redesign

This increment establishes a more coherent visual direction for the Flutter app. It does not complete the curriculum or establish release readiness. Validation results belong to the implementation handoff and exact-commit CI results.

## Direction

Build a cheerful, culturally grounded place for small discoveries: a pale sky-blue canvas, violet actions, sunshine yellow, fresh mint, peach, pink, and lilac activity surfaces. Keep dark navy letterforms, generous spacing, and original landscape illustrations. The brighter palette follows the family's request for very child-friendly colors while keeping text and choices readable. Children should see a clear next action and receive encouraging feedback; parents should see understandable evidence of learning.

Keep the three existing worlds as a useful navigation model: Fidel Mountain for letter discovery, Magic Market for practice, and Story Forest for word building. Lead with large friendly characters, short instructions and visual choices that make sense before a child can read. Give letter blocks gentle depth and clear press feedback. The home companion responds to a high-five; completed matching and word building show a character and a short star celebration. Motion is finite, leaves controls available, and respects reduced motion; decorative stars do not represent earned progress or currency.

## Delivered scope

| Area | Implementation in this increment |
| --- | --- |
| Design system | Shared palette, typography, surfaces, controls, spacing, navigation styling, and progress treatment in `mobile/lib/core/design/fidel_theme.dart`. Bundled static Nunito weights (400/600/700/800/900) and Noto Sans Ethiopic weights (400/700) are registered in `pubspec.yaml`, with OFL license texts and a source record alongside the files. |
| Icons and scenery | A custom rounded monoline icon set in `fidel_icon.dart`, including navigation, delete, and sound controls; vector mountain, market, and forest scenes in `fidel_scene.dart`. Artwork works offline and scales without downloaded images. Decorative artwork is excluded from accessibility announcements. |
| App shell | A dedicated brand treatment, custom navigation icons, responsive sidebar/bottom navigation, and a shared family/language header. Lazily visited tabs use an `IndexedStack` to preserve activity state during normal tab switches. |
| Home | A compact character-led hero, tappable high-five response, large illustrated Letters/Games/Words cards, and picture-based Buna/Tera/Anbessa selection. Companion selection belongs to the page session. |
| Letter library | A Tera welcome, search with a clear action and empty state, larger tactile family blocks, star stickers, and a colorful seven-order panel. The catalog remains 33 families and 231 core glyphs. |
| Play | An Anbessa-led Fidel Detective entry, simple instructions, challenge selection, tactile letter choices, visible answer feedback, session progress, and a mascot celebration on completion. |
| Family Train | An original train illustration, seven visible order carriages, larger letter choices, progress, hint/retry feedback, and a completion panel. Existing sequencing rules are retained. |
| My practice | A coordinated introduction, larger matching choices, progress and completion panels, save-error feedback, and a direct Open Family profiles action when no learner is selected. The route receives the active English/Amharic choice from Play. Its existing age/due-review planning and matching persistence are retained. |
| Reading | Eight illustrated vocabulary cards, picture-based word selectors, tactile building tiles, retry feedback, and a Buna celebration on completion. Restart/navigation controls remain available. This is word building, not a complete story or comprehension curriculum. |
| Family area | More legible learner selection, selected-learner feedback, an empty state, clearer grown-up controls, and report metric cards. Existing storage, deletion confirmation, and report definitions are retained. |

## Implementation review

Useful foundations already exist: transactional SQLite migrations and writes, separate records for each learner, cascading profile deletion, due-review timestamps, and distinction between assisted and independent matching answers. Preserve these behaviors as the experience grows.

The review found that switching tabs discarded activity state. The redesigned shell addresses tab switching with retained pages and preserves the keyed learning subtree when a tablet rotates across the navigation breakpoint. Durable session recovery after process termination remains separate work.

| Priority | Finding and consequence | Next action |
| --- | --- | --- |
| P1 | `activeChildProvider` begins empty on every launch. My practice now provides a direct route to Family profiles, but learner selection is not restored on restart. | Add brief grown-up onboarding and persist the selected learner. Keep the new recovery path available for missing or deleted learners. |
| P1 | Only `personalized_practice.dart` records attempts. Ordinary matching, Family Train, library exploration, and word building do not populate reports. | Introduce a shared learning-session service with explicit activity/skill types. Keep exploration separate from assessed performance. |
| P1 | `PronunciationCatalog.approved` is empty. Every Listen action remains disabled with a recording-pending message. | Record, review, version, and bundle native pronunciation before introducing audio-led activities. |
| P1 | Personalization changes choice count and session length by age, then prioritizes due glyphs; new targets are otherwise random across all families. | Add a reviewed introductory sequence and a bounded mixture of review and new material. |
| P1 | The fixed `7 + 5` parent gate is predictable and can be solved by children in the target age range. It is not authentication. | Replace it with a varied grown-up interaction before sensitive settings and retain explicit confirmation before deletion. |
| P2 | Three consecutive independent matches reach the provisional mastery threshold, even within one session. Storage retains aggregates rather than attempt/session history. | Require evidence across sessions for stronger proficiency language; add minimal event history before promising weekly trends or cross-skill insights. |
| P2 | English/Amharic support is partial. My practice now follows the language chosen in Play, but profiles and reports remain English, vocabulary meanings remain English, and locale is session-only. | Centralize strings, review translations with a native speaker, and persist the language preference. |

The current parent report describes saved visual matching from My practice only: practiced glyphs, the provisional mastery threshold, submitted answers, accuracy including assisted correct answers, and due review. Ordinary Fidel Detective, Family Train, and word-building results remain outside that report. It does not establish pronunciation or reading proficiency, and the redesign does not expand that claim.

## Delivery roadmap

| Phase | Work | Acceptance criteria |
| --- | --- | --- |
| 1 — Continuous learning journey | Add first-run setup and learner selection; retain locale and learner preference; connect Home to a real next activity. Define session recovery after process termination. | A family can create/select a learner and complete practice without an unexplained dead end. Tab preservation remains covered by journey checks. Restart restores valid preferences; deleting the selected learner leaves a valid selection. No invented streaks, rewards, or progress figures. |
| 2 — Consistent learning evidence | Shared session/attempt recording for supported assessed activities, with learner, skill, activity, assistance, and timestamps; migration from existing aggregates. | Existing profile progress survives migration. Retry, hint, duplicate tap, storage failure, and learner-switch behavior are tested. Reports identify the evidence behind each metric and do not count browsing as mastery. |
| 3 — Reviewed learning and richer play | Educator-reviewed family progression and vocabulary; approved offline audio; then listening, tracing, and additional games built on the shared session model. Adapt instructions and workload to age. | Every shipped recording and curriculum item has provenance and review status. Audio interruption and offline playback work on devices. Hints and retries cannot inflate independent performance. New games have clear teaching objectives and achievable completion states. |
| 4 — Family insight and release quality | Useful parent recommendations, session history where justified, complete localization, device accessibility review, native packaging, and release evidence. | Parent guidance follows saved evidence. English/Amharic screens and Ethiopic glyphs work on phones and tablets with large text, screen readers, and reduced motion. Release gates below have recorded evidence. |

## Remaining release constraints

Follow [release-readiness.md](release-readiness.md). In particular:

- Permanent Android/iOS wrappers are not committed; CI currently generates temporary wrappers. Reviewed identifiers, signed builds, plugin linkage, and physical device testing remain necessary.
- Bundled fonts, license texts, and the source record in `mobile/assets/fonts/SOURCES.md` are now present; physical-device Ethiopic rendering and accessibility still need review.
- Native pronunciation, translations, structural hints, expanded Fidel coverage, and further reading content require educational review. Current illustrated vocabulary remains eight words.
- Current learning data is local SQLite; confirm actual native dependency behavior, backup/retention/deletion behavior, and accurate privacy disclosures before release.
- Commerce remains interface-only. Pricing approval, platform purchase adapters, verification, restore/refund behavior, and offline entitlement handling are separate work.
- Run required formatting, analysis, tests, native builds, and device checks on the final candidate. This redesign is not evidence that those release gates have passed.

## Validation for this working tree

Validated locally on Windows on December 17, 2026 with the CI-pinned Flutter 3.27.4 and Dart 3.6.2:

- `flutter analyze`: no issues.
- `flutter test`: all 53 unit and widget tests pass. Coverage includes the repeatable high-five response and finite motion, profile isolation and deletion, matching/hint evidence, word-building retries/completion and reduced-motion restart, profile-to-practice navigation, retained library/reading state across tabs and responsive breakpoint changes, and 320px layouts with 200% text in English and Amharic.
- `flutter test tool/capture_design_test.dart`: captures the implemented screens with bundled fonts for the [design gallery](../design/premium-preview.html), including completed game/word activities. Completion images come from scripted example sessions; the family screenshot uses an empty in-memory repository. No personal records are accessed.
- `git diff --check`: passes.

Windows SQLite tests used a test-only `sqlite3.dll` copy of the system `winsqlite3.dll` on the test process PATH; see `mobile/README.md`. This does not validate Android/iOS plugin linkage. Native builds, physical devices, screen readers, curriculum approval, and pronunciation review were not completed in this increment.
