# Phase 10 — focused handoff

Owner-authorized integration PR [#45](https://github.com/abyhai/fidel/pull/45)
merged as `808fa7da325290e5b2026cc6bcaf5be3617093e2`, after all six checks
passed on corrected head `c0510ccd0bf9f653699004abd5595532b6353c51`, including
both full browser/offline flows, Android and iOS. Phase 10 engineering is merged;
educational review gates below remain unfulfilled. Do not claim approval from
the engineering merge.

Current follow-up: `feature/phase-10-durable-adaptation`, based on authorized
foundation merge `aff59d2a572e7ae485576144b585d12fb0c551f1` (PR #44; all six
checks passed). Completes the remaining engineering for retained per-target
summaries, daily/practice integration, adaptive hint offers and reviewed
prerequisite/confusion-pair configuration. See [current architecture](adaptive-learning.md).
Thresholds, production prerequisite/pair content and new translations still need
human educational review; no approvals are invented. These remain acceptance
blockers, alongside physical-device QA. Phase 11 is separately authorized next.

The tests retain existing assertion coverage. One practice seed expectation
changes to the deterministic daily target (`ሑ` for the fixture day), while
Detective's original seed vector and legacy due ordering are preserved. A
polling prototype exposed pending-timer lifecycle regressions and was replaced
with Home-entry/resume refreshes. No test timers/assertions were disabled.

Hosted browser acceptance exposed a smoke expectation that advanced activity
totals alone after the fifth round's answer. The harness now also asserts the
exact target reference, independent result, per-target counters, streak, due
interval and session cursor, while retaining the full snapshot, other-learner
and unchanged-envelope assertions. The initial failed browser head is not merge
evidence; the PR records the corrected exact head separately.

## Foundation validation (historical)

Integration local validation: baseline 570 native tests; 578 native and 320 each
Chrome/Edge pass, clean analysis, 174-file non-writing format check, offline
enforced lock unchanged, 62 Node regressions and 25 planning documents pass.
Production release web build passes (48.6s), with 41 offline assets finalized.
After the final summary/skill-total consistency guard, all 53 affected model,
real-SQLite and font-loaded capture cases pass. Final exact-head hosted checks
are recorded in the integration PR, including both real browser repository
contracts and full app/offline flows. No physical-device acceptance is claimed.

Branch: `feature/phase-10-adaptive-foundation`.
Base: `dd7c41b3b3394a9163d517d31a88e5c362034cb5`.

Read AGENTS.md, [the phase prompt](prompts/10-adaptive-learning.md) and
[architecture/rules/remaining PRs](adaptive-learning.md). This slice adds a pure
skill-specific evidence projection and explainable planner, with no live UI or
durable adapter integration. Phase 10 remains partial. Thresholds are explicitly
provisional pending independent educational review. No merge is authorized by
this handoff.

Initial audit: local main matched GitHub main exactly; clean working tree;
no open PRs. Baseline 552 native tests pass. Phase 09's PR #43 is merged;
reviewed content/audio/comprehension/reading-evidence deliverables remain, as
listed in the architecture document. No already-delivered reading UI is rebuilt.

Eighteen new portable regression cases initially pass, covering empty/sparse
history, skill/learner/version isolation, provisional matches, due cross-session
evidence, early/long sessions, all assistance kinds, unflagged retries, preserved
recovery history, replay/conflict handling, future clocks, prompt deduplication,
hint support/reset, differentiated plans, all age defaults, new/review balance,
prerequisite gating/cycles and seeded canonical ordering.

Local Windows validation (Flutter 3.27.4 / Dart 3.6.2): 570 native tests pass,
312 each in actual Chrome and Edge pass; analysis reports no issues;
169-file non-writing formatting passes; offline enforced dependency resolution
passes with unchanged lock; 62 Node regressions and the 25-document planning
validator pass. `git diff --check` passes. Browser suites include the new rules
and retained repository, game and Phase 09 reading cases. The initial sandbox
blocked Windows `ver`/Node worker spawning; reruns with process access passed.
See [machine-readable results and source hashes](evidence/phase-10/local-validation.json).
The production web release build passes (47.6 seconds); post-build offline
finalization passes with 41 cached assets. No new full app/browser walkthrough is
claimed for this domain-only slice; hosted browser CI supplies that regression.

No UI changes: no new screenshots are claimed. Existing original artwork/fonts,
offline reader captures and accessibility controls are preserved. Local Windows
tests use the documented ignored SQLite DLL. Android/iOS hosted checks and
physical device/human accessibility acceptance are separate from local results.

Next: additive durable summaries and safe repository integration, then reviewed
daily/practice UI and hints, then minimized confusion-pair design and human
threshold review. Do not infer target histories from legacy/activity totals,
retain expired detail, invent confusion pairs or mark either phase complete.
