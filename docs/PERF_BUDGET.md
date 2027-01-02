# Ashgrave memory budget

Measured 13-14 Nov 2026 in headless Chromium (software WebGL), Build 12 (`dev`) against
`lane/p-perf-soak`. Godot monitors are the engine's own counts; "renderer" is the
Chromium tab process (Pss). No iPhone was measured: see the last section.

## Baselines by phase (branch; 320x180 unless stated)

| Phase | wasm heap | textures | video (tex+buffers) | nodes | draws | primitives |
|---|---|---|---|---|---|---|
| Title, 844x390 at dpr 3 | 79.8 MB | 22.0 MB (dev 35.5) | 37.3 MB (dev 59.7) | 964 | 645 | 173k (dev 639k) |
| Title (village) | 79.8 | 2.4 | 17.7 (dev 25.5) | 964 | 566 | 156k (dev 565k) |
| Land, roaming | 79.8 (dev 95.8) | 3.2-5.0 | 18.5-22.1 | 690-1224 | 300-530 | 50-200k |
| HUD screens open | 79.8 | 5.7-6.5 | 21.5-23.6 | 1300-1340 | 710-1070 | |
| Tower tier | 79.8 | 2.4 | 18.1 | 268-310 | 685-784 | 250k |
| Pack duel, tier 2 | 79.8 | 3.8-4.5 | 19.6-21.6 | 343-393 | 730-910 | |

Renderer process: ~270 MB at the phone-shaped title, 310-345 MB through the soak.

## Findings, ranked

| # | What | Size | Status |
|---|---|---|---|
| 1 | Ambience: every land/tower scene load duplicated `ambience.wav`; the web engine decodes each new stream into a 4.6 MB stereo Float32 AudioBuffer and never frees it. Also caused the one wasm heap growth (80 -> 96 MB at the first tower load) | 4.6 MB per scene load, unbounded | fixed (`sfx.gd`) |
| 2 | Canvas at devicePixelRatio 3: 2532x1170 for an 844x390 page, though 3D renders at ~640 rows anyway | Godot textures +12.5 MB; browser drawing buffers +1.65 Mpx x 4-8 B each (estimated 7-20 MB) | fixed: page caps the ratio at 2 (`index.html`) |
| 3 | Figure spheres and tori at engine defaults (64x32, 4096 triangles each), one set per figure | ~0.1 MB per part per figure; 8.2 MB buffers in the village; 72% of primitives | fixed: shared, 24x12 and 32x12 (`placeholder_visual.gd`) |
| 4 | Fixed engine buffers: ~15 MB of buffer memory in every scene, even the tower | 15 MB | not fixed: engine pools (likely `rendering/gl_compatibility/item_buffer_size`); project.godot is not this lane's |
| 5 | GPU process (software GL) grows ~1.3 MB per scene load; Godot's texture and buffer counts stay flat | ~5 MB a cycle | not fixed, cause unknown; may be the software driver only |
| 6 | Save (1 KB JSON every 5 s) and crumbs (1.3 KB every 4 s) | negligible | none |

No leak in Godot objects: across 5 cycles nodes (1224 at the hearth), orphans (0),
resources (49), objects, textures and wasm heap are flat on dev and on the branch.

## perf-soak: dev versus branch

| | dev (Build 12) | branch |
|---|---|---|
| Phone title video memory | 59.7 MB: FAIL (ceiling 48) | 37.3 MB |
| Peak video memory, soak | 34.4 MB: FAIL (ceiling 30) | 23.6 MB |
| Peak wasm heap | 95.8 MB | 79.8 MB |
| JS heap growth per cycle | 33.2 MB: FAIL (limit 10) | 6.3 MB |
| Renderer growth per cycle | 46.6 MB: FAIL (limit 20) | 6.4 MB |
| Cycles completed | 3 (a lost duel outlasted the 400 s limit in cycle 4; dev renders 4x the primitives) | 5, 1519 game s |

Thresholds after the warm-up cycle, per cycle: wasm heap 2 MB (bytes in use since Build 16; see the heap step section), JS heap 10 MB, renderer
20 MB, nodes 25, orphans 0, textures 0.25 MB, objects 150, resources 2. Ceilings: wasm heap
128 MB, video 30 MB (320x180; 27.5 since 16 Dec 2026, "Figures share one mesh on every tier"; since 23 Dec 2026 heap 168 MB and video 57 MB for the redrawn town and cast, the owner's choice), phone title video 48 MB. The soak runs with sound on (as
after a first tap): with a suspended audio context no sound ends and the engine keeps a
copy of each, a headless artifact.

## The wasm heap step (Build 16 candidate, 14 Nov 2026)

**What the page can see.** The memory size (`heap`) only grows, in 16 MB steps, so "flat" meant "did not cross the
next boundary". The soak now also reads dlmalloc itself: `tools/check.js` finds the address of dlmalloc's state in
the stock engine (the first `i32.const; i32.load` in the exported `malloc`, 4055396 in part0-2.wasm) and the page walks
the heap as `mallinfo()` does, read-only. Columns: `mfp` (bytes malloc has taken from sbrk: the real top), `mused`
(bytes in live allocations), `mfree` (free bytes inside, top included). At the title: heap 79.8, mfp 67.9, mused 50.6,
mfree 17.2 MB. `--soak-hist` (debug) prints in-use chunks by size each cycle.

**What it showed: a slow, steady growth that is not new.** Full quality, cycle lines (MB):

| tree | cycles | mused, cycle 2 -> last | per cycle | heap |
|---|---|---|---|---|
| Build 16 candidate (80d9791) | 12 | 56.4 -> 73.1 | 1.7 | one step, 79.8 -> 95.8, in cycle 5; flat after |
| Build 15, live (733337c) | 6 | 56.1 -> 63.0 | 1.7 | one step, in cycle 5 |

Same rate on both: the quality system did not cause it. The step at cycle 5 is where mused (about 61-62 MB, plus
fragmentation) first needs more than the free space and the top: Build 15 passed its gate because its cycle-5 reading
happened to come before the crossing. Not a one-time high-water mark: mused rises every cycle, linearly, through 12
cycles (55.1, 56.4, 58.0, 59.3, 61.8, 63.2, 64.7, 67.7, 69.0, 70.0, 71.6, 73.1), with nodes, objects, resources and
orphans flat. At this rate a phone gains one 16 MB step about every 9-10 cycles (45-60 minutes of play).

**Where it is (partly found).** Probes of one part of the cycle (`--soak-only=`, sound on): screens, roaming, wild
duels won, wild duels lost, gathering and fast travel each flat within about 0.3 MB a cycle; idle flat; a scene load
every 6 s about 45 KB a load; sounds played or Sfx nodes made and freed flat; the tower part alone (tier 1 duel, pack
duel on tier 2, death on tier 3, four scene loads) about 0.6-0.9 MB a cycle. The chunks that grow there are groups
of three sizes in lockstep, about 32 groups a cycle: 8200, 6152 and two of 1032 bytes (8192, 6144 and 1024 bytes of
payload), holding 256-entry tables with descending ids (an engine-side table that grows by 256 slots at a time).
Not found: what owns them (no Godot object count moves, and no script calls a server directly). Loading the HUD
font once per run instead of per scene was tried and changed nothing (not kept). Next step for whoever picks it
up: `--soak-only=tower --soak-hist` with the tower duels and the tier travel split apart.

**The gate.** Growth of the wasm heap is now judged on `mused`, the bytes in use, with the same limit, 2 MB a cycle
from cycle 2 to the last; the memory size and `mfp` are reported (`info`) but not gated, and the 128 MB peak ceiling
stays. Over 5 cycles the old gate read any single 16 MB step as 16/3 = 5.3 MB a cycle (or 4.0 over 4 intervals),
whatever the real rate, so it failed or passed on where a boundary fell. If the reader is missing (another engine
build: the pattern is not found and the columns read `-`), the memory size is gated as before. `SOAK_CYCLES=N` plays
a longer soak (the time limit grows with it).

Does it still catch Build 12? Yes, unchanged: Build 12 failed on JS heap 33.2 MB a cycle (limit 10) and renderer
46.6 MB a cycle (limit 20), gates this change does not touch; its 4.6 MB per scene load sat in the page's audio
buffers, not in the wasm heap. A wasm-side leak of that size would also fail the new gate: the soak makes at least
four scene loads a cycle (tower in, two tier changes, death home), so 4.6 MB a load is at least 18 MB a cycle against
2. Margin today: 1.7 against 2.0; the worst 3-interval window in the 12-cycle run was 1.96, so a 5-cycle run can come
close. The leak is real and should be fixed, not the limit raised.

## Leak hunt in the tower (Build 18 tree, 14 Nov 2026): not isolated

Tower part only (`--soak --soak-only=tower --soak-hist`), Build 17 + Act 2 tree (dc85eb2), `mused` per cycle (MB):
59.9, 60.4, 61.2, 61.7, 62.6: about 0.7 MB a cycle, the same as on Build 16. Counting the growing chunk groups
(8200 + 6152 + 2 x 1032 bytes, about 16 KB each) at every change of activity (`SOAKG` lines) shows where they come:

| step | groups added | real seconds |
|---|---|---|
| each scene load (tower in, tier 2, tier 3, death home) | 0-2 | 2 |
| tier 1 duel | 7-9 | about 11 |
| pack duel, tier 2 | 13-19 | about 34 |
| tier 3 duel (lost) | 9-10 | |
| standing idle in the tower, 60 game seconds (`--soak-tower-idle=60`) | 14, every time | about 23 |

So it is not the duels and not the loads: it is time spent in the tower scene, at about 0.6 groups a real second
(about 10 KB/s), and nothing like it in the land (a 260 s land idle was flat on Build 16). Each tower cycle adds
about 32 groups. The chunks: the 8200 one holds 256 entries of 32 bytes ({n, 0, 0, 0, 0, 0x100, 0, 0} with n counting
down by one); the 6152 one starts with a self-pointing pair (an empty list head) and points at another chunk of the
same shape. Owner not identified (the wasm has no names).

Removals tried, each during the 60 s tower idle unless stated, and none changed the 14 groups (so do not repeat them):

| removal (debug switch) | groups in the idle |
|---|---|
| duel HUD and tower HUD drawing off (with duels, a game-side switch since reverted) | unchanged per duel |
| sound plays off (`Sfx.play`; with duels; reverted) | unchanged |
| sparks, vibration, hit-stop and slow motion off (with duels; reverted) | slightly fewer per cycle (shorter duels), still growing |
| every OmniLight3D in the tower freed (`--soak-strip=OmniLight3D`, with duels) | unchanged |
| tower state publishing (`Online.publish_state` every 3 s) off (reverted) | 14 |
| every MeshInstance3D, MultiMeshInstance3D, CPUParticles3D freed | 14 |
| every Light3D and the WorldEnvironment freed | 14 |
| every node of the tower scene paused (process, physics, input) and every CanvasItem hidden (`noprocess:Node`) | 14 |
| no 3D rendering at all (`no3d`: root viewport `disable_3d`) | 14 |
| every AudioStreamPlayer in the tower freed (ambience included) | 14 |
| autoloads Online and Perf stop processing (`noauto`) | 14 |
| the soak bot's own per-frame work stopped during the idle (`--soak-quiet`) | 14 |

Earlier (Build 16): loading the HUD font once per run changed nothing. Not tried: `--soak-pin` (keeps every material
and sky of cycle 1 alive, so shaders are never rebuilt; written, never run), an idle with `Engine.time_scale` 1 (is
it per game second or per real second?), an idle of 30 and 120 s (is it a rate, or a fixed cost of each tower visit
that takes a minute to show?), and removing the bare Node3D tree, the Camera3D and the hidden HUD nodes themselves.
Outside the tower (0.8-1.1 MB a cycle): not measured with the group counter in this round. Full `perf-soak` on this
tree, no fix: `mused` 57.8, 59.2, 61.0, 63.2, 65.0 MB, 1.9 MB a cycle against the 2.0 limit (passes, barely). Tools: `--soak-strip=` (class
names, `shadows`, `noprocess:<class>`, `no3d`, `noauto`), `--soak-tower-idle=S`, `--soak-quiet`, `--soak-pin`,
`SOAKG` counts and `window.__agmPeek(size, stride, n)` in `tools/check.js`; all off by default.

## Leak hunt, part 2 (14 Nov 2026): the physics servers' step

Same tower idle (`--soak --soak-only=tower --soak-hist --soak-tower-idle=S`), with new debug switches on the idle:
`--soak-idle-ts=X` (time scale held for the idle; the bot otherwise forces 4 in the tower too, because `World` has an
`is_land` property), `--soak-idle-real`, `--soak-idle-steps=N` (`Engine.max_physics_steps_per_frame`),
`--soak-idle-detach` (the tower scene is taken out of the tree for the idle), `--soak-idle-off=phys3d,phys2d,nav3d`
(servers `set_active(false)`; NavigationServer2D has no `set_active` here). The `idle-end` line now also prints real
ms, frames and physics ticks. Headless Chromium draws the tower at about 5 fps, so the engine runs its cap of 8 physics
ticks a frame and the game clock runs slower than real time x scale.

| idle | real s | frames | physics ticks | groups |
|---|---|---|---|---|
| 60 game s, scale 4 (as before) | 21 | 112 | 896 | 14 |
| 60 game s, scale 1 | 85 | 446 | 3568 | 56 |
| 10 game s, scale 1, 1 physics step a frame | 108 | 568 | 568 | 9 |
| 60 game s, scale 4, tower scene detached | 15 | 887 | 892 | 14 |
| 60 game s, scale 4, PhysicsServer3D, PhysicsServer2D, NavigationServer3D stopped | 22 | 112 | 896 | **0** |
| 60 game s, scale 4, NavigationServer3D alone stopped | 21 | 112 | 896 | 14 |

So: one group (about 16 KB) every 64 physics ticks, in every run; not real seconds, not game seconds, not frames, and
a rate, not a fixed cost of a visit. Not the scene at all (still there with the scene out of the tree), not
navigation: the stepping of the physics servers, which the game never uses (no bodies, areas, shapes or queries in
any script or scene). Not a soak artefact: at time scale 1 and 60 ticks a second a player would gain about 0.94
groups a second, about 54 MB an hour, wherever physics steps. Which of the two physics servers, and why the land
idle on Build 16 read flat, were not settled (budget spent); the 4-slots-a-tick, 256-slot pages look like an engine
pool that hands out entries each step and never takes them back, not confirmed.

Fix: `perf.gd` `_ready` stops both physics servers (`--physics-on`, debug, keeps them). Full `perf-soak` after
(5 cycles, whole journey, land included): `mused` 59.70, 59.71, 59.91, 59.91, 59.91 MB, 0.1 MB a cycle (was 1.9:
57.8 -> 65.0); every other gate passes, peak heap 95.8 MB. The land part's own 0.8-1.1 MB a cycle went too, so the
land was leaking the same way. Tower idle with both physics servers off: 0 groups in 896 ticks (the run above; not
rerun with the shipped switch, the soak stands for it). `load duel-win duel-tower tower-walls quality` pass.

## Trade-offs for the quality setting (phone title, dpr capped at 2)

| Change | Saving |
|---|---|
| Sun shadows off | draws 645 -> 247, primitives 173k -> 84k; memory not visible in monitors (1024 atlas, est. 2-4 MB) |
| 3D scale x0.75 (640 -> 480 rows) | textures -2.7 MB, fill rate -44% |
| Pixel ratio cap 1 instead of 2 | textures 23.0 -> 9.0 MB plus browser buffers; HUD visibly soft |
| Sky radiance 64 instead of 256 | -0.65 MB; metal reflections duller |
| Shadow atlas 512 | not visible in monitors (est. 1.5-3 MB) |

## Quality levels (Build 15: `game/scripts/quality.gd`, `run.gd`)

Two levels, saved in the save's `settings` key (`quality`, plus `q_auto`, `q_auto_done`, `q_auto_n`, `q_mark`) and
mirrored in the small localStorage key `ashgrave_quality`, which `index.html` reads before the engine starts. A save
without the key loads as `full`; a level string this build does not know reads as `safe` (and stays stored untouched);
an older build ignores the key and drops it on its next save (the level then resets to full there). `?quality=safe|full`
on the page address (or `--quality=` as a user arg) sets the level for that session only, never saved, and also sets
the pixel-ratio cap from the first frame.

