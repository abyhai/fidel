# Preliminary privacy inventory

Based on implemented mobile foundations, not a completed binary audit.
Local SQLite: pseudonymous profile ID, age band, order, glyph, attempts, correct count, streak, next review timestamp. Profile deletion cascades to mastery records. Selected profile is session-only. No child names required. Existing arithmetic gate is not authentication.
Browser development preview: the same fields in versioned IndexedDB, separate per browser profile and origin. Service-worker caches hold bundled application assets, not learning records. Browser storage can be cleared/evicted; no synchronization or automatic import of the old ignored localStorage preview. Use demonstration profiles. See [browser storage boundaries](browser-preview.md).
Bundled assets: mascot images; pronunciation recordings pending.
Commerce: interfaces only, no live transactions.
Phase 04's pure session/attempt models and in-memory conformance tests have no production consumers. The owner approved 90-day detailed answer/session retention, then summary progress only; durable collection/pruning is the next implementation slice. See [the evidence boundary](learning-evidence-foundation.md).
Native OS-managed backups are approved under parent/device settings. Android explicitly allows backup; iOS Application Support retains normal eligibility. OS snapshots have their own retention and cannot be retroactively erased by app pruning/deletion. Reapply local expiry before exposing restored details. See [approved decisions](privacy-decisions.md).
Network: no application-operated learning sync endpoint is introduced; OS-managed backups may copy app data under the device/account settings. Verify dependencies and binaries before claiming no network collection.
Pending: physical backup/restore, durable expiry implementation, device sharing, crash diagnostics, dependency audit, privacy policy, store disclosures and child-directed compliance review.
Do not collect production child data or enable analytics without approved privacy design.
