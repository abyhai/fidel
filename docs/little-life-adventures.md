# Little Life Adventures — play expansion and next requirements

## Repository review

Reviewed merged main `b58d564174f3b05ee8813934f0501def9d2530be` (PR #65).
The existing app has a browser target, native projects, bilingual catalog,
local profiles, game lifecycle/evidence engine, four assessed games (Detective,
Personalized Practice, Family Train, Word Builder), reading/Story Forest,
adaptive review, parent/teacher tools and a responsive adventure map. Existing
Adventure stars are derived from durable completed Fidel sessions. They are not
mastery points. Balloon Pop has a visual-plan foundation, not a deployed game.
Production pronunciation, reviewed linguistic rules/story passages, trusted
billing, device/family beta and store approval remain separate release gates.

The main push check recorded Flutter, browser, Android native integration and
planning success; native build validation failed in its iOS simulator test
step (run 50432454078). That failure predates this change. Revalidate the exact
new PR head; do not treat earlier successful checks as new acceptance.

## First playable slice

Originally accessed through **Play → Little Life Adventures**, the worlds now also have direct Home and Play shortcuts. Each contains
three interactive missions with a friendly mascot, three prompts, gentle retry,
picture clues, bilingual choice labels, a progress indicator and a finite
reduced-motion-aware celebration. The kitchen has original, offline ingredient
illustrations, a growing ingredient bowl, and a completed meal idea. The robot
moves across a small board following directions. No real cooking, web links,
external device controls, advertisements, purchases or timers are involved.

| Level | Buna's Magic Kitchen | Tera's Kindness Garden | Anbessa's Tech Lab |
| --- | --- | --- | --- |
| 1 | Banana porridge (breakfast) | Greetings, please, thank you | Screen, keyboard, speaker |
| 2 | Injera, lentils, carrots (lunch) | Sharing, waiting, listening | Robot commands (up, right, right) |
| 3 | Rice, beans, vegetables (dinner) | Helping, apologizing, listening | Ask a grown-up, close unfamiliar content, seek help |

Age defaults use the existing `AgeBand`: 2–3 years receive 2 options and a
picture/word model for every task; 4–5 receive 3 options and an optional picture
hint; 6–7 receive 4 options and the same optional support. A grown-up can read
prompts aloud. All choices show English and Amharic; UI follows saved language.
The current tasks are informal introductory play, not new assessed curriculum,
actual computing certification, native-speaker-reviewed lessons or recipes
approved for a particular child's allergies/needs. All new translations remain
`draft`; no recorded audio is added. Parent meal ideas require adult preparation.

## Kitchen academy expansion

Reviewed main `b662d9ff49b1fa2b80507044a695faad331a261d` (merged PR #67).
The previous three kitchen dishes and six kindness/technology missions,
learner-bound reward transaction and reviewed release gates remain. The kitchen
now has a dedicated world selector and three dishes in each meal collection.

| Level | Meal | Existing dish | Two added dishes |
| --- | --- | --- | --- |
| 1 | Breakfast | Banana porridge | Fruit and yogurt bowl; avocado toast |
| 2 | Lunch | Injera with lentils and carrots | Pasta with tomato and peas; injera, chickpeas and greens |
| 3 | Dinner | Rice and bean bowl | Potato, carrot and pea plate; lentil, rice and tomato bowl |

- Ages 2–3: three picture-led ingredient matches with two choices and a model.
- Ages 4–5: five staged prompts with three choices; wash hands, add the three
  virtual ingredients, and serve. Optional hints remain.
- Ages 6–7: six prompts with four choices, including a visual addition
  challenge with small ingredient-piece counts (2–5 total). These are pretend
  counting tasks, not recipe measurements or assessed math.
- The growing plate uses original local ingredient illustrations. All 9 dishes
  have bilingual names, result text and adult meal ideas revealed only after
  completion and the existing grown-up interaction. The interaction is not
  authentication. Parents handle heat, knives, allergies and child-appropriate
  texture; no child is directed to cook or use real tools. Content remains
  draft pending Amharic and human recipe/age review.
- Chef milestones at 3, 6 and 9 unique completed recipes derive only from saved
  flags. No extra currency, rewards for repeat play, timed pressure or penalties.
  Level thresholds remain 3 and 6 combined Fidel and life-play stars.
- All existing mission IDs stay stable. Nested life-play payload version 1 still
  accepts exactly the original nine IDs; version 2 accepts the fifteen stable
  IDs. Old-only flags serialize as version 1. Nonempty summaries retain outer
  version 4 and use existing transactions and backup formats. A previous app
  cannot read new version 2 flags; do not downgrade after earning a new recipe.
  No new persistence store, dependency, attempt history or assessed evidence.

Test scope: all fifteen missions at each age, bilingual catalog, recipe count
and ordering, valid/invalid v1/v2 flags, unlock thresholds/replay, SQLite and
IndexedDB reopen/backup restore, gated recipe UI, and large-text narrow layout.
Exact-head CI, screenshots/device and family playtest remain acceptance gates.

## Kindness Garden expansion

Reviewed main `8c4b1e2fb2568c664c40f664b6cf739c4e8a1eeb` (merged PR #68).
Tera now has nine missions, including the original greetings, sharing and empathy
missions. Six new illustrated, bilingual mini-scenarios are:

| Tier | New activities | Learning objective |
| --- | --- | --- |
| 1 | Feelings flowers; Tidy-up picnic | Naming stated feelings, calming down, putting toys/books away and routines |
| 2 | One swing, two friends; My space, your space | Fair turns, permission, respecting no, trusted adult help |
| 3 | Room for a new friend; Make it right | Invitation without pressure, friendship boundaries, apologizing, repairing and listening |

The new stories have 2/3/4 prompts for ages 2–3/4–5/6–7, respectively.
Toddlers receive a picture model and two choices; older children get guided
options and contextual dilemmas. More than one appropriate response is accepted
when authored. Choosing a different helpful response in the swing and inclusion
scenarios changes the next prompt and explains the outcome. No points are lost
for retrying, and feelings are not judged as good or bad. Children may decline
a hug, say no to peer pressure, decline to lend a special possession, and seek
trusted adult help. Choices are pretend practice, not a social-skills assessment.
Original offline garden artwork, nine flowers and 3/6/9 distinct completion
milestones use the existing acknowledged reward flags.

Nested reward version 3 adds exactly six new stable IDs, for a maximum of 21.
Version 1 still allows only the original nine IDs; version 2 still allows
only the original plus six kitchen IDs. Old-only sets serialize to v1 or v2.
The outer summary version, database and backup formats stay unchanged. An
app reading only v1/v2 cannot read a new v3 set; avoid downgrading after earning
a new garden flag. Responses, branch, hints and emotion choices remain route-local
and are never persisted or sent. Draft English/Amharic content requires native-
speaker, educator, developmental and family review. This is not a counseling,
diagnostic, parenting or assessment tool. No recorded narration is introduced.

Tests cover all ages, bilingual branch consequences, safe alternative routes,
v1/v2/v3 validation, backup/reopen, isolation, replay, real widget branch flow,
large text, and bundled-font captures. Exact-head CI and device/human review
remain acceptance gates.

## Technology Lab and mobile-first discovery

Reviewed merged main `de955dcbc6baa6872062a42776bbbf48a4f936ec` (PR #69).
Home shows three large mascot-led shortcuts for Kitchen, Kindness and Tech Lab
before the existing activities. Play shows them first on phones and after the
assessed-game grid on wider screens to keep existing game discovery accessible. Each opens its world in a single tap;
the next tap selects an unlocked mission. Compact world selectors, short
bilingual labels, generous tap targets, responsive stacked cards at large text,
and a compact saved-star header reduce unnecessary scrolling. Existing Fidel
learning, companion artwork, daily recommendation and adventure paths remain.
The existing Play lifecycle guard, learner binding and save acknowledgement
continue to govern entry and rewards.

| Tier | New activities | Skills |
| --- | --- | --- |
| 1 | Build a computer; What does it do? | Tap to assemble components; identify input, output, storage and processing |
| 2 | Pattern factory; Robot delivery | Recognize repeating shapes; arrange and run bounded directional programs |
| 3 | Fix the robot code; Smart screen choices | Edit and debug an intentionally incorrect program; ask permission, protect information, take breaks |

Nine total technology missions; new choice activities have 2/3/4 steps for
ages 2–3/4–5/6–7. Programs are 2/3/4 commands, with a 3x3 or 4x4 board, obstacles
in older bands, a toddler visual command model, and undo, clear and run controls.
Any successful bounded route is accepted; a blocked, outside or incomplete
route invites editing, never awards a star. The simulated robot never controls
devices, accesses the network or requests child data. Computer assembly is
tap-based, not drag-only. Animated rewards retain the existing reduced-motion
policy. Technology badge titles derive from 3/6/9 unique saved projects.

Nested reward version 4 adds six stable IDs, maximum 27. Frozen v1/v2/v3 sets
remain readable and serialize to their earliest compatible version. Outer
summary v4, storage schemas and backup formats are unchanged; older readers
cannot restore newly earned nested v4 flags. Route commands and attempted
answers remain ephemeral; no additional data or assessed evidence.
New bilingual content is draft pending native-speaker and educator review,
and has no approved narration. The next ordered milestone is remaining
expandable language/math/science/culture play packs, after acceptance.

Test scope: all 27 missions across all ages, v1–v4 validation, backup/reopen/
isolation, direct Home destinations, narrow large-text shortcuts, robot editing
and acknowledged reward replay, and actual bundled-font phone/tablet UI captures.
Physical devices and supervised family usability remain separate acceptance.

## Buna’s Word Safari — language expansion

Reviewed merged main `e023d28d2c29d7cfc7a0ffb32287331526a86c44`
([PR #70](https://github.com/abyhai/fidel/pull/70)); all five exact-head
workflows passed, including [native validation](https://github.com/abyhai/fidel/actions/runs/50550119067).
Word Safari is the first remaining-play-world slice. Home and Play offer
four direct world shortcuts (two columns on ordinary phones, four on
wide screens, stacked at large text); no new navigation tier.

| Tier | Word collection | Vocabulary / challenge |
| --- | --- | --- |
| 1 | Around the home; School bag | Cup, bed, door, chair, book, pencil, bag, ruler |
| 2 | Market basket; Outside explorers | Banana, carrot, tomato, bread, sun, cloud, rain, tree |
| 3 | Move and do; Finish the sentence | Run, read, sleep, drink; four simple everyday sentence blanks |

- Ages 2–3: two picture-led matches with a bilingual model; ages 4–5:
  three Amharic-word-to-picture prompts with optional picture hints; ages
  6–7: four picture-to-Amharic-word prompts, or sentence blanks in the
  final collection. The English UI also shows the English sentence clue
  without the missing answer. Correct choices reveal bilingual review;
  final collection cards show all encountered words. No invented audio.
- Word stickers and 2/4/6 collection milestones reflect acknowledged
  completions only. No mastery claim, raw answer history or data transmission.
  The content and Amharic wording are draft, pending native-speaker/educator
  review. The existing recorded-audio approval gate is unchanged.
- Nested reward v5 adds six IDs (33 total); v1–v4 remain frozen and
  old-only sets serialize to the earliest compatible version. The existing
  outer learner summary v4, backup envelope and database schemas are unchanged.
  Older binaries cannot read new v5 flags; do not downgrade after earning
  one. The same learner-binding, offline and atomic uniqueness guarantees apply.
- Regression scope includes all 33 missions at all ages, older-version
  rejection, native/browser archive restore, replay, narrow 200% text,
  both languages, sentence answer concealment and rendered capture tests.
  Actual hosted results, supervised family, device and human acceptance remain.

### Rewards and boundaries

One unique mission completion earns one durable, learner-specific play star
(maximum thirty-three across kitchen, kindness, technology and language packs). The repository acknowledges the save
before the UI celebrates or increments the balance. A failed save is visible
and retryable; retries and replay cannot grant duplicates. Levels 2 and 3
open at combined saved Fidel adventure and play totals of 3 and 6. Previously
completed missions remain replayable. All introductory missions are accessible
without stars. No punishment, streak loss, pay-to-unlock or random loot.

The existing learner summary gains a separate bounded versioned `lifePlay`
completion set; native SQLite and browser IndexedDB use their existing atomic
summary transactions. Active profile, age and learner-incarnation checks
prevent stale callbacks following a switch, deletion/re-add or restore.
Existing summary versions 1–3 remain readable without invented completions.
Nonempty life-play summaries use version 4; older app versions cannot read
that payload (do not downgrade a database that contains it). The outer backup
format and database schemas stay unchanged. Existing backup/restore and learner
deletion include the new flag set. No raw answers, timestamps, new dependency,
new database, assessed mastery or external transmission. Visit-local stars from
the initial release cannot be recovered because they were never persisted.

Future slices must keep IDs stable and advance the ledger version before adding a new pack; do not rename saved IDs.

## Follow-on work, in ordered reviewable PRs

| Track | Ages 2–3 (picture play) | Ages 4–5 (guided play) | Ages 6–7 (problem solving) |
| --- | --- | --- | --- |
| Kitchen & market | Match fruit, water, bread; fill a plate | Choose ingredients, sort food and order cooking steps | Plan breakfast/lunch/dinner, count and compare quantities, shop from a list and follow a recipe |
| Manners and life skills | Hello, please, thanks; recognize happy/sad | Take turns, tidy up, wash hands, choose kind words | Resolve disagreements, include friends, practice apologies, routines and choices with explanations |
| Technology & STEM | Match screen, mouse, keyboard; move a toy robot | Build a computer from pieces, input/output, directions and shape patterns | Debug routes, block sequencing, loops, simple conditions, safe information choices and pattern reasoning |
| Language & reading | Picture-to-word match and approved sound taps | Vocabulary families, bilingual picture stories, letter trains | Word building, directions, comprehension, contextual conversation and reviewed structural clues |
| Math & science | Colors, shapes, sizes, counts 1–5 | Match quantities, sort/classify, patterns, compare | Addition/subtraction, measurements, puzzles, cause and effect, simple plant/weather exploration |
| Creativity & culture | Decorate a basket, choose colors, match animals | Garden planting, Ethiopian market, clothing and music rhythm play | Design a market stall, build a bridge, solve themed quests and create a picture story |

1. **Durable reward foundation (merged PR #67; device acceptance pending):** add a separate versioned non-assessed
   completion ledger (only learner-scoped stable mission ID/content version,
   completed flag, capped summary; no raw selections or personal text). Extend
   SQLite and IndexedDB together, validate migration, atomic uniqueness,
   backup/restore, deletion, learner switching, offline recovery, and report
   distinctions. Derive unlocks from persisted completion IDs, never fake
   `LearningAttempt` glyph evidence. Keep old data and current stars intact.
2. **Kitchen expansion (implemented; exact-head CI and human acceptance pending):** reusable illustrated ingredient assembly and sequencing
   engine, actual dish illustrations, breakfast/lunch/dinner collections with
   parent-only recipe details, adult supervision and allergy review. No nutrition
   prescriptions or unsafe cookware tasks. Add reviewed bilingual vocabulary.
3. **Kindness & daily-living (implemented; exact-head and human acceptance pending):** original illustrated branching mini-scenes with
   meaningful consequences, support multiple appropriate choices when applicable,
   avoid shaming or forced sharing, introduce emotion vocabulary and explain why.
4. **Technology makers (implemented; exact-head CI and human acceptance pending):** interactive drag/tap assembly of computer parts with
   accessible alternatives, logical input/output and offline robot programs with
   ordered commands, obstacles, reset/debug, age-appropriate digital citizenship.
   No actual network, account creation, device settings or data entry for kids.
5. **Remaining play worlds (Word Safari implemented; other slices pending):** expandable authored mission packs; integrate reviewed
   language/phonics, Memory Adventure, Balloon Pop, Magic Tracing (approved stroke
   references), Build a Fidel, counting, science, cultural mini-adventures and
   creative play. Preserve core Fidel literacy identity rather than replacing it.
6. **Age-specific enrichment:** differ in prompt complexity, duration and support
   as well as option count. No age-based hard paywall; parents can choose a
   suitable difficulty. Add accessible touch/keyboard instructions, optional
   approved recordings, and non-reading picture/gesture alternatives.
7. **Collectibles and milestones:** award deterministic collectibles for distinct
   world milestones, optional daily quests and replay; not a public leaderboard
   or gambling mechanic. Show child progress in world map; parent summary
   distinguishes life play participation from assessed Fidel mastery. No reward
   pressure, monetized progress, streak penalties or fabricated achievements.
8. **QA/acceptance:** content and translation review, child-safe usability,
   accessibility in both languages at 320px/200% and tablet, physical devices,
   browser/native offline and restart/backup/delete/switch isolation, no egress,
   reduced motion, no new required permissions, supervised family playtest.
   All required CI and branch protections must pass before merging each slice.
