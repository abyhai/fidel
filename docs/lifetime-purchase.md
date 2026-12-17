# Lifetime purchase foundation

Commercial decision pending: paid download versus free sample with one non-consumable lifetime unlock. No price or production product ID chosen. No subscription, advertising or payment UI added.

The entitlement policy separates verified lifetime access from store purchase outcomes. A pending, cancelled or failed purchase cannot grant access. Temporary verification failure preserves the previous trusted state; a definitive verified no-purchase result removes access. This policy is not a secure cache implementation.

Next: approve commercial model and product identifiers, configure Apple and Google sandbox products, implement platform purchase stream and restore, verify transactions with a trusted service, handle refunds/revocations and account changes, design secure offline cache and adult-gated UI, test interrupted purchases and platform-specific completion/acknowledgment. Do not interpret an empty or failed store response as definitive revocation. No existing educational content is locked by this increment. Native store SDK integration and real transactions are not implemented.
