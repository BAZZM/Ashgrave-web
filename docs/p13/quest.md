# Playtest 13, quest lane: continuity, economy, difficulty

Evidence: `/mnt/project-files/playtest-13/quest/` (each leg has its table, timeline, input trace and save). All runs: ordinary
inputs, the game's own 10x XP, nothing granted. The robot is a good duellist (few hits taken), so read the
difficulty figures as the easy end; no clumsy-player run was made.

## How far it got

- A fresh hero (`full1`, `full2`, `full3`) and the same hero resumed on later code (`final2`, `final3`, from `full1`) both reached
  and beat the Hollow Regent, came back to the land, and finished "Who Pays". `final3` goes on to 51:24, level 48.
  The code changed between legs (fixes went in as they were found), so no single build played it from empty to end.
- **No ending is claimed.** The game has no credits, and the ending film did not play (see "Still wrong", 1).

## Where the route broke, and the fix

| Break | Cause | Fix | Before | After |
|---|---|---|---|---|
| Saltcote mill, on the way to Titus Brass ("The Walked-Out", 31:57 in `leg1`; input trace of it in `first-break2`, 51:19 to 51:38) | The trail led over hay bales 0.7 high that the hero cannot step, and flipped between two ways as the hero moved | `overworld_guide.gd`: what stands in the way is measured from the far end, the mills are tested exactly, kerb height 0.5 | walk to the mill 24.1 s, 5 snags; from (173,15) not reached in 200 s | 5.7 s, 0 snags; 64.4 s, 0 snags |
| Sister Wren, 24:52 in `full2` | Her errand hides the story's quest, and the trail said only her name | `_first_asked`, `_delivery`: the trail names the errand and counts what it wants | talk did not give the quest the trail meant | "Ask Sister Wren about What the Mire Keeps", then 3 bogroot, then the Bell |
| Keep's corner tower, Thrall at (-28,-20) | The foe stands inside the tower's wall | The trail skips foes inside a solid or across the town wall. The spawn itself is unchanged | 60 s lost | not aimed at |

Other leads:

- **Maker's Mark trail** (Playtest 12's change): works; ore counts live to 3/3 and turns back to Brannoc.
- **Captions**: with three or more waiting, a main quest's step lines now go first (`quests.gd` `_go_on`). Deepest queue 10 to 13, was
  26 to 33. Worst wait 56 s in the final legs (83 s in `full3`), was 74 s: the late ones are now rewards, levels and arrivals.
