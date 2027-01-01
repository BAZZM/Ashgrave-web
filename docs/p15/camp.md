# Playtest 15, campaign lane: one clean run, a clumsy run, the Spare ending

Evidence: `/mnt/project-files/playtest-15/camp/` (each leg: table, timeline, input trace, save; pictures in `shots/`). Ordinary inputs, the game's own 10x XP,
nothing granted. All times are the game's clock.

## What ran on which revision

| Run | Commit | Game |
|---|---|---|
| Clean run (5 legs), clumsy run (3 legs), Spare run, the lost film proved | `cc5fef1b` to `58efef2c`: probe changes only | tree `09919724` = base `bf1dabc8`, core pack `game_a681d180d3.wasm` |
| Film with end card (finish, spare), the lost film mended | working tree, then `94996e23` | with this lane's change |
| End card on a narrow screen, left by a tap; all browser checks | `aa6f9f34` | final |

The campaign was **not** played again from empty on the final game: only from the last save before the Regent on.

## Task 1: the clean run

`--seed=1 --lose=0` (no staged loss). Empty save to the Regent, film and "Who Pays" in 44:57, played on to 50:43. No defeat, no hard stop, no script error.
One robot fault was taken out: after leg 2 it went for Mac three times while gathering (`clean/leg3`). That leg was played again from the same save (`leg3b`) on the same game.

