# Memory, drawing cost, download, load and stutter

Stage 0 audit, lane "memory and performance". Build measured: the repo at the merge of `dev` into this branch (pack `game_23d1a2c7cf.wasm`, Godot 4.4.1 web, no threads). Nothing under `game/` was changed; the audit's own bot and scratch packs live in `tools/audit/` and were never committed as game files. Megabytes (MB) here are 1,048,576 bytes, one decimal. Every number is marked **measured**, **derived** (arithmetic on measured numbers) or **not measured**.

## For the owner, in half a page

**Memory is not what is hurting you on a desktop.** At full screen (1920x1080, Full quality) the game keeps about 58 MB of working data in its code heap, about 30 MB of textures (nearly all of them screen-sized drawing surfaces, not artwork), about 3 MB of meshes and about 8 MB of decoded music. Together that is about 100 MB for the page, plus the 44 MB engine program itself. It is the same in every land region (within 6 percent), higher in a land duel (+6 MB in heap, +5 MB in textures) and lower in the arena and the tower. In the smaller 817x645 window the textures are less than half (14 to 17 MB), because the screen-sized surfaces are smaller.

**How much of that is the engine and cannot be removed.** An empty Godot project on these same engine files holds 32 MB of heap (16 MB in use) and, in a 3D scene with this game's settings, 8 MB of textures at 817x645 and 20 MB at 1080p. So at the title in a big window about two thirds of the texture memory would exist for any 3D game of that window size; the game's own share is about 10 MB. The heap is the other way round: the game (49 scripts loaded, then the village built) takes the in-use heap from 16 MB to 58 MB, so about 42 MB is the game's, and the heap is held at 80 MB once grown.

**The biggest items that are not engine, in order:** (1) the code heap's roughly 27 MB between "engine only" and "all scripts loaded, nothing built" (49 scripts, 0.74 MB of source; the cause inside it was not separated), (2) about 15 MB for the built world (25 chunks, figures, HUD), (3) about 8 MB of music decoded to raw samples (the files are 0.2 MB in the pack), (4) about 10 MB of the game's own textures and about 3 MB of meshes. None of these is large next to what a desktop browser allows. The phone profile costs a little less than full screen (27 MB of textures against 32) and Safe quality saves only about 3 MB of textures at 1080p, though it halves the draw calls.

**Download and load.** A first visit fetches 45.7 MB raw, which is 12.3 MB if the host gzips and 9.3 MB with brotli (whether the host does either could not be checked from here). 41.7 MB of it is the engine, which is the same file for every build and is cached by the browser; a returning player after an update fetches only the 3.7 MB pack (3.2 MB compressed: it is mostly already-compressed textures). Load on this machine, as shares of a 2.8 s start: engine download and start about a third, the game's settings, scripts and music about 45 percent, building the village about a quarter. The title picture is the built land, so the world is built before anything shows.

**The stutter you see ("terrain frame" 143 and 156 ms).** It is the one-off "build everything at once" call. When the land loads, when you arrive by fast travel, or when the hero is put back in unbuilt land (for example after a lost duel), the game builds all 25 chunks inside one frame. Here that call took 275 to 358 ms (this machine is about twice as slow as yours), and it is the only path that makes a frame that long. Ordinary running does not: crossing a chunk border spreads about five chunks over 8 to 10 frames at 3 to 11 ms each. Also, the on-screen readout keeps the last four slow events with no age, so after one such call "143" stays on screen all session and looks like a recurring stutter. The other long frames I could reproduce are all first-time costs: the first opening of the map (134 to 157 ms), the shop (101 ms), the crafting screen (134 ms), the bag (47 ms), and building each enemy's figure (3 to 8 ms each) as you run past them. Reopening any of these costs under 6 ms (the bot reports only frames over 6 ms). Whether the 166 and 276 ms worst frames on your machine come from these or from first-use shader compiles (which this software renderer cannot time like a real GPU) only your hardware can settle. No fixes are proposed here.

