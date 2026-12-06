# Content as data (`game/data/`, lane E1, 3 Dec 2026)

Items, crafting, skills, foes and quests are JSON files in `game/data/`. `tools/build.py` packs them with the
rest of `game/`, and `game/scripts/content.gd` (`Content`) reads each one once, on first use, straight from the
pack with `FileAccess`. No Godot editor or import step is involved. To change content, edit the file, then
`python3 tools/content_lint.py`, `python3 tools/build.py` and the checks.

The game's behaviour did not change in the move: `tools/pins/content.json` is byte for byte what it was.

## The files

| File | Holds | Handed out by |
|---|---|---|
| `items.json` | `slots`, `starting` kit, `weapons`, `armour` (helms, armour, shields, rings), `ranged`, `spells`, `sets`, `element_colors`, `upgrade_max`, `flask_price`, `max_flasks`, weapon `families`, and `hero_look` (what each item changes on the hero) | `Items.WEAPONS`, `Items.ARMOUR`, ... , `Items.hero_look()` |
| `crafting.json` | `materials` (name, sell price, `meal` healing), `tool_names`, `recipes` | `Craft.MATS`, `Craft.TOOL_NAMES`, `Craft.RECIPES` |
| `skills.json` | `skills`, the `combat` five, `max_level`, `xp_curve`, `perks` | `Craft.SKILLS`, `Craft.COMBAT`, `Craft.MAX_LEVEL`, `Craft.xp_for()`, `Craft.PERKS` |
| `foes.json` | `tower` (archetypes with their attack patterns; loop, tier, elite and lesser scaling), `wild` (the land's foes), `wild_rules`, `ranged` (archer and caster) | `EnemyDef.make_for()`, `make_encounter()`, `make_wild()`, `Land.FOES`, `Tiers.LESSER_NAMES` |
| `quests.json` | `npcs` (display names), `main` (the main line, for the tracker), `small_talk` | `Quests.NPCS`, `Quests.MAIN`, `Quests.SMALL_TALK` |
| `quests_core.json`, `quests_act1.json`, `quests_act2.json`, `quests_side.json` | `quests` (schema: `STORY_BIBLE.md` section 9), and for the acts and side quests `lore`, `barks`, `idle` | `Quests.QUESTS` (the four merged, in that order), `Story.Act1`, `Story.Act2`, `Story.Side` |
| `art.json` | Which 2D icon and rarity frame each item, material and the flask shows: `icons`, `rarities` | `art.gd` (`Art.icon()`, `Art.frame()`); section "Item art" below |
| `rig.json` (test packs only: `tools/build.py` leaves it out of the release pack) | Who wears what on the rigged figures of the character roll-out: `bases` (the packed bodies), `hero` (the heir's body row and the piece for every weapon, helm, shield, armour, bow and spell focus), `figures` (one row per wild foe, `guardian1`-`5`, `elite1`-`5`, `lesser1`-`5` by tower tier, and `npc_<id>` for the people of the vale) | `rig_looks.gd` (`data()`, `has_figure()`, `cinder()`); section "The rigged figures" below |

The scripts keep the old names (`Items.WEAPONS`, `Land.FOES`), now as `static var`s filled from `Content`, so no
caller changed. What `Content` returns is read-only all the way down, as the constants were.

**The shop has no stock list.** The smith sells every item that has a `price` (0 is the starting kit), buys at
40% of it, and upgrades cost `max(price, 250) * 0.6 * (level + 1)`; flasks cost `flask_price`. Materials sell
for their `price`. Those rules are code (`items.gd`, `world_hud.gd`); the numbers are data.

## Three conventions on top of JSON

JSON has one kind of number and no colours. `Content` adds:

1. **Numbers.** A whole number is an int (`"price": 320`); any other is a float (`"lock": 0.24`). A key whose
   numbers are floats even when whole (`"damage": 1.0`) is named in the file's top-level `"$float"` list, and
   lists under such a key are floats too (`"blade": [1.1, 0.085]`, every number in `combos`). If you add a
   field that holds fractions, add its key to `"$float"`; then `2` and `2.0` both read as 2.0.
2. **Colours.** `{"$color": [r, g, b]}` or `[r, g, b, a]`, parts from 0 to 1, or `{"$color": "#RRGGBB"}`.
3. **Points.** `{"$vec2": [x, y]}` (not used yet).

Keys keep their order in the file, and the game lists things in that order (items in the shop, recipes).

## Foes (`foes.json`)

An **attack** is `[direction, windup, damage, flags]`: direction `L`, `R`, `O` (overhead) or `T` (thrust);
windup in seconds; damage as a multiple of the foe's base `damage`; flags, if any, `h` (heavy), `f` (feint)
or both. A **combo** is a list of attacks, and `combos` / `enraged` are lists of combos.

- `tower.archetypes`: the five guardians in floor order. `stats` overrides any of `max_hp`, `speed`,
  `idle_gap`, `winded_time`, `stagger_time`, `break_time`, `break_max`, `break_per_parry` (defaults in
  `enemy_def.gd`). A floor past the list uses the last one.
- `tower.loop`: health is times `hp * (1 + hp_per_loop * loop)`, damage times `1 + dmg_per_loop * loop`, speed
  plus `speed_per_loop * loop` up to `speed_max`.
- `tower.encounter`: every tower foe then has health times `hp + hp_per_tier * (tier - 1)` and damage times
  `dmg + dmg_per_tier * (tier - 1)`.
- `tower.elite`, `tower.lesser`: per tier, which archetype it borrows and its name; health times `hp`, damage
  times `dmg + dmg_per_tier * (tier - archetype)`. A lesser foe has no enraged combos and takes its colours
  from the tier's theme (`tiers.gd`).
- `tower.usurper`: the last archetype's name, and the hero's own colours, when the save holds that flag.
- `wild`: `arche` (archetype borrowed), `hp` and `dmg` (multiples of it), `level`, look, `drop`, and
  optionally `ranged`: `archer` or `caster`, which swaps in the title, `over` look and combos of that entry in
  `ranged` (base damage `wild_rules.ranged_damage * dmg`; `"@accent"` means the foe's own accent colour).
  A wild foe under `wild_rules.enrage_level` has no enraged combos.

## The hero's look (`items.json`, `hero_look`)

The plain hero is `style`, `body`, `accent` and the `over` defaults. The weapon's family (`families`) sets
`blade` and `back_blade`; a weapon with an element, or any upgraded weapon, gets `runes` (colour of its
element, else `runes.rune_color`; power `rune_power + rune_power_per_upgrade * level`). Then, slot by slot
in `slots` order: what wearing anything in that slot shows (`hero_look.slots`), then the item's own row in
`hero_look.items` (`body`, `accent`, and `over` keys; `"@ember"` is that element's colour).

## The rigged figures (`rig.json`, lane I1)

Since Build 22 the release pack holds it and it is read in the default look; the classic look
(`?look=classic`) never reads it.

A figure's row: `base` (one of `bases`), `own_head` (false hides the kit head under a closed helm), `head`, `bulk`,
`tall` (scales against the kit body), `hunch` (degrees), `arm` (reach, for the trail), `clash` (the hit sound's
weight), `rust` (0 to 1, how far plate goes to rust), `fire` (`eye`, `accent` or `none`: where the figure's one
warm light sits) with `fire_k`, `face` and `skin` (colours), and `parts`: a list of
`[piece, slot]` or `[piece, slot, scale]`. A piece is a mesh name of `tools/make_gear.py`; a slot is one of
`weapon`, `offhand`, `shield`, `helm`, `mantle`, `back`, `cloak`, `coal`, `belt`, `focus` (`rig_looks.gd`
`CINDER_AT` says which bone and where). The hero's tables map an item id to a piece: `weapons` to a stem that
exists at every upgrade level (`Brand` is `Brand0`, `Brand1`, `Brand2`), `helms` and `shields` to a piece,
`armour` to a `mantle` and a `cloak`, `ranged` and `spell` to a part.

A new item needs its row here or the lint fails; a new foe likewise. A piece that does not exist yet is added to
`tools/make_gear.py` and the assets rebuilt (docs/CHAR_PROOF.md section 5).

## Item art (`art.json`, Midjourney lane 1)

`icons` has one row per item (the four tables of `items.json`), per material (`crafting.json`) and for `"flask"`
(the smith's healing flask): `{"icon": "icon_<id>", "rarity": "common" | "uncommon" | "rare" | "legendary"}`.
`icon` names the file `game/art/<icon>.webp`; `rarity` picks the frame drawn behind it, `game/art/frame_<rarity>.webp`.
`rarities` is that list of four, in order. Nothing else in the game reads the rarity: it is the frame's colour only.
A row whose file does not exist yet is the normal case: the slot draws what it drew before (docs/ASSET_PIPELINE.md,
"2D art from Midjourney"). The game reads the file only through `Art`, so `pin-content` does not see it.

The icon ids are the brief's (section 6.5: `icon_<item id>`); the flask is the brief's `icon_hearth_draught`.
Tools (axes, picks) have no row and no icon. **Rarity** comes from the brief where it gives one (its weapon table:
the eight weapons and ranged weapons, so the Hunter's Bow and the Throwing Knives are common though they cost
money). Elsewhere it was derived from the price, once, and written into the file, where the owner can change any row:

- armour, shields, rings and spells: the starting kit (price 0) common, under 400 gold uncommon, 400 and over rare;
- materials: under 15 gold common, under 40 uncommon, 40 and over rare (so ore, logs, bone and hide are common and
  ember ore, cinder shards and ashbloom uncommon, as the brief's drop tables have them);
- the flask: common.

Nothing is legendary yet (the brief's legendary items, Ballad-Breaker and the Molten crown, are not in the game).
A new item needs its row here or the lint fails, as in `rig.json`.

## Not moved, and why

- **Tower themes and layouts** (`tiers.gd`, `world.gd`): themes have number keys and belong with the layouts,
  which are positions inside functions (audit, section 4). Another lane.
- **The land's other tables** (`land.gd`: biomes, gather nodes, places, roads): not in this lane's scope
  (items, shops, skills, foes, quests). They would move the same way; `places` needs `$vec2`.
- **Story tables in `story.gd`** (inscriptions, tower barks, heir letters, relics), `Run.BOONS`,
  `Quests.ACT_NAMES`, `combat_tune.gd`: same reason; three of them have number keys.
- **Item descriptions** (`Items.describe`), captions and prompts: sentences assembled in code.
- **Shop rules** (40% buy-back, upgrade price formula): two numbers inside `items.gd` and `world_hud.gd`.

## Checking a change

- `python3 tools/content_lint.py`: every file parses; ids point at things that exist (recipe inputs and
  outputs, drops, quest givers and requirements, hero-look rows, archetype numbers); attacks are well formed;
  `rig.json` has a row for every item, foe and villager, names only pieces `tools/make_gear.py` writes, and gives
  no villager a weapon; `art.json` has a row for every item, material and the flask, with an `icon_` id and one of
  the four rarities, and every file in `game/art/` is a `.webp` that a row, a frame or the logo names.
- `node tools/check.js pin-content`: fails on any change to what the game reads. A change that is meant (a new
  item, a retuned foe) updates the pin in the same commit (`PIN_UPDATE=1`), as `PERF_BUDGET.md` says.
- A file that is missing or not valid JSON logs `Content: cannot read ...` as a script error, which `smoke.js`
  and every scenario fail on.
