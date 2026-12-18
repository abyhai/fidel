# Compatible native SQLite library update

This follow-up pins `sqlite3_flutter_libs` from 0.5.30 to **0.5.41**, preserving
the existing Dart `sqlite3` 2.x interface, Flutter3.27.4, Android minimum API21,
iOS minimum12, database paths/schemas, learner data and OS-backup policy.
Dependency resolution changes only this package. No new application framework,
backend, telemetry, SQL import or downloaded executable content is introduced.

The downloaded package's actual Android build declares
`eu.simonbinder:sqlite3-native-library:3.51.1`, and its CocoaPods specification
requires `sqlite3 ~> 3.51.1` with the maintainer's standard compile features.
The actual macOS-generated lock must be reviewed and committed before strict
deployment resolution can pass. Existing native security/learning/content/UI
integration tests must execute against the newly linked libraries and print the
runtime version; package names alone do not establish which library was loaded.

The package retains its MIT license. Its native SQLite sources are separately
covered by SQLite's public-domain terms; this inventory is not commercial/legal
clearance. Native runtime behavior and 16KiB ELF alignment require actual new
artifact/test evidence. Local VM tests use their separately supplied desktop
SQLite DLL and cannot prove Android/iOS binary compatibility.

## Maintenance boundary

The [maintainer changelog](https://pub.dev/packages/sqlite3_flutter_libs/changelog)
identifies 0.5.41 as the last code-bearing version with SQLite3.51.1. Version
0.6.0+eol removes the implementation and directs applications to Dart `sqlite3`
3.x/native assets. Do not replace this pin with that empty package while keeping
the current binding architecture.

This is a compatible old-version exposure reduction, not a claim of current
SQLite patch coverage. [SQLite's current release history](https://sqlite.org/changes.html)
lists later fixes and SQLite3.55.0. The maintained binding/native-assets path
requires a reviewed SDK/dependency migration with OS-support, storage, build,
offline and security evidence. The professional/native patch review gate remains
open until that maintenance path and actual threat exposure are reviewed.
Connection defensive/untrusted-schema safeguards remain enabled.

## Validation record

Actual lock generation was reviewed from [run50387066511](https://github.com/abyhai/fidel/actions/runs/50387066511)
on `3298990745035428d92f92b33b462a257973c9b0`, artifact17267465093.
It resolves SQLite3.51.1 and the maintainer's math/session subspecs, updates only
the SQLite/plugin checksums and preserves all other pod versions/checksums and
the Podfile checksum. Exact lock SHA256:
`6eea84bb60472c124485cb4834be346690aafce563421723b59a18065f71d32d`.
The [actual diff](evidence/native-sqlite-library-update/actual-lock.patch) is
retained. Native integration now also requires runtime SQLite >=3.51.1 so an
accidentally linked older system/plugin copy cannot pass unnoticed.
Native runtime/artifact results remain pending; prior 43-case native passes on
3.49.x establish the baseline, not this dependency update's result.
Local analysis and all 669 VM regressions pass. The first review-artifact
resolution correctly refused to retain the incompatible old 3.49.2 lock. The
manual artifact-only producer now uses targeted `pod update sqlite3
sqlite3_flutter_libs`; ordinary CI still requires `pod install --deployment`
against the reviewed committed lock.
