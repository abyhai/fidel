# Picture-led Kitchen refinement

The owner supplied a screenshot of the Kitchen's nine small, text-led rows on
2026-12-20. Dish icons were small, locked labels used low-contrast disabled
styling, and star accounting occupied the leading banner. This focused Phase 12
follow-up is based on Home candidate `03eac239bfd8ac1663c8255557b3bcdf27caf9cf`
(PR #73), with main `135716d96cc700204f66341eece32edfbb48166f` unchanged.

## Presentation

`kitchen_recipe_gallery.dart` separates Kitchen presentation from the existing
session/repository owner. Buna welcomes the child, and nine small recipe slots
fill with stars only for the corresponding saved recipe IDs. Large original
vector dish illustrations allow choosing before reading. The entire card,
including the picture, responds to taps and keyboard activation. Each card has
one explicit localized button label with its level, earned or locked state.
Locked cards retain navy text and a lock icon; they cannot start a recipe.

Breakfast, lunch and dinner retain their existing order and recipe membership.
Content below 560px and large text use one column; wider content uses two, or
three above 900px. The map can use up to 1080px while active missions retain the
existing 760px reading width. Companion-led world selectors retain ChoiceChip
keyboard behavior with explicit checked semantics and a separate check icon.
Saved play and Fidel counts remain distinct in a compact strip.

There is one added draft English/Amharic UI instruction. Recipe content,
ingredients, age-specific steps and choice counts, hints, 3/6-star unlocks,
replay rules, local storage and grown-up recipe gates are unchanged. Dish art is
illustrative pretend-play scenery, not reviewed recipe or nutrition guidance.
No external assets, dependencies, backend, audio, assessed evidence or child data fields
are added.

## Evidence and limits

The existing Kitchen session/reward baseline passes all 19 tests. New widget
coverage checks all nine picture targets in English/Amharic at phone, tablet
and landscape sizes with normal/200% text; readable disabled lock semantics;
saved-ID-specific stickers and replay; and keyboard activation. Existing
Kitchen save-failure/retry, adult gate, age-adapted activity, world switching
and other life-world regressions are retained without weakened assertions.

The capture tool explicitly loads bundled fonts and waits for all five initial
mascot images to decode. [Review captures](../design/previews/kitchen-layout/README.md)
include ordinary empty profiles and a separate fixture with six saved informal
play completions (three recipes and three other world missions), created
through real repository transactions. They are synthetic test profiles, not
child history or proof of educational review.

Final isolated Home-plus-Kitchen validation: all 754 Flutter tests pass,
analysis reports no issues, and all 264 Dart files pass pinned formatting.
All 16 final gallery/capture tests and all 27 localization/planning guard tests
pass; generated catalog tokens and planning links/status are valid. The normal
release web build succeeds (109.8s) and finalizes 41 offline assets. The combined
working-tree Android debug APK builds (28.5s), retaining existing NDK version
warnings; no native configuration or SDK was changed.

Pre-existing local Play/Train edits remain separate; their previously recorded
five-versus-seven mascot-count test mismatch is not included in the isolated
candidate and its assertion is unchanged. No Android device is attached and
iOS cannot be validated locally on Windows. Hosted native/browser integration,
physical-device accessibility, native-speaker and supervised family usability
review remain acceptance requirements. No merge or release is implied.
