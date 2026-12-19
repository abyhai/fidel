# Phase 12 — accessible refinement

Base: main `a87b85e10beb5e491395b6397dcba88513657130` (PR #46).
The existing theme, original scenery, typography, finite celebrations, age
defaults, responsive navigation and retained activities were inspected and
preserved. This is an incremental accessibility change, not a new redesign.

`FidelChoiceChip` retains Material pointer/keyboard behavior and adds an explicit
mutually exclusive checked semantics node. Its visible checkmark makes selection
readable without color. This addresses the pinned Flutter HTML renderer's
missing selected-state ARIA for the Play difficulty controls. Other raw
ChoiceChips still need the same audit; this is not a global screen-reader claim.

Each retained navigation tab has an `ExcludeFocus` boundary and reading-order
focus traversal. Hidden games remain mounted with their existing evidence and
lifecycle owners but cannot receive keyboard focus. No history is created by
navigation.

`FidelStatusPanel` provides a scrollable, centered message/action layout for
loading, empty and retry states. Family, reports and the adventure map use it.
Its bounded width and minimum viewport height keep retry reachable on short
landscape screens with large text. Storage failures retain saved data and
existing retry/learner guards.

Regression checks cover real keyboard activation, checked semantics, hidden-tab
focus exclusion, 320px/200% and landscape/200% retry reachability, and the actual
theme's text contrast ratios. Four actual bundled-font captures are in
[the preview directory](../design/previews/phase-12/). These are widget renders,
not physical-device or human translation approval.

Local results: 597 native tests, 333 each in Chrome and Edge, 62 Node tests,
clean analysis, 185 files with unchanged formatting, production release build
(46.4s, 41 offline assets), isolated HTML smoke release build (95.8s) and four
captures pass. Browser walkthrough evidence is recorded separately after the
final run. An initial walkthrough exposed semantics-only scrolling in the
harness; real wheel input now moves the painted surface. Existing evidence,
receipt, exact-envelope and offline assertions remain. The final switch
assertion checks all three enabled radios and exactly one checked default.

Physical Android/iOS phone/tablet layouts, VoiceOver/TalkBack, hardware pointer
and keyboard, low-memory behavior, native-speaker wording and owner acceptance
remain outstanding. Existing content/audio and Phase 10 educational gates
remain. The owner authorized continuation through the remaining phases; release
and commercial approvals are still reserved.

Both final [Chrome](evidence/phase-12/chrome-walkthrough.json) and [Edge](evidence/phase-12/edge-walkthrough.json) full production/onboarding, activity, exact-history, learner-switch and origin-stopped offline flows pass with checked radio assertions and no uncaught exceptions. [Validation/source hashes](evidence/phase-12/local-validation.json).
