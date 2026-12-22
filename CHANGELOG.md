# Changelog

## 2026-12-22 — Private mobile beta preparation (unreleased)

- Align the iOS deployment floor at 13.0 and verify packaged device metadata;
  preserve the reviewed CocoaPods dependency versions and native test gates.
- Add optional owner-local Android upload signing without committed keys or
  debug release signing; ordinary CI still audits unsigned release bundles.
- Add independent iPad simulator integration coverage and a private
  TestFlight/Play Internal Testing runbook with physical device test matrix.
- Signed deliverables, account access, hosted validation, privacy review and
  physical-device testing remain open; no store upload or release approved.

## 2026-12-20 — Picture-led Kitchen gallery (unreleased)

- Replace the Kitchen's small recipe rows with large, fully tappable illustrated
  dishes, a Buna welcome and a saved-recipe sticker collection.
- Add responsive meal grids and readable locked cards with explicit button
  semantics; give world selectors companion pictures and a selected check.
- Preserve all nine recipes, age-specific play, saved rewards and adult gates.
  Add responsive/pointer/keyboard/semantics tests and decoded-font/art captures.

## 2026-12-20 — Responsive Home refinement (unreleased)

- Bring illustrated learning choices ahead of progress panels; balance four
  desktop cards, two tablet cards and full-width narrow/large-text choices.
- Stack welcome text and artwork at large text; use bottom navigation in short
  landscape windows while preserving retained learning state.
- Add bilingual responsive regressions and actual bundled-font Flutter captures.

## Buna’s Word Safari (unreleased)

- Add six bilingual vocabulary collections with picture matching, Amharic
  word-to-picture and picture-to-word play, plus four sentence clues.
- Make all four worlds directly reachable with compact mobile-first shortcuts;
  saved collection stickers and 2/4/6 milestones use existing play stars.
- Freeze nested reward versions 1–4 and add v5; no extra child data or assessed
  mastery. Add age/language, replay, backup and font-loaded capture regressions.
- Draft translation and educator review, hosted CI and family/device QA remain.

## Technology Lab and mobile-first world entry (unreleased)
- Add one-tap mascot-led Kitchen, Kindness and Tech Lab shortcuts to Home and Play.
- Add six age-adapted tech missions, bounded editable robot programs and project badges.
- Preserve saved stars with nested reward v4 and frozen older versions; no new child data.
- Add responsive, persistence and screenshot coverage; human content/device acceptance remains.
- Isolate the iOS Flutter integration device from XCTest, separate simulator
  preparation from the test timeout, and retain verbose launch diagnostics.
  Keep all native assertions and pinned tools; hosted acceptance is pending.


## 2026-12-19 — Tera’s Kindness Garden

- Add six bilingual illustrated missions alongside the original three, with
  age-specific prompts, meaningful alternative responses, two branching
  scenes, and gentle contextual feedback without shaming or forced sharing.
- Grow nine flowers from unique saved rewards; preserve v1/v2 flags and add
  nested v3 for the new mission IDs. No additional collected child data.
- Add branch, persistence, replay, bilingual accessibility and render checks.
  Fix singular kitchen counting copy and align completion cards. Draft content,
  exact-head checks and device/family acceptance remain separate.

## 2026-12-19 — Buna’s kitchen academy

- Expand from three to nine kitchen recipes grouped by breakfast, lunch and
  dinner, with separate world tabs and an illustrated growing plate.
- Add age-appropriate preparation/serving, visual ingredient counting,
  deterministic chef milestones, and grown-up meal ideas.
- Keep original reward IDs and v1 compatibility; use nested v2 for new recipe
  flags. Add native/browser backup and replay regressions plus gated widget flow.
- Draft translations, exact-head CI and human/device acceptance remain open.

## 2026-12-18 — Durable Little Life rewards

- Persist one learner-scoped participation flag per mission in existing SQLite
  and IndexedDB summary transactions; retain earlier Fidel evidence unchanged.
- Restore stars after reopening, prevent duplicate replay rewards and enforce
  tier unlocks and active learner/incarnation binding at save time.
- Add native/browser repository contracts, legacy summary/backup coverage and
  widget replay coverage. New content and human/device acceptance remain open.

## 2026-12-18 — Little Life Adventures (initial play slice)

