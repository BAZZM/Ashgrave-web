# Ashgrave

> **6 Dec 2026: the game is now called BONSAI BADMEN 44** (owner's decision, `docs/DECISIONS.md`). "Ashgrave" below means the same game; the repository name and the site address stay as they are for now.

A Godot 4.5.2 web game. This repo is both the source and the published site:
the built files sit at the repo root, so whatever is on `main` is what players
load (the `.nojekyll` file and root layout point to GitHub Pages from `main`;
the Pages settings themselves have not been checked from here).

Development is planned in `docs/PLAN.md`: `main` is the live game, `dev` is
where work is integrated, and that file says who owns which files.

## Layout

- `game/` — the game's source, laid out exactly as the engine sees `res://`.
  - `game/scripts/*.gd` — all gameplay code. Almost everything, including
    meshes and UI, is built in code here.
  - `game/scripts/mats.gd` — the one place a material or a shader is made, and
    where every shader's source is. Ask it (`Mats.std`, `Mats.shaded`) rather
    than calling `StandardMaterial3D.new()`; a material that one figure or one
    scene changes takes `Mats.fresh` or `Mats.copy`. Explained in
    `docs/PERF_BUDGET.md`, "The material library".
  - `game/scripts/war*.gd` — War mode (phase 1 of the clan PvP plan): `war_sim.gd` is the rules alone (state, a
    0.1 s tick, commands in, events out, no nodes), `war_world.gd` its map, `war.gd` draws it on
    the land, `war_bot.gd` the bot players. Phase 3 (clans and forts): every number is in `war_rules.gd`, `war_fort.gd` draws forts and takes the hero's building (pieces share `build_geo.gd` with home building), `war_fort_bot.gd` is the `--war-fort` bot clan and raider (check `war-fort`). Phase 2 (fighting in the world): the sim's tick is `combat_tick.gd`'s and its swings, guard, parry, dodge, slam, arrows and deflect count their windows with it (numbers in `war_rules.gd` `FIGHT` and `SHOT`); `war_fight.gd` is the hero's keys and gestures, the figures' moves, the ink tell and the health bars; `war_bot.gd` fights back, and hunts with `--war-fight` (check `war-fight`). Phase 4 (cannons and raids): the workshop is the forge and makes bars, carriages, shot and powder (`war_rules.gd` `RECIPES`, `FINDS` for War's own gather spots: pyre salt only in the deadly regions), assembles a light cannon or a heavy mortar from parts loaded into it (`CANNONS`, `ASSEMBLE_TICKS`), and the sim moves, aims and fires them (`cannon_*` commands; a shot takes one powder and one shot); `war_siege.gd` draws them and gives the hero the buttons; `war_raid_bot.gd` is the `--war-raid` clan (check `war-raid`; `--war-assemble=N` shortens the assembly). Phase 5 (death zones): the sim asks the land's region of a spot (`zone_at`, `war_world.gd` `region`) and `war_rules.gd` `ZONES` says what a downed player loses there (Ballusbag safe, bag drop, full loot) into a grave sack; they stand up at the clan's banner or in Ballusbag under `SPAWN` protection; `WANTED` is the mark and bounty for downing far weaker players (by gear score, `might`); `war_death_bot.gd` is the `--war-death` griefer, gatherers and bounty hunter (check `war-death`). Loaded only by the title's War button or `--autoplay=war`; its save is
    the localStorage key `ashgrave_war`, apart from the story's.
  - `game/scripts/overworld_clan_land.gd` — a clan's land past its home square: claiming, power growing, and the raiders' band (`Run.data.rival`, a clan of its own) that can take it. The rules are `clan.gd`'s, "Power and land".
  - `game/land/clan_camp.gd` — the desktop tier's dressing of a clan's camp and land (moving banners, curtains, lanterns, goods by the vault); drawing only. `game/land/scar_ink.gd` is the Scar Map's picture (`raid_scar_page.gd`). `docs/ART_BIBLE_CEL.md`, "Clan camps".
  - `game/land/lantern_shared.gd` — a sealed realm's shared table in the Lantern House's room, `game/scripts/realm_pacts.gd` — its alliances and happenings; drawing and orders only, the host's rules are `war_table.gd` and `war_realm.gd`. `docs/LANTERN_HOUSE.md`, "The shared table of a sealed realm"; check `war-table`.
  - `game/scripts/raid_sim.gd` — a raid on the clan's camp in the story's land, rules alone: it wraps `war_sim.gd` with the raiders,
    their cannon, the robbing and the banner (numbers in `war_rules.gd` `RAID`). `raid.gd` draws it and stands in as `war` for
    `war_fight.gd`; the story's own movement moves the hero. Quick to try on the raid test save (`--start=raid`, `docs/TEST_START.md`);
    raiders and guards fight as a group on one beat line (`war_bot.gd` `_crowded`, numbers `RAID.beat`), `war_fight_read.gd` its guides; `raid_bot.gd` is its check (`raid`), `tools/raid_trial.gd` measures how long a camp holds.
  - `game/scripts/feud.gd` — the clan war in the story's own save (`docs/CLAN_WAR_STORY.md`): when raids come, the rival band's camp that grows, winning
    or casting a cannon, the clan page's slip THE WAR, the taken banners at the gate; `hired.gd` is the camp's hired guards; its numbers are at its head, its save key is `feud`, and Dunn's quests are `quests_feud.json`. In the east's pack; held by `raid.gd`. Check: `clan-feud` (`feud_bot.gd`).
  - `game/scripts/camp_sim.gd` — the same the other way round: the hero at the rival band's own camp (guards, robbing its vault,
    its banner; numbers in `war_rules.gd` `CAMP`, spots in its `homes`). `raid.gd` runs both (`away` is true for a visit),
    `camp_gun.gd` is the player's own cannon, pulled by its rope. `--raid-camp=N` begins outside the camp on spot N.
  - `game/scripts/war_realm.gd` — the shared war of the story's land, rules alone: many clans, joining by code, feet checked, robbing, cannons, the banner (numbers in
    building (`built`, the clan's together), `war_rules.gd` `ONLINE`), with `war_band.gd` for the game's own clans at home and `war_party.gd` for them out raiding (host's `--raid-in=N`: the first raid after N seconds); node-free, tested by `tools/realm_trial.gd`. `war_host.gd` is its server, run as a main script
    (`-s res://scripts/war_host.gd`): one port gives browsers the page and games a WebSocket. `war_online.gd` is a player's side of it (extends `raid.gd`, `--start=war`): it sends
    what `clan.gd`'s `watch` hears. `war_online_bot.gd` plays it (checks `war-online` and `war-raiders`, need a Linux Godot binary); `tools/realm_soak.gd` plays hours of it at speed and says what went wrong (its head says how to run it), check `war-line` drops the line and kills the server; `tools/war_zip.py` makes the zip for the owner's PC.
  - `game/scripts/clan.gd` — a clan's rules alone (plain data in the save's `clan`, walls' tier and health too, commands in, no nodes);
    `overworld_clan.gd` claims the land and puts up the camp through `overworld_build.gd`, `overworld_clan_plans.gd` its saved plans, `overworld_clan_harm.gd` what a shot breaks and its mending, `overworld_clan_keep.gd` the last stage's walls and tower, `overworld_clan_walk.gd` the fighting step and stairs behind timber, stone and iron-bound walls and the watchtower's steps (solids only; check `walk`; `camp_sim.gd` `_post` stands a camp's bowman on it, `war_rules.gd` `CAMP.post`, `on` false to switch that off), `overworld_clan_pieces.gd` the Blender models it is all drawn with (`game/data/clan_pieces*.bin`, made by `tools/clan_pieces.py`), `world_hud_clan.gd` draws its
    pages. Loaded only once a clan's page is opened or the save holds a clan; `clan_bot.gd` is its check (`clan`).
  - `game/scripts/dungeon*.gd`, `duel_laws.gd`, `game/data/dungeons.json`, `game/scenes/hall.tscn`, `game/halls/` (modelled pieces, `.glb`) — the dungeon halls, in a pack
    of their own that `descent.gd` fetches when one is entered (`--hall=<id>` to test); only `dungeon_gate*.gd` (the entrances) is core.
    Never `preload` the rest from a core script. `docs/DUNGEONS.md`, "Technical contract".
  - `game/scripts/arms.gd` — generated weapons, rules alone (`docs/ARMS.md`): made from a seed and a level, kept in the save's `forged` and in
    `Items.WEAPONS`, fused into each other at the smith. Loaded by `Run.arms()` when one is found or a save holds one. Never send a generated id to another
    player: `Items.stand_in(id)`. `--forge=SEED:LEVEL[:part=value,...]` puts one in hand. Check: `arms` (`arms_bot.gd`).
    `game/scripts/arms_wear.gd` is the same for armour, with bonuses for pieces of one school; it ships in the east's pack, so ask `Run.wear()` (null until it is here), never `preload` it. Check: `wear`.
  - `game/scripts/boss_acts.gd`, `game/data/boss_acts.json` — each single boss's own trick between its blows (the toll, the bow, the Regent's orders...), a duel's `law`
    like a hall's; in the east's pack. `docs/BOSS_ACTS.md`; check `boss-acts`, `--acts=right|wrong|none` answers them.
  - `game/scripts/duel_reads.gd` — strong foes that notice a habit (parry, dodge, block, the same first cut) and answer it, said before it comes; a duel's `law`, for foes
    with `reads` in `foes.json`. `docs/FOE_READS.md`; check `foe-reads`, `--bothabit=` a robot with one trick, `--noreads` off.
  - `game/scripts/making.gd` — meals eaten by choice, paper charms and the smith's daily whetstone, rules alone (`docs/MAKING.md`): numbers are the rows in
    `crafting.json`; ask `Run.charm_is(id)`. Forging a generated piece again is in `arms.gd` and `arms_wear.gd`. Check: `makers` (`makers_bot.gd`).
  - `docs/GEAR_EFFECTS.md` — a hall's own weapons and armour: effects (`combat_tune.gd` `EFFECTS`, `Run.stats().fx`), fusing, drops
    (`dungeon_gear.gd`), the skills a door asks for (`dungeons.json` `needs`). Check: `gear` (`gear_bot.gd`).
  - `game/scripts/procs.gd` — a weapon's procs (its row's `procs`), rules alone: the table, and `fire(state, event, ctx)` which answers with what the duel is to do;
    `duel_procs.gd` does it, made only for a weapon that has some and never against a player. `--procs=id:rank,...` gives a duel some. `docs/GEAR_EFFECTS.md`, "Procs". Check: `procs` (`procs_bot.gd`).
  - `game/land/bands.gd`, `game/land/bands.json` — the named bands (six camps of three foes with names, lines, their own laws and set plays; desktop tier, land pack). `docs/BANDS.md`; `--autoplay=gather --band=<id>` fights one.
  - `game/scripts/ground_ink.gd`, `overworld_dress.gd`, `overworld_cel_town.gd` — the drawn world of the cel look on
    the desktop tier (inked ground; trees, rocks and Ballusbag's street props; house and town-wall detail). Loaded with
    `load()` only on Full in the cel look: the phone tier has no memory room for them, so never `preload` them.
  - `game/scripts/ink_ui.gd`, `world_hud_bag.gd` — the menu set of the Medieval Ninja Magic theme in the cel look (paper
    tells you something, brush ink is an action or a name, cloth is what you own; round seals for buttons), drawn as
    kept meshes with no textures, and the bag, the smith, the trader and the clan's screens (`world_hud_clan.gd`) made with it; the other screens turn to paper through `_sheet`, `_box` and `_text` in `world_hud.gd`. New menus take their shapes from `ink_ui.gd`, not `_box`. What can be pressed on a page is listed in `desk_spots.gd`, for the keyboard (`world_hud_keys.gd`) and the gamepad.
  - `game/scripts/world_hud_journal.gd`, `world_hud_lands.gd`, `world_hud_tally.gd` — the scroll (J): the quest page (FOLLOW steers the ember trail), THE LAND
    (with `scroll_slips.gd`, the lines in play when a mark is passed or a land is new; each land's picture, three next goals and what is left, read from the data by where it stands; a new region wants a line in `game/data/scroll.json` and a
    picture from `tools/land_pictures.py`) and THE TALLY,
    which lists every foe, boss, thing gathered and recipe straight from the data, with counts from the save's `tally`. To count something
    new call `Run.tally(kind, id, n)`; after adding a foe run `python3 tools/tally_faces.py` for its picture (`art/face_*.webp`). Check: `tally`.
  - `game/scripts/world_hud_famous.gd`, `game/data/famous.json` — the scroll's fourth page (desktop tier, the land's pack): the game's famous things as prints, stamped by
    their quest, a foe beaten, a flag or a wayside oddity (`seen`), THE RACK, which lists every weapon in the data by family, and HALL FOLK, who lives in the halls (made by `build.py` `hall_folk` from the dwellers in `dungeons.json`; met and helped are `Run.halls()`'s `met` and `paid`). A new sight or character worth finding wants a row there and a picture `art/famous_<id>.webp` (240x142). Check: `tally`.
  - `game/scripts/homecoming.gd`, `game/data/homecoming.json` — what a calmed land gives back to Ballusbag: somebody from there comes to live in the town at LESS BOOKY,
    and its banner goes up on the north road at the top level (desktop tier, the land's pack, made by `scroll_slips.gd`). A new region wants a row for its
    person and its banner, an outfit `npc_home_<land>` (`tools/tailor_import.py` `TOWN`) and a pole in `ROW`. `--home=all` shows everyone. Check: `home`.
  - `game/scripts/survey.gd`, `map_notes.gd` — the mapmaker Nance Ord's fifteen white posts and what she drew on the map
    (`docs/NANCE.md`; check `survey`; both in the east's pack). Her pictures are one sheet made by `node tools/draw_map.js`.
  - `game/scripts/land_map.gd` — the land as a painted map, read off `land.gd` (new land shows by itself; a new region may
    want a colour in `WASH`, a name spot in `NAMES`, signs in `land_map_ink.gd` `GROWS`), a few tiles a frame. `world_hud_mini.gd` is the map
    in the corner and decides what either map may tell of players, foes and camps; `world_hud_map.gd` is the full one.
  - `game/scripts/solids.gd` — solid shapes with tops (rocks, houses, walls, homestead pieces, ledges): what stops a body and
    what it can stand on. `overworld_terrain.gd` holds them per chunk in `chunk.solids`. `overworld_delf.gd` is the Delf's
    ledges as one table of boxes, the test region for height; `node tools/check.js delf` climbs every one of them.
  - `game/scripts/overworld_canopy.gd` — the same for Gibbet Wood: giant pines, decks and rope bridges at `Land.CANOPY`
    (check `canopy`, `canopy_bot.gd`); `overworld_crown.gd` the King's keep in Kingsrubble at `Land.CROWN` (check `crown`); `overworld_mire.gd` the drowned hamlet in Mirefen at `Land.MIRE` (check `mire`); `overworld_cinder.gd` the Cinder Stair in the Ashlands at `Land.CINDER` (check `cinder`); `overworld_prove.gd` the Proving Ground in the Pale Acres at `Land.PROVE` (check `prove`). `overworld_brim.gd` is Brimstone Rocks, the rock towers on the land east of `Land.BRIM_X` (`docs/BRIMSTONE.md`; checks `brim`, `brim-quests`). `overworld_cove.gd` is Malhollow, the limestone plateau, its faced rim and Gordle Scar's ledges in the north-east corner (`docs/MALHOLLOW.md`; checks `cove`, `cove-quests`). `overworld_edge.gd` is Howarth Edge, the village and moor south of Baht'at Moor past `Land.Z_MAX` (to `Land.Z_FAR`), and `edge_walk.gd` its lanterns, mist and the ghost's walk home (`docs/HOWARTH.md`; checks `edge`, `edge-quests`). `overworld_nab.gd` is the Three Nabs, the three hills, Hawton and Batty Arches in the south-east corner past `Land.EDGE_X`, and `nab_race.gd` its fell race and the times board that players share through the relays (`docs/NABS.md`; checks `nab`, `nab-quests`, `nab-board`). `game/land/wayside.gd` (land add-on, desktop tier) is the wayside oddities of those four areas' wild land (`docs/WAYSIDE.md`; check `way`). `game/land/byways.gd` (same pack) is a second set in the older east's wild land and a third in the old land west of Toffley, six small things to do each (`docs/BYWAYS.md`; check `way-by`). `game/land/folk.gd` (same pack) is the people at the regions' buildings, eight with a small job and ten who talk, stood by `regions.gd` (`docs/ODD_JOBS.md`; check `way-folk`). `overworld_tcity.gd` and `overworld_scity.gd` are the cities' new quarters on `Land.PADS` (Toffley's Wells Road and Brook Street, Saltcote's Chapel Rise and Tenter Fields; `docs/CITIES.md`; `--tcity-test`, `--scity-test`, checks `city-quests`, `home-quests`, `towns-quests`), `overworld_hcity.gd` Hawton's Tup Mart and Howarth's Inkpen Yard (`Land.SOUTH_PADS`, `--hcity-test`), `crossing.gd` (Toffley's river floats, check `crossing`) and `dye_rush.gd` (Saltcote's vats, check `dye-rush`) two small games of theirs, and `overworld_board.gd` their notice boards with the sheet they open (check `board`); the east's quest files, `quests_city.json` among them, come in the east's pack (`quests.gd` `EAST`). `sea_gate.gd` and `game/sea/` are the Nowt Sea, the quay, the ninja cruiser *Midnight* with its griffins, fishing, riding one, the rival ship, the King of Nowt and Doreen the kraken (`docs/NINJA_CRUISER.md`; checks `sea`, `sea-wings`, `sea-wool`). A further high place adds its middle to `HIGH` in `overworld_hints.gd` and `war_realm.gd`. `overworld_high.gd` (the land's pack; desktop tier only) stands someone at the top of the six climbs of the old land, a hen, an owl, a gargoyle, a weathercock, a heron and a kettle, and three in the east (a cow on the Cow, a goat on Brimstone's Idol, a snail in Malhollow), drawn from round shapes with no rigged figure; their eleven quests are `game/data/quests_high.json` (`Quests.high()`; packed with the land's pieces, `build.py` `LAND_FILES`), three of them a feat only that script can see (step kind `feat`, the save's `feats`). Check `high` (`high_bot.gd`; `--high-shot=0..8` for a picture). `game/land/rumours.gd` is the townsfolk's rumours of them (rows in the same file's `rumours`; `Quests.talk` asks `tell(npc)` when someone has nothing else to say; heard ones are the save's flags `heard_<id>`, and `heard(land)` lists them for the scroll). Each has a voice, `game/land/voice/high_<id>.ogg` (`tools/audio/high_sfx.py`; `game/land/high_voice.gd` plays it as the hero comes up and at a word).
  - `docs/ASSIZES.md` — the Assizes: five quests that try the hero for what they chose (words in `quests_high.json`; `Quests.standing()` is the verdict and its perk). Check `assize` (`assize_bot.gd`).
  - `game/scripts/mac.gd`, `mac_fight.gd`, `mac_rocket.gd` (SNOT ROCKET, his special move), `mac_look.gd`, `game/data/mac.json` — Mac, the boss nobody can beat, by the footbridge south-west of Ballusbag (`docs/MAC.md`; checks `mac`, `mac-rocket`); in the east's pack.
  - `game/scripts/harry.gd`, `world_hud_harry.gd`, `game/data/harry.json` — Harry the tradesman on the Delf road and the odd things he sells, which all work (`docs/HARRY.md`; checks `harry`, `harry-quests`; his errand is `data/quests_harry.json`); in the east's pack. A material whose row in `crafting.json` has `use` gets a button in the bag, answered by his `use(id)`.
  - `game/scripts/bouts.gd`, `world_hud_bouts.gd`, `game/data/bouts.json` — Old Sumi's ring east of Ballusbag: rematches with beaten bosses, painted in ink, five ranks each, no story touched (`docs/BOUTS.md`; check `bouts`); in the east's pack.
  - `game/scripts/hunts.gd`, `world_hud_hunts.gd`, `game/data/hunts.json` — the Tally Post: three hunts to choose from, a streak, and the marked, fifteen named foes of whom
    three are out each day (put in with the quest foes, `quest_foes.gd`) and only a contract lets the hero fight. `finds.gd`, `data/finds.json`: what else turns up while gathering. `skill_marks.gd` (core,
    `Run.Marks`): what each skill gives at 10, 20, 30... (`skills.json` `marks`), read on the skill's own page. `docs/HUNTS.md`; check `hunts` (`hunts_bot.gd`; `--marked=KEY` stands one before the hero).
  - `game/scripts/region_bot.gd` — finds where a player could get stuck: `node tools/check.js --probe "--autoplay=gather
    --region-test=x0,z0,x1,z1" --timeout=55` lists cut-off patches (TRAP: no way out); a fifth number drops a hero that many times.
  - `game/scripts/view_bot.gd` — asks the drawn triangles what stands between the land's camera and the hero: `node tools/check.js --probe
    "--autoplay=gather --view-test=x0,z0,x1,z1,step"` (check `view`). What comes near the lens thins out (`overworld_dress.gd` `thin_near`,
    `look_through`; desktop tier): a new material on the land must be a `StandardMaterial3D` to take part.
  - `game/scripts/ward.gd` — a clan's ward: what stops strangers crossing the walls of its home square at any height until a
    stretch or the banner is down. Rules on clan.gd's plain state; the hero asks it for every state in `Overworld.wards`.
  - `game/scripts/overworld_shots.gd` — bows, spells and stones on the land that can be seen flying, both ways; wounds that go into the duel; slipping out of a
    duel and the hunt after it. In the east's pack; every number is at its head; `overworld_bows.gd` is what the bows with a trick do. Neither may name the class `Duel` or preload `fx.gd` (that loads the whole duel with the land). `duel_bows.gd` is the same bows' tricks in a duel. `bow_feel.gd` (core) is the bow in a player's hand: the view at the shoulder, mouse look, the shove and mark of a hit. `docs/RANGED.md`; check `shots` (`shots_bot.gd`).
  - `game/scripts/roof_shots.gd` — the same shots in the tower and the halls, held by the HUD (`roof`): an arrow wounds and never kills there, and touches no
    piece or door, so that a hall cannot be solved from afar. In the east's pack. `docs/RANGED.md`, "Under a roof"; check `roof` (`roof_bot.gd`).
  - `game/scripts/butts.gd` — the archery ground west of the tower road (`Land.BUTTS`): rounds, talking targets, four quests (`data/quests_butts.json`). In the
    east's pack, held by `overworld_shots.gd` (`butts`). `docs/RANGED.md`, "The archery ground"; check `butts` (`butts_bot.gd`; `--butts-show=line` for a picture). `butts_board.gd` is its best-scores board, shared as the race times are (check `butts-board`).
  - `game/scripts/elflamps.gd` — the elflamps: lamp trees by twelve country roads that the hero lights by drawing the road's sign (`docs/ELFLAMPS.md`; check `elflamps`; in the east's pack,
    made by `overworld.gd`; `--elflamps=lit` shows them all lit). A thing built beside a road must keep clear of its `WAYS`; `elflamp_bot.gd` `--elf-survey` finds free places. Its two quests are `data/quests_elf.json` (check `elf-quests`).
  - `game/scripts/paper_round.gd` — the paper round of Howarth's street (in the east's pack; `docs/CITIES.md`, "The paper round"; check `paper`).
  - `game/scripts/toff_kit.gd` — the colours and shapes every east builder draws with (`Toff` in them), over `toff_plan.gd`, where Toffley's largest things stand. Preload these, never `overworld_toff.gd`.
  - `game/scripts/overworld_hints.gd` — one-time guidance on the land: a table of hints, when each is of use (`_wanted`) and when it is
    learnt (`_done`). Save keys `hints` and `settings.hints_off`; switched on the MOVES page. Off for the test robots (`--hints` turns it on). Check: `hints`.
  - `game/scripts/neil.gd` — Neil the Seal: a boss asleep at a random spot of the land, a new one every 20 minutes by the clock and the same for every
    player. `game/data/neil.json` is his row and his loot (NEILSEAL ARMOUR, `items.json` `neilseal_*`), `neil_figure.gd` his body, built in code; all in the
    east's pack. `--neil=here` (or `?neil=here`) lays him by the hero, `--neil=x,z` at a spot (check `neil`). His story is seven quests, `quests_neil.json` (`docs/story/NEIL.md`; checks `neil-quests`, `union-quests`); `foreman_figure.gd` is its boss, `neil_help.gd` Neil sliding into a boss fight the hero is losing.
  - `game/scripts/overworld_drain.gd` — BOOOKINESS drains the colour of the whole land view (a colour table on desktop, a grey wash on phones).
  - `game/data/*.json` — content (items, crafting, skills, foes, quests),
    read by `game/scripts/content.gd`; format in `docs/CONTENT_DATA.md`,
    checked offline by `python3 tools/content_lint.py`.
  - `game/project.godot` — project settings and the `Online` autoload.
  - `game/scenes/*.tscn.remap`, `game/.godot/` — scenes, sounds and the font in
    Godot's already-imported binary form. Treat these as fixed assets.
  - `game/assets/rig/`, `game/data/rig.json`, `game/scripts/rig_*.gd` — the
    characters (KayKit bodies under Ashgrave's own gear; `docs/CHAR_PROOF.md`).
    Since Build 22 they and the Cinderlight look (`docs/ART_BIBLE.md`) are the
    default. `?look=classic` on the page URL (`--look=classic` as a game
    argument) gives the look and figures before Build 22; it is kept for one
    release as a fallback. Delete it, with `placeholder_visual.gd`'s share of
    the game, in the release after Build 22 if the owner agrees.
  - `game/art/` — 2D art (Midjourney icons, rarity frames, title backdrop) as plain WebP made by `tools/art_prep.py`, read at run time by `game/scripts/art.gd`; twenty item icons without a pick are drawn by `tools/draw_icons.js`, and the tier IV and V armour's from its own models by `tools/set_icons.py`; `game/fonts/badmen_brush.ttf` is the title's brush face (`game/scripts/brush.gd`). `docs/ASSET_PIPELINE.md`.
- `audio/music/`, `audio/amb/` — music and ambience beds (.ogg and .m4a), outside the pack: the page
  streams them in `<audio>` elements, driven by the `Music` autoload (`game/scripts/music.gd`).
  Short effects are `game/audio/sfx/*.ogg` in the pack, loaded by `game/scripts/sfx.gd`. All are made by
  `tools/audio/music.py` and `tools/audio/sfx.py` (file contract in `tools/audio/CONTRACT.md`); re-run
  those rather than editing the files.
- `loading/` — the loading screen's splash (WebP), outside the pack; `tools/build.py` points `index.html` at it.
- `desk_<hash>.wasm` — the desktop add-on: the grain textures Full quality draws outside the default cel look, fetched
  on the desktop tier in those looks only (`docs/PERF_BUDGET.md`, "Two tiers"). Generated by `build.py` with the game pack.
- `halls_<hash>.wasm` — the dungeon halls' pack, fetched on every tier the first time a hall is entered
  (`docs/PERF_BUDGET.md`, "The halls' pack"). Generated by `build.py` with the game pack.
- `sea_<hash>.wasm` — the ninja cruiser's pack (`game/sea/`; models from `tools/sea_parts.py`), fetched on every tier the first time a hero
  nears the east coast (`docs/PERF_BUDGET.md`, "The sea's pack"). Generated by `build.py` with the game pack.
- `lantern_<hash>.wasm` — the Lantern House (`build.py` `LANTERN_FILES`), fetched on every tier the first time its door is opened (L in Ballusbag);
  only `lantern_gate.gd` and the ledger `lantern_book.gd` are core (`docs/PERF_BUDGET.md`, "The Lantern House's pack"). Generated by `build.py` with the game pack.
- `east_<hash>.wasm` — the builders of the east land's far places (`build.py` `EAST_FILES`), fetched in the background as the
  page opens, on every tier. The core pack is full: a new region's builder script goes here (`docs/PERF_BUDGET.md`, "The east's pack").
- `game_<hash>.wasm` — the built game data: a Godot pack of `game/`, named
  `.wasm` only so the host serves it. Generated; never edit by hand.
- `e452-part0.wasm`–`e452-part2.wasm`, `engine452.js`, `engine452.audio*.js` —
  the stock Godot 4.5.2 web engine (no threads), split in three. `index.html`
  stitches the parts back together and maps `engine452.pck` to the current
  `game_<hash>.wasm`. `engine452.js` has one change of ours (`getNewId`; `docs/PERF_BUDGET.md`, "The page's JS heap"). The engine's file names carry its version so a browser
  never mixes a cached old engine file with new ones; give the next engine new
  names the same way.
- `tools/build.py` — packs `game/` and updates `index.html`.
- `tools/desktop.py` — the Windows/Linux desktop build (stock Godot template + one pack, into `dist/`, not committed); `docs/DESKTOP.md`, with the Steam costs and plan. `.github/workflows/desktop.yml` runs it on demand. `game/scripts/desk*.gd` run only there (the `Desk` autoload is added in the desktop pack alone): the settings screen, the gamepad, the self-updater (`desk_update.gd`; a release tagged `desktop-v*` is what updates installed games). `tools/desktop/` holds the icon and the installer script.
- `tools/launcher.py`, `tools/launcher/`, `tools/launcher_publish.py` — the test launcher: one Windows program that gets and plays Live, Dev and the numbered Playtests, each on its own save, with a test card a version (`tools/launcher/cards/`). Nothing of it is in the game. `docs/LAUNCHER.md`; check `tools/launcher_test.py`.
- `tools/tailor_*.py` — the figures' pieces (`models/mod_*.glb`): `tailor_modular`, `tailor_gear`, `tailor_lineage`, `tailor_import`, `tailor_cast`, run in that order. `tailor_import.py` rigs the parts drawn in Blender (`tools/parts/oni/`, plain meshes), `tailor_round.py` rounds every piece as it is saved, `tailor_hems.py` closes torn hems in source pieces. To see a figure move: `--looktest=proof-line --proof-figs=NAME --rig --proof-move=walk|run|fight`.
- `tools/hall_blades.py` — the dungeon halls' own weapons (`models/wpn_<hall>_<family>.glb`), made with Blender as a Python module (`pip install bpy`): one outline of blade a hall. `docs/GEAR_EFFECTS.md`, "Rank and edge" (fusing against honing) and "How a blade shows it".
- `tools/low_figures.mjs` — the phone tier's lighter clothes: `models/low/`, made from every `models/mod_*.glb`. Run it after a
  piece is added or changed (`node tools/low_figures.mjs`, seconds); `docs/PERF_BUDGET.md`, "Lighter clothes on phones".
- `tools/land_parts.py` — the map's pieces drawn in Blender (`tools/parts/rocks/`: gates, pines, rocks, wayside things; `tools/parts/town/`: Ballusbag) into `game/land/`, which `build.py` packs as `land_<hash>.wasm` (fetched on the desktop tier only; without it the land is drawn plain, `Quality.land()`); `overworld_spots.gd` draws them on the desktop tier in the cel look (`drawn_mesh(key, scatter)`, `GATES`, `WAYSIDE`), `overworld_cel_town.gd` puts up the town (`LANDMARKS`). `game/land/heal.gd`, in the same pack, is what BOOOKINESS does to the land (bare trees, dark lanterns, torn charms and ink mist, or light and blossom), drawn again per chunk when a level changes; its `foe()` gives wild foes the ink shadow and lit mask that say how soon they attack (`--foes=a,b` stands some before a golden camera); `--booky=0..3` sets every region's level for a photograph. `game/land/gags.gd`, in the same pack, puts up the cities' odd things (`tools/parts/gags/`; `docs/CITIES.md`, "The odd things standing about"). `game/land/hall.gd`, in the same pack, draws the tower's five floors (`TIERS`); `--golden=in:x,z,turn --floor=N` photographs one, `--golden=at:x,z,turn` any place on the land.
- `tools/frame_cost.js`, `game/scripts/frame_bot.gd` — what a frame costs, pass by pass and script by script; `docs/PERF_BUDGET.md`, "What a desktop frame costs".
- `tools/region_parts.py`, `tools/region_plan.py`, `game/land/regions.gd` — the regions' own buildings and landmarks between the named places (farms, stilt huts, a leaning pagoda), drawn in code and planned clear of everything else; desktop tier, the land's pack (`docs/ART_BIBLE_CEL.md`, section 11). Run the plan again after adding a place to the land.
- `tools/smoke.js` — loads the build in headless Chromium, fails on script errors.
- `tools/check.js` — runs the game's built-in bots as pass/fail scenarios.
- `tools/play_probe.py`, `tools/play_probe/probe.gd` — plays the shipped game with real key and mouse events and no window, from an empty save, in Godot's own Linux template: `route` (the opening to the first loss, the win and the next goal, with the garlic at each step), `duels` (eight encounters, timed blow by blow), `walk`. Nothing of it is in the game's packs.
- `tools/dungeon_log.js` — the halls' balance log: the hall robot as several players, tables with a verdict, and people's copied runs beside them; `docs/DUNGEONS.md`, "Balance logs: how to read them".
- `tools/midgame.js`, `game/scripts/test_start.gd` — test starts (`--start=act2|act3`, a mid-game save kept apart from the player's own) and the runner that measures the mid and late game with them; `docs/TEST_START.md`.
- `tools/pins/*.json` — what the `pin` scenarios compare the game against.
  Written by `PIN_UPDATE=1 node tools/check.js pin`; never edit by hand.

## Working on the game

Edit `game/scripts/`, then:

```bash
python3 tools/build.py
```

```bash
node tools/smoke.js
```

For anything beyond a small edit, also run the bot checks. They play solo
duels, a tower run, gathering, the story and two-player duels as pass/fail
scenarios (exit 1 on any failure) against a local relay, never the public ones.
Install their dependencies once:

```bash
cd tools && npm ci
```

Every PR runs the quick tier (about 5 minutes: load, the fights, the pins,
download size, two-player, the figures and the fallback look):

```bash
node tools/check.js --quick
```

Add the scenarios your change touches by name (`--quick act1 loot`), and
`budget` by name when you add art, shaders or scripts that load at the start
(the quick tier checks only download size). The whole run (49 scenarios,
about 50 minutes) is for a release to `main`, done by the integration thread:

```bash
node tools/check.js
```

`node tools/check.js load pvp` runs only the scenarios whose names start with
those words, and `--list` shows them all. `--probe "--autoplay=x --wild=thrall"`
runs one client and prints its console, for trying bot modes.

Two kinds of scenario guard a refactor (both explained at the end of
`docs/PERF_BUDGET.md`). `budget` fails when the download or the memory at
fixed stops passes a limit. `pin` (four scenarios, about two minutes) compares
the game's content tables, enemies, character builder and three scenes with
the files in `tools/pins/`; a change that is meant to alter nothing must leave
those files alone.

Commit the source change together with the new `game_<hash>.wasm` and the
`index.html` change that `build.py` makes. `python3 tools/build.py --check`
tells you whether the committed pack matches `game/`.

Scripts ship as plain text and the engine compiles them on load, so no Godot
install is needed to build. `build.py` packs them without their full-line
comments (the engine keeps a loaded script's text in memory); line numbers stay
the same, and `python3 tools/build.py --stripcheck` proves nothing else changed.
The test robots (`*_bot.gd`) are in the pack but are loaded only when a game
argument asks for one: keep it so (`load()` at the point of use, never
`preload`), as `docs/PERF_BUDGET.md`, "Leaner scripts", explains. A script with a parse error only fails when the
game first loads it, so run the smoke test and exercise the feature you touched.

## Things to know

- The source in `game/scripts/` was recovered from the Build 10 pack, which
  held compiled scripts. The code is exact, but the original comments and
  blank-line layout are gone. If the original Godot project turns up, prefer it.
- Never let two scripts name each other (`duel.gd` and its helpers): the engine then keeps both scripts' parsed text for good. The helper
  names the owner, the owner holds it as a `Node` (`docs/PERF_BUDGET.md`, "Scripts that name each other").
- Adding a new scene, sound or font needs the Godot editor to import it; none
  is installed here. New content built in code needs nothing.
- Online play (`game/scripts/online.gd`) uses public MQTT brokers as relays.
  `?relay=ws://host:port` on the page URL replaces the relay list
  (comma-separated for several), which is how to test against a local broker.
  `--autoplay=pvp_a` / `--autoplay=pvp_b` in the `args` of `GODOT_CONFIG`
  (after a `--`) make two clients challenge and duel each other unattended.
- Saves live in the browser's localStorage. Keep the save format in
  `game/scripts/run.gd` backward compatible.
- Players on an older build stay in the same shared world until they reload,
  so keep the message format in `online.gd` compatible across builds.
