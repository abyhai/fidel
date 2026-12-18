# Adventure quests and motivation

Phase 11 extends the existing Fidel Mountain, Magic Market, Story Forest,
companions, scenery and finite celebrations. Treasure Island is an original
vector keepsake scene and collection, not a shop or an unimplemented reading
curriculum. Existing three worlds, retained navigation, game sessions, learner
switching, fonts and offline storage remain intact.

## Rewards and quests

One **committed completed activity** earns one star. Stars count effort, including
assisted completion, not mastery, reading ability, speed or independent answers.
Browsing, hints, individual answers, partial/abandoned rounds and pending writes
earn no stars. Replaying an activity in a genuinely new completed session earns
another star. Retrying a finish receipt cannot award twice. There is no claim,
wallet, currency spend, payment, random prize, streak, leaderboard or penalty.

The source of truth is the existing cumulative `completedSessions` per activity,
updated atomically with the terminal receipt on both repositories. Stars are the
sum of those counts. Persistent badges and original deterministic collectibles
are projections of those durable totals, rather than a second award ledger:

| Completed activities | Original collectible |
| --- | --- |
| 1 | Highland leaf |
| 3 | Market sunshine |
| 5 | Forest book |
| 10 | Island sparkle |

Badges recognize the first completed activity, completion in all three activity
worlds, and ten completed activities. Family Train maps to Fidel Mountain;
Detective/My practice map to Magic Market; visible word tile copying maps to
Story Forest. The world/collection labels describe completed activities, not
knowledge or approved reading proficiency. Fixed `adventure.1` milestones cannot
be silently changed to revoke earned collectibles; future rule changes require
an explicit compatible migration.

Daily optional goals are one matching practice for ages 2–3, matching plus Train
for ages 4–5, and matching/Train/visible tile-copy word for ages 6–7. Each goal
requires one complete existing activity, preserving its current age defaults.
Completing the daily goal leaves a Play again action. All worlds remain open;
milestones reveal keepsakes without withholding practice. Missing a day resets
no lifetime award and produces no punitive message. UTC days are used consistently
with injected clocks; plans refresh on Home return, app resume and new commits.

## Persistence and recovery

Summary payload **3** additively accepts exact payloads 1 and 2, preserving all
existing activity and target counts. Historical real completions can contribute
to lifetime stars; migration creates no historical quest dates or completion
events. Session/detail wire formats and database/store schemas remain unchanged.
Unsupported/corrupt records fail visibly without clearing data. Older clients
reject payload 3 instead of overwriting its fields.

`AdventureDayProgress` retains only one day's counts by activity, alongside the
versioned summary. The existing `summary.record(reduction)` path applies the
finish exactly once in the same SQLite/IndexedDB transaction as its receipt,
activity totals and legacy projection. Duplicate/rejected/expired commands do not
award. Counts cannot exceed actual lifetime completions. The repositories clear
non-current daily counts during maintenance/open/restore and after applying a
late completion; old dated daily aggregates are not retained indefinitely. The
existing monotonic metadata clock and 90-day detailed-session expiry remain.
There is no growing quest log or new selected-answer payload.

Existing parent deletion cascades the whole summary. Re-adding the same learner
ID starts without old awards, and stale receipts remain fenced by incarnation.
Independent learner summaries and provider keys prevent sibling inheritance.
OS backups retain the already-approved device/account boundaries. No network
service or analytics is introduced.

## UI and accessibility

Home adds a truthful earned-star summary, map entry and a fourth original world
card. The map shows optional quests, real world counts, a 0–4 treasure trail,
collectible previews with exact completion requirements, earned badges and the
selected Buna/Tera/Anbessa companion. Existing `CelebrationFrame` reacts to
earned totals with finite motion; reduced motion shows a static celebration.
Original decorative high-fives remain separate and cannot earn progress.

Quest buttons launch existing acknowledged game flows. Actions capture and
recheck learner identity and storage availability. Old learner data is hidden
on a switch, including stale async views; stale quest callbacks cannot launch
for a different learner. Loading/error/retry states never substitute fake zero
progress. Refreshing or opening the map never reserves a session or writes an
award. All content works from local storage/offline assets.

English/Amharic controls wrap and scroll at 320px and 200% text. Original vector
scenery/icons and bundled Nunito/Noto Sans Ethiopic remain. Screen-reader labels
use text; purely decorative pictures/icons do not substitute for controls.
Human translation, physical-device and screen-reader review remain release QA.

## Validation and artifacts

The domain and actual SQLite/IndexedDB shared contract tests cover replay,
partial/assisted completion, deletion/re-add, new replay sessions, day rollover,
restart, detail expiry, malformed/future payloads and legacy migration. Widget
tests cover unchanged data on browsing, truthful awards, replay navigation,
sibling isolation/stale callbacks, failure/retry and narrow bilingual/reduced
motion. The actual browser walkthrough checks empty/earned/offline sibling maps
while retaining full evidence snapshot comparisons.

Real-font synthetic-fixture captures, reproduced with
`flutter test tool/capture_adventure_test.dart`:

- [English tablet quests](../design/previews/phase-11/quests-en-tablet.png)
- [Amharic phone quests at 200%](../design/previews/phase-11/quests-am-phone-2x.png)
- [Original four-world trail](../design/previews/phase-11/trail-en-tablet.png)
- [English collection](../design/previews/phase-11/collection-en-tablet.png)
- [Amharic collection at 200%](../design/previews/phase-11/collection-am-phone-2x.png)

Screenshots use test-only committed synthetic completions, never production
learner history. See [the handoff](phase-11-handoff.md) for exact results and
remaining QA gates. Stop at Phase 11; Phase 12 is not included.
