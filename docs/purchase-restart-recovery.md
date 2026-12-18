# Interrupted purchase recovery

The parent purchase controller now persists a pending-only duplicate-purchase
guard before invoking the gateway. A new controller reads it before exposing a
purchasable offer. Pending payments, gateway exceptions and late replies after
disposal leave the guard in place. Cancelled/definite failed outcomes remove it;
an authoritative verification result can reconcile it. Unavailable verification
cannot clear it. Failed reads, writes or removals block new purchases; a trusted
restore can repair the guard. Authoritative revocation removes access even if
local marker removal fails.

The production provider uses `NativePurchaseJournal` through the narrow
`fidelkids/purchase_journal` channel. Methods accept no arguments. Android uses
an `AtomicFile` in `noBackupFilesDir`, flushes before returning success and treats
an existing base/backup marker as pending. iOS atomically writes one byte under
an explicitly backup-excluded Application Support subdirectory, with file
protection until first user authentication. The learner Application Support
directory keeps its existing OS-backup eligibility. Errors return generic text.
Unsupported platforms have no memory fallback; the browser preview still cannot
purchase. Missing product configuration performs no journal or store IO.

This is a single app-wide pending marker, with no product ID, timestamp, receipt,
account identifier or learner data. Any existing/malformed marker blocks new
purchases. It survives app restarts until definite resolution, and app uninstall
can remove it. Changing a configured product cannot bypass an existing marker;
the adapter must reconcile the relevant store transactions authoritatively.
The marker is not an authenticated entitlement, and modifying or deleting it
cannot grant access. It is excluded from learner exports/restores. It introduces
no transmission, store credentials, backend or billing SDK.

## Validation and remaining work

Unit regressions exercise restart, disposal during a transaction, unavailable
verification, journal read/write/removal failures, definite cancellation/failure,
verified results and revocation despite storage failure. Channel tests reject
missing/malformed native responses and assert payload-free calls. Existing
parent UI tests preserve the English/Amharic large-text and unchanged learner
archive assertions using an explicitly synthetic test journal/store.

The native integration suite adds a real channel/file round trip and controller
recreation case using a synthetic pending store. It runs only on dedicated test
installs, refuses to clear a pre-existing marker, and cleans up its own marker.
This is not a process-kill, OS-backup restore or sandbox purchase test.
Actual platform execution is required before accepting the native implementation.

Local Windows validation passes 678 VM tests, clean Flutter analysis, unchanged
formatting across 242 Dart files, offline enforced lock resolution and 43 scoped
Node regressions (native configuration, privacy/network/fonts, planning and gate
validation). Native configuration and the source privacy tripwires pass. Hosted
Android/iOS execution remains pending at PR creation. Existing UI copy/layout
and curriculum remain unchanged; no new screenshots are claimed.

Final source `825eb60b745ee0f2bd109e2e6b106aad44b7e6bc` passes all seven
required [hosted checks](evidence/purchase-restart/checks.json): 678 VM tests,
377 each in Chrome/Edge with complete offline walkthroughs, 44 native integration
cases on each Android API35/iOS26.2 and native debug/unsigned release builds.
Both native runtimes report SQLite3.51.1. The new marker case executes on both
platforms; [Android test lines](evidence/purchase-restart/android-integration.txt),
[iOS test lines](evidence/purchase-restart/ios-integration.txt) and
[results/boundaries](evidence/purchase-restart/results.json) retain the observations.
The skipped manual lock-artifact producer is not a test and does not run on PR
events. These engineering passes do not satisfy physical or store acceptance.

The [store trust requirements](lifetime-purchase-flow.md) still apply. Official
adapters, owner product IDs/price, trusted receipt/transaction verification,
device-bound secure offline entitlement cache, acknowledgment/completion,
account-change/refund/reinstall and actual sandbox tests remain outstanding.
The default gateway remains unavailable. This work cannot clear the trusted
billing release gate by itself.