**What `safe` changes**: pixel-ratio cap 1.5 instead of 2 (the big one; applies from the first frame of the next
launch), and sun and moon shadows off with the shadow atlas released (size 0). The 3D render scale (`scale_k`) and
sky radiance (`radiance`) levers exist in `LEVELS` but are left at the full values: with them in, safe soaked with a
16 MB wasm heap step at cycle 5 (three runs, atlas 0 and 256); without them, and with the setters guarded to run only
on a change, the safe soak is flat at 79.8 MB through all five cycles. Cause of the step not isolated (it appeared with
those two levers on, at a heap growth boundary). The HUD is a little softer at 1.5 (text and bars stay legible in the captures); the owner accepted
that for not crashing. Not changed: draw distance and chunk radius (no memory saving measured). Switching in the
game: to Safe applies shadows, scale and radiance at once and the cap at the next launch; back to Full takes effect
at the next launch only (the button says so), and the stored level changes immediately.

Measured, headless software WebGL, 844x390 at dpr 3 (Godot monitors, video = textures + buffers, MB):

| Phase | full | safe, cap 2 | safe, cap 1.5 | safe, cap 1.0 |
|---|---|---|---|---|
| title | 39.1 | 40.0 (buffer reading 4 MB high, transient) | **30.2 (-8.9)** | 25.7 (-13.4) |
| land (road-wide shot) | 34.3 | 30.9 (-3.4) | **25.4 (-8.9)** | 20.9 (-13.4) |
| duel (HUD shot) | 35.8 | 26.5 (-9.3) | **23.6 (-12.2)** | 18.2 (-17.6) |

**Shipped safe** (cap 1.5, shadows off, atlas released) against full, video MB: phone title 37.3 -> 26.6 in the soak (-10.7), land shot 34.3 -> 23.1 (-11.2), duel shot 35.8 -> 21.3 (-14.4). Safe soak: heap 79.8 in every cycle, buffers 17.6 against 15.5 in full (+2 MB). The table above was measured with the scale and radiance levers on. Cap 1.5 saves at least 8.9 MB in every phase, so it is the one used (1.0 would save 4.5 MB more with a much softer
HUD). Textures alone: title 23.0 -> 14.1 at 1.5; land 18.4 -> 9.5; duel 24.3 -> 12.1. Buffers (15-16 MB land, 11.5 duel)
do not move with any lever; the shadow atlas does not show in the monitors either way. Levers alone at the title
at cap 2 (earlier run): shadows off draws 424 -> 247 and primitives 124k -> 84k, no memory; scale x0.75 -2.7 MB;
sky radiance 64 -0.65 MB. At 320x180 (the soak size) the levers save almost nothing (about 0.4 MB): the saving is the
phone-sized canvas. Wasm heap is the same in both (79.8 MB).

`check.js quality` (PERFLOG means at 320x180, `--perflog` also prints the levers read back from the engine):

| Phase | level | draws | primitives | scale | shadowed lights | radiance |
|---|---|---|---|---|---|---|
| land | full / safe | 379 / 224 | 113k / 55k | 1.00 / 0.75 | 1 / 0 | 256 / 64 |
| tower duel | full / safe | 235 / 133 | 56k / 19k | 1.00 / 0.75 | 1 / 0 | 256 / 64 |
| duel | full / safe | 228 / 114 | 55k / 27k | 1.00 / 0.75 | 1 / 0 | 256 / 64 |

`perf-soak` (320x180, 5 cycles, sound on). Full (merged build): passes, heap flat 79.8 MB, video peak 24.1 MB. Safe, run three
times: phone title video 28.8 MB (textures 13.5 against 22.0 in full); per-cycle video 18.1 MB (full 18.5), textures
2.6 (3.0), buffers 15.5 flat, nodes, objects, resources and orphans flat, renderer growth 5-9 MB per cycle, draws per
phase about 40% lower. The buffer rise seen in the first safe run (17.6 MB) did not persist as a trend: it appeared only
on the cycle where the wasm heap stepped. **Safe fails the soak's heap check** (twice with the shadow atlas released, once
at 256): one 16 MB wasm heap step (79.8 -> 95.8 MB) in cycle 5, at the screens phase, then flat; full never stepped.
Not a leak (a single step, under the 128 MB ceiling) and not the atlas size; cause unknown, open for a phone to show. (Later: full steps the same way, and Build 15 too; the step is a slow growth common to both levels, see the heap step section above.)

**Automatic rule** (`perf.gd`, `_auto_safe_check`): when a boot reports a foreground death or a stall that is young
enough to show the banner (not a background reload, a shared tab or an old death), and the previous such death is
no more than 30 minutes before it, and both came after the level last changed, and the level is `full`, and the
game has not already switched by itself, the level becomes `safe` (saved, marked automatic) and the banner says so
once (and once more in the caption line). A death during the engine load (crumb phase `boot`) never counts. Why: one unlucky crash does not count; two a day apart do not count; two in half an hour is a loop. In `safe`
nothing further happens but the crumb. The player choosing Full (or Safe) resets the mark and re-arms the rule.
Every crumb carries `q` (level in force), `qa` (set by the game), `qd` (deaths counted since the last change; 0 on a boot that reported none) and
`qn` (automatic switches); the restart banner prints `Quality:` and the death line `q= qa= qd= qn=`. The six-
character report code already uses all 30 bits (heap 9, video 7, mode 3, minutes 6, dpr 2, nodes 3), so it is
unchanged: the level is on the banner line next to it.

**Hooks for texture and model lanes**: ask `Run.quality_allows("textures")` / `("models")` / `("shadows")` before
loading, creating or showing anything heavy, and skip the `load()` itself when it is false (a gated resource must
never be loaded, not loaded and hidden). `Run.quality_level()` names the level; to add a level or switch, add a row
or a key to `Quality.LEVELS` (a missing key counts as allowed). `Run.quality_tune_light(light)` and
`Run.quality_tune_sky(sky)` apply the level to lights and skies built in code; `Run.quality_apply(viewport)`
re-applies the level to a running scene (it walks the tree once). A feature name a row does not list is refused in
safe (typos fail closed). Gated features are decided when a scene loads and never loaded or unloaded mid-scene; a lane
that wants to notice a change reads `Run.quality_rev` (counts level changes). Lane G3: the live game's ground and water use textures at Full only (`overworld_terrain.gd`, `tex_kit.gd` GRAIN; three lossless maps, 2.63 MB of the pack). Measured in the real overworld (844x390): texture memory +3.15 MB on land and in a duel, video +3.6 MB, about +8k primitives and +0.5 MB of buffers (water meshes); Safe adds nothing (`texheld=0` in PERFLOG, checked by `check.js quality`). Lane G4a: trees use textures at Full only too (`packed/trees`, 256 px, 254,230 B (full mip chain) in the pack, +0.33 MB of texture memory; running total of ground, water and trees 3.48 MB on land and 2.88 MB of pack); draw calls and primitives in Greywood unchanged (304 and 90,496; foliage cards cost +5 draws and +0.7% primitives and are off); `check.js quality` also wants at least 3 textures held at Full on land. The QUALITY screen shows the device's compressed texture formats (`Run.gpu_textures()`). Nothing in the live game uses models yet.

## Budget for textures and skinned characters

Estimated iPhone footprint today, after the fixes: wasm heap 80 MB, compiled 43.7 MB
engine 50-100 MB, JS 20-30 MB, audio ~10 MB, Godot video 37-45 MB, browser drawing
buffers 10-15 MB, driver and shaders 20 MB or more: roughly 230-300 MB. The fixes freed
about 25-40 MB at rest and stop ~4.6 MB per scene load. Spend no more than that:
**textures at most 16 MB of GPU memory** (on iOS WebGL, desktop-compressed imports fall
back to RGBA8: a 1024x1024 with mips is 5.3 MB, so three such, or ASTC if the import
supports it), and **skinned characters at most 10 MB GPU and 15 MB wasm heap**
(meshes, skins, animation clips). Large images decode in the wasm heap, which never
shrinks: keep any single texture at 1024 or below. Uncertainty is high (+/- 50 MB in
the estimate); ship behind the quality setting and read the crumbs.

## What only a real iPhone can settle

The kill threshold; WebKit's compiled-code size for the engine; whether ambience leaked
the same way in WebKit (same engine JS, so likely); drawing-buffer count; whether
finding 5 exists outside software GL; HUD sharpness at the 2x cap on the device. The
banner's report code (`node tools/crumb_test.js --decode CODE`) and the crumb's heap,
canvas, dpr, device memory and GPU fields are for this.

## 2D item buffer size (lane G4a, 15 Nov)
The Compatibility renderer keeps several 2D instance buffers of `rendering/gl_compatibility/item_buffer_size` items (default 16,384) at 128 bytes an item, about 2.1 MB each, and adds one when the GPU lags, never freeing it; this game draws few 2D items. `game/project.godot` sets `gl_compatibility/item_buffer_size=4096` (it was 1024 until 23 Dec 2026). **Keep it well above what any screen draws.** Godot 4.5.2 has a fault here: when the last item of a frame lands exactly on the end of a buffer (1,024, 2,048 ...), the frame is dropped but its batches are kept, pointing at commands the next frame frees, and the game dies (`Parameter "pb" is null`, then a FATAL index; `rasterizer_canvas_gles3.cpp`, `_render_items`, the `index == 0` return). A letter is an item, and its outline another. War with a cannon in reach drew 1,024 (`war-raid` found it); the land's map draws about 924, the land in play up to 680. A frame with more items is split into batches, not cut: checked by drawing the skills screen, map, quests, title, land HUD, tower map and a duel HUD (hit text, damage numbers) at the default, 1024 and even 64, and the pictures match.

Measured in headless Chromium, 844x390 at dpr 3, `--perflog`, MB (bytes / 1,048,576), buffers (`RENDER_BUFFER_MEM_USED`) and video (textures + buffers):

| Screen | 16,384 buffers / video | 4,096 | 1,024 (shipped) |
|---|---|---|---|
| title | 15.8 / 41.1 | 5.3 / 30.6 | 2.7 / 28.0 |
| land | 16.0 / 43.4 | 5.5 / 32.6 | 2.8 / 30.3 |
| duel | 10.9 / 30.7 | 3.4 / 23.3 | 1.5 / 21.3 |

Saves about 13 MB of video memory on the title and land and 9 MB in a duel. Not measured: the 2.1 MB step the soak shows part-way through some runs (the extra buffer); with 1,024 items an extra buffer costs 0.13 MB. The iPhone's real saving is unproven (software GL here).

## Two tiers: desktop and phone (10 Dec 2026)

The owner asked for two memory paths: one that uses what it needs (desktop) and one that stays within a phone's limits.
The tiers are the two quality levels that already existed: **Full is the desktop tier, Safe is the phone tier.**

**How a device is picked.** With no choice saved, a touch-first device (`pointer: coarse`) or one whose browser reports
4 GB of memory or less (`navigator.deviceMemory`, Chromium only) starts on the phone tier; everything else on the desktop
tier. The test is made twice, in `index.html` (`TIER`, `__ag.tier`: before the engine starts) and in `run.gd`
(`_handheld()`: the default level in the save). The player overrides it on the QUALITY screen (from the next launch)
and `?quality=full` or `?quality=safe` overrides it for one visit.

**What differs.**

| | Desktop (Full) | Phone (Safe) |
|---|---|---|
| Download | core pack + engine + the drawn map pieces (`land_<hash>.wasm`, 0.2 MB); in a look that is not the cel one, also the add-on (`desk_<hash>.wasm`) | core pack + engine |
| Ground, water, tree and rig grain textures | only in the looks that are not the cel one (`?look=a`, `?look=classic`), from the add-on; the default cel look draws flat | no (flat colour) |
| Shadows, shadow atlas | on, 1024 | off, released |
| Pixel-ratio cap | 2 | 1.5 |
| Figures drawn near and at all (`rig_visual.gd` NEAR/MOST) | more | fewer |
| `budget` limits | one roomy ceiling for every stop: malloc 128 MB, video 64 MB, 500 draws, memory size 256 MB | per stop, the reading plus a little (unchanged), memory size 96 MB |
| `perf-soak` growth gates | the same for both: a leak is a leak |

**The desktop add-on.** `tools/build.py` writes two packs: `game_<hash>.wasm` (everything every device needs) and
`desk_<hash>.wasm` (`addon_paths()`: the textures only Full samples, `SHIPPED_TEXTURES` and `RIG_TEXTURES`, with their
`.import` remaps). `index.html` names it (`var DESK=...`) and, on the desktop tier in a look that samples it, fetches it
beside the game pack and hands it to the engine as `desk.pck` before the engine starts. `Quality.addon()` mounts it the
first time a texture is asked for (`TexKit.tex`, `RigVisual._detail_tex`); if it is absent or the fetch failed the game
draws flat, as Safe.

**Since 23 Dec 2026 every desktop fetches it.** `game/desk/` holds its first assets (Toffley's rocks, gates and pines), so
`DESK_ALL` is 1 and the default look fetches the add-on on the desktop tier too, about 3 MB more; the phone tier never does.
The next paragraph is how it was before.

**What else is in it (23 Dec 2026).** `DESK_FILES` in `tools/build.py` lists files that stay where they lie under `game/` but
go in the add-on, as only the desktop tier reads them: the full models of the clan forts,
 the drawn world's scripts (ground ink, dress, town, spots) and the installed desktop build's own scripts. What loads one asks `Kit.dressed()` or `Quality.addon()` first; when the add-on did not arrive, the
desktop tier draws the phone's world. Add to the list, and never `preload` what is on it.

`land_<hash>.wasm` is a second small add-on, `game/land/`: the town and land pieces drawn in Blender
(`tools/land_parts.py`). The page fetches it on the Full tier in every look and the game mounts it (`Quality.land()`);
without it `Kit.dressed()` is false and the land is drawn plain, as on a phone.

**Only the looks that are not the cel one fetch it.** The default ink-and-cel look draws ground, water, trees and figures
flat (`Look.flat_world()`; `RigVisual._detail_tex()` is null under `Mats.cel()`), so it samples nothing the add-on holds:
a probe at Full in the default look read `addon=-1` and no texture held. The page therefore asks for the add-on only when
the look is another one: `?look=a`, `?look=classic` or any other value that is not empty or `cel`, with a `--look=` game
argument winning over the URL (the same reading as `mats.gd` `cel()`). A desktop in the default look downloads what a
phone does and does not wait 3 MB longer to start. Content the cel look is to draw on desktop only must change that
condition in `index.html` as well as be listed in `addon_paths()`. New desktop-only content
(larger art, 3D weapons, finer textures) belongs in the add-on: list it in `addon_paths()` and gate its loading on
`Run.quality_allows(...)` and `Run.Quality.addon()`.

At the split (dev 5054a75 plus this change): the one pack was 5.10 MB gzip; the core pack is 2.06 MB and the add-on
3.04 MB. A phone downloads 11.19 MB instead of 14.23 MB; a desktop downloaded the same as before at the split, and since
the add-on is fetched only outside the cel look, a desktop in the default look downloads the phone's 11.19 MB too. Limits
(`check.js` `BUDGET.download`): core pack 2.75, phone total 11.90, add-on 8.00, desktop total 19.90 MB (2.60, 11.75 and 19.75 until 28 Dec 2026; the rise is asked of the owner, see the note in `check.js`).

What the tiers do not change by themselves: the phone title's malloc in use (59.5 of 60 MB at the split) is code, scenes
and menus that both tiers load.

**Phone streaming: scripts compiled at first use (10 Dec 2026).** A compiled script holds malloc for the whole session,
about 1 MB per 1,000 lines. Naming a `class_name` in a script (`var duel: Duel`, `Duel.new()`, `x is PlaceholderVisual`)
or a `preload` compiles the named script when the naming one loads, which for the land means at the title. Now loaded by
path at first use, on both tiers:

| What | Lines | Loaded when | How |
|---|---|---|---|
| HUD screens: talk, bag and smith, craft, skills, journal, players, map (`world_hud_*.gd`) | ~1,000 | the screen first opens | `WorldHud._part()` behind the old names (`h.map`, `h.gear`...) |
| The duel (`duel.gd` and with it `hud.gd`, `duel_*.gd`) | ~3,000 | the first fight | `Run.new_duel()`, `Run.is_duel()`; `Overworld.duel` is untyped |
| The classic look's figure (`placeholder_visual.gd`) | 540 | `?look=classic` only | `FighterVisual.new_placeholder()`, `is_placeholder()` |
| The cutscene player (`cutscene.gd`) | 690 | a story beat, a duel or the journal | `Run.cutscene()`, `Run.cutscene_waiting()` |
| The ink effects (`fx.gd`) | 630 | the first loot drop or duel | `loot_fx.gd` loads it by path |

**Keep it so:** in a script the land or the title loads, do not name `Duel`, `PlaceholderVisual` or the HUD screens'
scripts, and do not `preload` `cutscene.gd` or `fx.gd`; load them by path where used, as above.

Measured (`BUDGET_PRINT=1 node tools/check.js budget`, phone tier 844x390@2, malloc in use MB): title 59.6 -> 57.3,
land-village 58.6 -> 56.2, tower 55.5 -> 53.1, duel-solo 66.6 -> 63.2. The survey plays a new save, whose prologue loads
the cutscene player at once; a returning player's title also skips it. Desktop: title 57.1 -> 54.8.

**Per-region loading (draft PR 6, `lane/p1-regions`)** frees the land's ground, water and tree textures by region. The
phone tier never loads those, so it would save nothing there; it helps the desktop tier's video memory (tower 17.9 ->
14.9 MB when it was measured). Left parked.

