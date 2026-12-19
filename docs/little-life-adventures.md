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

In **Play → Little Life Adventures**, select one of three worlds. Each contains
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

### Rewards and boundaries

One unique mission completion earns one visit-local play star (maximum nine).
Retry, hints and replay do not remove stars or give an additional star for the
same mission. No punishment, streak loss, pay-to-unlock or random loot. Levels
2 and 3 open when saved Fidel adventure stars plus the current visit's play stars
reach 3 and 6. All level 1 missions are accessible without prior stars; previous
missions remain replayable. On leaving the route, new play stars reset; existing
Fidel stars are read from the real active learner's repository and stay saved.
The UI explicitly distinguishes the two balances. The initial implementation
uses no new learner persistence, no mastery writes, no schema or dependency
changes; a changed learner or restored archive retires the visit. An unavailable
saved-star read still allows level 1 and visit-local progression.

This is an intentionally small starting PR, not the finished life-skills program.
The next persistence slice must make life-play stars durable before production
release, with no false Fidel evidence and no loss or duplication on restart.

## Follow-on work, in ordered reviewable PRs

| Track | Ages 2–3 (picture play) | Ages 4–5 (guided play) | Ages 6–7 (problem solving) |
| --- | --- | --- | --- |
| Kitchen & market | Match fruit, water, bread; fill a plate | Choose ingredients, sort food and order cooking steps | Plan breakfast/lunch/dinner, count and compare quantities, shop from a list and follow a recipe |
| Manners and life skills | Hello, please, thanks; recognize happy/sad | Take turns, tidy up, wash hands, choose kind words | Resolve disagreements, include friends, practice apologies, routines and choices with explanations |
| Technology & STEM | Match screen, mouse, keyboard; move a toy robot | Build a computer from pieces, input/output, directions and shape patterns | Debug routes, block sequencing, loops, simple conditions, safe information choices and pattern reasoning |
| Language & reading | Picture-to-word match and approved sound taps | Vocabulary families, bilingual picture stories, letter trains | Word building, directions, comprehension, contextual conversation and reviewed structural clues |
| Math & science | Colors, shapes, sizes, counts 1–5 | Match quantities, sort/classify, patterns, compare | Addition/subtraction, measurements, puzzles, cause and effect, simple plant/weather exploration |
| Creativity & culture | Decorate a basket, choose colors, match animals | Garden planting, Ethiopian market, clothing and music rhythm play | Design a market stall, build a bridge, solve themed quests and create a picture story |

1. **Durable reward foundation:** add a separate versioned non-assessed
   completion ledger (only learner-scoped stable mission ID/content version,
   completed flag, capped summary; no raw selections or personal text). Extend
   SQLite and IndexedDB together, validate migration, atomic uniqueness,
   backup/restore, deletion, learner switching, offline recovery, and report
   distinctions. Derive unlocks from persisted completion IDs, never fake
   `LearningAttempt` glyph evidence. Keep old data and current stars intact.
2. **Kitchen expansion:** reusable illustrated ingredient assembly and sequencing
   engine, actual dish illustrations, breakfast/lunch/dinner collections with
   parent-only recipe details, adult supervision and allergy review. No nutrition
   prescriptions or unsafe cookware tasks. Add reviewed bilingual vocabulary.
3. **Kindness & daily-living:** original illustrated branching mini-scenes with
   meaningful consequences, support multiple appropriate choices when applicable,
   avoid shaming or forced sharing, introduce emotion vocabulary and explain why.
4. **Technology makers:** interactive drag/tap assembly of computer parts with
   accessible alternatives, logical input/output and offline robot programs with
   ordered commands, obstacles, reset/debug, age-appropriate digital citizenship.
   No actual network, account creation, device settings or data entry for kids.
5. **Remaining play worlds:** expandable authored mission packs; integrate reviewed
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
