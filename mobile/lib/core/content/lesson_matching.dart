import 'dart:math' as math;
import '../curriculum/versioned_fidel_catalog.dart';
import '../games/framework/game_configuration.dart';
import '../profiles/child_profile.dart';
import 'content_entry.dart';
import 'content_json.dart';
import 'content_package.dart';
import 'content_repository.dart';

/// A bounded selection of the existing visual-copy task, not placement or a
/// reading assessment. Round length never exhausts the reviewed target list and
/// falls through to random unselected curriculum.
MatchingConfiguration lessonMatching(
    ContentPackage package, String lessonId, AgeBand age) {
  requireLessonRuntime(package);
  final lesson = package.entries[lessonId];
  if (lesson == null ||
      lesson.kind != ContentKind.lesson ||
      !contentList(lesson.data['ageBands']).contains(age.name)) {
    throw const FormatException('Lesson is not available for this age group');
  }
  final defaults = MatchingDefaults(age);
  final config = package.entries[lesson.data['gameConfigId']];
  final ids = lesson.lessonItems;
  if (config != null && !ids.every(contentIds(config.data['items']).contains)) {
    throw const FormatException(
        'Lesson targets differ from game configuration');
  }
  final length = math.min(
      ids.length,
      math.min(
          defaults.length,
          config == null
              ? defaults.length
              : contentInteger(config.data['length'])));
  return MatchingConfiguration(
      ageBand: age,
      choices: math.min(
          defaults.choices,
          config == null
              ? defaults.choices
              : contentInteger(config.data['choices'])),
      length: length,
      reviewTargets: ids.take(length).map((id) => VersionedFidelCatalog
          .current.glyphs
          .singleWhere((glyph) => glyph.reference.itemId == id)
          .reference));
}
