# Fidel Kids — development agent instructions

Continue the existing application in abyhai/fidel; never start over. Read [the roadmap](docs/remaining-development-roadmap.md), relevant phase prompt, README, docs/premium-redesign.md, docs/release-readiness.md, docs/privacy-data-inventory.md, design/previews, mobile/lib, mobile/test, pubspec and CI. Inspect current main and local changes first.

## Product requirements
Premium original Ethiopian Amharic Fidel and reading app for ages 2–7, Android/iOS phones/tablets, browser development preview, English/Amharic, offline-first, multiple local learners, games, pronunciation, structural discrimination, reading, adaptive review, parent/teacher tools. One-time lifetime access, no ads or subscriptions; final paid-download vs free-sample unlock and price require owner approval.
Age defaults: 2–3 picture-led, two choices, short sessions; 4–5 three choices, sequencing and first words; 6–7 more challenging discrimination, spelling and comprehension. Adapt to evidence.
Preserve current sky-blue/violet/sunshine/mint/peach/pink/lilac/navy design, Nunito and Noto Sans Ethiopic, Buna/Tera/Anbessa, original scenery, tactile cards, finite reduced-motion-aware animation, responsive layouts and accessible controls.

## Engineering and educational integrity
Feature-first Flutter, Riverpod, testable domain services and repository interfaces; separate UI, games, curriculum, sessions, mastery, persistence, audio, localization, entitlements and content tooling. Preserve native SQLite and existing data. Avoid breaking architecture or new frameworks without approval. Version curriculum and review status; never invent approved pronunciation, structural rules, exceptions or stroke orders. Distinguish skills, browsing, assisted answers and independent evidence. No fabricated history, progress or test results.
Minimize child data; no ads, tracking, public chat, social features or unapproved analytics/transmission. Grown-up interactions for sensitive settings, purchases, export/deletion are not authentication. No unapproved backend, commercial assets, pricing, production billing or store submission.

## Workflow
Inspect latest branch, open PRs and baseline tests; plan risks; dedicated feature branch; small changes; tests; formatting, analysis, unit/widget/integration tests and applicable native/web builds; update docs/status/changelog; actual screenshots for UI; PR with exact SHA, files, decisions, results, limitations and next step. Never overwrite user work, force push, bypass protection, disable tests or weaken assertions to pass. Independent review where required; merge only when authorized and checks/protections satisfied. Stop after assigned phase unless instructed otherwise.
Done means acceptance criteria, regression tests, relevant platform evidence, accessibility/localization, offline/error handling and documentation. A merged PR or prototype is not release readiness.
