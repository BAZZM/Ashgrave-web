# P11 fixture: the campaign robot

`python3 tools/play_probe.py campaign [--blade] [--minutes=15] [--resume=DIR] [--save=DIR]`: one run from an empty save, own XP rate (10x), nothing granted.
Changed: `tools/play_probe.py`, `tools/play_probe/probe.gd` (one line), new `tools/play_probe/campaign.gd`. Nothing under `game/`.

## Timelines (seed 1, game time)

| | plain | --blade |
|---|---|---|
| Blade Thrall beaten | - | 1:25 |
| Lost on purpose (robot idles), Brute L12 | 2:29 | 2:52 |
| Standing in Ballusbag | 2:43 | 3:06 |
| Rematch won, first try | 3:25 | 3:42 |
| Guardians 1 / 2 / 3 | 6:17 / 8:22 / 13:30 | 6:32 / 8:42 / 13:10 |
| End | 15:13, L30 | 15:16, L29 |

Both exit 0, no script errors. Resuming the plain save for 5 minutes reached Act 3 (L35).

First defeat: nothing lost; same objective (altar, 305 m); trail on. The result page says so and gives one tip.

## Reads badly, ranked

1. The fight lesson only ends when all four prompts come in one fight, or on a loss. With `--lose=0 --miss=0.6 --fumble`, 20 of 20 fights were lessons (10-damage blows, no death), three guardians included. Needs a game change: `duel.gd`, keep the lesson's progress or end it on a win.
2. The Maker's Mark: the trail points to Brannoc, who first wants two side errands (about 2 minutes). My first robot stopped here.
3. Captions queue up to 26-33 deep: "Return to Elder Maren" came 74 s after the altar.
4. Ember ore: 1 of 3 and 0 of 3 at the end; an earlier run needed 8+ fights. The nearby vein needs Mining 40.
5. L12 Brutes stand by the first road, against a L2-4 hero.
6. Leaving the tower means refighting each stair, with no trail indoors.
7. The altar is visited twice in a row (about 1 minute).
8. Level 3 to 13 in one rematch (10x XP).

## Limits

The defeat is staged; the robot misses 10% of blows, never changes gear or buys, and reads captions from game state, not pixels. Foe respawn uses real time, so a fast run meets fewer. A resume starts at the game's last own save.

Checked: `route --seed=1` still passes. Not run: `duels`, `walk` after the edit; browser checks and `build.py --check` (told not to or not needed).

## Playtest 12

Fix 1 and 2, then repeat both runs and the fumble run: a natural defeat should become possible. Continue Act 3 with `--resume=/mnt/project-files/playtest-11/fixture/seed1 --save=NEWDIR --minutes=15`.
