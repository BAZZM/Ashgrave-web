# Brimstone Rocks

Fourth place of the east land (after `docs/TOFFLEY.md`, `docs/STRID.md`, `docs/SALTCOTE.md`): the game's Brimham Rocks, in
the Medieval Ninja Magic look. Built 23 Dec 2026 by the thread "Build new map areas" on the owner's word that new maps get
their own threads and that building should not wait. People, foes and quests are in `docs/BRIMSTONE_CONTENT.md`.

Where: new land east of `Land.BRIM_X` (460). The map's east edge (`Land.X_MAX`) moved from 460 to 620; nothing that existed
moved. Region `brim`, from z -60 to 200. The Wharr now bends south round the rocks along the moor's foot and leaves by the
east edge. The towers stand on level ground (`BRIM_Y`) within `BRIM_R` 46 of `BRIM` (540,-4).

What it is for: the first region that is mostly vertical. The Cow and Calf, the Delf and the Strid each teach one jump; here
the jumps are strung into a road. Foes are level 20 to 22, the boss 25: after the Strid Woods and Rombald.

## The real place, bent

Brimham Rocks: gritstone worn into towers that balance on thin necks, each with a name (the Idol, the Dancing Bear, the
Eagle, the Turtle, the Cannon, the Druid's Writing Desk). Here: the same towers as holy rocks of crow-masked mountain
ninja. The Idol wears a straw rope with paper streamers and a red gate on its top. Hermits write brush charms at the
Writing Desk. The springs are brimstone: milky pools with yellow crusted rims whose water turns what is hung over them to
stone (Mother Shipton's well, from nearby Knaresborough).

## Layout (`overworld_brim.gd`, numbers from `Land.BRIM`)

- The Crow Road, `TOWERS` in order: the Anvil (2.8), the Turtle (5.6), the Crow's rock (8.4), a flat jump to the Cannon
  (8.4), a double jump to the Bear (13.2), the rope bridge to the Eagle (13.2), then the Shoulder (15.8) and the Idol (18).
  Red rope hangs where each climb begins (`ROPES`). A tower with a cap is three solids (foot, neck, cap): a body walks
  under the cap. The Cannon is a lintel on two legs and is walked through.
- Caches: on the Eagle's perch (16), on the Idol, and on the Needle (9.6), which only a sprint jump from the north reaches.
- The Dancing Bear stands on open ground under the Idol's south side while his quest is on (`foes.json`).
- The camp (`desk`, `brim_fire`, Brother Scrawl, Crag Nipper) is at the west end where the crag road from Saltcote
  arrives; the springs and Mam Shipton are south of the towers, on a path from the camp.
- The level ground is strewn by this file alone (`open`); outside it the land's own scatter (`TABLES` `brim`) runs.

Both tiers get the same shapes and solids: one mesh a chunk. Sky: `sky_meadow`, shared with Wharrdale (a new sky file
beside an old region costs 8 MB at the old stop).

## Checks and pictures

- `node tools/check.js brim`: every jump of the road in order, the bridge, the three caches, the Needle by sprint and not
  without, the Cannon's bore, the boss's ground, both roads, every place (28 lines), and the camera's view of the towers.
- `node tools/check.js brim-quests`: the four quests walked and the Bear fought on the Act 2 test save.
- Pictures: `node tools/check.js --probe "--autoplay=gather --delf-test --brim-shot=N" --viewport=1280x720 --shots=DIR`:
  0 road, 1 idol, 2 crow road, 3 top, 4 camp, 5 springs, 6 from above, 7 cannon, 8 from the west.

## Open

- The climb is not proved by a quest: no step kind tests an opened chest. `brim_road` asks for the Needle and the Idol on foot.
- People and foes stand on fallback bodies; outfits are for the cast pipeline (`tools/tailor_import.py`).
- No Blender-drawn rocks yet: the towers are `overworld_toff.gd`'s `_mass`. Desktop pieces can replace them one for one.
- Names are working names for the owner to judge.
