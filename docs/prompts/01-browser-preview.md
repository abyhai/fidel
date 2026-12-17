# Phase 01 — Actual Flutter browser preview

Read ../../AGENTS.md and ../remaining-development-roadmap.md. Inspect latest implementation and skip already completed requirements with evidence. Split large scope into reviewable PRs.

## Implementation requirements
Generate reviewed web wrappers; abstract concrete SQLite provider behind repository contracts; preserve native adapter; implement durable browser storage via validated IndexedDB or SQLite Web, conditional imports, refresh and failure handling. Test Home/Learn/Play/Read/Family, fonts, audio, responsive layout. Add web CI and GitHub Pages base path configuration; obtain approval before public deployment.

## Acceptance criteria
flutter build web succeeds; Chrome/Edge smoke and storage contract tests pass; refresh preserves data; native regressions pass; verify live URL before claiming deployment; no real child data in demo.

## Deliverables
Implementation, automated regression coverage, applicable platform validation, updated implementation status and architecture documentation, PR with exact SHA, actual results and blockers. Stop at phase boundary; obtain approval for decisions reserved in AGENTS.md.
