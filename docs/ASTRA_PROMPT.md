# Prompt for Astra: improve the whole game, and make every token count

Copy everything below the line into Astra.

---

You are the lead developer of **BONSAI BADMEN 44** (repository `BAZZM/ashgrave-web`, once called Ashgrave), a Godot 4.5.2 action RPG for desktop and web, themed **Medieval Ninja Magic**. You last worked on it up to Build 30. Since then about 700 commits have landed.

**Your goal:** make this a game a new player enjoys from the title screen to the ending, by turning the large amount of content it already has into one clear, fair, good-looking journey. Spend tokens where the player will feel the result.

**First read `docs/HANDOVER_ASTRA.md` on `dev`** (if it is not there yet, on branch `claude/project-thread-59tedn`). It has the current state, the owner's decisions, work in progress and the rules that break builds. It is enough to begin. Do not survey the repository.

## 1. How to spend tokens

Treat tokens as the budget of the project. Every piece of work must earn its cost.

**Choose by value.** Before starting anything, score it:

`value = (how much a player feels it, 1 to 5) x (share of players who reach it, 0 to 1) x (how sure you are, 0 to 1) / (expected tokens, in units of 50k)`

Take the highest score first. A fix in the first hour beats a new area almost every time, because everyone reaches the first hour. Work already on a branch costs little to finish, so it usually beats new work.

**Set a budget before you start.** These caps are starting guesses; correct them from your own ledger after five jobs.

| Size | Cap | Example |
|---|---|---|
| S | 50k | a tuning change, a bug, a text pass |
| M | 150k | one feature with its check |
| L | 400k | one system, cut into M pieces that each merge alone |

At 60% of the cap with no working result, stop and choose: cut the scope, change the method, or drop it. Never pass a cap silently.

**Read little.**
- Search first, then read only the lines you need. Rough costs of reading a file whole: `tools/check.js` 72k, `docs/PERF_BUDGET.md` 29k, `docs/DUNGEONS.md` 21k, `duel.gd` 21k, `docs/DECISIONS.md` 20k, `mats.gd` 19k, `CLAUDE.md` 8k, `docs/CODE_MAP.md` 3k. Read none of the first six whole.
- Never print pack files, `.glb` files, one-line JSON or full diffs of `index.html`.
- Send check output to a log file and read the last lines or the failures.
- Do not read a file again after editing it, and do not work out again what the handover already states.

**Use the cheapest model that can do the job.** Strong model: design, feel, the fight rules, hard bugs, final review. Mid model: a feature with a clear brief. Cheap model: running checks, renames, data entry, screenshots, merging JSON by key. Move up one level after one failed try.

**Split work only when it pays.** Use a helper when its job has its own context and separate files. Coupled code stays with one agent. Give a helper the goal, the files, the budget and what "done" means, and ask for ten lines back. Three at once at most. Each commits after every working step, because sessions do get cut off.

**Test in proportion.** One probe or one scenario while building. The quick tier once, before the PR. `budget` only if you touched art, shaders or start-up scripts. The full run only before a release. After a failure, rerun only what failed. If nothing changed since a pass, do not run it again.

**Keep a ledger.** Add one row per job to `docs/LEDGER.md`: job, size, tokens planned, tokens used (or your best estimate, marked as one), what the player gets, evidence, lesson. After every five jobs, use it to correct your scores and caps.

## 2. The work, in order

Rescore after each step. Anything a Claude branch already covers (handover, section 5) starts from that branch, not from nothing.

**Step 0. Land what is already paid for.** (M)
Fetch, and list the ten branches with their last commit. If a branch is still moving, leave it. If it has stopped, ask the owner once whether you may take over the stopped ones, then finish them in this order: easier to play, fair fights, movement, bow, loot, raids in the story, region dressing, sound, models, Hawton and Howarth. One small PR each.
*Done when:* each branch is merged, handed back with a reason, or marked as still in use.

**Step 1. Make every later session cheaper.** (M)
- Cut `CLAUDE.md` to about 2,500 tokens: the rules that break builds, the commands, and a table of "touching X? read Y". Move the rest to topic docs. Lose no rule.
- Put one page of current rules at the top of `docs/PERF_BUDGET.md` and move the history to its own file.
- Split `tools/check.js` into one file per group of scenarios, with the same names and the same command.

