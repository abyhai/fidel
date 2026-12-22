# Release readiness gates

Status: development foundation, NOT approved for commercial distribution.

The [candidate gate record](release-gate-record.md) tracks required decisions
and evidence with a validator that rejects incomplete final packages. All
eleven gates currently remain blocked.

[Native toolchain preparation](release-toolchain.md) records the current store
SDK requirements, unsigned review-artifact builds and the owner release package.
These changes do not satisfy signing, device, content, commerce or legal gates.

[Private mobile store beta runbook](mobile-store-beta.md) defines signed
internal-test preparation, physical-device cases and owner-controlled signing.
It is not a completed store submission or release approval.

Required evidence before release:
- Feature parity: remaining approved games, complete reading curriculum, teacher tools, age-specific experience and premium artwork.
- Educational review: core and extended Fidel, structural hints, translations and native pronunciation recordings; record reviewer and version.
- Privacy: inventory actual data flows and dependencies, review child-directed platform policies, parental controls, deletion and retention, publish accurate privacy disclosures. No ads or tracking planned; verify actual binaries.
- Accessibility: screen readers, text scaling, contrast, touch targets, reduced motion and Ethiopic font rendering on physical phones and tablets.
- Reliability: offline cold start, database migration and recovery, profile isolation, interrupted audio and purchase flows, low-memory and lifecycle tests.
- Commerce: explicit owner approval of pricing and model; sandbox purchases, verification, restore, refunds and secure offline entitlement.
- Native release: permanent reviewed platform wrappers, lockfile, signing, identifiers, release builds, store assets, internal testing and owner approval.
- CI: required checks on exact release commit; no skipped tests or bypassed branch protection.

Record each gate with evidence, date and reviewer. Unknown or untested means not passed. A merged PR is not a release approval.