- Add nine informal kitchen, kindness and technology missions with three levels,
  age-sized choices, bilingual vocabulary, original ingredient art and a robot board.
- Reward unique mission completion during the visit; existing saved Fidel stars
  also unlock levels. Keep play rewards distinct from assessed mastery; durable
  life-play rewards and content/human acceptance remain follow-up work.
- Document the expansion requirements and latest baseline check limitation in
  [Little Life Adventures](docs/little-life-adventures.md).

## 2026-12-18 — Responsive adventure map and authorized integration

- Centered wide map content, restored original scene proportions and rounded clipping, and made quests/collectibles adapt to width and text size.
- Added wide/landscape bilingual regressions and actual desktop/phone captures. Recorded the owner's authorization to integrate PRs47–64 with the layout fix; commercial/device/human release gates remain open.

## 2026-12-18 — Native maintenance assessment

- Verified published SQLite/Drift SDK constraints and documented the coordinated migration scope, data-preservation checks and remaining exact-binary/security review.
- Kept the maintained SDK migration and physical-device/professional acceptance open; no dependency or minimum-OS change is made by the assessment.
- Recorded all seven passing purchase-recovery source checks: 678 VM tests, 377 each browser, 44 native integration cases each Android/iOS and unsigned review builds. Store/device/human acceptance remains open.

## 2026-12-18 — Interrupted purchase restart guard

- Persist a minimal pending marker before a purchase request and recover it before allowing another purchase. Storage errors block retries; authoritative revocation still removes access.
- Added backup-excluded Android/iOS storage, channel/controller regressions and a real-native integration case. No receipt, learner data or entitlement is stored; trusted billing and device/store acceptance remain incomplete.

## 2026-12-18 — Candidate release gate tracking

- Added an explicit record of eleven blocked release gates and tested source-bound review metadata validation.
- Planning CI validates the record; a separate strict command rejects incomplete final packages. Human approval, billing and device work remain pending.

## 2026-12-18 — Native QA evidence and owner operator record

- Recorded 43 passing real SQLite/assessed-UI integration cases on each Android API35 and iOS18.5, alongside exact-SHA review-stack checks and explicit physical-device/beta limitations.
- Recorded Kids Technology Inc. as the owner-supplied legal operator in draft materials; contact details, countries, professional review and publication remain pending.
- Linked current unsigned release-bundle evidence and remaining engineering/release gates in the [phase handoff](docs/phases-12-19-handoff.md).

## 2026-12-18 — Current native release toolchain preparation

- Prepared explicit Android API 36 and compatible pinned Gradle/AGP/Kotlin versions, retaining the minimum supported Android API and existing SQLite data.
- Prepared Xcode/iOS SDK 26 validation and unsigned release review artifacts. Actual CI results and owner release gates remain separate; see [toolchain scope](docs/release-toolchain.md).

## 2026-12-18 — Native integration QA preparation

- Reused persistence/security regression contracts in SDK integration tests with isolated native SQLite files and an actual assisted/independent UI restart case.
- Added simulator execution, a review-only CocoaPods lock artifact job and an explicit physical-device/accessibility/family-beta matrix. Native execution remains pending until actual results are recorded.

## 2026-12-18 — Native SQLite connection safety

- Enabled defensive/untrusted-schema safeguards, disabled extension loading and double-quoted string literals on learning/content connections before schema access.
- Preserved database versions, values, migrations, backups and transactions; 669 native regressions passed, including six new security cases. This is mitigation, not a native patch upgrade; see [scope](docs/sqlite-connection-safety.md).

## 2026-12-18 — Privacy inventory, request checks and parent data information

- Added source/dependency/license/asset inventory with telemetry/network/credential/permission tripwires and redacted application-target browser request checks.
- Added tested read-only native artifact inspection and CI metadata/permission/dependency reports, plus bilingual factual backup/retention/export/deletion/shared-device information for parents.
- Recorded actual development-artifact results, current policy sources and unresolved native/store/legal/device risks. No compliance or release approval is claimed; see [privacy review](docs/privacy-security-review.md).

## 2026-12-18 — Parent lifetime-access flow preparation

