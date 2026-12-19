import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/content/lesson_matching.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/content/content_editor.dart';
import 'support/content_fixture.dart';

void main() {
  test('reviewed lesson uses only selected targets with bounded age defaults',
      () {
    final package = reviewedContentFixture();
    for (final age in AgeBand.values) {
      final config = lessonMatching(package, 'content.synthetic.lesson', age);
      expect(config.length, 1);
      expect(config.reviewTargets.single.itemId, 'fidel.glyph.u1200');
      expect(config.choices, [2, 3, 4][age.index]);
    }
  });
  test('unresolved lesson never falls through to random curriculum', () {
    expect(
        () => lessonMatching(reviewedContentFixture(),
            'content.synthetic.missing', AgeBand.toddler),
        throwsFormatException);
  });
  test(
      'CLI rollback exports an earlier reviewed snapshot without changing input',
      () {
    final first = reviewedContentFixture();
    final second = reviewedContentFixture(version: 2);
    final result = ContentEditor.run('rollback', second.encode(),
        options: {'previous-json': first.encode()});
    expect(result.text, first.encode());
    expect(second.version, 2);
    expect(
        () => ContentEditor.run('rollback', first.encode(),
            options: {'previous-json': second.encode()}),
        throwsFormatException);
  });
}
