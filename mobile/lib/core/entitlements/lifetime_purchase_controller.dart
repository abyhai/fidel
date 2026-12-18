import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'lifetime_entitlement.dart';
import 'purchase_gateway.dart';
import 'purchase_journal.dart';

enum LifetimePurchaseNotice {
  none,
  offerUnavailable,
  cancelled,
  pending,
  failed,
  verificationUnavailable,
  lifetimeVerified,
  noPurchaseVerified,
}

final class LifetimePurchaseState {
  const LifetimePurchaseState({
    this.entitlement = const LifetimeEntitlement(EntitlementStatus.unknown),
    this.offer,
    this.busy = false,
    this.unresolvedPurchase = false,
    this.journalReady = false,
    this.notice = LifetimePurchaseNotice.none,
  });
  final LifetimeEntitlement entitlement;
  final LifetimeOffer? offer;
  final bool busy, unresolvedPurchase, journalReady;
  final LifetimePurchaseNotice notice;
  bool get canPurchase =>
      !busy &&
      journalReady &&
      !unresolvedPurchase &&
      offer != null &&
      entitlement.status != EntitlementStatus.lifetime;
  LifetimePurchaseState copyWith(
          {LifetimeEntitlement? entitlement,
          LifetimeOffer? offer,
          bool clearOffer = false,
          bool? busy,
          bool? unresolvedPurchase,
          bool? journalReady,
          LifetimePurchaseNotice? notice}) =>
      LifetimePurchaseState(
        entitlement: entitlement ?? this.entitlement,
        offer: clearOffer ? null : offer ?? this.offer,
        busy: busy ?? this.busy,
        unresolvedPurchase: unresolvedPurchase ?? this.unresolvedPurchase,
        journalReady: journalReady ?? this.journalReady,
        notice: notice ?? this.notice,
      );
}