- Added grown-up-gated, bilingual store-offer/restore UI and serialized purchase orchestration that cannot grant access from a callback, pending payment or unavailable verification.
- Added matching SKU/store-price checks, cancellation/interruption handling, duplicate prevention and authoritative entitlement reconciliation tests with unchanged learner history.
- Production gateway stays explicitly unavailable. Official adapters, secure cache, pricing/IDs and real sandbox verification remain blocked; see [scope and store requirements](docs/lifetime-purchase-flow.md).

## 2026-12-18 — Gated package controls and reviewed lesson practice

- Added explicit package paste/preview, source/reviewer evidence, confirmed activation/rollback and local export under Teacher controls, with draft bilingual copy.
- Connected reviewed age-sized visual matching lessons to the existing receipt/lifecycle/hint engine, rejecting stale package/learner starts and preserving actual history. Added CLI snapshot rollback.
- Added bilingual large-text confirmation/history regressions, actual assisted lesson completion and browser package captures. Other authored content consumers and human/device review remain; see [teacher content architecture](docs/teacher-content-lessons.md).

## 2026-12-18 — Isolated offline content storage

- Added separate SQLite/IndexedDB content databases with atomic activation, digest/version conflicts, previous-package rollback and offline corruption recovery.
- Added shared adapter regressions, actual SQL failure injection and concurrent browser/restart coverage. Teacher import/lesson controls remain a subsequent slice; see [runtime architecture](docs/content-runtime.md).

## 2026-12-18 — Data-only content packages and local review tooling

- Added bounded schemas for curriculum references and authored content, exact review hashes/provenance, dependency/asset validation and stable progress identities.
- Added local draft/edit/preview/review/approve/reject/version/import/export commands sharing the same Dart validator; no production approval or backend was added.
- Added native/browser regressions and a synthetic reviewed-lesson authoring test. Runtime installation/rollback remains the next slice; see [content package architecture](docs/content-packages.md).

## 2026-12-18 — Central bilingual UI and retained language changes

- Centralized English/Amharic UI messages, strict placeholders, plural forms, review metadata and generated-source checks; filled Family/loading/dialog/semantic gaps with draft translations.
- Added a shared route language scope and immutable temporary feedback messages so language changes retain games, assistance and exact saved evidence.
- Added catalog/route regressions and actual bilingual large-text captures. Native-speaker review remains pending; see [localization architecture](docs/bilingual-localization.md).

## 2026-12-18 — Teacher reference and printable Ethiopic sheets

- Added a gated curriculum browser with actual draft/review status, per-learner provisional visual-matching starting points and an honest empty reviewed-lesson list.
- Added offline original PDF copy sheets with embedded bundled fonts and draft/version labels, plus explicit browser/Android/iOS document-export ports with cancellation/error handling.
- Added actual bilingual PDF renders, text/font/bounds verification, narrow-layout regressions and browser download/no-progress checks. See [teacher architecture and limits](docs/phase-13-teacher-tools.md).

## 2026-12-18 — Family summary backup and retained observations

- Added gated age editing and a varied grown-up interaction, retaining learner progress and stable in-progress challenges.
- Added bounded/versioned summary copy/paste backup with transactional SQLite/IndexedDB restore, fresh learner generations, invalid-input rejection and rollback coverage. Restores reset unfinished activities; purchases and detailed sessions are excluded.
- Added actual seven-day/target evidence to reports and made the legacy matching milestone explicitly provisional. Teacher tools remain a separate Phase 13 slice; see [architecture and limits](docs/phase-13-family-tools.md).

## 2026-12-18 — Accessible UI refinement

- Added checked radio semantics and visible checkmarks to Play difficulty choices, preserving Material keyboard and pointer behavior.
- Excluded hidden retained tabs from focus and made Family/report/map status panels scroll safely at large text and in landscape.
- Added keyboard, semantics, contrast and narrow-layout regressions plus four actual bilingual captures. See [Phase 12 evidence](docs/phase-12-refinement.md).

## 2026-12-18 — Adventure quests and earned keepsakes

- Added optional daily quests, completion-derived stars/badges and deterministic original collectibles, with an original Treasure Island scene and four-world adventure map.
- Kept rewards atomic and replay-safe through existing completion receipts. Added expiring current-day aggregates, legacy summary migration, isolated learner views and storage-error recovery.
- Added native/browser regression coverage, full browser map/offline assertions and actual bilingual large-text captures. See [Phase 11 architecture](docs/adventure-quests.md); no release approval or Phase 12 work is implied.

