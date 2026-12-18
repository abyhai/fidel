# Explicit game lifecycle controls

This Phase 07 slice connects Detective, My practice, Family Train and Word Builder to the accepted explicit lifecycle API. It preserves the existing art, custom icons, age defaults, seven Train slots, eight visible-copy words and sole durable evidence writer. It adds bilingual Pause, Resume, Restart and Leave controls; it adds no automatic tab, route, background or disposal writes.

## Saved state and navigation

`GameLifecycleBridge` captures the current driver, round, revision and opaque view generation. New actions require a mounted, visible, current view and the existing storage/pending-command guards. The bridge keeps one presentation intent while `EvidenceGameDriver` retains the exact pending command and retry closure. It does not duplicate transport state or learning history.

Pause hides the assessed board and exposes progress, Resume and the existing save status. Acknowledged Resume produces a fresh prompt snapshot; matching preserves its one answered card until Next. Neither operation automatically plays audio. Restart, leaving an unfinished game and changing the displayed word require acknowledgement of the existing abandon command before clearing or navigating. Failed answers and finishes retain their exact retry and block replacement. Completed replay keeps the existing behavior and does not manufacture an abandon.

A storage acknowledgement can update the same mounted round while another route covers it. Fresh input and navigation still require the original view to be current; a late acknowledgement cannot open or close a different destination. `GameRouteExitGuard` applies the same policy to Back. Root game tabs return to their introduction after explicit retirement; pushed game routes pop only after retirement, a frame and a fresh route check. No platform exit or browser close is issued.

The existing keyed AppShell can still dispose a root game's pending retry when a parent selects another learner after a save error. This slice does not claim to solve that separate coordination requirement. A later explicit Family switch coordinator must retain the same driver, retry and retire before selecting the learner. Phase 07 remains partial until shell coordination and registry-driven discovery are accepted.

## Accessibility corrections

Font-loaded captures found that Amharic TextButton labels lacked the bundled Noto Sans Ethiopic fallback even though other controls rendered correctly. The central TextButton theme now uses that existing fallback; no font asset or dependency was added. A regression checks the effective style of rendered Amharic controls, rather than only the theme constructor.

The real browser completion flow also found that removing Train's lifecycle controls changed the unkeyed board's ListView position, disposing its render object and losing accessible progress/car labels while the painted board remained visible. A stable key on the existing board preserves identity. A real-SQL completion regression checks the retained render object, final progress, all seven order labels and exactly one completion. The original browser assertions remain unchanged.

## Validation boundaries

Source checkpoint `ed7dc82` passes 431 native tests, clean analysis and 146-file formatting. Both 41-asset release builds and unchanged actual Chrome/Edge four-game/report/offline flows pass on those exact bytes. The shared 263-test suite passed in each browser after the font correction and before the final Train key/VM-only regression; the rebuilt full application flows verify the final board semantics in both browsers. The [validation record](evidence/phase-07-controls/validation-results.json) includes source/capture hashes, commands, SDK and exact boundaries. All six checks subsequently passed on `5f44a4a`, including 431 native/263 each browser and 3/3 iOS tests; [PR #37 merged at `7357778`](evidence/phase-07-controls/merged-ci.json).

The archive includes 24 correctly staged, font-loaded English/Amharic captures at 320px and 200% text, plus representative actual-browser captures. Earlier failures remain part of the record: old widget fixtures needed visible-row settling and the new explicit Leave confirmation while preserving their original assertions; font-loaded captures exposed the Amharic fallback issue; and the actual Chrome completion check exposed Train's semantics identity issue. Initially mislabeled capture stages were corrected in the ignored capture harness, with examples preserved separately. Readable logs trim terminal padding only and preserve original bytes in `.raw.gz`; [archive notes](evidence/phase-07-controls/archive-notes.json) record hashes and additional documentation checks.

Native widget captures and automated browser semantics do not establish physical-device, human screen-reader or native-speaker approval. Draft educational content and audio remain gated under the owner's instruction.
