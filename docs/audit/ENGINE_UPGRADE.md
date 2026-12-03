# Stage 1, option A: the same game on a newer Godot web engine

Lane A1, 3 Dec 2026, from `dev` at 81eceaa. Headless Chromium with software WebGL (SwiftShader) on a 4-CPU machine
with no GPU; another lane may have used the CPU at the same time. No phone and no Safari were available: everything
about iOS here comes from Godot's own code and its issue tracker, not from a device.

## In short

- The newest 4.5 release is **4.5.2**; the newest stable release is **4.7.2**.
- **The game runs unchanged on both**: the same pack, no re-import, no editor, no script edit, no `index.html` change
  beyond the file sizes. The bot suite gives the same results on all three engines (23 of 24 run scenarios pass; the
  one failure, `act1-die`, fails on 4.4.1 too and belongs to the current `dev` tree). The Golden Shots match.
- **The iOS lead holds up in part.** A WebKit leak of one WebAudio node per sound played is in 4.4.1 and fixed from 4.5
  (Godot PR 107948). It is confirmed in the shipped engine code and measured here: 149 nodes for 155 sounds on 4.4.1,
  10 on 4.5.2 and 4.7.2. That it is what reloads Ashgrave on an iPhone, and that upgrading stops it, is a strong lead,
  not a result: no phone could be tested.
- The newer engines use a little more memory in this browser (wasm heap in use +4-8 MB, renderer +10-45 MB, software
  GPU process +15-50 MB) and download about the same (gzip 12.2-13.0 MB against 12.3).
- **Recommendation: upgrade to 4.5.2 as a behaviour-preserving build; about an hour plus the checks and a review.
  Treat the reload fix as unproven until one phone session on the new build.**

## The versions

From the release tags of `godotengine/godot` (`ls-remote` of the public repository; the GitHub API was not reachable
from here): the 4.5 line ends at **4.5.2-stable**, the newest stable release is **4.7.2-stable** (4.6 reached 4.6.3; there
is no 4.8 tag). The web export templates come only inside each release's `Godot_v<ver>-stable_export_templates.tpz`
(1.2-1.35 GB); `tools/audit/get_templates.py` reads just `templates/web_nothreads_release.zip` out of it with HTTP range
requests (about 10 MB). The same script fetched 4.4.1's template: its `godot.wasm` and `godot.js` are byte for byte the
repo's `part0-2.wasm` (joined) and `index.js`, so the live game runs the stock 4.4.1 non-threaded release build. All
three templates sit in `/home/user/scratch-engines/<ver>/` on the build machine, outside the repo.

