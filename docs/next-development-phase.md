# Next phase: repository integration and production foundation

Baseline: v0.1.18, commit 77a69b9. Remote: https://github.com/abyhai/fidel.git.

## Entry gates
- Connect GitHub with write access; inspect existing branches and history before publishing. Never force-push.
- Publish release/prototype-v0.1.18 and verify remote commit and CI; open a pull request if main already exists.
- Keep educational feature freeze; record outstanding curriculum, audio, privacy and device validation as release blockers.

## Phase 2 continuation (Flutter foundation)
The latest request authorizes continuation to the next development phase; begin with technical foundation planning, not production release. Existing mobile source is uncompiled. Flutter SDK is absent in the current runtime.

1. Install/verify Flutter SDK and platform toolchains in a supported environment; inspect existing mobile source and bootstrap.
2. Generate missing Android/iOS platform wrappers without overwriting existing source; pin dependencies and commit lockfile.
3. Verify formatting, analysis, unit/widget tests and Android debug build; iOS build requires macOS/Xcode.
4. Validate design tokens, Ethiopic font licensing/bundling, localization and responsive component gallery.
5. Define typed curriculum and profile repositories, transactional migrations and test fixtures before implementing learning flows.
6. Run real-browser prototype acceptance separately; educator/audio review and family pilot remain open.

## Exit criteria
Remote baseline verified; CI evidence recorded; Flutter foundation builds and tests pass on supported runners; no educational features added; no production deployment or claim of educational approval.