# Versioned curriculum reference foundation

This is the first slice of Phase 05, supplying stable references needed by shared evidence. It merged through [PR #27](https://github.com/abyhai/fidel/pull/27), commit `f87394a97daeade287596b3ad9a1ef88be6d6b7f`, after all six exact-head checks passed. [CI evidence](evidence/phase-05-foundation/ci-checks.json) records the checked source. It wraps existing inventory with identity/review metadata while preserving app behavior, storage, assets and dependencies. Full Phase 05 remains incomplete until educational content and remaining intelligence features have real review evidence.

## Identity and compatibility

[`CurriculumItemReference`](../mobile/lib/core/curriculum/curriculum_reference.dart) is an immutable version-1 record with `curriculumVersion`, `kind` and `itemId`. Its new wire schema tag is the exact string `"1"`, avoiding native/web ambiguity in numeric type checks; [Dart documents this platform difference](https://dart.dev/resources/language/number-representation). The current snapshot is `fidel-core-1`; snapshot-qualified references compare by all three fields. Item IDs survive display reordering and later review-metadata snapshots.

| Existing item | Stable ID | Count |
| --- | --- | --- |
| Family rooted at U+1200 | `fidel.family.u1200` | 33 families |
| Glyph U+1200 | `fidel.glyph.u1200` | 231 glyphs |
| Existing order position 1 | `fidel.order.1` | Seven positions |

Unicode-derived IDs use canonical lowercase scalar values. Unknown record fields/versions, invalid kind namespaces, noncanonical scalars and invalid order positions are rejected. Syntactic validity does not prove that an item exists in the catalog or is educationally approved. Resolution requires the snapshot and exact item identity. Published snapshots are immutable: content or review changes require a new `curriculumVersion` while retaining item IDs. Historical references keep their original snapshot; later approval does not retroactively approve earlier evidence.

[`VersionedFidelCatalog`](../mobile/lib/core/curriculum/versioned_fidel_catalog.dart) exposes immutable family, glyph and order records with reciprocal references. Its current inventory preserves the original roots, display order and every glyph string. Existing `FidelCatalog` APIs and SQLite/IndexedDB glyph keys are unchanged. No stored progress migration is needed or implemented by this slice.

## Provenance and review

All **271 inherited records are draft**. Their provenance points to `mobile/lib/core/curriculum/fidel_catalog.dart` at repository revision `0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1`. This identifies the inherited source; it does not certify its teaching sequence, pronunciation or structural accuracy.

[`CurriculumReviewMetadata`](../mobile/lib/core/curriculum/curriculum_metadata.dart) records provenance and optional review evidence. An approved status requires a reviewer identifier, evidence identifier/reference, matching content version and UTC review date. These are validation contracts, not reviewer authentication or proof of educational sufficiency. Maintainers must verify the actual evidence before shipping approved content; an arbitrary nonempty string is not a substitute for a real review.

The current catalog defines **no lessons and no approved lesson selections**. `approvedLessons` validates the catalog first, excludes draft lessons and rejects approved lessons whose referenced dependencies remain draft. Traversal handles reciprocal family/glyph links without infinite recursion. Synthetic approved metadata exists only in tests.

No new pronunciation, shape attributes, transformations, exceptions, similarities, confusion sets, extended/labialized forms or beginner sequence is invented. Existing exploratory screens remain as before; this additive layer is not imported into their behavior. Approved audio and reviewed educational material remain external dependencies.

## Validation

The validator reports duplicate IDs, malformed/version-mismatched references, missing core entries, changed legacy glyph identity, inconsistent seven-order mappings, broken reciprocal membership, malformed provenance/review evidence and unapproved lesson dependencies. It checks exact inherited root/glyph membership as well as counts: a self-consistent replacement family cannot silently drop original core glyphs while keeping 33/231/7 totals. Reordering remains valid.

Implementation checkpoint: **`6e1ad5894f94fd8e82517c97c53e25b65cc86a95`**, based directly on merged main `0a8f43a3ceba57cca271fb74f49fc3c4fcb7c1c1`. The [structured evidence](evidence/phase-05-foundation/results.json) distinguishes this additive slice from the unmerged native/onboarding work.

| Check | Actual result |
| --- | --- |
| Whole native suite | PASS, **90 tests**: 70 existing plus 20 curriculum cases. `flutter test --no-pub --reporter expanded`. [Output](evidence/phase-05-foundation/native-tests.txt). |
| Actual Chrome / Edge | PASS, **51 each**: unchanged 31 repository assertions plus the same 20 curriculum cases, registered in the existing top-level browser entry. [Chrome](evidence/phase-05-foundation/chrome-tests.txt), [Edge](evidence/phase-05-foundation/edge-tests.txt). |
| Analysis / formatting | PASS, no issues; six changed/new Dart files, zero format changes. [Analysis](evidence/phase-05-foundation/analyze.txt), [format](evidence/phase-05-foundation/format.txt). Older unrelated main formatting debt belongs to Phase 02. |
| Enforced lock | PASS, offline enforced resolution and unchanged pubspec/lock. [Output](evidence/phase-05-foundation/pub-enforced.txt). |
| Node guards / automation | PASS, **26 tests**, planning/offline/server checks. [Output](evidence/phase-05-foundation/node-tests.txt). |
| Independent review | Approved source, inventory integrity, metadata/approval boundaries, exact string tags and additive browser registration. No unresolved source blocker. |

Actual Chrome first reproduced the numeric-tag issue with 19 passed and one failed case; its [pre-correction log](evidence/phase-05-foundation/chrome-before-string-tags.txt) is retained. The final string codec keeps those rejection cases and adds numeric/bool/null/noncanonical tag coverage. No tests were skipped or weakened to obtain the final pass.

All six applicable PR checks passed: [Flutter](https://github.com/abyhai/fidel/actions/runs/50145819733), [Chrome/Edge](https://github.com/abyhai/fidel/actions/runs/50145819644), [Android/iOS](https://github.com/abyhai/fidel/actions/runs/50145819755) and [planning](https://github.com/abyhai/fidel/actions/runs/50145819657). This domain-only slice claims no new UI screenshots or physical-device behavior. Main's original native jobs generate temporary SDK projects; permanent-project evidence belongs to PR #25. No local native build is claimed for this slice.

## Remaining acceptance

Phase 05 still needs reviewed extended forms, vocabulary IDs/provenance, pronunciation and structural rules, family-specific comparisons/highlights, confusion-aware distractors, progressive hints and an approved beginner sequence. Content-package/editor/import/rollback tooling remains Phase 15. This foundation supplies shared references without approving new educational or commercial decisions.

Permanent native integration and onboarding are separate [PR #25](https://github.com/abyhai/fidel/pull/25) and [PR #26](https://github.com/abyhai/fidel/pull/26). The owner approved OS-managed backups and 90-day detailed history; [decisions](privacy-decisions.md) now govern the next evidence adapters. This reference slice adds no collection or backup service.
