# Phases 12–19 engineering and acceptance handoff

The earlier main baseline was `a87b85e10beb5e491395b6397dcba88513657130`.
The owner authorized [integrating the reviewed stack and responsive layout](adventure-map-layout.md).
The following table preserves original review sources; PR59 precedes PR58,
followed by compatible-library PR61 and documentation PR60. Exact check snapshots are in
[engineering evidence](evidence/phases12-19/engineering-pr-checks.json).

| Phase / PR | Source SHA | Delivered engineering |
| --- | --- | --- |
| 12 / [47](https://github.com/abyhai/fidel/pull/47) | `674106068c9770451d70e6ca51b1df9b5eb5f499` | Accessible choice states, retained-tab focus, large-text/error layouts |
| 13 / [48](https://github.com/abyhai/fidel/pull/48) | `db9838504c9190c2929e94784b9d77b8b84d93e7` | Family evidence reports, age editing, varied gate, atomic summary backup/restore |
| 13 / [49](https://github.com/abyhai/fidel/pull/49) | `dc4409a2af3654e0d7e7ad9a68a71647eebaa6a5` | Teacher reference/provisional plans, bundled-font PDF sheets and explicit local export |
| 14 / [50](https://github.com/abyhai/fidel/pull/50) | `d8df301c541aa6d3d1ba87b011f724671c869302` | Central bilingual catalog, plurals, retained active activities/feedback on language switch |
| 15 / [51](https://github.com/abyhai/fidel/pull/51) | `4b96238d1063ad747fcac5781d106bf5fca64807` | Versioned data-only authoring schema and local review CLI |
| 15 / [52](https://github.com/abyhai/fidel/pull/52) | `6b963fd6e6841d39b9bea689d54525402fccb7f2` | Isolated transactional package storage, integrity/version ledger and offline rollback |
| 15 / [53](https://github.com/abyhai/fidel/pull/53) | `906659a0e885583cc83df1dd207fd4f752bf64f6` | Gated package preview/activation/export and reviewed matching lessons without Flutter edits |
| 16 / [54](https://github.com/abyhai/fidel/pull/54) | `b66403ed7f0fc7fb2b677a60fb72497cc6520d5d` | Parent purchase/restore flow and trusted-result orchestration; default store gateway unavailable |
| 17 / [55](https://github.com/abyhai/fidel/pull/55) | `888232c57aafa260cc88dd44f2b429aa059a0197` | Repeatable privacy/license/asset audit, actual request checks, implicit font-egress fix and parent data information |
| 17 / [56](https://github.com/abyhai/fidel/pull/56) | `7f6228af18ff32f8da18d9dc98d566396e0f7cb1` | Defensive/untrusted-schema SQLite connections with preserved existing data |
| 18 / [57](https://github.com/abyhai/fidel/pull/57) | `123c38669624dc2651f609601e0495509c640bdb` | Real native SQLite contracts and assessed UI/isolation/restart integration on iOS |
| 18 / [59](https://github.com/abyhai/fidel/pull/59) | `4be23e19c99d09323625b25a81c52108f6859851` | Same integration suite on Android emulator, with source/device/runtime reports |
| 19 / [58](https://github.com/abyhai/fidel/pull/58) | `4715b2d0ad92dfb299e22b0482b085e4832a2287` | API 36 / Xcode 26 validation, unsigned release artifacts, artifact audits and draft store/support package |
| 17 follow-up / [61](https://github.com/abyhai/fidel/pull/61) | `30c62ee8f5db372d6e1d56534dc881610a4ce9ba` | Compatible SQLite3.51.1 package/actual lock, runtime-floor verification and passing native/release checks |

## Actual QA results

All fourteen engineering PRs listed above passed their required checks on the
recorded source SHAs. The snapshot preserves the actual check URLs/results.
The conditional manual CocoaPods lock artifact job is not a test and does not
run on PR events. Actual test assertions remain enabled.

The final Phase18 source passes 669 VM regressions and 377 tests in each
Chrome/Edge, including complete activity/profile/retained-route/offline browser
walkthroughs. iOS 18.5 passes 43 integration cases and three native metadata
tests. Android API35 x86_64 passes the same 43 integration cases. Actual SQLite
versions are 3.49.2 on iOS and 3.49.0 on Android. The local VM probe also passes
43 cases, using SQLite3.53.4; its missing-plugin warning is preserved and it is
not native device evidence. [Actual logs](evidence/phases12-19/ios-43-cases.txt),
[Android logs](evidence/phases12-19/android-43-cases.txt),
[local probe](evidence/phases12-19/local-vm-probe.txt).

The final compatible-library follow-up passes all 43 cases on Android API35
and iOS26.2 with observed SQLite3.51.1 on both, plus 669 VM/377 each browser
regressions and all seven required checks. [Android evidence](evidence/phases12-19/sqlite351-android-43-cases.txt),
[iOS evidence](evidence/phases12-19/sqlite351-ios-43-cases.txt) and the
[library update record](native-sqlite-library-update.md) include actual release
hashes, ABI version markers, manifest and metadata results. Later SQLite fixes
and the maintained SDK/binding migration still require review.

Phase19 local tooling passes 91 Node tests and five Python artifact tests.
Actual API36/Xcode26 debug/release builds and artifact metadata/hashes are in
[release toolchain evidence](release-toolchain.md). The observed 64-bit ELF
segments are 16 KiB aligned; generated APK ZIP alignment and signed-store
validation remain separate. Existing actual UI captures, PDFs and per-phase
evidence are linked from the phase architecture documents.

The first locked iOS attempt failed before Dart execution because Xcode used a
cloned simulator and the selected original was shut down. Explicit selected
device boot/readiness fixed it. The current-toolchain Android emulator attempt
hit a Gradle download timeout, then Maven Central HTTP429, and was retried on the
same SHA. These are recorded
as actual infrastructure failures, never as passed tests or assertion changes.

## Decisions and remaining work

The owner selected free sample plus lifetime unlock and will supply price/store
product IDs. **Kids Technology Inc.** is the owner-supplied legal operator.
Support/privacy contact and launch countries remain pending. Materials remain
unpublished. Approved IDs, 90-day detailed retention and OS-managed backups are
preserved. Unreviewed educational policies/content remain provisional/gated.

Acceptance remains incomplete. Required follow-up includes:

The [purchase restart follow-up](purchase-restart-recovery.md) adds a native
pending-only duplicate guard. It does not implement the secure offline
entitlement cache or clear the trusted billing acceptance below.

- Reviewed educational content, pronunciation, translations, threshold/prerequisite/confusion policies and commercial asset/license clearance. Earlier Phases05/06/08/09 remain partial as documented.
- Official store adapters, trusted verification, device-bound secure offline entitlement/restart recovery and actual purchase/restore/refund/account-change sandbox evidence. No backend is approved; callbacks or imported learning backups cannot grant access.
- Native SQLite patch/maintenance remediation. Connection safeguards and passing regressions do not clear the outdated native dependency risk.
- Physical phone/tablet, screen-reader, large-text, interruptions/low-memory, actual OS-backup recovery, native export and supervised age-band family-beta evidence.
- Professional privacy/store review, accurate native store screenshots/declarations, owner-approved price/IDs/regions/version, signing and final concrete release approval.

The content authoring schema handles all twelve declared kinds. The current
installed runtime consumer accepts reviewed visual matching lessons/reference
overlays/configuration; unsupported content/task kinds and prerequisite edges
are explicitly rejected. Other runtime consumers remain additional work.

No production billing, signed release, public deployment, store submission,
educator approval or family-beta completion is claimed. The next review uses
the exact code PRs above, then the documentation/owner-decision record and the
remaining gates in [release readiness](release-readiness.md).
