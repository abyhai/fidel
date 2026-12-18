# Phase 09 — focused handoff

Branch: `feature/phase-09-reading-foundation`.
Base: main `6dbce75755a3aa04c0d69457ca9d81ccd349a7f5`.

Read AGENTS.md, [the prompt](prompts/09-reading-academy.md),
[architecture](reading-academy.md) and the roadmap first. The previously referenced
Phase 09 handoff did not exist in fetched history; this file records the first
actual Phase 09 checkpoint. Phase 08's separate branch/PR #42 is preserved and
is not a dependency of this slice.

Owner subsequently authorized merging all pending changes. PR #42 merged at
`2020a6caf5367d66291555330aa91eb611ff8c4f`; PR #43 now reconciles that main commit.
Both phase rows, changelog sections and all three Balloon/reading browser test
groups are retained. Combined-head checks are recorded in PR #43 separately from
the original checkpoints below. This does not complete either phase.

Delivered engineering: versioned immutable reading package with provenance and
fail-closed review/dependency validation; unchanged eight inherited draft words/art;
category filtering and larger word text; guarded Story Forest navigation; reviewed
passage list and offline page/reread reader. Production contains no passages.
Synthetic reader fixtures are test-only. No audio/comprehension approvals, new
skills, database formats or data collection are introduced.

Foundation checkpoint `fa4b22f60a9fcf20dd819e1e69f47fdfec5060be` local validation:
baseline 531 native tests; 546 native tests; 288 each in
actual Chrome and Edge; 164-file non-writing formatting; clean analysis; unchanged
offline enforced lock; 62 Node regressions and the 25-document planning validator.
Sixteen affected cases including real-font capture also pass. A new pending-answer
case exposed ExpansionTile state loss on scrolling; a PageStorageKey fixes it with
all assertions retained. Four actual font-loaded captures are linked in the
architecture document. Production and isolated HTML smoke release builds pass
(52.2s / 51.9s), each finalized with 41 offline assets. Both complete Chrome/Edge
walkthroughs pass, including four activities, reports, original-learner retirement,
online Story Forest, origin-stopped offline Story Forest and exact envelope
preservation. [Local evidence and source hashes](evidence/phase-09/local-validation.json),
[Chrome](evidence/phase-09/chrome-walkthrough.json),
[Edge](evidence/phase-09/edge-walkthrough.json).
All [six hosted foundation checks](evidence/phase-09/foundation-ci.json) passed on
`fa4b22f`, including Android and iOS. These do not substitute for the follow-up head.
Follow-up explicitly applies the reduced-motion-aware duration to word controls;
14 affected reading/evidence cases pass, including immediate open/close hit testing
with animations disabled. See [follow-up source hashes](evidence/phase-09/reduced-motion-followup.json).
The PR records its final exact head separately from the foundation checkpoint.
Hosted Android/iOS and exact-head checks remain
separate from local Windows validation; no physical-device acceptance is claimed.

Next slices: obtain reviewed original/licensed vocabulary, progression and stories
with text/meaning/picture evidence; add approved offline audio and reviewed timings
through shared audio ownership; implement reviewed picture comprehension and
sentence/story sequencing as distinct tasks with compatible evidence version fences
and report labels. Do not promote drafts, count browsing as proficiency, invent
approvals or mark Phase 09 complete. Owner already authorized engineering with
unavailable reviewed content gated. No merge, commerce, backend, public deployment
or release approval is implied.
