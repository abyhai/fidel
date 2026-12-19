import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/content/content_repository.dart';
import 'content_fixture.dart';
import 'learning_repository_contract.dart' show ContractTestRegistrar;

void contentRepositoryContract(Future<ContentStorage> Function() open,
    {ContractTestRegistrar? testRegistrar}) {
  final ContractTestRegistrar testCase = testRegistrar ??
      (description, body, {skip}) => test(description, body, skip: skip);
  late ContentStorage storage;
  late ContentRepository repository;
  setUp(() async {
    storage = await open();
    repository = ContentRepository(storage);
  });
  tearDown(() => repository.close());
  testCase(
      'empty is safe; activation is idempotent and explicit rollback retains history',
      () async {
    expect((await repository.load()).active, isNull);
    expect((await repository.load()).canRollback, isFalse);
    final first = reviewedContentFixture();
    await repository.activate(first.encode());
    expect((await repository.load()).canRollback, isFalse);
    final raw = await storage.read();
    await repository.activate(first.encode());
    expect(await storage.read(), raw);
    await repository.activate(reviewedContentFixture(version: 2).encode());
    expect((await repository.load()).canRollback, isTrue);
    await repository.rollback();
    expect((await repository.load()).active!.version, 1);
    await expectLater(
        repository.activate(first.encode()), throwsFormatException);
    await repository.rollback();
    expect((await repository.load()).active!.version, 2);
  });
  testCase(
      'same version different digest rejected; invalid import preserves active',
      () async {
    await repository.activate(reviewedContentFixture().encode());
    final before = await storage.read();
    await expectLater(
        repository
            .activate(reviewedContentFixture(title: 'Changed test').encode()),
        throwsFormatException);
    await expectLater(
        repository.activate('{"schemaVersion":0}'), throwsFormatException);
    expect(await storage.read(), before);
  });
  testCase('storage failure rolls back the whole mutation', () async {
    await repository.activate(reviewedContentFixture().encode());
    final before = await storage.read();
    await expectLater(
        storage.update((_) => throw const FormatException('injected')),
        throwsFormatException);
    expect(await storage.read(), before);
  });
  testCase(
      'corrupt active recovers previous offline and preserves damaged storage',
      () async {
    await repository.activate(reviewedContentFixture().encode());
    await repository.activate(reviewedContentFixture(version: 2).encode());
    await storage.update((raw) {
      final state = jsonDecode(raw!) as Map;
      state['active'] = 'corrupt';
      return jsonEncode(state);
    });
    final damaged = await storage.read();
    final recovered = await repository.load();
    expect(recovered.recovered, isTrue);
    expect(recovered.active!.version, 1);
    expect(await storage.read(), damaged);
    await repository.activate(reviewedContentFixture(version: 3).encode());
    await repository.rollback();
    expect((await repository.load()).active!.version, 1);
  });
  testCase(
      'no valid package falls back to bundled content without clearing evidence',
      () async {
    await repository.activate(reviewedContentFixture().encode());
    await storage.update((raw) {
      final state = jsonDecode(raw!) as Map;
      state['active'] = 'corrupt';
      return jsonEncode(state);
    });
    expect((await repository.load()).active, isNull);
    expect((await repository.load()).recovered, isTrue);
    expect(await storage.read(), isNotNull);
    await expectLater(repository.rollback(), throwsFormatException);
  });
  testCase('unknown storage schema fails visibly and cannot be overwritten',
      () async {
    await storage.update((_) =>
        '{"schemaVersion":"2","active":null,"previous":null,"identities":{},"versions":{}}');
    final before = await storage.read();
    await expectLater(repository.load(), throwsFormatException);
    await expectLater(repository.activate(reviewedContentFixture().encode()),
        throwsFormatException);
    expect(await storage.read(), before);
  });
}
