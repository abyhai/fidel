import 'dart:async';
import 'package:fidel_kids/core/profiles/child_profile.dart';
import 'package:fidel_kids/core/profiles/learning_repository.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackedRepository implements LearningRepository {
  int closeCount = 0;
  final closed = Completer<void>();

  @override
  Future<List<ChildProfile>> load() async => const [];

  @override
  void close() {
    closeCount++;
    if (!closed.isCompleted) closed.complete();
  }

  // Unused operations deliberately fail if these lifecycle tests call them.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a repository that opens after disposal is closed, not leaked',
      () async {
    final opening = Completer<LearningRepository>();
    final repository = _TrackedRepository();
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() => opening.future),
    ]);
    container.read(profileRepositoryProvider.future).ignore();
    container.dispose();
    opening.complete(repository);
    await repository.closed.future.timeout(const Duration(seconds: 2));
    expect(repository.closeCount, 1);
  });

  test('open failure is retryable and a successful connection closes once',
      () async {
    final repository = _TrackedRepository();
    var opens = 0;
    final container = ProviderContainer(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        if (opens++ == 0) throw StateError('Storage unavailable');
        return repository;
      }),
    ]);
    await expectLater(
        container.read(profileRepositoryProvider.future), throwsStateError);
    container.invalidate(profileRepositoryProvider);
    expect(await container.read(profileRepositoryProvider.future),
        same(repository));
    expect(opens, 2);
    expect(repository.closeCount, 0);
    container.dispose();
    expect(repository.closeCount, 1);
  });

  testWidgets(
      'family storage error explains preservation and retries the opener',
      (tester) async {
    final repository = _TrackedRepository();
    var opens = 0;
    await tester.pumpWidget(ProviderScope(overrides: [
      learningRepositoryOpenerProvider.overrideWithValue(() async {
        if (opens++ == 0) throw StateError('IndexedDB unavailable');
        return repository;
      }),
    ], child: const MaterialApp(home: ProfileScreen())));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Learning data could not be opened. Your saved data has not been reset.'),
        findsOneWidget);
    await tester.tap(find.text('Retry loading profiles'));
    await tester.pumpAndSettle();
    expect(opens, 2);
    expect(find.text('Retry loading profiles'), findsNothing);
    expect(find.text('Grown-ups: what is 7 + 5?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
