@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/design/fidel_theme.dart';
import 'package:fidel_kids/core/entitlements/purchase_gateway.dart';
import 'package:fidel_kids/core/entitlements/purchase_providers.dart';
import 'package:fidel_kids/core/entitlements/lifetime_entitlement.dart';
import 'package:fidel_kids/core/journey/journey_controller.dart';
import 'package:fidel_kids/core/localization/fidel_strings.dart';
import 'package:fidel_kids/core/grownups/grown_up_gate.dart';
import 'package:fidel_kids/core/storage/profile_providers.dart';
import 'package:fidel_kids/features/profiles/lifetime_access_screen.dart';
import 'package:fidel_kids/features/profiles/profile_screen.dart';
import 'lifetime_purchase_test.dart';
import 'support/journey_app_fixture.dart';
import 'support/unlock_grown_up.dart';
import 'support/memory_purchase_journal.dart';

Future<void> tapPurchaseControl(WidgetTester tester, String label) async {
  final target = find.text(label);
  await revealPurchaseControl(tester, target);
  await tester.tap(target.last);
  await tester.pumpAndSettle();
}

Future<void> revealPurchaseControl(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(target, 160);
  }
  await tester.ensureVisible(target.last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'Family purchase controls require grown-up interaction and default preview cannot grant access',
      (tester) async {
    final repository = await readyJourneyRepository();
    final before = (await repository.exportArchive()).encode();
    await tester.pumpWidget(journeyApp(repository,
        child: MaterialApp(theme: fidelTheme(), home: const ProfileScreen())));
    await tester.pumpAndSettle();
    expect(find.byType(GrownUpGate), findsOneWidget);
    expect(find.text('Lifetime access'), findsNothing);
    await unlockGrownUp(tester);
    await tapPurchaseControl(tester, 'Lifetime access');
    expect(find.byType(LifetimeAccessScreen), findsOneWidget);
    expect(
        find.text(const FidelStrings(false).message('purchase.status_unknown')),
        findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await tapPurchaseControl(
        tester, const FidelStrings(false).message('purchase.restore'));
    expect(
        find.text(const FidelStrings(false)
            .message('purchase.verification_unavailable')),
        findsOneWidget);
    expect(find.text(const FidelStrings(false).message('purchase.no_purchase')),
        findsNothing);
    expect((await repository.exportArchive()).encode(), before);
    expect(tester.takeException(), isNull);
  });
  for (final am in [false, true]) {
    testWidgets(
        'store price/pending/restore/revocation stays adult-only and preserves history at 320px/200%, am $am',
        (tester) async {
      final repository = await readyJourneyRepository(amharic: am);
      final before = (await repository.exportArchive()).encode();
      final store = FakeStore()..outcome = PurchaseOutcome.pending;
      final container = ProviderContainer(overrides: [
        learningRepositoryOpenerProvider
            .overrideWithValue(() async => repository),
        purchaseGatewayProvider.overrideWithValue(store),
        purchaseJournalProvider.overrideWithValue(MemoryPurchaseJournal()),
        lifetimeProductIdProvider.overrideWithValue('test.lifetime'),
      ]);
      addTearDown(container.dispose);
      await container.read(journeyProvider.notifier).ready;
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: fidelTheme(),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!),
              home: const LifetimeAccessScreen())));
      await tester.pumpAndSettle();
      final strings = FidelStrings(am);
      final buy = strings.message('purchase.buy', ['TEST PRICE']);
      await tapPurchaseControl(tester, buy);
      expect(store.purchases, 1);
      expect(container.read(lifetimePurchaseProvider).entitlement.status,
          EntitlementStatus.unknown);
      await revealPurchaseControl(
          tester, find.widgetWithText(FilledButton, buy));
      expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, buy))
              .onPressed,
          isNull);
      await tapPurchaseControl(tester, strings.message('purchase.restore'));
      expect(container.read(lifetimePurchaseProvider).entitlement.status,
          EntitlementStatus.unknown);
      store.verified = VerificationResult.verifiedLifetime;
      await tapPurchaseControl(tester, strings.message('purchase.restore'));
      expect(container.read(lifetimePurchaseProvider).entitlement.status,
          EntitlementStatus.lifetime);
      expect(find.widgetWithText(FilledButton, buy), findsNothing);
      store.verified = VerificationResult.verifiedNoPurchase;
      await tapPurchaseControl(tester, strings.message('purchase.restore'));
      expect(container.read(lifetimePurchaseProvider).entitlement.status,
          EntitlementStatus.free);
      expect(store.purchases, 1);
      expect((await repository.exportArchive()).encode(), before);
      expect(tester.takeException(), isNull);
    });
  }
}
