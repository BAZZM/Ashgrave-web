# Howarth Edge

The area south of Baht'at Moor (24 Dec 2026). Haworth and the Brontë moors, in the game's own voice: a steep street of
gritstone cottages, a parsonage with three sisters who write under men's names, their brother at the Black Bull, and a
moor that the weather owns. People, foes and quests are in `docs/HOWARTH_CONTENT.md`.

It is the one area with **no climb and no boss**. What it has instead is the Wuthering.

## The land

- Region `edge`: x 220 to 500, z 214 to 340. The map's south edge moves for this strip only: `Land.Z_FAR` (340) and
  `Land.EDGE_X` (500). `Land.Z_MAX` stays 200, because War mode seeds its field with it.
- The moor top carries on south from Baht'at Moor at the same height, then falls to the valley (`Land.edge_drop`). The
  village `Land.HOWARTH` stands on the fall: the street runs from `STREET_TOP` down to `STREET_END`.
- The road goes on from the Cow and Calf road's end, round the east end of the rocks, over the moor top and down the street.
- Top Withens (`Land.WITHENS`), the ruined farm, stands on a level pad far out on the moor to the east.
- `overworld_edge.gd` (in the east's pack, `STEP_EDGE` 43) builds the cottages, the parsonage and its window, the
  chapel, the Black Bull, the posts, the lanterns and the ruin.

## The Wuthering

- Out on the moor the mist is thick: the land a few strides off, the sky and the corner map all go
  (`look.gd` `_a_mist`, `world_hud_mini.gd` `shown`).
- Ten stone lanterns (`Land.LAMPS`) stand between the head of the street and Top Withens. Walking up to one lights it
  for good (save key `edge_lamps`). Within `Land.LAMP_R` of a lit lantern the mist draws back; lit lanterns overlap, so
  a lit row is a clear way (`Land.edge_lit`).
- The hounds of the moor (gytrash, barguest) do not chase a hero who stands in a lantern's light
  (`overworld_interact.gd`, `lamplit`).
- The village, the fall below it and Top Withens' yard are always clear.

## The walk home

`edge_walk.gd` (a node the builder adds once). In the quest Let Me In, Cath waits at Top Withens. She follows the
hero at a run's pace; a sprint leaves her behind. If she is out of the light for `DARK_S` seconds, or the hero gets
`LOST_FAR` away, she is lost and goes back to the last lit lantern she passed. At the parsonage window the quest gives
its choice: let her in, or leave her at the glass.

Two step kinds were added for it (`docs/CONTENT_DATA.md`): `lamps` (so many lanterns lit) and `escort` (seen to a place).

## Checks

- `node tools/check.js edge`: every lantern, the lit way, the mist off it, Cath waiting, following, lost, found and
  home, the roads and places (28 lines). Also runs `edge-quests`: the quest robot on the oil, hounds and Black Bull quests.
- Pictures: `--probe "--autoplay=gather --delf-test --edge-shot=0..8 --edge-lit=N --booky=2"`.

## Open

- The cottages and the ruin are code shapes; Blender pieces could replace them on the desktop tier.
- Names are working names.
