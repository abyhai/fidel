import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:fidel_kids/core/entitlements/lifetime_entitlement.dart';
import 'package:fidel_kids/core/entitlements/lifetime_purchase_controller.dart';
import 'package:fidel_kids/core/entitlements/purchase_gateway.dart';
import 'support/memory_purchase_journal.dart';
import 'lifetime_purchase_test.dart' show FakeStore;

void main() {
  LifetimePurchaseController controller(
          FakeStore store, MemoryPurchaseJournal journal) =>
      LifetimePurchaseController(store,
          productId: 'test.lifetime', journal: journal);

  test(
      'pending/interrupted purchase survives controller restart without granting access',
      () async {
    for (final interrupted in [false, true]) {
      final journal = MemoryPurchaseJournal();
      final store = FakeStore()
        ..outcome = PurchaseOutcome.pending
        ..throwPurchase = interrupted;
      final first = controller(store, journal);
      await first.loadOffer();
      await first.purchase();
      expect(journal.pending, isTrue);
      first.dispose();
      final restarted = controller(store, journal);
      await restarted.loadOffer();
      await restarted.purchase();
      expect(store.purchases, 1);
      expect(restarted.state.unresolvedPurchase, isTrue);
      expect(restarted.state.entitlement.status, EntitlementStatus.unknown);
      await restarted.restore();
      expect(journal.pending, isTrue);
      expect(restarted.state.canPurchase, isFalse);
      store.verified = VerificationResult.verifiedNoPurchase;
      await restarted.restore();
      expect(journal.pending, isFalse);
      expect(restarted.state.canPurchase, isTrue);
      restarted.dispose();
    }
  });

  test('marker is durable before the store is invoked, including disposal',
      () async {
    final journal = MemoryPurchaseJournal();
    final store = FakeStore()..delayed = Completer<PurchaseOutcome>();
    final first = controller(store, journal);
    await first.loadOffer();
    final purchase = first.purchase();
    await Future<void>.delayed(Duration.zero);
    expect(store.purchases, 1);
    expect(journal.pending, isTrue);
    first.dispose();
    store.delayed!.complete(PurchaseOutcome.cancelled);
    await purchase;
    // A late result after disposal cannot clear a later controller's guard.
    expect(journal.pending, isTrue);
    final restarted = controller(store, journal);
    await restarted.loadOffer();
    expect(restarted.state.canPurchase, isFalse);
    restarted.dispose();
  });

  test(
      'unreadable journal cannot enable a purchase; trusted restore can repair it',
      () async {
    final journal = MemoryPurchaseJournal()..failRead = true;
    final store = FakeStore();
    final subject = controller(store, journal);
    await subject.loadOffer();
    await subject.purchase();
    expect(store.purchases, 0);
    expect(store.offers, 0);
    expect(subject.state.canPurchase, isFalse);
    await subject.restore();
    expect(subject.state.journalReady, isFalse);
    store.verified = VerificationResult.verifiedNoPurchase;
    await subject.restore();
    await subject.loadOffer();
    expect(subject.state.canPurchase, isTrue);
    subject.dispose();
  });

  test('failed marker write never starts store purchase', () async {
    final journal = MemoryPurchaseJournal()..failMark = true;
    final store = FakeStore();
    final subject = controller(store, journal);
    await subject.loadOffer();
    await subject.purchase();
    expect(store.purchases, 0);
    expect(subject.state.canPurchase, isFalse);
    expect(subject.state.entitlement.status, EntitlementStatus.unknown);
    subject.dispose();
  });

  test(
      'failed marker removal blocks retry until authoritative reconciliation persists',
      () async {
    final journal = MemoryPurchaseJournal()..failClear = true;
    final store = FakeStore()..outcome = PurchaseOutcome.cancelled;
    final subject = controller(store, journal);
    await subject.loadOffer();
    await subject.purchase();
    expect(journal.pending, isTrue);
    await subject.purchase();
    expect(store.purchases, 1);
    store.verified = VerificationResult.verifiedNoPurchase;
    await subject.restore();
    expect(subject.state.canPurchase, isFalse);
    journal.failClear = false;
    await subject.restore();
    expect(journal.pending, isFalse);
    expect(subject.state.canPurchase, isTrue);
    subject.dispose();
  });

  test('definite cancelled/failed and verified results clear the marker',
      () async {
    for (final outcome in [
      PurchaseOutcome.cancelled,
      PurchaseOutcome.failed,
      PurchaseOutcome.verificationRequired
    ]) {
      final journal = MemoryPurchaseJournal();
      final store = FakeStore()
        ..outcome = outcome
        ..verified = VerificationResult.verifiedLifetime;
      final subject = controller(store, journal);
      await subject.loadOffer();
      await subject.purchase();
      expect(journal.pending, isFalse);
      expect(
          subject.state.entitlement.status,
          outcome == PurchaseOutcome.verificationRequired
              ? EntitlementStatus.lifetime
              : EntitlementStatus.unknown);
      subject.dispose();
    }
  });

  test(
      'authoritative revocation removes lifetime access even if journal clear fails',
      () async {
    final journal = MemoryPurchaseJournal()..failClear = true;
    final store = FakeStore()..verified = VerificationResult.verifiedNoPurchase;
    final subject = LifetimePurchaseController(store,
        productId: 'test.lifetime',
        journal: journal,
        trustedInitial: const LifetimeEntitlement(EntitlementStatus.lifetime));
    await subject.restore();
    expect(subject.state.entitlement.status, EntitlementStatus.free);
    expect(subject.state.canPurchase, isFalse);
    expect(subject.state.entitlement.allows(LearningAccess.sample), isTrue);
    subject.dispose();
  });
}
