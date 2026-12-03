# Code audit (Stage 0, code map)

Audit of `game/scripts/` as it stands on `dev` at 8d8f7ce. Nothing under `game/` was changed. Written for the owner (plain
language first, in the ten findings at the end and in the box below) and for the Stage 4 engineers (function and constant
names throughout, no line numbers, which go stale).

**Regenerate the numbers:** `python3 tools/audit/code_metrics.py` from the repo root rewrites `docs/audit/code_metrics*.csv`
(scripts, functions, cross-script edges, constant tables, unreferenced symbols) and prints a summary; `--top` lists the 40
longest functions, `--members` the fields other scripts reach for most. Every figure below that is not marked "read by hand"
comes from that tool or from a `grep` quoted next to it.

## In one minute (for the owner)

- The game is **about 22,000 lines in 54 scripts** (21,877 lines, 951 functions). **A quarter of it (5,163 lines, 24%) is test
  and debug tooling**, not the game: robot players, screenshot helpers, look-test scenes. Most of that ships to every player in the
  game's data file, and about 2,340 lines of it (the land and duel robots) are compiled every time the game starts.
- **The code is already well-typed.** Every variable declaration at the top of a script, every function parameter and 99.9% of
  return values and local variables carry a type. "Add static typing" (Stage 4 item 5) is mostly done; what is left is
  Dictionaries used as game objects (foes, chunks, the save), which cannot be typed without turning them into proper classes.
- **The biggest memory lever in the code is how characters are made.** Every person on screen (hero, villager, foe, other
  player) is assembled in code from about 50 separate mesh pieces, about 20 materials of its own, none shared with the next
  person, and it is assembled twice at creation. That, not scripts or text, is what the iPhone's memory is spent on in code
  terms, and it is exactly the part that the "better-looking characters" work will replace.
- **Content (items, quests, foes) is about 100 KB of text.** Moving it to data files helps whoever edits it; it will not
  noticeably help memory.
- **Nothing is ever unloaded** except the land's terrain chunks and (on the Safe quality setting) the textures. There is
  also not yet anything per biome to unload: all six biomes share one ground texture set (3.5 MB of graphics memory in total).

## How the numbers were made, and their limits

| Number | Method | Limit |
|---|---|---|
| Lines, functions, function length | parsed `func` blocks to the next unindented line, with triple-quoted shader text skipped | a function's length includes its comments and blank lines inside |
| Typed against untyped | declarations matched by regex (`var x := ...`, `var x: T`, `x: T` parameters, `-> T`) | a declaration typed `Array` or `Dictionary` counts as typed; separate count given for those |
| "Per-frame" functions | the 13 `_process` / `_draw` callbacks outside the test tooling, plus functions they call by name, followed two calls deep (`hot2` in the csv, `depth` column) | name-based: a call `x.foo()` counts if `foo` is defined in exactly one script; it says a function *can* run every frame, not that every branch does. Read by hand for the ones named below |
| Cross-script references ("in" / "out") | sites in script A that name script B through its `class_name`, a `preload` alias, an autoload (`Online`, `Perf`), or the owner reference a part holds (`ow.`, `d.`, `duel.`, and `ow.<part>.`) | misses reaches through `get_parent()`, typed node variables (`hud.`, `hero.`, `player.`) and `world.` in `world_hud.gd` (counted against `overworld.gd` only, though it also serves `world.gd`). So coupling to `FighterVisual`, `Hud`, `World` and `Sfx` is under-stated |
| Unreferenced symbols | whole-word mention count across all scripts, string contents kept so `call("x")` and `has_method("x")` count; also `tools/*.js` and `index.html` | a name that is also a common word can hide a real zero; checks by hand are listed in the dead-code section |
| Memory | none measured here. `docs/PERF_BUDGET.md` is the measured source; this document counts objects, not megabytes | where a megabyte figure appears it is quoted from that file |

## 1. Every script

Columns: lines; functions; longest function in lines; what it is responsible for; **in** = how many other scripts name it
and how many reference sites; **out** = how many other scripts it names and sites. Flags: **T** test/debug tooling,
**D** content data, **R** rig (flag-only, left out of the release pack by `tools/build.py`), **S** compiled at game start
(reachable from the autoloads and the main scene by `class_name`/`preload`), **.** not in the release pack.
There is no `game/shaders/` directory: all 9 shader programs are strings inside scripts (section 8).