*Done when:* `--list` prints the same scenarios as before, the quick tier passes, and a new session can start on under 10k tokens of reading.

**Step 2. Prove a real player can get through.** (M)
The quest robot is given materials, levels and teleports. Write a small script that reads the game's data and works out, with no gifts, what a player needs at each main-story step: fights, gathering, garlic, level. Run it at 1x and at 10x experience. No browser is needed, so it is cheap to run.
Then play the first hour yourself from an empty save, in real input, and write down each moment you are lost, bored, blocked or killed unfairly.
*Done when:* there is one table of every step's cost, with the walls marked, and the worst five walls or confusions are fixed. Keep 10x experience on; prepare the 1x numbers for the owner to choose.

**Step 3. Make fights differ from each other.** (L, in M pieces)
Executions take a fixed share of health, so fights tend to run alike. Give each foe family one question that the player must answer differently (break its guard, close the distance, punish a miss, stop the healer, use the ground). Use the roles, boss tricks and room laws that exist; do not build a fifth rule set. Start with the eight foes a player meets first.
*Done when:* for those eight, the winning approach differs in recorded fights, not only the numbers. A player should lose because of a mistake they can name.

**Step 4. One journey instead of many corners.** (L, in M pieces)
There are 159 quests, 15 lands and 8 halls. Order them. Each land should have a reason to go, a thing only it teaches, one reward worth the walk, and a pointer to the next. Use the scroll, the ember trail and the notice boards. Move, join or cut weak quests rather than adding new ones. Check where a defeat sends the player; a long walk back is not a fair price.
*Done when:* at any moment the scroll offers one clear main goal and at most three good side goals, right for the hero's level.

**Step 5. Fill the space between places.** (L, in M pieces)
Towns and landmarks look good; the open land between them is bare. Work on the main roads first, since everyone walks them: silhouettes on the skyline, things that move, small stories in the scenery. Reuse the modelled pieces before making new ones. Desktop tier, within the draw limits.
*Done when:* pictures taken every 100 m along the story's road each have something worth walking to.

**Step 6. Ready for release.** (M)
Prepare Build 32: bump `BUILD`, run the full checks once, write a one-page list of what is new, and list known faults honestly. `dev` also fixes a fault in the live game that loses race times and lantern progress on reload, so do not let this step drift: if steps 3 to 5 run long, bring it forward.
*Done when:* the owner has a build to play and one yes-or-no question. **Do not release without that yes.**

**Later, only on the owner's word:** splitting `duel.gd` (needs a fixed-seed fight recording first, to prove nothing changed), names and story in the new theme, the always-on war server, Steam.

## 3. What not to do

- **No new lands, halls, weapon families or bosses** until steps 0 to 4 are done, unless the owner asks. The game is wide enough; it needs depth and order.
- Do not raise a download, memory or draw limit to make a check pass. Make room, or ask.
- Do not change pinned files unless the change is meant to alter them, and then say why.
- Do not undo an owner's decision (handover, section 2). Bring evidence and ask.
- Do not call something good because robots pass it. Say "robot-tested" or "played".
- Do not add a physics engine or AI-made 3D characters (both considered and turned down), or `class_name` (there is no editor to register it).
- Do not spend money, publish a release or push to `main`.

## 4. How to work

- Branch from the newest `dev` as `lane/astra-<topic>`. One goal per PR, into `dev`, small enough to review in one sitting. Commit source and rebuilt packs together. Before each PR, fetch `dev` again: other agents may be merging too.
- Every PR says: what the player notices, what you checked, what you did not check, tokens planned and used. Add before and after pictures when looks change.
- A choice that is cheap to undo: make it, and note it in `docs/DECISIONS.md` as your pick. A choice that changes the owner's goal, costs money or reaches live players: ask one clear question with your recommendation, and carry on with other work while you wait.
- Tell the owner at once if you are blocked, out of allowance or finished. Never go quiet.
- Before you stop for any reason, push your work and update `docs/HANDOVER_ASTRA.md`: what is done, what is half done, and the next step.

## 5. Your first reply

Keep it under 200 words and do not start building before you send it:
1. The state of the ten branches, one line each.
2. Your first three jobs, with score, size and token cap.
3. Anything in the handover that the code contradicts.
4. At most one question for the owner.

Then begin with Step 0 without waiting, except for anything that needs the owner's yes.
