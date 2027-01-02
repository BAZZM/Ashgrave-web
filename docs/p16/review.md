# Playtest 16 candidate: code review (d2a32bc0 against cf087fc6)

Robots on one Linux machine, native Godot without a window plus headless Chromium. No person, no Windows, no phone.
Evidence: project files `playtest-16/review/`.

## 1. The changed files

| File | Verdict |
|---|---|
| `far_mesh.gd` | ok. Packed bytes unpack to the original arrays; four near/far trips read back the same (`far_mesh_trial`). One copy at a time: `arrays` is emptied when packed, `_packed` when unpacked. Packing holds both for a moment |
| `lantern_gate.gd`, `overworld.gd` | ok. In and out twice with a trip after each, Full and Safe: HUD, land and button back, nothing left behind. Now on canvas layer 1, over the HUD; nothing of the land stands on layers 2 to 17 |
| `overworld_travel.gd` | ok. Safe: no layer before, 1 during, 0 after, four trips. Full: one kept |
| `mj_figure.gd` | ok. No second mesh: the foe's own rig is recoloured and its colours put back on dressing (46 dressed figures on Full, 30 on Safe, none still dark). Only foes went dark; hero and townsfolk never. **Left:** if an outfit never arrives the foe stays dark for good; before, the plain body came back after 6 to 20 s |
| `overworld_loot.gd` | ok (part 2). **Left:** a foe shot from afar with something in the way drops its loot on the hero's side of it, not by the body |
| `quests.gd`, `run.gd`, `world_hud.gd` | order is right; **fault fixed** (part 3). No new save key |
| `realm_barter.gd` | ok, one word |
| `tools/*_trial.gd` | all three pass. `caption_trial` warns of objects left at exit |
| `war_sealed_windows.py` | read only: it runs on Windows alone |

No `await`, no new `preload` and no new pair of scripts naming each other in the diff.

Saves: five older saves (playtest 11; camp legs 1, 3, 5; a fresh one) load the same in this build, 15 and live Build 32. Live reads what this
build writes with nothing lost; only run-out respawn timers go, as in any reload.

## 2. The Precentor's drops: no fault in the game

- 960 drops laid from every side of the throne: none inside it or a wall, all 960 picked up by walking with keys. Three real fights, 11 drops, all picked up.
- The reported case moves to (136.985, -187.965), about 1 m from the hero, so it is picked up at once.
- Why the robot stuck: a drop is taken from 1.5 m, and the robot went on walking to within 0.9 m of where it had lain. Seen again in a
  base run with everything in the bag. Fixed in `tools/play_probe/campaign.gd`; the next run had no such snag.
- Pictures `loot-behind.png`, `loot-front.png` (the drops are held there for the picture).

## 3. Captions

Full 51-minute campaign, seed 1, before and after. "Free" is waiting with the screen free to show a caption: no fight, page or film.
"Unseen" is a caption used up while a fight hid the HUD.

| | n | over 5 s | over 20 s | worst | free over 5 s | worst free | unseen |
|---|---|---|---|---|---|---|---|
| Objective, before | 35 | 8 | 1 | 24.5 | 0 | 4.9 | **7** |
| Objective, after | 33 | 13 | 1 | 24.5 | 0 | 4.9 | **0** |
| Talk, before | 34 | 24 | 1 | 23.2 | 10 | 13.4 | **12** |
| Talk, after | 34 | 33 | 19 | 93.6 | 25 | 57.1 | **0** |
| Reward | 25 / 26 | 24 / 25 | 18 / 22 | 85.1 / 115.6 | 13 / 17 | 48.1 / 57.2 | 8 / 0 |
| Quest started | 28 / 29 | 21 / 24 | 10 / 12 | 88.7 / 122.5 | 16 / 20 | 51.7 / 64.0 | 6 / 0 |
| Level | 90 / 64 | 35 / 32 | 12 / 8 | 67.9 / 45.1 | 22 / 17 | 38.1 / 13.8 | 16 / 2 |
| Skill mark | 22 / 14 | 21 / 14 | 11 / 5 | 79.1 / 46.6 | 17 / 9 | 49.3 / 31.3 | 4 / 0 |
| Bonus | 1 / 2 | 1 / 2 | 1 / 2 | 36.1 / 32.7 | 1 / 1 | 8.1 / 11.0 | 0 / 0 |
| Place found | 9 / 7 | 4 / 4 | 3 / 1 | 114.5 / 23.8 | 3 / 2 | 68.8 / 14.1 | 0 / 0 |
| Region and the rest | 132 / 97 | 97 / 67 | 49 / 37 | 95.6 / 139.6 | 76 / 62 | 112.9 / 79.7 | 24 / 1 |
| All | 378 / 308 | | 107 / 109 | | 160 / 155 | 112.9 / 79.7 | **78 / 3** |