| Script | Lines | Fns | Longest | Flags | Responsible for | In: scripts / refs | Out: scripts / refs |
|---|---:|---:|---:|---|---|---:|---:|
| `overworld_bot.gd` | 2,168 | 93 | 179 | TS | Land test robots (tour, gather, golden shots, agility, quest robots) and screenshot timing. | 5 / 16 | 15 / 572 |
| `world_hud.gd` | 1,294 | 76 | 83 | S | HUD for land and tower plus bag, shop, lists, skills, quests, map, players, talk, perks screens. | 3 / 10 | 13 / 283 |
| `world.gd` | 946 | 38 | 113 |  | The tower scene root: tier geometry, entities, movement, camera, duels, interact (unsplit). | 2 / 16 | 15 / 148 |
| `rig_visual.gd` | 941 | 53 | 120 | R. | KayKit rig figure (glb, atlas, clips, gear), flag-only, parallel to `placeholder_visual`. | 3 / 15 | 7 / 106 |
| `duel.gd` | 914 | 31 | 168 | S | Duel scene root: all duel state, player input, parry/slash/damage rules, rewards, result, hand-back. | 18 / 930 | 17 / 140 |
| `tex_kit.gd` | 909 | 32 | 72 | S | Shader strings and cached materials for ground, water, trees (used) and look-test surfaces (not used in play). | 4 / 76 | 2 / 2 |
| `perf.gd` | 901 | 46 | 55 | S | Autoload: crash breadcrumb and death diagnosis, restart banner, performance overlay, debug dumps, physics-server workaround. | 1 / 3 | 8 / 35 |
| `soak_bot.gd` | 750 | 33 | 98 | T | Long-run memory soak robot and debug switches. | 1 / 1 | 15 / 76 |
| `quest_data_side.gd` | 694 | 0 | 0 | DS | Side quests and idle talk as constant tables. | 2 / 5 | 0 / 0 |
| `overworld_terrain.gd` | 689 | 31 | 73 | S | Chunk streaming, ground and water meshes, scatter, gather nodes, spawn records, collision (`_blocked`). | 7 / 51 | 8 / 214 |
| `hud.gd` | 664 | 34 | 79 | S | Duel HUD: bars, tells, buttons, swipe input, result screen. | 1 / 2 | 5 / 158 |
| `world_bot.gd` | 662 | 25 | 56 | T | Tower test robots and wall checks. | 1 / 4 | 7 / 54 |
| `placeholder_visual.gd` | 654 | 24 | 211 | S | The code-built character: body, limbs by IK, weapons, trails, animation by tweens (`_build` 211 lines). | 14 / 44 | 3 / 44 |
| `overworld_hero.gd` | 615 | 30 | 90 | S | Hero movement, dash, sub-stepping, unstick, follow camera, stat refresh. | 8 / 53 | 7 / 168 |
| `run.gd` | 581 | 51 | 48 | S | The save and character progress: data, migrate, stats, skills, perks, rewards, quality setting, session state. | 32 / 725 | 6 / 52 |
| `rig_check.gd` | 564 | 19 | 257 | T. | Automated checks of the KayKit rig (clips, bones, poses), run by the bot suite. | 2 / 14 | 4 / 35 |
| `tex_looktest.gd` | 556 | 22 | 84 | T | Debug scene comparing texture treatments. | 1 / 1 | 6 / 120 |
| `quest_data_act1.gd` | 551 | 0 | 0 | DS | Act 1 quests, lore, barks, idle talk as one constant table. | 2 / 6 | 0 / 0 |
| `overworld.gd` | 541 | 22 | 141 | S | Land scene root and state bus: setup, per-frame order, biome change, periodic save, map texture, look-test and asset-test code. | 12 / 687 | 20 / 125 |
| `quest_data_act2.gd` | 495 | 0 | 0 | DS | Act 2 part one quests, lore, barks, idle talk as constant tables. | 2 / 6 | 0 / 0 |
| `quests.gd` | 426 | 30 | 48 | S | Runs quest data: steps, NPC talk, kill and reach hooks, tracker, journal text. | 8 / 99 | 8 / 54 |
| `online.gd` | 318 | 19 | 39 | S | Autoload: MQTT relay connections over WebSocket, presence, direct messages. | 8 / 48 | 1 / 12 |
| `overworld_interact.gd` | 305 | 9 | 91 | S | What is near the hero each frame, foe spawn and chase, prompt, interact, gathering, beasts, taskmaster. | 3 / 9 | 12 / 175 |
| `duel_fx.gd` | 287 | 23 | 21 | S | Duel camera, shake, sparks, hit-stop, slow motion, vibration. | 6 / 28 | 3 / 120 |
| `land.gd` | 269 | 20 | 17 | S | The open land as data and pure functions: biomes, river, lake, roads, heights, colours, places, foes, gather nodes. | 18 / 311 | 0 / 0 |
| `rig_looktest.gd` | 261 | 10 | 81 | T. | Debug scene showing the rig at several framings. | 1 / 2 | 5 / 18 |
| `duel_pvp.gd` | 246 | 11 | 93 | S | Player-versus-player turn protocol over the relay. | 4 / 12 | 9 / 165 |
| `duel_enemy.gd` | 237 | 10 | 64 | S | Enemy state machine, combo choice, how a strike resolves, side foes in a pack. | 3 / 6 | 10 / 242 |
| `overworld_travel.gd` | 228 | 14 | 30 | S | Fast travel between discovered places (markers, jump, arrival, refusal rules); has its own `_process`. | 3 / 7 | 8 / 80 |
| `overworld_duels.gd` | 224 | 11 | 44 | S | Starting land duels (pack grouping), cleanup, the PvP handshake and aftermath. | 7 / 20 | 11 / 157 |
| `enemy_def.gd` | 217 | 4 | 118 | S | Enemy definition plus the builders of enemy stats and attack patterns, in code, by tier and wild kind. | 7 / 14 | 4 / 25 |
| `overworld_places.gd` | 211 | 7 | 97 | S | Village and places built in code: houses, stalls, NPC figures, stations, tower gate, walkers. | 2 / 5 | 5 / 84 |
| `mesh_kit.gd` | 202 | 8 | 41 | S | Mesh builders (lathe, tube, blade, horn, shield) with a result cache, and `merge`. | 7 / 81 | 0 / 0 |
| `duel_posture.gd` | 191 | 17 | 34 | S | Posture, break and execution rules for both sides. | 4 / 25 | 7 / 142 |
| `duel_bot.gd` | 176 | 8 | 46 | TS | Duel test robots (solo and PvP) and screenshot timing. | 3 / 5 | 5 / 164 |
| `arena.gd` | 167 | 3 | 132 |  | Backdrop, sky and lights of the standalone duel scene (`duel.tscn`), reached only by test flags. | 0 / 0 | 4 / 9 |
| `craft.gd` | 165 | 8 | 17 | S | Skills, materials, recipes, perks as constants; xp curve; craft rules and checks. | 8 / 63 | 2 / 17 |
| `items.gd` | 162 | 8 | 44 | S | Item tables (weapons, armour, ranged, spells, sets) and the hero's look from gear. | 10 / 61 | 1 / 1 |
| `overworld_sky.gd` | 154 | 6 | 30 | S | Sky, sun, ambient light and fog by time of day and biome; rain. | 4 / 16 | 3 / 12 |
| `duel_stage.gd` | 153 | 10 | 32 | S | Places the duel in the host world; seats side foes; switches target. | 3 / 11 | 6 / 74 |
| `overworld_kit.gd` | 147 | 6 | 59 | S | Static prop mesh and material cache (`mat`, `mesh`) and the `_part` helper. | 4 / 110 | 1 / 22 |
| `combat_tune.gd` | 130 | 0 | 0 | DS | Combat feel and rule numbers (`B1`, 80 keys) and sound layers as constant tables. | 8 / 106 | 0 / 0 |
| `fighter_visual.gd` | 108 | 14 | 12 | S | Base class every figure implements, plus the rig on/off switch and the hero factory. | 14 / 53 | 4 / 10 |
| `story.gd` | 104 | 7 | 13 | S | Inscriptions, enemy barks, heir letters, relics, lore backfill. | 7 / 23 | 6 / 16 |
| `overworld_remote.gd` | 101 | 4 | 59 | S | Publishing our position; showing, easing and removing other players. | 2 / 5 | 9 / 49 |
| `rig_looks.gd` | 94 | 1 | 64 | R. | Maps the game's look data to what the rig shows (sword, shield, armour). | 1 / 2 | 1 / 2 |
| `anim_pack_visual.gd` | 90 | 7 | 15 |  | Dead. Would map animation-pack clips to figure actions; nothing instantiates it. | 0 / 0 | 1 / 1 |
| `tiers.gd` | 88 | 4 | 33 | DS | Tower tier themes and room rectangles, as data and a few functions. | 6 / 25 | 0 / 0 |
| `quality.gd` | 82 | 6 | 26 | S | The two quality levels (full, safe) and what each switches. | 1 / 10 | 0 / 0 |
| `sfx.gd` | 70 | 3 | 25 | S | Sound effects pool, layered stacks, the ambience loop. | 4 / 7 | 1 / 5 |
| `quest_data_core.gd` | 62 | 0 | 0 | DS | The five quests that shipped before Act 1, as constant data. | 1 / 2 | 0 / 0 |
| `rig_clips.gd` | 62 | 0 | 0 | R. | Rig clip names and action-to-clip tables. | 2 / 100 | 0 / 0 |
| `rig_cycle.gd` | 26 | 2 | 12 | T. | Debug counter that cycles scenes to test rig release. | 1 / 2 | 5 / 7 |
| `attack_def.gd` | 25 | 1 | 8 | S | One enemy attack (direction, windup, damage, flags) as a Resource. | 9 / 62 | 0 / 0 |

Totals by kind: tooling/debug **5,163 lines** (8 scripts: `overworld_bot`, `world_bot`, `soak_bot`, `duel_bot`, `rig_check`,
`rig_cycle`, `rig_looktest`, `tex_looktest`); the flag-only rig **1,097** (`rig_visual`, `rig_clips`, `rig_looks`); content
tables **2,020** (`quest_data_*`, `combat_tune`, `tiers`); dead **90** (`anim_pack_visual`); standalone duel backdrop **167**
(`arena`, used only by test flags, see dead code). That leaves **13,340** lines of runtime game logic and UI (61%).
The release pack (`game_108f85871d.wasm`, 3.85 MB) holds 48 of the 54 scripts (19,929 lines, 737 KB of source); the six
`rig_*` scripts (1,948 lines) are left out by the build.

## 2. Largest and most tangled files, ranked

Ranked by how much would be hurt by touching them, not by size alone. "Reads" counts are reference sites from other scripts.

**1. `world_hud.gd`, 1,294 lines, 76 functions.** One `Control` that is the HUD for both the land and the tower and also nine
full screens (explore HUD, bag/gear and shop, craft and store lists, skills, quests/journal, map, players, talk, perks) plus the
title and the Unstuck dialog. It is duck-typed against either scene root (`world: Node3D`; reads `world.is_land`,
`world.ents`, `world.hero_pos`, `world.cam`, calls `world.mover.dash_ready()` only in the land, `world.has_method("unstuck")`).
About 36 `Run.data` reads, 282 reference sites into 12 scripts. Long functions: `_draw_explore` (83), `_draw_gear` (77),
`_press` (62), `_use` (57), `_jr_refresh` (53), `_draw_map` (42), `_draw_list` (38), `_draw_players` (35). Each screen has a
`_draw_x`, a `_press_x` and a set of `_x_rect` helpers, and its own cached state (`_jr*` for the journal, `_talk*`, `_trk`,
`_mk`). **A split falls naturally per screen**, with a small shared draw kit (text, box, diamond, wrap) under them; the screens
do not call each other except through `open()` and `screen`.

