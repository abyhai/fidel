import 'package:fidel_kids/core/curriculum/curriculum_reference.dart';
import 'package:fidel_kids/core/curriculum/versioned_fidel_catalog.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/progress/practice_plan.dart';
import 'package:fidel_kids/core/reading/vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matching defaults preserve all approved age choices and lengths', () {
    const expected = [(2, 3), (3, 5), (4, 7)];
    for (var index = 0; index < AgeBand.values.length; index++) {
      final age = AgeBand.values[index];
      final configuration = MatchingConfiguration(ageBand: age);
      final legacyPlan = PracticePlan(age, ['ሀ', 'ሁ', 'ሀ']);
      expect(configuration.choices, expected[index].$1);
      expect(configuration.length, expected[index].$2);
      expect(legacyPlan.choices, expected[index].$1);
      expect(legacyPlan.length, expected[index].$2);
      expect(legacyPlan.due, ['ሀ', 'ሁ']);
      expect(() => legacyPlan.due.clear(), throwsUnsupportedError);
    }
  });

  test('explicit matching overrides remain available within existing bounds',
      () {
    final configuration =
        MatchingConfiguration(ageBand: AgeBand.toddler, choices: 4, length: 2);
    expect(configuration.choices, 4);
    expect(configuration.length, 2);
    for (final choices in [0, 1, 5]) {
      expect(
          () => MatchingConfiguration(
              ageBand: AgeBand.preschool, choices: choices),
          throwsArgumentError);
    }
    for (final length in [0, -1, 9007199254740992]) {
      expect(
          () =>
              MatchingConfiguration(ageBand: AgeBand.preschool, length: length),
          throwsArgumentError);
    }
  });

  test('review selection preserves supplied order, deduplicates and copies',
      () {
    final first = gameGlyphReference('ሁ');
    final second = gameGlyphReference('ሀ');
    final supplied = [first, second, first];
    final configuration = MatchingConfiguration(
        ageBand: AgeBand.preschool, reviewTargets: supplied);
    supplied.clear();
    expect(configuration.reviewTargets, [first, second]);
    expect(() => configuration.reviewTargets.clear(), throwsUnsupportedError);
    expect(resolveGameGlyph(first).glyph, 'ሁ');
  });

  test('unknown, future and non-glyph selections do not enter current games',
      () {
    for (final reference in [
      CurriculumItemReference(
          curriculumVersion: 'fidel-core-2',
          kind: CurriculumItemKind.glyph,
          itemId: 'fidel.glyph.u1200'),
      CurriculumItemReference(
          curriculumVersion: VersionedFidelCatalog.currentVersion,
          kind: CurriculumItemKind.glyph,
          itemId: 'fidel.glyph.u1207'),
      VersionedFidelCatalog.current.families.first.reference,
    ]) {
      expect(
          () => MatchingConfiguration(
              ageBand: AgeBand.preschool, reviewTargets: [reference]),
          throwsFormatException);
    }
    for (final glyph in ['', 'ሀሁ', 'A', 'ሇ']) {
      expect(() => gameGlyphReference(glyph), throwsFormatException);
    }
  });

  test('visible-copy configuration validates glyphs without approving meaning',
      () {
    for (final word in vocabulary) {
      expect(WordBuilderConfiguration(word).word, same(word));
    }
    // A synthetic sequence tests duplicate tile identities; no catalog is added.
    expect(
        WordBuilderConfiguration(
                const VocabularyWord('ሀሀ', 'Synthetic test tiles only'))
            .word
            .letters,
        ['ሀ', 'ሀ']);
    expect(
        () => WordBuilderConfiguration(
            const VocabularyWord('', 'Synthetic empty fixture')),
        throwsArgumentError);
    expect(
        () => WordBuilderConfiguration(
            const VocabularyWord('A', 'Synthetic unknown glyph fixture')),
        throwsFormatException);
    expect(VersionedFidelCatalog.current.approvedLessons, isEmpty);
  });
}