## Tier-aware assets (10 Dec 2026, owner's card: "tier-aware assets and real phone test")

For the threads adding figures (face, hair, plate, outfits), Ballusbag's growth and War mode.

**Desktop-only assets go in `game/desk/`.** `tools/build.py` puts every file under it (and the imported forms its
`.import` files name) into the desktop add-on, with no list to edit. Load them only with `Run.desk("res://desk/...")`:
it returns null on the phone tier, when the add-on did not arrive, or when the file is missing, and the caller then
draws its phone version (the one in the core pack). Never `preload` a `res://desk/` path. As soon as `game/desk/` holds
an asset (anything but its README), `build.py` sets `DESK_ALL=1` in `index.html` and the page fetches the add-on on the
desktop tier in every look; until then only a non-cel look fetches it (its textures are drawn only there).

**Each heavy asset has a phone version.** A figure piece, outfit or building that is new and large: put the detailed one
in `game/desk/` and a lighter one (fewer triangles, no or smaller texture, merged pieces) in the core pack. The core pack
limit is 2.60 MB gzip and the add-on's 8.00 (`check.js` `BUDGET.download`).

**Phone levers in `quality.gd` (`LEVELS`):**

| Key | Desktop | Phone | What |
|---|---|---|---|
| `load_r` | 2 | 2 | land chunks built around the hero's (2: 5x5). 1 (3x3) was tried: village draws 230 -> 181 and about 1 MB, but town walls and trees vanish at the sides, and the fog does not hide it in the cel look |
| `clutter_m` | 0 (off) | 70 | the scatter (trees, rocks, bushes) of a chunk whose centre is further than this is not drawn; houses, walls and places stay. Phone draws: title 167 -> 155, village 230 -> 219, meadow 164 -> 148, marsh 168 -> 159 |
| `rig_visual.gd` NEAR/MOST | 6 / 18 | 4 / 12 | figures animated every frame / drawn at all. War mode (30 players) should keep the phone's 12 |

**Phone test.** `?perf=1` on the page shows the readout; its `tier` line names the tier, whether the add-on is mounted,
and the peak wasm heap and video memory since the page loaded. On a phone, compare the peaks with the phone tier's
ceilings (heap 96 MB; video at most 25 MB at any stop).

