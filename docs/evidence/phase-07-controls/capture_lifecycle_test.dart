@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/features/games/game_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/reading/reading_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../test/support/game_lifecycle_widget_fixture.dart';

var fontsLoaded = false;
Future<void> loadRealFonts() async {
  if (fontsLoaded) return;
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  fontsLoaded = true;
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final scrollable = find.byType(Scrollable).first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(finder, 140, scrollable: scrollable);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder control(String key) => find.byKey(ValueKey(key));

void main() {
  for (final amharic in [false, true]) {
    testWidgets(
        'capture actual four-game lifecycle UI with bundled fonts, AM=$amharic',
        (tester) async {
      await loadRealFonts();
      await tester.binding.setSurfaceSize(const Size(320, 740));
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final output = Directory('build/phase07-lifecycle-ui-validation/captures')
        ..createSync(recursive: true);
      final locale = amharic ? 'am' : 'en';
      for (final (name, screen, start) in <(String, Widget, String)>[
        (
          'detective',
          GameScreen(amharic: amharic),
          amharic ? 'እንጫወት' : 'Let’s play'
        ),
        (
          'practice',
          PersonalizedPractice(amharic: amharic),
          amharic ? 'የእኔን ልምምድ ጀምር' : 'Start personalized practice'
        ),
        (
          'train',
          FamilyTrainScreen(amharic: amharic),
          amharic ? 'የፊደል ባቡርን ጀምር' : 'Start Family Train'
        ),
        (
          'word',
          ReadingScreen(amharic: amharic),
          amharic ? 'ቃሉን ሥራ' : 'Build this word'
        ),
      ]) {
        final fixture = await LifecycleWidgetFixture.create(amharic: amharic);
        final boundaryKey = GlobalKey();
        try {
          await tester.pumpWidget(RepaintBoundary(
              key: boundaryKey,
              child: UncontrolledProviderScope(
                  container: fixture.container,
                  child: MaterialApp(
                      theme: fidelTheme(),
                      debugShowCheckedModeBanner: false,
                      builder: (context, child) => MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                              disableAnimations: true,
                              textScaler: TextScaler.linear(2)),
                          child: child!),
                      home: Scaffold(body: screen)))));
          await tester.pumpAndSettle();
          await tap(tester, find.text(start));
          final prompt = fixture.round.currentPrompt!;
          final choice = prompt.choices.firstWhere(
              (choice) => choice.enabled && choice.glyph == prompt.targetGlyph);
          await tap(
              tester,
              name == 'word'
                  ? find
                      .byKey(ValueKey('word-${choice.id.replaceAll('.', '-')}'))
                  : find.widgetWithText(OutlinedButton, choice.glyph));
          expect(fixture.round.completedItemCount, 1);
          Future<void> save(String suffix) async {
            expect(tester.takeException(), isNull);
            final boundary = boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image =
                (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
            final bytes = (await tester.runAsync(
                () => image.toByteData(format: ui.ImageByteFormat.png)))!;
            await tester.runAsync(() =>
                File('${output.path}/$name-$suffix-$locale-320-2x.png')
                    .writeAsBytes(bytes.buffer.asUint8List(
                        bytes.offsetInBytes, bytes.lengthInBytes)));
            image.dispose();
          }

          await reveal(tester, control('round-pause'));
          await save('controls');
          await tap(tester, control('round-pause'));
          expect(fixture.round.session!.status, LearningSessionStatus.paused);
          expect(find.byType(OutlinedButton), findsNothing);
          await reveal(tester, control('round-pause-panel'));
          await save('pause');
          await reveal(tester, control('round-resume'));
          await tap(tester, control('round-restart'));
          expect(control('round-confirm-retirement'), findsOneWidget);
          await save('restart-confirmation');
          await tap(tester, control('round-keep-playing'));
          await tap(tester, control('round-resume'));
          expect(fixture.round.session!.status, LearningSessionStatus.active);
          expect(fixture.round.completedItemCount, 1);
          expect(tester.takeException(), isNull);
        } finally {
          await fixture.close(tester);
        }
      }
    });
  }
}
