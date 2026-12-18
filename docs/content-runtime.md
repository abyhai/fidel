# Offline content package storage

The Phase 15 storage slice adds `ContentRepository` and separate native SQLite
and browser IndexedDB adapters. The subsequent [teacher import and lesson
practice slice](teacher-content-lessons.md) connects these to the application.
The [authoring schema/CLI](content-packages.md) remains shared.

## Transactions and recovery

Native storage owns `fidel_content.sqlite` with a single schema-1 `content_state`
row; browser storage owns `fidel_kids_content_v1`, schema 1, `state` store. Neither
opens or migrates the learner database. A single transaction reads the previous
state, validates the requested change, then commits the full new state. SQLite
uses `BEGIN IMMEDIATE`; IndexedDB uses one readwrite transaction, including its
read/validation/write callbacks. Concurrent connections serialize mutations.

The state retains active and previous complete package snapshots, exact
identity/digest bindings and per-package version high-water marks. At most 16
package IDs/128 version identities are retained; reaching a limit rejects a new
identity without pruning evidence. Two package payloads plus the bounded ledger
fit a 20 MiB storage envelope, allowing JSON string escaping of both 4 MiB
snapshots. Canonical package size is checked again before writing.
A same-version/different-digest import is rejected.
Reapplying the current package is idempotent. Ordinary activation rejects versions
below the high-water mark; only explicit rollback selects the previous snapshot.
Rollback revalidates compatibility, review evidence, runtime support and identity
and swaps the two snapshots without reducing high-water marks. It never changes
learner summaries, receipts, entitlements or curriculum IDs.

Startup validates the active package again. If its payload is damaged, a valid
previous snapshot with the recorded digest is used offline and recovery is
reported. If neither payload is valid, bundled content is selected and recovery
is reported. Reads preserve the damaged values rather than silently rewriting
history. Explicit new activation preserves the last valid snapshot as rollback.
Selection reports whether a validated previous snapshot exists, so Teacher
controls disable unavailable rollback.
Unknown storage envelopes/schema versions fail visibly and cannot be overwritten
by activation. Storage failures are not replaced with ephemeral success.

## Runtime capability boundary

The first consumer contract accepts globally and individually reviewed lesson
selections/reference overlays and visual-matching game configurations only.
Packages with reading, media, vocabulary, rules, exceptions, translations,
prerequisite policies, lesson prerequisite edges or other game tasks are rejected
for activation with an unavailable-consumer error. They remain valid authoring
formats. Supporting a schema is distinct from consuming its educational content.
The teacher lesson consumer is a subsequent slice; no production package is
bundled/activated here and no approval or history is synthesized.

## Regression coverage

The same contract runs on actual native SQLite and browser IndexedDB: empty
state, idempotence, explicit rollback, version/digest conflicts, invalid import,
mutation failure, corrupt-active recovery, bundled fallback and unknown schema
preservation. Native tests also inject a SQLite trigger write failure and assert
the content database has no learner tables. Browser tests reopen the database
and activate concurrently from two connections, then reopen and roll back.
Tests use unique synthetic databases and synthetic review records only.

All installed content is public curriculum plus maintainer provenance/review
metadata. It contains no learner records, tracking or automatic network fetch.
Browser storage can be evicted by the browser; native/device backup behavior and
actual low-storage/process-kill validation still require physical-device QA.
