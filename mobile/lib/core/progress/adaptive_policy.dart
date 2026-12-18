import '../curriculum/curriculum_metadata.dart';
import '../games/framework/game_configuration.dart';
import 'adaptive_plan.dart';
import 'skill_mastery.dart';

/// Reviewed configuration, never inferred from selected child answers.
final class AdaptivePolicy {
  AdaptivePolicy({
    required this.version,
    required this.review,
    Map<SkillTarget, Iterable<SkillTarget>> prerequisites = const {},
    Map<String, Iterable<String>> confusionPairs = const {},
  })  : prerequisites = Map.unmodifiable(prerequisites
            .map((k, v) => MapEntry(k, List<SkillTarget>.unmodifiable(v)))),
        confusionPairs = Map.unmodifiable(confusionPairs
            .map((k, v) => MapEntry(k, List<String>.unmodifiable(v)))) {
    if (!RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$').hasMatch(version)) {
      throw const FormatException('Invalid adaptive policy version');
    }
    for (final entry in this.prerequisites.entries) {
      resolveGameGlyph(entry.key.item);
      for (final key in entry.value) {
        resolveGameGlyph(key.item);
      }
    }
    for (final pair in this.confusionPairs.entries) {
      gameGlyphReference(pair.key);
      if (pair.value.isEmpty ||
          pair.value.toSet().length != pair.value.length ||
          pair.value.contains(pair.key)) {
        throw const FormatException('Invalid confusion pair');
      }
      for (final glyph in pair.value) {
        gameGlyphReference(glyph);
      }
    }
    if (review.provenance.isEmpty ||
        review.provenance.any((p) => [
              p.sourceId,
              p.sourceReference,
              p.sourceRevision
            ].any((s) => s.trim().isEmpty))) {
      throw const FormatException('Missing policy provenance');
    }
    if (approved &&
        (review.reviewEvidence.isEmpty ||
            review.reviewEvidence.any((e) =>
                e.contentVersion != version ||
                !e.reviewedAt.isUtc ||
                [e.evidenceId, e.reviewerId, e.evidenceReference]
                    .any((s) => s.trim().isEmpty)))) {
      throw const FormatException('Missing exact-version policy review');
    }
  }
  final String version;
  final CurriculumReviewMetadata review;
  final Map<SkillTarget, List<SkillTarget>> prerequisites;
  final Map<String, List<String>> confusionPairs;
  bool get approved => review.status == CurriculumReviewStatus.approved;
  AdaptiveTarget candidate(SkillTarget target) => AdaptiveTarget(target,
      prerequisites: approved ? prerequisites[target] ?? const [] : const []);
  Map<String, List<String>> get activeConfusions =>
      approved ? confusionPairs : const {};
}

final bundledAdaptivePolicy = AdaptivePolicy(
  version: 'adaptive-content.1',
  review: CurriculumReviewMetadata(
      status: CurriculumReviewStatus.draft,
      provenance: const [
        CurriculumProvenance(
            sourceId: 'fidel.adaptive',
            sourceReference: 'docs/adaptive-learning.md',
            sourceRevision: 'adaptive-content.1'),
      ]),
);
