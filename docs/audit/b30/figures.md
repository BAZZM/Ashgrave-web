# Figures audit (dev e72ec60, Build 29)

Read-only audit of the character systems. Nothing was built or run; every finding was read in the code, and the
asset claims were measured with python on the files in `models/` and `game/`. Paths are under
`/home/user/ashgrave-web/`. No Critical finding (no crash or data-loss path found).

## Which figure is the default where

One switch decides it, twice over with the same text: `rig_visual.gd:207-220` (`_mj_on`) and `mj_figure.gd:125-141`
(`wanted`). With no `figures` argument both set `want = "mod"`, on every tier and platform. A modular figure is
always a KayKit `RigVisual` first; `mj_figure.gd` is added as its child and takes over only when the outfit is
dressed (`_finish`, 1298). Until then, and whenever a file fails, the KayKit figure is what shows.

| Where | Overworld and tower | Duel |
|---|---|---|
| Web, phone tier (Safe) | Modular, "light" (`_light`, 209): build baked, no springs, ink hull on the hero only, last 3 outfits shared (`_made`). KayKit until dressed | The same nodes: a hosted duel reparents the land's hero and foes (`duel_stage.gd:75-78`), it builds no figure |
| Web, desktop tier (Full) | Modular, full: live blend shapes, hull on all, spring bones (heir's chains only, see M2). KayKit until dressed | The same nodes |
| Desktop build | Same code path as web Full; files read synchronously from the pack (`mj_figure.gd:356-363`), so dressing starts at once. Safe chosen in settings gives the light form | The same nodes |
| `?figures=kaykit` | KayKit everywhere | KayKit |
| `?look=classic`, looks `b`/`c`, `?rig=0` | `PlaceholderVisual` (`fighter_visual.gd:66-69`: `proof()` needs `Look.cinder()`) | `PlaceholderVisual` |
| `?figures=mj` / `slim` / `heir` | The three earlier trials, flag only | same |

**"Duels still open on the old chibi figure on phones": partly confirmed.** There is no phone code path that picks
the KayKit ("chibi") figure for duels; phones default to modular like everything else. What happens is that a duel
shows whatever state the land's nodes are in, and on phones they are more often still undressed, for three reasons
read in the code: (1) only the hero's default pieces are prefetched (`index.html:31`); a foe's pieces are fetched
when it spawns; (2) on Safe a piece is never kept read and its bytes are dropped once the queue is idle
(`_scene` 457-459, `_sweep` 471-484), so every figure whose outfit is not among the last three ready-made ones
fetches and joins again; (3) `MADE_MAX = 3` (961) is smaller than a normal scene (see H3). The stand-alone duel scene
(`host == null`, `duel.gd:265-275`), which does build fresh figures, is reached only by bot arguments
(`overworld.gd:128`, `world.gd:80`).

## High

### H1. A failed download is permanent for the session, and a missing piece leaves a hole that is then cached
`game/scripts/mj_figure.gd:372, 379` (empty bytes stored), `353` (never asked again), `216-223` (`_man_read`),
`246-248` (`_lib_tried`), `1064-1065` with `1208-1209` and `1275`, `992-1012`.
- A request that fails once stores `_bytes[file] = PackedByteArray()`; `_get` then answers from that entry for the rest
  of the session. Manifest lost: `_man_read = true`, every foe and townsperson stays KayKit and the hero wears the
  built-in `OUTFITS.heir`. Body lost: every figure stays KayKit (`_pinned`, never swept). `anims_slim.glb` lost:
  `_lib_mj` stays null, so the slim body plays KayKit's clips with the `_arms_in` correction every frame (740).
- A piece lost: `_wear` has already put that piece's `hides_regions` into `_mod_hide` before the fetch, and `_worn`
  drops those body surfaces whether or not the piece arrived. A lost torso piece gives a figure with no torso.
- On phones `_keep_made_now` then files that holed mesh under the outfit's key (it only refuses when an unjoined piece
  is visible), and the next figures in that outfit take it ready-made without fetching anything.
- On the desktop tier `_sweep` returns at once (472), so the empty entry is never cleared.
Scenario: a phone on a weak connection drops one request while a town dresses. Confidence: confirmed by reading end
to end (not reproduced).
Fix, SAFE: (a) do not keep an empty result: mark the file failed, allow a small number of retries, and do not set
`_man_read`/`_lib_tried` on a failure (the "read, packed copy kept" marker also uses an empty array, so use a separate
set for failures); (b) collect `hides_regions` per piece and add them in `_piece` only when the piece's scene was
read; (c) in `_piece`, on failure set a flag that makes `_keep_made_now` return.

