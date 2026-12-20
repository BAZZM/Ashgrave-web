# BONSAI BADMEN 44 (repo name: Ashgrave): handover for another AI

Written 20 Dec 2026 from `dev` = `3dcfdee`. Goal of this handover: find **major gains in how the game looks and in its general game logic**. Read this first, then `CLAUDE.md` in the repo root (the working rules), then the docs named below for whatever you touch.

---

## 1. What the game is

A 3D action-RPG built in **Godot 4.5.2**, running in the browser (WebGL 2, Compatibility renderer) and as a Windows/Linux desktop build. The owner is heading for **Steam on desktop**; phones only need to keep working as a display (owner's direction, 16 Dec).

- **World:** an open overworld ("the land") of regions (Meadows, Forest, Marsh, Quarry, Ruins, Ashlands, plus the town of **Ballusbag** and the Tower). Gathering, crafting, NPC quests, wild foes, a rare roaming boss (**Jamsheed "the RPG Slayer"**, who leaps on the player from a tree).
- **Fights:** walking into a foe opens a **directional duel**: swipe/drag to slash, parry by swiping against the foe's tell, dodge (3 pips), block, posture bar, execution when the bar fills. Also packs (side foes), ranged, spells, flasks, PvP duels.
- **Progression:** 15 skills on one RuneScape-style XP curve (currently **10x XP for testing**, owner's call), gear tiers gated by Blade/Guard, armour that makes blows glance, loot tables per foe, crafting/smithing, honing, oils, boons bought with cinders.
- **Story:** three acts, four endings, quest bosses (Abbess, Raider, Precentor, Big Gaz, the King, Jamsheed). Lore: Cinderfall; Ashgrave is a town built on a mass grave; Cinderlight bloodline magic; factions Ember Wardens, Ashborn, Tallymen, Quiet Choir. Currency is **garlic** (save key is still `gold`). Regional "cleansing" meter is called **BOOOKINESS** (top tier "FUCKING CHILLINGGGGG"; foes stop engaging).
- **Online:** a shared world over public MQTT brokers (see other players, challenge to PvP). No server of our own.
- **War mode** (clan PvP, phase 1) exists as a separate mode behind the title's War button; draft PRs 62-66 are held back (judged unplayable: melee can't reach a walking target, bow too strong).

**Art direction (owner, 6 Dec, current):** the WHOLE world in a **2000s action-anime cel style**, inspired by the Kill Bill anime sequence but with original designs: bold black ink outlines, flat two-tone cel shading, black / bone / ash palette with **blood red and ember orange** accents. 2D art (icons, portraits, cutscene stills, title) comes from Midjourney; 3D is built in code plus KayKit bodies.

## 2. Where everything is

| What | Where |
|---|---|
| Source + published site | GitHub `BAZZM/ashgrave-web` |
| Live game (`main`, Build 29) | https://bazzm.github.io/Ashgrave-web/ |
| Integration branch | `dev` (everything since Build 29 is here and **not** live: combat pass, anime pass, Act 3, core-loop tuning, ember trail, tougher late game) |
| Preview of dev | repo `BAZZM/ashgrave-preview` → https://bazzm.github.io/ashgrave-preview/ (a copy of a recent dev build) |
| Desktop builds | `python3 tools/desktop.py` (into `dist/`, not committed), or the `desktop.yml` workflow; installed games self-update from GitHub releases tagged `desktop-vN` |
| Plan / decisions | `docs/PLAN.md`, `docs/ORCHESTRATION_3.md`, `docs/DECISIONS.md` (every owner decision with date, options and reason: read before changing any rule) |

Note: the owner's working files (screenshots, playtest notes, Windows zips) live in a Claude project folder you can't see. Everything you need to work on the code is in the repo.

## 3. Hard constraints (break these and the build or players break)

1. **No Godot editor.** Scripts ship as plain `.gd` text and compile on load; `python3 tools/build.py` packs `game/` into `game_<hash>.wasm` and updates `index.html`. Almost everything (meshes, UI, places, effects) is **built in code**. New scenes, sounds or fonts would need the editor to import; avoid them, or bring imported files.
2. **No `class_name` on new scripts** (no editor to regenerate the class cache). Use `const X := preload("res://scripts/x.gd")`.
3. **Misspelt members on `d.` / `ow.` are not caught at load**, only when the line runs. After renaming a field, grep every use. A parse error only shows when the script first loads, so run the smoke test and exercise the feature.
4. **Materials and shaders only through `game/scripts/mats.gd`** (`Mats.std`, `Mats.shaded`, `Mats.fresh`, `Mats.copy`). All shader source lives there. `docs/PERF_BUDGET.md`, "The material library".
5. **Two tiers.** Desktop (Full/High) vs phone (Safe). Desktop-only code and art load with `load()` on demand, never `preload` (e.g. `ground_ink.gd`, `overworld_dress.gd`, `overworld_cel_town.gd`, `game/desk/` via `Run.desk()`). Phone memory has almost no headroom. Test bots (`*_bot.gd`) are also `load()`ed only when asked for.
6. **Budgets fail the build:** `node tools/check.js budget` checks download size, draw calls and memory at fixed stops on both tiers (limits in `tools/check.js`, reasons in `docs/PERF_BUDGET.md`). Core pack ~3.5 MB, desktop add-on ~3.1 MB, pack limit 5 MB. Desktop title draws were 461/500. Phone readings wobble about 1 MB run to run.
7. **Pins:** `node tools/check.js pin` compares content tables, enemies, the character builder, HUD and three scenes against `tools/pins/*.json`. A change meant to alter nothing must leave them alone; a deliberate change re-takes them with `PIN_UPDATE=1 node tools/check.js pin` and says so.
8. **Save format** (`game/scripts/run.gd`, browser localStorage / desktop file) must stay backward compatible. **Online message format** (`online.gd`) must stay compatible across builds; a new presence key must be added to `Online.clean_state` or it is dropped.
9. **Ship rule:** work goes to `dev` by pull request. **Nothing goes to `main` without the owner's yes.** Commit the source together with the rebuilt `game_<hash>.wasm` and the `index.html` change. Parallel branches always conflict on the pack: take dev's `index.html`, delete the wasm files, rebuild.

## 4. Build and test

```bash
python3 tools/build.py            # pack game/ and update index.html
python3 tools/build.py --check    # committed pack matches game/?
node tools/smoke.js               # headless Chromium load, fails on script errors
cd tools && npm ci                # once
node tools/check.js --quick       # every PR (~5 min): load, fights, pins, size, two-player, figures, fallback look
node tools/check.js --quick act1 loot budget   # add the scenarios you touch by name
node tools/check.js               # full 46 scenarios (~50 min), releases only
node tools/check.js --list
node tools/check.js --probe "--autoplay=idle --wild=thrall --skills=30" --timeout=9 --viewport=1280x720 --shots=DIR
node tools/shots.js --regions --quality=full --scale=1 OUT   # region screenshots
node tools/midgame.js             # mid/late-game measurement with test starts (--start=act2|act3)
```

Useful page flags (same as game args with `--`): `?quality=safe|full`, `?look=cel|a|classic`, `?figures=mod|heir|mj|kaykit`, `?perf=1`, `?relay=ws://host:port`, `?start=act2|act3`, `?jamsheed=now`.

Bots hide grind: the quest bot grants materials and teleports, so passing `act1`/`act2` does not prove a human can progress. Nothing below the duel balance has been judged by a human player yet.

## 5. Code map (106 scripts, ~42k lines; full table in `docs/CODE_MAP.md`)

Pattern: `overworld.gd` (class `Overworld`) and `duel.gd` (class `Duel`) are scene roots that hold shared state. Their logic lives in **part scripts** (`extends Node`, no class_name) created as `X.new(self)` in `_ready`, reaching the owner through `ow` / `d`. Parts have no `_process`; the owner calls them in a fixed order.

**Overworld:** `land.gd` (the whole map as constants: PLACES, ROADS, BIOMES; north = -z), `overworld_terrain.gd` (chunk streaming, ground mesh, scatter TABLES, MultiMesh batching, gather nodes, spawns, collision), `overworld_places.gd` (tower, houses, stalls, NPCs, stations), `overworld_interact.gd` (what's near the hero, prompts, talk/shop/craft, gathering), `overworld_hero.gd` (movement, camera), `overworld_sky.gd` (sky/sun/fog by time and biome), `overworld_duels.gd` (starting duels, PvP handshake), `overworld_remote.gd` (other players), `overworld_guide.gd` (ember trail along the main story), `overworld_booky.gd` (BOOOKINESS), `overworld_build.gd` (home building), `jamsheed*.gd`.

**Duel:** `duel.gd` (state, input, parry/slash rules, damage, rewards; 1,659 lines, the biggest rules file), `duel_enemy.gd` (foe state machine: intro, idle, windup with feints, strike, recover, open, finisher), `duel_stage.gd`, `duel_fx.gd`, `duel_read.gd` (readability: tells, ghost of the perfect swipe), `duel_posture.gd`, `duel_pvp.gd`, `combat_tune.gd` (`Tune.*`: exec_share, GAP, ARMOUR, loops), `combat_tick.gd`, `attack_def.gd`, `enemy_def.gd`.

**Shared:** `run.gd` (save, skills, XP, BUILD const), `content.gd` (reads `game/data/*.json`: items, crafting, skills, foes, loot, quests_*, cutscenes, rig, art; format in `docs/CONTENT_DATA.md`, lint with `python3 tools/content_lint.py`), `quests.gd`, `story.gd`, `craft.gd`, `items.gd`, `loot.gd`, `online.gd`, `quality.gd`/`tiers.gd`, `hud.gd` (duel HUD) and `world_hud*.gd` (land HUD screens), `cutscene.gd`, `music.gd`/`sfx.gd`.

**Look:** `mats.gd` (1,693 lines: every material and shader), `look.gd` (1,419: palettes, light, fog, ink hull rules), `look_ui.gd`, `art.gd` (2D WebP art), `fx.gd`, `blade_trail.gd`, `ground_ink.gd` / `overworld_dress.gd` / `overworld_cel_town.gd` (desktop-only cel world).

**Figures:** `rig_visual.gd` (1,346), `rig_looks.gd`, `rig_gait.gd`, `rig_clips.gd`, `mod_aura.gd`, `mj_figure.gd`, `fighter_visual.gd`, `placeholder_visual.gd` (pre-Build-22 fallback). Data in `game/data/rig.json`; assets in `game/assets/rig/`.

## 6. How the visuals work today

- **Cel look is the default** (`Mats.cel()` true unless `?look=` says otherwise). Every `StandardMaterial3D` the library makes passes through `Mats._cel_std` (flat two-tone ramp); sky, beacon and figure ("cinder") shaders have cel versions. Palettes per region and tower tier in `Look.CEL*`. Doc: `docs/ART_BIBLE_CEL.md`.
- **Ink line = inverted hull:** each inked mesh drawn again, pushed out, back faces only, unshaded ink `#0E0C0B`, no depth write (`Mats.CELHULL`, `Look.hull`). Cheap but doubles draws on inked meshes and gives uneven line weight; no screen-space edge pass.
- **Desktop-only cel world** (Full + cel): inked ground shader `celink`, redrawn trees/rocks, 147 Ballusbag street props, timber-frame house detail. Only **Ballusbag** got this treatment; other regions' places still use older props.
- **Painted skies** per region with cross-fade; BOOOKINESS changes the colour grade.
- **Figures:** one shared slim KayKit-based body + skeleton with **build sliders driven by stats** (bulk/stance, not height, ~10-15% cap), clothes/armour as slot pieces (head/torso/arms/legs/feet/cloak/extras) that carry the same sliders, merged on equip into one mesh per outfit. Heir rebuilt from the painting, blade model per tier, glow by level. AI image-to-3D (TRELLIS/Meshy) characters were tried and **rejected by the owner** (9 Dec); AI-3D weapons were kept. `docs/MODULAR_FIGURES.md`, `docs/CHAR_PROOF.md`.
- **Renderer:** web is WebGL 2 / Compatibility; desktop build also forces Compatibility (`tools/desktop.py`), plus its own "High" quality. No Forward+ features (no SDFGI, no volumetric fog, limited post).

**Known visual weak spots (from audits):** the world looks empty next to the figures; mixed styles (cel figures in older-styled regions, town NPCs read chibi); ink marks heavy in the foreground and crowns weak in dark regions; village ground near white; duel bar diamonds/posture still amber not blood red; menus not eyeballed after the HUD recolour; only Ballusbag has the dressed cel world.

## 7. How the game logic works today

- **Duel length = number of posture breaks**, not foe HP: an execution takes `exec_share` of max HP (land foes 0.7, some bosses 0.3-0.34). Lengthen fights with exec_share / break_per_parry; threaten with damage.
- **Level gap** (`Tune.GAP`): each level a foe stands above the hero past 2 → its blows +25% and parries fill its bar 8% less, up to 8 levels (PvE only).
- **Armour:** a landed PvE blow glances for half damage at `0.6·def/(def + foe accuracy)`; armour tiers I-III gated by Guard 1/4/8. PvP unchanged.
- **Foe levels 2-22** (thrall 2 … pyre 22), garlic `6 + 3.3·level`; drops via `loot.json` per foe.
- **Four rule sets were unified** in the combat pass (PR 99): clash, weapon ladder, weapon combining.
- **Content is ~2 h** authored; Act 3 + endings exist but are tuned by bots, not people.

**Known logic weak spots:** core loop thin (fight → loot → craft → stronger fight is loose); nothing unlocks after Blade 16 / Guard 8; Pyre Greatsword (tier 1) out-damages tiers 2-3; bandit/poacher → wight is a 2.8x jump; gather gates Mining/Woodcutting 40 need ~74k XP; armour tiers IV-V missing; garlic sinks end around 8.3k; teaching hints exist but have never been seen firing in real play (bots disable them); no scripted block lesson, no dodge-direction hint, no MOVES page; `duel.gd` still a 1,659-line monolith; Jamsheed `drops` rows in foes.json are design notes, not items; War mode unplayable.

## 8. Where major gains are likely

Visuals, roughly best return first:
1. **Roll the dressed cel world out of Ballusbag** to every region (props, buildings, inked ground), within the desktop budget.
2. **A real outline/post pass on desktop** (screen-space depth+normal edges, or a better hull with per-object line weight and distance falloff), plus a controlled colour grade. Watch draw calls: the hull currently doubles them.
3. **Fill the world:** set dressing, life (villagers, birds, smoke, ash), landmark silhouettes per region.
4. **Duel presentation:** camera cuts, impact frames, hit-stop, anime smear/speed lines on executions, blood-red UI consistency.
5. **One style everywhere:** NPC proportions, HUD and menu fonts/colours, orange vs blood red.

Game logic:
1. **Tighten the core loop** and the mid/late unlocks (§7 list); use `tools/midgame.js` to measure.
2. **Split `duel.gd`** into rules vs presentation (a fixed-seed duel pin is needed first so behaviour can be proven unchanged).
3. **Onboarding:** first 10 minutes, taught moves, the block beat.
4. **War mode reach/ranged balance** if the owner wants PvP back on the table.

## 9. How to hand work back

- Branch from `dev`, keep one goal per PR, PR into `dev`. Run `build.py`, `smoke.js`, `check.js --quick` plus touched scenarios and `budget` if you add art/shaders/start-up scripts. Re-take pins only on purpose and say why.
- Add a row to `docs/DECISIONS.md` for any rule change the owner approves.
- Put before/after screenshots in the PR (desktop Full, and phone Safe if you touched shared code).
- Anything that changes the owner's goal (style direction, rules, removing fallback looks, pushing to main) is the owner's call. Note: the owner chose to **keep** `?figures=mj|slim|heir`, looks B/C and classic for now (16 Dec).
