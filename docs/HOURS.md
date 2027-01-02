# The land keeps hours

The light goes by the hour, and in the five towns a few people do a job by it. Built 2 Jan 2027, desktop tier in the cel
look only; phones have none of it. The designs and the words are Claude's; the owner has not seen them.

A day is 480 seconds, as it always was (`ow.sky._day`: 0 sunrise, 0.25 noon, 0.5 sunset, 0.75 midnight).

## The light

| Hour | What it is |
|---|---|
| 0.97 to 0.03, dawn | Peach, with a low key light and long shadows |
| 0.11 to 0.43, day | Lighter and a little warmer, the moon pale |
| 0.3 | Exactly the light the game had before: the hour it begins at, and the one every pin and picture is taken at |
| 0.49 to 0.58, dusk | Vermilion, then violet |
| 0.65 to 0.9, night | Indigo; moon, 150 cut-paper stars, windows and lamps carry it. Dark, never black |

`game/land/hours_light.gd` lays each hour over what `look.gd` has just set, so regions, BOOOKINESS and the painted skies
read on through it. The tables are at its head. What the sky's reflection map is made from moves in 480 steps a day,
once a second at most.

## Who is about

| Town | Who |
|---|---|
| Ballusbag | Lanty lights the eleven lane lamps at dusk and puts them out at dawn; Norris calls the hours with his clappers; Beryl (tripe) and Our Derek (hats) open their stalls and sheet them at night; Little Edna chases Gravy the cat; Agatha sweeps at dawn; Alf and Walt sit at the fire of an evening; Barry argues with the stone fox at closing time |
| Toffley | Mrs Ormerod is first in a queue of one; Humphrey takes the air; Mr Prew hushes the night |
| Saltcote | Jonty is late; Madge counts carts; Seth guards the cloth by night |
| Howarth | Morris fetches water up; Phyllis is here for the view; Wilf waits for the ghost |
| Hawton | Ivy trains; Ned counts sheep; Big Hubert calls last orders |

Each has two to four lines, which depend on what they are at. None is a quest and nothing is for sale. Those who have
always stood in the towns stay where they are at every hour, and beside them these people have no prompt.

**The bench** (one a town, a red cloth and a pot of tea; Ballusbag's is by the fire): SIT passes the time to the next dusk
or dawn. It heals nothing and gives nothing.

## How it is built

- `game/land/play_hours.gd`, a part of `play.gd` in the land's pack. Where somebody is, is worked out from the clock alone
  (`where`), so nothing is saved and the clock may jump. A figure is made within 72 m, given back at 86, six at once at most.
- `tools/hours_plan.json` is who they are, when, where and what they say: **edit this**, then run `python3 tools/hours_ways.py`.
  It plans their lines clear of everything solid and writes `game/land/hours.json`. Run it after building in a town too.
- Stall goods, sheet, lamp, bench and cat are `tools/region_more/hours.py` (`python3 tools/region_parts.py`).
- Their clothes are other townsfolk's (`npc_*`) with another hat and other dyes, made at run time.
- By night the black shadow of a milder land's foes (heal.gd `foe`, level 1) shows its pale edge (`_sky`, `_rim`), so that it is not lost on dark
  grass; the worst level's is wider still. `--hours-shot=read1@0.75,read0@0.75` photographs foes and the ember trail at that hour.
- Robot: `--autoplay=gather --delf-test --play=hours --live=hours` (48 checks; `play-hours`). Without `--live=hours` a robot gets
  the old light and nobody. `--hours-shot=0@0.75,norris@0.7 --hours-out=/tmp/h` takes pictures.

## What the town costs to draw

Ballusbag's eleven lamps and their light are four batches (`_many`, `_light`), the townspeople are made within `SEE` and throw a shadow
within `SHADE` only, and two rules for the whole land made the room: `regions.gd` `slight` (a batch of thin things goes at about 70 m)
and `play.gd` `_small` (a single small thing goes at 80 m). Desktop, `land-village`: 576 draws without them, about 493 with them, 468 to
485 before the hours came (limit 500).
