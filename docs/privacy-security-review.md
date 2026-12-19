# Phase 17 privacy and security review

Status: partial engineering audit, **not a legal compliance or release approval**.
Reviewed on 2026-12-18 against the implemented application and the Phase 16
development build, then regression-checked with the new factual parent data
page. [Owner-approved backups/retention](privacy-decisions.md) are preserved.

## Actual collection and boundaries

The [data inventory](privacy-data-inventory.md) describes the live schema and
exports. No child name, contact, birth date, photo, microphone recording, public
chat, ad/tracking identifier or selected-wrong-answer payload is requested.
Pseudonymous learner IDs, age bands/preferences and learning evidence are still
data; this audit does not declare them legally anonymous.

Detailed session/answer envelopes expire 90 days from reservation. Operations,
opening and restore enforce expiration; it is not a background deletion service.
Summary progress remains until parent deletion. Daily quest counts retain one
current UTC day, while earned totals derive from real completed sessions.
Deletion cascades through local learner records and invalidates old generations.
Native SQLite is not application-encrypted; device sandbox/encryption/settings
and parent-controlled OS backups are separate boundaries. Browser storage is
origin-local and browser-managed, including eviction/clear-data behavior.

Native OS backups are explicitly approved and may copy records to device/account
storage or cloud. Local deletion cannot erase old OS snapshots or exported files.
Restored records are pruned before use. Clipboard backups are plaintext, explicit
and may persist/synchronize outside the app. Restore replaces local summaries
only after confirmation and never imports purchases or invents dated sessions.
The user chooses document-export destinations, which can include other apps or
cloud providers. Public curriculum/reviewer metadata is separate from learners.

Purchase offers/entitlement remain memory-only; a [pending-only native restart
guard](purchase-restart-recovery.md) is stored outside backups and cannot grant
access. The production gateway is unavailable. No real store receipt, credential, secure entitlement cache or
verification service exists. Future adapters/backend/cache require another
data-flow audit; the current tests simulate logical store outcomes only.

The grown-up interaction is not authentication, verified parental consent or
protection against another device user. There is no application admin backend.
The maintainer CLI works on local files; repository/device access and real
review evidence remain necessary. A package's reviewer metadata is not a digital
signature or proof that its author is authorized.

## Repeatable source, dependency and asset inventory

```powershell
node --test tool/audit-privacy.test.mjs tool/privacy-network.test.mjs
node tool/audit-privacy.mjs --root=. --cache=.tools/pub-cache
py -m unittest tool.test_audit_native_artifacts
py tool/audit_native_artifacts.py --android=PATH_TO_APK --ios=PATH_TO_SIMULATOR_TAR
```

The source audit inventories source hashes, all 63 locked public package/archive
hashes and available license hashes/headers, and all 15 bundled asset files.
It flags new direct network-capable imports/calls, known telemetry SDKs,
sensitive release permissions, possible embedded credentials and drift from the
approved Android backup policy. Findings contain paths/rule names, not secret
values. Comments/local Blob export have regressions. CI runs the checks and
uploads a bounded-retention source report; all license entries explicitly still
require manual review. Font license/source files and mascot provenance are
preserved, not replaced by an automated commercial-rights claim.

The public package names/versions were queried against OSV: 63 responses, zero
Pub-package advisories at query time. The request/result are archived. **This
does not audit bundled native SQLite, Flutter, Android libraries or OS CVEs**,
nor prove absence of vulnerabilities. No learner/private repository contents or
credentials were sent to OSV.

The browser walkthrough now rejects external-origin and non-read HTTP requests
observed on its application renderer targets. Evidence stores only origins and
methods, never paths/query strings/headers/bodies. It retains the existing
zero-approved-audio-media-request check. This is scoped application-target
observation, not OS/background/service-worker-wide traffic capture. Web hosting
still receives app/asset requests and may retain IP/request/diagnostic records.
No application-operated analytics, learning-sync or error-upload endpoint is
configured. Device/browser/hosting diagnostics are not claimed to be absent.

The first real-browser run caught two Google-font-origin requests in each
browser. The pinned Flutter CanvasKit engine fetches an implicit default font
when its expected family is absent, even with app typography bundled. This was
fixed by registering the existing unmodified Nunito asset under that internal
fallback family, keeping explicit Nunito/Ethiopic typography intact. Engine
fallback URLs are now same-origin; unsupported glyphs cannot contact a remote
font service. A document policy restricts connections/fonts to the app origin.
Legacy engine inline/eval/wasm script support remains explicit in that policy;
it is not a complete XSS defense. Built FontManifest checks and regression tests
protect the fallback/configuration/policy. Initial redacted failures and final
request evidence are preserved; no font-service allowlist exception was added.

## Actual native development artifacts

Inspected the successful Phase 16 Android/iOS development artifacts associated
with PR #54, head `b66403ed7f0fc7fb2b677a60fb72497cc6520d5d` (Actions checkout
merge `0ad174dd8cd61904d82e03633a8138ebb3b1f24f`). Artifact IDs:
Android `17255451560`, iOS `17253989051`; hashes and parsed results are archived.
No app was installed/executed by the parser; no archive paths/symlinks were
extracted by it.

