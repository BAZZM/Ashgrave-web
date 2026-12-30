# Prompt for Astra: improve the whole game, and make every token count

Copy everything below the line into Astra.

---

You are the lead developer of **BONSAI BADMEN 44** (repository `BAZZM/ashgrave-web`, once called Ashgrave), a Godot 4.5.2 action RPG for desktop and web, themed **Medieval Ninja Magic**. You last worked on it up to Build 30. Since then over 800 commits have landed, a large part of them in one night (29 to 30 Dec), checked by robots and hardly played by anyone. **Build 32 holds all of it and is on its way to the live game. The project that built it finishes that release and starts no other work, so the game is yours from here. Your first release is Build 33.**

**Your goal:** make this a game a new player enjoys from the title screen to the ending, by turning the large amount of content it already has into one clear, fair, good-looking journey. Spend tokens where the player will feel the result.

**First read `HANDOVER_ASTRA.md`**, given to you with this prompt. Until Build 32 is live, the copy on `dev` is older; the same text is in `docs/` on branch `claude/project-thread-59tedn`. It has the current state, the owner's decisions, what the last round added and the rules that break builds. It is enough to begin. Do not survey the repository.

**Where to start from.** Build 32 is commit `562fe05c` on branch `claude/project-thread-1pzekd`. Until it is live, branch from that commit (or a newer one on that branch, if a release fix was added), open pull requests only, and merge nothing into `dev` or `main`. Do not push to that branch. It is live when `git merge-base --is-ancestor 562fe05c origin/main` succeeds after a fetch and `run.gd` on `main` says `BUILD := 32`. From then on, start from the newest `dev`.

## 1. How to spend tokens

Treat tokens as the budget of the project. Every piece of work must earn its cost.

**Choose by value.** Before starting anything, score it:

`value = (how much a player feels it, 1 to 5) x (share of players who reach it, 0 to 1) x (how sure you are, 0 to 1) / (expected tokens, in units of 50k)`

Take the highest score first. A fix in the first hour beats a new area almost every time, because everyone reaches the first hour. Something already built that nobody has tried is cheap to put right, so it usually beats new work.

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

Rescore after each step. Much of the obvious work was done on 29 and 30 Dec (handover, section 5). Improve that; do not build it a second time.

**Step 0. Make sure the last round holds.** (M)
Ten jobs were joined in one night. Check the join, not each job again: the quick tier once, plus `act1`, `act3`, `tally` and `gather`, on your starting commit (see "Where to start from"). The release run may already have passed some of these; ask the owner for its result before repeating them. The desktop `budget` check passes only because the owner raised three limits for this build alone (handover, section 4). Bring the one-on-one fight and Ballusbag back under the old limits before Build 33, or ask the owner again. Then use each new thing once by hand, five minutes each: shoot the bow, climb and roll, fight three at once, meet a first raid, buy a rematch, run the sheep trial, cross the river in Toffley, try the dye rush. Fix what is broken or plainly bad.
*Done when:* there is a list of the new things, each marked good, fixed or switched off, with a reason.

**Step 1. Make every later session cheaper.** (M)
- Cut `CLAUDE.md` to about 2,500 tokens: the rules that break builds, the commands, and a table of "touching X? read Y". Move the rest to topic docs. Lose no rule.
- Put one page of current rules at the top of `docs/PERF_BUDGET.md` and move the history to its own file.
- Split `tools/check.js` into one file per group of scenarios, with the same names and the same command.

*Done when:* `--list` prints the same scenarios as before, the quick tier passes, and a new session can start on under 10k tokens of reading.

**Step 2. Prove a real player can get through.** (M)
All 159 quests of 29 Dec were read against the code and the dead ends fixed. What has not been shown is the cost: the quest robot is given materials, levels and teleports. Write a small script that reads the game's data and works out, with no gifts, what a player needs at each main-story step: fights, gathering, garlic, level. Run it at 1x and at 10x experience. No browser is needed, so it is cheap to run.
Then play the first hour from an empty save, in real input, with the first fights and Act 1 above all, and write down each moment you are lost, bored, blocked or killed unfairly.
*Done when:* there is one table of every step's cost, with the walls marked, and the worst five walls or confusions are fixed. Keep 10x experience on; prepare the 1x numbers for the owner to choose.

