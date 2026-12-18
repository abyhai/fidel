import 'dart:async';
import 'support/memory_purchase_journal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/entitlements/lifetime_entitlement.dart';
import 'package:fidel_kids/core/entitlements/purchase_gateway.dart';
import 'package:fidel_kids/core/entitlements/lifetime_purchase_controller.dart';

final class FakeStore implements PurchaseGateway {
  LifetimeOffer? offer = const LifetimeOffer(
      productId: 'test.lifetime', localizedPrice: 'TEST PRICE');
  PurchaseOutcome outcome = PurchaseOutcome.verificationRequired;
  VerificationResult verified = VerificationResult.unavailable;
  int offers = 0, purchases = 0, restores = 0;
  bool throwPurchase = false, throwVerify = false;
  Completer<PurchaseOutcome>? delayed;
  @override
  Future<LifetimeOffer?> loadOffer() async {
    offers++;
    return offer;
  }

  @override
  Future<PurchaseOutcome> purchase(LifetimeOffer offer) async {
    purchases++;
    if (throwPurchase) throw StateError('Synthetic interruption');
    return delayed?.future ?? outcome;
  }

  @override
  Future<VerificationResult> restoreAndVerify() async {
    restores++;
    if (throwVerify) throw StateError('Synthetic verification outage');
    return verified;
  }
}

void main() {
  test('missing or invalid owner SKU cannot query, restore or purchase',
      () async {
    for (final id in <String?>[null, '', 'bad sku']) {
      final store = FakeStore()..verified = VerificationResult.verifiedLifetime;
      final controller = LifetimePurchaseController(store,
          journal: MemoryPurchaseJournal(), productId: id);
      await controller.loadOffer();
      await controller.restore();
      await controller.purchase();
      expect(controller.state.entitlement.status, EntitlementStatus.unknown);
      expect([store.offers, store.purchases, store.restores], [0, 0, 0]);
      controller.dispose();
    }
  });
  test(
      'price comes only from the matching store SKU and stale offer is cleared',
      () async {
    final store = FakeStore();
    final controller = LifetimePurchaseController(store,
        journal: MemoryPurchaseJournal(), productId: 'test.lifetime');
    await controller.loadOffer();
    expect(controller.state.offer!.localizedPrice, 'TEST PRICE');
    for (final invalid in [
      null,
      const LifetimeOffer(productId: 'other', localizedPrice: 'TEST'),
      const LifetimeOffer(productId: 'test.lifetime', localizedPrice: ' ')
    ]) {
      store.offer = invalid;
      await controller.loadOffer();
      await controller.purchase();
      expect(controller.state.offer, isNull);
      expect(store.purchases, 0);
    }
    controller.dispose();
  });
  for (final outcome in [
    PurchaseOutcome.cancelled,
    PurchaseOutcome.pending,
    PurchaseOutcome.failed
  ]) {
    test('$outcome never grants access', () async {
      final store = FakeStore()..outcome = outcome;
      final controller = LifetimePurchaseController(store,
          journal: MemoryPurchaseJournal(), productId: 'test.lifetime');
      await controller.loadOffer();
      await controller.purchase();
      expect(controller.state.entitlement.status, EntitlementStatus.unknown);
      expect(store.restores, 0);
      expect(controller.state.unresolvedPurchase,
          outcome == PurchaseOutcome.pending);
      controller.dispose();
    });
  }
  test(
      'callback requires trusted verification; unavailable differs from no purchase',
      () async {
    final store = FakeStore();
    final controller = LifetimePurchaseController(store,
        journal: MemoryPurchaseJournal(), productId: 'test.lifetime');
    await controller.loadOffer();
    await controller.purchase();
    expect(controller.state.entitlement.status, EntitlementStatus.unknown);
    expect(controller.state.notice,
        LifetimePurchaseNotice.verificationUnavailable);
    expect(controller.state.canPurchase, isFalse);
    store.verified = VerificationResult.verifiedLifetime;
    await controller.restore();
    expect(controller.state.entitlement.status, EntitlementStatus.lifetime);
    expect(controller.state.canPurchase, isFalse);
    store.verified = VerificationResult.unavailable;
    await controller.restore();
    expect(controller.state.entitlement.status, EntitlementStatus.lifetime);
    store.verified = VerificationResult.verifiedNoPurchase;
    await controller.restore();
    expect(controller.state.entitlement.status, EntitlementStatus.free);
    expect(controller.state.notice, LifetimePurchaseNotice.noPurchaseVerified);
    expect(controller.state.canPurchase, isTrue);
    controller.dispose();
  });
  test('pending and interrupted transactions cannot issue a second purchase',
      () async {
    for (final interrupted in [false, true]) {
      final store = FakeStore()
        ..outcome = PurchaseOutcome.pending
        ..throwPurchase = interrupted;
      final controller = LifetimePurchaseController(store,
          journal: MemoryPurchaseJournal(), productId: 'test.lifetime');
      await controller.loadOffer();
      await controller.purchase();
      await controller.loadOffer();
      await controller.purchase();
      expect(store.purchases, 1);
      expect(controller.state.unresolvedPurchase, isTrue);
      await controller.restore();
      expect(controller.state.unresolvedPurchase, isTrue);
      store.verified = VerificationResult.verifiedNoPurchase;
      await controller.restore();
      expect(controller.state.unresolvedPurchase, isFalse);
      controller.dispose();
    }
  });
  test(
      'concurrent clicks serialize and disposal cannot publish a late callback',
      () async {
    final store = FakeStore()..delayed = Completer<PurchaseOutcome>();
    final controller = LifetimePurchaseController(store,
        journal: MemoryPurchaseJournal(), productId: 'test.lifetime');
    await controller.loadOffer();
    final first = controller.purchase();
    await controller.purchase();
    await controller.restore();
    expect(store.purchases, 1);
    expect(store.restores, 0);
    controller.dispose();
    store.delayed!.complete(PurchaseOutcome.verificationRequired);
    await first;
    expect(store.restores, 0);
  });
  test(
      'verification outage retains verified access and never alters sample access',
      () async {
    final store = FakeStore()..throwVerify = true;
    final controller = LifetimePurchaseController(store,
        journal: MemoryPurchaseJournal(),
        productId: 'test.lifetime',
        trustedInitial: const LifetimeEntitlement(EntitlementStatus.lifetime));
    await controller.restore();
    expect(controller.state.entitlement.status, EntitlementStatus.lifetime);
    expect(controller.state.entitlement.allows(LearningAccess.sample), isTrue);
    expect(
        const LifetimeEntitlement(EntitlementStatus.unknown)
            .allows(LearningAccess.sample),
        isTrue);
    controller.dispose();
  });
  test('production default is explicitly unavailable, never a success mock',
      () async {
    const gateway = UnavailablePurchaseGateway();
    expect(await gateway.loadOffer(), isNull);
    expect(await gateway.restoreAndVerify(), VerificationResult.unavailable);
  });
}
