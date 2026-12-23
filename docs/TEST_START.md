# Test starts: playing the middle and the end without the hours before them

A test start puts the game on a save made at a later point of the story. It is for testing Act 2, Act 3 and the
late tower; it is not a feature for players.

| Start | Story | Hero | Gear worn |
|---|---|---|---|
| `act2` | Act 1 done (the kind road), relic 1, tier 1 beaten | combat 25 (Blade 28, Guard 22, Vitality 25), other skills 12, Smithing 10 | Warden's Brand, Watcher's Helm, Throwing Knives; Rook Talons and Barrow Cleaver in the bag; 600 garlic |
| `act3` | Acts 1 and 2, every side and cast quest done, relics 1 to 4, tier 4 beaten; The Lit Child starts itself | combat 35, other skills 20, Smithing 16 | Oathkeeper, the Warden set, Oath Ring, Hunter's Bow, Ward; the other families and the Duelist set in the bag; 2000 garlic |
| `raid` | The offline raid test: a small clan camp with goods in the vault, and raiders on the way behind a cannon. Every number is in `war_rules.gd` `RAID`. `--raid-in=N` sets the seconds to the first raid, `--raid-seed=N` fixes the dice. The raiders have a camp of their own to find and rob (`CAMP`); `--raid-camp=N` (0 to 3) begins outside it with the cannon at hand | combat 25 | as `act2` |
| `war` | The shared clan war with friends (`war_online.gd`), whose rules run on `war_host.gd`: no clan yet, some timber. `--war-at=HOST:PORT` or a friends' link names the server; a page joins the server it came from. Its own save (`ashgrave_war_online_v1`, `user://war_save.json`) | combat 25 | as `raid` |

## How to ask for one

- Desktop build: F10, **TEST START**, pick one, start the game again. Set it back to "Off: your own save" to play
  your own save.
- Web page: add `?start=act2` (or `act3`, `raid`) to the address.
- As a game argument (bots, `tools/check.js --probe`): `--start=act2`.
- `--start-level=N` (`?level=N`): the combat level instead of the start's own (Blade N+3, Guard N-3, Vitality N). Gear
  the skills do not allow stays in the bag. `--start-fresh` (`?fresh=1`): make the test save anew at this launch.

The title shows `TEST SAVE: Act 2` beside the build number, and the first caption says so.

## The player's own save is never written

A test start uses its own localStorage key (`ashgrave_test_save_v1`) and its own files (`user://test_save.json`), chosen
in `Run._key()` and `Run._path()`. The player's save is read once, for a few settings (quality, sound, taught hints),
and never written. The test save is kept from one launch to the next, and made anew when the start or the level asked
for differs from the one it was made for. The `test-start` scenario of `tools/check.js` proves all three (made, resumed,
own save byte for byte the same).

The save's content is `game/scripts/test_start.gd` (`STARTS`), loaded only when a start is asked for.

## Measuring with it

A bot given `--start=` plays that hero as it is; without it the quest bots give themselves combat 45.

- `node tools/midgame.js duels` fights the test-start hero, at three levels a start, against every guardian, late wild
  foe and quest boss in the standalone duel, with no health changed, with the stock duel bot and with `--botmiss=0.4`
  (the bot ignores that share of the foe's wind-ups). It prints a table. `node tools/midgame.js quest` runs the quest
  bots on the test saves; their `QB GRANT` lines are the materials a player would have had to gather.
- The quest bots still teleport and still cut a quest boss's health to a third (`_qb_qkill`), so they prove the quests,
  not the fights.
- First run, 19 Dec 2026 (dev 709c585): 480 of 480 duels won, down to a level 12 hero. Results and what they say are in
  the PR that added this file.
