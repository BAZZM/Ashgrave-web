# Playtest 13: the road past the red gate

Pictures and logs: project files, `playtest-13/road/` (`*_before.png`, `*_after.png`, `sheet_desk.png`; `r*.log` and `b*.log` are the route runs). All but `5_foes` use the play camera.

## Changed

- **Road, desktop** (`ground_ink.gd`). Country roads are drawn trodden pale, with two dark ruts and a dark verge. On pale land (Malhollow) they stay darker than the ground. This is the shared ground shader, so every region's roads change; the Pale Acres, Gibbet Wood, the Delf and Malhollow were looked at, the others were not.
- **Waystones, desktop** (`heal.gd`, `KERBS`). Low limewashed stones on both sides of the tower road, from z -45 to about -194. They have no solid, so nobody can snag on one, and they are merged into the chunk's existing wayside mesh where it has one.
- **Wild foes, desktop** (`heal.gd`). The ink shadow was near black and swallowed a dark foe. It is now a muted pale violet with a thin dark core. Its size still says how soon the foe attacks. The core is one more draw for each foe that has a shadow.
- **Phone HUD** (`world_hud_explore.gd`). The ember arrow was drawn over the stick and beside or over DASH. It now keeps clear of both and is a third larger. The ember line is size 17 instead of 15, scaled from a glyph size the phone already holds.

Phone road and foes were left alone: the pale road band and the Thrall's bone limbs already read there.

## The ore's way home (The Maker's Mark, phone, 3 ember ore in the bag)

The line says "Bring Brannoc 3 ember ore / 130 m west", embers lead along the road and through the gate, and the map shows the trail. It can be followed. This was judged from four stills on a made-up save, not walked.

## Plain route, level 2 against a level 12 Stone Brute

No foe was touched. In the three plain route runs the first fight was the level 22 Pyre Guard at the tower (the robot loses it on purpose); two Stone Brutes on the Delf road came second. The Brutes are large, seen from over 20 m, and named "Stone Brute Lv 12" in red inside 22 m, before they notice the hero. So the danger is told, but only by red text and size: nothing says "turn back", and the two names print over each other.

## Checks

- Pass: smoke, load, gather, hints, view, elflamps, hall-find, pin-hud (identical), budget's download part (core 2.72 of 2.75 MB, land 1.31 of 1.50).
- Route, seeds 1 to 3, with and without First Blade: 0 snags in 6 runs. Run before the last colour changes, which touch no solid.
- **`pin-scenes` fails; pins not touched.** Costs are the known ones: Hearthvale `mesh_objects` 254 to 256, `nodes` 824 to 827; Greywood 235 to 237, 776 to 778. New in `look`: the ground shader's hash in both scenes, and in Greywood one wayside mesh that now holds waystones (v1419 to v2553).
- Not run: the memory budget, frame timing.

## Still wrong

- A Stone Brute on the Delf's pale stone stood out more at 20 m with the old black shadow. It is still readable, but that is the price of the Thrall's gain.
- At about 13 m the Thrall is clearer, not striking: its legs still sit close to the ground's tone.
- In deep shadow the waystones show as outlines only, and the road is a modest step lighter than the field.
- Phone: the place, purse and quest lines are small at 844x390, and the longer ember line runs past its ink plate. Embers straight ahead hide behind the hero. Both want a layout change.
