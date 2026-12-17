# Matching consumers of the shared game framework

Detective and My practice now create rounds through the shared registry. The
existing `EvidenceGameDriver` remains their only durable writer and exact-retry
queue. Browsing creates no session. A candidate binds only after explicit Start
is acknowledged; answer/hint callbacks acknowledge the committed envelope before
the engine or feedback advances. An invariant failure retires that local round
and offers a fresh start without writing another answer.

The composition providers inject the registry, a fresh random factory and UTC
journey clock. Tests inject deterministic randomness. Production seeds and plans
are ephemeral. Detective uses the approved 2/3/4 choices and 3/5/7 prompts for
the three age bands; an explicit 2–4 choice selection remains an override through
Play again. My practice preserves its existing age plan and due-first selection.
No new curriculum sequence, mastery threshold or approval is introduced.

One immutable answered prompt is retained only for disabled feedback until Next.
New answers always use the current prompt. Expiry, deletion, replacement and
disposal invalidate the adapter and clear this view. A removed learner leaves
only a disabled neutral-dot shell and original scalar plan length; no target
glyph, learner binding or target semantics remain. The existing deletion
regression assertions are preserved and strengthened.

Premium artwork, layout, bilingual labels, tactile choices, hints and completion
views remain. Train and Word Builder still use their prior consumers in this
slice. Registry-driven discovery and shared pause/restart/exit remain separate
Phase 07 work.

Source checkpoint `bbc04e55f220c6a7cfa1741c4a26f14acbb30636` passes **299 full
native tests**, including nine new real-SQL widget cases, all existing strict
matching/recovery/navigation tests, whole analysis and 125-file formatting.
After that full run, two deletion assertions were added and its focused test
passed again; production source did not change. Dependencies are unchanged and
offline enforced. Independent source review approved the ACK, expiry, deletion,
configuration and stale-callback boundaries.

[Exact hashes, commands and logs](evidence/phase-07-matching/results.json) record
that this original checkpoint excludes the parallel audio branch.

The reconciled runtime checkpoint `585f070be419c5e94ab99e9cca3b0623376b14a7`
includes audio and both browser test groups. It passes **362 native tests**,
**248 each in actual Chrome/Edge**, whole analysis, 140-file formatting and both
release builds. Both complete app smoke commands exit 0: four activities,
independent/assisted reports, siblings, full reload, origin-stopped offline
reload, bundled fonts, real audio-bundle validation and zero media requests.
Actual browser exits and isolated profile cleanup are confirmed. Inspected
completion and 320-pixel report captures preserve the premium design.

[Combined commands, 155 unchanged source hashes and captures](evidence/phase-07-matching/combined/validation-results.json)
record this acceptance boundary. Subsequent changes reconcile review documents
and add this evidence; runtime/test/tool/web source is unchanged. Exact-head
hosted checks remain required before merge. No physical-device, reviewed-content
or release result is claimed.
