# Train and Word Builder shared rounds

Family Train and Word Builder now create rounds through the existing registry
and the generic composition factory. Matching's provider/random override APIs
are preserved. The four activities share immutable prompts, evaluation and
acknowledgement checkpoints; `EvidenceGameDriver` remains their only durable
writer and retry queue. Browsing reserves nothing. Engines advance only after
the exact answer/hint and required finish receipt are acknowledged.

Train keeps its seven cars, existing family inventory, hint behavior and original
illustration. Word Builder keeps the eight existing pictures/words, visible-copy
task and separate indices for repeated tiles. Failed final saves block word
navigation so the frozen completion can be retried. Acknowledgement mismatch
retires the local view without another outcome. Learner binding, deletion,
original expiry, stale callbacks and cleared caches remain guarded.

The selected Train family and one completed Word tile layout are presentation
state only. They clear on retirement, expiry, deletion or disposal. This adds
no vocabulary, linguistic approval, activity kind, schema, dependency, stored
seed, reading/spelling claim or new child-data field. Premium colors, art,
controls and completion views are preserved.

The initial source checkpoint `77e8c78` passes 12 new real-SQL cases and 311 full
native tests, analysis and 126-file formatting. It excludes the parallel audio
foundation. [Initial evidence](evidence/phase-07-sequencing/initial/validation-metadata.json)
records that scope explicitly.

Combined checkpoint `09cbcd5` passes **401 native tests**, **263 each in actual
Chrome/Edge**, analysis, 142-file formatting, both 41-asset release builds and
both complete four-game/report/sibling/offline browser flows. It includes the
matching consumers, lifecycle API and advisory, but no new lifecycle UI controls.
An isolated update-fixture counter then exposed cancelled HTTP responses that
never emitted `finish`. The three-file test-only repair settles each response
once on `finish` or `close`, keeping every original timeout and assertion.

Final checkpoint `b2b20e2` passes **54 Node tests** and both repaired two-version
fixtures with normal browser exit and isolated-profile cleanup. All 191 other
inputs in the 194-file original manifest are unchanged. No Dart/build/full-app
rerun is claimed after that harness-only repair. Original failure evidence,
source hashes, exact commands and inspected game/report/narrow captures are
[preserved together](evidence/phase-07-sequencing/combined/validation.json).

Subsequent accepted-main reconciliation and documentation updates do not change
runtime/test/web/tool inputs. Current exact-head hosted acceptance remains before
merge. Shared visible lifecycle controls, registry-driven discovery and shell
coordination are separate remaining Phase 07 work. Physical-device accessibility,
reviewed content/audio and commercial release gates remain.
