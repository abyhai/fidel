# Data inventory and audit scope

The owner supplied **Kids Technology Inc.** as the legal operator on 2026-12-18.
Support/privacy contact details, launch countries and professional review remain
pending; this inventory and the draft policy are not published legal approval.

Based on implemented behavior, source/dependency/asset checks and inspected
development APK/simulator artifacts. This is not a final release-binary, physical
device or legal audit. See the [Phase 17 risk register](privacy-security-review.md).
Local SQLite: pseudonymous profile ID, age band, order, glyph, attempts, correct count, streak, next review timestamp. Phase 03 schema 3 also stores language, sound, reduced motion, setup completion and nullable selected learner ID, plus a companion per learner. Deletion cascades to mastery and companions and clears a deleted selection; app settings remain. No names, photos or birth dates are required. The arithmetic gate is not authentication. See [journey data/recovery](learning-journey.md).
Browser development preview: the same fields in IndexedDB database version 2; original learning and new preference records remain record version 1. Storage is separate per browser profile and origin. Service-worker caches hold assets, not learning records. Browser storage can be cleared/evicted; no synchronization or old ignored localStorage import. Use demonstration profiles. See [browser boundaries](browser-preview.md).
Bundled assets: mascot images; pronunciation recordings pending.
Phase 09 adds compiled reading content IDs/review provenance and ephemeral category,
display-size and page position only. Word browsing and Story Forest paging/rereading
create no learner records or transmission. The existing Word Builder recorder and
90-day detail policy are unchanged; no new assessed reading skill is collected.
Commerce: interfaces only, no live transactions.
Phase 04's [durable adapter slice](durable-learning-evidence.md) adds SQLite schema 4 / IndexedDB database 3. It stores session/activity/curriculum/learner IDs, prompt target references, assessed correctness, assistance, ordinal, timestamp, lifecycle and replay receipts in 90-day envelopes; no selected-answer payload, free text, recording or gesture data. The fixed expiry begins at reservation, does not renew on use, and runs before operations/opening restored data. Summaries hold cumulative per-activity/skill counts without dated session history until parent deletion. Minimal unlinked database counters and current learner-incarnation generations prevent stale replay after deletion/re-add. All learner details/summaries/incarnation cascade on deletion. The [game integration](game-learning-evidence.md) records only explicit Detective, Train, My practice and Build starts; browsing creates no reservation. Its in-memory envelopes, receipt IDs and pending closures expire too, with guarded resume/pruning and rejection of late replies. Reports display cumulative skill/activity counts and preserve legacy matching separately.
Native OS-managed backups are approved under parent/device settings. Android explicitly allows backup; iOS Application Support retains normal eligibility. OS snapshots have their own retention and cannot be retroactively erased by app pruning/deletion. Reapply local expiry before exposing restored details. See [approved decisions](privacy-decisions.md).
Network: no application-operated learning sync endpoint is introduced; OS-managed backups may copy app data under the device/account settings. Verify dependencies and binaries before claiming no network collection.
Pending: final game/browser acceptance, physical backup/restore, device sharing, crash diagnostics, dependency audit, privacy policy, store disclosures and child-directed compliance review.
Phase 10 summary payload 2 adds one constant-size record per observed skill and
versioned glyph target: independent/assisted/incorrect counts, independent streak,
review stage, support count, latest observed/due UTC times, latest qualifying
review-session and struggling-prompt cursors. These summaries remain until parent
deletion and survive 90-day detail expiry; there is no dated session list or
selected-answer payload. Initial legacy summaries migrate with empty target
records rather than invented history. Home/practice plans are ephemeral and
use UTC day plus injected randomness, with no daily child activity log. Reviewed
confusion-pair configuration is compiled content, not collected answers.
Phase 11 summary payload 3 adds a single current UTC day plus per-activity
completion counts for optional daily goals. Storage maintenance/open/restore
clears non-current day counts, including after late completion receipts. No
dated quest list is retained. Lifetime stars, collectibles and badges are
deterministic views of existing real `completedSessions` totals; there is no
second assessed reward ledger or child financial data. All summaries cascade on learner
deletion. Map views/companion reactions never create evidence or transmission.
Little Life Adventures summary payload 4 adds a bounded set of at most thirty-three
stable completed mission IDs (one flag per mission), separate from assessed
Fidel evidence. No timestamps, selections, free text, new personal identifiers
or detailed life-play history. The flags remain until parent deletion, use
the existing learner-bound transactions and are included in explicit summary
backup and restore. Empty flags retain payload version 3; old app versions
cannot read nonempty version 4 summaries. Database versions are unchanged.
The original nested reward payload version 1 accepts nine IDs. Kitchen pack
version 2 adds six stable IDs; the old-only set still serializes as version 1.
Kindness pack version 3 adds six stable IDs; v1/v2 remain bounded to their original
sets. Old-only flags still serialize as v1 or v2. A v2-only app cannot read
new v3 flags. Nested v4 adds six technology IDs; v1/v2/v3 remain frozen, and earlier versions cannot read new v4 sets. Simulated robot programs are route-local; no real device/network commands. Scene choices, emotional labels and route branches are never stored
or transmitted. Garden flowers and chef milestone labels are derived from saved flags and do not persist dates,
quantities, recipe selections, grown-up interactions or anything additional.
An app version that only understands nested version 1 cannot read a version 2
reward set. The parent recipe interaction does not establish identity or
parental consent.
Do not collect production child data or enable analytics without approved privacy design.