**2. `duel.gd`, 914 lines.** Already split into six parts (`duel_fx`, `duel_posture`, `duel_enemy`, `duel_stage`, `duel_pvp`,
`duel_bot`), but the root still owns all state: **930 reference sites from 18 scripts**, the most-read being `EState` 67,
`e_state` 49, `enemy` 47, `e_timer` 38, `hud` 33, `def` 29, `pvp` 26, `p_state` 22. `_ready` is 168 lines (builds the six
parts, parses 12 kinds of command-line argument, has a standalone branch for `host == null`, builds camera, Sfx, sparks, HUD).
Rules functions: `_slash_hit` (47), `_hurt` (45), `_parry` (38), `_end` (37), `input_swipe` (35), `_finish` (33), `input_spell`
(31), `input_ranged` (28), `input_dodge` (25). Split points: setup and arguments out of `_ready`; the six `input_*` handlers;
damage and parry rules; ending, rewards and hand-back (`_finish`, `_end`, `_bank_kill`, which also reach `Run`).

**3. `run.gd`, 581 lines, 51 functions.** **725 reference sites from 32 of the other 53 scripts**: the whole game reads its
save through `Run.data`, an untyped Dictionary of 47 keys (357 `Run.data` references outside `run.gd`; lines mentioning it: 87 in
`overworld_bot.gd`, 36 in `world_hud.gd`, 31 in `world.gd`, 25 in `duel.gd`). It does six unrelated jobs: save, load and
`_migrate` (with `SAVE_VERSION`, which must stay backward compatible); the quality setting (13 functions, about 70 lines:
`quality_level`, `quality_allows`, `set_quality`, `quality_tune_light`, `quality_tune_sky`, web settings); derived combat
`stats()`; skills, mastery and perks; inventory and materials; win/lose rewards (`on_win` 48 lines). Plus session state in
static variables (`captions`, `xp_log`, `encounter`, `spawn`, `session_slain`). Natural split: Save, Quality, Stats, Rewards.

**4. `overworld.gd`, 541 lines.** The state bus of the land: **687 reference sites from 12 scripts** (`hero_pos` 162, `hud` 48,
`hero` 39, `_chunks` 33, `hero_yaw` 30, `near` 27, `_gather` 21, `_bot` 20). `_ready` is 141 lines. About 180 lines are
look-test and asset-test code (`_looktest_setup` 80, `_lt_actor` 36, `_assettest_setup` 20, `_lt_aabb`, `_lt_load`, reports) and
82 of its 541 lines are debug hooks of some kind (counted by `debug_hook_lines` in the csv). The debug block lifts out whole.

**5. `world.gd`, 946 lines.** The tower scene root, unsplit; it does in one file what the land does in ten
(see the duplicates section). `_ready` 113, `_build_geometry` 78, `_spawn_entities` 90, `interact` 47, `_process` 48. Split:
tier geometry and entity spawn from the player loop; the duel hand-off and `hero_swap` are shared with the land.

**6. `perf.gd`, 901 lines, an autoload loaded in every session.** Five jobs: the crash breadcrumb and death diagnosis that
index.html reads (about 180 lines: `_crumb_*`, `_death_*`, `counts_as_memory_death`, `_auto_safe_check`, `_on_death`), the
restart banner UI (about 90), the performance overlay and monitors (about 130), debug and benchmark dumps (about 200:
`_breakdown`, `_world_dump`, `_terrain_bench`, `_world_live`, `_qswitch`), and an engine workaround inside `_ready` (stopping
both physics servers; see `docs/PERF_BUDGET.md`). The crumb half is genuinely needed in release; the debug quarter is not.

**7. `overworld_bot.gd`, 2,168 lines, the largest script in the project, and not game logic.** Test robots for the land
(`tour`, `gather`, golden-path shots, agility, quest bots). `_qb_main` (179) and `agility_input` (161) are two of the five
longest functions. It reaches into 15 scripts at 572 sites, so it is the most coupled script, and it is the reason many
fields of `Overworld`, `Run` and `HUD` cannot be renamed safely. `overworld.gd` and `world.gd` `preload` it, so it is
compiled at start-up in every session (80 KB of source).

**8. `overworld_terrain.gd`, 689 lines.** Chunk streaming (`_update_chunks`, `_run_job`), ground and water meshes, scatter
placement (`_step_row`, `_place` 73), gatherable nodes (`_add_node`), fishing spots, foe and beast spawn records, beast meshes,
the texture/flat switch (`_apply_look`, `_follow_quality`) and collision (`_blocked`). 214 reference sites out into 8 scripts.
Split points: the job runner and range logic, placement and spawn records, collision, the quality re-mesh.

**9. `tex_kit.gd`, 909 lines.** Roughly half is for the debug look-test scene only (the `solid`, `cards`, `armour`, `banner`
materials and their shader strings, the `SOURCE` treatment). The release game calls only `terrain`, `water`, `build_ground`,
`build_water`, `tree_mat`, `tree_cards_*`, `tex`, `*_ready`, `world_pal`, `clear`.

**10. `placeholder_visual.gd`, 654 lines.** `_build` is one 211-line function that builds a whole character (see section 7);
`play` (84) maps actions to tweens; `_process` runs a per-figure solve every frame. Its twin `rig_visual.gd` (941, `play` 120,
`_build` 94) is flag-only.

Also notable: `overworld_hero.gd` (615; movement, dash, unstick, camera, stats refresh, 58 scalar constants; `_step` 90),
`overworld_places.gd` (`_add_place` 97), `duel_pvp.gd` (`_pvp_message` 93 lines of one `match`), `enemy_def.gd` (`make_for` 118,
content woven into a function, see section 4).

## 3. Duplicated logic

Each line is an estimate of the lines on both sides.

