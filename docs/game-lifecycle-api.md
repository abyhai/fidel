# Explicit game lifecycle commands

`EvidenceGameDriver` now exposes `pause`, `interrupt`, `resume` and `abandon`
through its existing pending-command queue. Each action freezes the existing
session ID/revision and durable command across ambiguous replies, reconciliation
and Retry. Invalid, duplicate, terminal or competing pending actions return
without another write. New answer/hint actions require an active session.

`GameRound.acknowledgeLifecycle` accepts only the expected single lifecycle
receipt with the same binding, start and original expiry. Prompt/support and
outcome/completion checkpoints must be unchanged. Paused/interrupted rounds
reject evaluation, hints and advancement. Resume refreshes prompt identity and
preserves wrong/hint support, engine position and matching's awaiting-Next state.
An acknowledged abandon invalidates the round and releases its engine/view.

The repository/envelope still validate full durable history. The adapter keeps
its existing scalar checkpoint rather than another history or transport queue.
Transitions add no assessed answer, completion, reward or retention extension.
Original 90-day expiry, deletion/incarnation guards and exact conflict handling
remain. Neither disposal nor app lifecycle notifications automatically write a
transition in this slice; automatic resume is not introduced.

This is a core API foundation. Shared visible controls, explicit navigation
retirement and shell/tab/profile coordination remain separate Phase 07 work.
Existing profile-keyed shell disposal and process restart do not preserve an
ephemeral round/retry closure; this API does not claim to change that policy.

The isolated source checkpoint `d38b092` passes 63 focused cases, **380 native
tests**, **263 each in actual Chrome/Edge**, whole analysis, 139-file formatting
and unchanged offline-enforced dependencies. New coverage is 12 real-SQL driver
cases and 15 pure/browser round cases. Lost acknowledgements, sticky support,
concurrency, expiry, delete/re-add, strict receipt shape, stale callbacks and
terminal rejection are covered. The SQL fault fixture uses a healthy in-memory
connection; it establishes transaction/replay behavior, not process restart.

[Exact commands, source hashes and logs](evidence/phase-07-lifecycle/validation-results.json)
record the original audio/pure-framework base. Subsequent matching reconciliation
preserves all four lifecycle source/test hashes. Current exact-head platform CI
and the combined all-game acceptance remain before merge. No new content,
schema, dependency, approved audio or release result is claimed.
