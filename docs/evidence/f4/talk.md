# Talk scenes and the last fights (F4-3)

Robots on one busy Linux machine, native release template with no window. No person, no phone.

## Part A: the story's slip

What the story says has a place of its own. `Run.tale` holds it; the HUD's slip shows the first three lines at once (two on a phone, and never
more than about 330 or 220 characters), the one to read first at the top and the brightest. A line leaves after 1 s and a sixteenth of a second a
character, and the next comes in at the foot. It stays in `Run.tale` until then, so a fight, a page, a film or a change of scene loses nothing.

- E (X on a pad), Enter or a click or tap on the slip moves it on. The key does so only when nothing stands near to act on; "E go on" shows when it will.
- Objectives and notices keep `Run.captions` and the old place. While the story speaks they stand small under the buttons.
- No save key. `world_hud.gd` `told`, `turn_tale`; `world_hud_explore.gd` `turns`, `_draw_tale`; `quests.gd` `_queue_goal`, `hurry`.

`play_probe.py campaign --start=act3 --minutes=40 --seed=1 --lose=0`, one run each on the base f5e0e6df and after. Seconds waited; "free" is
with no fight, page or film in the way.

| | n | over 5 | over 20 | worst | free over 5 | worst free |
|---|---|---|---|---|---|---|
| Talk, before | 18 | 16 | 13 | 258 | 12 | **51.7** |
| Talk, after | 21 | 4 | 1 | 37.9 | 4 | **15.8** |
| Objective | 16 / 18 | 4 / 4 | 1 / 1 | 23.1 / 23.1 | 0 / 0 | 3.4 / 3.4 |
| Reward | 10 / 14 | 10 / 13 | 8 / 7 | 218 / 75 | 6 / 8 | 58.2 / 22.8 |
| Quest started | 11 / 15 | 11 / 14 | 7 / 8 | 225 / 68 | 10 / 13 | 65.1 / 29.7 |
| Level | 16 / 23 | 9 / 4 | 3 / 1 | 86 / 73 | 7 / 1 | 10.0 / 12.5 |
| Other | 40 / 70 | 31 / 56 | 22 / 34 | 214 / 107 | 27 / 44 | 54.6 / 20.9 |

The plain waits before are long because that run shared the machine with more; the free ones are game time.

The scene after the King (free seconds waited): bowl 20.7 -> 0, throne 35.0 -> 7.3, ribs 45.8 -> 7.7, "Is that him?" 51.7 -> 15.8. The four lines
still over 5 s (these three and Jamsheed's last, 6.6) wait only for earlier lines of the same quest to be read: nothing else is ever ahead of them,
and the robot never presses E. Read strictly, by quest step, the King's two lines wait for the Precentor's four.
Time on the screen: before, 6 of 18 lines passed at over 27 characters a second (pages and fights ate their time); after, none at over 15.

`caption_trial` 19 of 19. `pin-hud` passes unchanged. In a scripted window, E beside Maren opens her talk and leaves the slip; E alone turns it.
Pictures: project files `phase-04/f4/F4-3/` (`worst`, `short`, `prompt` at 1280x720; `touch-worst` at 844x390).

## Part B: the last stair

After any fight on the fifth stair but the last one, a hero with fewer than two flasks finds them made up to two: "Flasks stand on the last step,
tied with hearth twine. You go on with two. Nobody waited to be thanked." Nobody is named, since Maren does not come back from one of the
endings. One rule in `world.gd` `duel_done`, on a first try and a retry alike; a hero with two or more sees nothing. No foe's numbers changed.

`play_probe.py campaign --resume=... --lose=0`, clumsy is d8's `--miss=0.6 --fumble`, clean is the default 0.1. From d8's `clumsy-seed3` save (combat
48, inside the fifth stair, one defeat behind it) with three flasks. Flasks are those held as the last fight begins. One seed does not
repeat exactly: the default mode's timing follows the machine.

| | Runs | Flasks held | First fight won | Won within two |
|---|---|---|---|---|
| Regent, clumsy, before | 13 (seeds 1-10; 2, 7, 9 twice) | 1, 1, 1, 1, others 2-3 | 10 of 13 | not followed up |
| Regent, clumsy, after | 10 | 2-3 | 9 of 10 | 10 of 10 |
| Regent, clean, before / after | 3 / 3 | 3 / 3 | 3 / 3 | |
| Usurper King, clumsy, after | 5 | 2-3 | 4 of 5 | 5 of 5 |
| Usurper King, clean, after | 3 | 3 | 3 of 3 | |

- Regent clumsy wins after: 44-58 s, 4-18 hits, 50-229% health lost. Clean: 40, 35, 49 s and 0-24% before; 55, 45, 37 s and 42-62% after. No clean run was ever
  short of two flasks, so the rule never acted in one: that difference is the dice.
- Starting from one flask the robot won 2 of 4 before. After, the guards left it with one in 2 of 10 runs: with the twine flasks one won, and one lost and won the retry with three.
- The hearth, the smith and the brazier by the fifth stair's entrance still refill flasks as before.

### The Usurper King

Fought in the real tower with the save flag `throne`, in loop 1 (taking the throne starts a new loop, so he has 30% more health and 12% more damage than the
Regent at first meeting). Clumsy: 51-63 s, 11-17 hits, 142-225% lost. Clean: 41-54 s, 4-6 hits, 60-93% lost, no or one flask drunk.
Every win: VICTORY page, film `end_finish` (22 s, both lines), the end card, both closing lines on the slip, Who Pays opening and played to the end of Act 3.
Loot on every win: an Oathkeeper, a piece or two of his pool and generated arms. Clean runs were stopped before Who Pays ended. No script error, no fault found.

Not done: the climb to him through stairs one to four of the new loop, and his throne and sluice choices (`endings` covers those for the last guardian).
To decide: the `throne` flag stays after he is beaten, so he, not the Regent, holds the stair in every later loop.
Seen twice on the way home, with the base's own land code: the robot walking north-west from Baht'at Moor to Ballusbag stuck at (290, 134) for 150 s a go.
