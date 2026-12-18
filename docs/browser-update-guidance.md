# Browser updates without resetting learning data

The preview now shows a small bilingual notice when a new offline version is
installed and waiting. Families can expand instructions or dismiss it while
finishing their activity. To adopt the update, finish the activity, close all
Fidel tabs for that preview and reopen it. Reloading one tab alone may keep the
previous version active when another tab is open.

The shipped observer reads only the registration for the exact preview scope.
It handles a worker already waiting, a later installation and denied/unavailable
registration. It runs independently of the unchanged pinned Flutter bootstrap.
It sends no activation command, reloads no page and performs no cache, IndexedDB,
profile or learning writes. The browser's natural all-tabs-closed activation
policy is preserved. No additional child data or network service is introduced.

The notice uses the existing violet, mint and navy palette, bundled font family
names, native keyboard disclosure controls, a 44-pixel dismissal target and no
animation or focus grab. The separate module and stylesheet are served with
correct JavaScript/CSS MIME types and `nosniff`; both remain part of the scoped,
hash-validated offline bundle. Amharic copy remains draft pending native-speaker
release review.

## Observed issue and boundary

During a local preview update, an older controller stayed active while the newer
worker waited. The older cached app then safely rejected a newer IndexedDB
schema. Activating the waiting version and reloading recovered the actual Buna
welcome without clearing learning data. Source inspection confirms that the
pinned loader does not automatically activate the waiting custom worker. It
does not prove which earlier refresh first served the migrating build.

An already cached older build cannot gain this notice until its first natural
handoff to a build containing the observer. The advisory makes subsequent
updates understandable; it does not make incompatible older code able to read
a future database. Existing storage errors continue to preserve data. No
one-click activation or cooperative multi-tab barrier is claimed.

## Validation

All **54 Node tests** pass, including 13 advisory cases, two real HTTP response
regressions, existing worker/planning/native guards and server MIME checks. Controlled
registrations and DOM cover existing/later waiting workers, first installation,
failed/redundant workers, exact scope, denied getters, dismissal, teardown and
the absence of forced activation/navigation/storage operations.

Actual Chrome and Edge two-version tests use isolated headless profiles and the
real finalized worker/server. Failed deployment leaves version A usable. With
two scoped A tabs open, B waits and the notice neither reloads nor changes the
round. Closing one tab keeps B waiting; closing the last permits natural B
activation. A synthetic IndexedDB upgrade preserves the exact sentinel record,
and B then reloads with the origin stopped. Narrow/reduced-motion notice
geometry, dismissal size, focus and owned process/profile cleanup pass.

A later combined run exposed test-server accounting that waited forever when
failed installation cancelled a sibling response before `finish`. The fixture
now settles once on either `finish` or `close`, recording aborted responses.
Real HTTP regressions cover both paths. The 250-millisecond quiet gate, original
timeouts and all app/worker/data assertions remain. Both actual browser fixtures
pass after this test-only repair; [repair evidence](evidence/browser-update/response-accounting/validation.json)
preserves that boundary separately from the unchanged Flutter builds/flows.

Those fixtures are minimal pages and synthetic data. They establish worker and
advisory behavior, not Flutter migration or physical-device acceptance. The
[evidence record](evidence/browser-update/results.json) separately records the
real Flutter build/browser integration and its precise source boundary. Both
fixture suites and the ordinary full-app browser flows are required in CI.
