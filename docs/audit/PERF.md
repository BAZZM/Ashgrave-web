# Memory and performance audit (Stage 0)

Lane A1, 3 Dec 2026. Build: `dev` at 81eceaa (Build 20 plus R1/R2 behind a flag and the strike-trail fix), engine
the stock Godot 4.4.1 web build (no threads) in `part0-2.wasm`, checked byte for byte against the official
`web_nothreads_release` template. Everything was measured in headless Chromium with software WebGL (SwiftShader) on
a 4-CPU machine with no GPU; another lane may have used the CPU at the same time. No phone was measured (phone
testing is off, `docs/DECISIONS.md` 3 Dec), so every phone figure here is a desktop browser told to be a phone-shaped
window, and phone headroom stays an estimate.

How to re-run everything (about 40 minutes): `tools/audit/perf_all.sh OUTDIR` (needs `cd tools && npm ci` once), then
`python3 tools/audit/perf_report.py survey|idle|load|sizes OUTDIR/*.json` for the tables below. The pieces:

| Tool | What it does |
|---|---|
| `tools/audit/perf_survey.js survey` | Plays the page with `--soak=survey` (a debug mode added to `soak_bot.gd`, off without that arg) which stops at the title, in Hearthvale and in each of the six land biomes, 6 game seconds into a wild duel in the Meadows, in the tower (tier 2) and 6 s into a pack duel there, and prints the Godot monitors (draws, objects and primitives averaged over 8 frames). At each stop the page side adds: wasm memory size and dlmalloc's own in-use figure (the `mused` method of `check.js perf-soak`), the JS heap after a forced GC, the WebAudio buffers the engine made (hooked at `createBuffer`; live bytes after GC), the WebGL allocations the engine asked for (hooked at every `texImage*`/`texStorage*`/`bufferData`/`renderbufferStorage*`, per object, freed on delete), and from `/proc` the Pss of Chromium's renderer, GPU and browser processes, with the renderer split by mapping |
| `perf_survey.js idle` | The same page-side figures for any page left to settle (the baselines below) |
| `perf_survey.js load` | Cold load as a player gets it: fresh profile, empty cache, plain page, no args; time to the engine's "ready" (index.html drops its status overlay when `startGame` resolves: wasm compiled, pack mounted, main scene built) and to 3 frames after it; each file's fetch |
| `tools/audit/stage_site.py` | A copy of the site in a scratch folder (never the repo) with another engine and/or another pack: the game, or the two baselines (`empty`: project.godot with the game's settings and a main scene holding one Node with a 20-line script that prints the monitors; `mesh`: the same plus a Camera3D, a DirectionalLight3D with shadows and one BoxMesh). No editor needed: the engine loads a text `.tscn` and `.gd` from the pack |
| `tools/audit/get_templates.py` | Fetches one web template (`web_nothreads_release.zip`) out of a release's 1.2 GB `.tpz` by HTTP range requests (about 10 MB) |

"MB" is 1,048,576 bytes throughout. Godot's monitors: `tex` = `RENDER_TEXTURE_MEM_USED`, `buf` = `RENDER_BUFFER_MEM_USED`,
video = their sum. "GL" columns are what the page asked WebGL for, which includes things Godot does not count (its
shadow atlases, for one). "Canvas buf" is an estimate: the page's drawing buffer, 4 bytes colour and 4 depth/stencil a
pixel, plus 4 for the compositor's copy.

## 1. Download size

Every file the page fetches (`perf_survey.js sizes`), MB. GitHub Pages serves gzip to browsers that ask for it,
and the pack is named `.wasm` so it gets `application/wasm`; Pages does not serve brotli, so that column is what a
host with brotli would give. Not checked against the live site from here (the proxy blocks `*.github.io`): open the
browser's network panel on the live game to confirm that `part*.wasm` arrive gzip-encoded.

| file | raw | gzip -6 | brotli -11 |
|---|---|---|---|
| index.html | 0.01 | 0.00 | 0.00 |
| index.js (engine loader) | 0.30 | 0.08 | 0.07 |
| index.png (splash) | 0.02 | 0.02 | 0.02 |
| two audio worklets | 0.01 | 0.00 | 0.00 |
| part0-2.wasm (the 4.4.1 engine) | 41.67 | 9.08 | 6.14 |
| game_<hash>.wasm (the pack: scripts, scenes, sounds, font, ground/water/tree textures) | 3.69 | 3.16 | 3.11 |
| **total** | **45.70** | **12.34** | **9.34** |

The engine is 91% of the raw bytes and 74% of the gzip bytes. The pack hardly compresses (its textures are already
compressed images); its 3.7 MB are what the game itself adds. At a steady 20 Mbit/s the gzip total takes about
5 s to arrive, the raw total about 19 s; a repeat visit takes it from the browser cache (the pack is fetched with
`no-cache`, so it is revalidated, not re-downloaded, unless it changed).

## 2. Load time to the title

Cold load, fresh profile and empty cache, plain page (no bot), served from localhost so the network takes about
0.35 s; n = 3, 817x645 at dpr 1. "Ready" is when index.html removes its status overlay (`startGame` resolved: the wasm
is compiled, the pack mounted, the autoloads and the main scene built); "first frames" is 3 animation frames later,
which here includes compiling the first shaders under software GL.

| page | ready, median (runs) | first frames, median |
|---|---|---|
| the game, 4.4.1 | **6.6 s** (5.8, 6.6, 6.9) | **12.2 s** (12.0, 12.2, 12.7) |
| empty project, same engine | 1.6 s (1.7, 1.6, 1.5) | 1.8 s |

So about 1.5 s of the 6.6 s is the engine (download from localhost, wasm compile, start) and about 5 s is the game's
own start-up: the Online and Perf autoloads, and the overworld scene building its world in GDScript at
`_ready`; the next 5.6 s to the first drawn frames are shader compiles and the first frames of a large scene on a CPU
renderer. On a real GPU the second part shrinks a lot (no measurement here); the first part is CPU work and will be
of the same order on a desktop and slower on a phone. A real visit adds the download (section 1). Timing ran with
nothing else measuring at the same time, but another lane's browser may have been running.

## 3. Steady-state memory by phase (4.4.1, the current build)

One survey run plays: title, then standing 6 game seconds in Hearthvale and in each of the six land biomes (one
spot per biome, the same spots each run), a wild duel in the Meadows (read 6 s in), the tower at tier 2, and a pack
duel there (two foes, read 6 s in). n = 2 for each size and quality; the tables give the median, MB. The phases run
in order in one session, so a phase also holds what earlier phases left behind (see the notes after the tables).
The full JSON is reproducible with `perf_all.sh`. In the 844x390 Full runs the bot was caught by a foe at the
Ashlands spot all three tries in both runs, so that row is missing; the Ashlands figures at the other sizes stand in.


#### 817x645@1, full (2 runs; median)

| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | 96 | 57.0 | 16.7 | 2.7 | 19.4 | 24.2 | 3.8 | 6.0 | 4.0 | 18.1 | 307 | 172 | 342 | 447 | 105k | 1006 |
| land-village | 96 | 60.8 | 19.0 | 2.7 | 21.7 | 26.2 | 3.8 | 6.0 | 4.0 | 18.4 | 317 | 180 | 424 | 624 | 112k | 1266 |
| land-meadow | 96 | 62.0 | 18.8 | 2.5 | 21.3 | 26.2 | 3.6 | 6.0 | 4.0 | 18.6 | 329 | 184 | 193 | 329 | 39k | 1452 |
| land-forest | 96 | 59.5 | 18.8 | 2.0 | 20.8 | 26.2 | 3.1 | 6.0 | 6.1 | 18.8 | 340 | 186 | 236 | 408 | 54k | 716 |
| land-marsh | 96 | 59.7 | 18.8 | 2.1 | 20.8 | 26.2 | 3.1 | 6.0 | 6.1 | 18.8 | 350 | 185 | 394 | 531 | 94k | 742 |
| land-quarry | 96 | 60.3 | 18.8 | 2.6 | 21.4 | 26.2 | 3.7 | 6.0 | 4.0 | 18.9 | 333 | 185 | 318 | 498 | 104k | 998 |
| land-ruins | 96 | 63.8 | 21.9 | 2.7 | 24.6 | 29.0 | 3.8 | 6.0 | 5.5 | 20.9 | 306 | 181 | 232 | 400 | 64k | 922 |
| land-ashlands | 96 | 63.1 | 22.4 | 2.4 | 24.8 | 29.5 | 3.5 | 6.0 | 9.5 | 21.3 | 312 | 181 | 148 | 307 | 25k | 561 |
| duel-solo | 96 | 65.9 | 22.5 | 2.6 | 25.1 | 29.6 | 3.7 | 6.0 | 9.9 | 22.1 | 312 | 181 | 552 | 613 | 126k | 1346 |
| tower | 96 | 53.3 | 12.2 | 2.6 | 14.8 | 20.5 | 3.7 | 6.0 | 7.5 | 21.8 | 303 | 184 | 576 | 713 | 166k | 368 |
| duel-pack | 96 | 57.6 | 16.3 | 2.6 | 19.0 | 23.9 | 3.7 | 6.0 | 8.0 | 22.0 | 312 | 186 | 320 | 416 | 64k | 393 |


#### 1920x1080@1, full (2 runs; median)

| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | 96 | 58.5 | 30.2 | 2.7 | 32.8 | 45.0 | 6.7 | 23.7 | 4.0 | 18.1 | 307 | 228 | 367 | 472 | 119k | 1006 |
| land-village | 96 | 67.6 | 38.6 | 2.7 | 41.3 | 52.3 | 6.7 | 23.7 | 4.0 | 18.4 | 323 | 249 | 471 | 671 | 134k | 1266 |
| land-meadow | 96 | 68.8 | 37.8 | 2.5 | 40.3 | 52.3 | 6.5 | 23.7 | 6.1 | 18.6 | 346 | 262 | 305 | 441 | 65k | 1452 |
| land-forest | 96 | 66.3 | 37.8 | 2.0 | 39.8 | 52.3 | 6.1 | 23.7 | 6.1 | 18.7 | 356 | 262 | 362 | 532 | 87k | 716 |
| land-marsh | 96 | 66.4 | 37.8 | 2.1 | 39.8 | 52.3 | 6.1 | 23.7 | 4.0 | 18.7 | 312 | 257 | 393 | 529 | 94k | 742 |
| land-quarry | 96 | 67.1 | 37.8 | 2.6 | 40.4 | 52.3 | 6.7 | 23.7 | 4.0 | 18.8 | 306 | 259 | 310 | 490 | 126k | 998 |
| land-ruins | 96 | 79.0 | 50.2 | 2.7 | 52.9 | 63.4 | 6.8 | 23.7 | 7.5 | 20.8 | 341 | 270 | 248 | 414 | 67k | 922 |
| land-ashlands | 96 | 77.7 | 50.1 | 2.4 | 52.5 | 63.5 | 6.4 | 23.7 | 7.5 | 21.2 | 324 | 269 | 160 | 315 | 28k | 561 |
| duel-solo | 96 | 80.5 | 50.2 | 2.6 | 52.8 | 63.5 | 6.7 | 23.7 | 7.5 | 21.4 | 328 | 273 | 668 | 724 | 152k | 1346 |
| tower | 96 | 54.8 | 25.6 | 2.6 | 28.2 | 41.3 | 6.6 | 23.7 | 7.5 | 21.8 | 339 | 255 | 586 | 723 | 175k | 368 |
| duel-pack | 96 | 65.8 | 37.7 | 2.6 | 40.3 | 51.6 | 6.7 | 23.7 | 5.5 | 21.9 | 336 | 263 | 511 | 609 | 120k | 393 |

#### 844x390@2, full (2 runs; median)

| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | 96 | 57.8 | 25.3 | 2.7 | 28.0 | 36.8 | 5.3 | 15.1 | 4.0 | 18.1 | 300 | 195 | 404 | 510 | 134k | 1006 |
| land-village | 96 | 66.1 | 33.0 | 2.7 | 35.7 | 43.3 | 5.3 | 15.1 | 4.0 | 18.4 | 315 | 214 | 516 | 716 | 146k | 1266 |
| land-meadow | 96 | 67.3 | 32.1 | 2.5 | 34.6 | 43.3 | 5.1 | 15.1 | 4.0 | 18.6 | 323 | 219 | 390 | 520 | 83k | 1452 |
| land-forest | 96 | 64.7 | 32.1 | 2.0 | 34.2 | 43.3 | 4.6 | 15.1 | 4.0 | 18.7 | 332 | 219 | 365 | 535 | 88k | 716 |
| land-marsh | 96 | 64.9 | 32.1 | 2.1 | 34.2 | 43.3 | 4.6 | 15.1 | 4.0 | 18.7 | 302 | 219 | 418 | 561 | 100k | 742 |
| land-quarry | 96 | 65.6 | 32.1 | 2.6 | 34.8 | 43.3 | 5.2 | 15.1 | 6.1 | 18.8 | 303 | 224 | 335 | 515 | 129k | 998 |
| land-ruins | 96 | 72.1 | 39.1 | 2.7 | 41.8 | 49.2 | 5.3 | 15.1 | 5.5 | 21.0 | 313 | 233 | 253 | 421 | 69k | 922 |
| duel-solo | 96 | 74.5 | 39.8 | 2.7 | 42.4 | 49.8 | 5.3 | 15.1 | 7.5 | 22.4 | 321 | 233 | 687 | 750 | 156k | 1442 |
| tower | 96 | 54.0 | 20.8 | 2.6 | 23.4 | 33.1 | 5.2 | 15.1 | 7.5 | 22.5 | 328 | 228 | 588 | 725 | 183k | 368 |
| duel-pack | 96 | 65.8 | 34.4 | 2.6 | 37.1 | 43.9 | 5.2 | 15.1 | 5.7 | 22.8 | 343 | 243 | 546 | 637 | 129k | 393 |

#### 817x645@1, safe (2 runs; median)

| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | 96 | 56.8 | 13.4 | 2.2 | 15.5 | 18.9 | 3.3 | 6.0 | 4.0 | 17.7 | 297 | 142 | 181 | 286 | 58k | 1006 |
| land-village | 96 | 60.6 | 15.7 | 2.2 | 17.9 | 20.9 | 3.3 | 6.0 | 4.0 | 18.0 | 310 | 146 | 266 | 466 | 60k | 1266 |
| land-meadow | 96 | 61.7 | 15.4 | 2.2 | 17.7 | 20.9 | 3.3 | 6.0 | 6.1 | 18.2 | 330 | 149 | 138 | 274 | 21k | 1452 |
| land-forest | 96 | 59.2 | 15.4 | 2.0 | 17.4 | 20.9 | 3.1 | 6.0 | 6.1 | 18.2 | 339 | 149 | 141 | 311 | 26k | 716 |
| land-marsh | 96 | 59.4 | 15.4 | 2.0 | 17.5 | 20.9 | 3.1 | 6.0 | 6.1 | 18.3 | 353 | 149 | 230 | 371 | 49k | 742 |
| land-quarry | 96 | 60.1 | 15.4 | 2.1 | 17.5 | 20.9 | 3.2 | 6.0 | 4.0 | 18.4 | 297 | 149 | 202 | 382 | 49k | 998 |
| land-ruins | 96 | 63.6 | 18.6 | 2.1 | 20.7 | 23.7 | 3.2 | 6.0 | 7.5 | 20.6 | 307 | 154 | 142 | 310 | 22k | 922 |
| land-ashlands | 96 | 63.4 | 19.6 | 2.1 | 21.7 | 24.7 | 3.2 | 6.0 | 5.5 | 21.1 | 318 | 156 | 100 | 258 | 13k | 561 |
| duel-solo | 96 | 66.2 | 19.7 | 2.2 | 21.8 | 24.7 | 3.3 | 6.0 | 6.2 | 21.5 | 312 | 157 | 387 | 448 | 89k | 1346 |
| tower | 96 | 53.0 | 8.9 | 2.6 | 11.5 | 15.2 | 3.7 | 6.0 | 5.5 | 21.2 | 310 | 152 | 284 | 421 | 79k | 368 |
| duel-pack | 96 | 57.6 | 13.2 | 2.6 | 15.9 | 18.7 | 3.7 | 6.0 | 5.8 | 22.0 | 318 | 155 | 189 | 280 | 32k | 393 |

#### 844x390@2, safe (2 runs; median)

| phase | wasm heap | malloc in use | Godot tex | Godot buf | Godot video | GL tex | GL buf+rb | canvas buf | audio | JS | renderer | GPU proc | draws | objects | prims | nodes |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | 96 | 56.8 | 11.3 | 2.2 | 13.5 | 17.4 | 3.7 | 8.5 | 4.0 | 17.7 | 295 | 143 | 216 | 321 | 75k | 1006 |
| land-village | 96 | 60.6 | 13.6 | 2.2 | 15.8 | 19.4 | 3.7 | 8.5 | 4.0 | 18.0 | 310 | 151 | 324 | 524 | 79k | 1266 |
| land-meadow | 96 | 61.8 | 13.4 | 2.2 | 15.7 | 19.4 | 3.7 | 8.5 | 6.1 | 18.2 | 323 | 154 | 244 | 377 | 45k | 1452 |
| land-forest | 96 | 59.3 | 13.4 | 2.0 | 15.4 | 19.4 | 3.5 | 8.5 | 6.1 | 18.2 | 337 | 154 | 206 | 376 | 43k | 716 |
| land-marsh | 96 | 59.5 | 13.4 | 2.0 | 15.4 | 19.4 | 3.5 | 8.5 | 6.1 | 18.3 | 353 | 154 | 243 | 386 | 53k | 742 |
| land-quarry | 96 | 60.1 | 13.4 | 2.1 | 15.5 | 19.4 | 3.6 | 8.5 | 4.0 | 18.3 | 328 | 155 | 236 | 416 | 61k | 998 |
| land-ruins | 96 | 63.6 | 16.4 | 2.1 | 18.5 | 22.1 | 3.6 | 8.5 | 9.5 | 20.4 | 303 | 163 | 147 | 315 | 23k | 922 |
| land-ashlands | 96 | 62.8 | 16.8 | 2.1 | 18.9 | 22.6 | 3.6 | 8.5 | 5.5 | 20.8 | 316 | 165 | 108 | 266 | 14k | 561 |
| duel-solo | 96 | 66.2 | 17.6 | 2.2 | 19.8 | 23.2 | 3.7 | 8.5 | 6.2 | 21.1 | 311 | 167 | 413 | 472 | 94k | 1346 |
| tower | 96 | 53.0 | 6.9 | 2.6 | 9.4 | 13.6 | 4.1 | 8.5 | 7.5 | 21.3 | 311 | 164 | 289 | 426 | 87k | 368 |
| duel-pack | 96 | 58.1 | 11.8 | 2.6 | 14.4 | 17.7 | 4.1 | 8.5 | 7.8 | 21.5 | 313 | 167 | 292 | 385 | 59k | 393 |


Reading the tables:

- **wasm heap** is the WebAssembly memory size, which only grows, in 16 MB steps; **malloc in use** is the bytes in
  live allocations inside it (dlmalloc, read as `check.js perf-soak` does). The plain page sits at 80 MB at the title
  (section 2); the survey crosses to 96 MB early and stays there. In use: 57 MB at the title, 60-66 MB on land and in a
  duel, 53-58 MB in the tower (the land is freed), up to 80 MB at 1920x1080 (the CPU side of window-sized render data
  grows with the window).
- **Godot tex/buf/video** are the engine's own monitors. **GL tex** is what the page asked WebGL for; it is 6-8 MB
  above Godot's figure in every phase because some engine textures are not in Godot's count: at Full three
  1024x1024 textures of 2 MB each (2 bytes a pixel: depth, so most likely the shadow maps; Safe keeps two of them),
  and the sky's radiance cubemap. An empty project with one shadowed light allocates a 4096x4096 shadow map of 32 MB
  that Godot's monitor does not show either (section 4); the game's smaller atlas is already a saving.
- **Window size is the biggest single lever on video memory.** Three window-sized RGBA8 render targets exist even in
  an empty project (2 MB each at 817x645, 7.9 MB each at 1920x1080), plus the 3D buffers at the game's 3D scale
  (about 640 rows: 1137x640 at 1920x1080), plus the browser's own drawing buffer (the "canvas buf" estimate: 6 MB at
  817x645, 24 MB at 1920x1080, 15 MB at the phone at dpr 2). Village, 817x645 against 1920x1080: Godot video 21.7 against
  41.3 MB, GL textures 26 against 52 MB, canvas 6 against 24 MB.
