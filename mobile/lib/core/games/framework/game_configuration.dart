import '../../curriculum/curriculum_reference.dart';
import '../../curriculum/versioned_fidel_catalog.dart';
import '../../profiles/child_profile.dart';
import '../../reading/vocabulary.dart';

/// Existing age defaults, not an adaptive algorithm or a mastery threshold.
final class MatchingDefaults {
  const MatchingDefaults(this.ageBand);
  final AgeBand ageBand;
  int get choices => switch (ageBand) {
        AgeBand.toddler => 2,
        AgeBand.preschool => 3,
        AgeBand.earlyReader => 4,
      };
  int get length => switch (ageBand) {
        AgeBand.toddler => 3,
        AgeBand.preschool => 5,
        AgeBand.earlyReader => 7,
      };
}

/// Ephemeral launch configuration. These values are not persisted as child data.
abstract class GameConfiguration {
  const GameConfiguration();
}

final class MatchingConfiguration extends GameConfiguration {
  MatchingConfiguration({
    required this.ageBand,
    int? choices,
    int? length,
    Iterable<CurriculumItemReference> reviewTargets = const [],
    Map<String, Iterable<String>> confusionChoices = const {},
  })  : choices = choices ?? MatchingDefaults(ageBand).choices,
        length = length ?? MatchingDefaults(ageBand).length,
        reviewTargets = List.unmodifiable(reviewTargets.toSet()),
        confusionChoices = Map.unmodifiable(confusionChoices
            .map((k, v) => MapEntry(k, List<String>.unmodifiable(v)))) {
    if (this.choices < 2 || this.choices > 4) {
      throw ArgumentError.value(this.choices, 'choices');
    }
    if (this.length < 1 || this.length > 9007199254740991) {
      throw ArgumentError.value(this.length, 'length');
    }
    for (final reference in this.reviewTargets) {
      resolveGameGlyph(reference);
    }
    for (final entry in this.confusionChoices.entries) {
      gameGlyphReference(entry.key);
      for (final glyph in entry.value) {
        gameGlyphReference(glyph);
        if (glyph == entry.key) {
          throw const FormatException('Confusion choice equals target');
        }
      }
    }
  }
  final AgeBand ageBand;
  final int choices, length;
  final List<CurriculumItemReference> reviewTargets;
  final Map<String, List<String>> confusionChoices;
}

/// Train remains one complete seven-order family at every age.
final class FamilyTrainConfiguration extends GameConfiguration {
  const FamilyTrainConfiguration();
}

/// A caller selects the existing visible-copy task's word. This does not assign
/// a vocabulary ID, approve its meaning, or assess reading/spelling ability.
final class WordBuilderConfiguration extends GameConfiguration {
  WordBuilderConfiguration(this.word) {
    if (word.letters.isEmpty) {
      throw ArgumentError.value(word.word, 'word', 'Expected visible tiles');
    }
    for (final glyph in word.letters) {
      gameGlyphReference(glyph);
    }
  }
  final VocabularyWord word;
}

CurriculumItemReference gameGlyphReference(String glyph) {
  if (glyph.runes.length != 1) {
    throw const FormatException('Expected one existing catalog glyph');
  }
  final reference = CurriculumItemReference(
    curriculumVersion: VersionedFidelCatalog.currentVersion,
    kind: CurriculumItemKind.glyph,
    itemId: VersionedFidelCatalog.glyphId(glyph.runes.single),
  );
  resolveGameGlyph(reference);
  return reference;
}

/// Uses only the inherited visual inventory. Draft metadata is not an approved
/// lesson, pronunciation, structural rule, or beginner sequence.
FidelGlyphDefinition resolveGameGlyph(CurriculumItemReference reference) {
  final item = VersionedFidelCatalog.current.resolve(reference);
  if (item is! FidelGlyphDefinition) {
    throw const FormatException('Unsupported game glyph reference');
  }
  return item;
}