| # | The same job | Side A | Side B | Lines |
|---|---|---|---|---|
| 1 | **The hero-and-world loop**: per-frame order, movement and walkability, camera, nearest-thing scan, prompt, interact, duel start and finish, unstuck/settle | tower: `world.gd` `_process` 48, `_move_hero`, `_settle`, `_settle_from`, `_free`, `unstuck`, `_update_camera` 17, `_check_surroundings` 24, `prompt`, `interact` 47, `_start_duel` 22, `duel_done` 31 (about 300) | land: `overworld.gd` `_process` 38 and the parts `overworld_hero` (`_move_hero`, `_step`, `_camera`, `settle_position`, `manual_unstuck`), `overworld_interact` (`_check_surroundings` 74, `prompt`, `interact` 91), `overworld_duels` (`_start_duel` 30, `duel_done` 44) (about 560) | about 860 |
| 1a | within it, near-verbatim: **swap the hero between rig and primitive visual** | `world.gd` `hero_swap` 30 + `_hero_follow_quality` 8 | `overworld.gd` `hero_swap` 20 + `hero_follow_quality` 8 | 66 |
| 1b | within it, near-verbatim: **hand a fight to `Duel`** (build foe list, `Duel.new()`, set `host`, `player`, `foes`, hide HUD) and take it back (`duel_done`, remove slain, restore hero, save) | `world.gd` `_start_duel` + `duel_done` | `overworld_duels.gd` `_start_duel` + `duel_done` | 127 |
| 2 | **Environment, sky and sun**: `Environment` + `ProceduralSkyMaterial` + `Sky` + filmic tonemap + fog + `WorldEnvironment` + shadowed `DirectionalLight3D` | `world.gd` `_build_env` 34 | `overworld_sky.gd` `_build_sky` 27, `arena.gd` `_ready` (about 55 of 132), `tex_looktest.gd` `_build_stage` (about 35 of 70) | about 150 |
| 3 | **The two HUDs**: font load with fallback, radial vignette `GradientTexture2D`, outlined text (`_text`), `_diamond`, caption, banner/floater, `GOLD`, touch handling | `hud.gd` (664) | `world_hud.gd` (1,294) | about 120 shared, plus parallel structure; `perf.gd` loads the same font a third time |
| 4 | **A figure's visual and motion**: trail ribbon, flash and tell tweens, metal/cloth materials, action-to-pose mapping | `placeholder_visual.gd` (`_update_trail` 27, flash, `_metal`, `_cloth`, `play` 84) | `rig_visual.gd` (`_update_trail` 30, flash, steel/cloth, `play` 120) | about 250, by design while the rig is behind a flag |
| 5 | **Putting a character in the world**: `PlaceholderVisual.new()`, `add_child`, `configure(look)`, scale and shield flag | `overworld_interact` (foe spawn), `overworld_remote` (other players), `overworld_places` (NPCs, walkers) | `world._spawn_entities`, `duel._ready` (extra pack fighters via `placeholder_fighter.tscn`), `hero_swap` ×2 | 7 sites, each about 8-15 lines |
| 6 | **Command-line arguments** (`--skills=`, `--equip=`, `--autoplay=`, `--golden=`, `--shot=`) parsed separately | `overworld.gd` `_ready` (11 `--` options) | `duel.gd` `_ready` (12), `world.gd` (9), `fighter_visual`, `perf` (4), `run`, `soak_bot` (8) | about 90 |
| 7 | **Screenshot timing** `_take_shot_if_due` | `world.gd` 13 | `overworld_bot.gd` 34, `duel_bot.gd` 46 | 93 |
| 8 | **Material factories**: five unrelated ways to make a `StandardMaterial3D` (section 8) | `overworld_kit.gd` `mat`, `tex_kit.gd` `flat_mat`, `world.gd` `_glow_mat` and 6 more `.new`, `arena.gd` 4 | `placeholder_visual.gd` `_metal` and 7, `rig_visual.gd` 8 | 38 `.new` sites |
| 9 | **Foe stat scaling** | `EnemyDef._scale_damage` | the same double loop inline at the end of `make_for` | 10 |

The land/tower pair (rows 1 and 2) is the one the brief names. The land side is already split into parts; the tower is the
older code and was never brought across. Rows 3 and 5 are the cheapest to remove and have the widest reach.

## 4. Content hard-coded in scripts

219 top-level literal tables (constant or static Dictionaries and Arrays, `code_metrics_tables.csv`) hold 2,529 lines. The
whole of the data-like text is about **103 KB of source** (quest data 56 KB, `land` 14 KB, `craft` 9 KB, `items` 8 KB,
`combat_tune` 6 KB, `story` 5 KB, `tiers` 4 KB), 14% of the 737 KB of script source in the pack.

**Already data (const table, can be lifted out as it is):**

| Content | Where | Size | Shape |
|---|---|---|---|
| Quests: 26 quests (5 core, 7 act 1, 5 act 2, 9 side) with offers, steps (`do`: bring, kill, reach, choose), choices, finishes, rewards, plus `LORE`, `BARKS`, `IDLE` talk | `quest_data_core/act1/act2/side.gd` | about 1,500 lines, 56 KB | **Moved to data in Build 15 as `const` Dictionaries inside four `.gd` files** (pasted from `docs/story/*.md`; schema in `docs/STORY_BIBLE.md` section 9). `Quests._build()` merges the four into one static Dictionary on first use and `quests.gd` (426 lines) only runs them. They are data in shape but still code files compiled at start, and the engine keeps them resident. Not yet a JSON/Resource file |
| Combat tuning: 80 numeric and colour keys (`B1`), 7 sound-layer stacks (`LAYERS`), `CV` | `combat_tune.gd` | 130 lines | table, already commented per key |
| Items: 6 weapons, 11 armour/shield/ring, 2 ranged, 3 spells, 2 sets, starting kit | `items.gd` | about 35 lines | table. Prices are in the rows, so **the smith's stock is "every item with a price"**; there is no separate stock list |
| Skills 15, materials 22, recipes 30, perks 9, tool names | `craft.gd` | about 100 lines | table |
| Land: biomes 7 (names, colours, region foe), foes 9 (stats, look), gather nodes 12, places 22, houses 7, roads 6 | `land.gd` | about 80 lines | table |
| Tower themes 5, lesser-foe names | `tiers.gd` | 7 lines | table (but see below for the layouts) |
| Scatter density by biome (`TABLES`), NPC looks 7, walker loops 3, character `STYLES` 6, `SMALL_TALK`, `NPCS`, `HEIR_LETTERS` 6, `INSCRIPTIONS` 5, `RELICS` 5, `BOONS` 7, sky keyframes (`SUN_ENERGY`, `SUN_PITCH`, ...), `COMBOS` 6 | various | each 3-10 lines | table |
| Texture grading (`TEX_MEAN` 18, `GRADE` 17, `SOLIDS`, `TREE_KINDS`, `ARMOUR`) | `tex_kit.gd` | about 55 lines | table; mostly look-test only |

**Woven into logic (needs work to lift out):**

| Content | Where | Size | Why it is not table-shaped |
|---|---|---|---|
| **Foe attack patterns and enemy stats** for the 5 tower archetypes, tier scaling, elite/lesser variants, archers and casters | `enemy_def.gd` `make_for` (118 lines, a `match floor_n` with `AttackDef.make` called through a Callable alias `m.call(L, 1.0, d)`, **32 call sites**), `make_encounter` (28), `make_wild` (30) | 217 lines | arrays of `[direction, windup, damage-multiple, flags]` buried in constructor calls; the damage is `d * 1.3` expressions. Lifting needs a small attack-spec format first |
| Tower tier layouts (room rectangles, wall pieces, torch and pillar positions, per-tier specials) | `tiers.gd` `rects` (33), `world.gd` `_wall_layout`, `_build_geometry` (78), `_spawn_entities` (90) | about 250 lines | position lists inside functions with `match tier` and mirroring maths |
| Gear to look mapping (what each item looks like on the hero) | `items.gd` `hero_look` (44 lines, 7 Dictionary literals, 24 string-key reads) | 44 | a function |
| Item descriptions and compare text | `items.gd` `describe` (24), `world_hud.gd` `_compare` | about 36 | string assembly |
| Dialogue, prompts and captions in logic | `Run.captions.append("...")` and `announce`/`banner` calls: `duel.gd` 22, `overworld_interact.gd` 14, `quests.gd` 12, `run.gd` 8, `world.gd` 7, `overworld_duels.gd` 6 | about 75 literal lines | strings inside functions. The prompt words (`PROMPTS` in `overworld_interact`) and the station verbs inside `prompt()` are small tables inside code |
| UI palette and layout | 101 `Color(` literals in `hud.gd`, 107 in `world_hud.gd`, 27 in `overworld_places.gd`, 17 in `world.gd` | about 250 | inline colours, no named tokens; rect layouts are numbers inside `_rects()` / `_buttons()` |
| Tuning numbers outside `combat_tune.gd` | 276 `const NAME := number/Vector/Color` lines in 31 scripts (`overworld_hero` 58, `tex_kit` 35, `placeholder_visual` 19, `overworld_sky` 14, `perf` 14, `duel` 10, ...), plus unlabelled literals in code | 276 lines | already named constants, but spread over scripts; `combat_tune.gd` shows the intended pattern |
| Character builds | `placeholder_visual.gd` `_build` (about 100 numeric part sizes and offsets) | 211 | geometry as code, see section 7 |

## 5. Per-frame cost in code

The 13 per-frame callbacks outside the tooling (17 counting the four tooling scripts) are `Overworld`, `World` and `Duel` `_process` (the three scene roots),
`OverworldTravel._process`, `Hud` and `WorldHud` `_process` and `_draw`, `PlaceholderVisual` and `RigVisual` `_process`,
`Online` and `Perf` `_process` (autoloads) and `Arena._process`. Parts (`overworld_*`, `duel_*`) have no `_process` of their
own except `overworld_travel`; the owner calls them in order (so "the order in `_process`" is the frame). Read by hand:

