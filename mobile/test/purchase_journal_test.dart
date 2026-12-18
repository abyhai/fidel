@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/entitlements/purchase_journal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fidelkids/purchase_journal');
  const journal = NativePurchaseJournal();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
      'native requests contain no product, receipt, learner or payment payload',
      () async {
    var pending = false;
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, isNull);
      methods.add(call.method);
      switch (call.method) {
        case 'read':
          return pending;
        case 'mark':
          pending = true;
          return true;
        case 'clear':
          pending = false;
          return true;
      }
      throw StateError('Unknown method');
    });
    expect(await journal.hasPendingPurchase(), isFalse);
    await journal.markPending();
    expect(await journal.hasPendingPurchase(), isTrue);
    await journal.clearPending();
    expect(await journal.hasPendingPurchase(), isFalse);
    expect(methods, ['read', 'mark', 'read', 'clear', 'read']);
  });

  test('unsupported, malformed and failed native responses fail closed',
      () async {
    await expectLater(
        journal.hasPendingPurchase(), throwsA(isA<MissingPluginException>()));
    for (final response in [null, 'true', 1, false]) {
      messenger.setMockMethodCallHandler(channel, (_) async => response);
      if (response is! bool) {
        await expectLater(journal.hasPendingPurchase(), throwsStateError);
      }
      await expectLater(journal.markPending(), throwsStateError);
      await expectLater(journal.clearPending(), throwsStateError);
    }
    messenger.setMockMethodCallHandler(
        channel, (_) async => throw PlatformException(code: 'unavailable'));
    await expectLater(
        journal.hasPendingPurchase(), throwsA(isA<PlatformException>()));
  });
}
