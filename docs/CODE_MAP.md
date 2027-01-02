# Code map

What each script in `game/scripts/` is responsible for, and which Wave 1 track
owns it. Tracks: **Smoothness**, **Battle**, **Traversal**, **World** (world and
quests), **Visual** (visual polish). "Shared" means more than one track edits it;
agree changes with the orchestrator first.

## How the split scripts fit together

`overworld.gd` (class `Overworld`) and `duel.gd` (class `Duel`) are still the
scene roots and still hold the state other scripts read (`world_hud.gd` reads
`world.hero_pos`, `world.ents`, ...; `hud.gd` reads `duel.e_state`, `duel.p_hp`, ...).
Their logic now lives in part scripts:

- Each part `extends Node`, has no `class_name`, and is loaded with
  `const X := preload("res://scripts/x.gd")` in its owner. The owner creates the
  parts at the top of `_ready()` as `X.new(self)` and adds them as children, so
  they are freed with it (timer lambdas inside a part die with the owner, as
  they did before the split).
- A part reaches its owner through `ow` (overworld parts) or `d` (duel parts),
  and the other parts through the owner: `ow.terrain._blocked(p)`,
  `d.fx._burst(pos, 8)`. Parts have no `_process`; the owner calls them in a
  fixed order from its own `_process`.
- State used by more than one part, or read from outside, stays on the owner.
  A part keeps only the fields nobody else touches.
- Do not add a `class_name` to a new script: there is no editor here to
  regenerate `game/.godot/global_script_class_cache.cfg`. Use `preload`.
- **The engine does not catch a misspelt member on `d.` or `ow.` at load**
  (tested: `d.statz` in a part loaded and ran without error until that line ran).
  A bare undeclared identifier is caught at load. So after moving or renaming a
  field, grep every `d.<name>` / `ow.<name>` / `duel.<name>` / `world.<name>`.

## Overworld (the open land)