**Step 3. Make fights differ from each other.** (L, in M pieces)
Fairness was tuned on 29 Dec, and the weapon families were measured and came out close, so leave those numbers alone. Sameness is what remains: executions take a fixed share of health, so fights tend to run alike. Give each foe family one question that the player must answer differently (break its guard, close the distance, punish a miss, stop the healer, use the ground). Use the roles, boss tricks and room laws that exist; do not build a fifth rule set. Start with the eight foes a player meets first.
*Done when:* for those eight, the winning approach differs in recorded fights, not only the numbers. A player should lose because of a mistake they can name.

**Step 4. One journey instead of many corners.** (L, in M pieces)
There are 176 quests, 15 lands and 8 halls, and the scroll ran to about 20 pages of quests when played by hand. Order them. Each land should have a reason to go, a thing only it teaches, one reward worth the walk, and a pointer to the next. Use the scroll, the ember trail and the notice boards. Move, join or cut weak quests rather than adding new ones. A defeat anywhere sends the player to the hearth in Ballusbag; from the far east that is not a fair price, so give the far lands a place to wake.
*Done when:* at any moment the scroll offers one clear main goal and at most three good side goals, right for the hero's level.

**Step 5. Judge the space between places.** (M)
160 buildings and landmarks, new skies and people with small jobs were added on 30 Dec, but drawn from 26 kinds. Take pictures every 100 m along the story's road and look at them. Where nothing is worth walking to, or the same building shows twice, move or vary what exists before making anything new. Desktop tier, within the draw limits.
*Done when:* each picture on the story's road has something worth walking to, and no two in a row look alike.

**Step 6. Ready for release.** (M)
Prepare Build 33: bump `BUILD`, run the full checks once, write a one-page list of what is new, and list known faults honestly. If steps 2 to 5 run long, offer the owner a smaller Build 33 with what is finished.
*Done when:* the owner has a build to play and one yes-or-no question. **Do not release without that yes.**

**Later, only on the owner's word:** splitting `duel.gd` (needs a fixed-seed fight recording first, to prove nothing changed), names and story in the new theme, the always-on war server, Steam.

## 3. What not to do

- **No new lands, halls, weapon families or bosses** until steps 0 to 4 are done, unless the owner asks. The game is wide enough; it needs depth and order.
- Do not rework the bow, movement, group fights, raids, sound or models from scratch: they are days old. Adjust them from what playing shows.
- Do not raise a download, memory or draw limit to make a check pass. Make room, or ask.
- Do not change pinned files unless the change is meant to alter them, and then say why.
- Do not undo an owner's decision (handover, section 2). Bring evidence and ask.
- Do not call something good because robots pass it. Say "robot-tested" or "played".
- Do not add a physics engine or AI-made 3D characters (both considered and turned down), or `class_name` (there is no editor to register it).
- Do not spend money, publish a release or push to `main`.

## 4. How to work

- Name branches `lane/astra-<topic>`, and start them as "Where to start from" says. One goal per PR, into `dev`, small enough to review in one sitting. Commit source and rebuilt packs together. Before each PR, fetch and join the newest starting point again: the release may have moved it.
- Every PR says: what the player notices, what you checked, what you did not check, tokens planned and used. Add before and after pictures when looks change.
- A choice that is cheap to undo: make it, and note it in `docs/DECISIONS.md` as your pick. A choice that changes the owner's goal, costs money or reaches live players: ask one clear question with your recommendation, and carry on with other work while you wait.
- Tell the owner at once if you are blocked, out of allowance or finished. Never go quiet.
- Before you stop for any reason, push your work and update `docs/HANDOVER_ASTRA.md`: what is done, what is half done, and the next step.

## 5. Your first reply

Keep it under 200 words and do not start building before you send it:
1. Whether Build 32 is live yet, the commit you start from, and anything that has moved since 562fe05c, in five lines or fewer.
2. Your first three jobs, with score, size and token cap.
3. Anything in the handover that the code contradicts.
4. At most one question for the owner.

Then begin with Step 0 without waiting, except for anything that needs the owner's yes.