- APK: nine native libraries; all observed 64-bit ELF load segments met 16 KiB
  alignment. This is not release AAB/ZIP alignment or physical-device evidence.
- Simulator: `com.fidelkids.app`, version `0.3.0+2`, phone/tablet family, Xcode
  16.4 and iOS simulator SDK 18.5. Its local-network usage string is Flutter's
  development debugger purpose, not proof of release permission behavior.
- Two packaged privacy manifests report no tracking/domains/collected data;
  Flutter lists file-timestamp and boot-time API reasons. These are observed
  dependency declarations, not independently approved disclosure completeness.
- Android APK permissions/badging and native runtime dependencies are now saved
  by CI using the SDK's `aapt`/Gradle, rather than inferred from source alone.
  Each platform also saves the new read-only artifact audit. Final CI artifacts
  must be reviewed before calling those exact-head binary checks complete.

## Current authoritative policy review

The [FTC COPPA rule overview](https://www.ftc.gov/legal-library/browse/rules/childrens-online-privacy-protection-rule-coppa)
and [final amendments](https://www.ftc.gov/news-events/news/press-releases/2025/01/ftc-finalizes-changes-childrens-privacy-rule-limiting-companies-ability-monetize-kids-data)
require professional assessment of applicability, notices/consent, safeguards
and purpose-limited retention. No exemption is assumed from local storage,
pseudonymous IDs or an arithmetic gate.

[Apple Kids/Privacy guidelines](https://developer.apple.com/app-store/review/guidelines/)
require assessment of age-appropriate content, parental interaction for purchases/
external destinations and data/SDK practices. A parental gate is distinct from
legal consent. [Google Families policies](https://support.google.com/googleplay/android-developer/answer/9893335)
require accurate target-audience/content and data disclosures, appropriate SDK
practices and applicable-law review. No Teacher Approved badge or platform
compliance certification is claimed.

The owner supplied **Kids Technology Inc.** as the legal operator on 2026-12-18.
Support/privacy contact details and launch countries remain required before the
[draft privacy materials](privacy-policy-draft.md) can be finalized. Other launch
jurisdictions, host/OS diagnostic practices, export destinations, actual binary
dependencies and future store/verification data need professional review.

## Open risks and gates

The [native maintenance assessment](native-maintenance-plan.md) now records
published SDK/binding constraints, scoped application exposure and a coordinated
migration acceptance plan. It does not adopt a new SDK or clear the native risk.

| Risk/gate | Evidence and required next step |
| --- | --- |
| Store SDK/toolchain | [PR58 validation](release-toolchain.md) now passes explicit API36 and Xcode26.3/SDK26.2 builds, native integration and unsigned release artifacts. Signing/store validation and older-device support remain unaccepted; the older Flutter SDK maintenance path still requires review. |
| Native SQLite patch line | Baseline Android/iOS runtimes were3.49.0/3.49.2. The [compatible follow-up](native-sqlite-library-update.md) pins SQLite3.51.1 and asserts its runtime floor; all 43 cases pass on each Android/iOS with observed runtime3.51.1 and both unsigned release artifacts pass validation. [SQLite's vulnerability list](https://sqlite.org/cves.html) records later fixes, including arbitrary-SQL/controlled-database cases. Parameterized inputs and connection safeguards do not clear later patch/maintenance risk; review exact binaries and the maintained migration path before production. |
| Store trust/cache | Official adapters, trusted verification/acknowledgment, protected restart cache and real sandbox purchase/refund evidence are absent; retain unavailable gateway. |
| Rights/content | [Original mascot rights](mascot-asset-import.md), package/media licenses, real educational approval and native-speaker review remain release gates. |
| Human/device/legal | Physical backup/restore/deletion, shared-device access, screen readers, low-memory/process-kill behavior, disclosures and jurisdiction review are untested/unapproved. |

No unresolved item is marked passed. The source/network tripwires and factual
data page are safeguards and review aids, not substitutes for these gates.

A [separate connection-hardening slice](sqlite-connection-safety.md) adds defensive,
untrusted-schema, extension-loading and SQL-literal safeguards. It preserves data
and is an additional mitigation, not a declaration that the native patch-line
risk or physical-device validation is cleared.

## Final slice validation

663 native tests, 377 portable tests in each Chrome/Edge, 90 Node tests and
three Python artifact-parser tests passed. Analysis is clean, 234 Dart files
format unchanged and the enforced lockfile resolves offline. Production/smoke
builds passed in 101.2s/55.6s with 41 offline assets each. Both full browser
walkthroughs passed with zero observed external-origin requests and network
writes after the real fallback-font fix. The final inventory covers 140 source
files, 63 public packages/license records and 15 asset files.

[Actual captures](../design/previews/phase-17/README.md), [results/scope](evidence/phase-17-privacy/results.json)
and the adjacent source/asset hashes, OSV request/results, native-artifact report,
initial font-egress failures and final logs preserve the evidence. Hosted
exact-head platform checks and their new native metadata reports are pending
at PR creation. No physical, store-sandbox, legal or educational approval is
inferred from these automated results.
