# Lifetime purchase preparation

Phase 16 remains **blocked for store integration/release**. The owner selected
[free sample plus lifetime unlock](commerce-decisions.md); pricing and Android/iOS
product IDs will be supplied by the owner. This slice implements the parent
flow and testable orchestration, not a functioning store adapter or secure
offline purchase cache. No production billing, credential, SKU or price is
invented. The default gateway is explicitly unavailable.

## Delivered flow

The existing `PurchaseGateway`, `VerificationResult`, `LifetimeEntitlement` and
sample-access policy are preserved. `LifetimePurchaseController` serializes
requests, validates the configured SKU, uses only the store's localized price,
clears stale offers, and distinguishes unavailable verification from an
authoritative absence of purchase. Missing configuration cannot query/purchase
or restore. No purchase callback/outcome can grant access; only the trusted
gateway's verified result changes entitlement. An unavailable/failed query
preserves a previously verified in-memory entitlement, while authoritative
revocation/account reconciliation can remove it.

Pending/unknown interrupted purchase responses prevent duplicate purchase
requests until authoritative reconciliation. Cancel/definite failure allows a
retry without changing access. Late asynchronous replies cannot publish after
controller disposal. A [native pending-only journal](purchase-restart-recovery.md)
now retains the duplicate-purchase guard across controller/app restarts; it
cannot grant entitlement. No raw boolean/JSON/learning-backup hydration path is added.
The flow contains no learner identifier, payment credential, receipt storage,
analytics or application network transmission.

Family → Lifetime access appears only after the existing grown-up interaction.
The screen handles unavailable offers, unknown/pending/cancel/failed/verified/
no-purchase states, explicit restore and store-price purchase requests. It is
scrollable and bilingual; new translations remain draft. The interaction is
not authentication; actual purchase authorization belongs to the platform.
No child-screen purchase pressure or cross-platform-transfer promise is added.
Current development preview activities remain available; this slice does not
invent a commercial sample/content cutline or start charging.

## Trusted adapter requirements and actual blockers

| Item | Actual state |
| --- | --- |
| Commercial model | Owner approved free sample plus one-time lifetime unlock |
| Price/localized store offers/product IDs | Not supplied; no placeholder SKU/price |
| Official Android/iOS store adapters | Not implemented/enabled in this slice |
| Trusted verification/acknowledge/complete | Contract documented; no actual store transaction verified or acknowledged |
| Interrupted restart journal | Native pending-only marker implemented; native execution/physical process-kill and backup acceptance remain required |
| Device-bound secure offline entitlement cache | Not implemented; entitlement remains in memory, restart starts unknown |
| Refund/revocation/account-change reconciliation | Domain simulations only; no real store evidence |
| Sandbox accounts/config/purchase/restore/refund tests | Unavailable/not run |
| Production billing/store submission | Not authorized or performed |

`verifiedNoPurchase` must mean an authoritative complete configured-product query
with no pending transaction. Missing/partial/failed verification is unavailable,
not free. A future adapter must validate store ownership/product identity and
revocation, complete/acknowledge only after trusted verification, recover store
transaction updates after interruption, and maintain an integrity-protected
device cache outside learner storage/backups. A generic persisted boolean cannot
be substituted. Store-account changes and authoritative revocations must replace
cached trust; unavailable checks preserve only previously established trust.

Current primary documentation reviewed on 2026-12-18:

- [Official Flutter purchase package](https://pub.dev/packages/in_app_purchase):
  store streams, restore, verification and completion requirements; a plugin
  purchase event alone is not the application's trusted verification layer.
- [Apple StoreKit transactions](https://developer.apple.com/documentation/storekit/transaction)
  and [current entitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements):
  verified signed transactions and current non-consumable ownership/revocation.
- [Google purchase security](https://developer.android.com/google/play/billing/security)
  and [billing integration](https://developer.android.com/google/play/billing/integrate):
  verify before granting, distinguish pending from purchased, and acknowledge
  legitimate non-consumables. Google recommends backend purchase-token
  verification/acknowledgment; no backend has been approved or introduced here.

An Android verification service would need a separate owner-approved provider,
privacy/security/retention design and cost review. Any such service must exclude
learner history/IDs and keep store credentials off the client. These are design
constraints, not approval or a claim that a service exists. Do not bypass this
gate with an unverified callback to make the phase appear complete.

## Validation scope

Domain tests use an explicitly synthetic store. They cover missing/invalid SKU,
matching localized price, stale/mismatched offers, cancel/pending/failed outcomes,
verification outage vs no purchase, authoritative lifetime/revocation transitions,
duplicate/interrupted requests, disposal and preserved sample access. Parent UI
tests cover the actual gate, default unavailable behavior, both languages at
320px/200%, pending/restore transitions and exact unchanged learner archives.
These tests are not sandbox purchases, refunds, native secure-cache validation
or proof of production entitlement security. Applicable final platform/browser
results and actual captures accompany this slice: **661 native tests**, **377
portable tests in each Chrome/Edge**, 13 focused flow/UI tests, clean analysis,
232 files formatted unchanged, offline enforced lockfile and 78 Node tests.
Production/smoke builds passed (76.1s/64.1s, 41 offline assets each), and both
complete browser walkthroughs passed. [Four actual preview captures](../design/previews/phase-16/README.md)
and [source hashes/results](evidence/phase-16-flow/results.json) record the scope.
