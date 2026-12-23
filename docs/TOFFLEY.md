# Toffley and Baht'at Moor (the east land)

Owner, 23 Dec 2026: "expand the map and populate with new village this one can be based on ilkley". As Ballusbag is the
game's Skipton, **Toffley** (working name; the owner picks the final one) is its Ilkley, in the Medieval Ninja Magic look.

## The land (all in `game/scripts/land.gd`)

The map grows east only: `X_MAX` 220 -> 460, `X_MIN` stays -220, so no old coordinate, chunk or save moves. The east land
is x > `EAST_X` (220) and z > `EAST_Z` (-60); north of that is out of bounds. North = -z, east = +x.

- **The Wharr** (`WHARR`, `wharr_dist`): a river down from the north, past the town's north side at about z 5-20, out east.
  One bridge (`BRIDGES` last row, x 319-325, z 5-27): the three-arched packhorse bridge. Stepping stones belong near (352, 19).
- **Toffley**, region `spa`: within `SPA_R` 38 of `SPA` (330, 62), ground levelled to 1.0. The Grove (main street) is the
  road running west-east through (296,60) (330,62) (366,66); Brook Street runs north from (330,62) to the bridge.
- **Wharrdale**, region `dale`: the green valley, trees and deer, no foes.
- **Baht'at Moor**, region `moor`: south of z ~104 (`MOOR_Z`) the ground climbs 13 m over ~60 m (`moor_lift`). Heather
  purple-brown, mist, gritstone. Foes: Baht'at Ronin (`hatless`: hatless swordsmen cursed for crossing the moor without a hat)
  and Moor Slinger (`slinger`).
- Roads: from the Delf road's end (126,-14) east to Toffley and on up to the Cow and Calf; Brook Street over the bridge to
  Verbeia's altar; a path from town past the baths up to the stone circle.

## Places (`Land.PLACES`, ids fixed)

| id | what | where |
|---|---|---|
| teahouse (cooking station), hetty (npc) | Hetty's Fancies, the tea house on the Grove (after Bettys) | (342,54) |
| maryjane (npc) | Mary Jane, courting on the green, whose lad went up the moor baht 'at | (316,70) |
| manor (spot) | Olicana Manor: the manor house on the old fort's banks | (306,40) |
| crosses (spot) | three carved stone crosses in the shrine yard (All Saints') | (340,36) |
| verbeia (spot) | altar of Verbeia, the river's goddess, north bank | (334,-34) |
| baths (brazier = rest point), butterfield (npc) | Whitewell Baths: a white bathhouse with a plunge pool on the moor's edge (White Wells) | (318,126) |
| cowcalf (spot), wesley (npc) | The Cow and Calf: a great crag (the Cow) and a split-off boulder (the Calf), climbable | (392,138) |
| tarn (spot) | a small round pond on the moor's shelf | (292,140) |
| badger, nebstone, pancake (spots) | cup-and-ring carved stones (rings glow spirit jade) | moor |
| apostles (spot) | The Twelve Gobshites: a ring of twelve standing stones on the top | (346,180) |
| skirtful (spot), missus (npc) | a cairn of dropped boulders; Rombald's Missus, the giant's wife, sat by it | (420,176) |

## Tuning Rombald

Every number is in the one `quest.rombald` row of `game/data/foes.json`: `max_hp` (how long), `damage` (each blow is this
times the multiple in `combos` / `enraged`), `level` (shown on the prompt), and in `stats` `speed`, `idle_gap` (pause
between combos), `winded_time` (your opening) and `break_per_parry` (lower: more parries to break him). After a change,
`node tools/check.js toff-quests` prints the bot's fight time and health left (`TOFFQ duel rombald`). The bot parries far
better than a player does, so it winning cleanly does not mean the fight is easy.

## Story hooks

The giant Rombald ran from his Missus across the moor, stamped on the crag and split the Calf from the Cow; she dropped
her skirtful of stones chasing him. The moor curses anyone who crosses it baht 'at (without a hat): catch your death,
get buried, worms eat thee, ducks eat worms, folk eat ducks. Butterfield sells the cold-water cure. The carved rings are old magic.

New characters talk northern (Yorkshire) chav slang, crude, swearing allowed, mixed with epic mythic lore. Currency is garlic.

## Look

Medieval Ninja Magic: ink #0D0F1A, indigo #2C3557, slate #69768F, paper #EFE7D2, pine #43654C, vermilion #D23A2A (about
10%, and a red rope marks a climbable route), brass #D9A441, lantern amber #FFB347, spirit jade #3FE0B0 for magic only.
Tiled ninja roofs, bonsai pines, mist, paper charms. No diamonds or kites, no torn hems, closed ink line.

## Who builds what

`overworld_toff.gd` (lazy, `STEP_TOFF` in `overworld_terrain.gd`): everything that stands in the east land. Its `open(p)`
keeps the land's scatter off what it builds.

**The models (desktop tier).** The Cow, the Calf, loose boulders, two gates and the pines are Blender models: sources
`docs/art-to-3d/modular/oni/{rock,gate,pine}_*.glb`, copied to `assets_src/desk/toff/` (git-ignored) and imported with
`tools/import_assets.py --godot PATH` to `game/desk/toff/`, so they ship in the desktop add-on. `game/desk/toff_models.gd` (also in the
add-on, asked for with `Run.desk`) places them, colours them by their parts' material names, and holds the ledges a body stands on
(`COW`, `CALF`: boxes in each model's frame, within 0.35 m of its shelves). The phone tier, and a desktop without the add-on, keeps
`overworld_toff.gd`'s boxes with their own ledges. The Cow's sheer face looks north; the ways up are the big boulder at its west end, the
east end's shelf, and a stride from the hill behind. If a model changes, read its shelves again.

**The village's models** (`toff_*`, the same route): the tea house, the bathhouse and the packhorse bridge stand in place of the
boxes at the same spots; the bandstand is on the green (311.6, 74), its floor 0.6 m up over three steps; three cottages stand at
(300,104), (372,100) and (363.6,94), a lantern gate at (320.9,104) below the baths' torii, two signposts, four tubs, two steam lids; the three
carved stones are one ring stone at three sizes, the Pancake pressed flat on its two boulders. `toff_models.gd` holds their spots, colours
(`TOWN`) and solids, and `open` keeps scatter, props and kerbs off them. Lanterns and lit panes go in one glowing mesh a chunk. The bridge
keeps `overworld_toff.gd`'s own solids; its two north posts are drawn up out of the bank, which stands higher than the deck.

Pictures and climbs (`toff_bot.gd`): `node tools/check.js --probe "--autoplay=gather --delf-test --toff-shot=N" --viewport=1280x720
--shots=DIR` holds one view: 0 the Grove, 1 tea house, 2 town, 3 bridge, 4 stepping stones, 5 manor, 6 crosses, 7 baths, 8 Cow and
Calf, 9 the Cow, 10 the Twelve, 11 cairn, 12 Badger, 13 Neb, 14 Pancake, 15 Tarn, 16 Verbeia, 17 the green, 18 and 19 cottages, 20 lantern gate, 21 the crossroads, 22 from above. `--toff-test` in its
place climbs the Cow, walks the roads, bridge and stones, and checks that every place's prompt comes up (`TOFF <name> ok=`).

The quests (`toffq_bot.gd`, check `toff-quests`, not in the quick tier): all five played on the Act 2 test save on both
tiers, the roads walked and every duel fought with nothing trimmed; only the materials asked for are granted.