/// Adult-only orchestration. Callbacks/outcomes never grant access; only the
/// trusted gateway's authoritative verification result can change entitlement.
/// No JSON/learning-backup hydration or raw-boolean entitlement API exists here.
final class LifetimePurchaseController
    extends StateNotifier<LifetimePurchaseState> {
  LifetimePurchaseController(this.gateway,
      {required this.productId,
      required this.journal,
      LifetimeEntitlement trustedInitial =
          const LifetimeEntitlement(EntitlementStatus.unknown)})
      : super(LifetimePurchaseState(entitlement: trustedInitial));
  final PurchaseGateway gateway;
  final PurchaseJournal journal;
  final String? productId;
  bool get configured =>
      productId != null &&
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,254}$').hasMatch(productId!);
  bool _running = false;
  bool _recovered = false;

  Future<bool> _recover() async {
    if (_recovered) return true;
    try {
      final pending = await journal.hasPendingPurchase();
      if (!mounted) return false;
      _recovered = true;
      _set(state.copyWith(
          journalReady: true,
          unresolvedPurchase: pending,
          notice: pending ? LifetimePurchaseNotice.pending : null));
      return true;
    } catch (_) {
      if (mounted) {
        _set(state.copyWith(
            journalReady: false,
            unresolvedPurchase: true,
            notice: LifetimePurchaseNotice.verificationUnavailable));
      }
      return false;
    }
  }

  Future<void> _clearPending() async {
    try {
      await journal.clearPending();
    } catch (_) {
      _recovered = false;
      if (mounted) _set(state.copyWith(journalReady: false));
      rethrow;
    }
  }

  void _set(LifetimePurchaseState value) {
    if (mounted) state = value;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mounted || _running) return;
    _running = true;
    _set(state.copyWith(busy: true, notice: LifetimePurchaseNotice.none));
    try {
      await action();
    } catch (_) {
      if (mounted) {
        _set(state.copyWith(
            notice: LifetimePurchaseNotice.verificationUnavailable));
      }
    } finally {
      _running = false;
      if (mounted) _set(state.copyWith(busy: false));
    }
  }

  Future<void> loadOffer() => _run(() async {
        // Drop a stale price before querying. Missing configuration cannot query or
        // accidentally purchase a different store product.
        _set(state.copyWith(clearOffer: true));
        if (!configured) {
          _set(state.copyWith(notice: LifetimePurchaseNotice.offerUnavailable));
          return;
        }
        if (!await _recover() || !mounted) return;
        final LifetimeOffer? offer;
        try {
          offer = await gateway.loadOffer();
        } catch (_) {
          if (mounted) {
            _set(state.copyWith(
                notice: LifetimePurchaseNotice.offerUnavailable));
          }
          return;
        }
        if (!mounted) return;
        if (offer == null ||
            offer.productId != productId ||
            offer.localizedPrice.trim().isEmpty ||
            offer.localizedPrice.length > 120) {
          _set(state.copyWith(notice: LifetimePurchaseNotice.offerUnavailable));
          return;
        }
        _set(state.copyWith(offer: offer));
      });

  Future<void> purchase() async {
    if (!mounted || !state.canPurchase || _running) return;
    final offer = state.offer!;
    await _run(() async {
      // Until a definite outcome or authoritative reconciliation, a second
      // purchase is unsafe after an interrupted/unknown store response.
      _set(state.copyWith(unresolvedPurchase: true));
      try {
        await journal.markPending();
      } catch (_) {
        _recovered = false;
        if (mounted) _set(state.copyWith(journalReady: false));
        rethrow;
      }
      if (!mounted) return;
      final outcome = await gateway.purchase(offer);
      if (!mounted) return;
      switch (outcome) {
        case PurchaseOutcome.cancelled:
          await _clearPending();
          if (!mounted) return;
          _set(state.copyWith(
              unresolvedPurchase: false,
              notice: LifetimePurchaseNotice.cancelled));
        case PurchaseOutcome.pending:
          _set(state.copyWith(notice: LifetimePurchaseNotice.pending));
        case PurchaseOutcome.failed:
          await _clearPending();
          if (!mounted) return;
          _set(state.copyWith(
              unresolvedPurchase: false,
              notice: LifetimePurchaseNotice.failed));
        case PurchaseOutcome.verificationRequired:
          await _verify();
      }
    });
  }

  Future<void> restore() => _run(() async {
        if (!configured) {
          _set(state.copyWith(
              notice: LifetimePurchaseNotice.verificationUnavailable));
          return;
        }
        await _recover();
        if (!mounted) return;
        await _verify();
      });
  Future<void> _verify() async {
    final result = await gateway.restoreAndVerify();
    if (!mounted) return;
    if (result != VerificationResult.unavailable) {
      // Revocation must take effect even when local marker removal fails.
      // A storage outage may block a retry, never preserve revoked access.
      _set(state.copyWith(
          entitlement: reconcileEntitlement(state.entitlement, result)));
      await _clearPending();
      if (!mounted) return;
      _recovered = true;
    }
    _set(state.copyWith(
      entitlement: reconcileEntitlement(state.entitlement, result),
      unresolvedPurchase: result == VerificationResult.unavailable
          ? state.unresolvedPurchase
          : false,
      journalReady:
          result == VerificationResult.unavailable ? state.journalReady : true,
      notice: switch (result) {
        VerificationResult.verifiedLifetime =>
          LifetimePurchaseNotice.lifetimeVerified,
        VerificationResult.verifiedNoPurchase =>
          LifetimePurchaseNotice.noPurchaseVerified,
        VerificationResult.unavailable =>
          LifetimePurchaseNotice.verificationUnavailable,
      },
    ));
  }
}

/// Default until approved IDs and a trusted, tested official-store adapter exist.
/// This is an explicit unavailable gateway, never a successful purchase mock.
final class UnavailablePurchaseGateway implements PurchaseGateway {
  const UnavailablePurchaseGateway();
  @override
  Future<LifetimeOffer?> loadOffer() async => null;
  @override
  Future<PurchaseOutcome> purchase(LifetimeOffer offer) async =>
      PurchaseOutcome.failed;
  @override
  Future<VerificationResult> restoreAndVerify() async =>
      VerificationResult.unavailable;
}