(One side objective and one side talk line are in "All" only. A merged "Level up" line counts as no wait.)

**The real fault was not lateness.** A land fight hides the HUD, but the queue went on running behind it: 78 of 378 captions were never on
screen, among them 7 objectives and 12 story lines ("Red thread runs pillar to pillar..."). Live Build 32 has the same line of code.

Fixed: the queue stands still while the HUD is hidden (`world_hud.gd`); side quests' lines also go ahead of routine notices (`quests.gd`); a
routine notice that more than four captions have passed is let go (`run.gd`), except quest lines, rewards and unlocks. No text changed.

**The 5 s rule is met for objectives, in free time, and not for talk.** No story line waits behind a routine one that came after it, but
story lines wait for each other, and keeping them costs time: after two boss fights in a row the robot, which never stands still, read the
last throne line 94 s late, after Maren had thanked it. By the plain clock talk is later than before. The choice is late or lost.

## 4. The open war's doubled goods

- **Why.** The game puts 40 in its own bag and saves at once (`overworld_clan.gd` `move`). The host takes them out of the vault and says so within a
  tick ("clans" with `a`), at which the game forgets the order; but the host wrote to disk up to 5 s later (`SAVE_SOON`). Killed between,
  it comes back with 40 in the vault and nobody asks again. A deposit in the same gap is **lost**, not doubled.
- **Live Build 32: yes**, the same lines: `war_host.gd` 95 (save 5 s after a change), 483 to 493 (order done), 619 to 622 (told). Players cannot
  reach it from the site: the game looks for a war on the server its page came from, the site has none, and another address needs the
  desktop game's `--war-at`. Only somebody's own host is concerned.
- **Fixed** in `war_host.gd`: an open war is saved before anybody is told that goods moved. No message changed, so older games can join.
  Take 40, put 25, take 10, each with the host killed at the answer: before, bag and vault made 140, 75 and 110 of 100; after, 100 each
  time. Killed 0 to 75 ms after the order was sent and asked again: 100.
- **Left, by design.** Goods taken while the line is down, or an order still on its way when the *game* is killed, can still double: the bag is the
  player's own word. Use a sealed realm for anything that matters.

## 5. Checks

Pass: `war-cut-open` (557 s), `war-line`, `war-online`, `war-raiders`, `pin-content`, `pin-hud`, `pin-scenes`, `act1` (4 of 4), `hints`, `hunts`, `cutscene`,
`lantern-pack` (first try; it failed twice for Astra), `bosses`, `quest-save`, `load`, `smoke`, the three trials, two full campaigns without script errors. Core pack 2.71 MB of 2.75.
`pin-content` failed once on the way: a new constant in `run.gd` shows in the pin. The constant went; the pin was not touched.
Not run: `budget` in memory, `--quick`, the whole suite.

## What stands between this and going live

1. SHOULD: rebuild the packs and run `budget` and `--quick` on the fixed code; phone memory is at 115 of 116 MB.
2. SHOULD: a real phone, for an hour: memory, heat, a reload in the middle. Only a person can.
3. SHOULD: a person on Windows plays the first 15 minutes: is the next step clear, can the dark foe's blows be read.
4. SHOULD: owner's choice on story lines after back-to-back fights: late (now) or dropped once the story has moved on.
5. SHOULD: a fight between two people over a real connection.
6. CAN WAIT: routine notices still come late (30 waited over 20 s of free screen).
7. CAN WAIT: a foe whose outfit never arrives stays dark.
8. CAN WAIT: loot of a foe shot from behind cover lies on the hero's side.
9. CAN WAIT: names for the credits; the flood ending's own picture.
10. CAN WAIT: open war with strangers. Keep it to friends.

No BLOCKER found.