| File | Responsible for | Track |
|---|---|---|
| `overworld.gd` | Scene root, class `Overworld`. Shared state, command-line parsing, scene setup in `_ready`, the per-frame order in `_process`, biome change, the periodic save (every 5 s), `_collect_ents`, the map texture (`build_map`, used by `world_hud.gd`). Thin forwarders `prompt`, `interact`, `pvp_answer`, `duel_done` that the HUD and duel call by name. | Shared (Smoothness for the save; anyone adding a part) |
| `overworld_terrain.gd` | Chunk streaming (`_update_chunks`, `LOAD_R`), ground mesh, scatter tables and MultiMesh batching, gatherable nodes, fishing spots, wild-foe and beast spawn records, beast meshes, obstacle collision (`_blocked`). | Smoothness |
| `overworld_kit.gd` | Static mesh cache (`mesh`), the land's materials by key (`mat`, kept in `mats.gd` under `kit|...`) and the `_part` helper, used by terrain and places. | Shared (Smoothness, Visual) |
| `overworld_places.gd` | Built-in-code places: the tower and its gate, houses, village stalls and NPC figures (`NPC_LOOKS`), crafting stations, braziers, shrine/altar/stones/watchtower, villager walkers and their loops. | World |
| `overworld_interact.gd` | What is near the hero each frame (`_check_surroundings`: foes spawning, chasing and starting a duel, beasts, node respawn, quest `on_reach`, last safe spot), the action prompt, `interact` (talk, shop, craft, chest, stones crossing, entering the tower), gathering, taskmaster, hunting with ranged gear. | World (foe chase radius is Battle's call) |
| `overworld_hero.gd` | Hero movement from stick/keys (`SPEED`, agility XP from walking) and the follow camera, including the bag/shop showcase camera. | Traversal |
| `overworld_remote.gd` | Publishing our position to the relay and showing other players: spawning, easing toward their last position, despawning. Also the `pvp_a` test bot's auto-challenge. | Smoothness |
| `overworld_duels.gd` | Starting a duel against wild foes (pack grouping), cleaning up after it, the PvP handshake (challenge/attack/accept/decline/busy messages) and the PvP aftermath. | Battle |
| `overworld_sky.gd` | Sky, sun, ambient light and fog by time of day and biome, rain and its fog. | Visual |
| `jamsheed.gd` | Jamsheed, the rare roaming boss: the spawn roll on entering a region, waiting in a pine, the leap with its warning circle and shockwave, his duel, his reward (`Run.on_win` hands a Jamsheed encounter to `reward()`). Not a node: `ow.jam` while he is about. `jamsheed_look.gd` builds his gear in code on the rig; `jamsheed_fx.gd` is a stand-in for the effects lane's `Fx.slam_warning` / `Fx.slam_impact`; `jamsheed_bot.gd` is the `jamsheed` check's bot. | World (lane mj5) |
| `overworld_guide.gd` | The ember trail along the main story: where the story wants the heir next (`goal`, from the current main-line step), the way there along the roads (`route`), the embers, the ring on the spot, and what the HUD shows (the line under the tracker, the edge pointer, the map's dots). Made when the land's first frame runs, with `load()`; G or a tap on its line rests it (`settings.guide`). Checked by `quest3_bot.gd` (`endings`). | World |
| `overworld_bot.gd` | Test bots in the land (`tour`, `gather`) and screenshot timing for `--shot`. | Shared (tooling; whoever changes what a bot relies on) |

## Duel (the directional fight)

| File | Responsible for | Track |
|---|---|---|
| `duel.gd` | Scene root, class `Duel`. All duel state the HUD reads, setup from gear and stats, the player's state and timers, every input (`input_swipe`, dodge, block, super, ranged, spell, potion), parry and slash rules and combos, damage both ways, element effects, spare/throne endings, rewards, result and handing back to the host. | Battle |
| `duel_enemy.gd` | The enemy's state machine (intro, idle, windup with feints, strike, recover, open, finisher), combo choice, tutorial pacing, how a strike resolves against dodge/block/guard. | Battle |
| `duel_group.gd` | The conductor of a fight with more than one foe: the beat list, its fairness rules (`Tune.GROUP`, `Duel.laws`), the flanks' blows, answers and deaths, the `GROUP` line. Loaded only by such a fight. `docs/GROUP_FIGHTS.md`. | Battle |
| `duel_stage.gd` | Placing the duel in the world (ground height from the host, reparenting fighters in and out), seating side foes, switching target. | Battle |
| `duel_pvp.gd` | The player-vs-player turn protocol over the relay: turns, attack/result/ping/dead messages, leaving. Message format must stay compatible across builds. | Battle |
| `duel_fx.gd` | Duel camera (moves, shake, sway), hit sparks, hitstop and slow motion (`_slow`, `_hitstop`, `_restore_time`), phone vibration. | Battle (feel pass); Visual for hit effects |
| `duel_fit.gd` | How tall the foe stands, and the camera shots moved back and up until all of it shows under the name panel (`duel.gd` `fit_camera`; `check.js` `duel-fit`). Static functions, no node. | Battle |
| `duel_bot.gd` | Duel test bots (solo and PvP) and screenshot timing for `--shot`. | Shared (tooling) |
| `hud.gd` | Duel HUD: bars, tells, buttons, swipe input, result screen. Reads many `Duel` fields. | Battle |
| `arena.gd` | Backdrop of the standalone duel scene (`duel.tscn`). | Visual |

## Everything else

| File | Responsible for | Track |
|---|---|---|
| `world.gd` | The tower interior (class `World`): tiers, movement, entities, duels hosted inside it. Unsplit. | Shared (World, Traversal, Battle) |
| `world_hud.gd` | HUD for both the land and the tower (class `WorldHud`): its state, input (keys, taps, stick and look drag), the drawing primitives (`_text`, `_box`, `_diamond`, `_wrap`), which screen draws, and the names the robots read (`_buttons`, `_press`, `_talk`, `choice_center`, `journal_check`, ...). `WorldHud.attach(host)` puts it on a world; `WorldHud.move_keys(stick)` is the walking keys both worlds read. Menu screens are redrawn only when what they show changes (`STILL`, `_still_key`). Split by lane N2; pinned by `pin-hud`. | Shared |
| `world_hud_explore.gd` | The title and the exploring screen: labels over figures, place and purse, buttons, stick, prompt, gathering, xp pops, banner, quest tracker, the story's slip (`Run.tale`), caption, dash. | Shared |
| `world_hud_talk.gd`, `world_hud_gear.gd`, `world_hud_craft.gd`, `world_hud_skills.gd`, `world_hud_players.gd`, `world_hud_map.gd` | One screen each (conversation; bag and smith; crafting station and trader; skills and perks; players online; land and tower map with Unstuck and Quality): its layout, taps and drawing. Parts hold the HUD as `h` and no state of their own beyond layout caches. | Shared |
| `world_hud_journal.gd`, `world_hud_lands.gd`, `world_hud_tally.gd` | The scroll (J), in the east's pack. THE LAND: each land with its picture, what is left there and three things to do next. The quest page: what is under way, what can be taken now (main line, then the nearest giver), what is done; how far, what it pays, and FOLLOW (`overworld_guide.gd` `follow`, kept in `settings.follow`). THE TALLY (cel look): foes, bosses, gathered, made and deeds with counts, each list read off the data, so new content is on it by itself. Counts are `Run.tally(kind, id, n)` in the save's `tally`; a new thing worth counting needs that one call. Foes' pictures: `tools/tally_faces.py`. Check: `tally` (`tally_bot.gd`). | Shared |
| `tiers.gd` | Tower tier layouts, themes and entities as data. | World |
| `dungeon.gd`, `dungeon_plan.gd`, `dungeon_build.gd`, `dungeon_hud.gd`, `dungeon_save.gd` | The dungeon halls (scene `hall.tscn`), loaded only when one is entered: the scene and its rules, a floor as maths, its look, its HUD, its save. `docs/DUNGEONS.md`, "Technical contract". | Dungeons |
| `dungeon_piece.gd`, `dungeon_piece_*.gd` | The puzzle pieces: the interface, and one script a type. | Dungeons |
| `dungeon_gate.gd`, `dungeon_gate_look.gd` | The halls' entrances on the land (loaded with it), and what one looks like (loaded near one). | Dungeons |
| `descent.gd` | The wait on the way down: fetches the halls' pack the first time (scene `descent.tscn`). | Dungeons |
| `dungeon_bot.gd` | The hall robot, `--autoplay=dungeon --hall=<id>`. | Dungeons |
| `duel_laws.gd` | Room laws: a hall's room changing a duel's rules. Loaded only by a duel whose host set `laws`. | Dungeons |
| `land.gd` | The land as data and functions: biomes, river, lake, roads, heights, colours, places, foes. | World (heights/colours: Smoothness, Visual) |
| `content.gd` | Reads the content data files (`game/data/*.json`: items, crafting, skills, foes, quests) once each and hands them out read-only. See `docs/CONTENT_DATA.md`. | Shared |
| `quests.gd` | Quest steps, NPC talk, kill/reach hooks. Runs the quests of `game/data/quests_*.json`. | World |
| `story.gd` | Inscriptions, enemy barks, heir letters. | World |
| `run.gd` | The save and character progress (`Run`): stats, skills, items, rewards. Save format only grows. | Shared |
| `items.gd` | Items and the hero's look from gear, read from `game/data/items.json`. | Battle (weapons), World |
| `craft.gd` | Skills, XP curve, recipes, read from `game/data/skills.json` and `crafting.json`. | World |
| `enemy_def.gd`, `attack_def.gd` | Builds enemies and their attacks (combos, timings, damage) from `game/data/foes.json`. | Battle |
| `placeholder_visual.gd`, `fighter_visual.gd` | Character models built in code and their animation; `FighterVisual` is the interface the duel uses. | Smoothness (mesh count), Battle (animation feel) |
| `mesh_kit.gd` | Static mesh builders (lathe, tube, horn, blades). | Shared |
| `mats.gd` | The material and shader library: every `StandardMaterial3D`, `ShaderMaterial` and `Shader` is made here (shared by parameters, or one's own with `fresh` / `copy`), every shader's source is in it, and `sweep` / `release` unload. No other script calls `.new()` on a material or a shader (but `anim_pack_visual.gd`, which nothing loads). `docs/PERF_BUDGET.md`, "The material library". | Shared |
| `online.gd` | Autoload: relay connections, presence, direct messages. Message format must stay compatible. | Battle (PvP), Smoothness |
| `perf.gd` | Autoload: on-screen performance readout (`?perf=1`, off by default). Always on (web): the crash breadcrumb in localStorage (a write every 4 s, a per-frame clock check) and the report of the previous run's death; the page half lives in the inline script at the top of `index.html`. | Smoothness |
| `sfx.gd` | Plays the imported sound effects (`res://audio/`) and the ambience loop. New sounds need the editor. | Battle, Visual |
