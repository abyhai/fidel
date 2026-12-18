@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/content/content_storage_web.dart';
import 'package:fidel_kids/core/content/content_repository.dart';
import '../support/content_repository_contract.dart';
import '../support/content_fixture.dart';

void main() {
  var sequence = 0;
  final names = <String>[];
  String nextName() {
    final name =
        'fidel_content_test_${DateTime.now().microsecondsSinceEpoch}_${sequence++}';
    names.add(name);
    return name;
  }

  tearDown(() async {
    for (final name in names) {
      final done = Completer<void>();
      final request = web.window.indexedDB.deleteDatabase(name);
      request.onsuccess = ((web.Event _) => done.complete()).toJS;
      request.onerror = ((web.Event _) =>
          done.completeError(StateError('Test database deletion failed'))).toJS;
      await done.future.timeout(const Duration(seconds: 5));
    }
    names.clear();
  });
  group('Browser content transactions', () {
    contentRepositoryContract(
        () => IndexedDbContentStorage.open(name: nextName()));
  });
  test(
      'restart and concurrent connections retain one atomic known-good snapshot',
      () async {
    final name = nextName();
    final a = ContentRepository(await IndexedDbContentStorage.open(name: name));
    final b = ContentRepository(await IndexedDbContentStorage.open(name: name));
    try {
      await a.activate(reviewedContentFixture().encode());
      expect((await b.load()).active!.version, 1);
      await Future.wait([
        a.activate(reviewedContentFixture(version: 2).encode()),
        b.activate(reviewedContentFixture(version: 2).encode())
      ]);
      a.close();
      final c =
          ContentRepository(await IndexedDbContentStorage.open(name: name));
      try {
        expect((await c.load()).active!.version, 2);
        await c.rollback();
        expect((await c.load()).active!.version, 1);
      } finally {
        c.close();
      }
    } finally {
      a.close();
      b.close();
    }
  });
}