| Where (function, script) | What it does every frame | What it allocates or wastes | Scale |
|---|---|---|---|
| `Hud._process` + `_draw` (duel HUD) | `queue_redraw()` unconditionally, so every draw command is rebuilt every frame; 4 `Array.filter(lambda)` over `_trail`, `_banners`, `_floaters`, `_streaks` | 4 new arrays and 4 closures per frame; every effect is a Dictionary (`t.t`, `b.age`, `f.age`, `st.a`); `_rects()` returns a new 8-entry Dictionary of `Rect2` on each call (from `_draw_buttons` and input); `_text` does `get_string_size` then `draw_string_outline` then `draw_string` (shapes the string 3 times); `_diamond`, `_chevrons`, `_arrow` build `PackedVector2Array` literals | about 20-40 text draws a frame |
| `WorldHud._process` + `_draw_explore` (land and tower HUD) | `queue_redraw()` unconditionally; loops **every entity in `world.ents`** (all loaded chunks, walkers and remote players) calling `e.get("height")`, `distance_to`, `cam.is_position_behind`, and for those within 22 m `unproject_position` and a `_text` | per foe a Dictionary literal for the colour (`{"guardian":..,"elite":..}.get`); `"%d gold     %d flasks"`, `"Combat %d     Total level %d"` and others formatted every frame; `_buttons()` builds a 7-entry Dictionary of `Rect2` per frame; `prompt()` rebuilds a station-verb Dictionary literal; `_pops.filter(lambda)`. **It does cache the journal text and tracker by `Quests.rev`** (`_jr_*`, `_trk`, `_mk`), which is the pattern to copy | O(all entities) plus tens of outlined text draws; screens (`_draw_gear` 77 lines, 23 allocation sites) redraw fully each frame while open |
| `PlaceholderVisual._process` → `_solve` (every figure, every frame) | two-bone IK for 2 arms and 2 legs: about 16 `global_transform` writes, 4 `_place` and 2 `_bend` calls per side, `Basis` and `Transform3D` temporaries | `for side in [-1.0, 1.0]` array literal; **14 string formats per figure per frame** to look up parts (`_limbs["ua%d" % side]`, `"fa%d"`, `"th%d"`, `"sh%d"`, `_joints["el%d"]`, `"hd%d"`, `"kn%d"`) into Dictionaries; `_update_trail` appends 2-element Arrays while a swing trail is on. Runs for every figure alive whether or not it is on screen | village at the title: 11 figures; more with foes within 60 m and remote players |
| `OverworldInteract._check_surroundings` (land) | loops all `ow.ents`; `ow.near = {}` a new Dictionary; per wild foe within 60 m spawns a `PlaceholderVisual`, **`EnemyDef.make_wild(e.wild).look` (builds a full enemy definition with its AttackDef Resources only to read `.look`)** and `configure`s it (second full build); frees it again beyond 75 m; moves it, `Land.walk_height` (about a dozen `sin` calls) per walking foe | Dictionary-keyed entity reads (`e.pos`, `e.node`, `e.home`, `e.type`); a hero walking along the 60/75 m boundary rebuilds and frees the same foe figure repeatedly | the entire entity list, twice a frame (here and in `WorldHud`) |
| `OverworldRemote._tick_remote` (land, only while online) | for each remote player: `JSON.stringify(p.get("eq", {})) + str(p.get("up", 0))` to detect a gear change; a `"%s  Lv %d  (%d-%d)"` label; `Land.walk_height` | **a JSON string and a label string per remote player per frame**, `.keys()` array, Dictionary entities | number of players (public relay, unbounded in principle; `SNAP_DIST`, 95/110 m range) |
| `OverworldSky._apply_light` (land) | about 12 Color lerps and 10 property writes on `Environment`, `ProceduralSkyMaterial` and `DirectionalLight3D` **every frame**, even though the day cycle is 480 s | Color/Vector temporaries (value types, no heap); `_key(...)` interpolates const arrays. **Unmeasured lead:** writing sky material colours each frame likely re-renders the sky/radiance each frame; `docs/PERF_BUDGET.md` found sky radiance 256 to 64 saves 0.65 MB, and no one has tested updating at a lower rate | 1 call per frame |
| `OverworldTerrain._update_chunks` (land) | 25 `Vector2i` adds and `_queue.has(k)` (linear) per frame; `_queue.sort_custom(lambda)` whenever more than one is queued; `ow._chunks.keys()` array each frame for the range check; build job under a 3 ms budget (`BUDGET_USEC`) | a closure and a keys array per frame; the build job allocates Dictionaries and step Arrays (`[[STEP_GROUND]]`, `[STEP_ROW, cz]`) | up to 25 chunks needed; 49 may be loaded |
| `OverworldHero._move_hero` → `_step` → `_try_move` → `_advance` → `OverworldTerrain._blocked` | per sub-step two `_advance` calls, each one or up to four `_blocked` calls | `_blocked` allocates `[-1, 0, 1]` twice, builds 9 `Vector2i` and does 9 Dictionary lookups plus a loop over each chunk's obstacle list, per call, several calls per frame. `Run.stats()` is throttled to once a second (good) | frame rate times sub-steps |
| `Online._process` (autoload) | polls each relay link; `players.keys()` and `_seen.keys()` | **two new arrays every frame** while online and idle; `[OPENING, HELLO]` literal | small, but constant |
| `World._process` (tower) | 8 `Input.is_key_pressed` calls; `_update_camera` with `dists` array literal `[3.3, 2.6, 2.0] if showcase else [5.2, ...]` and `cam.look_at`; `Online.publish_state({...})` Dictionary every 3 s | per frame array; entity loop in `_check_surroundings` | tower scene |
| `Duel._process` | `fx._update_camera`, then `bots._take_shot_if_due()` and `bots._hold_check()` (test hooks run in release too), then the player, posture and enemy ticks | small; `Hud` and fighter visuals above are the cost | per duel |
| `Perf._process` (autoload) | crumb timer (a write every 4 s), banner clock, and, only with `?perf=1`, per-frame appends to `_times`, `_durs` | negligible in release | |
| Tweens (event-driven, not per frame) | `PlaceholderVisual._pose` creates one `Tween` with 4-6 `tween_property` per windup/strike/dodge; `_glow` and `_flash` one each; `Duel`, `DuelFx`, `DuelStage` several; `get_tree().create_timer(...).timeout.connect(lambda)` in `duel`, `duel_fx`, `duel_posture`, `sfx` | one Tween plus closures per action per figure (previous one is killed first) | 14 `create_tween` and 50 lambda sites in all of `scripts/`, most in tooling; a fast pack duel makes tens a second |

Other repeated work: `Perf._ready` stops both physics servers because they leaked a 16 KB group every 64 ticks
(`docs/PERF_BUDGET.md`); no script uses physics bodies at all. Every `Duel` makes its own `Sfx` with a pool of 12
`AudioStreamPlayer` nodes on top of the scene's `Sfx` (24 alive in a duel); streams are shared. `Land.biome()` returns
Strings and is called per entity per frame (`walk_height` → `height` → `biome`).

## 6. Untyped GDScript in hot paths

The headline is that **there is almost none**:

| What | Typed | Untyped |
|---|---|---|
| Top-level `var` / `static var` | 677 | 0 |
| Function parameters | 1,082 | 0 |
| Function return types | 950 | 1 (`placeholder_visual.gd`) |
| Local `var` declarations | 2,449 | 9 (all in `overworld_bot.gd`) |
| Locals in the per-frame functions (two calls deep, 211 functions, 3,210 lines) | 610 | 0 |

What typing is left is the *shape* of data, and it matters more than it looks:

