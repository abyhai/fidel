import 'package:fidel_kids/core/audio/pronunciation_catalog.dart';
import 'package:fidel_kids/core/audio/pronunciation_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recording plan covers 231 unique core glyphs', () {
    final plan = PronunciationCatalog.recordingPlan;
    expect(plan.length, 231);
    expect(plan.values.toSet().length, 231);
    expect(plan['ሀ'], 'assets/audio/fidel/1200.mp3');
    expect(const PronunciationCatalog().assetFor('ሀ'), isNull);
  });
  testWidgets('unrecorded glyph cannot trigger playback', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: PronunciationButton(glyph: 'ሀ', amharic: false))));
    expect(find.text('Recording coming soon'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNull);
  });
}
