import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/games/family_train_screen.dart';
import 'package:fidel_kids/features/games/personalized_practice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('practice opens profiles and resumes after choosing an explorer',
      (tester) async {
    final repository = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repository.close);
    await repository.replaceAll([
      ChildProfile(id: 'one', ageBand: AgeBand.toddler),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        profileRepositoryProvider.overrideWith((ref) async => repository)
      ],
      child:
          MaterialApp(theme: fidelTheme(), home: const PersonalizedPractice()),
    ));
    await tapVisible(tester, find.text('Open Family profiles'));
    await tapVisible(tester, find.text('Explorer 1'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Start personalized practice'));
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
        await tester.pumpWidget(ProviderScope(
            child: MaterialApp(
                theme: fidelTheme(),
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(2)),
                    child: child!),
                home: screen)));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -650));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
