# Playtest 13, the owner's picks (1 January 2027)

Evidence: `/mnt/project-files/playtest-13/picks/`. All runs at the game's own 10x XP; the robot is a good duellist.

## Changed

- **A, story bosses** (`foes.json` `quest`): abbess level 13 to 38, `max_hp` 950 to 2,800; raider 15 to 34, 420 to 1,200; gaz 20 to 41, 2,200 to 4,000;
  precentor 19 to 42, 1,400 to 4,000; king 22 to 43, 2,600 to 4,800.
- **B, first road**: `wild.brute.level` 12 to 7, `wild.bonesetter.level` 13 to 8.
- **C, a standing Thrall** (`overworld_terrain.gd` `STANDING`): level 2, at (5, -66), on every tier; comes back as other wild foes do.
- **D, ending film** (`duel.gd` `_finish`): a killing blow on the last guardian plays the film whatever relics are held. The **flood had no film at all**: it now has
  `end_flood`, made of its own written lines over the `pyre_court` picture, because no still was ever drawn for it. The owner may want one.
  The `endings` check now asks every one of its endings for its film, with new runs for four and five relics. The save is unchanged.
- Tools: `play_probe.py route --lose=0` wins the first fight (the plain route stands idle in it on purpose). `content_lint.py` knows `ending:flood`.

## Bosses, uncut, one story run (before, after)

| Foe | Hero level | Seconds | Hits taken | Health left |
|---|---|---|---|---|
| Ashborn Raider, three | 33-35 | 5-8, 6-8 | 0-1, 0-1 | all, 96% or more |
| The Drowned Abbess | 38, 39 | 14-15, 18 | 1-3, 4 | 74-92%, 72% |
| Big Gaz | 41 | 18, 39 | 0, 0 | all, all |
| The Precentor | 42, 44 | 13, 13 | 0, 0 | all, all |
| The Unburied King | 43, 44 | 22, 37 | 0, 1 | all, 91% |

**A boss's damage does not grow with its level.** Level only matters when it is more than 2 above the hero: 25% more a level, up to 6 levels. So a story hero takes the
same blows as before (the King's commonest heavy is 90 before armour, about a fifth of 438 health): still mild. A level 35 hero, as in the Act 3 test start, takes 2 times
from Gaz, 2.25 from the Precentor and 2.5 from the King (225). Nothing was tuned for either.

## First fights, `campaign --minutes=8 --seed=1`

| Time | Hero | Foe | Seconds | Hits | Result |
|---|---|---|---|---|---|
| 1:26 | 2 | Field Thrall, level 2 (the lesson) | 10 | 0 | won |
| 2:18 | 4 | two Stone Brutes, level 7 | 7 | 4 | lost on purpose |
| 3:20 | 5 | two Stone Brutes, level 7 | 25 | 1 | won, hero to 13 |
| 6:13 | 15 | Ash Thrall, level 6 | 10 | 0 | won |
| 6:33 | 17 | The Cinder Warden, level 6 | 18 | 2 | won |
| 8:40 | 20 | Jamsheed, level 14 | 23 | 2 | won |

## Routes, seed 1

- `route --lose=0`: first fight is the standing Thrall at 0:37, won in 9.6 s, no hits; 0 snags.
- `route`: the same Thrall first, **lost**, because that robot stands idle; beaten in 11.7 s on the way back; 0 snags.
- `route --blade`: finds another Thrall, by the wall, won in 9.6 s; 0 snags. The standing one is a second choice for it.
- The lesson runs in that first fight and is over after it, won early or lost.

## Checks

- Pass: smoke, content lint, `duel-win`, `duel-loss`, `bosses`, `endings`, `act1`, `hints`, `gather`, `bouts`, `act2`, `act2-keep`, `act3`, `gear`, `procs`, `boss-acts`,
  `duel-group`, `duel-fit`, `duel-lock`, `tally`, `cutscene`. In `bosses` and the act checks the foes are cut to a third of their health.
- **`arms` fails**: `arms_bot.gd` line 291 expects the King at level 22 and gets 43. It is a fixed copy of the old number; left for the lead.
- `pin-content` failed before too. This work adds four differences: brute level, bonesetter level, and the brute's two `enraged_combos`, now gone.
- `pin-scenes`: byte-identical to before this work. The Thrall stands in no pinned view.
- A game with four relics was played on from a saved run: the Regent fell, and the `end_finish` film played.
- Core download: 284 bytes more (gzip).
- Not run: `budget`, the whole suite.

## Side effects to know

- A wild foe under level 10 has no enraged attacks, and one under 12 cannot bind blades: the Brute loses both, in halls and bands too.
- Old Sumi's rematches use the same rows, so they grow as much (the Abbess's first rank: 1,330 to 3,920 health; the King's
  fifth rank doubles his 4,800 again). Only the Abbess's first rank was fought here, and won; the higher ranks are untested.
- Generated gear these bosses drop is now of their new level.