## 2026-12-18 — Durable adaptive practice and daily recommendations

- Folded skill-specific progress into version-2 summaries atomically with committed answers on SQLite and IndexedDB, preserving legacy totals, receipt replay, deletion and detail retention.
- Connected daily Home/practice targets and optional hint offers; retained legacy due ordering without inventing history. Added review-gated prerequisite/confusion-pair configuration and comparison choices.
- Added cross-backend restart/expiry/recovery coverage and actual bilingual UI captures. Educational policy/threshold review remains gated; see [Phase 10 architecture](docs/adaptive-learning.md).

## 2026-12-18 — Phase 10 adaptive domain foundation

- Added immutable skill/version-specific evidence projections and injected-clock/random planning, retaining legacy aggregates and current game/report behavior.
- Kept three same-session matches provisional; added due cross-session rules, assistance-safe recovery, explicit prerequisite validation, new/review balancing and hint recommendations.
- Added portable native/browser regressions and documented provisional thresholds, durable integration boundaries and remaining Phase 09 deliverables. See [the handoff](docs/phase-10-handoff.md); neither phase is complete.

## 2026-12-18 — Phase 09 Reading Academy and Story Forest foundation

- Added a versioned offline reading catalog with stable content/art IDs, inherited draft provenance and strict text/art review gates; the original eight words and illustrations remain unchanged.
- Added word categories, text-size controls and guarded Story Forest navigation. The offline reader supports reviewed pages and rereading; the bundled story library remains empty pending educational review.
- Explicitly disabled word-control expansion/collapse animation under reduced motion, with immediate hit-testing regression coverage.
- Kept browsing out of learning evidence and preserved Word Builder's tile-sequencing reports, exact saves and learner lifecycle. Added review, navigation, narrow bilingual layout and real SQLite regressions plus actual font-loaded captures.
- Extended the browser smoke to verify online and origin-stopped offline Story Forest browsing preserves learning envelopes. See the [Phase 09 handoff](docs/phase-09-handoff.md) for exact validation and remaining acceptance gates.

## 2026-12-18 — Phase 08 Balloon visual foundation

- Added an immutable validated presentation of existing matching questions with stationary choice identities, without new scoring, sessions, persistence or UI.
- Added six portable foundation tests covering age defaults/overrides, fixed seed vectors, retry assistance, immutability and invalid inputs. Local focused validation passes 17 tests and analysis; all six hosted checks subsequently passed in merged PR #42. See [scope and next migration boundary](docs/balloon-visual-foundation.md).

## 2026-12-17 — Explicit learner-switch coordination foundation

- Added an ephemeral parent request/owner contract and one-use callback fences for exact pending retry, acknowledged retirement and truthful preference/cleanup results through the existing driver queue.
- Covered target deletion, expiry, cancellation, coverage, passive hydration, original launch binding, registration reentrancy and completed-intent cleanup without new persistence or automatic lifecycle writes.
- Validated 42 new in-memory SQLite cases, 93 existing lifecycle cases and 473 native tests, then the combined catalog base: 494 native/277 each browser tests, analysis/154-file formatting, offline lock and a normal release build. [Actual Family and game-owner integration remains separate](docs/learner-switch-coordination.md).
- Recorded the six accepted controls #37 and catalog #38 checks, including 3/3 iOS tests each.

## 2026-12-17 — Registry-backed game discovery

- Connected the existing Play menu and Read header to typed bilingual registry mappings, preserving the original hero, custom icons, Train/Practice card order, palette and responsive layout.
- Kept widget construction/navigation behind current-view, pending-save, retirement and catalog checks; captured the running activity's presentation so later mapping changes cannot relabel it.
- Validated 21 focused cases, 452 full native tests, 277 each browser tests, clean analysis/152-file formatting, both release builds and unchanged full Chrome/Edge offline flows, plus four real-font menu captures. Hosted acceptance and [learner-switch coordination](docs/game-framework-acceptance.md) remain.

## 2026-12-17 — Explicit game lifecycle controls

