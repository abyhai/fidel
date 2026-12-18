# Phase 10 — focused handoff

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
