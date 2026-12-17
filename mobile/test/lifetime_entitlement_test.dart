import 'package:fidel_kids/core/entitlements/lifetime_entitlement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unknown and free allow samples but never premium', () {
    for (final status in [EntitlementStatus.unknown, EntitlementStatus.free]) {
      final entitlement = LifetimeEntitlement(status);
      expect(entitlement.allows(LearningAccess.sample), isTrue);
      expect(entitlement.allows(LearningAccess.premium), isFalse);
    }
  });
  test('verified lifetime survives temporary verification outage', () {
    final paid = reconcileEntitlement(
        const LifetimeEntitlement(EntitlementStatus.unknown),
        VerificationResult.verifiedLifetime);
    expect(paid.allows(LearningAccess.premium), isTrue);
    expect(reconcileEntitlement(paid, VerificationResult.unavailable).status,
        EntitlementStatus.lifetime);
    expect(
        reconcileEntitlement(paid, VerificationResult.verifiedNoPurchase)
            .allows(LearningAccess.premium),
        isFalse);
  });
  test('unavailable verification never upgrades free access', () {
    final free = reconcileEntitlement(
        const LifetimeEntitlement(EntitlementStatus.free),
        VerificationResult.unavailable);
    expect(free.allows(LearningAccess.premium), isFalse);
  });
}