- **494 declarations are `Array`, `Dictionary` or `Variant`** (113 of them in the per-frame set). The worst scripts:
  `overworld_bot` 75, `perf` 54, `world_hud` 41 (31 in per-frame functions), `rig_check` 32, `quests` 32, `overworld_terrain` 24,
  `run` 19. Only 6 lines use the typed form `Array[T]` in all scripts.
- **Game objects are Dictionaries read by string key**, so each field read is a hash lookup on a Variant, and typo-prone
  (`CODE_MAP.md` records that a misspelt member passed loading and failed only when run). The main ones:
  entities `ow.ents` (about 13 spawn sites with different key sets: `id`, `type`, `kind`, `wild`, `biome`, `pos`, `home`,
  `node`, `label`, `height`, `full`, `empty`, `depleted`, `charges`, `node_id`, `gold`, `eq`, `busy`, `zone`, `pace`; types
  `foe`, `beast`, `chest`, `node`, `npc`, `smith`, `player`, `station`, `spot`, `tower`, `stones`, `brazier`, `store`, `task`),
  chunk records (`root`, `ents`, `obstacles`, `origin`, `trees`, `ground`, `water`, `tex`), the build `job`, `Run.data` (47
  keys, 357 references), `Online.players[id]`, the duel's `foes[i]` (`node`, `def`, `enc`) and `others[i]`, the HUD's effect lists,
  `Run.stats()` (a 20-key Dictionary rebuilt on call), `Run.look()`, `EnemyDef.look`.
- Property-style reads on those (`e.pos`, `rec.node`, `p.get("x")`), which my regex can see on loop and parameter variables
  only: **948 sites in total, 265 in the per-frame set** (worst `world_hud` 62, `hud` 40, `perf` 36, `overworld_remote` 21,
  `overworld_interact` 18, `duel_enemy` 15, `overworld_places` 17, `items` 16), plus 564 string-literal key reads (135 in the
  per-frame set). These are undercounts: chained reads like `ow.near.type` are not seen.
- Worst functions for this: `WorldHud._draw_explore`, `WorldHud._draw_gear`, `Hud._draw_result` (9 string keys),
  `Items.hero_look` and `describe` (33 key reads between them), `OverworldRemote._tick_remote` (15 keys and 21 loose reads),
  `OverworldInteract._check_surroundings`, `Run.stats` (8 keys).

So for Stage 4 item 5: adding annotations would change almost nothing; the work is replacing Dictionaries with small typed
classes (or `RefCounted` records) for entities, chunk records, effects and the save, and pooling the per-event objects.

## 7. Asset and memory handling as the code does it

`docs/PERF_BUDGET.md` already measures the totals (heap 80 MB, video 18-22 MB in the land, 15 MB of engine buffers, the
physics-server fix, the ambience duplicate fix, the 2D item buffer). Not repeated. What follows is what the *code* does,
which that file does not cover.

**Loaded at start and never freed.** Scripts: 42 scripts, 16,758 lines, 623 KB of source are compiled before the first frame
(`compiled_at_startup` in `code_metrics.csv`), because `overworld.gd` preloads its parts and bots and the HUD names `Quests`,
`Craft`, `Items` and so on. 2 of them are tooling (`overworld_bot` 80 KB, `duel_bot` 7 KB). The memory the engine spends
holding compiled GDScript is not visible in the monitors `PERF_BUDGET.md` used; **unmeasured**. Assets: the four shipped
textures (`terrain_a`, `terrain_b` 512 px, `ripple`, `trees` 256 px; 3.5 MB as RGBA with mipmaps), loaded on the first chunk
by `TexKit.tex` and released only by `TexKit.clear()` (called when quality becomes Safe); the font (16 KB, loaded separately by
`hud`, `world_hud` and `perf` but one cached resource); eight sound streams and one decoded ambience (`Sfx._streams`, `_amb`,
static, deliberately once per run). The release pack is 3.85 MB: textures 2.88 MB, scripts 0.74 MB, audio 0.19 MB, scenes
0.004 MB (the five `.tscn` files are 600-1200 bytes each; **everything visible is built in code**).

**Static caches (process lifetime, no release path except where noted).**

| Cache | Script | Holds | Released |
|---|---|---|---|
| `Kit._meshes`, `Kit._mats` | `overworld_kit.gd` | about 20 prop and beast meshes (built by `_warm()` for **all biomes at the first chunk**, including deer and boar), one material per key | never |
| `MeshKit._cache`, `_arrays` | `mesh_kit.gd` | every `tube`/`lathe` result by string key built from the profile (`"tube" + str(points) + str(radii)...`, a string build per call); arrays kept for merging | never; bounded by the 6 character styles times bulk values |
| `PlaceholderVisual._prims`, `_cloth_shader` | `placeholder_visual.gd` | shared spheres and tori by size, one cloth shader | never |
| `TexKit._tex`, `_mats`, `_shaders`, `loaded` | `tex_kit.gd` | textures, materials and shaders by key | `clear()` on Safe |
| `RigVisual` statics | `rig_visual.gd` | clips, meshes, gear, atlas | `FighterVisual.release_rig()`; rig is flag-only |
| `Sfx._streams`, `_amb` | `sfx.gd` | 8 streams and the ambience | never, on purpose |
| `Quests.QUESTS`, `_sorted`, `recent` | `quests.gd` | merged quest table | never |
| `Overworld.map_tex` | `overworld.gd` | the map as an `ImageTexture` (110 x 115 RGB8, built once by 12,650 `Land.ground_color` calls on first map open) | never |
| `Run.data` and session statics | `run.gd` | the save (47 keys) | n/a |

**Built per chunk (land).** `_start_chunk` makes a `Node3D` root and a job Dictionary; `_step_ground` an `ArrayMesh` of 11 x 11
vertices (plus a 33 x 33 water grid, `WATER_N`, for chunks near the river or lake); `_step_row` places up to 25 scatter cells
(about 6 objects in a meadow chunk, about 20 in a forest chunk, `TABLES`); `_step_batch` turns each kind into one
`MultiMeshInstance3D` with its own `MultiMesh` (so **instancing already exists, per chunk and per kind**, not across chunks);
houses, places, gatherable nodes (`_add_node`: two `MeshInstance3D`, full and empty), fishing spots (`_add_fishing`) and
chests are individual nodes; foe and beast spawn records are Dictionaries. Chunks of 40 m; 25 are built (`LOAD_R` 2) and up to
49 kept; farther ones are `queue_free`d with their meshes (`_update_chunks`). This is the one real unload in the game. The
wasm heap does not shrink after this (as `PERF_BUDGET.md` found for the heap), so freeing and rebuilding at the boundary can
fragment; nothing here reuses chunk buffers.

**Built per character (the biggest in code terms).** `PlaceholderVisual._build` is one 211-line function. For one figure it
makes about **52 `MeshInstance3D` parts** (44 `_part` + 8 `_free_part` calls), 7 extra `Node3D` rigging nodes, a `MultiMesh`
trail, 37 `MeshKit` calls (18 `lathe`, 5 `horn`, 4 `limb`, 4 `shield`, 3 `blade`, 2 `tube`, 1 `cleaver`; these are cached by profile
key in `MeshKit._cache`, so figures of the same style and bulk share the geometry), 10 shared sphere/torus lookups from `_prims`,
and 6 `QuadMesh`/`BoxMesh` made new each time and **about 21
material-creating calls** (`_metal`, `_cloth`, `StandardMaterial3D.new`), none shared with any other figure: `_metal(color)` makes a
new material on every call even for an identical colour. At roughly 60 nodes per figure, **the 11 figures of the village
(hero, 7 NPCs, 3 walkers) are about 660 of the 964 nodes `PERF_BUDGET.md` counts at the title** (inference from the code, not a
measurement). Every spawn is **built twice**: `_ready` calls `_build()` and `configure()` calls it again (the old children
are `queue_free`d at the end of the frame), for the hero (`FighterVisual.add_hero`), every foe, NPC, remote player and duel
fighter. The first build's materials and nodes exist until the frame ends, so the peak at a spawn is two figures.
Wild foes are built when the hero comes within 60 m and freed beyond 75 m (`_check_surroundings`), with no pooling or cache by
foe kind.

