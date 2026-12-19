import 'dart:math';
import 'package:fidel_kids/core/grownups/grown_up_challenge.dart';
import 'package:fidel_kids/core/grownups/grown_up_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('injected randomness is reproducible and challenges vary', () {
    final a = Random(32), b = Random(32);
    final questions = <String>{};
    for (var i = 0; i < 30; i++) {
      final x = GrownUpChallenge.generate(a), y = GrownUpChallenge.generate(b);
      expect(x.answers, y.answers);
      expect(x.left, y.left);
      expect(x.right, y.right);
      expect(x.answers.toSet().length, 3);
      expect(x.answers.where((v) => v == x.solution).length, 1);
      questions.add('${x.left}+${x.right}');
    }
    expect(questions.length, greaterThan(20));
  });
  testWidgets(
      'incorrect input stays gated and rebuild does not reroll challenge',
      (tester) async {
    var unlocks = 0, generations = 0;
    final key = GlobalKey();
    Widget app() => MaterialApp(
        home: Scaffold(
            body: GrownUpGate(
                key: key,
                createChallenge: () {
                  generations++;
                  return const GrownUpChallenge(18, 9, [25, 27, 30]);
                },
                onUnlocked: () => unlocks++)));
    await tester.pumpWidget(app());
    await tester.tap(find.text('25'));
    await tester.pump();
    expect(unlocks, 0);
    expect(find.text('Please try again.'), findsOneWidget);
    await tester.pumpWidget(app());
    expect(generations, 1);
    expect(find.textContaining('18 + 9'), findsOneWidget);
    await tester.tap(find.text('27'));
    expect(unlocks, 1);
  });
}
