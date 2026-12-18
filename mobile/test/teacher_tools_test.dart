@TestOn('vm')
library;

import 'dart:io';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';
import 'package:fidel_kids/core/documents/local_document_export.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/teacher/fidel_worksheet.dart';
import 'package:fidel_kids/features/teacher/teacher_screen.dart';
import 'package:fidel_kids/core/progress/adaptive_plan.dart';
import 'package:fidel_kids/core/progress/skill_mastery.dart';
import 'package:fidel_kids/core/games/framework/game_configuration.dart';
import 'package:fidel_kids/core/learning/learning_evidence.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/journey_app_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('long supported-practice labels wrap at 320px and 200% text',
      (tester) async {
    final repo = await readyJourneyRepository();
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async => repo),
      teacherPlanProvider('test-explorer').overrideWith(
          (ref) async => AdaptivePlan(DateTime.utc(2026, 12, 18), 2, [
                AdaptiveRecommendation(
                    SkillTarget(
                        LearningSkill.visualMatching, gameGlyphReference('ሀ')),
                    AdaptiveReason.recovery,
                    AdaptiveSupport.offerHint),
              ])),
    ]);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(320, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: fidelTheme(),
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: child!),
            home: const TeacherScreen())));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.textContaining('Supported practice'), 180);
    expect(tester.takeException(), isNull);
  });
  test('actual bilingual first/last-family PDFs generate with bundled fonts',
      () async {
    final directory = Directory('build/teacher-worksheets')
      ..createSync(recursive: true);
    for (final root in [FidelCatalog.roots.first, FidelCatalog.roots.last]) {
      for (final am in [false, true]) {
        final bytes = await buildFidelWorksheet(root: root, amharic: am);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(5000));
        await File(
                '${directory.path}/fidel-${root.toRadixString(16)}-${am ? 'am' : 'en'}.pdf')
            .writeAsBytes(bytes);
      }
    }
    await expectLater(
        buildFidelWorksheet(root: 0, amharic: false), throwsFormatException);
  });
  test(
      'document port validates limits and reports platform cancel/unavailable honestly',
      () async {
    const channel = MethodChannel('fidelkids/local_documents');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (final invalid in [
      '../profiles.sqlite',
      'fidel-secret.txt',
      'fidel-a.pdf/../../db'
    ]) {
      expect(
          () => exportLocalDocument(
              invalid, 'application/pdf', Uint8List.fromList([1])),
          throwsFormatException);
    }
    expect(
        () => exportLocalDocument(
            'fidel-test.pdf', 'application/pdf', Uint8List(0)),
        throwsFormatException);
    expect(
        () => exportLocalDocument('fidel-test.pdf', 'application/pdf',
            Uint8List(8 * 1024 * 1024 + 1)),
        throwsFormatException);
    for (final status in ['exported', 'cancelled', 'unavailable']) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'export');
        expect((call.arguments as Map)['filename'], 'fidel-test.pdf');
        return status;
      });
      expect(
          await exportLocalDocument(
              'fidel-test.pdf', 'application/pdf', Uint8List.fromList([1])),
          DocumentExportResult.values.byName(status));
    }
  });
  for (final am in [false, true]) {
    testWidgets(
        'teacher reference remains draft, isolated and safe at 320px/200%, am $am',
        (tester) async {
      final repo = await readyJourneyRepository(amharic: am);
      final before = (await repo.exportArchive()).encode();
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider.overrideWithValue(() async => repo)
      ]);
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(2)),
                  child: child!),
              home: const TeacherScreen())));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.text(am
              ? 'እስካሁን በአስተማሪ የጸደቁ ትምህርቶች አልተካተቱም።'
              : 'No educator-approved lessons are bundled yet.'),
          180);
      expect(
          find.textContaining(
              am ? 'የንባብ ደረጃ አይደለም' : 'not a reading placement'),
          findsOneWidget);
      expect((await repo.exportArchive()).encode(), before);
      final firstFamily =
          FidelFamily(FidelCatalog.roots.first).orders.join('  ');
      await tester.scrollUntilVisible(find.text(firstFamily), 180);
      await tester.tap(find.text(firstFamily));
      await tester.pumpAndSettle();
      final export =
          find.text(am ? 'ረቂቅ የመቅጃ ወረቀት ላክ' : 'Export draft copy sheet');
      await tester.scrollUntilVisible(export, 180);
      expect(export, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