**Built per scene.** The land is a scene (`overworld.tscn`); entering the tower is `change_scene_to_file("world.tscn")` and
back, which frees every chunk and rebuilds them. The tower builds its own geometry per tier (`World._build_geometry`: slabs,
a `MultiMesh` of wall boxes, pillars from `MeshKit.lathe`, torch lights as `OmniLight3D`) with its own 7 material-creation sites, none from
`Kit`. The standalone `duel.tscn` + `arena.tscn` path exists only for test flags.

**Per biome: nothing exists yet.** One ground material and one set of textures serve all six biomes (`Land.BIOMES` carries a
tint, fog and key colour per biome, not assets). What differs by biome is the scatter table, the foe kinds (`Land.FOES`, 9 in
total, each built from the same `PlaceholderVisual` code), the beast (deer, boar) and the tree kind; `Kit._warm()` builds every
biome's meshes up front. So Stage 4 item 1 has no per-biome assets to unload today. It becomes meaningful when per-biome
character meshes, textures or sounds exist; the places where such a loader would have to hook in are `Kit.mesh`/`_warm`,
`TexKit.tex`, `OverworldTerrain._add_node`/`_build_beast`, `EnemyDef.make_wild` plus the foe spawn in `_check_surroundings`,
and the per-scene `Sfx`.

**Not released and arguably should be:** the first build of every doubled figure (until frame end), `EnemyDef` objects made
only to read `.look`, and in `RigVisual` the clips for models not in use (`release_rig` covers it on Safe only).

## 8. Materials and shaders

| Where | `StandardMaterial3D.new` / `ShaderMaterial` sites | Shared? |
|---|---|---|
| `placeholder_visual.gd` | 8 `.new` sites in `_build` and helpers; `_metal` called 13 times, `_cloth` 3 and `StandardMaterial3D.new` 5 times in `_build`; `_cloth` makes a `ShaderMaterial` per call from one shared `Shader` | **No**: new per figure and per call, same colour or not. The one thing shared is the cloth `Shader` and the sphere/torus meshes |
| `rig_visual.gd` | 8 (code-built steel, cloth, fauld extras), plus one shared atlas `ShaderMaterial` and `Shader` (`RigVisual.material()`, static, released by `release()`) | the atlas material is shared by every rig; the extras are per build; flag-only |
| `world.gd` (tower) | 7 `.new` plus `_glow_mat` (per call) and `_stone` | per tier scene; `_glow_mat` is not cached, one per torch/lava strip |
| `arena.gd` | 4 | per scene, test-only |
| `overworld_kit.gd` | 2 (`mat`, `baked_mat`) | **Yes**: cached by string key; `mat(key, color)` ignores the colour after the first call for that key, and `PALETTE` overrides the colour for 5 keys |
| `tex_kit.gd` | 3 (`flat_mat`, ground/water/tree materials via `_sm`) | cached by kind, treatment and colour |
| `overworld_terrain.gd` | 1 (`_flat_water_material`) plus the TexKit ones | cached |
| `overworld_places.gd` | 1 (veil) | per place |
| `duel_fx.gd` | 1 (spark material) | per duel |
| `anim_pack_visual.gd` | 1 | dead |

In total: **38 `StandardMaterial3D`/shader-material creation sites in 296 `.new()` sites** across the scripts (`code_metrics.csv`
`mat_sites`, `new_sites`); the distinct material *objects* alive in a land session cannot be counted from code because
`_build` and `_metal` run per figure. Five independent factories (rows `Kit.mat`, `TexKit.flat_mat`, `World._glow_mat`,
`PlaceholderVisual._metal`, `RigVisual` steel) make the same kind of material with different defaults, which is why a shared
library (Stage 4 item 2) has real duplication to remove.

**Shaders: 9 programs, all as strings inside scripts** (there is no `game/shaders/`):

| Shader | Script | In the release game? |
|---|---|---|
| terrain (flat, grain, source variants from one template, 68 lines of GLSL) | `tex_kit._terrain_code` | **Yes**, the `GRAIN` variant (one material serves every region) |
| water (72 lines) | `tex_kit._water_code` | **Yes** |
| tree (27) | `tex_kit._tree_code`, `tree_mat` | **Yes** |
| tree cards (29) | `tex_kit._card_code`, `tree_cards_mat` | built, **off** unless `--cards` |
| cloth (sway, `cull_disabled`) | `placeholder_visual._cloth_shader` | **Yes**, tabards, cloaks, banners |
| solids (33), armour (45), banner (33) | `tex_kit._tri_code`, `_armour_code`, `_banner_code` | **No**, look-test only |
| rig atlas shader | `rig_visual` `_start` | flag-only |

So a normal Full-quality session compiles 4 shaders (terrain, water, tree, cloth) and the `StandardMaterial3D` variants the
engine generates for the rest (each distinct combination of rim, emission, metallic, cull and vertex-colour flags is a
separate generated shader; `placeholder_visual` alone uses rim + emission + metallic, `cull_disabled` for the fauld). This
last point is expected from engine behaviour and **not verified**; `PERF_BUDGET.md` estimates "driver and shaders 20 MB or
more" without a breakdown.

## 9. Dead code and unused assets

How checked: (1) `code_metrics_unreferenced.csv` lists every function, constant, variable, signal and export whose name
appears nowhere else in any script as a whole word, counting string contents; plus a second pass for functions whose name is also
defined elsewhere (this found `hud._draw_title`). (2) `tools/*.js` and `index.html` searched for the same names. (3) Dynamic use
was checked: every `call(`, `callv`, `Callable(`, `has_method`, `get(`/`set(` with a name in `scripts/` was read; **all use literal
names, none builds a name from a string** (`world_hud` `Callable(world, &"unstuck")`, `perf` `call("open", ...)`,
`fighter_visual` `_rig_script.call(&"release")`, `rig_check` `call("debug_*")`, `overworld` `lt.call("setup", ...)`,
`duel_stage` `has_method("ground_y")`); user arguments are matched as `"--name"` strings and never map to method names.
(4) The five scenes were inspected in their exported binary (`game/.godot/exported/.../*.scn`): they attach only
`placeholder_visual`, `duel`, `world`, `arena`, `overworld`, plus `duel.tscn` instances `arena.tscn` and `placeholder_fighter.tscn`.

**Confirmed unused in the game (zero references):**