- **Biomes barely differ.** Within one size, Hearthvale and the first four biomes hold the same textures (the ground,
  water and tree grains are loaded once and kept: 18.8-19.0 MB at 817x645) and buffers move by 0.7 MB with the
  chunks in view. Draw calls do differ: 148 (Ashlands) to 424 (Hearthvale), primitives 25k to 112k at 817x645 Full.
  **The Old Ruins add about 3 MB of textures at 817x645 (11 more GL textures; 12 MB at 1920x1080, 7 MB at the phone)
  and they stay for the rest of the run**, through the Ashlands and the wild duel; they are freed only by the scene
  change into the tower. They scale with the window, so they are render targets, not art; which feature makes them
  was not identified here (no `screen_texture`, glow or SSAO in the scripts; worth a look in the ruins props and
  `overworld_sky.gd`).
- **Duels**: a wild duel adds about 0.3 MB of textures and 2-3 MB of malloc in use over the land it sits in, and
  roughly doubles the draw calls (552 at 817x645 Full). The tower holds the least (Godot video 14.8 MB at 817x645) and
  draws the most (576 draws, 166k primitives). A pack duel in the tower adds about 4 MB of textures and 4 MB in use.
- **Audio** (WebAudio buffers alive after a GC): 4.0 MB at the title is the ambience loop decoded to 32-bit float; with
  the effects played so far it is 4-10 MB. The 4.4.1 engine creates two AudioBuffers per sound it loads (one is
  temporary) and **one AudioWorkletNode per sound played** (149 nodes for 155 sounds in one survey run). Chromium frees
  them; WebKit does not (see `ENGINE_UPGRADE.md`, Godot PR 107948): on an iPhone each sound played leaks a node.
