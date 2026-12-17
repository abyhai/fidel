import 'lifetime_entitlement.dart';

class LifetimeOffer {
  const LifetimeOffer({required this.productId, required this.localizedPrice});
  final String productId;
  final String localizedPrice;
}

enum PurchaseOutcome { cancelled, pending, failed, verificationRequired }

/// Contract for a future platform adapter. A purchase outcome never grants access.
abstract interface class PurchaseGateway {
  Future<LifetimeOffer?> loadOffer();
  Future<PurchaseOutcome> purchase(LifetimeOffer offer);
  Future<VerificationResult> restoreAndVerify();
}