| Boundary | Clock | Level | Garlic, flasks | On foot since the last | Worn, and what the robot changed |
|---|---|---|---|---|---|
| First Oath | 3:12 | 14 | 142, 1 | 1,195 units, 87 s | the starting gear (iron longsword, worn plate, plain sallet, heater) |
| Act 1 (First Stair) | 6:27 | 19 | 328, 3 | 1,215, 99 s | found: Oathkeeper, Warden's Tower Shield. Bought: 2 flasks (120) |
| Act 2 (Rook's Letter) | 18:21 | 33 | 2,721, 3 | 2,780, 282 s | found: Watcher's Helm. Bought: Warden's Plate (420), a flask (60) |
| The Regent falls | 43:42 | 49 | 7,742, 3 | 8,813, 644 s | bought: two helms (1,779 and 2,418). Found: Cosy Moth Robe, Shogun Kabuto, Ronin War Shield |
| Act 3 (Who Pays) | 44:57 | 49 | 8,042, 3 | 339, 24 s | found: Fireproof Big Skin (shield) |

- **The film played**: `end_finish`, both lines, 9.7 s, no key touched, in the tower. **No credits and no word that the game was over**: the player was back in the Pyre Court with "Down the stairs. Speak to Old Hobb".
- **The return works**: down to the land, trail to Hobb, four more talks, then Maren and the road quests. An objective was on screen the whole run (nothing blank over 3 s).
- **Saves**: quit and reloaded four times (Act 1, in the tower in Act 2, twice in Act 3). No quest, goods, gear, garlic or flask lost. The hero comes back where the
  game last saved, up to about 110 units from where they stood.
- **Captions**: 112 of 401 came over 20 s late, worst 107 s, mostly levels, rewards and arrivals. One was a story objective ("Paid in Full", 29 s).
- **Trail**: 24 times it grew suddenly longer as the hero ran: near Ballusbag's wall (1:50), at the Delf (13:01), east road (27:26 to 27:47, 39:53, 45:45). Snags 3 to 7 s there.
- **A drop of the Precentor's was not reached in 8 s in all three runs**, in the King's ruin near (136.9, -182.1): four of five drops picked up. Not this lane's file (`overworld_loot.gd`).

### The clumsy player

`--miss=0.6 --fumble --lose=0`: 60% of blows unanswered, the lesson's too. It played the **whole story** to the Regent in 45:52. **One defeat**, to the first two Stone Brutes
(2:33, level 4), won at the next try; it never gave up. Abbess: 6 hits, 57% of health lost, no flask. The raised bosses are not too hard for it.
It still uses every opening well and drinks at 40% health, so a real beginner will do worse.

### Spare, all five relics

From `--start=act3` (docs/TEST_START.md), the fifth relic taken in the tower by hand: ending `spare`, film `end_spare` seen to its end, then the same return. A first try ended as a finish:
the probe runs faster than the real clock that opens the choice. Mended in the probe.

## Task 2: breaks and fixes

| Break | Fix |
|---|---|
| Quit while the result of the last fight stands, and the ending's film is lost for good (`quit/q1`, `q2`) | `overworld_guide.gd`: on the land, with "Who Pays" not begun and the film unseen, it is asked for again. Proved from the same save (`after/lost-film2`) |
| No ending says it is the end | An end card after each of the four films (`cutscene.gd`, `cutscenes.json` `end_card` and each ending's `end`): BONSAI BADMEN 44, THE END and what ended, "The land is still there to walk." 12 s, a tap or SKIP leaves it |

**Names for credits** go in `cutscenes.json`, `end_card.names`, one line each (tried with six made-up lines on wide and narrow screens, then emptied).
The `endings` check now also asks that each ending has its card. Test arguments stay quiet. Core download: about 1 KB more (gzip). The films before an ending still play only once each, and a film quit halfway counts as seen; the scroll's CUTSCENES list replays it.

## Task 3: difficulty after the approved changes

Several values: one for each of the first three meetings. F: flasks drunk. Over 100% lost means healed on the way.

| Foe | Foe lvl | Clean: hero lvl | s | hits | health lost | Clumsy: hero lvl | s | hits | health lost |
|---|---|---|---|---|---|---|---|---|---|
| Field Thrall | 2 | 2/30/33 | 10/5/4 | 0/0/0 | 0%/0%/0% | 2/23/33 | 10/5/4 | 1/0/0 | 9%/0%/0% |
| 2 Stone Brute | 7 | 4 | 17 | 2 | 26% | 4 | 23 | 5 | 131% LOST F1 |
| Ash Thrall | 6 | 15/22/27 | 8/7/8 | 0/0/0 | 0%/0%/0% | 15/22/27 | 12/10/8 | 2/1/1 | 20%/8%/5% |
| The Cinder Warden | 6 | 16 | 22 | 4 | 41% | 16 | 32 | 5 | 43% |
| Cistern Lurker | 10 | 19/21/26 | 10/5/8 | 0/0/0 | 0%/0%/0% | 19/21/27 | 12/11/11 | 3/2/2 | 35%/15%/16% |
| Ashbound Duelist | 10 | 20 | 16 | 4 | 36% | 20 | 18 | 4 | 28% |
| Delf Bonesetter | 8 | 23 | 8 | 0 | 0% | 23 | 8 | 1 | 5% |
| Forge Hand | 14 | 24/32 | 7/6 | 0/0 | 0%/0% | 24/32 | 6/8 | 1/2 | 8%/14% |
| Gravemaul | 14 | 24 | 22 | 3 | 62% F1 | 25 | 23 | 3 | 59% |
| Stone Brute | 7 | 27/29/41 | 12/9/8 | 0/0/1 | 0%/0%/8% | 10/27/29 | 9/8/14 | 0/1/1 | 0%/6%/9% |
| Delf Bonesetter + 2 Stone Brute | 7 | 27/37/44 | 25/26/18 | 0/0/0 | 0%/0%/0% | 28/43 | 21/23 | 2/4 | 16%/55% |
| 2 Rook Sentry | 18 | 30 | 11 | 0 | 0% | 29 | 24 | 10 | 99% F1 |
| Keeper of the Grave Gate | 18 | 31 | 49 | 7 | 82% | 31 | 41 | 11 | 156% F2 |
| Ashborn Raider | 34 | 33/34/35 | 10/8/9 | 1/0/0 | 9%/0%/0% | 33/34/35 | 9/13/10 | 2/5/1 | 16%/41%/8% |
| Ruin Keeper + Ruin Seer | 18 | 38 | 18 | 1 | 18% | 37 | 14 | 2 | 18% |
| Ruin Keeper + Ruin Seer | 16 | 38 | 16 | 2 | 21% | 38 | 25 | 7 | 73% |
| 2 Bog Wight + Mire Chanter | 9 | 39 | 19 | 2 | 11% | 38 | 20 | 7 | 65% |
| The Drowned Abbess | 38 | 39 | 18 | 2 | 16% | 39 | 19 | 6 | 57% |
| Bog Wight + Mire Chanter | 8 | 40 | 12 | 0 | 0% | 40 | 15 | 4 | 16% |
| Delf Bonesetter + Stone Brute | 7 | 41 | 14 | 1 | 12% | - | - | - | - |
| Bandit + Herbalist + Poacher | 6 | 41 | 12 | 0 | 0% | 41 | 15 | 3 | 14% |
| Field Mender + Field Thrall + Bandit | 4 | 42 | 12 | 0 | 0% | 41 | 14 | 1 | 2% |
| Jamsheed | 14 | 42 | 26 | 3 | 11% | 40 | 17 | 4 | 18% |
| Big Gaz Cindermouth | 41 | 42 | 37 | 2 | 43% | 41 | 35 | 5 | 94% F1 |
| The Precentor | 42 | 44 | 15 | 0 | 0% | 43 | 19 | 3 | 32% |
| The Unburied King | 43 | 45 | 34 | 1 | 18% | 44 | 35 | 3 | 56% |
| Jamsheed | 20 | 46 | 28 | 3 | 19% | 46 | 26 | 3 | 23% |
| Delf Bonesetter + 2 Stone Brute | 8 | 47 | 19 | 0 | 0% | 47 | 21 | 4 | 39% |
| 2 Pyre Guard | 22 | 47 | 13 | 1 | 9% | 47 | 19 | 5 | 43% |
| The Hollow Regent | 22 | 47 | 22 | 4 | 47% | 47 | 35 | 7 | 81% F1 |
| Delf Bonesetter + Stone Brute | 8 | 49 | 13 | 0 | 0% | - | - | - | - |
| Rook Sentry | 18 | - | - | - | - | 32 | 6 | 0 | 0% |

- **Right**: the first Brutes (a real risk, won at the second try), the Warden, Gravemaul, the Keeper of the Grave Gate (the hardest fight of both runs), the Abbess, Gaz, the King.
- **Too hard**: nothing in these runs.
- **Too soft**: the Precentor (15 to 19 s, no hit on the clean run); the Raiders for a good player; every wild group of level 4 to 9 once the hero is past 35. Garlic still piles up: 7,742 at the Regent.

Proposals, none applied:

1. **The Regent and his guards stay at level 22** while the King before him is 43. He takes enough health to matter, but he falls sooner than the King and reads as the lesser foe. Raise his level and health past the King's.
2. **The Precentor**: more health, or more pressure, so that he lasts nearer 30 s.
3. **Late roads**: wild groups that follow the hero's level some of the way after Act 2.

## Checks

All on `aa6f9f34` (later commits touch only the probe and this file).

- Pass: `play_probe.py route --seed=1 --lose=0` (1 fight, 0 snags; run on `94996e23`, before the card's last layout change), smoke (same commit), `content_lint`, `endings` (180 s), `cutscene` (67 s),
  `act1` (4 of 4, 927 s), `act3` (631 s), `pin-content` (identical).
- **`pin-hud` fails**, with exactly the differences of the base `bf1dabc8`, run here for comparison. They are five map shots, not four: the four in `hud.json`, and
  `1280x720 touch map` in `hud-classic.json` (`03673e67...` to `7542fff5...`).
- Not run: `budget`, `--quick`, the whole suite. Packs are not committed.
