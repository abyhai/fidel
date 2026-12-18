import '../curriculum/curriculum_metadata.dart';
import 'vocabulary.dart';

enum ReadingCategory { food, home, nature, family, objects }

/// Content stages, not age assignments, prerequisite rules or mastery levels.
enum ReadingStage { firstWords, phrases, sentences, stories }

final class ReadingIllustration {
  const ReadingIllustration({
    required this.id,
    required this.legacyIndex,
    required this.review,
  });
  final String id;
  final int legacyIndex;
  final CurriculumReviewMetadata review;
}

final class ReadingWord {
  const ReadingWord({
    required this.id,
    required this.word,
    required this.category,
    required this.illustrationId,
    required this.review,
  });
  final String id;
  final VocabularyWord word;
  final ReadingCategory category;
  final String illustrationId;
  final CurriculumReviewMetadata review;
}

final class ReadingPage {
  const ReadingPage({required this.text, required this.illustrationId});
  final String text;
  final String illustrationId;
}

final class ReadingPassage {
  ReadingPassage({
    required this.id,
    required this.title,
    required this.stage,
    required Iterable<ReadingPage> pages,
    required this.review,
  }) : pages = List.unmodifiable(pages);
  final String id;
  final String title;
  final ReadingStage stage;
  final List<ReadingPage> pages;
  final CurriculumReviewMetadata review;
}

/// Compiled offline content. A version change is required when text, meanings,
/// categories, artwork mappings or review records change. Approval records are
/// evidence references, not authentication or proof of educational adequacy.
final class ReadingCatalog {
  ReadingCatalog({
    required this.version,
    required Iterable<ReadingWord> words,
    required Iterable<ReadingIllustration> illustrations,
    required Iterable<ReadingPassage> passages,
  })  : words = List.unmodifiable(words),
        illustrations = List.unmodifiable(illustrations),
        passages = List.unmodifiable(passages) {
    _validate();
  }

  final String version;
  final List<ReadingWord> words;
  final List<ReadingIllustration> illustrations;
  final List<ReadingPassage> passages;

  ReadingIllustration illustration(String id) =>
      illustrations.singleWhere((item) => item.id == id);

  /// Validate the entire package before exposing any reviewed child content.
  /// Draft inherited words remain available only in the existing word explorer.
  List<ReadingPassage> get approvedPassages => List.unmodifiable(passages
      .where((item) => item.review.status == CurriculumReviewStatus.approved));

  void _validate() {
    void require(bool valid, String message) {
      if (!valid) throw FormatException(message);
    }

    bool nonblank(String value) => value.trim().isNotEmpty;
    require(RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$').hasMatch(version),
        'Invalid reading version');
    final ids = <String>{};
    void record(String id, CurriculumReviewMetadata review) {
      require(
          RegExp(r'^reading\.[a-z]+\.[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(id) &&
              ids.add(id),
          'Invalid or duplicate reading ID');
      require(
          review.provenance.isNotEmpty &&
              review.provenance.every((source) =>
                  nonblank(source.sourceId) &&
                  nonblank(source.sourceReference) &&
                  nonblank(source.sourceRevision)),
          'Missing reading provenance');
      if (review.status == CurriculumReviewStatus.approved) {
        require(
            review.reviewEvidence.isNotEmpty &&
                review.reviewEvidence.every((evidence) =>
                    nonblank(evidence.evidenceId) &&
                    nonblank(evidence.reviewerId) &&
                    nonblank(evidence.evidenceReference) &&
                    evidence.contentVersion == version &&
                    evidence.reviewedAt.isUtc),
            'Missing or stale reading review evidence');
      }
    }

    final artIds = <String>{};
    for (final art in illustrations) {
      record(art.id, art.review);
      require(art.legacyIndex >= 0 && art.legacyIndex < vocabulary.length,
          'Unknown bundled illustration');
      artIds.add(art.id);
    }
    void dependency(String id, CurriculumReviewMetadata review) {
      require(artIds.contains(id), 'Missing reading illustration');
      if (review.status == CurriculumReviewStatus.approved) {
        require(
            illustration(id).review.status == CurriculumReviewStatus.approved,
            'Reviewed reading requires reviewed artwork');
      }
    }

    for (final word in words) {
      record(word.id, word.review);
      require(nonblank(word.word.word) && nonblank(word.word.meaning),
          'Empty reading word');
      dependency(word.illustrationId, word.review);
    }
    for (final passage in passages) {
      record(passage.id, passage.review);
      require(
          nonblank(passage.title) &&
              passage.pages.isNotEmpty &&
              passage.stage != ReadingStage.firstWords,
          'Invalid reading passage');
      for (final page in passage.pages) {
        require(nonblank(page.text), 'Empty reading page');
        dependency(page.illustrationId, passage.review);
      }
    }
  }

  static final bundled = _inherited();

  static ReadingCatalog _inherited() {
    final textReview = CurriculumReviewMetadata(
        status: CurriculumReviewStatus.draft,
        provenance: const [
          CurriculumProvenance(
              sourceId: 'fidel-inherited-vocabulary',
              sourceReference: 'mobile/lib/core/reading/vocabulary.dart',
              sourceRevision: '6dbce75755a3aa04c0d69457ca9d81ccd349a7f5')
        ]);
    final artReview = CurriculumReviewMetadata(
        status: CurriculumReviewStatus.draft,
        provenance: const [
          CurriculumProvenance(
              sourceId: 'fidel-original-word-art',
              sourceReference:
                  'mobile/lib/features/reading/reading_screen.dart#_WordIllustration',
              sourceRevision: '6dbce75755a3aa04c0d69457ca9d81ccd349a7f5')
        ]);
    const names = [
      'honey',
      'house',
      'water',
      'sun',
      'milk',
      'mother',
      'father',
      'book'
    ];
    const categories = [
      ReadingCategory.food,
      ReadingCategory.home,
      ReadingCategory.nature,
      ReadingCategory.nature,
      ReadingCategory.food,
      ReadingCategory.family,
      ReadingCategory.family,
      ReadingCategory.objects
    ];
    return ReadingCatalog(version: 'reading.1', words: [
      for (var i = 0; i < vocabulary.length; i++)
        ReadingWord(
            id: 'reading.word.${names[i]}',
            word: vocabulary[i],
            category: categories[i],
            illustrationId: 'reading.art.${names[i]}',
            review: textReview),
    ], illustrations: [
      for (var i = 0; i < names.length; i++)
        ReadingIllustration(
            id: 'reading.art.${names[i]}', legacyIndex: i, review: artReview),
    ], passages: const []);
  }
}
