# Named bands

Six bands of three stand at their own camps on the land, one in each of the first six regions. Each has a name, a
banner, a sign, things to say and a way of fighting together. They are the group fights of `docs/GROUP_FIGHTS.md`
with a face on: nothing in the conductor changed for them.

Desktop tier only. Everything is in the land's pack (`game/land/bands.gd`, `game/land/bands.json`), so the phone tier
and the core pack pay nothing; a phone sees no camps.

| Band | Where | Who | How they fight |
|---|---|---|---|
| The After-You Brothers | Pale Acres (-6, -102) | Aldous, Barnaby, Little Clive | One at a time, wide gaps, three blows then a breather. A gentle first band. Play: `after_you`. |
| The Gibbet Wood Players | Gibbet Wood (-200, -150) | Sir Fenwick, Maud the Prompter, Pip | Slow, loud and hard: long wind-ups, heavy blows. Plays: `big_speech`, `exit_pursued`. |
| The Mire Book Club | Mirefen (-90, 190) | Mr Pollard, Chairwoman Agnes, Quiet Dot | Hexes first: a veil or a bind, then the cut. Plays: `no_spoilers`, `chapter_nine`. |
| Delf Local 44 | The Delf (120, 30) | Shop Steward Brakes, Big Nev, Joan | Three fast beats together, then a long tea break. Play: `one_out_all_out`. |
| The Unaccompanied | Kingsrubble (190, -170) | Brother Bass, Sister Descant, Mother Alto | A steady metronome of eight beats with short rests. Plays: `round`, `amen`. |
| The Ember Inspectorate | Ashlands (-18, -132) | Inspector Cole, Under-Clerk Vane, Stamper Ashby | One flask per visitor; a block earns a written warning (no blocking for 5 s; parry and dodge still answer everything). Plays: `red_tape`, `form_44`. |

## How it works

- `bands.gd build` is called as a chunk is finished (`overworld_terrain.gd`, when `Run.Quality.land()`). It stands the
  camp (banner with the band's crest, sign, prop, a stash chest that is opened once a save) and three ordinary land
  foes with the keys `band` and `seat`. Their `biome` is `band`, whose calm is 3: they never chase, and the player
  picks the fight with FIGHT. The camp gives each a back flag, turns them to a visitor and hails one on the caption strip.
- `bands.gd fight` is called from `overworld_duels.gd` when the foe asked has `band`: the fight is the whole band and
  nobody else, with the members' names, `tough` on their health, the band's `laws` (any `Tune.GROUP` name) and its own
  set plays in `Duel.laws.plays` (read by `duel_roles.gd`; `also` adds plays of `groups.json` by name).
- `Voice` rides in the duel: the band's name as it opens, then lines on a paper slip over whoever speaks, for a play
  starting, a parry, a hit, a chant, a chant broken, a member down, the last one standing, a rest and the end. Lines
  wait 3.2 s on each other; the ones that matter (a play, a fall) are always said. `warn` is a band's own rule.
- Beating a band pays `bounty` garlic and it is back after `respawn_min` minutes, with its `again` line.

## Adding one

A row in `bands.json`: `at` (keep clear of the high places and hall doors), `who` (three foes of `foes.json` `wild`,
the first leads), `laws`, `plays`, `lines`, a `crest` and a `prop` (both drawn in `bands.gd`; add a branch for a new one).

## Testing

`--autoplay=gather --band=<id>` stands the hero at the camp and starts the fight; `BAND <id> result=...` says how it
went. `--autoplay=gather --band-look=<id>` only looks at the camp, with its own camera.

## Cost

A camp is one drawn mesh and each back flag is one (`bands.gd fuse`: every box and round baked together, colours in
the corners), the flags without shadows. A band's members stay out of other foes' fights (`overworld_duels.gd`).
The budget check reads a band fight at the stop `duel-band` (the Brothers at their camp, desktop tier;
`soak_bot.gd`): 485 draws and 68.7 MB of video memory on 28 Dec 2026 while the camp stood at (-20, -85), near enough to Ballusbag that the
fight held the town's chunks as well; at (-6, -102) it reads 63.6 MB, as a single land duel there does (63.0 to 63.9).
A camp wants 40 m or more between it and a town.
`--band=<id>` prints `BANDCOST <id> draws=...` through the fight; `--band-sign=<id>` looks at the camp's board.
No wild foe is put within 22 m of a camp (`bands.gd` `CLEAR`): a pack 11 m from the Brothers caught the hero before the
band did. The stop's readings so far (28 Dec 2026, desktop, limit 500 draws): 417 and 418 were taken after the band had
fallen (the fight was still open, its foes gone) and are not a band fight's; 531 is the whole band fighting; 697 to 782
were read on another machine, the higher with that pack still there. The survey now waits until all three are dressed
before it starts (a fight takes only those who are, and the rest stand by). The count moves with what the fight's camera
looks at: each foe's weapon is 12 draws and a shield 8 (two a surface in the cel look), and the Inspectorate's camp is
30 m behind the Brothers'. Not settled: a ceiling of its own for this stop, or fewer surfaces on foes' weapons.