- Added acknowledged bilingual Pause/Resume, Restart and Leave behavior to all four existing games, preserving exact pending retries and requiring retirement before unfinished navigation.
- Corrected the bundled Ethiopic fallback for TextButton labels and retained Train board identity so accessible car/progress labels survive completion.
- Validated 431 native tests, both release builds and unchanged actual Chrome/Edge game/report/offline flows; 24 accurately staged font-loaded narrow captures cover English/Amharic at 200% text. Hosted acceptance remains; [discovery and learner-switch coordination remain separate](docs/game-lifecycle-controls.md).
- Recorded PR #36's six accepted checks: 401 native/263 each browser and 3/3 iOS tests, then merge `0076916`.

## 2026-12-17 — Phase 07 Train and Word Builder consumers

- Moved the two sequencing activities onto registry-created rounds and acknowledged receipts, preserving seven-car Train, indexed repeated tiles, artwork and the existing durable recorder.
- Blocked word navigation during pending final saves; cleared bounded views on expiry/deletion and kept visible copying distinct from reading/spelling.
- Combined validation passes 401 native/263 each browser tests, both full app/offline flows and release builds. A narrow fixture repair then passes 54 Node and both two-version browser checks with all other 191 inputs unchanged. Current platform CI remains; [exact boundaries](docs/sequencing-framework-integration.md).
- Corrected mobile storage documentation to existing SQLite schema 4/IndexedDB version 3 and completed evidence/pruning behavior.

## 2026-12-17 — Phase 07 explicit lifecycle API

- Added pause, interrupt, resume and abandon through the existing exact-retry driver and receipt-gated round checkpoint.
- Suspended rounds reject stale actions; resume preserves support and refreshes prompt identity; acknowledged abandon clears views without manufacturing completion.
- Validated 380 native/263 each browser tests, 63 focused cases, full analysis and 139-file formatting on the documented foundation base. Both source reviews passed. Shared controls and final combined/platform acceptance remain; see [the API boundary](docs/game-lifecycle-api.md).

## 2026-12-17 — Clear browser update guidance

- Added a compact bilingual waiting-update notice with instructions to finish the activity, close all Fidel tabs and reopen. It performs no forced activation, reload or storage operation.
- Validated 54 Node tests, real two-version Chrome/Edge fixtures with preserved synthetic data, both Flutter builds and both full app/offline flows. A test-only repair accounts for cancelled HTTP responses without changing timeouts/assertions. Added those fixtures to browser CI; exact final-head checks remain.
- Recorded accepted audio #32 and pure-framework #31 CI/merges. Reviewed recordings and remaining consumer/lifecycle work stay gated or partial; see [update behavior and limits](docs/browser-update-guidance.md).

## 2026-12-17 — Phase 07 matching consumers

- Moved Detective and My practice through registry-created rounds and committed receipt acknowledgements while keeping the existing durable writer, retries and premium game controls.
- Preserved deletion/expiry/stale-callback guards and due-first practice; Detective now uses shared age-specific defaults while retaining explicit choice overrides.
- Validated the original 299 native tests and nine new real-SQL cases, then reconciled audio/framework consumers: 362 native/248 each browser tests, analysis, 140-file formatting, both release builds and complete browser/offline flows pass. Independent source review passed; hosted acceptance remains. See [the integration boundary](docs/matching-framework-integration.md).

## 2026-12-17 — Phase 07 pure game framework

- Added an immutable game registry, shared age defaults, deterministic random generators and receipt-gated adapters for the four existing activities.
- Preserved the existing evidence driver, storage schemas, game screens, content and premium design; no new assessed activity or dependency was introduced.
- Validated 37 focused cases, 290 native tests and 186 each in actual Chrome/Edge, whole analysis, 123-file formatting and unchanged offline-enforced dependencies. Consumer migrations and hosted acceptance remain; see [the developer guide](docs/game-framework.md).

## 2026-12-17 — Phase 06 shared offline audio engineering

