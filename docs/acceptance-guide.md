# v0.1.18 acceptance baseline

Feature freeze; Flutter unchanged. Migration copies input, retains latest 1,000 advanced/quest events and 90 dated plans, then validates. Original backup remains untouched. Startup invalid data pauses saves and preserves the original storage value; adult restore/reset is the recovery path. Do not use the temporary empty profile as a recovery backup. Migration is lossy for old event details; no aggregate reconstruction.

| Gate | Evidence | Decision |
|---|---|---|
| Automated regression | prototype-test-results.txt | 24 scripts passed (simulated DOM) |
| Backup lifecycle | baseline-smoke.cjs | Partial: migration, invalid startup, reset; actual file import and quota recovery pending |
| Educational review | educator-review.csv | Pending qualified reviewer; structural rules and hints require separate review |
| Audio | audio-audit.csv | Pending recordings and human listening; probe only checks codec and duration |
| Bilingual | translation-audit.csv | Pending native review; literal headings/buttons only, dynamic text not exhaustive |
| Browser | browser-results.txt | Pending successful run |
| Physical devices | Manual matrix below | Pending |
| Privacy | Existing arithmetic gate | Open high-severity blocker; not authentication |
| Product owner | Signature/date below | Pending |

Run `npm test`, `python scripts/acceptance-audit.py`, and optionally install Playwright and Chromium then `node scripts/browser-acceptance.cjs`. Browser harness checks five viewport sizes, overflow and runtime errors; it is not physical device or screen-reader testing.

Manual matrix: iPhone Safari, Android Chrome, iPad Safari, Android tablet Chrome, desktop Chrome/Edge; portrait and landscape where applicable. Record device/OS/browser, build version, scenario, expected/actual, pass/fail, evidence and defect ID. Test onboarding, profile isolation, games, reading, keyboard/focus, 200% zoom, reduced motion, screen reader, export/import, corrupted backup, deletion and offline audio. Use synthetic child records only.

Owner decision: pending / approve / reject. Name: ____ Date: ____ Evidence references: ____ Exceptions: ____. No Flutter authorization implied.