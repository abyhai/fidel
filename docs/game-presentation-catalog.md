# Game presentation catalog

The Phase 07 presentation catalog adds a complete, ordered mapping from existing `GameRegistry` definitions to bilingual display copy, custom Fidel icons, palette colors and typed placement. It preserves the Detective hero, Train and Practice adventure cards, and Word Builder in Read. It adds no educational content, assessed skill, media, dependency or persisted field.

`GamePresentationCatalog` rejects duplicate, missing and unknown definitions, mismatched placement/destination types, and a Play surface without exactly one featured game. Its collections are immutable. `gamePresentationCatalogProvider` follows the existing registry override so tests and future local variants can supply a matching catalog.

`GameAdventureGrid` renders the existing card design and delegates its selected entry to its owner. It never navigates, starts a session, opens storage or invokes a destination factory. The owner must check current view identity, pending saves and acknowledged retirement before constructing or opening a destination. Disabled callbacks expose disabled button semantics. New presentations of an existing assessed task can register a definition and mapping; a new assessed task still needs deliberate activity, evidence and persistence contracts.

## Foundation validation

The source checkpoint `dd49d6c` adds five files and leaves all existing application files untouched. [Archived validation](evidence/phase-07-discovery/foundation/validation.json) records raw source hashes, pinned dependencies, SDK, commands and results: 14 focused native tests, 14 actual Chrome tests, 14 actual Edge tests, clean analysis, 147 files formatted without changes, and offline lockfile enforcement.

The initial 13-pass/1-failure run is retained. A new semantics test disposed its handle too late for Flutter's verification; moving disposal into `finally` preserved every assertion and fixed the fixture. At that foundation checkpoint the catalog was unused, with no full application build or navigation acceptance claim. The follow-up below supplies a separate integration boundary. Phase 07 remains partial.

## Live consumer integration

The follow-up integrates the catalog into the existing Play menu and Read header. Detective keeps its original hero artwork, choice controls and explicit Start. Its engine definition ID now comes from the catalog; the displayed activity metadata is captured alongside the candidate and released with the round, so later catalog replacement cannot relabel a running activity. An old Start callback also rejects a replaced catalog.

The adventure grid replaces the two manually composed cards with the same titles, order, custom icons, colors and responsive dimensions. The screen remains responsible for opening a destination. It checks the original mounted/current/visible view, driver and round revisions, pending saves, retirement and catalog identity before constructing a widget, then checks the fresh acknowledged view again before navigation. The factory is trusted local widget construction, not a persistence or authorization boundary. A covered, stale, replaced or pending view cannot construct or navigate to another game.

Word Builder remains in the existing Read surface. Only its header title, subtitle and icon come from its mapping; no Word route or browsing reservation is introduced. A new presentation of an existing assessed task can register a definition and mapping without editing those screens. A genuinely new assessed task still requires an explicit activity/skill and compatible persistence contracts.

Seven additional real-file SQLite widget tests pass alongside the original 14 catalog/grid cases. They check default introductions without sessions, an injected matching presentation, delegated factory timing, covered/stale/pending callbacks, catalog replacement, the selected featured definition, stable running metadata and English/Amharic Read headers. Both catalog/grid groups are also added to the existing browser suite while retaining every earlier group.

The live integration checkpoint `6462ee0` passes all 452 native tests, 277 tests in each actual Chrome/Edge browser suite, clean analysis, 152-file nonwriting formatting and unchanged offline-enforced dependencies. Both 41-asset release builds and unchanged full Chrome/Edge four-game/report/persistence/offline flows pass, including true process exit and owned-profile cleanup. Four real-font English/Amharic captures verify 320px/200% stacked cards and the original wide hero/two-column layout. The [integration evidence](evidence/phase-07-discovery/integration/validation-results.json) records exact source/dependency/capture hashes and commands separately from the earlier foundation. Hosted acceptance remains required. Explicit Family learner-switch coordination remains a separate Phase 07 requirement.