- Added an immutable exact-byte/version review manifest, canonical local asset resolution and a development bundle/header/hash gate. The compiled catalog remains empty; all existing 231 recording-plan paths are preserved.
- Replaced per-widget players with one lazy, owned service and transport. Added cancellation, stale-owner/generation guards, mute/volume, route/tab/learner/glyph/lifecycle stop and safe terminal failure/disposal.
- Preserved bilingual missing-recording controls and premium visuals; no recording, approval, microphone, remote audio or new dependency was added.
- Native 316 and Chrome/Edge 211 each pass, with real bundle I/O separated into native/actual-app integration and all byte contracts retained. Both release builds and actual four-game/report/offline browser flows pass; exact-head platform CI remains. See [the audio boundary](docs/offline-audio-service.md).
- Recorded Phase 04's accepted six-check CI and merge through PR #30. Reviewed media and device/audio certification remain separate.

## 2026-12-17 — Phase 04 game recording and skill reports

- Connected explicit Detective, Train, My practice and Word Builder rounds to durable outcomes; browsing remains exploration. Preserved original game engines, artwork, tactile controls and reduced motion.
- Added exact pending retries, acknowledgement before advancement/completion, immutable learner binding, current sibling labels, stale-control guards and expiry-aware caches/resume reconciliation.
- Added four honest activity cards while preserving earlier matching progress separately, without double-counting new practice or treating visible tile copying as spelling/comprehension.
- Full merged native suite passes 253 tests; final report regressions, analysis, 115-file format and 39 Node guards pass. Actual Chrome/Edge four-game/report/sibling/offline acceptance passes with inspected captures; all six exact-head checks passed and PR #30 merged. See [the integration record](docs/game-learning-evidence.md).
- Recorded accepted onboarding #26 and durable-adapter #29 CI/merges; Phase 03 is complete. Native-speaker/audio/device/release gates remain separate.

## 2026-12-17 — Phase 04 durable evidence adapters

- Added the shared durable evidence capability to existing SQLite/IndexedDB connections, with additive schema 4/database 3 migrations preserving profiles, preferences and matching aggregates.
- Added atomic outcome/receipt/lifecycle/summary commits, practice-only matching projection, exact replay, conflicts and learner deletion/re-add fences.
- Implemented owner-approved fixed 90-day detail expiry, restored-data pruning and summary retention until learner deletion; no new game collection is enabled by this storage-only slice.
- Validated 219 native tests, 149 each in actual Chrome/Edge, analysis, 106-file formatting and unchanged enforced offline dependencies. See [evidence and remaining integration](docs/durable-learning-evidence.md).

## 2026-12-17 — Phase 03 learning journey (in progress)

- Added Buna-led bilingual setup, grown-up settings, age-band and companion selection without requesting names/photos/accounts.
- Persisted active learner, language, per-learner companion, sound and reduced motion in the existing repositories. Transactional SQLite schema 3 and IndexedDB database version 2 migrations preserve original profiles and matching aggregates.
- Added honest Home matching recommendations and retained committed-state recovery. Learner changes reset their uncommitted game/reading state while within-learner tabs and responsive navigation remain stable; pushed practice keeps its original learner binding.
- Added migration, concurrency, controller, restart, failed-save, assistance, navigation, localization and large-text regressions, plus actual onboarding captures. Analysis, all 87-file formatting, 132 native tests, 61 per browser, 37 Node tests, both web builds and real Chrome/Edge onboarding/reload/offline checks pass. Independent source and screenshot review passed. Stacked PR/base acceptance remains pending; see [journey evidence](docs/learning-journey.md).

## 2026-12-17 — Phase 02 native foundation (in progress)

- Imported reviewed Android/iOS projects with approved `com.fidelkids.app` identifiers, matching Fidel launcher/launch-screen branding and the existing responsive orientation support.
- Added verified Gradle 8.3 launchers/distribution checksum, locked-wrapper bootstrap/config checks and native CI using committed projects, Java 17 and reviewed Mac tools. Imported the genuine Mac CocoaPods lock/integration and added checksum/line-ending guards. All six exact-head CI checks pass, including clean locked Mac integration and 2/2 native metadata tests.
- Added a reproducible 34-asset brand manifest and opaque RGB iOS icons, supplied the platform Cupertino font, and reconciled remaining Dart formatting debt while preserving learning/storage behavior.
- Documented development version `0.3.0+2`, unsigned native validation and the owner's approved OS-managed backup policy. Added explicit Android eligibility, inverse guards and a hosted iOS support-directory eligibility test. Current validation is in progress; production signing/release remains gated. See [native status](docs/native-configuration.md).

## 2026-12-17 — Phase 04 pure evidence foundation