### H2. Every other player's figure wears the local player's sorcery aura
`game/scripts/rig_visual.gd:476-487`; `game/scripts/mod_aura.gd:29-30, 53-56`.
The aura is attached when `_rig_kind == "hero"`, and with the modular default the level is `"auto"` =
`Run.skill("sorcery")` of the local save. Remote players (`overworld_remote.gd:48`), a PvP opponent and all War
figures (`war.gd:277`, up to 30) are built by `FighterVisual.add_player` with the default kind `"hero"`, so each gets
an aura at *my* level (visible from 10% of the top level). Each is its own MultiMesh of up to 40 alpha quads, and each
build also runs a `JavaScriptBridge.eval` for `?aura=`. The aura hangs on the RigVisual, not on `_rig`, so the
"12 drawn" cut (`_lod`, 670) does not hide it.
Confidence: confirmed by reading. Fix, SAFE: `if _rig_kind == "hero" and _me` (a `--aura=` argument can keep its
present meaning). Showing other players their own aura needs their level in the `online.gd` message: NEEDS-DECISION.

### H3. Phones: the hero's ready-made outfit does not survive a scene, so the KayKit hero returns at every floor and land load
`game/scripts/mj_figure.gd:961-963, 1009-1012, 1042-1043, 471-484`; `game/scripts/world.gd:133, 786-788`.
`_made` keeps three outfits, least recently used out first. Every scene builds a new hero (`make_hero`), which
dresses first and so becomes the oldest entry; the scene's other outfits follow. A tower floor has a guardian, elites,
lessers and the smith; a town has a dozen people, each in a unique outfit (`npc_*` rows in `mod_manifest.json`). By the
next `reload_current_scene` (every guardian kill) or land/tower change the hero's entry is gone and the bytes were
swept, so the hero fetches nine files again, reads and joins them in GDScript, and stands as the KayKit figure
meanwhile. The same applies to a foe kind met again after three others.
Confidence: likely (follows from the code; the count of distinct outfits per floor was not measured in a run).
Fix: never evict the entry whose maker was `_mine` (one mesh more held on phones): SAFE in code, but it moves the phone
memory readings, so check `budget` at Safe. Raising `MADE_MAX` is NEEDS-DECISION (phone limits are the owner's).

## Medium

### M1. The duel camera stands back for a tall foe only if the foe finishes dressing during the duel
`game/scripts/mj_figure.gd:1311-1316`; `game/scripts/duel.gd:162, 175-181`.
`set_tall` has one caller: `_finish`, which walks up from the figure looking for a duel. Foes are normally dressed in
the land or tower before the duel adopts them, so no duel is found and `cam_tall` stays 0: Jamsheed and the guardians
(manifest `scale` 1.15-1.2) get the ordinary framing. If the foe happens to dress after the duel began, the camera
moves mid-fight, and an ordinary foe (`_scale` 1.0 gives `set_tall(1.1)`, `t = 0.5`) moves it too. So the same duel is
framed two ways depending on download timing; in a pack the last foe to dress wins.
Confidence: confirmed by reading. Fix, SAFE (restores what Build 28's note describes): when the duel adopts its
foes, read the target's `_mj` (`_taken`, `_scale`) and call `set_tall` once; again in `switch_target`. Whether a
1.0-scale foe should move the camera at all (the `+ 0.1`) is NEEDS-DECISION.

### M2. Spring bones run on the heir's cloth only; every other outfit's capes, gowns and scarves are rigid on desktop
`game/scripts/mj_figure.gd:885-910`.
`_springs` looks for six fixed chain roots: `cloth_back_1`, `front`, `left`, `right`, `mantle`, `scarf`. Those names
exist only in the heir's tabard, pauldron and scarf. Every other piece names its chains after itself
(`cloth_seer_b_1`, `cloth_guardian1_cape_1`, `cloth_civ_gown_ash_fl_1`, `cloth_thrall_scarf_1`: about 150 chains
across `models/mod_*.glb`, listed with python), so `n == 0` and the simulator is freed. This is the likely cause of
the doc's known gap "long skirts and gowns cross a raised thigh (the seer most)".
Confidence: confirmed (code and bone names in the files). Fix, NEEDS-DECISION (visible, and a spring simulator per
figure on desktop): take every bone matching `cloth_*_1` whose parent is not a cloth bone.

### M3. Any gear change tears the hero down to the KayKit figure and dresses it again
`game/scripts/fighter_visual.gd:204-206`; `game/scripts/rig_visual.gd:243-258, 274-291`.
`redress` calls `configure`, which frees `_rig` with the modular child and rebuilds from the KayKit body. Desktop: a
few frames of the KayKit hero plus a full re-join. Phone: a weapon-only change finds the outfit ready-made, but a helm
or armour change that alters the piece list fetches and joins everything again. In-flight jobs are handled correctly
(freed callables are skipped at 424, a freed maker hands on at 982-984), so this is visual, not a crash.
Also `add_player` builds twice: `_ready` builds the default hero, then the first `configure` rebuilds
(`overworld_remote.gd:48-64`, `war.gd:277-282`).
Confidence: confirmed by reading. Fix: keep the old `_rig` until the new one is dressed: NEEDS-DECISION (a real
change to the build order). For `add_player`, configure before `add_child` as `add_foe` does: SAFE.

### M4. Every session compiles `placeholder_visual.gd` at its first fight
`game/scripts/duel.gd:289`.
`preload("res://scenes/placeholder_fighter.tscn")` sits in a `--pack=` debug branch, but a preload is resolved when
`duel.gd` loads, and that scene's only resource is `res://scripts/placeholder_visual.gd` (read from the exported
`.scn`). So the 635-line classic figure is compiled in every session from the first duel on, against
`docs/PERF_BUDGET.md` ("Keep it so": `?look=classic` only), about 0.6 MB by that document's own rule.
Confidence: confirmed by reading (malloc not measured). Fix, SAFE: `extra = FighterVisual.new_placeholder()`.

### M5. Desktop tier: no sharing, one long job per figure, and read pieces are never released
`game/scripts/mj_figure.gd:1052-1061` (`_made` only when `_light`), `1254-1293` (`_worn` and `_merge` are one job),
`419-430`, `437-465`, `471-472`.
- Each figure joins its own mesh, in per-vertex GDScript loops, inside one job; `JOB_MS` is only tested between jobs.
  This is the long frame the doc reports (415 ms). Twelve townspeople are twelve joins.
- `_packed` keeps every piece ever read, with its six shapes, for the session; `_sweep` does nothing at Full. A long
  session through the tower and the towns reads most of the 229 pieces (14.7 MB as glb).
- `_flat_mats` (503) also only grows: one material and one 1x1 texture per colour, and the hero's tinted colours
  change with each slaying and vitality level.
Confidence: confirmed by reading; the memory figure was not measured. Fix: share the joined mesh at Full too (blend
shape weights are per instance, so the key can leave the build out) and split `_merge` across jobs: no visual change
but not small; and an LRU on `_packed`. Mark SAFE in intent, to be measured with `budget`.

### M6. The phone's "12 figures" limit caps drawing, not dressing
`game/scripts/rig_visual.gd:638-681`; `game/scripts/mj_figure.gd:173-212`.
NEAR/MOST (4/12 on Safe) hold: the modular figure is a child of `_rig`, which `_lod` hides. But `setup` runs for every
rig in the scene, so a hidden or off-screen figure still fetches, reads and joins its outfit and holds its mesh. With
unique townspeople that is one joined mesh each, whatever is drawn.
Confidence: confirmed by reading. Fix, NEEDS-DECISION (pop-in): start `_wear` only once the figure is first inside
the MOST cut.

### M7. The build sliders stack well past 10-15%
`game/scripts/mj_figure.gd:47, 1156-1179`.
Each slider is clamped to 0..1 and applied in full (`BUILD_GAIN = 1.0`); nothing limits the sum. Measured on
`models/mod_body.glb` (rest pose, band of the torso): `bulk` alone at 1.0 deepens the chest 27% and widens the waist
17%; `heavy` adds 18% and 22% depth; blade, guard and vitality all at 99 (thick_arms, heavy, broad, bulk at 1.0) give
chest depth x1.52 and waist depth x1.40. Foes are unclamped by design (`brute` bulk 1.4), and `?build=` is unclamped.
Confidence: likely (the measure is of the body mesh only, bands chosen by height). Fix, NEEDS-DECISION: lower
`BUILD_GAIN`, or scale the hero's set so its largest section change stays inside the cap. Also Low: the build is read
only when the figure dresses, so a level-up shows after the next rebuild.

### M8. Most of the hero's equipment does not show on the modular figure
`game/scripts/mj_figure.gd:664-696`; `models/mod_wear.json`.
`_take_over` moves only what hangs on the hand bones, hides the hero's left-hand gear (the shield, 676) and hides the
rest of the KayKit figure, so the shield, the twin blades' second blade (on the back), bow, knife belt, spell focus
and coal are gone, while block and dual-wield clips still play. The wear table has rows for "plate" armour, the
great helm and two item ids; of the three armours and three helms only `wardens_plate` and `watchers_helm` change the
figure. Confidence: confirmed. NEEDS-DECISION (art).

### M9. A request that never returns stalls the phone's clean-up and everyone waiting on that outfit
`game/scripts/mj_figure.gd:368-380, 415-416, 472, 1057-1059`.
The `HTTPRequest` has no `timeout`. While a file stays in `_waiting`: `busy()` is true (`rig_cycle.gd`,
`soak_bot.gd` wait on it), `_sweep` never runs on Safe, and figures queued in `_making` behind the stalled maker stay
KayKit. Confidence: speculative (needs a hung fetch). Fix, SAFE: `http.timeout = 20.0`, with H1's retry.

### M10. The desktop build ships 20.6 MB of models nothing loads by default
`tools/desktop.py:62` packs `models/*` (37 MB). Only `mod_*`, `anims_slim.glb` and the two JSON files are read without
a flag. Unused there: `char_*`, `foe_*`, `boss_*` (17.0 MB), `anims_mj.glb` (1.87), `wpn_*` (1.19), `heir_slim.glb`
(0.36), `base_slim.glb` (0.16), `weapons.json`. Fix, SAFE: pack `mod_*`, `anims_slim.glb`, `mod_*.json` only.

## Low

- **A clip restarts if the outfit lands mid-action.** `mj_figure.gd:263-268`: `_apply_lib` swaps the library and calls
  `_start(seg)`, which seeks to the segment's start; a windup in progress then lands late against the duel's clock.
  Confirmed by reading. SAFE: seek to the old position after `_start`.
- **The aura's level is read once per build** (`mod_aura.gd:100-103`; its timer only re-reads calm and safe).
- **Hidden KayKit parts keep costing after the take-over**: `_unshear` still runs for hidden gear
  (`rig_visual.gd:521-531`; `_take_over` removes only moved pieces from `_hung`), the bone attachments still update,
  and the hidden gear meshes stay referenced so `shed()` can never drop them. SAFE: clear `_hung` in `_take_over`.
- **Per-frame allocations per figure**: `_on_screen` builds `[0.0, 1.0, 2.2]` and fetches the camera, `_lod` fetches
  it again (`rig_visual.gd:720-731, 664`); `_gait_offsets` appends small arrays while over the top gait; `sync` is
  about 82 calls through `call()` (`mj_figure.gd:734-741`). Every figure, weapon or not, owns a `BladeTrail`.
- **Shared materials kept outside the library**: `_flat_mats` (`mj_figure.gd:503-541`) are made by
  `Mats.fresh_shaded` and kept in a private dictionary, so `Mats.count/sweep/stats` do not see them. No
  `StandardMaterial3D.new()` or `ShaderMaterial.new()` exists outside `mats.gd` (grep): the rule holds.
- **Dead branches**: `rig_visual.gd:1230-1235` (casts the weapon material to `StandardMaterial3D`, left from the dropped
  `--rig` look; a null dereference if ever reached); `rig_looks.gd:35-40` `_mj_extra` (rig.json now has `guardian5`).
- **JS calls per figure on web**: `_arg("mjscale")` in every `_decide`, `_arg("mjgait")` twice per `_give_gaits`.
- **Prefetch** (`index.html:31`): fetches `mod_head_face_base` and `mod_hair_short_messy`, which the default hood
  removes (`hides_slots`), and runs in `?look=classic` and `?rig=0` where no rig exists (about 3 MB).
- **The flag is parsed in two places** (`rig_visual.gd:207`, `mj_figure.gd:125`); they must be edited together.
- **Docs behind the code**: `docs/MODULAR_FIGURES.md` opens "A test flag" and lists "Jamsheed and the town cast have
  no outfits yet" (both have, in the manifest); "another player shows the hero's build" no longer holds (`_is_me`,
  1183); CLAUDE.md does not mention `models/` or `mj_figure.gd`.
