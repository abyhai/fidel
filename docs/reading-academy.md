# Reading Academy and Story Forest

Phase 09 engineering slice, based on main `6dbce75755a3aa04c0d69457ca9d81ccd349a7f5`.
This is partial implementation, not a reviewed reading curriculum or release approval.

## Current behavior

The eight inherited words, meanings, original illustrations, indexed repeated tiles,
celebration and acknowledged Word Builder recorder are preserved. The word explorer
adds Food/Home/Nature/Family/Objects filters and Standard/Large text. Filters keep
the existing order, restrict Previous/Next to the selection, and retire unfinished
rounds through the existing lifecycle bridge before changing words. Selecting the
current category does nothing. Word text wraps instead of scaling down. Word
controls expand and collapse immediately when reduced motion is enabled.

Story Forest opens through the same bridge. Unfinished rounds require existing
leave confirmation; saving work blocks navigation, including captured stale callbacks.
The bundled library honestly says stories are being prepared. No stories, phrases,
sentences or approved recordings are bundled.

The reader supports reviewed passage lists, illustrated pages, Previous/Next,
Read again, adjustable text, scrolling and back navigation offline. Tests use
explicitly synthetic fixtures, never imported by production code. Unknown/draft
passage IDs expose no text. Page callbacks reject repeated activation and content
replacement. Category/display/page state is ephemeral across process restart.

## Content architecture and review

`core/reading/reading_catalog.dart` defines an immutable compiled package with a
version, stable word/art/passage IDs, categories, stage tags, pages, provenance and
existing `CurriculumReviewMetadata`. Inherited package `reading.1` contains eight
draft words and eight draft art records, with source paths and baseline revision.
The unchanged painter moved to `features/reading/word_illustration.dart`; the package
references only those eight bundled original illustrations.

Construction rejects malformed versions/IDs, duplicate IDs, missing provenance,
unknown artwork, blank words/pages/titles and empty passages. Approved records need
nonempty evidence, reviewer/reference, UTC review date and exact package version.
Approved text also requires approved referenced artwork. The full compiled package
is validated before `approvedPassages` exposes child content. These checks validate
records, not reviewer identity, licensing or educational adequacy. A human must
review text/meaning/picture associations and provenance. Change the package version
when content, mappings or review change; carry forward approval only with evidence
for that exact version.

Stage tags describe content kinds, not age placement, approved progression,
prerequisite rules or mastery thresholds. The inherited word explorer remains
draft exploration, not an approved lesson. No new dependencies, database migrations
or network calls exist. Import tooling and new artwork types remain future work.

## Learning evidence and privacy

Word/category browsing, text size, page turns and rereads create no session,
attempt, mastery or reading-proficiency claim. Existing retained-tab behavior and
learner-switch owner registration remain; confirmed switches reset word/category.
Word Builder still records `wordTileSequencing`: visible copying, not independent
reading, spelling, pronunciation or comprehension. Exact retries, original learner
binding, expiry and report definitions are unchanged.

Future comprehension/sequencing requires distinct reviewed tasks/skills and
backward-compatible SQLite/IndexedDB version fences before collecting evidence.
Do not count page turns, rereads, assistance or audio playback as independent reading.

## Validation and remaining acceptance

Baseline: 531 native tests passed before edits. Final results are recorded in the
[handoff](phase-09-handoff.md). Run `flutter test tool/capture_reading_test.dart`
from `mobile/` to reproduce real-font, synthetic-profile captures:

- [English tablet words](../design/previews/phase-09/words-en-tablet.png)
- [Amharic phone words at 200%](../design/previews/phase-09/words-am-phone-2x.png)
- [English tablet Story Forest](../design/previews/phase-09/forest-en-tablet.png)
- [Amharic phone Story Forest at 200%](../design/previews/phase-09/forest-am-phone-2x.png)
- [Actual Chrome Story Forest with origin stopped offline](evidence/phase-09/offline-story-forest-chrome.png)
- [Actual Edge Story Forest with origin stopped offline](evidence/phase-09/offline-story-forest-edge.png)

Widget renders are not device or human accessibility acceptance. New translations
and categories require native-speaker/educator review. Reviewed expanded words,
progression, original/licensed stories, matching illustrations, tap-to-hear,
synchronized highlighting, picture comprehension, sentence/story sequencing,
distinct assessed reading evidence and accurate reports remain required. Physical
Android/iOS playback, screen readers, keyboard/device QA and final hosted acceptance
are separate gates.
