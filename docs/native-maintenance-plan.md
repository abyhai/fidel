# Native SQLite maintenance assessment

Engineering assessment dated 2026-12-18. This is not professional security
clearance. The compatible reviewed source pins `sqlite3` 2.7.4,
`sqlite3_flutter_libs` 0.5.41, Drift 2.24.0 and Flutter 3.27.4 / Dart 3.6.2.
Actual Android/iOS SQLite 3.51.1 evidence is recorded in the
[library follow-up](native-sqlite-library-update.md).

## Verified maintenance constraint

The [plugin changelog](https://pub.dev/packages/sqlite3_flutter_libs/changelog)
identifies 0.5.41 as its final code-bearing release; 0.6.0+eol removes its
implementation. Replacing just that pin would remove the native library.
The [binding changelog](https://pub.dev/packages/sqlite3/changelog) documents
the 3.x move to build hooks, changed loading/configuration and API differences.
This requires a coordinated SDK/build migration, not another compatible plugin
bump.

Published metadata for [sqlite3 3.9.3](https://pub.dev/api/packages/sqlite3/versions/3.9.3)
and [Drift 2.36.0](https://pub.dev/api/packages/drift/versions/2.36.0), fetched
on the assessment date, requires Dart >=3.10.0. Drift 2.36.0 accepts sqlite3
^3.4.0. Those constraints are compatible with each other, but not the pinned
Dart 3.6.2. No newer SDK, dependency lock or native asset has been adopted by
this assessment. A current binding version does not prove its bundled SQLite
contains every current upstream fix; inspect the exact selected library.

## Application exposure and remaining uncertainty

The [SQLite vulnerability index](https://sqlite.org/cves.html) describes attacker
SQL and crafted database inputs as important preconditions, with fixes later
than 3.51.1. That does not prove this app is exploitable or clear its older
library. Engineering inspection found these boundaries:

| Surface | Implemented boundary | Required review |
| --- | --- | --- |
| Learning/content files | Native factories open fixed app-support filenames, not user-selected SQLite files | OS-restored or locally modified databases remain a distinct threat surface |
| Summary/package imports | Bounded, validated JSON; no raw SQL/SQLite import API | Recheck all consumers when import formats or native libraries change |
| Connection setup | Defensive mode, untrusted schema, disabled extension loading and double-quoted string literals | Existing safeguards do not establish coverage of later native bugs |
| Extension APIs | No production virtual-table creation, changeset-apply, load-extension or user-function calls found in the scoped search | Compiled features can still be reachable through corrupted database/schema content; inspect actual builds |
| Browser learning storage | Existing transactional IndexedDB adapter | Retain it; this native migration does not authorize replacing browser storage with SQLite/WASM |

Evidence paths: `mobile/lib/core/storage/learning_repository_factory_native.dart`,
`profile_database.dart`, `sqlite_safety.dart`,
`mobile/lib/core/content/content_storage_native.dart` and the reviewed JSON
backup/package repositories. Search results alone are not a complete SQL
injection or memory-safety audit. Professional applicability and exact-artifact
review remain open.

## Reviewable migration scope

1. In an isolated branch, select and pin a maintained Flutter/Dart pair satisfying
   the resolved package constraints. Resolve the complete dependency set and
   review licenses, hashes, native-hook downloads and offline reproducibility.
2. Retain feature-first Flutter/Riverpod, SQLite repositories, fixed data paths,
   schema versions and OS-backup policy. Remove the obsolete native plugin only
   when the replacement build hooks actually supply SQLite on both platforms.
   Adapt binding APIs and connection safeguards without dropping assertions.
3. Verify Android21/iOS12 support against the selected SDK, plugins and actual
   artifacts. Any necessary raised minimum or changed storage architecture is a
   separate owner decision, not an incidental dependency fix.
4. Run current unit/widget/browser and real native repository/UI contracts;
   upgrade databases made by the current app without resetting learners,
   details, summaries, content snapshots or preferences. Include interrupted
   migrations, detail expiry, deletion, restore and pending-purchase isolation.
5. Record actual runtime SQLite version, source identity/compile options, native
   asset inventory, ABI/16KiB alignment, release permissions, privacy manifests,
   application identity/minimums and unchanged-source/lock checks. Refresh the
   vulnerability assessment against those exact binaries.
6. Require physical phone/tablet/offline/backup/accessibility and professional
   security acceptance before release. Test any rollback/fix against newer
   databases; do not assume an older binary can safely open a newer schema.

This plan neither changes OS support nor clears the security gate. It supplies
the concrete maintenance scope while current engineering validation proceeds.
