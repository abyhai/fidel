# Preliminary privacy inventory

Based on implemented mobile foundations, not a completed binary audit.
Local SQLite: pseudonymous profile ID, age band, order, glyph, attempts, correct count, streak, next review timestamp. Profile deletion cascades to mastery records. Selected profile is session-only. No child names required. Existing arithmetic gate is not authentication.
Browser development preview: the same fields in versioned IndexedDB, separate per browser profile and origin. Service-worker caches hold bundled application assets, not learning records. Browser storage can be cleared/evicted; no synchronization or automatic import of the old ignored localStorage preview. Use demonstration profiles. See [browser storage boundaries](browser-preview.md).
Bundled assets: mascot images; pronunciation recordings pending.
Commerce: interfaces only, no live transactions.
Network: no intentional learning-data sync in current foundations; verify dependencies and native builds before claiming no network collection.
Pending: OS backup behavior, retention, device sharing, crash diagnostics, dependency audit, privacy policy, store disclosures and child-directed compliance review.
Do not collect production child data or enable analytics without approved privacy design.
