# Responsive adventure map and stack integration

The reported 2560px browser view stretched the map across the entire window.
World scenes independently scaled a 440×290 drawing into wide, 140px-high
strips. The map now centers a maximum 1160px viewport with 20px internal margins,
preserves the original scene aspect ratio, clips artwork to rounded cards and
gives world descriptions a shared minimum height without capping growing text.

Quest, world and collection grids choose columns from available width and text
scale. A safe area and one retained scroll view keep controls reachable on
phones, short landscape screens and at 200% text. Existing strings, activities,
rewards, storage, learner isolation and reduced-motion behavior are preserved.

Six added widget regressions cover wide English/Amharic views at normal/200%
text and actual Explore navigation in 800×360 landscape at 200%. Existing
320px/error/isolation/browsing regressions remain enabled. Five actual
[bundled-font captures](../design/previews/adventure-layout/README.md) show the
implemented map with explicitly synthetic evidence, not real learner records.

Local validation passes all 684 VM tests, 43 scoped Node regressions, clean
analysis and unchanged formatting across 243 Dart files. The capture helper
passes with bundled fonts. Combined browser/native/build CI is required before
the authorized main merge; these local results are not physical-device evidence.

## Owner-authorized integration

The owner requested merging all unmerged changes into main. The recorded 18
open PRs (#47–#64) have passing checks and every recorded head is an ancestor
of this layout candidate. [The pre-merge record](evidence/adventure-layout/premerge-pr-checks.json)
retains each original base, exact head and check result. The previous main
baseline was `a87b85e10beb5e491395b6397dcba88513657130`.

The integration preserves original commits with a normal merge after the
combined candidate passes validation. Existing stack PRs can be retargeted to
main so their included heads are accounted for by that merge. No force push,
test suppression, protection bypass or branch deletion is part of this work.
Observed merge/check status remains available on the repository's pull requests.

Engineering integration does not clear the [release gates](release-readiness.md).
Pricing/product IDs/sample boundaries, contact/country decisions, official
trusted billing/cache, reviewed content/security/privacy and physical-device/
supervised beta acceptance remain open. No signed distribution or publication
is authorized by the main merge.
