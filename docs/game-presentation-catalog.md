# Game presentation catalog

The Phase 07 presentation foundation adds a complete, ordered mapping from existing `GameRegistry` definitions to bilingual display copy, custom Fidel icons, palette colors and typed placement. It preserves the Detective hero, Train and Practice adventure cards, and Word Builder in Read. It adds no educational content, assessed skill, media, dependency or persisted field.

`GamePresentationCatalog` rejects duplicate, missing and unknown definitions, mismatched placement/destination types, and a Play surface without exactly one featured game. Its collections are immutable. `gamePresentationCatalogProvider` follows the existing registry override so tests and future local variants can supply a matching catalog.

`GameAdventureGrid` renders the existing card design and delegates its selected entry to its owner. It never navigates, starts a session, opens storage or invokes a destination factory. The owner must check current view identity, pending saves and acknowledged retirement before constructing or opening a destination. Disabled callbacks expose disabled button semantics. New presentations of an existing assessed task can register a definition and mapping; a new assessed task still needs deliberate activity, evidence and persistence contracts.

## Foundation validation

The source checkpoint `dd49d6c` adds five files and leaves all existing application files untouched. [Archived validation](evidence/phase-07-discovery/foundation/validation.json) records raw source hashes, pinned dependencies, SDK, commands and results: 14 focused native tests, 14 actual Chrome tests, 14 actual Edge tests, clean analysis, 147 files formatted without changes, and offline lockfile enforcement.

The initial 13-pass/1-failure run is retained. A new semantics test disposed its handle too late for Flutter's verification; moving disposal into `finally` preserved every assertion and fixed the fixture. This unused foundation has no full application build or navigation acceptance claim. Live screen integration, guarded destination construction and combined regressions follow the lifecycle controls checkpoint. Phase 07 remains partial.