- Added immutable versioned session/activity/attempt/skill/result/completion models using the shared curriculum references, a learner-bound lifecycle and explicit hint/incorrect-retry classification.
- Added pending same-ID transport retry and immutable replay/binding/sequence conformance. Committed synthetic outcomes derive completion without turning interruption or abandonment into success; raw selected-answer payloads are absent.
- Validated 23 focused/113 full native tests, 74 each in actual Chrome/Edge, full analysis, eight-file formatting and unchanged enforced lock. Source and cross-platform numeric/version reviews passed.
- Kept this slice unreferenced by production UI/repositories. Detailed storage, migrations, retention, game integration and reports remain; see [full Phase 04 boundaries](docs/learning-evidence-foundation.md).
- All six exact-head checks passed; the Android artifact-fetch failure passed a targeted unchanged-head retry. PR #28 merged. The owner subsequently approved 90-day detail retention and OS-managed backups, enabling the next adapter work.

## 2026-12-17 — Phase 05 curriculum reference foundation

- Added stable snapshot-qualified IDs for the unchanged 33 families, 231 glyphs and seven orders, with immutable references, provenance and review metadata.
- Added strict core membership, reciprocal mapping, duplicate/reference and review-evidence validation. Draft lessons/dependencies cannot enter approved selection; the inherited inventory remains draft with no approved lessons.
- Preserved all app/game/storage behavior, glyph progress keys, assets and dependencies. Structural/pronunciation rules, extended forms and teaching sequences require real reviews; see [remaining curriculum acceptance](docs/curriculum-foundation.md).
- Validated 90 native tests, 51 each in Chrome/Edge, full analysis, six-file formatting, unchanged enforced lock and 26 Node tests. Actual browser reproduction led to an exact string version tag for this new codec; prior malformed-version cases remain covered. Independent reviews and all six exact-head checks passed; PR #27 merged. Full Phase 05 remains partial.
- Reconciled merged browser evidence and separate native/onboarding PR gates without importing their unmerged changes.

## 2026-12-17 — Phase 01 browser foundation

- Added the actual Flutter web wrapper, matching Fidel brand icons, local renderer assets and `/fidel/` base-path build configuration.
- Introduced a shared learning repository and conditional factories. Native SQLite retains its filename/schema; the browser uses validated, transactional IndexedDB with conflict rejection, cascading deletion and visible retryable failures.
- Added shared storage contracts, browser corruption/concurrency/lifecycle tests, provider lifecycle tests, isolated Chrome/Edge smoke automation and browser CI.
- Added a loopback preview server and reviewed offline build finalization that isolates caches by scope/build without touching learning records.
- Preserved the premium UI, bundled fonts, existing activities and honest missing-pronunciation state. Browser profiles remain separate from native data and the earlier ignored preview.
- Fixed retrying a later-closed storage connection in practice, reports and Family, preserving the session's learner and avoiding question advancement after a failed save.
- Local validation passed: analysis, enforced lockfile, 70 native tests, 31 browser tests per Chrome/Edge, 26 Node tests, both release builds, actual CanvasKit navigation and origin-stopped offline refresh. Source cross-review and all six exact-head CI checks passed; PR #24 merged. See [the browser record](docs/browser-preview.md). Public deployment is not part of this change.

## 2026-12-17 — Phase 00 repository reconciliation

- Audited main `061a49fccc2854ea723567da1bc6d2bea0f864cd`, open PR #21, existing workflows, app source, tests and actual Flutter renders.
- Recorded the 53-test passing baseline, successful analysis, and 25-file formatting debt without altering app behavior or the premium redesign.
- Added an evidence-backed [implementation audit](docs/current-implementation-audit.md) and [status tracker](docs/implementation-status.md); reconciled historical font, illustration, workflow and test claims.
- Added dependency-free planning-document validation and regression tests for phase inventories, local links and completion/evidence consistency, with CI.
- Identified the ignored browser preview and permanent native configuration as the next foundation work. Public deployment, educational approval, commercial decisions and release remain separately gated.

- Completed coordinated learner switching (PR #40), preserving exact pending saves and safely resetting all four activity views.
- Stabilized browser worker registration URLs across Flutter build tokens to prevent duplicate same-build update notices; natural activation and local data remain preserved.
