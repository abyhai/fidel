# Native SQLite connection safeguards

This small Phase 17 follow-up hardens both the learning and separate content
connections before schema/version reads. It changes no database filename,
schema version, persisted evidence, retention, backup eligibility or aggregate.
It adds no new dependency, framework, network call or educational rule.

`configureSqliteSafety` uses the existing wrapper's documented `setIntConfig`
interface to enable defensive mode, disable trusted-schema execution and disable
extension loading. Double-quoted string literals are disabled; identifiers remain
valid and application values remain bound parameters. The three numeric option
IDs absent from the pinned wrapper's named constants are defined locally and
linked to [SQLite's API documentation](https://www.sqlite.org/c3ref/c_dbconfig_defensive.html).

Defensive mode prevents SQL features that deliberately corrupt database schema/
shadow pages. Untrusted schema cannot invoke unsafe application-defined
functions. Extension support compiled out of a native library is explicitly
recognized through its compile option, rather than calling an omitted setting;
otherwise both C/SQL extension loading are disabled at runtime. Other unsupported
settings throw and opening fails visibly, preserving the file instead of
silently reopening with weaker settings or an empty database.

Six regression cases run on actual SQLite for both repositories: extension and
misquoted-string rejection, schema-corruption rejection with saved values/schema
version intact, and an unsafe schema view that cannot invoke a registered
callback while a direct valid query still works. Existing content transactions
and backup/restore rollback tests pass with these safeguards. Full migration,
history, replay, retention, isolation and UI regressions are run for this slice.

This is connection-level mitigation, **not a native SQLite patch upgrade**, a
claim that arbitrary malformed databases are safe, or protection against a
privileged device owner. The [native patch-line/toolchain and physical-device
risks](privacy-security-review.md) remain open. Current native artifacts contain
the compile-option function needed by the guard; actual device integration/
backup/restore and final release binaries still require their own validation.
Web IndexedDB behavior and the prior zero-egress browser evidence are unchanged.

Validation: **669 native tests**, including 18 focused safety/content/backup tests,
passed. Analysis is clean, 236 files format unchanged, and the repeatable source
audit reports no tripwire finding. [Actual logs/results](evidence/phase-17-sqlite/results.json)
record the scope; exact-head hosted platform checks are pending at PR creation.
