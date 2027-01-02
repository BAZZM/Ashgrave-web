# Happenings by the road

Now and then, while the hero walks the land, something is going on near a road. It can be helped with the hands and
feet, and then the place changes for good. Built 2 Jan 2027 as phase 4's task F3-3. The designs are Claude's; the owner
has not seen them. Desktop tier, in the land's pack.

| id | Where | Sign from afar | What the player does | What it leaves (first, second) | Use |
|---|---|---|---|---|---|
| `cart` | East road outside Toffley (216, 57) | Birds circling | Fetch the wheel from over the road, then stand in the mark and hold the cart up while it goes on | Percy's stall; a roofed shop | A bag of the day's goods, 30 garlic, once a day |
| `boats` | The river (69, -32) | Paper lanterns rising | Hop out on the stones and be by the lit boats as they pass | The stones stay, a dry way over; a lit landing | A crossing |
| `fire` | The farm by (64, 108) | Smoke | Carry the bucket from the paddy to each flame; a jump or a sprint spills it | A fire bell; a bell tower | Ring it once a day: the next happening begins and the map is pinned |
| `troupe` | East country (309, 97) | A red kite | Jump for three blown-away cloths | A puppet booth; a roofed theatre, playing at dusk | Watching gives Magic, once a day |
| `toll` | The canal (-96, 74) | A red flag on a pole | Carry the planks out, one at a time, and lay them; a jump drops one | A plank bridge; a roofed bridge | A crossing, and half the toll (25 or 50) once a day |
| `fox` | North-east country (272, -150) | Green sparks | Follow the prints, creep up only while it looks away, lead it home | Its plinth; a shrine, and the fox goes round of a night | A gift once a day |
| `parade` | West road (-109, 14), night only | Small lights low down | Bring a candle's flame to the lantern that has gone out; a run or a jump blows it out | Three little lanterns walk that road every night; seven | Walk with them: 30 or 60 once a night |
| `rope` | Howarth (328, 252) | A red flag on a pole | Tug of war over a wall with a side nobody has seen: one step back while the rope sags, stand still while it is tight | The score on a board and what came over; benches for the away side | One pull a day: 30 or 60 garlic in a sock |
| `cheese` | The Three Nabs (574, 252) | A red kite | Step in front of the runaway cheese at the last moment; it turns round for anybody it sees waiting, and goes faster after every stop | The cheese under an awning; a shop with the cheese on its roof | A cheese pie a day, two at the second stage |

Each pays 180 to 280 garlic and some of a skill. The second time is the same job made harder, and gives the second stage.

## Rules

- One at a time. The first after 6 minutes of play, then every 12 to 18 (`FIRST`, `EVERY`), only within `SEEN` (150 m)
  of the hero, those helped least first. Never in a duel, in a raid, on a clan's or a home's ground, or before
  `tutorial_done`.
- Left alone for 5 minutes, or walked away from, it ends, leaves a small trace (a wheel, a sign saying BRIDGE (SOON)) and may come
  again after half an hour by the clock.
- One caption when the hero comes near; the rest is said only when something is done. The people it leaves have a few lines each.
- A place is made within 72 m and freed past 96 m. At most one person and the hero's own find are rigged at once.

## Files

- `game/land/play_doings.gd`: the table of places (`SITES`), the clock, the save. A part of `play.gd`.
- `game/land/doing.gd`: one place; `_<id>_on`, `_<id>_left` and `_<id>_step` for each, and all the words.
- `tools/region_more/doings.py` draws the eighteen pieces and writes `game/land/doings.json`: how to draw each one, not its
  triangles, a sixth of the bytes. `game/land/doing_parts.gd` draws them in the game. Run the tool after a change; `--sheet` for a picture.
- `regions.gd` keeps trees off the places.

Save: `doings`, `{id: {stage, n, last, day}}` (`day`: when its daily use was last had).

## Trying it

`--doing=fox` begins one at once, `--doing=fox:2` shows what it leaves, `--doing=fox:-1` the trace of one let go. Robot:

```bash
python3 tools/land_native.py run --until="PLAY done" --timeout=280 -- --autoplay=gather --delf-test --play=doings --live=doings
```

`--play-only=fox,clock` does some of it; `--play-shot=NAME` holds a picture (`DOING_PICS`). Browser check: `play-doings`.