**Scripts that load at first use: three more** (from the merge thread's review): `duel.gd` and `world.gd` no longer name
`PlaceholderVisual` or `Duel` (`FighterVisual.is_placeholder`, `Run.new_duel`), and `jamsheed_fx.gd` loads `fx.gd` at
the first slam. `build.py --check` now compares the whole page and reads a missing pack as stale.

**Open items closed (11 Dec 2026).** The page and the game pick the tier by one test: `index.html` computes `PHONE`
(touch-first with touch points, or 4 GB of memory or less) and exposes it as `__ag.phone`; `run.gd` `_handheld()` reads
it. `check.js` pins `navigator.deviceMemory` to 8 in every client, so a scenario that names no quality plays the
desktop tier on any runner. The `addon` scenario (about 40 s) proves the add-on is fetched and its textures held on
Full in look a, and neither on Safe; it fails when the add-on file is missing.

## The halls' pack (23 Dec 2026)

The dungeon halls cost the start of the game nothing: they are a third pack, `halls_<hash>.wasm`, fetched on both tiers
the first time a hall is entered, and kept by the browser's cache.

- **What is in it**: `HALL_FILES` in `tools/build.py` (every `dungeon*.gd` but the entrances', `duel_laws.gd`, `hall.tscn`,
  `dungeons.json`, and anything under `game/halls/`). The core pack holds the entrances (`dungeon_gate.gd`; its meshes'
  script, `dungeon_gate_look.gd`, is read when the hero first comes within 65 m of one), `descent.gd`, and
  `data/hall_gates.json`, which `build.py` makes from `dungeons.json`: name, level, kit and entrance of each hall.
- **How it comes**: `Run.home_scene()` sends the hero to `descent.tscn` whenever a hall is due and the pack is not in. That
  scene asks the page (`__ag.halls(true)`), which fetches it and copies it into the engine's file system as `halls.pck`;
  `ProjectSettings.load_resource_pack` mounts it and the hall begins. From an entrance, a page reload in a hall and a test's
  `--hall=` it is the same way. If it does not come: a message, TRY AGAIN (E) and BACK TO THE LAND (ESC). The desktop build
  has everything in one pack and goes straight on.
- **Rules**: no core script may `preload` one of these files or name one before `Run.halls_here()` (`content_lint.py` looks for
  the preloads). A phone holds the pack's bytes (0.3 MB) outside the wasm heap while the page is open.
- **Checks**: `hall-pack` (the land fetches nothing; a refused fetch is told; try again; back) and `budget`: 0.36 MB gzip since the eighth hall and its modelled pieces (28 Dec, the owner's yes, `docs/DECISIONS.md`; 0.30 since seven halls, 23 Dec; before that 0.25, three
  times what three halls and all their scripts took (0.08)), about a second on a slow phone line.

**What the halls cost the land** (23 Dec 2026, phone tier, malloc in use, MB; the land stops repeat to 0.02 from run to run):

| | village | meadow | forest | marsh | quarry |
|---|---|---|---|---|---|
| dev (f4c2e38) | 68.4 | 69.0 | 67.0 | 67.5 | 67.8 |
| halls | 64.1 | 64.6 | 62.6 | 63.1 | 63.4 |
| dev with the text dropped too | 63.8 | 64.3 | 62.3 | 62.8 | 63.1 |

The 4.7 MB is `perf.gd` letting go of the text of compiled scripts (`_drop_source`, taken as it stands from the solid-ground
branch, fe62c12, so the two merge clean). Like for like the halls add 0.3 MB: 0.09 the entrances' script and their three
nodes, 0.08 the bosses and items in `foes.json`, `items.json`, `loot.json`, `rig.json` and `art.json`, 0.05 the lines in `run.gd`, 0.10 those in the HUD, the land
and `perf.gd`.

## The sea's pack (27 Dec 2026)

`sea_<hash>.wasm` (tools/build.py `SEA_DIR`) holds everything under `game/sea/`: the ninja cruiser, its griffins, the quay and
their scripts. Fetched on every tier the first time a hero comes near the Nowt Sea (`sea_gate.gd` `NEAR`), so it is in neither
tier's first download; the page's `__ag.sea` works as the halls' `__ag.halls`. The ship is freed again behind `FAR`. `budget`
reads its size ("streamed later", limit 0.65 MB gzip; 0.46 when made, 0.6 with the rival ship on 28 Dec, when the limit rose from 0.55; 0.80 since the king and the kraken, 0.79 read). Only `sea_gate.gd` and `quests_sea.json` are in the
east's pack, which reads 0.051 with the three later quests' text; its limit rose from 0.05 to 0.07 on 28 Dec 2026, the same number PR 187 sets.

## The Lantern House's pack (31 Dec 2026)

`lantern_<hash>.wasm` (`tools/build.py` `LANTERN_FILES`) holds the house: its page, room, cards, people, the rules of hold'em, the
wheel and The False Bell, the friend's wire and `data/waystone.json`. Fetched on every tier the first time the door is opened
(L in Ballusbag), so it is in neither tier's first download. The page's `__ag.lantern` works as the halls' `__ag.halls`.

- **What the core keeps**: `lantern_gate.gd`, the button, the wait at the door and what it says when nobody opens (Try again, Back to
  the village), and `lantern_book.gd`, the ledger, which `run.gd` reads as the save loads. Neither may preload a file of the house,
  nor may any other core script (`content_lint.py` looks). Ask `lantern_gate.gd` `here()`.
- **A hand cut off earlier** needs the rules of hold'em to be paid. Until they are here its row stays open: the stake left the
  purse when it was dealt, so it cannot be spent twice; only what comes back waits. In Ballusbag the door then has the page fetch the
  pack by itself and pays the hand once. A spin and a friend's seat need no rules and end as the save loads.
- **The desktop build** has everything in one pack and goes straight in.
- **Checks**: `lantern-pack` (nothing fetched in the village, two refused fetches, the house, a cut-off hand), `ledger-no-pack` in
  `tools/lantern/qa.js ledger`, `budget` ("streamed later"; 0.0407 MB read, limit 0.047, which is Claude's pick, Playtest 09, for the owner to confirm).
- The core pack went from 2.746 to 2.709 MB gzip as `budget` reads it.

## The east's pack (24 Dec 2026)

`east_<hash>.wasm` (tools/build.py `EAST_FILES`) holds the scripts that build the east land's far places: the Strid Woods,
Saltcote, Brimstone Rocks and Malhollow. It is not part of the first download. The page starts fetching it as it opens, on
every tier, and `overworld_terrain.gd` `east()` mounts it; a chunk that needs one of its builders (any east of
`Land.STRID_X - 8`) waits for it and is built the frame it arrives, so a hero who starts or lands there sees bare ground
for a moment at worst. If the fetch fails the page tries again every five seconds. Off the web the files are in the one
pack. `budget` reads its size ("fetched in the background", limit 0.07 MB gzip).

The core pack is full (2.60 MB). A new region's builder script goes in `EAST_FILES`, loaded only through
`overworld_terrain.gd`'s loaders, which return null until the pack is here; nothing in the core pack may `preload` a
file of it (the files in it may preload each other and the core). The test robots wait for it (`delf_bot.gd` `run`).
`overworld_toff.gd` stays in the core; since 28 Dec 2026 the map (`land_map.gd`) reads Toffley's shapes from `toff_plan.gd`.

30 Dec 2026: this pack's scripts also ship without the spaces beside their operators and brackets (`tools/build.py` `close_up`;
0.327 to 0.320 MB). Line numbers and strings stay as they are. `--stripcheck` compares the tokens of every line before and after,
so a pair like `& &"name"`, which would join into `&&`, is caught. An engine error's column no longer matches the source.
2 Jan 2027: the land pack's scripts too (about 6 KB less).

25 Dec 2026: the pack also holds one data file, `data/quests_road.json` (the walked-out, docs/story/ROAD_EAST.md; 8 KB
gzip, which the core had no room for). `Quests.road()` reads it once the pack is here and the first stair is done, so a
new game pays nothing for it in memory. The pack reads 0.042 of its 0.05 MB.

28 Dec 2026: and the three pages of the scroll, `world_hud_journal.gd` (moved out of the core pack, which paid for the
counting that had to go into it) and `world_hud_lands.gd` and `world_hud_tally.gd`, each compiled the first time it is looked at, with
`data/faces.json` and `data/scroll.json`. `world_hud.gd` `_scroll_here()` mounts the pack for them; until it is here J says the scroll is still
being unrolled.  Their pictures (`art/face_*.webp`, `art/land_*.webp`) are fetched one by one as a
page shows them and let go when the scroll closes. The people a calmed land sends to Ballusbag and their banners (`homecoming.gd`,
`data/homecoming.json`) are in the land's pack: desktop tier only, twelve more figures do not fit on a phone. So is the scroll's page FAMOUS (`world_hud_famous.gd`,
`data/famous.json`): on phones the scroll has three pages. Its 32 pictures are `art/famous_*.webp`, fetched as the page shows them; the limit on
those streamed pictures went from 2.0 to 2.4 MB for them.
Later that day, with the river quarters in, the east's pack was full again: `world_hud_tally.gd`, `faces.json` and `scroll.json` went back to the core pack, which
has had room since its limit became 2.75, and the desktop tier's own `overworld_high.gd` and `scroll_slips.gd` to the land's pack.

27 Dec 2026: Neil the Seal is in it too (`neil.gd`, `neil_figure.gd`, `data/neil.json` and the three icons of his armour),
loaded by `overworld.gd` once the pack is here. The pack reads 0.055 MB and its limit went from 0.05 to 0.07. His armour's
rows in `items.json`, `art.json` and `mod_wear.json` are core; the core pack reads 2.598 of 2.60 MB.
What he holds goes while he has nothing to do; his script stays, 0.2 MB on the phone tier (28 Dec, below).

28 Dec 2026, Neil the Seal's story: the pack reads 0.059 MB of 0.07 (`quests_neil.json` is in it). A lesson measured here:
**the engine never lets go of a script once it has loaded** (dropping the last reference, or compiling it from its text,
changes nothing), so `neil.gd` costs 0.2 MB from the first time he is looked for. To win it back, two scripts that most
walks never need now wait until they are needed: Jamsheed's (the roll is thrown first, `overworld.gd` `_jam_due`) and
`clan.gd` (the corner map and the hints ask for it only when there is a clan). Phone forest: 67.2 to 67.8 MB of 68, from
67.9 on dev; it wobbles by about 0.7 MB run to run.

28 Dec 2026: `elflamps.gd` (docs/ELFLAMPS.md) is in it too, though its trees stand all over the land; `overworld.gd` loads it
once the pack is here. The limit is 0.07 MB.

28 Dec 2026: `survey.gd` and `map_notes.gd` (docs/NANCE.md) are in it and the limit did not need to rise again (0.14 MB, 0.133 read), with `land_map_ink.gd`: the
roads, roofs and signs the full map draws over its picture, out of `land_map.gd`, which every phone holds for the corner map. `map_notes.gd`
is loaded only when a map is opened or a post is read; its sheet, `art/map_doodles.webp`, is streamed then and let go when the
map closes (4 MB of video on the desktop tier, 1 MB on the phone's, only while the map is up).

28 Dec 2026, the bosses' tricks (`boss_acts.gd`, `boss_acts.json`; `docs/BOSS_ACTS.md`): the pack read 0.072 MB with PRs 187 to 190
together and reads 0.082 with these; the limit is 0.14, the same number the two cities set. They load in a boss's duel only.

What the elflamps cost a phone: about 0.3 MB of malloc, nearly all of it the script. Letting go of it when no tree is near was tried
and gives nothing back (the engine keeps a compiled script), only the meshes' 0.1 MB of video. It was paid for by the map,
which preloaded `overworld_toff.gd` (42 KB of text) in every region for a few lists: they are in `toff_plan.gd` now, and
the forest reads 67.96 MB with the trees against 67.93 without. The Delf stop is by the Strid Woods, whose builder preloaded
Toffley's too: what the east's builders share (colours and shapes) is in `toff_kit.gd` since the same day, they preload that,
and `overworld_toff.gd` itself is loaded only where it builds (`TOFF_AT` in `overworld_terrain.gd`, the ground it builds on). The stop reads 72.94 with the two quests in, against 72.79 before any of it; its video is
20.7 against 20.6 (limit 20, already over).

28 Dec 2026: the seven east quest files (`quests_toff.json` to `quests_nab.json`) and the cities' (`quests_city.json`,
`overworld_tcity.gd`, `overworld_scity.gd`; `docs/CITIES.md`) are in this pack too, which freed 0.02 MB of the core pack. Its
limit is 0.14 MB and it reads 0.095. A script that names an east quest by id must first ask `Quests.road()` (robots: `road(true)`).

28 Dec 2026: `overworld_high.gd` moved from this pack to the land's (`build.py` `LAND_FILES`), beside its quests, since only the
desktop tier uses it. This pack was 0.6 KB over 0.25 MB with three more bosses' tricks in it and is about 8 KB under now.

28 Dec 2026, its second half ("Clocking Off"): with the Night Foreman's figure, Neil's help in a fight and three quests the
pack reads 0.066 MB of 0.07, the core pack 2.60 of 2.60, phone forest 67.8 of 68. The two new scripts load only when a
boss fight or the Foreman needs them. The next thing for the east's pack needs room made first.
28 Dec 2026: and one rules script, `arms_wear.gd` (generated armour; docs/ARMS.md, "Armour"), which `Run.wear()` loads.

## Figures share one mesh on every tier (16 Dec 2026)

`perf-soak` had failed since Build 28: peak video memory 47.5 to 49.3 MB against the 30 MB ceiling. The soak plays the
desktop tier (Full, 320x180), so this was a desktop cost, not a phone one. A census of the soak (`--soak-mesh`: the
`SOAKMESH` line at every phase, with skinned instances shown and hidden, their vertices, and how many carry shapes)
found textures flat at 8 MB and the rest in vertex buffers (31 to 43 MB), in two places:

- **Every desktop figure held its own joined mesh with the six build shapes.** A mesh with shapes costs each instance
  seven times the vertex data plus its own working copies, and seven foes in one outfit were seven such meshes. The
  phone tier already baked the build into the mesh and shared a dressed outfit ready-made (`mj_figure.gd` `_made`).
  Now every tier does (`_lean`); the desktop keeps its spring bones and ink hull and holds the last 18 outfits
  (the phone 3; since 2 Jan 2027 `MADE_SPARE_DESK`, "Foes dressed before they are met"). `--mjshapes` gives the old way, to compare.
- **Every outfit piece read stayed packed for the session**, its meshes and shapes in video memory whether or not
  anyone wore it. Now only the body stays read on any tier; a piece is read for the figure that wears it and let go
  when no figure is waiting (`_sweep`), as the phone tier did.

Nothing changes in how a figure looks: the build values are the same ones, applied to the vertices once instead of by
the renderer every frame. A figure whose stats change is dressed again when it is next built (the key of a ready-made
outfit includes the build), as before.

| `perf-soak`, desktop tier 320x180 | dev e72ec60 | shared mesh | and pieces let go |
|---|---|---|---|
| Peak video memory | 49.3 MB (FAIL, ceiling 30) | 36.3 MB | 25.1, 25.4 MB (two runs) |
| Buffers at the hearth, cycle 5 | 30.9 MB | 24.9 MB | 9.9 MB |
| Video at the screens / tower / duel phase | 49.0 / 29.1 / 30.9 MB | 35.1 / 27.7 / 28.9 MB | 24.7 / 13.5 / 15.5 MB |
| Malloc in use at the hearth | 82.2 MB | 81.9 MB | 77.7 MB |
| Dressing lines in the log (a figure joined from pieces) | 436 | | most are now "ready-made" |

The soak's video ceiling was lowered by the rule below (reading + 2 MB, rounded up to 0.5): **27.5 MB**. `budget` on the
same build: desktop stops 19.1 to 27.9 MB of video and 62.6 to 71.4 MB of malloc (ceilings 64 and 128); the phone tier
did not move (it was already lean) and its readings sit 0.5 to 2 MB under its limits.

**Still open: the page's own memory grows through the soak.** The renderer-process gate (20 MB a cycle) read 3.7,
6.2, 32.8 and 35.0 over four 5-cycle runs of this change and 18.6 on dev; a 10-cycle run settles it at 20.8 MB a cycle,
steady (433 to 656 MB), with the JS heap after a collection growing 5.7 MB a cycle (34 to 87 MB; dev: 8.5 over 5 cycles)
while malloc, video, nodes and resources stay flat. So it is on the page's JavaScript side, it is on dev too, and
`perf-soak` passes or fails on it by where cycle 2 happens to read. Not found yet (candidates: sound playback copies,
fetched file bodies). It does not exist in the desktop build, which has no browser.

**No pack figure first.** A figure that is going to be dressed hides its KayKit body until the outfit is on (`_veil`),
so it arrives dressed instead of changing shape in front of the player: every figure on desktop, the fighters of a duel
on the phone tier (a phone crowd can wait seconds for its turn). If the outfit is not on within 6 seconds the KayKit
body shows again. `--mjnoveil`: as before.

**The 415 ms frame "on a first hurt"** (docs/MODULAR_FIGURES.md, 12 Dec) was the dressing, not the hurt: in a duel
started cold the long frame falls where `_worn` (the join, about 60 ms here), `_ready_bytes` (63 ms) and
`_anims_ready` (75 ms, once a session) land together, and the hurt's own effects were already warmed (`Fx.warm`). The
joins are now one per outfit instead of one per figure.

**The join is spread over frames (17 Dec 2026).** `_merge` waits for the next frame after each mesh gathered and each
surface built once it has used `JOIN_MS` (6 ms) of a frame, and the pump starts nothing else while a join is in flight
(`_joining`; `busy()` counts it). The figure is hidden until it is done. Measured here (software rendering, so the
figures are several times a desktop's): the longest part of a join 62 and 54 ms in one frame before, 14 and 11 ms over
7 and 8 frames after. `--mjjoinwhole`: one frame, as before. What is left in one piece: reading the body's glTF
(`_ready_bytes`, about 60 ms) and the clip library (`_anims_ready`, about 73 ms), each once a session, at the title in
ordinary play.

**The rule for a limit, restated for every tier (16 Dec 2026).** A limit is a reading plus a margin, never a round
number someone liked: malloc in use, the highest of two runs + 4 MB, rounded up to a whole MB; video, + 2 MB, rounded up
to 0.5; draw calls, x 1.25, rounded up to 10; the Old Ruins and the Ashlands get 5 MB and 3 MB. A lane that makes a
saving lowers the limit in the same PR. A lane that needs more says what it adds and what it measured, and the limit
moves by that amount plus the margin on the owner's yes (a card), recorded in docs/DECISIONS.md. The phone tier's limits
were last set at reading + about 2 MB (11 Dec), tighter than this rule, which is why every lane since has hit them.
**Re-set by the rule on 17 Dec 2026 (owner's yes)**, from two runs of this branch; a limit the rule would have lowered
was left as it was. Phone tier (Safe, 844x390 at ratio 2), [malloc in use MB, video MB, draw calls]:

| Stop | highest of two runs | limit before | limit now |
|---|---|---|---|
| title | 65.3, 22.4, 184 | 66, 24, 190 | 70, 24.5, 230; **77, 26, 230 from 19 Dec**, **77, 27, 230 from 20 Dec** (owner's card: 75.4, 24.9 read after PRs 99-104) |
| land-village | 64.5, 21.1, 234 | 65, 23, 240 | 69, 23.5, 300 |
| land-meadow | 65.9, 22.2, 158 | 66, 24, 190 | 70, 24.5, 200 |
| land-forest | 62.7, 17.1, 144 | 64, 20, 145 | 67, 20, 180 |
| land-marsh | 63.2, 18, 173 | 64, 20, 190 | 68, 20, 220 |
| land-quarry | 63.3, 17.7, 175 | 65, 20, 230 | 68, 20, 230; **71, 20, 230 from 23 Dec** (owner, 70.5 read with the Strid Woods beside it) |
| land-ruins | 70.3, 22.3, 119 | 72, 25.5, 120 | 76, 25.5, 150; **76, 25.5, 165 from 20 Dec** (owner, 162 draws read) |
| land-ashlands | 68.8, 19.9, 107 | 70, 25, 110 | 74, 25, 140; **74, 25, 155 from 20 Dec** (owner, 151 read) |
| duel-solo | 71.2, 23, 211 | 73, 25, 320 | 76, 25, 320; **78, 25, 320 from 20 Dec** (owner, 77.2 read) |
| tower | 59.7, 15, 161 | 61, 15.5, 170 | 64, 17, 210; **66, 17, 210 from 20 Dec** (owner, 64.3 read); **67, 17, 210 from 23 Dec** (owner, 66.6 read) |
| duel-pack | 66.5, 18.7, 196 | 67, 19.5, 220 | 71, 21, 250; **73, 21, 250 from 20 Dec** (owner, 71.1 read) |

The wasm memory size limit stays at 116 MB (115 read).

## Budgets that fail the build (`check.js budget`, lane D1, 3 Dec 2026)

`node tools/check.js budget` (about 3 minutes; part of the full run) fails when the download or the memory at fixed
stops goes over a limit. The limits live in one table, `BUDGET` in `tools/check.js`. MB is 1,048,576 bytes.

**Download** (no browser; `BUDGET_ONLY=download node tools/check.js budget` runs just this, in a second). Every file
the page fetches is read from the repo and compressed with gzip level 6 each, which is what the Pages host serves. The
pack is the one `index.html` names, so build first.

| What | Now (Build 22 candidate) | Limit | Margin |
|---|---|---|---|
| the pack `game_<hash>.wasm` | 4.64 MB | 4.85 MB | 0.21 MB, as before: room for scripts and small textures, not for another set of models |
| the engine `e452-part0-2.wasm` | 8.94 MB | 9.00 MB | none meant: it only changes with an engine upgrade |
| every file | 13.68 MB | 13.95 MB | the two above plus 0.10 MB of page, loader, splash and worklets |

**Memory and draw calls.** The survey bot (`--soak=survey`, the tool behind `docs/audit/PERF.md` section 3) stops at the
title, in Hearthvale, in each of the six land biomes, 6 game seconds into a wild duel in the Meadows, in the tower at
tier 2 and 6 s into a pack duel there. Two runs: **817x645 at Full**, and **844x390 at device pixel ratio 2 at Safe**
(a phone-shaped page; Safe caps the ratio at 1.5, so the canvas is 1266x585). At every stop three figures are read:
the bytes malloc has in use inside the wasm memory (`mused`, read as `perf-soak` reads it), Godot's video memory
(textures plus buffers), and draw calls (mean of 8 frames). Limits as [malloc in use MB, video MB, draw calls]:

| Stop | Full 817x645: now | limit | Safe 844x390@2: now | limit |
|---|---|---|---|---|
| title | 56.2, 21.8, 149 | 61, 24, 190 | 55.5, 15.3, 124 | 60, 17.5, 160 |
| land-village | 62.2, 25.1, 187 | 67, 27.5, 240 | 60.7, 18.8, 187 | 65, 21, 240 |
| land-meadow | 62.7, 25.1, 132 | 67, 27.5, 170 | 61.2, 19.0, 150 | 66, 21, 190 |
| land-forest | 61.1, 23.5, 115 | 66, 25.5, 150 | 59.7, 17.6, 94 | 64, 20, 120 |
| land-marsh | 61.3, 23.7, 155 | 66, 26, 200 | 59.8, 17.8, 132 | 64, 20, 170 |
| land-quarry | 61.7, 24.0, 168 | 66, 26, 210 | 60.3, 17.6, 181 | 65, 20, 230 |
| land-ruins | 67.4, 27.1, 104 | 73, 30.5, 130 | 64.1, 22.2, 89 | 70, 25.5, 120 |
| land-ashlands | 67.2, 26.2, 88 | 73, 29.5, 110 | 65.0, 21.7, 84 | 70, 25, 110 |
| duel-solo | 69.1, 27.6, 283 | 74, 30, 360 | 66.8, 23.0, 249 | 71, 25, 320 |
| tower | 53.1, 18.6, 170 | 58, 21, 220 | 50.5, 12.2, 105 | 55, 14.5, 140 |
| duel-pack | 58.4, 23.0, 215 | 63, 25, 270 | 57.6, 17.2, 169 | 62, 19.5, 220 |

**Malloc in use, "now" and limit, are lane M1's (4 Dec 2026; "Leaner scripts" at the end of this file)**: the
highest of two runs on that lane, about 5.9 MB under what the same stops read before it, and each limit is the rule
below applied to that reading (7 MB lower at most stops). Video and draw calls did not move and their columns are as
they were. The next two paragraphs describe how the figures before that were read.

"Now" was the Build 22 candidate (Cinderlight and the rigged characters as the default; see "Build 22" below): the
highest of three runs of this scenario on that build, 3 Dec 2026. Lane K1 then took 1.5 MB of malloc off every stop
(a script that was held twice; "Build 22" below): the malloc figures in this table were read before that and are
about 1.5 MB above what the build reads now (title: 62.0 at Full, 61.4 at Safe). The limits were left as they are.
The paragraph that follows describes how the Build 21 figures were read, and is kept for the spreads it records.

"Now", since the move to Godot 4.5.2 (see "Godot 4.5.2" below): malloc in use is the highest of three runs of this
scenario on 4.5.2. Video is the 4.5.2 reading where it rose above the 4.4.1 one (the tower at both sizes, the Full
pack duel, the Full title by 0.1) and otherwise the 4.4.1 figure the limit was set from; draw calls are the 4.4.1
figures. The 4.4.1 figures were the highest of four readings: the `PERF.md` median (two runs on 81eceaa) and three
runs of this scenario on a4b3ac9. They agree within 1.1 MB of malloc in use and 0.9 MB of video, except in the Safe
pack duel (1.7 MB of video) and at the Old Ruins and the Ashlands, which spread by up to 2.2 MB of malloc and 2.4 MB
of video (the Ruins' extra render targets, `PERF.md` section 3, are there in some readings and not in others). Draw
calls agree within 25 except in the duels, where the reading depends on the moment of the fight (Safe duel-solo: 413
to 498). On 4.5.2 the three runs agree within 0.1 MB of malloc outside the Ruins, the Ashlands and the duels (up to
2.7 MB there).

**The rule for a limit**: malloc in use, now + 4 MB, rounded up to a whole MB (about 6%); video, now + 2 MB, rounded up
to 0.5 (about 10% at Full, 13% at Safe); draw calls, now x 1.25, rounded up to 10. The Old Ruins and the Ashlands get
5 MB and 3 MB instead, for the spread above. Elsewhere the margins are several times the run-to-run spread, so a
failure is a real change: 4 MB of malloc is about what a wild duel adds to the land it sits in, and 2 MB of video is
one 817x645 render target, or a 512 px texture with mipmaps and a half.

Also checked: **the wasm memory size never passes 96 MB** in either run. It is 95.8 MB today (one 16 MB step above
the 80 MB of a plain title), with 76.4 MB in use at the highest stop of the Build 22 candidate (one run of an
earlier pack read 79.8; 74.5 on Build 21, 67 MB on Godot 4.4.1), so the next step, to 112 MB, fails the build, and it
is nearer than it was: 16 to 19 MB of the memory is free at the worst stop where 21 MB was on Build 21.
The engine never gives a step back, which is why this one has no margin.

A stop can be lost when a foe catches the bot there (in `PERF.md` the Ashlands were lost at one size). Up to two
stops may be missing, never the title, Hearthvale or the tower; a missing stop is listed, not failed.

**Changing a limit.** Lower it when a lane has made a saving: run `BUDGET_PRINT=1 node tools/check.js budget`, which
prints each run's readings in the shape of the table in `check.js`, apply the rule above to the new readings, and
update this table in the same commit. Raise it only as a decision: a lane that needs more (new character models, a
texture set) says in its report what it adds and what it measured, and the limit moves with the orchestrator's
agreement, by the measured amount plus the same margin. Never raise a limit to make a failing run pass. The 128 MB
heap ceiling and the per-cycle growth limits of `perf-soak` are separate and unchanged.

### Godot 4.5.2 (lane F1, 3 Dec 2026): which limits moved and why

The engine went from stock 4.4.1 to stock 4.5.2 with no change to the game (the pins of the next section are
identical). Three runs of `BUDGET_PRINT=1 node tools/check.js budget` on 4.5.2, against the 4.4.1 figures above:

- **Engine download: limit 9.15 -> 9.00 MB** (lowered). `part0-2.wasm` is 38.05 MB raw where it was 43.70, and 8.94 MB
  in gzip where it was 9.07: the newer binary is smaller but compresses less. **Every file: 12.65 -> 12.50 MB**
  (12.22 MB now, 12.36 before), still the pack limit plus the engine limit plus 0.10 MB. The pack limit stays (the
  pack is the same size; only the version in its header changed).
- **malloc in use: every limit raised, by 2 MB (the tower) to 8 MB.** 4.5.2 holds more inside the wasm memory at every stop: +1.7 MB
  in the tower, +3.8 at the title, +5.1 to +5.3 on the land, +5.9 to +7.5 at the Ruins, the Ashlands and the wild
  duel, +3.4 to +5.0 in the pack duel. With the old limits 8 of the 11 stops failed at each size, by up to 3.5 MB.
  `docs/audit/ENGINE_UPGRADE.md` measured the same (+4-8 MB) and found about 2 MB of it in an empty project. The
  new limits are the new readings under the unchanged rule. This is the engine's cost, accepted with the platform
  decision of 3 Dec 2026 (`docs/DECISIONS.md`); it is not room for the game to grow into.
- **Video: three limits raised**, where the reading rose: the tower 17 -> 18 MB at Full (14.8 -> 15.7, the same in all
  three runs) and 11.5 -> 12 at Safe (9.4 -> 10.0), and the Full pack duel 21 -> 22.5 (one run read 20.5; the other
  two 18.9, as before). The other video limits stay: their readings are within 0.2 MB of 4.4.1 or below it.
- **Draw calls: unchanged.** The readings are the same within the run-to-run spread.
- **Memory size: still 96 MB**, and still 95.8 MB in all six runs, but with less to spare (above).

### Build 22 (lane J1, 3 Dec 2026): which limits moved and why

Cinderlight (`docs/ART_BIBLE.md`) and the rigged characters (`docs/CHAR_PROOF.md`) became the default look, so the
survey now measures a different game. Every limit was set again by the unchanged rule from the highest of three runs
of `BUDGET_PRINT=1 node tools/check.js budget` on the candidate; the tables above hold the readings and the limits.
Against the Build 21 readings (the tables as they stood before this section):

- **Draw calls: every limit lowered, to between 31% and 79% of what it was.** A rig is at most eight draws where a
  code-built figure was about forty. Readings: title 342 to 149 at Full and 216 to 124 at Safe, Hearthvale 424 to
  187 and 339 to 187, the wild duel 560 to 283 and 498 to 249, the tower 576 to 170 and 289 to 105, the pack duel 325
  to 215 and 292 to 169. The three stops Cinderlight took over their draw limits while the figures were code-built
  (`docs/ART_BIBLE.md` section 11: the title, and both duels at Full) are now at 35 to 52% of those old limits.
- **Video memory: every limit raised, by 1 to 4 MB at Full and by 2 to 3 MB at Safe.** Readings rose by 1.9 to
  3.7 MB at Full (the Old Ruins and the Ashlands, which spread, 0.8 to 1.3) and by 1.8 to 3.3 MB at Safe. Most of
  it is the five KayKit bodies' vertex buffers (about 0.45 MB a body: every land stop holds all five, the tower
  two or three) and each skinned figure's own copy of its vertices; 0.2 to 0.9 MB is the look itself (ash, the
  column, sky and edge shaders); the atlas is 0.25 MB and the grain 0.33 MB (Full only). The same build with the
  code-built figures (`AG_RIG=0`, one run) reads 1.6 to 2.9 MB lower at Safe at the stops that do not spread, and
  2.0 to 3.3 MB lower at Full: inside the gates the owner accepted with the proof (`docs/FIDELITY.md` 1.6: +3 MB
  Safe, +8 MB Full), by 0.1 MB at the Safe meadow.
- **malloc in use: every limit raised, by 1 to 5 MB** (Safe: +1 to +3; Full: +2 to +3, the tower and the pack duel
  +5). Readings rose by 1.1 to 3.3 MB at Safe and by 1.9 to 4.8 MB at Full. With the code-built figures the same
  build reads within 0.7 MB of these at the stops that do not spread (the rigs themselves cost malloc almost
  nothing; a pack duel about 2 MB). What the rise was made of, as first written here ("the look's tables, shaders and
  particles, the scripts and data added since Build 21, and at Full the plain body face"), was wrong in its largest
  part: see the correction below. Two savings were made so the Full duels and tower need no more than the rule gives:
  draw calls (above), and the duel HUD's plain face is drawn at four sizes, three of which the land HUD has already
  made (`Hud._body_size`): with seven sizes the Full tower read 61.8 to 63.7 MB and 19.1 to 20.1 MB of video, with
  four 60.3 and 18.6. Without that the limit of the Full tower would have been 68.
- **Correction (lane K1, 3 Dec 2026): 1.5 MB of that malloc was one script held twice, and is gone.** A review found
  the candidate in the fallback look (`AG_LOOK=classic`: the same figures, objects, resources and video memory as
  Build 21) holding 1.93 MB (2,019,072 bytes) more malloc than Build 21 at every stop: at the Full title 65,868,064 bytes against
  63,848,992, in Hearthvale 71,353,528 against 69,334,968, the same to within 1 KB on a second run of each. It is not
  the size of the pack (Build 21 with 1,630,196 bytes of padding added to its pack, which makes it the candidate's size, reads 63,850,504) and not the rig's files
  (the candidate packed without `assets/rig/`, `rig.json` and the rig scripts reads 65,861,288). It was one line:
  `fighter_visual.gd`, a script with a class name that every figure extends, had gained a `preload` of `look.gd`.
  With that line the engine counts one object more (2,816 against 2,815 at the classic title) and holds 1.48 MB more,
  which fits a second compiled copy of `look.gd` (1,000 lines and the palette tables), though the copy was not shown
  directly; the same preload in other scripts with a class name (`land.gd`, tried) costs nothing, so it is not a
  rule about class names. `FighterVisual.proof()` now asks for the script with `load()` once, and `rig_visual.gd`,
  which no class names, has the preload. After: classic title 64,296,264 (-1.50 MB), Hearthvale 69,781,728; the
  default look at Full, title 65,050,008 against 66,610,344 (-1.49 MB), Hearthvale 71,386,608 against 72,945,064; so
  every stop of every look is about 1.5 MB lower than the tables above say. What is left of the classic look's rise
  over Build 21 is 0.43 MB: 0.27 MB goes when Build 21's `hud.gd` is put back (the duel HUD's desktop layout and
  plain face are code and constants that load in every look), 0.02 MB with its `duel.gd`, and the remaining 0.14 MB
  is spread over the other scripts that changed and was not traced further. The limits were not lowered here
  (a lowering wants three runs and the rule; the readings of one full run after the fix are in the lane's report).
- **Without a limit raise, eight Full stops and eight Safe stops fail on video, and the Full tower (60.3 against
  60) and Full pack duel (67.5 against 67) on malloc as well.** No reading at Safe passed its old malloc limit. The
  raises are the rule applied to what the new default measures, not room to grow into, and they need the
  orchestrator's agreement like any raise.
- **The pack: limit 3.40 -> 4.85 MB** (4.64 MB now, 3.18 on Build 21): +1.46 MB of gzip, which is the five bodies,
  the clips, Ashgrave's 73 gear meshes, the detail grain and `rig.json` (`docs/CHAR_PROOF.md` 6.4 measured +1.55 with
  `gear.glb`, which is gone). **Every file: 12.50 -> 13.95 MB** (13.68 now). The engine limit stays.
- **Memory size: still 96 MB**, and still 95.8 MB in every run.
- The Safe pack duel takes its "now" from an earlier pack of the same day (64.8 and 17.2; the three final runs read
  63.3 and 15.7): that stop spreads by 1.5 MB with the moment of the fight.

Not covered by this scenario: the Chromium process sizes and the WebGL allocations Godot does not count (shadow maps;
`tools/audit/perf_survey.js` reads those), 1920x1080, and any phone. The figures are software-WebGL readings on a
desktop browser told to be phone-shaped.

## Behaviour pins for the Stage 4 refactors (`check.js pin`, lane D1, 3 Dec 2026)

Stage 4 must not change behaviour. Three scenarios (`node tools/check.js pin`, about one minute for all three) make
the game write a description of itself and compare it with a file in `tools/pins/`. The writer is
`game/scripts/pin_bot.gd`, loaded only when a `--pin=` argument is given.

Each file has two parts. `look` must match letter for letter. `cost` may fall and must not rise.

| Scenario | File | `look`: what must stay the same | `cost`: what may only fall |
|---|---|---|---|
| `pin-content` (11 s) | `content.json` | Every data constant of the content scripts (items, crafting, land, tower themes, story, combat tuning, quests, the new save, NPC looks, character styles); and, read through the game's own functions: each item's info, description, look on the hero and upgrade prices, the smith's stock with buy and sell prices, recipes by skill, the xp table, the 26 quests merged as the game runs them and their order, and **every enemy the game can build**: `EnemyDef.make_for` for floors 1-6 at loops 0-2 (and the usurper variant), `make_encounter` for guardian, elite and lesser on tiers 1-5 at loops 0-1, `make_wild` for the 9 land foes, each with its stats, look and every attack of every combo | nothing |
| `pin-figures` (13 s) | `figures.json` | Since Build 22 this runs in the fallback look (`?look=classic`), whose figures these are; the file is the one Build 21 had. The character builder, for 51 figures (an unconfigured one, the hero in the starting kit and with each other item, the 9 wild foes, the 15 tower foes, the 7 villagers): nodes by class, every mesh and every material in use with the number of surfaces using it, 28 poses (each action of `play()` half way and at rest, and three walk phases) as a hash of every part's place to 0.01 with the blade tip in clear, what `flash` and `set_tell` do to the glow, and that they do not touch a second figure built the same way | material objects, mesh objects and nodes, summed over the figures |
| `pin-scenes` (33 s) | `scene-g3-hearthvale.json`, `scene-g3-greywood.json`, `scene-tower-hall.json` | Re-made for Build 22 (Cinderlight, rigs). Three fixed views at Full (the golden shots of those names: a fixed place and time of day): nodes by class, every drawn surface by mesh and by material, lights, MultiMesh instance count | material objects, mesh objects, nodes; draw calls, objects drawn and primitives of the frame (these three may read 5% higher without failing) |
| `pin-hud` (90 s, lane N2) | `hud.json`, `hud-classic.json` | The land's and the tower's HUD (`world_hud.gd`) on a stand-in world (`HudWorld` in `pin_bot.gd`: fixed figures, camera, save, players and relay), in the default look and in `?look=classic`: 33 screens and states (title, explore on the land and in the tower, talk, bag, smith, crafting, trader, skills, perks, journal, players, both maps) at 1280x720 and 960x540, with and without thumb controls, each as an MD5 of its pixels; what a tap does at every point of a 40 px grid on 19 of them (screen, tab, page, note, stick, save changes, calls into the world); every key on 8 screens; the thumb stick and look drag; what the robots read off it; and that a change made while a menu is open shows on the next frames exactly as a fresh drawing does (`live`) | nothing |

A material is written as its class and every stored property that differs from a new material of that class (for a
shader material: a hash of the shader code and its uniform values). So two materials that draw alike have the same
text however many objects they are, and the shared-material lane (Stage 4 item 2) should end with `look` unchanged
and `material_objects` lower: 469 over the 51 figures and 111 in Hearthvale today. A mesh is written the same way
(a primitive's properties, or an array mesh's vertex and index counts and bounds). Whole numbers and fractions are
kept apart in the text (3 against 3.0), so tables that come back from a JSON file as fractions show up.

**How to use them in a lane.** Before touching a system, run its pin and see it pass. After the change:

- `look` identical: the pin proves the refactor changed nothing it describes. Say so in the lane report.
- `cost` fell: run `PIN_UPDATE=1 node tools/check.js pin-figures` (or `pin`), commit the file, and report the old and
  new numbers.
- `look` differs: the game changed. The scenario prints the first eight differences and leaves the new text in the
  system temp folder (`ashgrave-pins/NAME.json`) to diff. Either fix the refactor, or, if the change is meant (a new
  item, a retuned foe), update the file with `PIN_UPDATE=1` in the commit that makes the change and name it in the
  report. A pin file must never change in a commit that claims to change no behaviour.
- A content table that moves out of a script's constants (Stage 4 item 3) would drop out of the `tables` part of
  `content.json`. Name it in `MOVED` in `pin_bot.gd` (script and constant name) and it is read with
  `script.get(NAME)` instead, from wherever the script now keeps it, under the same key: the file must not change.
  A script that is gone altogether (the four `quest_data_*.gd`, lane E1) is named in `GONE` with the data file and
  key each of its pinned constants is now read from. Lane E1 moved the items, crafting, skills, foes and quests to
  `game/data/*.json` this way (`docs/CONTENT_DATA.md`) with `content.json` unchanged.

`pin-hud` is the one pin that reads pixels: the HUD is drawn in a SubViewport of its own (2D only, no lighting) and
read back, so it depends on the renderer `check.js` runs (headless Chromium's software GL). Two runs on one machine
agree to the byte; on a machine whose GL draws text or curves differently every hash would move at once, which is
a different machine, not a changed HUD (the tap, key and helper parts do not depend on it).

What the pins do not cover: pixels (colours as lit, shadows, the terrain and water shaders' output; the Golden Shots
of `tools/shots.js` are for the eye), geometry beyond vertex counts and bounds, motion between the pinned poses, the
duel logic and the HUD in a running game (the bot scenarios cover those; `pin-hud` pins the HUD on its stand-in world), the tower's wall layout (`tower-walls`), and the rigged figures
one by one (`rig` checks their contract; only those that stand in the three views are in a pin). Scenes other than the
three views are covered only through the figures and the content.

**Build 22 (lane J1, 3 Dec 2026): what happened to the pins.** `content.json` and `figures.json` are untouched: the
content did not change, and the code-built figures of the fallback look are exactly Build 21's. The three scene files
were re-made with `PIN_UPDATE=1 node tools/check.js pin` once the default look was final, because the default game is
now Cinderlight with rigs; a second run against the new files passes. Their costs, old to new:

| View | draw calls | material objects | mesh objects | nodes | primitives |
|---|---|---|---|---|---|
| Hearthvale | 760 to 196 | 111 to 46 | 196 to 121 | 948 to 624 | 199,250 to 122,883 |
| Greywood | 250 to 144 | 84 to 37 | 162 to 91 | 861 to 623 | 76,686 to 62,787 |
| The tower hall | 426 to 127 | 54 to 27 | 110 to 62 | 305 to 164 | 147,016 to 111,102 |

## The material library (`game/scripts/mats.gd`, lane L1, 4 Dec 2026)

Stage 4 item 2. Before it, five factories made materials with their own caches or none (`docs/audit/CODE.md`
finding 8): `Kit.mat`, `TexKit.flat_mat` and its shader materials, `Look`'s, `World._glow_mat` and the tower's (new
for every torch and every tier), and `PlaceholderVisual._metal` (new for every call, shared with no other figure).
Shader sources were strings in four scripts. Now `mats.gd` makes every
material and every shader, and holds every shader's source; no other script calls `.new()` on one
(`anim_pack_visual.gd`, which nothing loaded, did; lane M1 deleted it).

**Two kinds of material.**

- *Shared*: `Mats.std(props)` for a `StandardMaterial3D`, `Mats.shaded(shader, params)` for a `ShaderMaterial`. One
  object for each set of parameters, kept in the library and handed to everyone who asks for the same again, whichever
  script asks. A caller that already had its own keys keeps them (`Kit.mat("wood", ...)` is still "the first colour
  asked for under `wood`"); the material is then filed under the key and under its properties, so two keys with the
  same properties are one object. A material that takes more than a property list to make is filed with `has` /
  `put` / `peek`. **A shared material must never be changed after it is made**: everything that draws with it would
  change. Two are changed on purpose, for everything at once: `look|rim` (the pyre's direction; only with
  `--look-rim`) and `look|hoar` (where the lantern is; only in the look `c`).
- *Own*: `Mats.fresh(props)`, `Mats.fresh_shaded(shader, params)`, `Mats.copy(material)`. A new object each call, not
  kept by the library, for whatever one figure or one scene changes while it lives. Every such site was found before
  the change (a search for every write to a material property or shader uniform outside the line that makes it):

  | Owner | Material | What changes it |
  |---|---|---|
  | `placeholder_visual.gd` | `_armour` (body, forearms, shins, knees, fists, boots) | `flash`: emission, a 0.18 s tween |
  | `placeholder_visual.gd` | `_blade_mat` | `set_tell` and the swing glow: emission, tweened |
  | `rig_visual.gd` | `_body_mat`, a copy of the shared Cinderlight material | `flash` (the `flash` uniform); the grain with the quality level |
  | `rig_visual.gd` | `_weapon_mat`, a copy | `set_tell` (the `tell` uniform); the grain |
  | `rig_visual.gd` | `_cloak_mat`, `_focus_mat`, copies | the grain with the quality level only (see "Not done") |
  | `look.gd` | the land's sky | every frame (`env`) |
  | `look.gd` | the frame's veil | `reach`, as a duel closes the frame in (`tick`) |
  | `overworld_kit.gd` | every kit material in the looks `b` and `c` | the ink line and the frost pass are added after it is made |

  Instance uniforms were not an option for the rigs: `rig_visual.gd` records that the web renderer's buffer for
  them ran out, and a changed shader would change every scene pin.

**Keys** start with their owner: `kit|` (the land's kit), `tex|` (the texture kit), `look|`, `fig|` (the code-built
figures' metal), and `std|` / `sh|` for materials known by their properties alone (the tower, the arena, gates, rain,
sparks, trails, glowing parts). A key made from properties is 16 hex digits of an MD5, not the text: a key is kept
as text at four bytes a character.

**Unloading (for Stage 4 item 1, assets per biome).** Nothing is dropped unless asked, so a material made once is
there for the rest of the session, as the kit's and the texture kit's already were. The hook:

- `Mats.sweep(prefix = "")` forgets every shared material that nothing outside the library uses now, then every shader
  that no material left uses. Call it once a biome's or a scene's nodes are freed (after the frame ends, when
  `queue_free` has run): what the next place still draws with stays, the rest goes and is made again when asked for.
  A second pass is held by its first pass, so a pair goes over two calls.
- `Mats.release(prefix = "")` forgets them whether they are in use or not (users keep theirs alive until they go).
  `TexKit.clear()` and `RigVisual.release()` call these for their own.
- `Mats.count(prefix)` and `Mats.stats()` (keys, shared objects, shaders, objects made, requests served from the
  library) are for reports; `perf-soak`'s `kit=` figure reads `count("kit|")`.

`pin-figures` proves the hook: it sweeps, counts the library's keys, builds and frees the 51 figures (269 keys
then), waits a frame, sweeps again and pins the difference in keys (`shared_materials_figures_leave_after_sweep`):
0, with 153 swept.

**What it measures.** `look` is identical in all three pins (and `content.json` is untouched), so every material that
was drawn is drawn with the same properties, shader text and uniform values. The costs, before to after:

| Pin | `material_objects` | draw calls |
|---|---|---|
| `figures.json` (51 code-built figures, the fallback look), summed figure by figure | 469 to 462 | not measured |
| the same, counted once over all the figures (`material_objects_all_figures`, new) | 469 to 291 | |
| `scene-g3-hearthvale.json` | 46 to 43 | 196 to 196 |
| `scene-g3-greywood.json` | 37 to 36 | 144 to 144 |
| `scene-tower-hall.json` | 27 to 21 | 127 to 127 |

Of the 291, 102 are the 51 figures' own armour and blade. What is left to share in Hearthvale
(`node tools/check.js --probe "--golden=g3-hearthvale --pin=scene --pin-dups"` prints materials that draw alike and
are separate objects): three pairs of rig materials with the same values. By the code these are the body and the
weapon material of three armed figures (a figure whose weapon has no fire of its own gives both the same values),
which cannot be one object while `flash` lights the one and `set_tell` the other. Draw calls did not move in any
pin: fewer objects is less to keep, not fewer draws.

At the budget stops (one run of `BUDGET_PRINT=1 node tools/check.js budget` on the lane's base, 397aed2, and one on
the lane, taken from the lane's full `check.js` run; `materials` is new in that table: the separate material objects the tree draws with at the stop, second
passes, sky and veil included, read by `soak_bot.gd`):

| Stop (Full 817x645) | material objects | malloc in use MB | video MB | draw calls |
|---|---|---|---|---|
| title | 67 to 54 | 62.04 to 62.11 (+0.07) | 21.83 to 21.83 | 149 to 149 |
| land-village | 88 to 69 | 68.08 to 68.12 (+0.04) | 25.13 to 25.13 | 187 to 187 |
| land-meadow | 98 to 77 | 68.62 to 68.65 (+0.03) | 25.09 to 25.09 | 132 to 132 |
| land-forest | 58 to 50 | 66.95 to 67.07 (+0.11) | 23.51 to 23.51 | 114 to 115 |
| land-marsh | 56 to 47 | 67.09 to 67.20 (+0.11) | 23.70 to 23.70 | 150 to 152 |
| land-quarry | 62 to 53 | 67.54 to 67.64 (+0.11) | 24.03 to 24.03 | 167 to 168 |
| land-ruins | 62 to 51 | 72.09 to 71.48 (-0.62) | 26.81 to 25.73 | 103 to 104 |
| land-ashlands | 42 to 38 | 71.89 to 72.57 (+0.68) | 25.98 to 26.23 | 88 to 90 |
| duel-solo | 82 to 68 | 73.85 to 74.48 (+0.63) | 27.36 to 27.63 | 283 to 286 |
| tower | 44 to 32 | 58.84 to 58.98 (+0.14) | 18.62 to 18.62 | 170 to 170 |
| duel-pack | 46 to 34 | 65.98 to 64.28 (-1.71) | 22.98 to 21.65 | 216 to 204 |

| Stop (Safe 844x390@2) | material objects | malloc in use MB | video MB | draw calls |
|---|---|---|---|---|
| title | 67 to 52 | 61.38 to 61.45 (+0.07) | 15.33 to 15.33 | 124 to 124 |
| land-village | 88 to 67 | 66.64 to 66.68 (+0.04) | 18.76 to 18.76 | 185 to 187 |
| land-meadow | 95 to 72 | 67.15 to 67.18 (+0.03) | 18.95 to 18.95 | 148 to 146 |
| land-forest | 55 to 45 | 65.49 to 65.61 (+0.12) | 17.59 to 17.59 | 93 to 94 |
| land-marsh | 53 to 42 | 65.64 to 65.75 (+0.11) | 17.79 to 17.79 | 131 to 132 |
| land-quarry | 62 to 51 | 66.09 to 66.20 (+0.11) | 17.62 to 17.62 | 180 to 181 |
| land-ruins | 62 to 50 | 71.53 to 70.01 (-1.52) | 20.64 to 19.64 | 88 to 89 |
| land-ashlands | 39 to - | (no reading in one of the runs) | | |
| duel-solo | 79 to 74 | 74.29 to 73.15 (-1.14) | 22.97 to 22.43 | 248 to 244 |
| tower | 44 to 32 | 56.26 to 56.41 (+0.15) | 12.25 to 12.25 | 105 to 105 |
| duel-pack | 46 to 34 | 61.78 to 61.89 (+0.11) | 15.65 to 15.65 | 167 to 167 |

Video memory is the same to the byte wherever the stop does not spread, and draw calls are inside their spread. The
Ruins, the Ashlands and the duels spread by megabytes from run to run (above); their differences here are that.

**malloc in use rose by 0.03 to 0.15 MB at the stops that do not spread**, and it is known what of: almost all of it is the
text of `mats.gd` that was not text before. A script's source costs memory in the game for as long as the script is
loaded, comments included: taking the 7,117 characters of comment lines out of `mats.gd` lowered the title by
132,224 bytes (to 45 KB under the base), and the same done to every script of the base (123,413 characters of
full-line comments blanked, line numbers kept) lowered the title from 65,054,176 to 64,463,640 bytes and Hearthvale
from 71,390,552 to 70,799,480 (0.56 MB each; malloc in use repeats to within 3 KB between runs at these stops). So
the header of `mats.gd` is short and this section is where the library is explained. The tower reads a little more
than the land does (+0.14 and +0.15 MB against +0.03 to +0.12 on the land) because the land's rain, gate, beacon and ash materials, which were new objects on each
visit and went with the land, now stay in the library, and the shader variants they use with them; `Mats.sweep()` on
leaving would give that back at the price of making them again on return. No limit was raised or lowered.

**Found, not done (for the orchestrator): blanking comment lines when `tools/build.py` packs the scripts** would take
about 0.56 MB of malloc off every stop (measured above on the base; more where more scripts are loaded), for no change
to the game: the largest saving this lane saw, and outside it (every script's packed text changes, and `build.py
--check` with it).

**Not done.** A rig's cloak and focus materials are still copies though nothing changes them but the grain, which is
the same for every figure: sharing them between figures of the same look would take a material or two off each
figure of a pack, and needs `RigVisual.shed()` to sweep them (they hold the grain texture, which must go at Safe).
The body and weapon copies could be shared until the first `flash` or `set_tell` and copied then; that is a change to
when objects are made in a fight, and was left alone.

## Leaner scripts (lane M1, 4 Dec 2026)

Stage 4 item 7 and part of item 5: what a script costs in memory, and three changes that take it away. None changes
what the game does: the three pins are identical, and no file under `tools/pins/` changed.

**1. Scripts are packed without their comment lines.** The engine keeps the text of every loaded script (lane L1
measured it, above). `tools/build.py` now makes every full-line `#` comment an empty line in the copy it packs
(`strip_comments`); the source under `game/` is never touched, and line numbers stay the same, so an error in the
game still names the source's line. What it leaves alone: a comment after code on its line, and every line that
begins or continues inside a string. That matters for `mats.gd`, whose shader sources are strings of several lines
with `//` comments and could hold a line that starts with `#`: the function walks the text as GDScript reads it
(`"`, `'`, their triple forms, backslash escapes), it does not match lines. `##` comments go too: nothing in the
game reads a script's text or its documentation (no `source_code`, no file read of `res://scripts`), and the
export template holds no documentation system. `python3 tools/build.py --stripcheck` proves it for every script: the
line count is the same, every changed line was a comment line and is now empty, and by a second reading of the text
made another way (one pattern over the whole file) no changed line lies inside a string (47 strings of several lines
in `mats.gd`, 510 lines; none touched). The same was checked on the bytes of the built pack: 57 scripts, 1,447 lines
made empty, 129,114 characters; the other 73 files identical to their sources. `--keep-comments` builds a pack with
them left in, for measuring.

**2. Dead code removed** (each name searched as a whole word in `game/`, `tools/` and `index.html`; no script
builds a method name from text, `docs/audit/CODE.md` section 9): `anim_pack_visual.gd` (90 lines, and its entry in
`game/.godot/global_script_class_cache.cfg`); `Run.add_boon`, `roll_boons`, `add_xp`, `xp_needed` and
`session_slain`; `Hud._card_rects` and `Hud._draw_title` (the duel HUD's old title; the land's HUD has its own);
`Perf.CRUMB_KEY`; in the tooling, `overworld_bot.qb_say` and `_qb_mats`, `soak_bot._said_phase`, `rig_proof.WARDEN`
and `DUELIST`. 155 lines. Kept on purpose: `Run.BOONS`, which nothing reads but `pin-content` holds (and `Run.boon`,
which still counts an old save's); everything the robots or a debug argument use (the 15 symbols
`code_metrics_unreferenced.csv` lists as mentioned only by tooling, the standalone duel scene and `arena.gd`, which
the `duel-*` scenarios play, `--assettest` and its 3 KB import); `?look=classic`, the looks `b` and `c` and
`placeholder_visual.gd`, which are the owner's to decide. No imported asset in the pack is unused.

**3. The test robots are not compiled in a player's session.** `overworld.gd`, `duel.gd` and `world.gd` held
`overworld_bot.gd` (2,170 lines), `duel_bot.gd` and `world_bot.gd` through `const X := preload(...)`, so every
session compiled the first two before the title and the third on entering the tower (`CODE.md` finding 3). They are
now `load()`ed where they are used, on `fighter_visual.gd`'s model:

- `Overworld.bots` and `Duel.bots` are plain `Node`s, null unless a game argument asks for a robot
  (`Run.args_ask(BOT_ARGS)`; the page passes no arguments, only tests do). Every call into them outside a branch
  that such an argument opens asks `bots != null` first. The land's list is `--autoplay=`, `--golden=`,
  `--questbot=`, `--agility`, `--shot=`, `--g3duel=`; the duel's is `--autoplay=`, `--golden=`, `--shot=`,
  `--hold=`. **A new test argument that needs a robot must be added to the list.**
- A test that sets `Duel._bot` itself (`soak_bot.gd`, `world_bot.gd`) gets the duel's robot through
  `Duel._need_bots()`, which loads it on first use.
- `world.gd` loads `world_bot.gd` and `overworld_bot.gd` in the argument branches that use them.

The scripts stay in the pack, so the bot suite still runs on the release pack. The survey behind `check.js budget`
(`--soak=survey`) names none of the land's arguments, so its stops now read what a player's session holds (its
duels load `duel_bot.gd`, 7 KB, which a player's do not). Scripts compiled before the title: 43 (645 KB of source)
to 41 (556 KB), none of them tooling (`code_metrics.csv`, `compiled_at_startup`).

**What it measures.** Malloc in use at the budget stops, MB of 1,048,576 bytes. "Before" is one run of
`BUDGET_PRINT=1 node tools/check.js budget` on the lane's base (c4a79ad); "comments" one run with change 1 alone;
"after" the higher of two runs with all three (one inside the lane's full `check.js` run):

| Stop | Full 817x645: before | comments | after | Safe 844x390@2: before | comments | after |
|---|---|---|---|---|---|---|
| title | 62.11 | 61.42 | 56.17 | 61.45 | 60.77 | 55.51 |
| land-village | 68.12 | 67.44 | 62.18 | 66.68 | 65.99 | 60.74 |
| land-meadow | 68.65 | 67.96 | 62.71 | 67.18 | 66.49 | 61.24 |
| land-forest | 67.07 | 66.35 | 61.13 | 65.58 | 64.89 | 59.67 |
| land-marsh | 67.20 | 66.49 | 61.26 | 65.72 | 65.04 | 59.81 |
| land-quarry | 67.64 | 66.93 | 61.70 | 66.18 | 65.49 | 60.26 |
| land-ruins | 72.76 | 72.05 | 67.39 | 69.99 | 69.30 | 64.12 |
| land-ashlands | 72.61 | 71.89 | 67.24 | 70.81 | 70.13 | 64.96 |
| duel-solo | 74.53 | 73.81 | 69.13 | 72.66 | 71.97 | 66.83 |
| tower | 58.98 | 58.29 | 53.11 | 56.41 | 55.72 | 50.54 |
| duel-pack | 66.09 | 65.42 | 58.41 | 63.45 | 62.79 | 57.59 |

- Comment lines: **0.69 MB** off every stop (title at Full 65,128,824 to 64,407,400 bytes; lane L1 measured 0.56 MB
  on its base, for 123,413 characters).
- The robots (with the dead code, which is too small to see): **5.25 MB** off every stop (title at Full 64,407,400
  to 58,900,288 bytes). That is far more than their text (89 KB of source, about 0.35 MB at four bytes a character): the
  rest is what the compiler builds from 2,350 lines, 99 functions and their constant tables. Not broken down
  further.
- Together **5.94 MB at every stop that does not spread** (title, Hearthvale, the Meadows, the forest, the marsh, the
  quarry, the tower: the same to 0.03 MB in both runs and at both sizes). The Ruins, the Ashlands and the duels
  spread from run to run as before; they read 5.4 to 7.7 MB lower.
- Video memory is the same to the byte at the stops that do not spread; draw calls and material objects are the
  same; nodes are one fewer (the robot's node).
- **The wasm memory at Safe no longer takes the step from 80 to 96 MB**: its peak was 80 MB in both runs after
  (96 in both before); the highest stop there has 66.8 MB in use. At Full the peak is still 96 MB (69.1 MB in use
  at the highest stop). The 96 MB limit was left for both; lowering Safe's to 80 would guard the step, and is the
  orchestrator's to decide on more than two runs.
- Download: the pack 4.64 to 4.59 MB in gzip, every file 13.68 to 13.63 MB.

The malloc limits were lowered by the rule (now + 4 MB, 5 MB at the Ruins and the Ashlands, rounded up), in the
table of "Budgets that fail the build" and in `tools/check.js`; video, draw-call, download and heap limits are
unchanged. No limit was raised.

**Not done.** Comments after code on a line, and indentation, are also text the engine keeps; taking trailing
comments out is the same walk and would be a smaller saving. The other tooling compiled only on request already was
(`soak_bot`, `pin_bot`, `tex_looktest`, the rig checks: all `load()`). The debug hooks inside runtime scripts
(`CODE.md` counts 261 lines) and the look-test part of `tex_kit.gd` are still compiled with their scripts.

## The text of compiled scripts (22 Dec 2026)

The engine keeps the text of every loaded script at four bytes a character, and needs it only to compile. `perf.gd`
(`_drop_source`, every 2 s) now empties `source_code` on each script in `game/scripts/` that is already compiled. The
running code, its constants and its line numbers in errors are untouched, and a script loaded later that uses an earlier one
reads that one's file again. At the title 63 scripts held 979,830 characters, about 3.9 MB. `--keep-source` (debug)
leaves the text alone, for measuring. **Nothing in the game may read a script's `source_code`.**

Phone tier, malloc in use, MB, one run each; "solid ground" is the Delf build before this change:

| Stop | Build 30 | Solid ground | After |
|---|---|---|---|
| title | 78.7 | 77.8 | 74.7 |
| land-village | 68.4 | 69.4 | 64.6 |
| land-forest | 67.0 | 67.9 | 63.0 |
| land-marsh | 67.5 | 68.4 | 63.5 |
| land-quarry | 67.8 | 68.9 | 64.1 |
| duel-solo | 75.0 | 76.5 | 69.2 |
| tower | 66.1 | 67.6 | 60.4 |
| duel-pack | 69.5 | 71.1 | 64.1 |

No limit was changed. Lowering them by the rule waits until the open work of 22 Dec is merged.

## The HUD split (lane N2, 4 Dec 2026)

Stage 4 item 4. `world_hud.gd` (1,354 lines) is now a hub of 430 lines (state, input, the drawing primitives, which
screen draws, every name a robot reads) and eight screen parts loaded with it by `preload`, as the land's and the
duel's parts are: `world_hud_explore.gd` (240: title and exploring), `_talk` (92), `_gear` (222: bag and smith),
`_craft` (103: crafting station and trader), `_skills` (78: skills and perks), `_journal` (151), `_players` (73) and
`_map` (194: both maps, Unstuck, Quality). The parts are `RefCounted` objects that draw on the hub inside its `_draw`
(as `look_ui.gd` already did), so the scene has no new node. What was the same code in `world.gd` and the land is in
one place: `WorldHud.attach` (the HUD's canvas layer), `WorldHud.move_keys` (the walking keys, also in
`overworld_hero.gd`), `FighterVisual.follow_quality` and `FighterVisual.redress`.

**Redrawing.** The HUD used to queue a redraw every frame on every screen. The seven menu screens with nothing that
moves by itself (bag, smith, crafting, trader, skills, perks, journal) are now drawn again only when what they read
changes: `_still_key` (screen, size, tab, page, sell mode, skill, journal page, the note while it shows, touch or
mouse wording, quality revision, quest revision and a hash of `Run.data`, which every figure on those screens comes
from). The exploring screen, the title, a conversation, the players and both maps still redraw every frame: labels
follow the camera, prompts and markers breathe, other players move.

**The proof.** `pin-hud` (above, in "Behaviour pins") was added in the commit before the split and passes against the
same files after it: every screen's pixels in both looks, what taps, keys and the stick do, and (`live`) that a
change made while a menu is open shows exactly as a fresh drawing of it would. `pin-content`, `pin-figures` and
`pin-scenes` are identical too; no file under `tools/pins/` changed with the split.

**What it measures.** Malloc in use, MB; "before" one run of `BUDGET_PRINT=1 node tools/check.js budget` on the
lane's pin commit (the game of dev 422333d), "after" the higher of two runs on the split:

| Stop | Full before | Full after | Safe before | Safe after |
|---|---|---|---|---|
| title | 56.2 | 54.6 | 55.5 | 54.0 |
| land-village | 62.2 | 60.6 | 60.7 | 59.2 |
| land-meadow | 62.7 | 61.2 | 61.2 | 59.7 |
| land-forest | 61.1 | 59.6 | 59.7 | 58.1 |
| land-marsh | 61.3 | 59.7 | 59.8 | 58.3 |
| land-quarry | 61.7 | 60.2 | 60.3 | 58.7 |
| tower | 53.1 | 51.6 | 50.5 | 49.0 |
| duel-pack | 58.4 | 56.9 | 56.0 | 54.5 |

About **1.6 MB less at every stop that does not spread** (title at Full 58,901,824 to 57,289,528 bytes, the same in
both runs after), though the parts add 8 script resources and 229 lines. The cause was not isolated; the HUD's
drawing at those stops is the same (pinned), so it is what the engine keeps for the scripts. The Ruins, the
Ashlands and the duels spread as before. Video memory and draw calls are unchanged. The wasm memory at Full peaked
at 80 MB in one of the two runs after (96 in the other and before). Download: the pack 4,810,509 to 4,816,924 bytes
in gzip (most of it the pin robot, which a player never compiles). Load time (page opened to the loading overlay
gone, headless Chromium with software GL from localhost, 8 loads each, interleaved): 10.88 s mean before, 11.04 s
after, within the 1.9 s spread of either. No limit was changed.

**Not done.** `duel.gd` (937 lines) was not split: no pin holds the duel's logic (the duel scenarios play it to a
result), and pinning it is a lane of its own (a fixed-seed duel stepped frame by frame). `world.gd` and the land's
parts differ more than they agree (camera, movement, duel start and end, entities): only the code that was the same
line for line moved.

## Instancing of repeated props (lane O1, 4 Dec 2026)

The scatter (trees, dead trees, rocks, reeds, ruin walls) was already one MultiMesh per chunk and kind. What was still
one MeshInstance3D each is now an instance of a MultiMesh too, with the same transforms and materials:

- **Gatherable nodes** (`overworld_terrain.gd`): trees, ore rocks, herbs, the ashwood and what they leave (stump, bare
  rock), fishing ripples, and the bridge rails: one MultiMesh per chunk for each mesh, material and shadow setting
  (`_inst`, built in `STEP_BATCH`). A node keeps its anchor Node3D (`e.node`) but no "full" and "empty" nodes;
  `show_node(e, full)` packs the shown instances first and sets `visible_instance_count`, so what is hidden is not
  drawn. Collisions, entities and respawn are unchanged.
- **Houses and place stones** (`overworld_places.gd`): walls, roof, door and window of each house, the stepping stones
  and the standing-stone circle are instances of the same per-chunk batches.
- **The tower** (`world.gd`): the columns, one batch per room, so each room is still culled on its own. The torches
  stay a node each but share one post mesh and one orb mesh. Batched, the posts were lit a few levels darker in the
  tower-hall golden shot (one batch spanning a tower with 11 lights; the renderer's limit of 8 lights per object is
  the likely cause), and the 4,000-triangle orbs were drawn whether in view or not (the hall's primitives rose from
  111k to 151k). The same limit is why a chunk's batches are safe: no chunk has more than 8 lights in reach.
- Not instanced: the beasts (they move), chests (removed when opened), the stations, braziers, shrines and the watch
  tower (one of each), and the floor slabs of the tower (one each, different sizes).

The scene pins changed by design and were re-made (`PIN_UPDATE=1`) in a separate commit after the content and figure
pins passed unchanged. Old to new:

| View | draw calls | mesh objects | nodes | primitives |
|---|---|---|---|---|
| Hearthvale | 196 to 184 | 121 to 108 | 624 to 460 | 122,883 to 127,303 |
| Greywood | 144 to 125 | 91 to 85 | 623 to 426 | 62,787 to 63,751 |
| The tower hall | 127 to 121 | 62 to 56 | 164 to 158 | 111,102 to 112,002 |

Primitives rise a little (within the pin's 5%): a chunk's batch is culled whole, so a node just outside the view is
drawn with its chunk. Survey stops (`BUDGET_PRINT=1 node tools/check.js budget`, one run before and one after), draw
calls at Full / Safe: title 149 to 143 / 124 to 115, Hearthvale 186 to 186 / 185 to 177, the Meadows 132 to 127 / 146
to 136, the marsh 150 to 144 / 132 to 125, the quarry 167 to 154 / 181 to 158, the forest, Ruins and Ashlands the
same (within 1), the wild duel 285 to 272 / 247 to 234, the tower 170 to 164 / 105 to 101, the pack duel 214 to 197 /
169 to 166. Frames per second read 4 to 8 at every stop before and after (software WebGL; no difference to measure).
Malloc in use the same within 0.2 MB outside the stops that spread; video the same to within 10 KB except the tower
(18.6 to 18.1 MB at Full, 12.2 to 11.8 at Safe: the seven torch posts and seven orbs now share one mesh each). The pack is 4.59 MB in gzip,
as before. Limits unchanged. Golden shots before and after (g3 views, regions, road, tower hall, house wall) differ
only by the run-to-run noise of the ash, the lantern's flicker and the hero's idle.

## Dressing one at a time, and villagers who leave with the town (23 Dec 2026)

Phone tier only (quality `safe`); the desktop tier is unchanged. Read on the third combined build (2b9d301), and for the
second change with the east land (d28c2ee) on top.

- **The title's peak** (malloc 80.4 MB against 77, video 29.1 against 27) was read while every figure in town was being
  dressed at once, each outfit's files and raw pieces in memory together; what the dressed town keeps had not grown. A crowd
  figure whose outfit is not being made now waits in `mj_figure.gd`'s `_line` until the outfit before it is done and its
  files are let go; the hero and anyone in a duel go first. Title 67.6 MB and 22.9 MB video.
- **The three villagers who walk the town's loops** stayed in memory over the whole land, about 1.2 MB of video and 0.4 MB
  of malloc at stops they can't be seen from. They go when the hero is 130 units from the town's middle and are back at 105
  (`overworld_places.gd` `_tick_walkers`). The Delf 19.6 to 18.4 MB video, the forest 17.8 to 16.8, the marsh 19.1 to 17.9.

## Lighter clothes on phones, shared letters, and what a hidden body holds (23 Dec 2026)

Phone tier only; the desktop draws as before. Before: the combined build 3719006 (twelve phone readings over). After: this change on c7957d7, the next one:

| stop | malloc MB, limit | before | after | video MB, limit | before | after |
| --- | --- | --- | --- | --- | --- | --- |
| title | 77 | 70.4 | 69.0 | 27 | 24.4 | 19.5 |
| land-village | 69 | 69.2 | 64.3 | 23.5 | 26.9 | 17.1 |
| land-meadow | 70 | 71.2 | 65.8 | 24.5 | 28.6 | 17.2 |
| land-forest | 67 | 67.5 | 63.2 | 20 | 18.6 | 14.2 |
| land-marsh | 68 | 68.2 | 63.7 | 20 | 20.6 | 14.7 |
| land-quarry | 68 | 68.7 | 64.4 | 20 | 22.7 | 15.8 |
| land-ruins | 76 | 72.1 | 65.9 | 25.5 | 22.5 | 15.6 |
| land-ashlands | 74 | 71.4 | 64.5 | 25 | 19.3 | 14.4 |
| duel-solo | 78 | 76.9 | 67.3 | 25 | 28.0 | 16.5 |
| tower | 66 | 66.7 | 63.4 | 17 | 18.0 | 14.0 |
| duel-pack | 73 | 70.8 | 67.9 | 21 | 20.2 | 15.7 |

- **Lighter clothes.** The redrawn cast's joined figures are about 6,500 vertices each, 0.5 MB with the bent copy the
  renderer keeps. `tools/low_figures.mjs` makes `models/low/`, every piece with about half its triangles (build sliders, bones
  and colours kept), and `models/low/index.json`, which `mj_figure.gd` reads first on a phone. A piece the list does not
  name is worn as the desktop wears it, so a new piece works before the tool is run, only heavier. Run
  `node tools/low_figures.mjs` after adding or changing a piece; `--check` says whether it is needed.
- **Hidden bodies.** A skinned mesh that is not drawn still has its bent copy in video memory. Once the outfit is on, the
  KayKit body under it lets its meshes go (`_take_over`).
- **Letters.** Every size of a font is its own set of glyph pictures, 0.5 MB a size with its outline. The Safe HUDs were
  meant to share three sizes (`LookUi.atlas_size`), but `world_hud.gd` did so only outside Cinderlight, and the cel look
  counts as Cinderlight: it never happened. `_text_look`, `text_width` and `_wrap` share them now; measure text with
  `text_width`, never at a size of your own. The title's and a closed menu's letters are let go (`LookUi.forget_glyphs`).
- **The clothes' list.** 571 pieces had a dictionary each, 0.8 MB; alike rows are one row now.
- **An outfit's files.** Up to 2.2 MB of piece files were held until the whole crowd was dressed. On a phone a piece's file
  goes once the last figure waiting for it has read it (`_wanted`), and an outfit asks for four files at a time.
- **The test robots** (0.13 MB) are in a pack of their own, `robots_<hash>.wasm` (`is_robot` in `tools/build.py`, mounted by
  `perf.gd`): the page fetches it only when it is given game arguments, so no player does. Natively, `AG_ROBOTS` names it.
- **The desktop dresses the same way.** One outfit at a time, files let go as worn, and the hidden body's meshes let go on
  every tier. A town standing at Full, 320x180: malloc in use at its highest 111 to 97 MB, video 55 to 48 MB. It then holds
  steady for as long as it stands (20 rounds of `--soak --soak-only=screens`), so what `perf-soak` reads over its 27.5 MB of
  video is not a leak but the redrawn town and people (that ceiling is from 16 Dec, before both).
- **What a fight leaves.** The engine never lets go of a script once it is loaded. The first group fight of a session adds
  about 2.5 MB for good (`duel_group*.gd`, `duel_roles.gd` and what they load), so the tower after one reads 65.8 to 66.1
  of its 66. The survey's own order reads the tower before any group fight unless the meadow's fight happens to be one.

## The hero's outgrown outfits (23 Dec 2026)

A dressed figure's joined mesh is kept ready-made by what it wears and its build (`mj_figure.gd` `_made`, 18 on desktop).
Every level the hero gains changes that build, so each level stored another hero, and six rounds of the tower held six of
them that were never worn again. Only the hero's last two are kept now (`_made_me`). `perf-soak` on the combined build:
video peak 57.3 before, 53.2 MB after.

**What still grows** (nine rounds, `SOAK_CYCLES=9`): malloc 104 to 143 MB, 5.4 MB a round of 5 to 6 game minutes, and it does
not level off; the heap then steps to 199 MB. Tower visits alone give about 1.6 of it, won and lost fights under 1. Ruled
out: shader programs (175, flat), letters (flat after round 1), every script's static lists (flat), fetching the clothes'
files and reading them (780 and 726 files in a row in the browser, malloc flat). The blocks that stay are mostly 128 KB.

**Found the same day: figures freed while they were being joined.** `mj_figure.gd` spreads the join of an outfit over
frames with `await`. Godot 4.5.2 never lets go of a function that was waiting when its object was freed, so everything
in that function's variables (the half-made mesh, its arrays) stayed for good: 50 nodes freed so left 47 MB in a
twelve-line test. Every walk away from a crowd still dressing did it. Now the join waits for the figure's own signal
(`_join_step`), which is sent once more as the figure is freed, so the function runs to its end. 108 trips across the
map: malloc 88 to 141 MB before, 88 to 93 after, and objects level. **The rule:** on a node that can be freed, do not
`await` with meshes or large arrays in local variables, unless a signal of its own ends the wait as above; a static function is safe too. The list of
figures waiting to dress is also cleared of freed ones now (it had reached 2,000).

`perf-soak` with the fix, five rounds: malloc -0.4 MB a round (5.4 before), heap peak 138 MB (166 before), video 52.4.

**The renderer process's growth** (20 to 32 MB a round, open since 17 Dec) is the test's own: Playwright has the browser
keep every fetched file's body, up to about 200 MB. The same 1,000 fetches end at 257 MB with Playwright and 90 MB in the
same browser started plain. `perf-soak` now fills that store before its first reading (`fillNetworkLog` in
`tools/check.js`), so `pss_renderer` shows only the game; its limit is unchanged. Its first version ran
before the page had asked for the pack and did nothing, so a full run (efb8c64) still read 29 MB a round; it now waits,
and fails the scenario if the store is not filled. On the game's page, 87 files fetched three times over: 367 to 490 MB
without it, 526 to 539 with it. A full `perf-soak` with this version is still to come.

**The page's JS heap** (5 to 13 MB a round, browser only) was the engine's own lists. Emscripten numbers every buffer,
vertex array and texture from one counter, never uses a number twice, and pads the list of each kind up to it, so eight
lists grew with every mesh ever made. `engine452.js` carries one change of ours, in `getNewId`: each kind counts for
itself. JS heap after two rounds: 52.5 MB before, 34.2 after; growth 8.7 MB a round before, 2.7 after. Make the same
change in the next engine. The desktop game has its own engine file and no such lists.

## What is near the lens thins out (23 Dec 2026, desktop tier)

The land's camera knew the shapes in `solids.gd`, not the stalls, gate posts, signs and crags drawn round them. Now every
`StandardMaterial3D` a chunk draws with (not the ground, water or verge) is swapped once, as the chunk is finished, for a
copy that dithers away nearer than 2.3 m (`overworld_dress.gd` `thin_near`, one copy a material), and its ink line stops
there too. With the hero's back to a wall the camera keeps 2.9 m from them and looks out through it (`look_through`: 3.3 m
while that lasts). The tower's drawn halls do the same. The phone tier keeps its plain materials and the old rule.

Measured by `view_bot.gd` (every open spot of a grid, eight headings, rays against the drawn triangles): bad views at the
Cow and Calf, Toffley's west gate and western Ballusbag 140 of 2,472 before. After, over 17,984 views of four wider areas,
148 (0.8%) had most of the hero covered, nearly all by one rock passing between, and nothing filled the screen. Its count
changed on the way: before, it also counted triangles seen from behind, which are not drawn.

### Figures nobody sees (23 Dec 2026, both tiers)

The desktop's fight stop read 67.7 MB of video memory against 64. The renderer keeps a bent copy of the vertices of every
skinned mesh in the scene, drawn or not, and by then 31 dressed figures stood round that fight: their bodies, their ink
lines (a mesh as large again) and, since the wild foes got ink shadows, a third of that size each. Now a figure not drawn
for a second gives those meshes up (`mj_figure.gd` `rest`) and has them again the frame it is seen: one past the nearest
MOST, or off the screen and more than 25 m away (`rig_visual.gd` `_seen`). A villager's ink line left out at a distance
does the same. In the budget check the fight stop reads 62.4 MB (59.2 when no other region was visited first). The larger canvas item
buffer (`item_buffer_size`, a crash fix) then cost 2 to 3 MB at every stop, so since the same evening every figure but
the player's leaves its ink line out past 18 m (times its size), not only villagers: 62.5 MB. Code that reads a figure's `MJMerged` mesh must
allow for null.

A figure at the lens of the camera behind a walking hero is not drawn at all (`rig_visual.gd` `_at_lens`), and a quest's
boss on the land is walked round, not through (`overworld_hero.gd` `_in_boss`).

### What the tower lets go of on phones (23 Dec 2026)

The tower is the tightest phone stop: 65.8, 66.0 and 65.7 MB of malloc in three runs against a limit of 66. As it opens,
`world.gd` drops the land's kit meshes and materials (`Kit.shed`, `Mats.shed`: a named material stands in the library under two
keys, so both go) and the lettering drawn so far (`forget_glyphs`). The land makes them again. Also: a place's script must hold no
`static var` (a script with one is never unloaded), and a place should draw into one chunk, not one per wall: the King's keep cost
17 draws less in Kingsrubble (169 to 152) that way and with fewer materials on phones.

### The long test's video peak and orphans (23 Dec 2026)

`perf-soak` read 58.7 MB of video against 57 on dev 4b3d1b8. The buffers rise over the first three cycles and then stay: it is the
kept ready-made outfits filling up. With `MADE_MAX_DESK` 18 in place of 24 the peak over four cycles went from 59.1 to 53.7 MB,
for about three more outfits dressed a cycle. Its orphan count leaves out the bare bodies `rig_visual.gd` keeps out of the tree on
purpose (five nodes per body type, at most one of each), which read as growth when a new type was first met in a late cycle. A cycle is now
read once the town is dressed (up to 150 s): a figure half dressed has pieces out of the tree. Two cycles read 0 orphans each.

## Foes dressed before they are met (2 Jan 2027)

A foe was seen as a dark moving silhouette until its clothes were on. Where the time went, in a walk from Ballusbag through four
regions (`mj_figure.gd` timed line by line, native build without drawing, the web's fetches and slower script imitated: 80 ms and
1.25 MB/s with three times the script time; a phone 150 ms, 0.6 MB/s and six times): an outfit takes 11 frames and 0.2 s on a
desktop, about 0.7 s on the web, 1.5 to 2.5 on the phone. Nearly all of the wait was the turn in the line, behind the town and behind
each outfit's own files, asked for four at a time. What changed:

- **Made ahead (desktop tier).** Each chunk that comes in as the hero walks hands in its foes, 80 units or more off (`ahead`, called by
  `overworld_terrain.gd` `_update_chunks`; not those built on arrival, so nothing more is made at the start), and the tower the foes of its next floor (`world.gd`). Their outfits are joined on a body
  nobody sees and kept ready-made, so a foe is dressed in the frames after its figure comes, at 60 to 66 units.
- **Sent for ahead (both tiers, browser only).** The outfit whose turn it is and the next one are fetched whole into the browser's own
  cache (`_send_for`): none of it enters the game's memory, which is all a phone does ahead.
- **A foe's turn comes sooner**: it counts as a third of its distance (`TURN_FOE`), and one within 30 units gets the larger share of a frame.
- **A worn outfit is never dropped from the ready-made ones** (`_trim`): it costs nothing while a figure holds its mesh. A phone kept two
  in all, so a pack in three outfits was joined again and again. Of those nobody wears, a phone keeps 1 and the desktop 6, and both of
  the hero's.
- **When it still has to wait** the foe is a shade: its own slim body in an ink wash with mist at the feet and a paper charm on its face
  (`_shade_up`, `Mats.INKSHADE`), and the clothes come out of the ink over half a second (`_reveal`). A fight that runs out its wait
  shows the pack figure again, so that no blow is told on a shade.
- **No getting up off the ground.** The slim body's clips replace the pack's as the clothes come on, and the first one was blended in from
  nothing: every figure rose from a heap on the floor over a dozen frames. `_apply_lib` stops the player first.

| a foe's figure to its clothes, after the first 8 s | before, half / nine in ten / longest | after |
|---|---|---|
| web, cold cache (51 foes) | 0.26 / 1.07 / 1.72 s | 0.13 / 0.58 / 1.45 s |
| phone, cold cache (30 foes) | 1.23 / 3.00 / 4.85 s | 0.42 / 1.78 / 3.33 s |

Measured natively with the script time and the line of a browser imitated (3x and 10 Mbit/s; 6x and 5 Mbit/s), one walk of 100 s each,
so treat them as a comparison and not as a phone's own seconds. The longest after is a boss who walks up (Mac), whom nothing announces.

## Shared words in the data (24 Dec 2026)

The JSON parser gives every text in a file a buffer of its own, at four bytes a letter: each quest step's "do", "say"
and "if", each foe's "level" and "weak". `content.gd` `_typed` now keeps one copy of any text of 24 letters or fewer
(`_one`) and hands it to every table that uses it. Nothing a caller reads changes; the pins are untouched.

Measured on the page with the budget check's own counter, all of `game/data/*.json` once read: 3.19 MB before, 2.60 MB
after (0.58 MB less on both tiers, at every stop). The biggest holders after it: `rig.json` and `quests_act3.json`
(about 0.4 MB each), `items`, `foes`, `loot` (0.25 to 0.3 each); a new area's quest file is about 0.08 MB.

**28 Dec 2026, small tables too.** All of it is read-only, so alike small tables and lists of one file (a colour, a drop's
odds, a pose; 12 values or fewer, none of them a table) are now one table as well (`_alike`): 861 copies fewer. The phone
tier reads about 0.2 MB less at every land stop (land-forest 68.0 to 67.8 of 68, the stop that asked for it). No limit moved.

If this room is used up too, the next step is to hold a region's quest file as text and read it when the hero is in that
part of the land or has one of its quests open. That needs a short row per quest kept always (title, giver, order, lore)
for the journal, the story's lore list and `overworld_booky.gd`, which go through every quest.

## The land does not load the duel or the tower (28 Dec 2026)

To name a class in a script (`var d: Duel`, `x is World`, `World.cam_follow`) compiles that class's script, and all it preloads, when
the naming script loads. Two such names had crept onto the land: `Duel` in `overworld_shots.gd`, and `World` (the tower) in
`overworld_hero.gd`, `world_hud.gd`, `world_hud_explore.gd` and `world_hud_mini.gd`. **Nothing that loads with the land may name `Duel`
or `World` or preload `fx.gd`**: ask `Run.is_duel(n)` and `Run.is_tower(n)`, take a duel as a `Node`, and `load()` at the point of use.

The readings had hidden it, because the robot that takes them (`soak_bot.gd`) named both classes itself. It no longer does. Phone tier,
malloc in use, MB: title 71.0 to 58.9, village 70.5 to 59.5, meadow 70.5 to 59.5, forest 68.3 to 57.3, marsh 69.2 to 58.2. From the first
duel on the duel's scripts stay (they hold static variables), so the later stops read as before; the quarry's reading is taken after a
foe there has caught the robot. The limits are left alone.

The debug tools behind `--perfdump`, `--worlddump`, `--worldlive` and `--terrainbench` moved from `perf.gd`, which every session holds,
to `perf_bot.gd` in the robots' pack.

## Scripts that name each other (28 Dec 2026)

Two scripts that name each other keep their parsed text in memory for good. `duel.gd` preloaded `duel_fx.gd`, whose variable is typed
`Duel`; `overworld.gd` and its eight helpers did the same. The engine holds the parser's tree of a script as long as another script's
parser holds it, and in a circle nobody lets go first: such a script costs four to eight times what it costs alone.

**The rule: only one of the two may name the other.** The small one may be typed with the big one's class (`var d: Duel`). The big one
holds it as a plain `Node` (or `Control`), makes it with `(load("res://scripts/duel_fx.gd") as GDScript).new(self)`, and reaches its
constants through the variable (`fx.Fx`). No `const X := preload(...)` of a script that names the big one back, and no variable of its type.
A value read through such a variable has no type, so `:=` becomes `: float =` and so on.

Loading the land's, the duel's and the tower's scripts took 47.9 MB in the native engine and takes 11.7 now. On the phone tier, malloc in
use, MB, read side by side (the branch without this work, then with it): title 70.8 to 46.5, village 69.7 to 45.1, forest 67.5 to 42.9,
quarry 73.0 to 48.6, ruins 72.1 to 48.2, a duel 73.6 to 49.3, tower 68.2 to 44.2, a pack duel 72.0 to 47.7. The desktop tier, which read
103 to 107 at the quarry, reads 80. The limits are left alone, so there is room again.

Two phone readings still sit at their limits and are not memory in use. The quarry's video memory reads 20.7 of 20 when a foe there catches the
robot first (the duel's pictures are then still loaded) and 16.0 when none does, with this work and without. The ruins' draws read 154 to
172 of 165 from run to run.
### Lighter weapons on phones (28 Dec)

A weapon's every material is a surface and a draw call. Three Ruin knights in view, each with a pole axe (5 surfaces)
and a tall shield (3), took the phone's ruins stop from about 120 draws to 173 of 165. `tools/low_weapons.py` writes
`models/low/wpn_pole_axe.glb` and `wpn_shield_keeper_tall.glb` with 2 surfaces each (small parts take the colour of the
part they sit on) and names them in `models/low/index.json`, so phones alone fetch them; `tools/low_figures.mjs` keeps
those entries. Measured on the same view: 157 draws without, 145 with (twice). Another heavy weapon: a row in its `MERGE`.
The Ruin Seers' lantern crook (5 surfaces to 2, the light kept as its own) is there for the same reason.

## What a desktop frame costs (30 Dec 2026)

The owner's laptop, Chrome on its Intel chip, Full, 1920 x 1080, uncapped, standing still, three alternated rounds: dev 672c295a
39.6 to 40.3 ms at the King's keep and 40.0 to 41.6 in the Delf; with the first three below 19.6 to 21.5 and 11.6 to 11.9 (38019473).
Smooth read 18.6 and 10.9, once, on another run. The other numbers below are from a machine without a graphics chip, good for
comparing only.

**Tools.** `node tools/frame_cost.js keep delf --passes --cost` lists a frame's passes and times it without each in turn;
`--chrome` uses the machine's own Chrome and chip; `--root=DIR` serves another copy, for before and after; `--shot=DIR` takes
pictures. `--parts` (or the game argument `--frame-parts --at=x,z`, `frame_bot.gd`) says where the scripts' time goes.

**What was taken out, with the picture unchanged:**

- *The stretched depth copy.* The web draws the land at about 640 rows and Godot then copies colour, depth and stencil up to
  the window. Nothing reads that depth. From ANGLE's source, on Windows a depth copy that changes size goes through the
  processor, pixel by pixel, after waiting for the chip. `index.html` drops the depth and stencil bits when the sizes differ.
- *The sky's reflection.* Under toon light it is multiplied by a material's metallic, which is 0 in the cel look, yet it was
  read for every pixel and baked again whenever the sky changed. `look.gd` switches it off in the cel look.
- *The play screen.* What stands still (place, purse, seals, keys, quests' lines) is on a layer of its own that is drawn again
  only when what it says changes: `world_hud_explore.gd` `tend` holds the list. **Anything new in `draw_still` that can
  change needs its value in that key.** The corner map paints ground far from the hero every fourth frame. Drawing the HUD
  went from 5.4 to 1.7 ms here.

- *Skeletons nobody wears.* A dressed figure keeps its KayKit skeleton to be posed by, and a body wholly under its clothes; both
  still followed the bones, so the renderer was sent each one's pose every frame. They let go of them now (`mj_figure.gd`,
  `skeleton = NodePath()`): 13.8 to 7.4 pose textures a frame at the King's keep.

**The faster chip.** The page asks (`powerPreference`), but Chrome on Windows does not listen; only Windows' own setting
does. The map page says so when a Windows browser draws on a processor's chip (`world_hud_map.gd` `slow_chip`; `--slow-chip`
shows it). The Windows app asks by itself.

**Slower computers.** QUALITY steps Full, Smooth, Safe. Smooth is Full with the land at 0.7 of its rows, half the pixels, under a
sharp HUD (`Quality.smooth`, the save's `settings.smooth`, `?quality=smooth`); it is not a level, so every reader still sees
"full". The desktop app has 3D DETAIL (100, 80 or 60%) for the same.

**Not done, largest first (guesses until measured on a real chip).** `rig_visual.gd` and its figures are the largest script cost left
(about 8 ms of engine time at the keep in one `--parts` run). `InkShade` and `MJInk` bend the same mesh twice a frame: one mesh with
the ink as a `next_pass` would halve that. Figures far off could be posed every second frame. The HUD and the corner map still send
about 50 small buffers a frame. The depth prepass draws the land twice; whether dropping it helps is not known.

## What a group fight held (30 Dec 2026)

`duel-band` on desktop read 64.4 to 65.9 MB of video against its 64. Letters were a good part: every size a font has been
drawn or measured at keeps its pictures, 21 sizes of Cinzel and 11 of the plain face by then. The phone tier already let
them go when a screen closed (`LookUi.forget_glyphs`); now every tier does, and both faces are let go as a fight opens
(`forget_glyphs(true)` in `overworld_duels.gd` and `world.gd`). What is on show is drawn again at once.

| Desktop stop, video MB | before | after |
|---|---|---|
| duel-solo | 63.2 to 64.2 | 62.2, 63.6 |
| duel-band | 64.4 to 65.9 | 61.5, 61.4 |
| duel-pack | 49.1 | 47.1, 47.3 |

`tools/pins/hud*.json` were retaken: a few letter edges differ by 1 in 255.

Still there, should it be needed: `mj_figure.gd` `_made` holds outfits nobody near is wearing (5.6 MB idle in the band's
fight, 9.5 MB in the tower). They are kept so that the town does not dress again on every return.

To find what a stop holds: `BUDGET_ONLY=desktop BUDGET_DUMP=1 node tools/check.js budget`. `BUDGET_GL=1` adds every WebGL
buffer and texture by size and the stop it was made at (letters' pictures are the `f6410` ones),
`kept` lines are meshes in scripts' tables that nothing draws, and `BUDGET_STOPS=duels` skips to the fights (3 minutes).

## The engine's 2D buffers (1 Jan 2027)

What made the phone tower tight, and read differently from one machine to the next. The Compatibility renderer draws every
canvas (the root viewport's own and each `CanvasLayer`, **an empty or hidden one too**) out of a ring of buffers: 4,096 items
(512 KB) and its uniform blocks, 0.55 MB each. It starts with three. When the next in the ring is still in the graphics chip's hands it
makes another and never lets go of it (`rasterizer_canvas_gles3.cpp`, `canvas_render_items`). A browser only says a buffer is
free once the page's turn has ended, and the engine's start and its first two frames are one turn: seven were made before the
title was up, 3.9 MB at every stop on every tier, and a slower chip could make more.

- `perf.gd` `_hold_drawing` (web only) draws nothing for the first four frames and for four after the first one drawn. The ring then
  stays at three until more canvases than that are drawn in one frame: four on the land, five in a land duel, so five by the quarry.
- **One more canvas in a frame is 0.55 MB for the session.** The land draws the root's (empty), the travel fade's
  (`overworld_travel.gd`, hidden), the Lantern House door's (`lantern_gate.gd`, hidden away from it), the HUD's; a duel adds its own.
  A layer that shows nothing should be out of the tree, not hidden. Not done yet for those two: about 1.1 MB more.
- `--survey-dump` lists each stop's canvases.
- The tower on phones also lets go of the land's gear meshes nobody there wears (`RigVisual.shed_idle`) and its HUD shapes.
- Still there and read by nothing in the cel look: the sky's light map at 256 (0.67 MB in the monitor; worked out from its six
  faces, about 4 MB on a real chip). Reflections are off in that look, but the `quality` check asks for 256 at both levels.

## What costs Ballusbag its draws (2 Jan 2027, F3-18)

`game/scripts/draws_bot.gd` counts it, source by source: each is left out of the frame in turn and the draws are read again. About six minutes:

```bash
AG_QUALITY=full node tools/check.js --probe "--soak=survey --survey-only=village --survey-draws" --viewport=817x645 --timeout=570 --until="DRAWS done"
```

The stop read 496 of 500 and reads 465 since. Everything with an ink hull and a shadow costs four draws near the hero (itself, its hull, and one for each of
the sun's two splits), so the cheap savings are shadows nobody can see: level ground and water throw none (`overworld_terrain.gd` `_shade`), nor do lamp
flames, townsfolk over 20 m off (`play_hours.gd` `STOOD`; the sun's shadows end at 32 m from the camera) or a kind of plaything none of which is within 16 m.
A MultiMesh's `custom_aabb` the size of the town is drawn whichever way one looks: keep it to what it holds (`play_loose.gd` `_room`).
What is left: about 107 are the play screen and the sky, 21 the hero (seven surfaces, three times each), the rest the town.
