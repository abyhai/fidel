# Approved local-data and backup decisions

On **2026-12-18**, the owner supplied **Kids Technology Inc.** as the legal
operator for draft privacy/store materials. Support/privacy contact details and
launch countries were not supplied. Materials remain unpublished and subject
to professional review; the name is not a compliance or release approval.

The owner explicitly confirmed these decisions on **2026-12-17**. They are implementation requirements; do not ask for the same approvals again.

| Decision | Approved behavior |
| --- | --- |
| Native identity | Android and iOS use `com.fidelkids.app`. |
| Detailed learning history | Keep individual answers and session records for **90 days**, then retain summary progress only. Profiles and summaries remain until the parent deletes the learner. |
| Native OS backups | Allow OS-managed backups under the parent's/device owner's settings. |

Android explicitly declares `android:allowBackup="true"` and retains the standard system backup rules. iOS learning data remains in Application Support with normal backup eligibility. Backup availability, scheduling, quotas, transfer and snapshot retention are controlled by the platform and device/account settings. This creates no application-operated cloud synchronization service.

The 90-day policy governs detailed records in active application storage. Durable evidence adapters expire details, remove expired rows during app operations and prune restored data before exposing or using it. Summaries do not reconstruct deleted detailed history. The approved policy is now implemented by the SQLite/IndexedDB adapters and covered by expiry/replay/restore regressions; this does not replace physical OS-backup validation or legal review.

App deletion/pruning cannot retroactively erase existing OS-managed snapshots. Restoring a device backup can restore earlier app state; the app must reapply local expiration when it opens. Parent-facing deletion/backup explanations and final disclosures must state these boundaries accurately. Physical backup/restore tests and privacy/store review remain release requirements.

No new tracking, application backend, analytics, child names/photos or selected-wrong-answer payloads are approved by these choices. Existing matching aggregates remain intact; migrations must not invent dated attempts or sessions from them.
