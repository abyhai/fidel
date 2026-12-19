import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/localization/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'every catalog entry resolves in both languages without missing placeholders',
      () {
    for (final entry in fidelMessages.entries) {
      final args = List<Object?>.generate(entry.value.$3, (i) => 'value-$i');
      for (final am in [false, true]) {
        final value = FidelStrings(am).message(entry.key, args);
        expect(value.trim(), isNotEmpty, reason: entry.key);
        expect(RegExp(r'\{p\d+\}').hasMatch(value), isFalse, reason: entry.key);
        for (final arg in args) {
          expect(value, contains(arg.toString()), reason: entry.key);
        }
      }
    }
  });
  test(
      'unknown keys, wrong arity and negative counts fail instead of English fallback',
      () {
    expect(() => const FidelStrings(true).message('unknown-key'),
        throwsArgumentError);
    expect(() => const FidelStrings(false).message('summary.matching'),
        throwsArgumentError);
    expect(
        () => const FidelStrings(false).earnedStars(-1), throwsArgumentError);
  });
  test('zero, one and many use plural forms with persistent numeric values',
      () {
    const en = FidelStrings(false), am = FidelStrings(true);
    expect(en.earnedStars(0), '0 earned stars');
    expect(en.earnedStars(1), '1 earned star');
    expect(en.earnedStars(2), '2 earned stars');
    expect(en.familyCount(1), '1 Fidel family');
    expect(en.familyCount(2), '2 Fidel families');
    expect(en.matchingSummary(1, 0),
        '1 saved matching answer · 0 letters due for review');
    expect(en.matchingSummary(2, 1),
        '2 saved matching answers · 1 letter due for review');
    for (final count in [0, 1, 2, 19]) {
      expect(am.earnedStars(count), contains('$count'));
      expect(am.familyCount(count), contains('$count'));
    }
  });
  test(
      'feedback keys retain immutable arguments and resolve again after language changes',
      () {
    final args = <Object?>[3];
    final message = FidelMessage('count.earned_stars.other', args);
    args[0] = 99;
    expect(message.resolve(false), '3 earned stars');
    expect(message.resolve(true), '3 የተገኙ ኮከቦች');
  });
}
