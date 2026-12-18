@TestOn('vm')
library;

import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/curriculum/fidel_catalog.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'support/journey_app_fixture.dart';

void main() {
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 180,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('practice opens profiles and resumes after choosing an explorer',
      (tester) async {
    final database = sqlite3.openInMemory();
    final repository = SqliteProfileRepository(database);
    addTearDown(repository.close);
    await repository.replaceAll([
      ChildProfile(id: 'one', ageBand: AgeBand.toddler),
    ]);
    await tester.pumpWidget(journeyApp(
      repository,
      child:
          MaterialApp(theme: fidelTheme(), home: const PersonalizedPractice()),
    ));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Open Family profiles'));
    await tapVisible(tester, find.text('Explorer 1'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    final start =
        find.widgetWithText(FilledButton, 'Start personalized practice');
    final staleStart = tester.widget<FilledButton>(start).onPressed!;
    await tapVisible(tester, start);
    expect(find.text('Find this letter'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    final target = tester
        .widget<Text>(find.byWidgetPredicate(
            (widget) => widget is Text && widget.style?.fontSize == 92))
        .data!;
    await tapVisible(tester, find.widgetWithText(OutlinedButton, target));
    expect(find.text('Well done!'), findsOneWidget);
    final report = await repository.learningReport('one', DateTime.now());
    expect(report.practiced, 1);
    expect(report.attempts, 1);
    staleStart();
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
    expect(
        database.select(
            "SELECT id FROM learning_sessions WHERE record_type = 'session'"),
        hasLength(1));
    expect(
        (await repository.evidenceSummary('one'))
            .activities
            .values
            .single
            .attempts,
        1);
  });

  for (final amharic in [false, true]) {
    testWidgets(
        'train and practice fit narrow phones with large text, Amharic: $amharic',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final screen in [
        FamilyTrainScreen(amharic: amharic),
        PersonalizedPractice(amharic: amharic),
      ]) {
        final repository = await readyJourneyRepository(amharic: amharic);
        await tester.pumpWidget(KeyedSubtree(
            key: ValueKey(screen.runtimeType),
            child: journeyApp(repository,
                child: MaterialApp(
                    theme: fidelTheme(),
                    builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(2)),
                        child: child!),
                    home: screen))));
        await tester.pumpAndSettle();
        await tapVisible(
            tester,
            find.text(screen is FamilyTrainScreen
                ? (amharic ? 'የፊደል ባቡርን ጀምር' : 'Start Family Train')
                : (amharic ? 'የእኔን ልምምድ ጀምር' : 'Start personalized practice')));
        expect(tester.takeException(), isNull);
        String target;
        if (screen is FamilyTrainScreen) {
          final heading =
              find.text(amharic ? 'ቀጣዩን ፊደል ምረጥ' : 'Which letter comes next?');
          await tester.scrollUntilVisible(heading, 180,
              scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(heading);
          await tester.pumpAndSettle();
          expect(find.byType(OutlinedButton), findsNWidgets(7));
          final visibleGlyphs = tester
              .widgetList<Text>(find.descendant(
                  of: find.byType(OutlinedButton), matching: find.byType(Text)))
              .map((text) => text.data)
              .toSet();
          // The production engine chooses a family randomly. Read its actual
          // choices and match the unchanged catalog instead of fixing its RNG.
          target = FidelCatalog.families
              .firstWhere(
                  (family) => family.orders.every(visibleGlyphs.contains))
              .orders
              .first;
        } else {
          final prompt = find.byWidgetPredicate(
              (widget) => widget is Text && widget.style?.fontSize == 92);
          await tester.scrollUntilVisible(prompt, -180,
              scrollable: find.byType(Scrollable).first);
          target = tester.widget<Text>(prompt).data!;
        }
        final choice = find.widgetWithText(OutlinedButton, target);
        await tapVisible(tester, choice);
        await tester.scrollUntilVisible(
            find.text(amharic ? 'በጣም ጥሩ!' : 'Well done!'), 180,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(amharic ? 'በጣም ጥሩ!' : 'Well done!'), findsOneWidget);
        await tester.scrollUntilVisible(
            find.text(screen is FamilyTrainScreen ? '1 / 7' : '1 / 5'), -180,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(screen is FamilyTrainScreen ? '1 / 7' : '1 / 5'),
            findsOneWidget);
        if (screen is FamilyTrainScreen) {
          await tester.scrollUntilVisible(choice, 180,
              scrollable: find.byType(Scrollable).first);
          expect(tester.widget<OutlinedButton>(choice).onPressed, isNull);
        }
        expect(
            (await repository.evidenceSummary('test-explorer'))
                .activities
                .values
                .single
                .attempts,
            1);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
