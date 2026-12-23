# Saltcote, the mill town

Third place of the east land (after `docs/TOFFLEY.md` and `docs/STRID.md`): the game's Saltaire, a model mill town, in
the Medieval Ninja Magic look. Owner, 23 Dec 2026: "dont let the playtest block development".

Where: Wharrdale's north bank, level ground (1.1) within `SALT_R` 28 of `SALT` (406,-22), on new land only (no old
ground or player's homestead is touched). No region of its own: it stays `dale`. The Wharr runs past its south side at
about z 10 to 14; the in-bounds land ends at z -60 to the north.

What it is for: the east's workshop town. Toffley has only a tea house; here every craft has a station in one yard,
with a fence to sell to and a rest fire to travel to, so a player working the moor and the Strid need not walk back to
Ballusbag.

## The real place, bent

Saltaire: one vast mill by the river with a tall square chimney like an Italian bell tower, and a tidy grid of
identical workers' terraces laid out by the mill owner, Sir Titus Salt, who allowed no pubs. Here: a great mill with a
tiled multi-tier roof and a tall pagoda-like chimney, a waterwheel and weir on the Wharr, and strict rows of identical
tiled houses, lantern-lit, far too tidy. The owner bans ale; the workers brew in secret.

## Layout (`Land.PLACES`, ids fixed)

- Road: from Verbeia's altar (328,-28) east along the bank to (380,-22), the main street to the centre (406,-22), then
  south to the mill gate (406,-4).
- `mill` (spot) Saltcote Mill (406,0): the big building, long side along the river, about 34 x 12 m, 12 m high, chimney
  beside it about 22 m tall. Between the mill and the main street is the mill yard.
- In the yard: `salt_fire` rest fire (410,-16), `salt_anvil` Mill Forge (394,-12), `salt_vats` Dye Vats (418,-10) with
  coloured cloth drying on lines (indigo, a little vermilion), `titus` Titus Brass (402,-10), `nell` Nell the Dyer (415,-13).
- North of the main street: the rows. `salt_store` The Tally Shop (398,-26), `salt_range` Canteen Range (392,-32),
  `salt_bench` Bobbin Bench (420,-26), `baz` Shuttle Baz (414,-30); three or four straight identical terraces running
  east-west between z -34 and -48.
- `weir` (spot) The Weir (388,4): a stone weir across the Wharr with a waterwheel on the mill's west end.

New characters talk northern (Yorkshire) chav slang, crude, swearing allowed, mixed with epic mythic lore. Currency is garlic.

## Look

Ink #0D0F1A, indigo #2C3557, slate #69768F, paper #EFE7D2, pine #43654C, vermilion #D23A2A (about 10%), brass #D9A441,
lantern amber #FFB347, spirit jade #3FE0B0 for magic only. No diamonds or kites, no torn hems, closed ink line.

## Who builds what

`overworld_salt.gd` (lazy, `STEP_SALT` in `overworld_terrain.gd`): everything that stands in the town; `open(p)` keeps
the land's scatter off it.

The mill is x 392 to 424, z -6.6 to 4: the road goes into it by a passage through its middle (the `mill` place is inside) and out
to a quay on the river. The chimney is east of it, the wheelhouse and wheel on its south-west corner. The weir's sill is a dry
way over the river. Three rows of four and four identical houses stand at z -35, -42.4 and -49.8; the last row's two west plots
are left out, where the workers keep their still.

Pictures and walks (`salt_bot.gd`, called from `delf_bot.gd`): `node tools/check.js --probe "--autoplay=gather --delf-test
--salt-shot=N" --viewport=1280x720 --shots=DIR`: 0 the mill, 1 from the river, 2 yard, 3 forge, 4 rows, 5 a lane, 6 and 7 the
weir, 8 main street, 9 the Tally Shop, 10 mill gate, 11 from above, 12 the centre, 13 chimney. `--salt-test` in its place walks the
road, the passage, the lanes and the weir and looks at every place (`SALT <name> ok=`, 23 of them, then `SALT done`).
## Quests (`game/data/quests_salt.json`)

Open like the Strid's: `a1_stair` and any one Toffley quest. No Ale in Saltcote (Titus: the weir, Baz, then grass him up,
+200 garlic, or keep quiet, +2 tonic; `quests.gd` `act`), Three Colours (Nell: bogroot, marigold, pine logs), Secret Brew
(Baz: cooked trout and meat), A Day's Graft (Titus: nails, rivets, arrows; pays garlic and the Soot Robe). Check:
`node tools/check.js salt-quests` (`toffq_bot.gd`, `--questbot=salt`).
