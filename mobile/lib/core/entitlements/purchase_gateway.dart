import 'lifetime_entitlement.dart';

class LifetimeOffer {
  const LifetimeOffer({required this.productId, required this.localizedPrice});
  final String productId;
  final String localizedPrice;
}

enum PurchaseOutcome { cancelled, pending, failed, verificationRequired }

/// Contract for a future official platform adapter. A purchase outcome never
/// grants access. Verification must bind the configured non-consumable SKU and
/// store ownership, validate trusted store evidence and account/revocation state,
/// and acknowledge/complete only after verification. The adapter must recover
/// interrupted transactions and protect its offline cache outside learner data.
/// `verifiedNoPurchase` requires an authoritative complete query with no pending
/// transaction; failed/partial queries or pending payments return `unavailable`.
/// Raw callbacks, imported JSON and arbitrary local booleans are not evidence.
abstract interface class PurchaseGateway {
  Future<LifetimeOffer?> loadOffer();
  Future<PurchaseOutcome> purchase(LifetimeOffer offer);
  Future<VerificationResult> restoreAndVerify();
}