- **JS heap** (after a forced GC): 18 MB at the title, 22 MB after the tower; the engine's JS glue, the page script
  and the hooks of this survey. An empty project holds 8 MB.
- **Renderer process** (Pss of the tab's Chromium process: everything the page holds outside the GPU) is 300-350 MB in
  every phase and size: it moves in a sawtooth with the JS garbage collector (±30 MB between two readings of the same
  phase), not with the phase. Split by mapping (817x645, title): wasm memory resident 66 MB, the engine's wasm
  module bytes kept by V8 42 MB, compiled code 41 MB, other anonymous memory (V8 heaps, Blink, Skia, the allocator) 108-150 MB,
  file-backed (libraries, fonts) 24-30 MB.
- **GPU process** (software GL here, so it holds what a phone's GPU driver holds) is 172-186 MB at 817x645 Full,
  142-157 MB at Safe, 228-273 MB at 1920x1080.
- **Draw calls, objects, primitives, nodes**: in the tables. Safe roughly halves draws and primitives (no shadow
  pass) and saves 4-5 MB of textures (the shadow atlases, and the dpr cap of 1.5 at the phone size).

## 4. Engine overhead: an empty Godot 4.4.1 project on the same engine files

What any Godot 4.4.1 web page costs before the game adds anything (`stage_site.py --pack=empty|mesh`, then
`perf_survey.js idle`, 30 s to settle, n = 3 a size, medians). "empty" is the game's `project.godot` with a main
scene of one Node; "mesh" adds a Camera3D, a DirectionalLight3D with shadows and one BoxMesh. "blank" is an empty
HTML page in the same browser, for the browser's own floor. MB:

| page | size | wasm heap | malloc in use | Godot tex | Godot video | GL tex | GL buf+rb | canvas buf | JS | renderer | wasm mem (res.) | wasm bytes | code | other anon | files | GPU proc | draws |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| blank | 817x645@1 | - | - | - | - | 0 | 0 | 0 | 0.8 | 56 | - | - | - | 8.0 | 47.8 | 30 | - |
| blank | 1920x1080@1 | - | - | - | - | 0 | 0 | 0 | 0.8 | 55 | - | - | - | 8.0 | 46.8 | 36 | - |
| blank | 844x390@2 | - | - | - | - | 0 | 0 | 0 | 0.8 | 56 | - | - | - | 8.0 | 47.5 | 29 | - |
| empty | 817x645@1 | 32 | 14.1 | 3.7 | 4.3 | 6.1 | 1.7 | 6.0 | 8.0 | 265 | 17.3 | 41.7 | 35.5 | 131.5 | 39.4 | 63 | 0 |
| empty | 1920x1080@1 | 32 | 14.1 | 14.0 | 14.6 | 23.8 | 4.7 | 23.7 | 8.0 | 232 | 17.3 | 41.7 | 35.5 | 87.4 | 52.1 | 124 | 0 |
| empty | 844x390@2 | 32 | 14.1 | 8.9 | 9.6 | 15.2 | 3.2 | 15.1 | 8.0 | 245 | 17.3 | 41.7 | 35.5 | 103.4 | 48.1 | 88 | 0 |
| mesh | 817x645@1 | 32 | 16.6 | 10.7 | 11.3 | 38.1 | 9.8 | 6.0 | 8.3 | 246 | 18.0 | 41.7 | 37.0 | 82.1 | 66.7 | 135 | 5 |
| mesh | 1920x1080@1 | 32 | 16.6 | 41.7 | 42.3 | 55.8 | 36.3 | 23.7 | 8.2 | 263 | 18.0 | 41.7 | 36.8 | 87.9 | 78.4 | 240 | 5 |
| mesh | 844x390@2 | 32 | 16.6 | 26.5 | 27.1 | 47.2 | 23.3 | 15.1 | 8.2 | 301 | 18.0 | 41.7 | 36.9 | 132.2 | 72.2 | 185 | 5 |
| **the game, title** (section 3) | 817x645@1 | 96 | 57.0 | 16.7 | 19.4 | 24.2 | 3.8 | 6.0 | 18.1 | 307 | 66 | 42 | 41 | 108-150 | 24-30 | 172 | 342 |

(The game's renderer split is from the survey runs; its "other anon" and "files" moved between readings by the
amounts shown.)

What the engine costs by itself, against the game at the title (817x645, Full):

- **Download**: 9.2 of the 12.3 MB gzip (74%); 41.7 of 45.7 MB raw.
- **Start**: 1.6 of the 6.6 s to "ready" (section 2).
- **Renderer process**: 230-265 MB for an empty project, 175-210 MB above a blank page. The game at 300-350 MB adds
  40-100 MB to that. Fixed engine parts in it: 42 MB of wasm module bytes and 36 MB of compiled code, the same in every
  phase and size, plus about 17 MB of resident wasm memory and Chromium's own working memory for a WebGL page.
- **wasm memory**: the empty project stays at the initial 32 MB with 14 MB in use; the game is at 80-96 MB with 57-66 MB in
  use. So about 45-50 MB of the in-use figure is the game's (its nodes, scripts, meshes built in code, CPU copies of
  resources).
- **Video memory**: an empty project already has 4.3 MB of Godot video at 817x645 and 14.6 MB at 1920x1080 (window-sized
  render targets); the game's 19.4 and 32.8 MB at the title add 15-18 MB, of which the art is a small part.
- **GPU process**: 63 MB empty against 172 MB for the game at 817x645 (30 MB for a blank page).
- **JS heap**: 8 of 18 MB.

The mesh project is a warning more than a baseline. One shadowed light makes a 4096x4096 shadow map (32 MB in GL
textures; Godot's monitor does not count it), and at 1920x1080 it holds more Godot video (42 MB) than the whole game
at its title (33 MB). The 3D buffers are most likely the reason: the mesh project renders 3D at full window size,
while the game scales 3D down to about 640 rows in its own code. So the game's settings already save memory over
Godot's defaults.

## 5. For the owner: where the memory goes

In plain terms, for one tab with Ashgrave open at a laptop-sized window (817x645), on the current engine:

**Where the memory goes.** The tab costs about 300-350 MB of ordinary memory (Chromium's renderer process) and about
170-190 MB in the graphics process. A blank tab (an empty page in the same browser) costs about 56 and 30 MB. Of the gap:

| | Blank tab | Empty Godot project | Ashgrave (title to duels) | Of which the game itself |
|---|---|---|---|---|
| Ordinary memory (renderer) | 56 MB | 230-265 MB | 300-350 MB | about 40-100 MB |
| Graphics memory (GPU process) | 30 MB | 63 MB | 172-186 MB | about 110-120 MB |
| Download (gzip) | | 9.2 MB | 12.3 MB | 3.2 MB |
| Time to the title (cold, here) | | 1.6 s | 6.6 s | about 5 s |

- **Most of the ordinary memory is the engine, not the game.** An empty Godot project already takes about 175-210 MB
  above a blank tab: the browser keeps the engine's 42 MB of WebAssembly and about 36 MB of machine code compiled from
  it, plus the browser's own working memory for a page that size. The game adds 40-100 MB on top: its world, built in
  GDScript (wasm memory in use 57-66 MB against 14 MB for the empty project), 4-10 MB of decoded sound, and 10-14 MB
  more JavaScript heap.
- **Most of the graphics memory is the game, and most of that follows the window size.** Godot's own video figure is
  19-25 MB at 817x645 and 40-53 MB at 1920x1080 for the same scene. The art itself (ground, water and tree textures) is
  a few MB; the rest is render targets the size of the window (the 3D image, its depth and post buffers, the
  browser's drawing buffer), the shadow maps, and the GL implementation's own working memory.
- **Biomes cost about the same.** No land biome stands out except the Old Ruins (below). Duels add a little; the tower
  holds the least.

**How much could be removed, roughly:**

1. **Window-sized render targets: the biggest lever.** At 1920x1080 they are about 20 MB more Godot video and 18 MB more
   drawing buffer than at 817x645, and a phone at dpr 2 sits in between. Rendering 3D at a fixed lower internal
   resolution on big or high-dpr screens (the game already scales 3D to about 640 rows; Safe caps dpr at 1.5) would
   save 10-25 MB of graphics memory on large or sharp screens. Safe already saves 4-5 MB and halves draw calls.
2. **The Old Ruins' extra render targets: 3 MB at 817x645, 7 MB on a phone, 12 MB at 1920x1080**, kept for the rest of
   the outdoor session once the player has been there. The feature that makes them was not found; worth one look.
3. **Sound: 4-10 MB.** The ambience loop alone is 4 MB as decoded float audio; a shorter or mono loop halves that.
4. **Shadows**: about 6 MB of shadow maps at Full, and the shadow pass's draw calls; Safe already drops one map.
5. **The engine itself (about 175-210 MB of ordinary memory, 9 MB of download) cannot be reduced from the game's side.**
   Only a custom engine build with unused modules left out would shrink it, and that needs a Godot build toolchain not
   available here; not measured.
6. **The iPhone audio leak** (one WebAudio node per sound played, never freed on WebKit) is not a steady cost but a
   growing one. Moving to Godot 4.5 or later fixes it (`ENGINE_UPGRADE.md`), with no game change.

All together, items 1-4 are worth roughly 15-40 MB of a 450-550 MB total: useful on a phone, not transformative. The
game's own share is modest; the engine's fixed cost is most of the bill.

**Desktop against phone.** On a desktop the total (about 500 MB at 817x645, 550-650 MB at 1920x1080) is unremarkable for
a WebGL game and far from any limit. A phone is different: iOS gives a Safari tab a memory budget it does not publish,
and reloads the tab when the tab goes over it. The phone-shaped runs here (844x390 at dpr 2) give about 300-340 MB
of ordinary memory and 195-245 MB of graphics memory at Full, 143-167 MB at Safe. Those are desktop Chromium's
figures, and WebKit's will differ. As an estimate, the steady state alone is probably within an iPhone's budget, but
not with a large margin. Something that grows during play, like the audio leak, would push it over in minutes. That is
why the engine upgrade is the first step, and why one phone session is needed before calling the reloads fixed.

