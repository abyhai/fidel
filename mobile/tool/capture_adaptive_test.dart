@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/learning/durable_evidence.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import '../test/support/journey_app_fixture.dart';

void main() {
  testWidgets(
      'capture daily practice and adaptive hint with synthetic committed history',
      (tester) async {
    for (final family in {
      'Nunito': [
        'Nunito.ttf',
        'Nunito-600.ttf',
        'Nunito-700.ttf',
        'Nunito-800.ttf',
        'Nunito-900.ttf'
      ],
      'NotoSansEthiopic': ['NotoSansEthiopic.ttf', 'NotoSansEthiopic-700.ttf'],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final asset in family.value) {
        loader.addFont(rootBundle.load('assets/fonts/$asset'));
      }
      await loader.load();
    }
    tester.view.devicePixelRatio = 1;
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory('../design/previews/phase-10')
      ..createSync(recursive: true);
    for (final amharic in [false, true]) {
      await tester.binding.setSurfaceSize(
          amharic ? const Size(320, 900) : const Size(1100, 1000));
      final repository = await readyJourneyRepository(amharic: amharic);
      for (var i = 0; i < 2; i++) {
        final ticket = await repository.prepareEvidenceSession('test-explorer');
        var session = await repository.issueEvidenceSession(SessionIssueCommand(
            ticket: ticket,
            activity: const LearningActivity(
                LearningActivityKind.personalizedPractice),
            curriculumVersion: 'fidel-core-1',
            plannedItemCount: 1));
        session = (await repository.applyEvidenceCommand(
                DurableEvidenceCommand.beginPrompt(
                    sessionId: session.session.id,
                    expectedRevision: 0,
                    promptId: 'capture',
                    item: gameGlyphReference('ሀ'))))
            .next;
        await repository.applyEvidenceCommand(DurableEvidenceCommand.attempt(
            sessionId: session.session.id,
            expectedRevision: session.session.revision,
            correct: false,
            occurredAt:
                DateTime.now().toUtc().subtract(const Duration(days: 1))));
      }
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MediaQuery(
              data: MediaQueryData(
                  textScaler: TextScaler.linear(amharic ? 2 : 1),
                  disableAnimations: true),
              child: journeyApp(repository))));
      await tester.pumpAndSettle();
      Future<void> save(String name) async {
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final snapshot =
            (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
        final bytes = await tester.runAsync(
            () => snapshot.toByteData(format: ui.ImageByteFormat.png));
        await tester.runAsync(() => File('${directory.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List()));
        snapshot.dispose();
      }

      final today = find.textContaining(amharic ? 'ዛሬ፦' : 'Today:');
      final card = find.byKey(const ValueKey('daily-matching-card'));
      await tester.scrollUntilVisible(card, 180);
      await Scrollable.ensureVisible(tester.element(card), alignment: 0);
      expect(today, findsOneWidget);
      await tester.pumpAndSettle();
      await save(amharic ? 'daily-am-phone-2x' : 'daily-en-tablet');
      Future<void> tap(String text) async {
        final button = find.text(text);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap(amharic ? 'የእኔ ልምምድ' : 'My matching practice');
      await tap(amharic ? 'የእኔን ልምምድ ጀምር' : 'Start personalized practice');
      final hint = find.text(amharic
          ? 'በፈለግህ ጊዜ ፍንጭ መጠቀም ትችላለህ።'
          : 'You can use a hint whenever you like.');
      await tester.scrollUntilVisible(hint, 180);
      await tester.ensureVisible(hint);
      await tester.pumpAndSettle();
      await save(amharic ? 'hint-am-phone-2x' : 'hint-en-tablet');
      expect(
          (await repository.evidenceSummary('test-explorer'))
              .progress
              .values
              .single
              .state
              .independentCorrect,
          0);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
