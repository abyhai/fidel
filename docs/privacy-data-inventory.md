# Preliminary privacy inventory

Based on implemented mobile foundations, not a completed binary audit.
Local SQLite: pseudonymous profile ID, age band, order, glyph, attempts, correct count, streak, next review timestamp. Phase 03 schema 3 also stores language, sound, reduced motion, setup completion and nullable selected learner ID, plus a companion per learner. Deletion cascades to mastery and companions and clears a deleted selection; app settings remain. No names, photos or birth dates are required. The arithmetic gate is not authentication. See [journey data/recovery](learning-journey.md).
Browser development preview: the same fields in IndexedDB database version 2; original learning and new preference records remain record version 1. Storage is separate per browser profile and origin. Service-worker caches hold assets, not learning records. Browser storage can be cleared/evicted; no synchronization or old ignored localStorage import. Use demonstration profiles. See [browser boundaries](browser-preview.md).
Bundled assets: mascot images; pronunciation recordings pending.
Commerce: interfaces only, no live transactions.
Network: no intentional learning-data sync in current foundations; verify dependencies and native builds before claiming no network collection.
Pending: OS backup behavior, retention, device sharing, crash diagnostics, dependency audit, privacy policy, store disclosures and child-directed compliance review.
Do not collect production child data or enable analytics without approved privacy design.
