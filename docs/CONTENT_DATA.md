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
| `loot.json` | Drop tables: `rarities` and their `chances`, `colors`, `kinds` (mob, elite, boss), the eight shared `pools`, a table per foe in `tables`, and the weapons' rarity colours (`weapons`) | `loot.gd` (`Loot.roll`, `roll_kill`, `grant`, `weapon_look`); section "Loot" below |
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
- `wild`: `arche` (archetype borrowed), `hp` and `dmg` (multiples of it), `level`, look, `drop` (used only when the foe
  has no table in `loot.json`), and
  optionally `ranged`: `archer` or `caster`, which swaps in the title, `over` look and combos of that entry in
  `ranged` (base damage `wild_rules.ranged_damage * dmg`; `"@accent"` means the foe's own accent colour).
  A wild foe under `wild_rules.enrage_level` has no enraged combos.

## Loot (`loot.json`, lane mj6)

The owner's brief, section 5 ("Rarity and roll rules", "The shared loot pools", "Every enemy and its table", "Who shares
what"), as data. Read by `game/scripts/loot.gd` (no class_name: `const Loot := preload("res://scripts/loot.gd")`).

- `rarities`: common, uncommon, rare, legendary (the same list as `art.json`'s). `chances`: the chance of each rarity on one
  pool roll (50%, 15%, 3%, 0.5%). `colors`: the glow on the ground and the pop-up (ash grey, bone, blood red, ember gold).
- `kinds`: `rolls` (rolls on each pool), `rare_k` (rare and legendary chances times this: an elite doubles them); a
  `boss` also has `first_chance` (its first signature item on the first kill) and `after` (every signature item's chance
  on any other kill, and the chance of the other signature items on the first).
- `pools`: lists of `[id, rarity]` or `[id, rarity, weight]`. One roll on a pool picks a rarity by `chances`, then one entry
  of that rarity by weight (1 if none); no entry of that rarity means nothing. The same rarity of one item can differ by
  pool (ember ore is common in Ash, uncommon in Forge): the entry's rarity is the drop's rarity (its glow).
- `tables`: one per foe, by id: wild foes by their `foes.json` id, tower foes as `lesser1`-`5`, `elite1`-`5`,
  `guardian1`-`5` (kind and tier, as `rig.json`) and `usurper` (the throne flag's last guardian). A table has `kind`,
  `pools`, and optionally `signature` (a boss: `[id, rarity]` list, the first one guaranteed on the first kill), `gold`
  (added to the kill's gold) and `entries`: `{"id"` or `"one_of": [ids], "rarity", "chance"` or `"first": true` (first
  kill only), optional `"n"}`. A table may exist before its foe does: the brief's fifteen new foes and bosses
  (`ash_wolf` ... `unburied_king`) and Jamsheed (`jamsheed`) have theirs already; rolling one needs only the id.
- A foe with no table keeps the old rule: its `foes.json` `drop`, 70% of the time, common.
- `weapons`: a weapon's rarity (must match `art.json`) and colours for the cel look: `a` (uncommon: the muted tint on the
  hilt's metal; rare: the blade's colour; legendary: the base), legendary `b` and `c` (the two oil hues) and `glow` (the
  core and the seam), and `span` `[hilt top, blade top]` along the piece's own Y (default `[0.05, 1.6]`). Read by
  `Loot.weapon_look`, handed by `rig_looks.gd` to the weapon's material, drawn by `Mats.CINDER_CEL` (`rar_*` uniforms).

**When the loot is rolled.** `Run.on_win` rolls the kill's table (`Loot.roll_kill`, which also records the table's first
kill in the save's `looted` list). In the tower the drops go straight to the bag and the result screen lists them; on
the land (a Duel whose host has `lay_loot`) they lie on the ground where the foe fell (`overworld_loot.gd`) and walking
over one picks it up (`Loot.grant`) with a pop-up. Gear already owned is sold on the spot at 40%. Ground loot goes when
the hero enters another region or after 5 minutes; the pickups are pooled.

**Seeds.** One RandomNumberGenerator; `--loot-seed=N` fixes it, and any test-robot argument fixes it to 44, so bots drop
the same things every run.

**Mapped and new ids.** The brief's plain-words loot became materials in `crafting.json` (with `art.json` icon rows; no
picture files yet, so the ground shows a shape): `grave_dust`, `tally_page`, `red_thread`, `warden_bell`, `wolf_fang`,
`drowned_rosary`, `bell_bronze`, `broken_blade`, `choir_fork`, `rook_feather`, `ember_glass`, `lung_pipe`, `cinder_vial`,
`wolf_pelt` (the brief's wolf-pelt cloak, as a pelt until there is a cloak slot), `crown_shard`, `ember_glass_blade` (a
material until there is a weapon for it). One new weapon: `ballad_breaker`, Jamsheed's maul (legendary, 1%; `"loot":
true` keeps it out of the smith's stock; on the rig it is the `Maul` piece, written in `rig.json` as `["Maul"]`, one piece
at every level). **Not in the tables yet** (no item exists and none is cheap to add): the Warden bell-mace, Maker's
hammer, Mourning crown helm, Abbess's bell shield, sluice key, Tallyman's hook, the Great Ledger, Lung-pipe mask helm,
Hush, Choir robes, Molten crown, Slayer's Mantle, Treetop boots, and the Usurper's ember-gold copy of the best weapon.
The brief's gold rule (level x 2, plus or minus half) is not applied: the game's gold per kill is unchanged; only a
table's `gold` (Jamsheed's 500) is added.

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

- `python3 tools/content_lint.py`: every file parses; `loot.json`'s pools, tables and weapons name items and materials
  that exist, with rarities of the list, chances that are fractions, and every wild foe has a table or a drop; ids point at things that exist (recipe inputs and
  outputs, drops, quest givers and requirements, hero-look rows, archetype numbers); attacks are well formed;
  `rig.json` has a row for every item, foe and villager, names only pieces `tools/make_gear.py` writes, and gives
  no villager a weapon.
- `node tools/check.js pin-content`: fails on any change to what the game reads. A change that is meant (a new
  item, a retuned foe) updates the pin in the same commit (`PIN_UPDATE=1`), as `PERF_BUDGET.md` says.
- A file that is missing or not valid JSON logs `Content: cannot read ...` as a script error, which `smoke.js`
  and every scenario fail on.
