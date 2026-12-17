# Development workflow

[AGENTS.md](../AGENTS.md), the [remaining roadmap](remaining-development-roadmap.md), and the relevant phase prompt define the current workflow. Continue the existing app on a dedicated branch per phase; implement incrementally, test, document, obtain independent review where required, and open a PR. Merge only with owner authorization and satisfied checks/protections. The owner has authorized the current implementation effort and merges; approval gates for reserved product/release decisions still apply.

Preserve the existing prototype as reference and retain the delivered Flutter redesign, native data and working functionality. Run applicable analysis, tests, formatting and platform checks. No public deployment, child-data transmission, educational approval claim, production billing or store release follows from a code merge.

The earlier statements that Flutter was unavailable, tests had not run, and an educational feature freeze remained in force described historical foundation work. They are superseded by the current playbook and the dated [Phase 00 audit](current-implementation-audit.md), which records the fresh 53-test baseline, actual-render inspection and remaining gates without declaring the product release-ready.
