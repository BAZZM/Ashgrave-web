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
