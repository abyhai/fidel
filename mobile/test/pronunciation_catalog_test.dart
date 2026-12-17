import 'package:fidel_kids/core/audio/pronunciation_catalog.dart';
import 'package:fidel_kids/core/audio/pronunciation_button.dart';
import 'package:fidel_kids/core/audio/audio_preference_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            home: Scaffold(
                body: PronunciationButton(glyph: 'ሀ', amharic: false)))));
    expect(find.text('Recording coming soon'), findsOneWidget);
    final listen = find.ancestor(
      of: find.text('Listen'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    expect(listen, findsOneWidget);
    expect(tester.widget<OutlinedButton>(listen).onPressed, isNull);
  });
  testWidgets('saved sound-off preference disables playback honestly',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(
        child: AudioPreferenceScope(
            soundEnabled: false,
            child: MaterialApp(
                home: Scaffold(
                    body: PronunciationButton(glyph: 'ሀ', amharic: false))))));
    expect(find.text('Sound is off'), findsOneWidget);
    expect(find.text('Recording coming soon'), findsOneWidget);
    expect(
        tester
            .widget<OutlinedButton>(
                find.byWidgetPredicate((widget) => widget is OutlinedButton))
            .onPressed,
        isNull);
  });
}