## Parent-triggered summary backup

The Phase 13 Family slice explicitly copies an unencrypted, versioned JSON summary to the OS clipboard after the grown-up interaction. It contains pseudonymous learner IDs/age bands, settings/companions, legacy matching and cumulative skill/activity/achievement summaries. It excludes detailed session/answer/receipt logs and all purchase state. Import is limited to 2 MiB/eight learners and requires replace confirmation; each adapter restores atomically and generates fresh learner incarnations. Restored summary data is user-supplied, not verified educational evidence or entitlement. App deletion cannot erase clipboard history, OS synchronization or copies saved elsewhere by the parent. There is no automatic clipboard reading or application network transfer. Physical-device clipboard/backup and disclosure review remain outstanding. See [architecture](phase-13-family-tools.md).

Teacher worksheets contain only bundled public glyphs, curriculum/family IDs and draft instructions, with no learner data. Explicit export requests a browser download, Android create-document destination or iOS system activity sheet. The parent chooses the destination; the app does not automatically upload. iOS uses backup-excluded temporary files removed on completion/cancellation; process termination can leave an OS temporary file until platform cleanup. The PDF library and new transitive dependencies require the scoped/full audits described in [teacher architecture](phase-13-teacher-tools.md).

Phase 14 localization uses a compiled English/Amharic catalog and the existing saved app-language preference. Temporary feedback keys/arguments stay in widget state and are not added to learning records or backups. No translation service, AI request, new telemetry or network transfer is introduced. Learning IDs, session receipts, retention and profile isolation are unchanged. Native-speaker review is still pending.

Phase 15 package storage is separate from learning storage: native `fidel_content.sqlite` and browser `fidel_kids_content_v1`. It holds public curriculum snapshots, maintainer source/reviewer/evidence metadata and a bounded package identity/version ledger, with no child data or entitlement. Maintainers should use professional reviewer identifiers/evidence references and avoid personal information in package text. Package storage does not automatically download or upload anything. See [runtime transactions and recovery](content-runtime.md).

Teacher package controls read the clipboard only on explicit Paste, validate before preview/confirmed activation, and export public package JSON through the existing chosen local-document destination. Clipboard text and preview stay in widget memory until the screen is disposed. Lesson practice uses the existing learning evidence fields and retention; no package hashes, reviewer identities or new child data fields are added to learner sessions/backups. Package changes preserve running rounds and stale starts are rejected; see [teacher integration](teacher-content-lessons.md).

The Phase 16 parent lifetime-access preparation keeps offers/entitlement in memory.
The [restart guard](purchase-restart-recovery.md) adds one native backup-excluded
pending-only marker, written before a store request and retained until definite
resolution. It contains no learner/product/account ID, receipt or timestamp and
cannot grant access; it is absent from learner backups. The unavailable default
gateway and missing product configuration perform no marker/store IO. No store
SDK, receipts, purchase credentials, secure offline entitlement cache or
verification backend are configured. No child/profile ID is passed to purchase
orchestration. Real store data flows, SDK disclosures, verification/cache and
retention require another audit when those adapters are approved/implemented;
see [purchase scope](lifetime-purchase-flow.md).

Phase18 adds the SDK integration-test dev dependency and synthetic temporary
test databases. Flutter3.27 also bundles its native integration-test framework
in the observed release device app. Production Dart `lib` does not import the
test binding; inspection of the pinned plugin found local test-result/explicit
screenshot channel handlers and no network API or automatic capture. This SDK
component is not counted among hosted pub packages and remains part of native
component/license/professional review. See [actual scope](native-integration-qa.md).

Phase 17 renderer-request checks found the pinned web engine fetching an implicit
default font from Google despite bundled app fonts. The existing unmodified
Nunito file now supplies that internal fallback; engine fallback lookup and the
document connection/font policy are same-origin. The zero-external-request
assertion remains enforced. This correction does not imply absence of web-host,
OS/browser diagnostics or future SDK behavior; see the scoped audit evidence.
