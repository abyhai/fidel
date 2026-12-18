import 'package:fidel_kids/core/curriculum/curriculum_metadata.dart';
import 'package:fidel_kids/core/reading/reading_catalog.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

CurriculumReviewMetadata readingReview(
        {bool approved = false,
        String version = 'test.1',
        bool provenance = true,
        bool evidence = true}) =>
    CurriculumReviewMetadata(
        status: approved
            ? CurriculumReviewStatus.approved
            : CurriculumReviewStatus.draft,
        provenance: provenance
            ? const [
                CurriculumProvenance(
                    sourceId: 'synthetic-test',
                    sourceReference: 'test fixture',
                    sourceRevision: '1')
              ]
            : [],
        reviewEvidence: approved && evidence
            ? [
                CurriculumReviewEvidence(
                    evidenceId: 'test-only',
                    reviewerId: 'synthetic',
                    evidenceReference:
                        'test fixture; not an educational approval',
                    contentVersion: version,
                    reviewedAt: DateTime.utc(2026, 12, 18)),
              ]
            : []);

/// Synthetic test-only content, never part of the bundled child library.
ReadingCatalog readingFixture(
        {bool approved = true,
        bool artApproved = true,
        String reviewVersion = 'test.1',
        bool evidence = true,
        String illustrationId = 'reading.art.house',
        List<ReadingPage>? pages,
        String id = 'reading.story.fixture'}) =>
    ReadingCatalog(version: 'test.1', words: const [], illustrations: [
      ReadingIllustration(
          id: 'reading.art.house',
          legacyIndex: 1,
          review: readingReview(approved: artApproved))
    ], passages: [
      ReadingPassage(
          id: id,
          title: 'Synthetic story',
          stage: ReadingStage.stories,
          review: readingReview(
              approved: approved, version: reviewVersion, evidence: evidence),
          pages: pages ??
              [
                ReadingPage(
                    text: 'Synthetic first page.',
                    illustrationId: illustrationId),
                ReadingPage(
                    text: 'Synthetic last page.',
                    illustrationId: illustrationId),
              ])
    ]);

void main() {
  test('bundled package preserves vocabulary, artwork and draft boundary', () {
    final catalog = ReadingCatalog.bundled;
    expect(catalog.version, 'reading.1');
    expect(catalog.words.map((item) => item.word), orderedEquals(vocabulary));
    expect(catalog.words.map((item) => item.id).toSet().length, 8);
    expect(
        catalog.words.map(
            (item) => catalog.illustration(item.illustrationId).legacyIndex),
        orderedEquals(List.generate(8, (i) => i)));
    expect(
        catalog.words.every((item) =>
            item.review.status == CurriculumReviewStatus.draft &&
            item.review.reviewEvidence.isEmpty),
        isTrue);
    expect(
        catalog.illustrations.every(
            (item) => item.review.status == CurriculumReviewStatus.draft),
        isTrue);
    expect(catalog.approvedPassages, isEmpty);
    expect(catalog.passages, isEmpty);
    expect(() => catalog.words.clear(), throwsUnsupportedError);
  });

  test('draft passages remain hidden and reviewed passages are immutable', () {
    expect(readingFixture(approved: false).approvedPassages, isEmpty);
    final catalog = readingFixture();
    expect(catalog.approvedPassages.single.pages.length, 2);
    expect(() => catalog.approvedPassages.clear(), throwsUnsupportedError);
    expect(() => catalog.passages.single.pages.clear(), throwsUnsupportedError);
  });

  test('review gates reject missing or stale evidence and draft artwork', () {
    expect(() => readingFixture(evidence: false), throwsFormatException);
    expect(
        () => readingFixture(reviewVersion: 'test.0'), throwsFormatException);
    expect(() => readingFixture(artApproved: false), throwsFormatException);
  });

  test('page integrity rejects missing artwork, empty pages and blank text',
      () {
    expect(() => readingFixture(illustrationId: 'reading.art.missing'),
        throwsFormatException);
    expect(() => readingFixture(pages: []), throwsFormatException);
    expect(
        () => readingFixture(pages: const [
              ReadingPage(text: ' ', illustrationId: 'reading.art.house')
            ]),
        throwsFormatException);
  });

  test('package rejects invalid versions, duplicate IDs and missing provenance',
      () {
    final catalog = readingFixture();
    expect(
        () => ReadingCatalog(
            version: '', words: [], illustrations: [], passages: []),
        throwsFormatException);
    expect(
        () => ReadingCatalog(
            version: 'test.1',
            words: [],
            illustrations: catalog.illustrations,
            passages: [...catalog.passages, ...catalog.passages]),
        throwsFormatException);
    expect(
        () => ReadingCatalog(
                version: 'test.1',
                words: [],
                passages: [],
                illustrations: [
                  ReadingIllustration(
                      id: 'reading.art.house',
                      legacyIndex: 1,
                      review: readingReview(provenance: false))
                ]),
        throwsFormatException);
    expect(() => readingFixture(id: 'bad'), throwsFormatException);
  });
}