| Item | Script | Size |
|---|---|---|
| `AnimPackVisual` (`RIG_PLAN.md` already says so; confirmed: not in any scene, `class_name` named nowhere, no `load`) | `anim_pack_visual.gd` | 90 lines, shipped in the pack |
| `Run.add_boon`, `Run.roll_boons`, `Run.add_xp` (and `session_slain`). Nothing awards boons or xp any more, so `Run.BOONS` (7 entries) and the `boon("...")` terms in `Run.stats` always read 0 for new saves; kept for old saves | `run.gd` | about 30 lines plus the table |
| `Hud._card_rects`, `Hud._draw_title` (the duel HUD's old title screen; the land HUD has its own) | `hud.gd` | 8 and 14 lines |
| `Perf.CRUMB_KEY` (the page script in `index.html` holds the literal) | `perf.gd` | 1 line |
| `overworld_bot.qb_say`, `_qb_mats`; `soak_bot._said_phase` | tooling | 20 lines |
| `RigVisual.allowed` (referenced only in a comment) | `rig_visual.gd` | 4 lines; not shipped |

**Used only by tooling (the test robots or the look test), so dead in a player's session:** `OverworldHero.sprinting`,
`WorldHud.rows_for`, `text_width`, `choice_center`, `journal_check`, `journal_pages` (about 40 lines of game script written for
the robots), `TexKit.parse`, `D_HERO`, `D_ENEMY`, the `RigVisual.debug_*` methods.

**Code that exists only to be tested, and ships in the release pack:** `overworld_bot` 2,168, `world_bot` 662, `soak_bot` 750,
`duel_bot` 176, `tex_looktest` 556 (loaded by `--looktest=tex` through `load()`), plus the look-test-only part of `tex_kit` (the
`solid`, `cards`, `armour`, `banner` materials and shader strings, `TEX_MEAN`, `GRADE`, `SOLIDS`, about 300 lines), the standalone
duel scene (`arena.gd` 167 lines, `duel.tscn`, `arena.tscn`, and the `host == null` branches of `duel.gd`), the `--assettest`
path and its `assets/test/assettest.glb` import (3 KB, in the pack), and 261 debug-hook lines inside runtime scripts
(`overworld.gd` 82, `world.gd` 44, `duel.gd` 44, `perf.gd` 25, `overworld_terrain.gd` 9). Roughly **5,300 lines plus the
hooks** are not game. The bot scripts cannot just be dropped from the pack because `overworld.gd`, `world.gd` and `duel.gd`
reach them through `const ... := preload(...)`; the rig scripts were left out of the pack by turning their use into `load()`
calls guarded by `ResourceLoader.exists` (`fighter_visual.gd`), which is the model to follow.

**Imported assets.** In the pack: the four ground/water/tree textures (all sampled), nine sounds (all named in `Sfx.NAMES` or
the ambience path), the font (used by three scripts), five tiny scenes. Not in the pack but in the repo: the rig and KayKit
imports (`game/assets/rig`, `game/assets/kaykit`, left out by `tools/build.py`), 20 look-test textures and `packed/{detail,build,
foliage}` (look-test only, left out by the build; `foliage` feeds the off-by-default tree cards), `game/.godot/imported` is 14 MB
of imported forms mostly for the left-out files. Nothing in the pack is an unreferenced asset except `assettest.glb` (debug).

## 10. The ten findings that matter most

Most valuable first. Sizes are lines, objects or entries; no megabyte figures are claimed beyond `PERF_BUDGET.md`.

1. **Every character is rebuilt from scratch, twice, with its own materials.** `PlaceholderVisual._build` (211 lines):
   about 52 mesh parts, about 7 rig nodes, about 21 material calls per figure; `_ready` and `configure` both call it; no sharing
   between figures; wild foes are rebuilt each time the hero crosses 60/75 m. At the title, the 11 figures are about two thirds
   of the 964 nodes (inference). This is the largest controllable object count in the game and the exact piece the new
   characters replace. *Stage 4 items 2, 5; also governs how many new-style characters fit.*
2. **Almost nothing is ever released, and there is nothing per biome to release yet.** Static caches in 8 or more scripts have no
   unload path; only land chunks (49 max, `queue_free`d) and, on Safe, `TexKit.clear()` free anything. One ground material
   and four textures (3.5 MB) serve all six biomes, so a per-biome loader has nothing to bite on until biome-specific assets
   exist. `Kit._warm()` builds every biome's meshes at the first chunk. *Item 1: design the loader for the assets to come, not
   the ones that exist.*
3. **24% of the code (5,163 lines, 8 scripts) is test tooling, shipped to players; 42 scripts and 623 KB are compiled at
   startup, including the 80 KB land bot and the duel bot.** Plus 261 debug-hook lines inside runtime scripts and about 300
   look-test lines inside `tex_kit`. Not a megabyte figure (compiled-script memory is unmeasured), but the easiest cut that
   needs no behaviour change. *Item 7; build.py already has the mechanism for the rig scripts.*
4. **Two parallel worlds: the tower (`world.gd`, 946 lines) and the land (`overworld.gd` plus nine parts) re-implement the same
   loop.** About 860 lines across the pair, about 190 near-verbatim (`hero_swap`, duel hand-off); the sky/sun recipe is written
   four times (about 150 lines). *Item 4: the one split with the clearest seam in the project.*
5. **Two HUDs redraw everything every frame** (`queue_redraw()` unconditional in `hud.gd` and `world_hud.gd`; 1,958 lines
   together; 208 inline `Color(` literals; every label shaped three times through `get_string_size`, outline, fill). The land
   HUD loops the whole entity list each frame. It does cache journal and tracker text by revision, which is the pattern to
   spread. *Items 4, 5.*
6. **Per-frame IK on every figure whether visible or not**: `_solve` does 14 string-formatted Dictionary lookups per figure per
   frame. Also `_tick_remote` makes a JSON string per remote player per frame, `Online._process` two arrays per frame,
   `OverworldSky._apply_light` rewrites about 10 environment properties per frame (possible sky re-render, unmeasured).
   *Item 5.*
7. **Typing is done; the objects are not.** 677/677 top-level variables, 1,082/1,082 parameters, 2,449/2,458 locals are
   typed; 494 declarations are bare `Array`/`Dictionary`/`Variant`; the entity, chunk, save, effect and foe records are
   string-keyed Dictionaries (948 loose reads, 357 `Run.data` reads in 20 scripts). The work in item 5 is classes and
   pools for entities, effects and the save, not annotations.
8. **Materials have five factories and almost no sharing** (38 creation sites): `_metal` makes a new material per call; the
   tower, arena and rig each make their own; only `Kit.mat` and `TexKit` cache. 9 shader programs live as strings in scripts;
   4 run in a normal session. *Item 2.*
9. **Content is small and mostly already table-shaped.** 219 constant tables (2,529 lines, about 103 KB, 14% of script
   source); quests (26, 1,500 lines) are already pure data in `.gd` files. The woven-in pieces are enemy attack patterns
   (`enemy_def.make_for`, 32 call sites, 217 lines), tower layouts (about 250 lines), `hero_look`, 75 literal caption lines and
   276 scattered tuning constants. This is a maintainability win; it will not move memory. *Item 3.*
10. **Dead code is small and certain; the larger dead weight is "only for tests".** `AnimPackVisual` (90), `Run` boon and xp
    functions, `Hud._draw_title`, 9 zero-reference symbols, 17 tooling-only symbols; the standalone duel scene (`arena.gd`
    167, `duel.tscn`). *Item 7.*

## 11. What I could not determine

- **Memory per object.** No Godot was run. Object counts here are from code; the megabytes come from `PERF_BUDGET.md`
  only. I cannot say what the 50 MB of in-use wasm heap at the title is made of; code counting says 11 figures of about 60 nodes
  with their materials and meshes are a large part, but that is an inference, not a measurement.
- **Memory of compiled GDScript** (the 623 KB of source compiled at start) and of the `StandardMaterial3D` shader variants the
  engine generates; neither is visible to the monitors used so far.
- **Whether `OverworldSky._apply_light` makes the engine redraw the sky every frame**, and what that costs on a phone.
- **Real per-frame cost.** The hot-path list says what can run each frame and allocates; none of it was profiled. No
  headless-browser run was made for this task (the machine was in use).
- **Coupling that goes through `get_parent()`, typed node variables (`hud.`, `hero.`, `player.`) and `world.` in
  `world_hud.gd`.** The in/out columns understate those.
- **Whether the `ents` loop in `_check_surroundings` and `_draw_explore` is a cost at the entity counts a real session
  reaches**; I did not count entities per chunk at run time (the density tables suggest about 6 scatter objects in a meadow
  chunk and about 20 in a forest chunk, of which only foes, beasts, nodes and chests are entities).
- **`docs/CODE_MAP.md` is stale** (main points: it lists none of
  `combat_tune`, `duel_posture`, `overworld_travel`, `quality`, the four `quest_data_*`, `tex_kit`, `tex_looktest`,
  `soak_bot`, `world_bot`, or the `rig_*` scripts; it says "Parts have no `_process`" though `overworld_travel` has one;
  it still lists `anim_pack_visual.gd` as a model; it says `overworld_kit` is used by terrain and places only, but
  `soak_bot` and `tex_looktest` use it too). I did not edit it.