- **Leaving the tower**: the tracker now says "Down the stairs." The stairs are still fought again (4 to 5 fights, about 1:45 for
  Rook's Letter); that is the world's code.
- **Altar visited twice in a row**: left as it is, a story beat of about a minute.

## Difficulty and economy, one fresh run

| Quest | Time | Hero lvl | Fights (foe level) | Seconds | Hits | Garlic | Spent | Snag |
|---|---|---|---|---|---|---|---|---|
| The Thirty-First | 0:05–0:44 | 1→1 | - | - | - | 0→0 |  |  |
| The First Oath | 0:56–4:04 | 2→13 | Stone Brute L12 LOST; Stone Brute, Stone Brute L12 | 44, 25 | 8 | 30→144 |  | snag 3s |
| In One Hand | 4:36–5:06 | 15→15 | - | - | - | 144→84 | spent 60: flask |  |
| The First Stair | 5:45–7:06 | 16→19 | Ash Thrall L6; The Cinder Warden L6 | 5, 23 | 2 | 84→244 |  |  |
| Drowned Crown | 7:44–8:50 | 20→21 | Cistern Lurker L10 | 7 | 0 | 394→114 | spent 360: shield Warden's Tower Shield (360) |  |
| No Ending | 9:07–9:52 | 22→24 | Ashbound Duelist L10; Cistern Lurker L10; Ash Thrall L6 | 17, 10, 9 | 4 | 326→446 |  |  |
| Drowned Crown | 10:30–10:39 | 24→24 | - | - | - | 506→86 | spent 420: armour Warden's Plate (420) |  |
| The Maker's Mark | 10:56–18:02 | 24→31 | Delf Bonesetter L13; Field Mender, Field Thrall, Field Thrall L4; Field Thrall L2; Forge Hand L14; Gravemaul L14; Cistern Lurker L10; Ash Thrall L6; Jamsheed L14; Stone Brute L12; Stone Brute, Delf Bonesetter, Stone Brute L12 | 6, 14, 4, 7, 17, 11, 8, 23, 13, 18 | 6 | 166→1688 |  | snag 48s |
| Rook's Letter | 18:27–20:57 | 31→34 | Rook Sentry, Rook Sentry L18; Keeper of the Grave Gate L18; Rook Sentry L18; Forge Hand L14; Cistern Lurker L10; Ash Thrall L6 | 11, 22, 6, 6, 6, 7 | 2 | 1838→2972 |  |  |
| The Lit Child | 21:35–21:56 | 34→34 | - | - | - | 3172→1537 | spent 1635: helm Much-Darned Iron Bucket (1635) |  |
| Hold the Square | 22:12–22:42 | 34→35 | Ashborn Raider L15; Ashborn Raider L15; Ashborn Raider L15 | 6, 6, 6 | 1 | 1617→2014 |  |  |
| The Wording | 22:53–24:06 | 36→38 | Ruin Seer, Ruin Keeper L18; Ruin Keeper, Ruin Seer L16 | 11, 11 | 0 | 2314→2640 |  | snag 3s |
| The Drowned Bell | 24:21–27:39 | 38→39 | Mire Chanter, Bog Wight, Bog Wight L9; Mac L99 LOST; The Drowned Abbess L13; Mire Chanter, Bog Wight L9 | 14, 56, 14, 12 | 5 | 2760→5033 |  |  |
| Past the Stones | 28:07–29:26 | 40→40 | - | - | - | 5283→2551 | spent 2732: armour Airy Bound Volume (2732) |  |
| Small Coats | 30:06–32:11 | 40→40 | Delf Bonesetter, Stone Brute, Stone Brute L13 | 22 | 1 | 2731→2887 |  | snag 7s |
| Bright Hands | 32:56–35:14 | 40→41 | Herbalist, Bandit, Poacher L6; Bandit, Field Thrall, Field Mender L4 | 13, 13 | 0 | 3107→3261 |  | snag 3s |
| Cindermouth | 36:09–37:17 | 41→41 | Big Gaz Cindermouth L20 | 24 | 0 | 3521→3877 |  |  |
| The Last Verse | 37:46–39:42 | 42→43 | Stone Brute, Stone Brute, Delf Bonesetter L12; The Precentor L19; The Unburied King L22 | 36, 13, 24 | 3 | 4227→5213 |  |  |
| Paid in Full | 40:23–40:59 | 44→44 | Jamsheed L20 | 22 | 3 | 5613→6199 |  |  |
| A Hand on the Sluice | 41:24–41:24 | 45→45 | - | - | - | 6549→6549 |  |  |
| What the Foss Carries | 41:42–43:24 | 45→45 | - | - | - | 6549→6549 |  | snag 9s |
| A Hand on the Sluice | 44:04–44:20 | 45→45 | - | - | - | 7029→7029 |  |  |
| A Keeper | 44:43–45:16 | 45→45 | Pyre Guard, Pyre Guard L22 | 10 | 0 | 7129→7449 |  |  |
| Who Pays | 45:48–45:49 | 47→47 | The Hollow Regent L22 | 22 | 3 | 8541→8541 |  |  |

The Abbess's row also holds a loss to Mac, who cannot be beaten by design. The Brute's loss was on purpose.

- **Too hard once, then too easy.** The first road's Brutes are level 12 against level 2. One win there gives ten levels, and
  from the First Stair on the hero stands above every foe the story sends. The gap is over 20 levels at the Abbess and later bosses, which last 13 to 24 s.
- **Garlic piles up.** 8,541 unspent at the Regent (5,698 and then 7,009 in the final legs). The robot had bought the smith's fixed shield,
  plate and a flask by level 24 for 840; of the fixed stock only a helm (280) and two weapons (320, 1,200) were left. After that only the day's few generated pieces (1,635 to 6,798) take money.

## Proposals, ranked (none applied; the numbers are estimates and untested)

1. **Story bosses nearer the hero** (`foes.json` `quest`): abbess level 13 to 38, `max_hp` 950 to 2,800; raider 15 to 34, 420 to 1,200; gaz 20 to 41,
   2,200 to 4,000; precentor 19 to 42, 1,400 to 4,000; king 22 to 43, 2,600 to 4,800. Moves `pin-content`. These fit 10x XP only.
2. **A first road that can be won**: `wild.brute.level` 12 to 7, `wild.bonesetter.level` 13 to 8. Also softens the ten-level jump. Moves `pin-content`.
3. **Something to buy**: drop `loot: true` from oathkeeper (1,500), ronin_kabuto (1,300), ronin_plate (1,700), ronin_tate (1,500): 6,000 in all. Moves `pin-content`,
   and `pin-hud` if its smith page lists them.
4. **A way straight out of the tower after a guardian**: saves about 1:45 each time. World code; may move `pin-scenes`.
5. **Move the walled-in Thrall's spawn** out of the keep's corner tower. Spawn code; no pin expected.

## Still wrong

1. **The ending film does not play for a hero with four relics.** `duel.gd` line 1986 sets the ending to "finish" only when `_regent_spare` is
   true, which needs all five relics (line 559). Otherwise `Cutscene.event("ending:...")` is never called, though `flags.ending` is written.
   Likely fix, untested: ask `_last_guardian()` there instead. Not this lane's file.
2. Snags of 3 to 9 s remain: (230,52), (427,-62), (405,147), and by the throne at (136.9,-182.1), where a drop twice was not reached in 8 s.
3. The alchemist's "What the Foss Carries" is offered before the last sluice step, so the trail (now labelled) makes a detour of about 665 m to Malhollow just before the ending.
4. Repeated lines ("A BIT BOOKY", "Kills here pay 10% more") come from files outside this lane.
5. The bogroot errand with the bogroot missing was not played on the final code.

## Checks

- `play_probe.py route --seed=1`: passed, 2 fights, 0 snags. `campaign --minutes=5`: passed.
- `smoke.js`: ok.
- `check.js` `act1`, `hints`, `hall-find`, `tally`: all passed. That joint run was cut off by my own 595 s limit before its summary, and the
  pins overlapped its last minutes, so `act1` was run again alone: passed.
- Touched: `act2`, `act3`, `endings`, `quest-save`, `road-quests`, `board`, `map`, `hunts`, `jamsheed`: all passed.
- `pin-hud`: passed. `pin-content`: fails as it did before this lane. The same check on the lane's base commit writes a byte-identical file, so nothing
  here adds to it. Its difference is wider than the ten foes' combos: also those foes' `enraged` rows and `side_damage`, `TOWN_SOLID` and `TOWN_BLOCKS`
  (`overworld_places.gd`), and the greatsword's and scythe's `swing` (`combat_tune.gd`).
- Not run: `budget`, `pin-scenes`, `pin-figures`, `--quick`, the whole suite.
