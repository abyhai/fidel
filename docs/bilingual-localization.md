# Bilingual localization and retained routes

Phase 14 engineering, based on teacher head
`dc4409a2af3654e0d7e7ad9a68a71647eebaa6a5` ([PR #49](https://github.com/abyhai/fidel/pull/49)).
The existing persisted English/Amharic setting, bundled fonts, curriculum and
retained game/navigation owners are preserved. No learner schema, curriculum
reference, skill rule, aggregate or entitlement changes.

## Central messages and review

`mobile/lib/core/localization/messages.json` contains 392 English/Amharic message
pairs with explicit placeholders and per-message review status. All are currently
**draft**; no native-speaker review is fabricated. Existing paired UI copy was
moved mechanically, with previously English-only Family controls, loading states,
brand semantics and dialog labels added as draft translations. App/PDF metadata
and language endonyms are explicit central entries too. Inherited educational
glyphs, order terms, draft Latin transliteration and word meanings remain content,
not newly approved UI translations. The reference page explains the distinction
between the Amharic UI, Ethiopic script, draft transliteration and a Ge’ez course.

`node tool/generate-localization.mjs` validates the catalog and generates the
immutable Dart table. `--check` compares all generated tokens while preserving
literal whitespace, so normal Dart formatting remains mandatory. Missing/empty
locales, unsupported fields, malformed or mismatched placeholders and stale review
hashes fail. Future reviewed entries need an actual reviewer/reference, canonical
date and SHA-256 of the exact bilingual wording. These records are provenance,
not reviewer authentication or automatic linguistic approval.

The source check validates 437 static message references and rejects new direct
English Text/label/tooltip literals in production UI paths. It is a conservative
guard, not a replacement for human review of indirect/dynamic content. Runtime
unknown keys and wrong argument counts fail instead of silently showing English.
Plural messages use the existing locked Intl 0.19.0 rules; declaring it directly
does not change its resolved version/hash. Counts remain actual retained data.
Missing Amharic word/progress semantics now include the relevant ordinal/count;
English singular/plural family and matching summaries are explicit.

## Language changes without new evidence

`FidelLanguageScope` wraps the Navigator, so pushed activities/readers inherit a
saved language change. Constructor language remains the fallback in standalone
hosts. No route, game, receipt or learner owner is recreated just to translate.
`FidelMessage` stores immutable keys/arguments for temporary activity feedback,
resolving at render time instead of freezing a previously selected language.
The real reading/practice regressions compare exact session envelopes across
language changes and continue the same assisted round afterward. Language still
persists through the existing transactional preferences repository.

Family delete/restore dialogs scroll at large text. The decorative profile glyph
scales within its avatar and is excluded from redundant semantics; learner labels
remain readable. Original colors, art, tactile controls and fonts are retained.
Six actual font-loaded captures show Family, reading feedback and reference UI in
English tablet and Amharic 320px/200% views at
[the preview directory](../design/previews/phase-14/).

## Validation and remaining review

Catalog tests exercise every entry in both languages, strict arity, plural counts
and immutable feedback. Native integration changes language during an actual
reading round and on a pushed practice route without rewriting evidence. Node
tests cover missing locales/placeholders, generation drift, direct-English labels
and exact review binding; CI runs them before Flutter validation. The full browser
walkthrough switches to Amharic during a real wrong answer, checks exact envelopes
and summaries, switches back and finishes the same assisted word.

Final counts, build results, source hashes and browser artifacts are recorded with
the PR. Native-speaker/educator wording and translation review, physical-device
screen-reader/keyboard checks and commercial acceptance remain outstanding. This
engineering does not make the app a reviewed pronunciation or Ge’ez course, and
does not approve a commercial release.

Final local validation: all 618 native tests, 343 tests each in Chrome/Edge, 78 Node tests, clean analysis, 206-file unchanged formatting, enforced offline lock and 25 planning documents pass. Both final release builds pass (96.6s/55.3s) with 41 offline assets. Six actual UI captures pass; both full browser activity/teacher-download/learner-switch/offline flows pass, including language round trips with exact saved-evidence checks. [Source hashes/results](evidence/phase-14/local-validation.json), [Chrome](evidence/phase-14/chrome-walkthrough.json) and [Edge](evidence/phase-14/edge-walkthrough.json). None of the 392 draft messages is falsely marked reviewed; native-speaker, physical-device and human accessibility acceptance remain.
