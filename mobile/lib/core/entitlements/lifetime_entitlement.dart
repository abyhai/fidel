enum EntitlementStatus { unknown, free, lifetime }

enum LearningAccess { sample, premium }

class LifetimeEntitlement {
  const LifetimeEntitlement(this.status);
  final EntitlementStatus status;

  bool allows(LearningAccess access) =>
      access == LearningAccess.sample || status == EntitlementStatus.lifetime;
}

/// Only a trusted purchase verification adapter may supply this result.
enum VerificationResult { verifiedLifetime, verifiedNoPurchase, unavailable }

LifetimeEntitlement reconcileEntitlement(
  LifetimeEntitlement previous,
  VerificationResult result,
) =>
    switch (result) {
      VerificationResult.verifiedLifetime =>
        const LifetimeEntitlement(EntitlementStatus.lifetime),
      VerificationResult.verifiedNoPurchase =>
        const LifetimeEntitlement(EntitlementStatus.free),
      VerificationResult.unavailable => previous,
    };
