# Native release toolchain preparation

Phase 19 prepares explicit Android compile/target API 36 with AGP 8.13.2,
Gradle 8.13 and Kotlin 2.3.10; Java 17, Android minimum API 21, application ID,
SQLite files, backups and Flutter 3.27.4 remain unchanged. The existing official
Gradle 8.3 launcher still verifies the selected distribution. Its unchanged
binary hash and the official 8.13 distribution hash are separately enforced.

The macOS job selects Xcode 26.3, records and requires an iOS 26.x device SDK,
and uses the available iOS 26.2 simulator. CocoaPods deployment resolution,
identity tests, real SQLite/UI integration and source-drift checks remain
mandatory. The artifact-only lock preview is still manual-dispatch only.

CI also attempts an unsigned Android release AAB and an unsigned iOS release
device app after debug validation. These are review artifacts, not signed store
deliverables or an archive accepted by App Store Connect. No signing identity,
provisioning profile, store credential, upload or production billing is added.
Actual new-toolchain build and runtime results remain pending until executed.

## Why these versions

- [Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878)
  require API 36 for new mobile apps and updates from August 31, 2026.
- [AGP 8.13 compatibility](https://developer.android.com/build/releases/agp-8-13-0-release-notes)
  supports API 36.1, uses Gradle 8.13 and requires Java 17.
- [Kotlin compatibility](https://kotlinlang.org/docs/gradle-configure-project.html)
  lists Kotlin 2.3.10 with Gradle 7.6.3–9.0 and AGP 8.2.2–9.0 support.
- [Official Gradle checksum](https://services.gradle.org/distributions/gradle-8.13-all.zip.sha256)
  is `fba8464465835e74f7270bbf43d6d8a8d7709ab0a43ce1aa3323f73e9aa0c612`.
- [Apple SDK requirements](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/)
  require Xcode/iOS SDK 26 or later for uploads from April 28, 2026.
- [Runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md)
  lists Xcode 26.3 with iOS 26.2 SDK/runtime. Actual runner logs are authoritative.

This does not upgrade Flutter or native SQLite. Their maintenance/security
risks remain in [privacy review](privacy-security-review.md). API 36 behavior,
especially edge-to-edge and large-screen layouts, requires actual device QA.
Passing a build does not establish physical-device or store acceptance.

## Owner release package — still blocked

[Store materials working draft](store-materials-draft.md) separates existing
assets, proposed English wording and missing native captures/declarations.

The approved identity is `com.fidelkids.app`; `0.3.0+2` remains a development
version. Free sample plus lifetime unlock is approved. Price, store product IDs,
the precise free/paid content boundary, release version, signing and regions
are pending. Do not generate prices, signing identities or store declarations.

Before requesting final release approval, assemble exact candidate SHA and
protected CI results; signed AAB/iOS archive hashes and store validation; device,
screen-reader, offline/backup/recovery and supervised beta findings; reviewed
curriculum/audio/translation versions; commercial asset/license clearance;
professional privacy/store review with operator/contact/countries; official
store adapter, secure entitlement and sandbox purchase/restore/refund evidence;
approved descriptions, original graphics and actual phone/tablet screenshots;
support, rollback and release notes. Each missing item blocks release.

For a rollback, preserve existing learner data and durable evidence, use the
reviewed content snapshot rollback for curriculum only, and validate any app
fix against databases created by the later version. Never promise that an older
binary can read a newer schema or that a store permits an arbitrary downgrade.
No public release or beta distribution is authorized by this engineering PR.