| | 4.4.1 (live) | 4.5.2 | 4.7.2 |
|---|---|---|---|
| `godot.wasm` | 43,699,190 B | 38,047,590 B | 39,514,754 B |
| `godot.js` | 317,142 B | 305,185 B | 279,815 B |
| `godot.html` template | | identical to 4.4.1 | identical to 4.4.1 |
| WebAssembly SIMD | no | yes, required ([4.5 release notes](https://godotengine.org/releases/4.5/), [background](https://godotengine.org/article/upcoming-serious-web-performance-boost/)) | yes, required |
| `malloc` exported by the wasm | yes | yes | no (see "Tools" below) |

## What it took to run the game on them: nothing

`python3 tools/audit/stage_site.py OUT --engine=<template dir> --pack=game --with-tools` copies the site into a scratch
folder: it splits the new `godot.wasm` into three 15 MiB parts as the repo does, copies `godot.js` and the two worklets
over `index.js` and `index.audio*.js`, packs `game/` exactly as `tools/build.py` does (the pack header still says
4.4.1), sets the two sizes in `index.html`'s `GODOT_CONFIG`, and with `--with-tools` puts a copy of `tools/` beside it
so `node OUT/tools/check.js` runs the bots against that copy. Nothing else was needed. Both newer engines load the
4.4.1 pack and its imported scenes (`.scn`), textures (`.ctex`), sounds (`.sample`) and font, compile the GDScript and
play. The HTML template is identical across the three versions; the config keys 4.5 added (`emscriptenPoolSize`,
`godotPoolSize`) only matter to threaded builds. For a real upgrade, `build.py` would write the new version into the pack
header (`GODOT_VERSION`) and `project.godot`'s `config/features` would name it; neither is used to refuse a pack.

**Tools.** From 4.7 the engine no longer exports `malloc`, so the `mused` reader of `check.js perf-soak` found nothing and
its gate fell back to the 16 MB memory size (the 4.7.2 suite run above was made that way and passed). `check.js` and the
survey now fall back to the one function whose body starts like dlmalloc's `malloc` (a stack frame, then
`if (bytes <= 244)` reading `gm->smallmap`). It finds the same address as the export on 4.4.1 (4055396) and 4.5.2
(4442548), and 4799380 on 4.7.2, where its readings sit in line with the other two engines (tables below).

## Bot suite (`node tools/check.js`, the full run on each engine, one after another)

| scenario | 4.4.1 | 4.5.2 | 4.7.2 |
|---|---|---|---|
| load, duel-win, duel-loss, duel-gear, duel-pack, duel-tower, tower-walls, tower-unstuck, tour, gather, agility, agility-real | pass | pass | pass |
| perf-soak | pass | pass | pass (gated on the memory size: see "Tools") |
| quality | fail once (Safe land: no `GATHER` line within 150 s), pass on a rerun | pass | pass, and pass on a rerun |
| act1, act2, act2-keep, act1-reload, act1-vet, duel-touch, quest-save, pvp, pvp-2relay | pass | pass | pass |
| **act1-die** | **fail**, and again on a rerun | **fail** | **fail**, and again on a rerun |
| rig, rig-cycle, rig-tower-duel | skipped (release pack) | skipped | skipped |
| total | 22 of 24, then `quality` passes alone | 23 of 24 | 23 of 24 |

`act1-die` fails the same way on every engine, the live 4.4.1 included: "ACT1 FAIL check: died in the tower: a new heir
(bloodline 2)". It is a failure of this `dev` tree, not of an engine, and needs its own look (not investigated here).
The 4.4.1 `quality` failure was a timeout and passed when run again alone. Each full run took 33-36 minutes.

perf-soak (5 cycles at 320x180), 4.4.1 / 4.5.2 / 4.7.2: mused growth per cycle 0.0 / 0.0 / not read; JS heap growth 7.5 /
8.1 / 4.4 MB a cycle (limit 10); renderer growth 6.4 / 4.2 / 8.1 MB a cycle (limit 20); peak video 13.6 / 13.3 / 13.8 MB;
peak wasm heap 95.8 MB on all three. Phone title (844x390 at dpr 3): video 28.0 / 29.1 / 29.3 MB, renderer 304 / 316 /
327 MB, GPU process 197 / 216 / 240 MB.

No new console errors or warnings on either newer engine, in any scenario or survey run. The one error the surveys show,
on all three engines alike, comes after the bot has quit the game (`Cannot read properties of null (reading
'currentTime')`, the audio code running on after shutdown) and does not happen in play.

**Looks.** The seven Golden Shots (`tools/shots.js`, 844x390 at dpr 2) taken on each engine match 4.4.1 to within 0.03 of
255 on average for the road, hero, terrain and wall shots. The two duel shots differ by 1.5-2.4 (the fighters are a
frame apart in their motion). The tower hall differs by 0.1 (4.5.2) and 0.4 (4.7.2): a faint change in how the torch light
falls on the side walls, visible only in a difference image amplified four times. Nothing a player would see.

**Draw calls.** 4.7.2 makes fewer for the same picture in the tower (465 against 576 at 817x645 Full) and in duels (511
against 552); 4.5.2 makes the same as 4.4.1.

## Memory and performance on each engine

The survey of `PERF.md` section 3 (n = 2 per size and quality, median, MB), side by side as 4.4.1 / 4.5.2 / 4.7.2.
"Audio worklets made" counts the `AudioWorkletNode`s the engine has created so far in the run.

#### 1920x1080@1, full: 4.4.1 / 4.5.2 / 4.7.2

| phase | malloc in use | Godot video | GL tex | renderer | GPU proc | draws | audio worklets made |
|---|---|---|---|---|---|---|---|
| title | 58.5 / 61.8 / 62.5 | 32.8 / 34.4 / 34.6 | 45.0 / 44.9 / 45.1 | 307 / 319 / 337 | 228 / 262 / 282 | 367 / 367 / 360 | 2 / 2 / 2 |
| land-village | 67.6 / 72.1 / 72.2 | 41.3 / 42.0 / 42.2 | 52.3 / 52.2 / 52.3 | 323 / 338 / 351 | 249 / 280 / 300 | 471 / 481 / 458 | 2 / 2 / 2 |
| land-forest | 66.3 / 70.8 / 71.0 | 39.8 / 41.4 / 41.5 | 52.3 / 52.2 / 52.3 | 356 / 361 / 373 | 262 / 278 / 296 | 362 / 364 / 360 | 2 / 2 / 2 |
| land-ruins | 79.0 / 84.5 / 84.2 | 52.9 / 53.5 / 53.7 | 63.4 / 62.7 / 62.8 | 341 / 362 / 364 | 270 / 297 / 314 | 248 / 248 / 240 | 38 / 8 / 10 |
| duel-solo | 80.5 / 86.0 / 86.0 | 52.8 / 53.5 / 53.8 | 63.5 / 62.8 / 62.9 | 328 / 363 / 375 | 273 / 301 / 316 | 668 / 654 / 612 | 118 / 9 / 10 |
| tower | 54.8 / 56.2 / 57.1 | 28.2 / 30.6 / 30.7 | 41.3 / 41.2 / 41.3 | 339 / 358 / 374 | 255 / 280 / 299 | 586 / 586 / 471 | 138 / 9 / 10 |
| duel-pack | 65.8 / 69.1 / 69.3 | 40.3 / 42.3 / 42.5 | 51.6 / 51.5 / 51.7 | 336 / 355 / 369 | 263 / 289 / 310 | 511 / 506 / 488 | 154 / 9 / 10 |

#### 817x645@1, full: 4.4.1 / 4.5.2 / 4.7.2

| phase | malloc in use | Godot video | GL tex | renderer | GPU proc | draws | audio worklets made |
|---|---|---|---|---|---|---|---|
| title | 57.0 / 60.8 / 61.5 | 19.4 / 19.5 / 19.7 | 24.2 / 24.2 / 24.3 | 307 / 309 / 322 | 172 / 189 / 211 | 342 / 342 / 334 | 2 / 2 / 2 |
| land-village | 60.8 / 66.1 / 66.1 | 21.7 / 21.6 / 21.8 | 26.2 / 26.2 / 26.3 | 317 / 327 / 340 | 180 / 194 / 215 | 424 / 424 / 424 | 2 / 2 / 2 |
| land-forest | 59.5 / 64.7 / 64.9 | 20.8 / 21.0 / 21.1 | 26.2 / 26.2 / 26.3 | 340 / 349 / 364 | 186 / 198 / 219 | 236 / 235 / 234 | 2 / 2 / 2 |
| land-ruins | 63.8 / 70.0 / 69.8 | 24.6 / 23.8 / 24.4 | 29.0 / 28.4 / 28.8 | 306 / 335 / 363 | 181 / 203 / 223 | 232 / 230 / 230 | 48 / 9 / 8 |
| duel-solo | 65.9 / 73.9 / 72.3 | 25.1 / 25.6 / 25.2 | 29.6 / 30.0 / 29.5 | 312 / 331 / 356 | 181 / 206 / 224 | 552 / 559 / 511 | 125 / 10 / 10 |
| tower | 53.3 / 54.9 / 55.7 | 14.8 / 15.7 / 15.8 | 20.5 / 20.4 / 20.5 | 303 / 337 / 355 | 184 / 207 / 225 | 576 / 576 / 465 | 137 / 10 / 10 |
| duel-pack | 57.6 / 60.3 / 61.4 | 19.0 / 18.9 / 19.9 | 23.9 / 23.2 / 24.0 | 312 / 340 / 355 | 186 / 211 / 229 | 320 / 328 / 318 | 155 / 10 / 10 |

#### 844x390@2, full: 4.4.1 / 4.5.2 / 4.7.2

| phase | malloc in use | Godot video | GL tex | renderer | GPU proc | draws | audio worklets made |
|---|---|---|---|---|---|---|---|
| title | 57.8 / 61.6 / 62.2 | 28.0 / 29.1 / 29.3 | 36.8 / 36.7 / 36.9 | 300 / 313 / 332 | 195 / 221 / 243 | 404 / 404 / 384 | 2 / 2 / 2 |
| land-village | 66.1 / 71.3 / 71.3 | 35.7 / 36.0 / 36.1 | 43.3 / 43.2 / 43.4 | 315 / 332 / 345 | 214 / 238 / 260 | 516 / 511 / 544 | 2 / 2 / 2 |
| land-forest | 64.7 / 70.0 / 70.2 | 34.2 / 35.3 / 35.5 | 43.3 / 43.2 / 43.4 | 332 / 354 / 368 | 219 / 244 / 266 | 365 / 366 / 364 | 2 / 2 / 2 |
| land-ruins | 72.1 / 78.8 / 74.9 | 41.8 / 42.9 / 38.3 | 49.2 / 49.1 / 45.9 | 313 / 337 / 357 | 233 / 260 / 277 | 253 / 254 / 246 | 64 / 10 / 10 |
| duel-solo | 74.5 / 81.1 / 80.8 | 42.4 / 43.3 / 43.6 | 49.8 / 49.7 / 50.0 | 321 / 353 / 360 | 233 / 262 / 283 | 687 / 678 / 636 | 222 / 10 / 10 |
| tower | 54.0 / 55.7 / 56.5 | 23.4 / 25.2 / 25.4 | 33.1 / 33.0 / 33.1 | 328 / 345 / 356 | 228 / 253 / 274 | 588 / 588 / 473 | 238 / 10 / 10 |
| duel-pack | 65.8 / 67.3 / 64.9 | 37.1 / 36.0 / 33.4 | 43.9 / 41.7 / 39.7 | 343 / 345 / 355 | 243 / 259 / 276 | 546 / 538 / 529 | 256 / 10 / 10 |

#### 817x645@1, safe: 4.4.1 / 4.5.2 / 4.7.2

| phase | malloc in use | Godot video | GL tex | renderer | GPU proc | draws | audio worklets made |
|---|---|---|---|---|---|---|---|
| title | 56.8 / 60.7 / 61.3 | 15.5 / 15.7 / 15.9 | 18.9 / 18.8 / 18.9 | 297 / 313 / 324 | 142 / 164 / 184 | 181 / 181 / 182 | 2 / 2 / 2 |
| land-village | 60.6 / 65.9 / 65.9 | 17.9 / 17.8 / 18.0 | 20.9 / 20.8 / 20.9 | 310 / 331 / 340 | 146 / 168 / 188 | 266 / 266 / 266 | 2 / 2 / 2 |
| land-forest | 59.2 / 64.6 / 64.7 | 17.4 / 17.6 / 17.8 | 20.9 / 20.8 / 20.9 | 339 / 362 / 372 | 149 / 170 / 191 | 141 / 141 / 142 | 2 / 2 / 2 |
| land-ruins | 63.6 / 70.7 / 69.9 | 20.7 / 20.4 / 20.4 | 23.7 / 23.6 / 23.6 | 307 / 336 / 349 | 154 / 176 / 196 | 142 / 142 / 142 | 50 / 10 / 10 |
| duel-solo | 66.2 / 73.7 / 72.4 | 21.8 / 21.9 / 21.4 | 24.7 / 24.6 / 24.3 | 312 / 339 / 366 | 157 / 179 / 199 | 387 / 394 / 380 | 112 / 10 / 10 |
| tower | 53.0 / 54.7 / 55.5 | 11.5 / 12.3 / 12.5 | 15.2 / 15.1 / 15.2 | 310 / 338 / 343 | 152 / 175 / 192 | 284 / 284 / 284 | 117 / 10 / 10 |
| duel-pack | 57.6 / 60.5 / 61.2 | 15.9 / 15.7 / 16.5 | 18.7 / 18.0 / 18.6 | 318 / 337 / 360 | 155 / 177 / 194 | 189 / 190 / 189 | 138 / 10 / 10 |

#### 844x390@2, safe: 4.4.1 / 4.5.2 / 4.7.2

| phase | malloc in use | Godot video | GL tex | renderer | GPU proc | draws | audio worklets made |
|---|---|---|---|---|---|---|---|
| title | 56.8 / 60.7 / 61.3 | 13.5 / 13.4 / 13.5 | 17.4 / 17.3 / 17.4 | 295 / 314 / 321 | 143 / 163 / 184 | 216 / 218 / 216 | 2 / 2 / 2 |
| land-village | 60.6 / 65.9 / 65.9 | 15.8 / 15.5 / 15.6 | 19.4 / 19.3 / 19.4 | 310 / 332 / 339 | 151 / 170 / 191 | 324 / 316 / 335 | 2 / 2 / 2 |
| land-forest | 59.3 / 64.6 / 64.7 | 15.4 / 15.3 / 15.4 | 19.4 / 19.3 / 19.4 | 337 / 359 / 369 | 154 / 173 / 194 | 206 / 206 / 206 | 2 / 2 / 2 |
| land-ruins | 63.6 / 69.4 / 69.5 | 18.5 / 17.4 / 18.0 | 22.1 / 21.4 / 21.9 | 303 / 325 / 349 | 163 / 181 / 201 | 147 / 147 / 147 | 33 / 10 / 10 |
| duel-solo | 66.2 / 73.2 / 71.7 | 19.8 / 19.6 / 18.9 | 23.2 / 23.1 / 22.6 | 311 / 335 / 356 | 167 / 185 / 205 | 413 / 482 / 492 | 86 / 10 / 10 |
| tower | 53.0 / 54.7 / 55.5 | 9.4 / 10.0 / 10.2 | 13.6 / 13.6 / 13.7 | 311 / 328 / 348 | 164 / 180 / 199 | 289 / 289 / 289 | 93 / 10 / 10 |
| duel-pack | 58.1 / 60.0 / 60.3 | 14.4 / 13.3 / 13.4 | 17.7 / 16.4 / 16.5 | 313 / 337 / 357 | 167 / 184 / 201 | 292 / 292 / 290 | 112 / 10 / 10 |

What changes:

- **wasm heap**: 4.5.2 and 4.7.2 hold 4-8 MB more in use (malloc) in every phase; at 1920x1080 their heap steps to
  115 MB in the Ruins where 4.4.1 stays at 96 MB. 4.7.2 is at 80 MB at the title, as a plain 4.4.1 page is.
- **Textures and buffers** (Godot's count and the GL allocations): the same within 1-2 MB.
- **Renderer process**: 10-30 MB more on 4.5.2 and 15-45 MB more on 4.7.2 (Chromium; noisy, ±30 MB).
- **GPU process** (software GL): 15-30 MB more on 4.5.2 and 30-50 MB more on 4.7.2. Not explained: the GL allocations the
  page asks for are the same, so it is inside the GL implementation (more or larger shader programs is the likeliest
  reason). On a phone this column is the GPU driver's memory; whether the same growth appears there cannot be measured
  here.
- **Audio**: 4.4.1 makes one `AudioWorkletNode` per sound played (155 sounds, 149 nodes in one 817x645 run; 256 nodes
  by the pack duel at the phone size); 4.5.2 and 4.7.2 make 10 and reuse them. This is Godot PR 107948 (below),
  measured.
- **Download** (MB): raw 45.70 / 40.30 / 41.68; gzip 12.34 / 12.20 / 12.97; brotli 9.34 / 9.45 / 9.99. The newer wasm is
  smaller raw but compresses less, so what a player downloads is about the same.
- **Load to the title** (cold, n = 3, 817x645, median): engine ready 6.6 / 5.7 / 6.9 s (runs 5.8-6.9, 5.0-6.1,
  6.7-8.0); first frames 12.2 / 10.3 / 10.9 s. The empty project: ready 1.6 / 1.2 / 1.1 s. The engine's own start got
  0.4-0.5 s faster; the game's start-up dominates and did not change. Differences under a second are within this
  machine's noise.

**The engines alone** (the `empty` and `mesh` baseline projects of `PERF.md` section 4, staged on each engine; `idle`,
30 s to settle, n = 3, medians; MB; 4.4.1 / 4.5.2 / 4.7.2):

| size | project | wasm heap | malloc in use | Godot video | renderer | wasm bytes kept | compiled code | GPU proc |
|---|---|---|---|---|---|---|---|---|
| 817x645@1 | empty | 32 / 32 / 32 | 14.1 / 16.2 / 18.6 | 4.3 / 4.7 / 4.7 | 265 / 274 / 288 | 41.7 / 36.3 / 37.7 | 35.5 / 28.8 / 31.0 | 63 / 81 / 85 |
| 817x645@1 | mesh | 32 / 32 / 38 | 16.6 / 18.7 / 21.5 | 11.3 / 12.7 / 12.9 | 246 / 229 / 240 | 41.7 / 36.3 / 37.7 | 37.0 / 30.1 / 32.4 | 135 / 138 / 144 |
| 1920x1080@1 | empty | 32 / 32 / 32 | 14.1 / 16.2 / 18.6 | 14.6 / 16.5 / 16.5 | 232 / 251 / 253 | 41.7 / 36.3 / 37.7 | 35.5 / 28.7 / 31.0 | 124 / 140 / 143 |
| 1920x1080@1 | mesh | 32 / 32 / 38 | 16.6 / 18.7 / 21.5 | 42.3 / 48.1 / 48.3 | 263 / 240 / 252 | 41.7 / 36.3 / 37.7 | 36.8 / 29.9 / 32.0 | 240 / 250 / 256 |
| 844x390@2 | empty | 32 / 32 / 32 | 14.1 / 16.2 / 18.6 | 9.6 / 10.7 / 10.7 | 245 / 256 / 270 | 41.7 / 36.3 / 37.7 | 35.5 / 28.8 / 31.0 | 88 / 107 / 110 |
| 844x390@2 | mesh | 32 / 32 / 38 | 16.6 / 18.7 / 21.5 | 27.1 / 30.8 / 31.0 | 301 / 280 / 293 | 41.7 / 36.3 / 37.7 | 36.9 / 30.0 / 30.1 | 185 / 191 / 197 |

- The newer engines start with 2 MB (4.5.2) and 4.5 MB (4.7.2) more in use inside the wasm heap; with one mesh, 4.7.2's
  heap already grows, from 32 to 38 MB (a 6 MB step: 4.7.2 does not always grow in 16 MB steps). That accounts for
  most of the +4-8 MB in use seen with the game.
- The engine code is smaller on the newer engines: 5.4 / 4.0 MB fewer wasm bytes kept and 4.5-7 MB less compiled code
  in the renderer process. The renderer total is still the same or higher (noisy, ±30 MB), so the extra is elsewhere.
- The GPU process grows by 3-22 MB with the engine alone, less than the 15-50 MB seen with the game: the rest of
  the game's growth comes with its shaders and scene, not the engine's fixed cost.
- Godot's video count is 0.4-6 MB higher on the newer engines for the same empty or one-mesh scene (the 4096 shadow map
  is not in it on any engine).

## The iOS reload lead: what is confirmed and what is not

The lead was: "iOS web reload crashes seen on 4.4.1 stopped from 4.5".

1. **Confirmed, in the shipped engine code: a WebKit memory leak on every sound played is in 4.4.1 and fixed from
   4.5.** Godot issue [#107390](https://github.com/godotengine/godot/issues/107390), "Godot 4.5 dev5 HTML export web game
   crashes/reloads in iOS Chrome and Safari after a few minutes if audio is used": reproducible on 4.4.1-stable and
   4.5-dev5, not on 4.3; on an iPhone 15 Pro (iOS 18.5) and an iPad; memory also grows in Safari on macOS; Android and
   desktop Chrome and Firefox unaffected; only with audio. The cause, found by the web maintainer: since 4.4 every
   sample playback creates a position-reporting `AudioWorkletNode`, and WebKit never deletes a worklet processor whose
   `process()` has returned false. Fixed by PR [#107948](https://github.com/godotengine/godot/pull/107948), "Fix Webkit
   leak caused by the position reporting audio worklets" (it pools the nodes; it also closes
   [#105397](https://github.com/godotengine/godot/issues/105397)). A reporter on the Godot forum wrote "Godot 4.5 beta 2
   fixed the crashing issue I had with mobile web exports"
   ([thread](https://forum.godotengine.org/t/game-crashes-randomly-on-ios-devices-html-export/114043)). Checked here in
   the engine files: 4.4.1's `godot.js` makes `new AudioWorkletNode(GodotAudio.ctx, "godot-position-reporting-processor")`
   for every playback and its worklet returns false once the sound has ended; 4.5.2's and 4.7.2's take a node from
   `GodotAudio.audioPositionWorkletNodes` and put it back when done, and the worklet has a `reset` parameter instead of
   ending. Measured: 149 nodes for 155 sounds on 4.4.1, 10 on 4.5.2 and 4.7.2. Ashgrave plays a sound on most hits,
   blocks and swings, so on 4.4.1 an iPhone leaks a WebAudio node several times a second in a fight. That fits the
   pattern on the owner's phone: reloads after some minutes of play, mostly around fights.
2. **Not confirmed: that this leak is what reloads Ashgrave, or that upgrading stops it.** No phone could be tested.
   The size of one leaked node in WebKit is unknown (the issue's test games crashed after one to four minutes), and
   everything else in `PERF.md` section 5 is unchanged by the upgrade. Forum reports are mixed: one says a 4.5 beta fixed
   its iOS crashes ([thread](https://forum.godotengine.org/t/web-export-to-ios-suddenly-crashing-after-working-for-ages/120627),
   4.5-beta3, a single report); another says a 4.5 beta only made a crash come later
   ([thread](https://forum.godotengine.org/t/godot-4-4-1-html-exports-resets-crashes-when-playing-on-mobile-browsers/114247),
   a game that swaps large textures, not tied to audio). So: a real leak, fixed and measured, that fits the symptom;
   whether it is the whole story takes one phone session on the upgraded build.
3. **Unchanged from 4.4.1 to 4.7.2: WebGL context loss.** All three `godot.js` handle `webglcontextlost` the same way, an
   `alert("WebGL context lost, please reload the page")` and no restore. If iOS drops the context (it can when a tab is
   in the background under memory pressure), every version behaves the same.
4. **Unchanged: the memory model.** The heap still never shrinks (4.7.2 can grow it in smaller steps than 16 MB); 4-8 MB
   more in use on the newer engines.

Also seen: Godot issue [#115560](https://github.com/godotengine/godot/issues/115560) ("Memory Access Out Of Bounds On Web
Export: Migrating 4.5.1 -> 4.6", in the audio bus setup; still open; maintainers could not reproduce it on 4.6.2 or 4.7)
did not appear in any run here on 4.7.2. And WebAssembly SIMD, required from 4.5, means Safari 16.4 or later (iOS 16.4,
March 2023): an iPhone that cannot update past that would no longer start the game.

## Regressions and differences

- Behaviour: none found. Every scenario gives the same result on all three engines; the pictures match.
- Memory: a little more on the newer engines in this browser (wasm heap in use +4-8 MB, renderer +10-45 MB, software GPU
  process +15-50 MB), and one more 16 MB heap step at 1920x1080. Small next to a leak per sound on iPhones, but the wrong
  direction for the phone's budget, and measured in Chromium only.
- Tools: the `mused` reader needed the fallback described above for 4.7 (done in this lane, in `check.js` and the
  survey).
- Browser floor: WebAssembly SIMD (Safari 16.4 or later).
- Rendering: 4.7.2 makes fewer draw calls in the tower and in duels for the same picture.

## Recommendation for option A

**Upgrade to 4.5.2 as a behaviour-preserving build, and make one phone session the test of whether the reloads are fixed.**

- Why 4.5.2 rather than 4.7.2: it carries the change that matters here (the WebKit audio leak fix), costs less extra
  memory than 4.7.2 in every column measured, still exports `malloc`, and is the smaller step from the engine the game
  was built on. 4.7.2's gains for this game are fewer draw calls in the tower and duels and a slightly faster engine
  start, against 10-20 MB more than 4.5.2 in the renderer and the GPU process here. Move to 4.7.x later, when a stage
  wants something from 4.6 or 4.7, with the same checks.
- Effort: small. Replace `part0-2.wasm`, `index.js`, `index.audio.worklet.js` and `index.audio.position.worklet.js` with
  the 4.5.2 template's files (the wasm split into three parts as now), set `GODOT_VERSION = (4, 5, 2)` in `tools/build.py`
  and `"4.5"` in `project.godot`'s `config/features`, update `index.html`'s wasm size, run `build.py`, the smoke test,
  the full bot suite and the Golden Shots, and refresh the heap figures in `docs/PERF_BUDGET.md`. About an hour plus a
  review. No game code changes and no re-import.
- Risk: low on desktop (every scenario as before, the same pictures). Medium on phones until one is tested: the fix is real
  and measured, but that it ends Ashgrave's reloads is still a lead; the newer engine holds a few MB more; and iPhones
  on iOS older than 16.4 lose the game.
- What would change this: a phone session on the 4.5.2 build that still reloads (then the rest of the memory in
  `PERF.md` section 5 is the problem, and option A alone is not enough), or a need for a 4.6 or 4.7 feature.
