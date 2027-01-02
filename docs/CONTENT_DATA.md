# Content as data (`game/data/`, lane E1, 3 Dec 2026)

Items, crafting, skills, foes and quests are JSON files in `game/data/`. `tools/build.py` packs them with the
rest of `game/`, and `game/scripts/content.gd` (`Content`) reads each one once, on first use, straight from the
pack with `FileAccess`. No Godot editor or import step is involved. To change content, edit the file, then
`python3 tools/content_lint.py`, `python3 tools/build.py` and the checks.

The game's behaviour did not change in the move: `tools/pins/content.json` is byte for byte what it was.

## The files

| File | Holds | Handed out by |
|---|---|---|
| `items.json` (`one_off`: true on a piece no generated armour may be based on) | `slots`, `starting` kit, `weapons`, `armour` (helms, armour, shields, rings), `ranged`, `spells`, `sets`, `element_colors`, `upgrade_max`, `flask_price`, `max_flasks`, weapon `families`, and `hero_look` (what each item changes on the hero) | `Items.WEAPONS`, `Items.ARMOUR`, ... , `Items.hero_look()` |
| `crafting.json` | `materials` (name, sell price, `meal` healing; `use`, `about` and `rank` for Harry's things, `docs/HARRY.md`; `charm`, `fights`, `day`, `once`, `does`, `boost` for what is eaten or hung on, `docs/MAKING.md`), `tool_names`, `recipes` | `Craft.MATS`, `Craft.TOOL_NAMES`, `Craft.RECIPES` |
| `skills.json` | `skills`, the `combat` five, `max_level`, `xp_curve` (kind "runic" + scale, base, double; square + linear are the old curve, kept to move old saves), `perks`, `marks` (what every skill gives at 10, 20, 30, 45, 60, 80 and 99: [name, kind, how much], the words of each kind under `say`; `docs/HUNTS.md`) | `Craft.SKILLS`, `Craft.COMBAT`, `Craft.MAX_LEVEL`, `Craft.xp_for()`, `Craft.PERKS` |
| `foes.json` | `tower` (archetypes with their attack patterns; loop, tier, elite and lesser scaling), `wild` (the land's foes), `wild_rules`, `ranged` (archer and caster), `roaming` (Jamsheed), `quest` (the foes a quest stands at a place) | `EnemyDef.make_for()`, `make_encounter()`, `make_wild()`, `Land.FOES`, `Tiers.LESSER_NAMES` |
| `boss_acts.json` | each single boss's own trick, under its name: `act`, `first`, `every`, its numbers and what is said (`say`; a list goes one line a time it is asked). In the east's pack. `docs/BOSS_ACTS.md` | `boss_acts.gd` |
| `quests.json` | `npcs` (display names), `main` (the main line, for the tracker), `small_talk` | `Quests.NPCS`, `Quests.MAIN`, `Quests.SMALL_TALK` |
| `quests_core.json`, `quests_act1.json`, `quests_act2.json`, `quests_side.json` | `quests` (schema: `STORY_BIBLE.md` section 9), and for the acts and side quests `lore`, `barks`, `idle` | `Quests.QUESTS` (the four merged, in that order), `Story.Act1`, `Story.Act2`, `Story.Side` |
| `quests_cast.json`, `quests_toff.json` | `quests`, `lore`, `barks`, `idle`: the lore brief's cast, and Toffley's five side quests (docs/TOFFLEY.md) | `Quests.QUESTS`, `Story.Cast`, `Story.Toff` |
| `quests_strid.json` | `quests`, `barks`, `idle`: the Strid Woods' four side quests (docs/STRID.md) | `Quests.QUESTS`, `Story.Strid` |
| `quests_salt.json` | `quests`, `idle` (`lore`, `barks` empty): Saltcote's four side quests, built round its crafting stations (docs/SALTCOTE.md) | `Quests.QUESTS`, `Story.Salt` |
| `quests_brim.json` | `quests`, `barks`, `idle` (`lore` empty): Brimstone Rocks' four side quests (docs/BRIMSTONE_CONTENT.md) | `Quests.QUESTS`, `Story.Brim` |
| `quests_cove.json` | `quests`, `barks`, `idle` (`lore` empty): Malhollow's four side quests (docs/MALHOLLOW_CONTENT.md) | `Quests.QUESTS`, `Story.Cove` |
| `quests_edge.json` | `quests`, `barks`, `idle` (`lore`, `barks` empty): Howarth Edge's five side quests (docs/HOWARTH_CONTENT.md). Two step kinds of its own: `{"do": "lamps", "n": 1-10}` (that many moor lanterns lit) and `{"do": "escort", "place": <place of land.gd>}` (Cath walked there), each with `text`, `track`, `say` as a `reach` step; the land completes them with `Quests.step_event` | `Quests.QUESTS`, `Story.Edge` |
| `quests_nab.json` | `quests`, `idle` (`lore`, `barks` empty): the Three Nabs' six side quests (docs/NABS_CONTENT.md). One step kind of its own: `{"do": "race", "rival": "dot"\|"bob"\|"joss"}` (that runner beaten round the fell race), with `text`, `track`, `say` as a `reach` step; the race completes it with `Quests.step_event`, and a runner already beaten passes the step at once | `Quests.QUESTS`, `Story.Nab` |
| `quests_high.json` | `npcs`, `quests`, `idle` (`lore`, `barks` empty): the six who live at the top of the old land's climbs and the three in the east (Daisy, Old Billy, Sir Reginald Slow), and their eleven quests. In the land's pack (`build.py` `LAND_FILES`) and read on the desktop tier only, once the east's pack is here (`Quests.high()`); its `npcs` join `Quests.NPCS` then. One step kind of its own: `{"do": "feat", "feat": id}`, a small deed that `overworld_high.gd` sees and tells with `Quests.step_event("feat", id)`; one already in the save's `feats` passes the step at once. `rumours`: id -> `{land, by: [npc], who, chest, until: conditions, say (35 letters), more (75), line}`, what a townsperson says once of one of them (`game/land/rumours.gd`). Also the Assizes' five quests (`docs/ASSIZES.md`) and `record`: list name -> conditions, counted by the condition `count:NAME>=N`. In any quest file a step may have `alt`: `[[conditions, {fields}], ...]`, and the first that holds lays its fields over the step (`Quests.step()`) | `Quests.QUESTS`, `Quests.NPCS` |
| `quests_sea.json` | `quests`, `npcs`, `idle`, and `foe` and `loot` for the rival captain (added to the tables by `sea.gd` `_teach` when the sea loads): One More Hour and the five after it, aboard the ninja cruiser (docs/NINJA_CRUISER.md); in the east's pack. One step kind of its own: `{"do": "sea", "what": "note"\|"griffins"\|"landed"\|"herring"\|"fed"\|"rings"\|"perched"\|"racks"\|"boarded"\|"tide"\|"knit"}` (what the scripts of `game/sea/` say has happened), with `place`, `text`, `track`, `say` |
| `quests_elf.json` | `quests` (the rest empty): the elflamps' two (docs/ELFLAMPS.md). One step kind of its own: `{"do": "elf", "way": <road of elflamps.gd>, "n": how many lit}`. Packed in the east's pack, not the core | `Quests.road()` |
| `quests_feud.json` | `quests` (the rest empty): Ledger Dunn's five about the clan war, in `quests.json` `main` (docs/CLAN_WAR_STORY.md). One step kind of its own: `{"do": "feud", "what", "n"}`, one of the counts `feud.gd` keeps has reached n. In the east's pack, read with `quests_road.json` | `Quests.QUESTS` (once read) |
| `hunts.json` | `tiers`, `streak`, `wants` (prize materials by foe level), words, and `marked`, the named foes: `like` (a wild foe), `slay` (Slaying to sign for), `hp` and `dmg` (times the wild foe's), `scale`, `accent`, `bounty`, `did`, `barks`. In the east's pack (`docs/HUNTS.md`) | `hunts.gd` |
| `finds.json` | for each gathering skill, what else may turn up: `chance` by node, `mat`, `garlic`, `xp`, `say`; and the bottles' `notes`. In the east's pack | `finds.gd` |
| `quests_harry.json` | `quests`, `npcs` (the rest empty): Harry the tradesman's errand (docs/HARRY.md), talk steps only. In the east's pack, read with `quests_road.json` | `Quests.QUESTS` (once read) |
| `quests_road.json` | `quests`, `lore` (`barks`, `idle` empty): the walked-out, the main story's strand of eight quests through the east's seven places, all in `quests.json` `main` (docs/story/ROAD_EAST.md). Talk, reach and choose steps only. Packed in the east's pack and read by `Quests.road()` after `a1_stair` | `Quests.QUESTS` (once read), `Quests.opt(Quests.ROAD, "lore")` |
| `quests_odd.json` | `quests`: the three one-off weapons' side quests (docs/WEAPON_FAMILIES.md), read by quests.gd `road()` with the east's |
| `quests_neil.json` | `quests`, `lore` (`barks`, `idle` empty): Neil the Seal's seven side quests (docs/story/NEIL.md). One step kind of its own: `{"do": "neil"}` (the hero beside him asleep), with `text`, `track`, `say` as a `reach` step; `neil.gd` completes it. In the east's pack, read with `quests_road.json` | `Quests.QUESTS` (once read), `Quests.opt(Quests.NEIL, "lore")` |
| `art.json` | Which 2D icon and rarity frame each item, material and the flask shows: `icons`, `rarities` | `art.gd` (`Art.icon()`, `Art.frame()`); section "Item art" below |
| `cutscenes.json` | `sequences` (cutscenes: shots of stills with drift and caption lines), `hooks` (which story event plays which), `cards` (the boss title cards) | `cutscene.gd` (`Cutscene.play`, `Cutscene.event`, `Cutscene.boss_card`); section "Cutscenes" below |
| `loot.json` | Drop tables: `rarities` and their `chances`, `colors`, `kinds` (mob, elite, boss), the eight shared `pools`, a table per foe in `tables`, and the weapons' rarity colours (`weapons`) | `loot.gd` (`Loot.roll`, `roll_kill`, `grant`, `weapon_look`); section "Loot" below |
| `groups.json` | Group fights: `plays` (set plays), `parties` (who stands together on the land, and tower roles) | `duel_roles.gd`, `Land.party_for()`, `world.gd`; section "Group fights" below |
| `dungeons.json` | `halls`: the dungeon halls, each with its floors, rooms, links, entities and pieces | `dungeon*.gd`; format in `docs/DUNGEONS.md`, "Technical contract" |
| `rig.json` (test packs only: `tools/build.py` leaves it out of the release pack) | Who wears what on the rigged figures of the character roll-out: `bases` (the packed bodies), `hero` (the heir's body row and the piece for every weapon, helm, shield, armour, bow and spell focus), `figures` (one row per wild foe, `guardian1`-`5`, `elite1`-`5`, `lesser1`-`5` by tower tier, and `npc_<id>` for the people of the vale) | `rig_looks.gd` (`data()`, `has_figure()`, `cinder()`); section "The rigged figures" below |

A set in `items.json` `sets` may carry `like` (the id of an older set whose bonus it also gives, so the
duel code needs no new names) and `stats` (added to the hero's numbers while all three pieces are worn).
What a set does of its own in a fight is the row of its id in `procs.gd` `WORN` (`docs/GEAR_EFFECTS.md`). A ring may have
a row there too, and in its item row `pve` (nothing against a player), `damage` (times), `dodge_most` and `dry` (no flask).
Armour of tier IV and V is `"loot": true`: the smith shows it but never sells it, and `drops` says where
it is found.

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
windup in seconds; damage as a multiple of the foe's base `damage`; flags, if any, `h` (heavy), `f` (feint), `s` (a leap and ground slam: a red circle at the player's feet, dodge only; use it on a `T` attack)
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
- `tower.top`: what the last floor has over all that, by kind (`guardian`, the Regent and the Usurper King; `elite`; `lesser`): `level`, the
  least it stands at (else `2 + 4 * (floor + loop)`, `EnemyDef.tower_level`), and `hp`, `dmg` (multiples) and `exec_share`.
- `tower.usurper`: the last archetype's name, and the hero's own colours, when the save holds that flag.
- `wild`: `arche` (archetype borrowed), `hp` and `dmg` (multiples of it), `level`, look, `drop` (used only when the foe
  has no table in `loot.json`), and
  optionally `ranged`: `archer` or `caster`, which swaps in the title, `over` look and combos of that entry in
  `ranged` (base damage `wild_rules.ranged_damage * dmg`; `"@accent"` means the foe's own accent colour).
  A wild foe under `wild_rules.enrage_level` has no enraged combos.
  A wild foe may name its own `combos` (and `enraged`), on its archetype's body and damage; without them it fights as the archetype does.
- `reads` (a `wild` row of level 16 and up; one list per tier in `tower.elite` and `tower.lesser`): the habits of the hero it notices, of `parry`, `dodge`,
  `block` and `cut`; `seen`: what a wild foe says then (`docs/FOE_READS.md`).

## Roaming bosses (`foes.json`, `roaming`; lane mj5)

`roaming.jamsheed` is Jamsheed, the RPG Slayer (`game/scripts/jamsheed.gd`; the owner's brief, section 5). Not in
`wild`, so the land's foe tables, the taskmaster and the `pin-content` pin do not see him.

- The duel: `arche` (the archetype he borrows stats from), `hp` and `dmg` (multiples of it), `damage` (base damage of his
  own `combos` and `enraged`, written as everywhere else in this file), `level`, `name`, `title`, and his look (`style`,
  `scale`, `body`, `accent`; the rigged figure is `figures.jamsheed` in `rig.json`, whose `dress` names the script that
  builds his own gear in code, `jamsheed_look.gd`). He fights on boss rules (kind `guardian`).
- `spawn`: `regions` (biome ids of `land.gd`), `chance` (per entry into one of them), `min_combat` (the hero's combat
  level), `cooldown` (seconds before he can come back after he has been met), `perch` (seconds he waits in the pine before
  he leaps), `tree_near` / `tree_far` (how far from the hero the pine he waits in may be), `leave` (he gives up past it).
- `leap`: `warn` (seconds between the red warning circle and his landing, at least 1: lint), `radius` (of the circle),
  `arc` (height of the leap above the straight line), `slam_damage` (share of health a hero still in the circle starts
  the duel without), `settle` (seconds between the landing and the duel).
- `gold` (always), `drop` (the old single drop, 70% as for every land foe) and `drops`, the brief's table as written:
  `item` (an id, or a list to pick one from), `rarity`, `chance` (0 to 1, or `"first kill"`), `note`, and `new: true` for
  items the game does not have yet (the loot lane's) or `lore: true` for the first-kill ledger page (a caption for now).
  `jamsheed.gd` `reward()` rolls the rows whose items exist and skips the `new` ones; the loot lane's multi-drop tables can
  take this list over as it stands.
- `barks`: `intro` (first duel), `again` (later ones), `enrage`, `death` (beaten, in the duel), `leap`, `kills`, `leaves`
  (after a win, in the land), `perched`, `slammed`, `dodged`, `first_kill`. `Story.bark` reads them by his `name`.

`python3 tools/content_lint.py` checks the entry (archetype, combos, drop, regions against `land.gd`, the numbers, the
drop rows' ids or their `new` / `lore` mark, the barks the game needs). Test hooks: `--jamsheed=now`, `always`, `off`,
and the `jamsheed` scenario of `tools/check.js` (`jamsheed.gd`'s header).
## Quest foes (`foes.json`, `quest`; Act 3 lane B)

The foes a quest stands at a place: Act 3's bosses and the raiders in the square (`docs/story/ACT3_PLAN.md` section 4).
`game/scripts/quest_foes.gd` stands them; it is loaded by `overworld_duels.gd` only once some row is due (asked once a
second), so the title and a game before Act 3 never compile it. A row:

| Key | What |
|---|---|
| `place`, `at`, `ring` | a `Land.PLACES` id; `at` `[x, z]` moves the foe off the landmark; `ring` (metres) spreads several round it |
| `count` | how many stand (the raiders: 3) |
| `when` | conditions, all of which must hold (`Quests.cond`). With `active:<quest>` and a kill step of that quest naming the foe, the step decides the rest: as many stand as the step still needs, none before it if the row has `after`, none once it is passed |
| `after` | another quest foe's key: this one stands only once the quest has reached its own kill step (the King after the Precentor) |
| `spare_flag` | passed to the duel as `Run.encounter.spare_flag` (the duel offers Spare and writes the flag) |
| `name`, `title`, `level`, `kind`, `weak`, `resist`, `style`, `scale`, `body`, `accent`, `drop` | as a wild foe; `kind` `guardian` gives the boss rules (the blade lock on a heavy blow, the finisher) |
| `max_hp`, `damage`, `stats`, `combos`, `enraged` | its own numbers and attacks, as a tower archetype has them (no archetype, no scaling) |
| `ranged` | `caster` or `archer`: the look and the thrown blows of the `ranged` table; the attacks stay the row's own |
| `figure` | a figure built in code instead of a `rig.json` row: `foreman` is `foreman_figure.gd` (a FighterVisual) |
| `barks` | `intro`, `enrage`, `death`, as Jamsheed's; `Story.bark` reads them by his `name` |
| `as`, `hp`, `dmg` | instead of the above: a roaming boss met by appointment (`jamsheed_last`): his def and look, health and damage times these |

The prompt on one is FIGHT; it never walks or starts the fight. It fights alone. A win goes down `Run.on_win`'s land
path with the encounter `{"wild": <key>}`: the loot table of that key in `loot.json` (lint asks for one),
`Quests.on_kill(<key>)`. A loss leaves it standing. The figure is the `rig.json` row of its key (and the outfit of that
name in `models/mod_manifest.json`). Barks are keyed by display name, as for any foe.

Test arguments: `--questfoe=gaz,king` (or `all`) stands those rows whatever the quests say
(one that falls is gone for the session; a row with `after` waits for that one when both are asked for).
`--boss-bot=abbess,raider,gaz:spare` (`boss_bot.gd`, with `--autoplay=gather`) meets and fights them in that order,
taking Spare where asked; `--boss-view=S` and `--boss-hold=S` hold for pictures. `node tools/check.js bosses` is the
scenario (BOSS_SHOTS=DIR saves the pictures).

`still: true` keeps a foe from turning to face the hero as they come near.

**Neil the Seal (`neil.json`).** `foe` is a row of this kind and `table` a loot table (below). `neil.gd` puts both in
with `foes.json` and `loot.json` when he is met, and writes `at` itself: his spot is random and changes with the clock.
The file is in the east's pack. Its `one_of` is cut to the pieces of the set the hero still lacks before each win.

## Group fights (`groups.json`)

Fights with more than one foe (`docs/GROUP_FIGHTS.md`). Read by `duel_roles.gd` (`plays`), `land.gd` `party_for` and
`world.gd` (`parties`). A foe's part is `role` in its `foes.json` row: `striker`, `archer`, `healer` or `hexer` (none: from its
`ranged`). `"ranged": "healer"` gives a healer's look and weak staff cuts.

**`plays`**: short scores for the group, by name.

| Key | What |
|---|---|
| `needs` | the role of each step, one entry a step |
| `level` | the party's mean level (`foes.json` levels) from which it is played |
| `weight` | how often it is picked among those that fit |
| `steps` | in order; each `{"who": role, "do": what, ...}` |

A play with `"captain": true` belongs to a sworn party and is played only while its captain stands. **`parties.sworn`**: `region`,
`hero` (25 or more), `lead` (any of these foes brings it), `with` (two, the first the captain), `chance`, `band`, `captain` (names),
`cloth`, `mon`, `crest` (the captain's back flag, as in `game/land/bands.json`).

A step's `do`: `combo` (the mark's next combo; `"long": true` its longest), `blow` (one blade blow), `shot`, `mend`, or a seal
(`bind`, `mire`, `veil`). `after` (every step but the first): `prev`, lands `gap` seconds after the step before it has landed,
or `start`, does not wait. A combo has landed when its last blow has. `gap` 0 means the closest the rules allow (`gap_min`).
`"dir": "sealed"` on a blow after a `bind`: it comes from the side the seal has taken, so it must be dodged or blocked.
A flank takes a `blow` or `shot` before the mark does; the mark's combo then stands for it. A play starts only between the mark's
combos and when every step has someone free for it; a combo that is broken ends it. The times are wishes: the conductor
moves a beat later whenever a fairness rule asks for it, never earlier.

**`parties.land`**: `region` (a biome of `land.gd`), `hero` (the hero's combat level from which it is met), `lead` (the foes of
that region it forms round), `with` (one or two who stand by the lead) and `chance`; the chances of the rows that fit one lead
add up, to 1 at most. Everyone must be the region's `foe`, `alt` or `aid` (its healer) in `land.gd`.
**`parties.tower`**: per `tier`, the `roles` its foes (`lesser1`-`lesser3`, `elite`, as in `tiers.gd`) play when they fight in a pack.

Test arguments, with `--autoplay=` and `--party=`: `--botheal=S` (the share of chants the bot breaks), `--botseal=S` (the share
of seals it fails to cut), `--botforget` (it swipes at sealed blows), `--botspend` (mired, it throws a dodge away), `--seal=bind`
(only that seal), `--revive=I` (foe I stands up again once), and any `Tune.GROUP` number through `--law=mend_rest:3`.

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
  (`ash_wolf` ... `ledger_dunn`) and Jamsheed (`jamsheed`) have theirs already; rolling one needs only the id. Act 3's
  quest foes roll the table of their own key (`abbess`, `raider`, `gaz`, `precentor`, `king`, `jamsheed_last`).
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
`[piece, slot]` or `[piece, slot, scale]`. A foe may add `shape`: KayKit bone names (`upperleg`, `lowerleg`,
`upperarm`, `lowerarm`, `hand`, `spine`, `chest`, `hips`, `head`; a name without `.l`/`.r` is both sides) mapped to a
scale, one number or `[x, y, z]` in the bone's frame (y along the bone). A child bone inherits it; the figure is lifted
or lowered so its feet stay on the ground (`RigVisual._shape_from`). Raise `clash` with the chest when legs grow.

Kits: the top-level `kits` table holds named sets of the same fields (a build's `base`, proportions and `shape`, a
faction's helm and mantle, colours). A row lists the kits it wears under `kits` and adds its own fields; kits apply in
order, then the row, and a later layer replaces a field, a `shape` bone, or the earlier parts in the same slot
(`rig_looks.gd` `figure()`). This is how characters are built from swappable parts on the one shared skeleton, so a
skin or a character creator is a choice of kits: the Sworn elites share `sworn` (helm, sun mantle, plate) and differ in
build and weapon. A kit wears no other kit. `tools/make_gear.py` writes only the pieces some row or kit names (`--all`
for every piece). A piece is a mesh name of `tools/make_gear.py`; a slot is one of
`weapon`, `offhand`, `shield`, `helm`, `mantle`, `back`, `cloak`, `coal`, `belt`, `focus` (`rig_looks.gd`
`CINDER_AT` says which bone and where). The hero's tables map an item id to a piece: `weapons` to a stem that
exists at every upgrade level (`Brand` is `Brand0`, `Brand1`, `Brand2`), `helms` and `shields` to a piece,
`armour` to a `mantle` and a `cloak`, `ranged` and `spell` to a part.

A new item needs its row here or the lint fails; a new foe likewise. A piece that does not exist yet is added to
`tools/make_gear.py` (or a `tools/gear_*.py` module of its own) and the assets rebuilt (docs/CHAR_PROOF.md section 5).

## Item art (`art.json`, Midjourney lane 1)

`icons` has one row per item (the four tables of `items.json`), per material (`crafting.json`) and for `"flask"` and the tools by tier (`axe1`)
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
## Cutscenes (`cutscenes.json`, lane mj8)

A **sequence** (`sequences.<id>`) has a `title` (the journal's replay list shows it), optionally a `sting` (a music
stinger of `audio/music/`, played as it starts, e.g. `boss_intro`) and `shots`. A **shot** is:

- `image`: a still's id. `game/scripts/cutscene.gd` reads `res://art/<id>.webp` (the pack, through `Art.tex`) if it is
  there, else fetches `art/<id>.webp` from the site root while the cutscene plays (the stills do not fit the pack's
  download limit; see below). A shot waits up to 2.5 s for its picture, then plays on without it.
- `seconds`: how long the shot holds (1.5 to 20); its caption lines share it equally, one on screen at a time.
- `drift`: `{"from": [x, y, zoom], "to": [x, y, zoom]}`. x and y (0 to 1) are the point of the picture held at the centre
  of the window, zoom (1 to 1.6) is times the size that just covers the window; the camera eases from one to the other
  over the shot (a slow Ken Burns move; a point near an edge is held as near as the picture allows).
- `sound`: an effect of `game/audio/sfx/` played at the cut (`slam`, `bell`, `whoosh`, `leap`, `door`, `finish`,
  `spell_hush`, `spell_fire`...).
- `lines`: `[{"who": "Old Hobb", "say": "..."}]`; `who` is optional (no speaker: narration). 160 characters at most
  (the brief's limit for a talk line).

`hooks` maps a story event to a sequence; each plays once per save (seen ids are kept in the save under `flags.cuts`, a
list, so older builds load the save unchanged) and never under a test argument (`Music.QUIET_ARGS`), so no bot waits on
one. The events the game sends:

| Event | Sent by | Today |
|---|---|---|
| `new_game` | `overworld.gd` `begin()`, when the save has no quest and bloodline 1 | `wake` (the prologue) |
| `step:<quest>:<n>` | `quests.gd` `_advance`, as step n (from 0) of that quest is done | `step:oath:1` (the broken altar) plays `oath` |
| `before:<name>` | `duel.gd` `_ready`: played before the duel begins (nothing moves until it ends); matched in either case inside the foe's name | `The Hollow Regent` plays `pyre_court`; `Jamsheed` plays `jamsheed` |
| `beat:<name>` | `duel.gd` `_end`, for every foe beaten | `Keeper of the Grave Gate` plays `widow` |
| `ending:finish`, `ending:spare`, `ending:throne`, `ending:flood` | `duel.gd` `_end`: how the last guardian (the Hollow Regent or the Usurper King) was left, whatever relics are held | `end_finish`, `end_spare`, `end_throne`, `end_flood` (on `pyre_court`'s picture: it has none of its own) |

Sequences that `beat:`, `step:` and the rest queue (`Cutscene.waiting`) are played by the land or tower HUD
(`world_hud.gd`) once the hero is free (no screen open, no duel), with the game paused under them; the endings and the
widow play after the scene reloads. `raid` and `rite` (Act 3) have no hook yet: the game has no Act 3.

`cards.bosses` maps the name a foe shows to its title card: `id` (short, for `--cutscene=card:<id>`), `portrait` (an
art id), `name` (big lettering) and `title` (the line under it). A duel against any foe with a row shows its card
for `cards.seconds` instead of the name banner (not in a player duel, not under a test argument). `cards.card` is the
slash picture, `cards.sound` the effect at the card. Every guardian, the usurper, and three bosses the game does not
have yet (the Drowned Abbess, the Unburied King, Jamsheed) have rows.

**Seeing them.** The game argument `--cutscene=wake` (after `"--"` in `GODOT_CONFIG.args`; check.js's
`--probe "--cutscene=wake"` passes it) plays a sequence over the title; `--cutscene=wake,card:regent` plays several in turn;
`--cutscene=card` with a duel's bot arguments puts the card in that duel. Seen cutscenes are listed in the journal under
CUTSCENES (tap one to watch it again). `node tools/check.js cutscene` plays a sequence and two cards under the bot and a
guardian duel with its card, and checks that each ends by itself and lets its pictures go (CUT_SHOTS=DIR saves
screenshots).

**Files and bytes.** `tools/cut_prep.py` makes them (docstring). The 15 stills (1280 wide, quality 70) are 1.40 MB,
more than the pack's room under its 4.85 MB gzip limit (4.56 MB before them), so all 15 live at the site root in
`art/`, fetched only while a cutscene shows them, like the music (check.js `budget` reports them as "streamed later",
limit 2 MB). In the pack: the card's slash (29 KB) and the six guardians' portraits (88 KB, 288 px), which a duel shows
at once. A still copied into `game/art/` is read from the pack first, with no code change.

**Memory.** At most two stills are decoded at once (during the 0.6 s cross-fade; about 2.75 MB of texture each at 1280
wide, 960 at Safe quality); fetched bytes and textures are dropped when the cutscene ends. The words are set in a copy
of the face (`_font()`), whose glyph textures (about 10 MB at the card's 94 px letters) go with it.

**The face.** Every word is set in `cutscene.gd` `_font()`: `look_ui.gd` `brush_font()` when that function exists,
else Cinzel. Swapping the face is one line there.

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

- `python3 tools/content_lint.py`: every file parses; `cutscenes.json`'s shots, hooks and cards are well formed and its
  pictures exist (in `game/art/` or `art/`); ids point at things that exist (recipe inputs and
- `python3 tools/content_lint.py`: every file parses; `loot.json`'s pools, tables and weapons name items and materials
  that exist, with rarities of the list, chances that are fractions, and every wild foe has a table or a drop; ids point at things that exist (recipe inputs and
  outputs, drops, quest givers and requirements, hero-look rows, archetype numbers); attacks are well formed;
  `rig.json` has a row for every item, foe and villager, names only pieces `tools/make_gear.py` writes, and gives
  no villager a weapon; `art.json` has a row for every item, material and the flask, with an `icon_` id and one of
  the four rarities, and every file in `game/art/` is a `.webp` that a row, a frame or the logo names.
- `node tools/check.js pin-content`: fails on any change to what the game reads. A change that is meant (a new
  item, a retuned foe) updates the pin in the same commit (`PIN_UPDATE=1`), as `PERF_BUDGET.md` says.
- A file that is missing or not valid JSON logs `Content: cannot read ...` as a script error, which `smoke.js`
  and every scenario fail on.