- **No test covers the modular path's failures**: `check.js` passes only `--figures=kaykit` (duel-slam, pin-scenes);
  nothing asserts on a missing piece or manifest.

## Tier rules

| Rule | State |
|---|---|
| Phones: 12 drawn, 4 at full rate | Holds for drawing and animation (`rig_visual.gd:638-681`). Does not limit dressing or memory (M6); the aura is outside it (H2) |
| Pieces load on wear | Holds. Exception by design: the hero's defaults are prefetched, on both tiers (the doc says Full only) |
| `game/desk/` only through `Run.desk()`, never preloaded | Holds: the folder has only its README; no `res://desk/` path outside `quality.gd` |
| Bots by `load()`, never `preload` from runtime scripts | Holds |
| Scripts named in "Keep it so" not preloaded | Broken once: `duel.gd:289` (M4) |
| Only `mats.gd` makes materials | Holds for `.new()`; `_flat_mats` is a private cache (Low) |

## Dead weight

Packed size = the script with its comment lines emptied, as `build.py` packs it; gzip in brackets.

| File | Who references it | Packed | Loaded when | To delete |
|---|---|---|---|---|
| `placeholder_visual.gd` (635 lines) | `fighter_visual.gd` (`new_placeholder`, `is_placeholder`), `placeholder_fighter.tscn`, hence `duel.tscn` and `duel.gd:289`; `check.js` `pin-figures`, `classic`, `rig-cycle` (classic leg); `tools/pins/figures.json`; `global_script_class_cache.cfg` | 26 KB (7.6) | `?look=classic`, looks b/c, `?rig=0`; and every session's first duel (M4) | Owner's decision (kept "one release" since Build 22). Then: the three scenarios and the pin, `Look`'s classic branches, the `fig|` keys. Blocker: `duel.scn` is a binary export that instances `placeholder_fighter.tscn`, and no editor is installed; keep a few-line stub class at that path, or build `$Player`/`$Enemy` in code |
| `mj_figure.gd`, MJ/slim/heir parts | `rig_visual.gd:467-471` | about 200 of 1,552 lines: `FIGURES`, `WEAPONS`, `DRESSED`, `SLIM`, `_weapon_*`, the stand-in (609-629), `_arms_in`, `_stage`, `_gear_k`, `_seat`, `MJ_GAITS` | With the script, at the first rig, both tiers | Take `mj`, `slim`, `heir` out of the two flag lists and delete those parts. No scenario or pin uses them |
| MJ assets in `models/` | only those flags | 20.6 MB (list in M10) | never by default; packed into the desktop build | Delete with the code; until then exclude from `desktop.py` |
| `rig_proof.gd` (321) | `overworld.gd:413-418` (`--looktest=proof-*`), `tools/proof_shots.py`, `build.py` `RIG_SCRIPTS` | 12 KB (4.3) | debug argument only | File, that branch, the build.py entry, proof_shots modes. No scenario |
| `rig_looktest.gd` (334) | `overworld.gd` `--looktest=rig*`; `check.js` `rig`; `rig_shots.js`, `foe_lineup.js` | 10 KB (3.5) | debug argument only | Keep: the `rig` scenario runs through it |
| `rig_check.gd` (565) | preloaded by `rig_looktest.gd` and `rig_cycle.gd`; `check.js` `rig`, `rig-cycle` | 20 KB (6.5) | debug argument only | Keep |
| `rig_runtest.gd` (188) | `rig_visual.gd:320-324` (`--runtest=`) | 6.5 KB (2.4) | debug argument only | File plus `_test_v`, `_runtest`, `_runtest_speed`, `debug_gait` in `rig_visual.gd`. No scenario |
| `tex_looktest.gd` (557) | `overworld.gd:91-92` (`--looktest=tex`), `tools/tex_shots.js` | 22 KB (7.0) | debug argument only | File, that branch, tex_shots.js. No scenario |
| `tex_kit.gd` (543) | preloaded by `overworld_terrain.gd:7` and `perf.gd` (an autoload), `world_hud_map.gd` | 18 KB (4.9) | at start, every session | Not dead: the terrain's texture kit. In the default cel look it draws flat; it earns its place only in `?look=a`/classic on desktop. Goes only with those looks (visuals lead) |

None of the debug scripts is preloaded by a runtime script. `mj_figure.gd` (1,552 lines) and `mod_aura.gd` (350) are
compiled on both tiers from the first rig, that is from the title.