**Is the engine the limit?** Not for memory, and not for this stutter: both are caused by what the game does, and the engine floor is small beside it. What I cannot say from here is real frame times, real GPU memory and real download speed.

## 1. Memory by spot

How each category was read, and what it includes:

| Category | Read how | Includes | Does not include |
|---|---|---|---|
| Wasm heap, committed | `WebAssembly.Memory.buffer.byteLength`, page side | all engine and game memory the engine allocates | JavaScript objects, decoded audio, browser buffers, the engine's compiled code |
| Wasm heap, in use | dlmalloc bytes-in-use read from inside the module (same reader as `tools/check.js`) | live allocations only | free space inside the heap |
| Textures | Godot monitor `RENDER_TEXTURE_MEM_USED` | textures and render targets Godot created | anything the browser or GL driver adds |
| Video total | Godot monitor `RENDER_VIDEO_MEM_USED` | textures plus buffers | same |
| Mesh + index buffers | Godot monitor `RENDER_BUFFER_MEM_USED` | vertex and index buffers | uniform buffers |
| Draws, prims, nodes | Godot `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `..._PRIMITIVES_IN_FRAME`, `OBJECT_NODE_COUNT` | one frame | |
| Renderer Pss | Linux `/proc/PID/smaps_rollup` of the Chromium renderer process | everything that process holds, including software GL | **not comparable to a real GPU**: here the "GPU" is software (SwiftShader), so GL surfaces are in ordinary RAM |
| Audio, live | every decoded `AudioBuffer` held by a `WeakRef`, counted after forced garbage collection | buffers still alive | |

The page-side tally of GL texture creation calls (`tex (GL)` in the CSV) comes out 8 to 15 MB higher than Godot's monitor; the buffer tally matches Godot's within 0.1 MB. I use Godot's own monitor and keep both in `docs/audit/memory_matrix.csv`. "Wasm code" (the 41.7 MB of engine, compiled by the browser) is not in any row. All rows: **measured**, one run each (a single pass, as instructed). Repeat spread was not measured; the one cell I happened to read twice (Hearthvale, Full, 817x645) differed by 0.6 MB in heap in use and 0.0 MB in textures. One Safe 1080p land duel shows the heap grown one more step (committed 95.8 MB instead of 79.8; in use 70.7), so a duel can sit above the 80 MB level.

Spots: title is the village land (the world is built before the title shows); Hearthvale is the village; the tower and the duels are as seeded by the audit bot (tower tier 1 from a seeded save; land duel in Greywood; arena duel through `--golden=duel-hud`).

### 1a. Full quality, 1920x1080 at device scale 1 (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 57.8 | 79.8 | 30.2 | 33.6 | 3.5 | 368 | 125k | 1006 | 298 |
| Hearthvale (village) | 60.4 | 79.8 | 31.6 | 35.1 | 3.5 | 579 | 163k | 1266 | 289 |
| Meadows | 58.5 | 79.8 | 30.1 | 33.7 | 3.6 | 512 | 150k | 1077 | 294 |
| Greywood (forest) | 60.0 | 79.8 | 29.8 | 32.5 | 2.7 | 467 | 118k | 1296 | 337 |
| Mirefen (marsh) | 57.9 | 79.8 | 29.8 | 32.4 | 2.6 | 473 | 111k | 917 | 278 |
| The Scar (quarry) | 57.7 | 79.8 | 30.1 | 32.8 | 2.7 | 624 | 118k | 879 | 288 |
| Old Ruins | 58.3 | 79.8 | 30.1 | 33.2 | 3.1 | 538 | 135k | 1041 | 298 |
| Ashlands | 58.8 | 79.8 | 30.1 | 33.3 | 3.2 | 455 | 96k | 1132 | 302 |
| Tower tier 1 | 51.9 | 79.8 | 22.3 | 24.5 | 2.3 | 492 | 157k | 310 | 292 |
| Duel in land | 66.1 | 79.8 | 35.9 | 38.8 | 2.8 | 490 | 118k | 1383 | 342 |
| Duel in tower | 57.4 | 79.8 | 28.2 | 31.0 | 2.8 | 539 | 150k | 335 | 296 |
| Duel in arena | 55.4 | 79.8 | 26.7 | 28.6 | 1.9 | 235 | 56k | 149 | 326 |

The seven regions differ by under 6 percent in textures and in heap in use. Draw calls differ more (455 in the Ashlands to 624 at The Scar), so all seven regions were measured rather than three.

### 1b. Full quality, 817x645 at scale 1 (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 56.3 | 79.8 | 16.7 | 20.2 | 3.5 | 354 | 114k | 1006 | 315 |
| Hearthvale (village) | 55.2 | 79.8 | 13.7 | 17.2 | 3.5 | 424 | 112k | 1266 | 296 |
| Greywood (forest) | 55.0 | 79.8 | 13.0 | 15.8 | 2.7 | 308 | 78k | 1296 | 300 |
| Ashlands | 54.3 | 79.8 | 13.4 | 16.6 | 3.2 | 438 | 88k | 1132 | 324 |
| Tower tier 1 | 50.4 | 79.8 | 8.9 | 11.0 | 2.1 | 480 | 143k | 310 | 295 |
| Duel in land | 57.8 | 79.8 | 14.8 | 17.7 | 2.8 | 331 | 76k | 1383 | 326 |

### 1c. Safe quality, 817x645 at scale 1 (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 56.2 | 79.8 | 13.4 | 16.3 | 3.0 | 185 | 62k | 1006 | 319 |
| Hearthvale (village) | 55.0 | 79.8 | 10.4 | 13.4 | 3.0 | 266 | 60k | 1266 | 303 |
| Meadows | 53.8 | 79.8 | 10.0 | 13.0 | 3.0 | 327 | 82k | 1077 | 304 |
| Greywood (forest) | 54.8 | 79.8 | 10.0 | 12.7 | 2.7 | 246 | 57k | 1296 | 294 |
| Mirefen (marsh) | 53.2 | 79.8 | 10.0 | 12.6 | 2.6 | 331 | 72k | 917 | 290 |
| The Scar (quarry) | 53.0 | 79.8 | 10.0 | 12.6 | 2.5 | 308 | 52k | 879 | 285 |
| Old Ruins | 53.6 | 79.8 | 10.0 | 12.7 | 2.6 | 320 | 66k | 1041 | 291 |
| Ashlands | 54.1 | 79.8 | 10.0 | 12.7 | 2.7 | 254 | 43k | 1132 | 303 |
| Tower tier 1 | 50.4 | 79.8 | 8.9 | 11.2 | 2.3 | 235 | 69k | 310 | 293 |
| Duel in land | 58.6 | 79.8 | 13.5 | 16.2 | 2.8 | 209 | 37k | 1383 | 276 |
| Duel in tower | 52.1 | 79.8 | 10.5 | 13.3 | 2.8 | 210 | 45k | 335 | 285 |
| Duel in arena | 50.9 | 79.8 | 9.8 | 11.9 | 2.0 | 152 | 28k | 149 | 313 |

### 1d. Safe quality, 1920x1080 (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 57.6 | 79.8 | 26.8 | 29.8 | 3.0 | 195 | 71k | 1006 | 274 |
| Hearthvale (village) | 60.2 | 79.8 | 28.3 | 31.2 | 3.0 | 320 | 79k | 1266 | 276 |
| Greywood (forest) | 59.3 | 79.8 | 26.8 | 29.4 | 2.7 | 295 | 68k | 1296 | 283 |
| Ashlands | 58.6 | 79.8 | 26.8 | 29.5 | 2.7 | 267 | 44k | 1132 | 293 |
| Tower tier 1 | 51.9 | 79.8 | 22.3 | 24.4 | 2.1 | 239 | 74k | 310 | 270 |
| Duel in land | 70.7 | 95.8 | 39.4 | 42.2 | 2.8 | 263 | 52k | 1383 | 324 |

### 1e. Phone profile, 844x390 at device scale 3 (the page caps the ratio at 2, so the canvas is 1688x780), Full quality (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 57.1 | 79.8 | 25.3 | 28.8 | 3.5 | 424 | 143k | 1006 | 294 |
| Hearthvale (village) | 59.7 | 79.8 | 26.8 | 30.3 | 3.5 | 530 | 150k | 1266 | 312 |
| Greywood (forest) | 58.8 | 79.8 | 25.0 | 27.7 | 2.7 | 512 | 130k | 1296 | 301 |
| Ashlands | 58.1 | 79.8 | 25.3 | 28.5 | 3.2 | 463 | 108k | 1132 | 319 |
| Tower tier 1 | 51.2 | 79.8 | 17.5 | 19.8 | 2.3 | 494 | 165k | 310 | 289 |
| Duel in land | 61.3 | 79.8 | 26.8 | 29.7 | 2.8 | 545 | 135k | 1383 | 311 |
| Duel in arena | 50.9 | 79.8 | 17.6 | 19.6 | 2.0 | 237 | 56k | 149 | 327 |

### 1f. Phone profile, Safe quality (measured)

| Spot | wasm heap (in use) | heap committed | textures | video total | mesh+index buffers | draws | prims | nodes | renderer Pss |
|---|---|---|---|---|---|---|---|---|---|
| Title (village land) | 56.1 | 79.8 | 11.3 | 14.3 | 3.0 | 247 | 84k | 1006 | 304 |
| Hearthvale (village) | 55.0 | 79.8 | 8.4 | 11.4 | 3.0 | 360 | 89k | 1266 | 292 |
| Greywood (forest) | 54.8 | 79.8 | 8.0 | 10.7 | 2.7 | 307 | 69k | 1296 | 272 |
| Duel in land | 57.1 | 79.8 | 9.8 | 12.6 | 2.8 | 274 | 56k | 1383 | 277 |

Not taken: the arena at Full 817x645, Safe 1080p and Safe phone (the first attempts stopped before the duel was ready and those numbers were discarded; the arena was re-run for Full 1080p, Full phone and Safe 817x645 only).

### 1g. Engine alone and in steps (measured)

Same engine files (`part0-2.wasm`, `index.js`), different packs (`tools/audit/site.py`): `empty` is `project.godot` plus one empty scene; `tuned` is the cheapest 3D scene with this game's settings (a camera, a sky, a shadowed light, MSAA off, the 3D render scale of `quality.gd`, shadow atlas 1024); `scripts` is this game's `project.godot` with its two autoloads and all 49 release scripts compiled, nothing built; `title` is the game with the village built (table 1a).

| Step | Window | Heap in use | Heap committed | Textures | Video | Notes |
|---|---|---|---|---|---|---|
| Empty project (one empty scene) | any | 15.9 | 32.0 | not readable (no script) | not readable | GL textures tallied page side: 6.1 at 817x645, 23.8 at 1080p |
| `tuned` 3D scene, game settings | 817x645 | 14.6 | 32.0 | 7.8 | 8.4 | Godot monitors, read at idle (the draw monitor read 0 at that moment and is not interpreted) |
| `tuned` 3D scene, game settings | 1920x1080 | 14.6 | 32.0 | 19.5 | 20.1 | same |
| Game, all scripts loaded, nothing built | 817x645 | 42.9 | 66.5 | 3.7 | 4.3 | 49 scripts and 2 autoloads |
| Game, all scripts loaded, nothing built | 1920x1080 | 42.9 | 66.5 | 14.0 | 14.6 | |
| Game at title (village built), Full | 817x645 | 56.3 | 79.8 | 16.7 | 20.2 | table 1b |
| Game at title (village built), Full | 1920x1080 | 57.8 | 79.8 | 30.2 | 33.6 | table 1a |

Reading the steps (derived): in the heap, the engine itself is 15.9 MB in use; loading the scripts and autoloads adds 27.0 MB; building the village adds a further 13 to 15 MB; the committed heap is 80 MB once grown and never shrinks. In textures at 1080p, a bare 3D scene with the game's settings already holds 19.5 MB; the game adds about 10 MB (ground and tree textures, reflection and sky maps, HUD), most of the rest is screen-sized surfaces. At 817x645 the same floor is 7.8 MB and the game adds about 9 MB. In the page-side GL tally at 1080p there are three screen-sized surfaces of 7.9 MB each (1920x1080: colour, a second colour and depth) and two of 2.8 MB (the scaled 3D target, 1137x640); they exist in an empty 3D project too. The mesh and index buffers total 1.6 to 3.5 MB, meshes are not a memory problem.

Audio (measured once, village, Full, 817x645, after forced collection): the game holds two decoded music buffers of 12 s each, 4 MB each as raw stereo samples, 8.1 MB live (12.1 MB were decoded in total during the run). The `audio_bytes` column in the CSV for the other cells is cumulative decoded bytes, not live memory, and should not be read as memory.

## 2. Drawing cost (measured)

Full quality, 1920x1080. The shadow pass share is measured by switching the directional light's shadow off and reading the difference (draws, objects and primitives in the same frame). In Safe quality shadows are already off (shadow share 0). The 3D render scale is about 0.59 at 1080p and 0.99 at 817x645, so fill cost differs greatly by window; draws and primitives do not.

| Spot | draws | of them shadow pass | prims | of them shadow pass | objects | nodes |
|---|---|---|---|---|---|---|
| Title (village land) | 368 | 174 (47%) | 125k | 40k (32%) | 469 | 1006 |
| Hearthvale (village) | 579 | 225 (39%) | 163k | 63k (39%) | 775 | 1266 |
| Meadows | 512 | 147 (29%) | 150k | 44k (29%) | 642 | 1077 |
| Greywood (forest) | 467 | 172 (37%) | 118k | 50k (43%) | 605 | 1296 |
| Mirefen (marsh) | 473 | 104 (22%) | 111k | 29k (26%) | 615 | 917 |
| The Scar (quarry) | 624 | 224 (36%) | 118k | 48k (41%) | 800 | 879 |
| Old Ruins | 538 | 199 (37%) | 135k | 47k (35%) | 766 | 1041 |
| Ashlands | 455 | 188 (41%) | 96k | 42k (44%) | 583 | 1132 |
| Tower tier 1 | 492 | 253 (51%) | 157k | 83k (53%) | 572 | 310 |
| Duel in land | 490 | 229 (47%) | 118k | 66k (56%) | 607 | 1383 |
| Duel in tower | 539 | 251 (47%) | 150k | 79k (53%) | 601 | 335 |
| Duel in arena | 235 | 78 (33%) | 56k | 27k (47%) | 301 | 149 |

So the shadow pass is a third to a half of the draws and of the triangles in every spot (the tower and the duels at the high end), and Safe quality removes it: Hearthvale 579 to 320 draws and 163k to 79k primitives at 1080p. Safe barely changes memory (table 1d against 1a). What each frame costs on a real GPU was not measured.

## 3. Download and load

### 3a. What is fetched (measured sizes, host behaviour not known)

Sizes of each file as stored (raw), gzip level 6 and brotli level 11 of the same bytes (`tools/audit/pack_report.js`, `docs/audit/memory_download.csv`). What the live host actually sends could not be checked from here; the repo's `.nojekyll` and root layout point to GitHub Pages, and the pack is named `.wasm` so the host serves it, but whether Pages compresses `application/wasm` or offers brotli is not verified. Treat the compressed columns as what a host *could* send.

| File | Raw MB | gzip MB | brotli MB |
|---|---|---|---|
| `index.html` | 0.01 | 0.00 | 0.00 |
| `index.js` | 0.30 | 0.08 | 0.07 |
| `index.png` | 0.02 | 0.02 | 0.02 |
| `part0.wasm` | 15.00 | 3.30 | 2.20 |
| `part1.wasm` | 15.00 | 2.63 | 1.58 |
| `part2.wasm` | 11.67 | 3.15 | 2.33 |
| audio worklets (2 files) | 0.01 | 0.00 | 0.00 |
| `game_23d1a2c7cf.wasm` (the pack) | 3.68 | 3.16 | 3.14 |
| **Total, 9 files** | **45.70** | **12.34** | **9.33** |

Inside the pack (raw): textures 2.75 MB (mostly the two ground textures, 1.3 and 1.1 MB, the tree sheet 0.24 MB and the ripple 0.12 MB; they do not compress further), scripts 0.71 MB (0.23 MB gzip), audio 0.18 MB, font 0.02 MB, the rest under 0.03 MB. Derived transfer time of the whole first visit at 10 Mbit/s: 38 s raw, 10 s gzip, 8 s brotli; at 50 Mbit/s: 7.7 s, 2.1 s, 1.6 s. A returning player after an update only needs the pack: 3.7 MB raw, 3.2 MB compressed (derived).

### 3b. Cold-load split (measured, 3 runs each, no other browser running)

Headless Chromium on a 4-core machine, software GL, a local server (so network time is about zero: use the "Download" section above for that). Times in ms from navigation start. Read the proportions, not the seconds: a desktop will be faster at the scripts and slower on nothing here.

| Event | Empty project | Game scripts only | Game (release pack) |
|---|---|---|---|
| Engine and pack fetched (local) | 218 to 234 | 284 to 470 | 213 to 673 |
| Wasm compiled and instantiated | 211 to 223 | 214 to 241 | 197 to 209 |
| Engine banner ("Godot Engine") | 638 to 656 | 707 to 799 | 637 to 1015 |
| GL up | 893 to 951 | 948 to 1069 | 870 to 1244 |
| Game's first line (autoloads compiled, project settings read) | none | 1789 to 1961 | 2112 to 2502 |
| First frame with the world built (first PERFLOG) | none | 2397 to 2669 | 2691 to 3126 |
| "terrain frame" of that first all-at-once build, script time | none | none | 314 to 358 |
| Script compile of all 49 scripts (engine clock) | none | 597 to 695 | included above |

Shares of the game's load (medians, derived): about 0.9 s (32 percent) for the engine to download, compile and bring GL up; about 1.25 s (45 percent) from there to the first game line, which is where the project settings, the pack's index and the scripts are loaded (the scripts alone take 0.6 to 0.7 s, about 22 percent of the whole); about 0.65 s (23 percent) to build the 25-chunk world and draw the first frame. After that the title is steady. Tapping to start is cheap (it sets a flag and saves; the first frames after it are slow here only because of software rendering). The empty project reaches GL in the same 0.9 s, so the engine's own start is the first third and is the same for any Godot web game.

## 4. The "terrain frame" stutter (diagnosis; no fixes)

Source: `game/scripts/overworld_terrain.gd`, `_update_chunks()`. Measured with the audit bot in headless Chromium at a 320x180 window (so drawing is cheap) and read as *script time* in ms (the CPU part, which is the same kind of cost on your machine; this machine is about 2x slower than yours by the ratio of the load-time "terrain frame" here, 275 to 358 ms, to your 143 and 156 ms).

**What `_update_chunks` does.** Each frame it queues the 5x5 chunks (`LOAD_R = 2`, 40 m each) around the hero that are not built, sorts them nearest first, and builds from the queue with a time budget of `BUDGET_USEC = 3000` (3 ms), then frees chunks farther than 3 out. A chunk is built in steps (ground, rows, houses, places, batch, water). It logs a "terrain frame" mark whenever the call itself took more than 0.5 ms.

**Why the 3 ms budget does not hold.** Three places in the code ignore it:

1. `build_all = true` removes the budget altogether: `urgent := build_all or ...`, then `_run_job(0)` (no deadline) for every chunk, and the loop does not stop (`if not build_all and ... break`). Everything missing in the 5x5 area is built and `_collect_ents` is run in that one frame. All 25 chunks at 2 to 5 ms each, the village chunk at 23 to 33 ms (houses and the trader, elder and alchemist places), plus freeing and entity collection, gave 275 to 358 ms here (one earlier run under heavy machine load 418 ms). This is your 143 and 156 ms.
2. Any chunk in the hero's own ring (within one chunk of the hero) is `urgent` and also runs with no deadline, because obstacles are needed there. Normally ring 2 has been built in advance, so this applies only if the hero outruns the builder or arrives by a jump.
3. Even with the budget, `_run_job` always runs at least one whole step before it looks at the clock, and a step can cost far more than 3 ms: measured slow steps of 3.3 to 13.1 ms (the trader place) in the village.

**When `build_all` fires in normal play (from the code).** `overworld.gd` line 194 at land load; `overworld_travel.gd` `_jump()` on fast travel (twice if the arrival point is blocked); `overworld_hero.gd` `settle_position()` whenever the hero is placed in land that is not built yet (after a duel ends, a lost duel's respawn at the start point, the stones, a load) and the Unstuck button. Ordinary running calls `_update_chunks()` with the default, budgeted path.

**One traced walk across chunk boundaries (measured).** The bot sprints (stick 1.0, 12.5 m/s) along the north-east road from (126, -14), with enemies set not to chase so no duel starts, in the paced mode that advances game time at 60 steps per second whatever the frame costs here. It crossed two chunk borders (x = 120, chunk 3 to 2, then z = 0, chunk -1 to 0) before the hero came to a stop against scenery (the rest of the planned 160 m each way was not walked; an audio-API error of the headless browser ended the run at 335 s). At the first border the terrain call ran in 13 consecutive frames at 0.9 to 11.3 ms (mostly 3 to 4 ms, then 9.4, 11.3 and 7.7), about 62 ms in all over 1.4 s of walking; at the second, 9 frames at 2.7 to 7.9 ms, about 41 ms in all. Ten chunk builds were logged in the walk, the largest 28.9 ms (the village chunk). This is the budget doing its job for ring 2, and its limit: each frame is the budget plus one whole step. Scaled to your machine (about half) that is 1 to 5 ms of terrain work per frame, no long frame. So the long frames of the first kind are not caused by walking or running at the new speeds in open land.

**Why the readout looks like a recurring stutter.** `perf.gd` keeps the last 4 marks of 8 ms or more (`MARK_KEEP = 4`, `MARK_MIN_USEC = 8000`) with no age. After a single load-time build-all the "terrain frame 143 ms" entry stays on screen until four later marks replace it, and because ordinary frames produce few marks of 8 ms or more, it can stay for the whole session. Two such entries (143 and 156) would fit two build-all calls in a session, for example the load and one arrival or respawn. Chunk builds of 8 to 18 ms on your screen are the heavier chunks (the village, forest edge with many places) or a chunk that landed on a long step.

### Other long-frame sources (measured at 320x180, script time unless said otherwise)

| Source | Measured cost | Repeats? | How measured |
|---|---|---|---|
| Build-all at load, travel arrival, respawn | 275 to 358 ms | each time | 7 runs |
| Crossing a chunk border running | 2.7 to 11.3 ms per frame over about 9 frames | each border | traced walk above |
| Village chunk build | 23 to 33 ms (other regions 2 to 5 ms) | each time it is built | micro-timing, 2 passes each |
| First open of the map (`Overworld.build_map`) | 134 ms by itself, 157 ms in the frame | first time only (0 on reopen) | micro and screens runs |
| First open of the shop | 101 ms | first time only | screens run |
| First open of the crafting screen | 134 ms (7.5 ms on reopen) | mostly first time | screens run |
| First open of the bag, skills, perks, quests, players | 47, 35, 18, 18, 14 ms | first time only | screens run |
| Enemy figure built when one comes within 60 m | 3.4 to 7.6 ms each | each enemy, each time it comes into range | micro; one frame in the walk showed 12 ms |
| Hero figure build | 2.9 to 5.4 ms | once per build of the hero | micro |
| Periodic or manual save (`Run.save`) | 0.1 to 0.4 ms on a 1 KB save | every few seconds | micro; a real late-game save is larger, not measured |
| First use of a shader (program link) | about 35 to 50 ms per link here (11 links 398 ms, 5 links 250 ms, in single frames) | once per material per session | page-side GL timing; software GL, **not representative of a real driver** |

Not measured: duel start (the figures, `Duel`, sound pool, HUD, first-use shaders), the character-creation screen, tower floor entry, fast-travel arrival with shaders, and a long-run steady state. Duel start builds a duel scene, two figures and a HUD in one go (from the code), so it is the likeliest of the unmeasured ones to be long; your worst frames of 166 to 276 ms are probably first-use events like those above, but that is an inference, not a measurement.

## 5. What only real hardware can settle

- Real frame times and whether those first-use costs and the build-all call (143 to 156 ms) are seen as stalls: needs the owner's desktop with `?perf=1` and a note of what was happening at each mark.
- Real GPU memory: here the GL is software; "video" numbers are Godot's own accounting, and process memory is not comparable.
- Shader compilation stalls: a real driver's link time and its on-disk cache cannot be reproduced.
- Real download speed and whether the host gzips or brotli-compresses `.wasm`: check the response headers of the live site.
- Anything on a phone (not requested).

## 6. Method, limits and what was not measured

- **Machine and browser:** headless Chromium (the Playwright build) with software GL (SwiftShader) on a shared 4-core Linux machine. For the load split and stutter traces no other browser was running (checked with `pgrep -c -f chrom`); some earlier matrix cells were taken while other lanes were working: memory, draw call and size numbers are unaffected, time numbers are. The first stutter run (`tiny-r1` in `perf_stutter_events.csv`, `idle` and `zigzag` events only) was under heavy load (load average 6 to 7) and is kept for the record only.
- **Scratch packs:** every game cell runs the *bot site*: the release pack with `scripts/soak_bot.gd` replaced by `tools/audit/audit_bot.gd` (the game's own `--soak=` hook attaches it). It adds a few nodes and a small timing hook but nothing that allocates textures or meshes. Counts of the `title` and `village` cells come from that pack, not from the committed pack. The scratch packs, built by `tools/audit/site.py`, are not in the repo.
- **Window sizes:** headless Chromium resizes the window, so 817x645 and 1920x1080 are the canvas sizes; the phone profile is 844x390 at device scale 3 (capped to 2 by the page).
- **Stutter at 320x180:** software drawing takes about 100 ms per frame at 817x645, so the stutter traces use a 320x180 window and the "paced" mode; the bot's time scale keeps game time at 60 steps per second, so a frame still advances 16.7 ms of walking whatever it takes here.
- **Draws and primitives** are single-frame monitor readings and vary frame to frame (Hearthvale Full read 579 draws at 1080p and 424 at 817x645; the reason was not isolated).
- **Not measured:** host compression and real download time; repeats of the memory cells (one pass, as instructed); duel start, character creation, tower entry and long-run costs in the stutter traces; live audio in cells other than one; the arena in Safe at 1080p and phone; real GPU anything. The planned sprint of 160 m each way ended early because the hero came to a stop against scenery (the bot has no path-finding), so only two chunk borders were traced.
- **Looked like bugs, not investigated:** (1) the bot walking straight north on the road from the start point stops at z of about 23 (x = 0 and x = 19), as if blocked by something in the village centre; (2) the audio engine occasionally throws `Cannot read properties of null (reading 'currentTime')` in headless runs (twice in about 100 cells), which could be the headless audio context only; (3) the perf readout's marks have no age (above).

## Files

`docs/audit/memory_matrix.csv` (all cells, all columns), `memory_floor.csv` (engine floor monitors), `memory_download.csv` (sizes and the pack), `perf_load.csv` (cold-load timings), `perf_stutter_events.csv` and `perf_stutter_frames.csv` (events and worst frames of the traces). Tools: `tools/audit/` (`site.py`, `audit_bot.gd`, `memory_matrix.js`, `stutter.js`, `load_split.js`, `pack_report.js`, `floor.js`, `tables.py`, `lib.js`).
