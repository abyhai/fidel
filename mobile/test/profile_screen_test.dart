import 'support/unlock_grown_up.dart';
import 'package:fidel_kids/core/storage/profile_database.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  testWidgets('parent gate controls profile creation', (tester) async {
    final repo = SqliteProfileRepository(sqlite3.openInMemory());
    addTearDown(repo.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [profileRepositoryProvider.overrideWith((ref) async => repo)],
      child: const MaterialApp(home: ProfileScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Add child profile'), findsNothing);
    await unlockGrownUp(tester, correct: false);
    await tester.pumpAndSettle();
    expect(find.text('Please try again.'), findsOneWidget);
    await unlockGrownUp(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add child profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add child profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ages 4–5'));
    await tester.pumpAndSettle();
    expect(find.text('Explorer 1'), findsOneWidget);
    expect((await repo.load()).length, 1);
    await tester.ensureVisible(find.byTooltip('Delete Explorer 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Explorer 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await repo.load()).length, 1);
    await tester.ensureVisible(find.text('Lock grown-up controls'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lock grown-up controls'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete Explorer 1'), findsNothing);
  });
}
