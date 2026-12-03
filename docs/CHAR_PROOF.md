# The character proof (Stage 3)

Lane `lane/h1-char-proof`, 3 Dec 2026. This is the proof step that `docs/FIDELITY.md` section 3 defines, built on
the owner's decisions of 3 Dec: Cinderlight, KayKit bodies under Ashgrave's own gear, and the phone gets them too
if they fit the Safe budget. Nothing here is in the release pack or changes play without the flag.

Pictures: `docs/art/proof/` (one sheet: `docs/art/proof/contact-sheet.webp`).

## 1. How to see it

```bash
python3 tools/build.py --rig          # a test pack with the rig in it (never commit its output)
```

Then open the page with `?rig=1&look=a` (or pass `--rig --look=a`). The proof is on only when both are given, the
pack holds the rig, and it is the same at Full and Safe quality. With `?rig=1` alone the game behaves as stage R2
did (the KayKit knight on the land at Full, mannequins in duels); with neither, as the release.

Debug scenes (`--looktest=proof-sets|proof-hero|proof-brand|proof-cast|proof-sil`, options in
`game/scripts/rig_proof.gd`) draw the pictures and the silhouettes; `tools/proof_shots.py` makes the job lists, the
WebP files, the contact sheet and the measures.

## 2. What was built

| Part | What it is | Where |
|---|---|---|
| The heir | KayKit Knight body (its head and helmet hidden under a closed helm), Ashgrave's sallet with the lit eye slit, fur mantle, ragged cloak, coal cage at the hip, heater shield, longsword | `rig_looks.gd` `cinder()`, `rig_visual.gd` `_build_cinder()` |
| The Field Thrall | KayKit Skeleton_Warrior body and skull, sooted bone, a kettle hat pushed back, a billhook; taller, narrow, hunched, long arms. A rig for the whole duel, on the land and in the arena | the same; `FighterVisual.add_foe`, `rig_in_place` |
| The Warden set | Great helm with a fin (Watcher's Helm), spiked plate mantle (Warden's Plate), tower shield, Warden's Brand | `tools/make_gear.py` |
| The Brand at levels 0, 1, 2 | three meshes: level 1 adds two forward prongs to the guard and a longer ember seam; level 2 a ring pommel with a spike, two barbs under the point and a full-length seam that burns | `Brand0`, `Brand1`, `Brand2` |
| Gear shapes | 14 rigid meshes written by a script, no modelling tool, 3,028 triangles in all | `tools/make_gear.py` to `assets_src/rig/ashgrave.glb` |
| Swatches and material classes | the atlas alpha holds a class per swatch (emissive, skin, cloth, leather, keep, bone, mail, plate); Ashgrave's own 16 swatches take the atlas slot the unused Barbarian sheet had | `tools/pack_characters.py`, `tools/make_gear.py` |
| Cinderlight shader | recolours by class from four uniforms (metal, cloth, bone, fire), so one atlas serves every palette; cloak sway in the vertex stage; two materials a figure | `rig_visual.gd` `CINDER_SHADER` |
| Second UV set and grain | every mesh carries a box-projected second UV set; at Full the shader tiles `packed/detail` over it (plate, mail, gambeson, cloth: the map already made from the owner's Knight RPG pack). Safe draws no grain | `pack_characters.py` `box_uv`, `make_gear.py` |
| Detail normals (owner question 3) | relief from the same grain by its screen-space slope: no tangents, no second texture. Off unless `--proof-bump` | `CINDER_SHADER` |
| In a duel | the heir stays a rig (no swap to the mannequin), and the Thrall is one; every other foe is still a mannequin | `fighter_visual.gd`, `duel.gd`, `overworld_interact.gd` |

Proportions (bone offsets after each animation step): heir head 0.68, bulk 1.1, height 0.96, hunch 4 degrees;
Thrall head 0.86, bulk 0.86, hunch 10 degrees, arms 1.12.

**Departures and things not built**

- The heir's head scale is 0.68, not the art bible's 0.86: at 0.86 the closed helm was a third of the figure and
  filled the duel camera's corner. The Thrall keeps 0.86.
- Both colours of the heir's cloak and the size of the Warden pauldrons are first guesses; they are the easiest
  things to change after the owner has looked (numbers in `tools/make_gear.py` and `rig_looks.gd`).
- Only the Field Thrall is a rig foe. The other eight land foes, the guardians, villagers and other players are
  unchanged (R4 and R5).
- No shapes yet for the buckler, the hood, the twin blades or the greatsword; a look that asks for them gets the
  nearest of the pieces above.
- `rig18` (18 figures at once), half-rate animation, LODs, the device sheet and blob shadows were not built, so the
  crowded-land rows of FIDELITY 1.6 are not measured with rigs.
- The fixed-seed damage log against the mannequin's, and cold load time, were not measured.
- The idle is still KayKit's `Idle`; `Idle_Combat` is packed (17 clips now) and not yet used.

## 3. The numbers against the gates

Build machine: headless Chromium on software GL, 3 Dec 2026. Frame rate cannot be measured here, and nothing was
measured on a phone.

### 3.1 Triangles (FIDELITY 1.2: hero body 5,000 and worn gear 5,000; a grunt 6,000 all told)

| Figure | Body | Worn | Drawn in all | Meshes | Gate | |
|---|---|---|---|---|---|---|
| Heir, starting set | 3,192 | 1,144 | 4,336 | 8 | 5,000 + 5,000 | pass |
| Heir, Warden set, Brand level 0 / 1 / 2 | 3,192 | 1,512 / 1,552 / 1,620 | 4,704 / 4,744 / 4,812 | 8 | 5,000 + 5,000 | pass |
| Field Thrall | 5,104 (body 4,710, skull 394) | 216 | 5,320 | 5 | 6,000 | pass |
| Today's mannequin heir (starting look, with shield) | | | 9,342 | 43 | recorded | |
| Today's mannequin Field Thrall | | | 8,914 | 39 | recorded | |

Per piece (from the file, `python3 tools/proof_shots.py tris`): Sallet 306, GreatHelm 264, KettleHat 132, Mantle
216, WardenMantle 506, Cloak 100, CoalCage 152, Heater 304, TowerShield 360, Longsword 66, Brand 130 / 170 / 238,
Billhook 84. The hidden KayKit head (956) is not drawn under a closed helm.

### 3.2 The two frozen scenes (`python3 tools/proof_shots.py perf`)

The duel of `docs/art/DIRECTIONS.md` with a Field Thrall, and the north-road land scene, mannequins against the
proof, both in Cinderlight.

| Scene | Draw calls, mannequin to proof | Gate | Primitives, mannequin to proof | Gate | Video memory | Gate |
|---|---|---|---|---|---|---|
| Duel, 817x645 Full | 449 to 247 | 450 pass | 97,208 to 73,736 | 200k pass | +1.6 MB (a second run +3.3) | +8 pass |
| Duel, 1920x1080 Full | 434 to 247 | 450 pass | 92,813 to 73,037 | 200k pass | +1.6 MB (+1.3) | +8 pass |
| Duel, 844x390@2 Safe | 269 to 207 | 410 pass | 51,220 to 44,364 | 95k pass | +1.3 MB (+2.9) | +3 pass, close on one run |
| Land, 817x645 Full | 173 to 101 | 450 pass | 42,202 to 31,938 | 220k pass | +1.2 MB | +8 pass |
| Land, 1920x1080 Full | 201 to 129 | 450 pass | 49,738 to 39,474 | 220k pass | +1.2 MB | +8 pass |
| Land, 844x390@2 Safe | 146 to 111 | 320 pass | 43,004 to 37,998 | 80k pass | +0.8 MB | +3 pass |

Of the video memory, mesh buffers are +0.92 MB in the duel and +0.48 MB on the land; the rest is textures, whose
reading moved by up to 2 MB between two runs of the same scene on this machine (both runs are given). The wasm
memory size stayed at 96 MB in every run.

### 3.3 The budget survey, mannequins against the proof

`AG_LOOK=a BUDGET_PRINT=1 node tools/check.js budget` on a `--rig` pack, without and with `--rig`. Malloc in use /
video memory in MB / draw calls. The survey's solo duel is against whichever Meadows foe stands nearest, so its foe
may be a mannequin; the pack duel is two tower guards (mannequins) against the rig heir.

| Stop | Full: mannequin | Full: proof | Full: added | Safe: mannequin | Safe: proof | Safe: added |
|---|---|---|---|---|---|---|
| land-village | 65.0 / 22.0 / 437 | 66.3 / 23.9 / 365 | +1.3 / +1.9 | 64.0 / 16.3 / 339 | 65.4 / 17.8 / 296 | +1.4 / +1.5 |
| land-meadow | 66.2 / 21.7 / 204 | 67.3 / 23.7 / 130 | +1.1 / +2.0 | 65.2 / 16.2 / 254 | 66.3 / 17.8 / 188 | +1.1 / +1.6 |
| land-forest | 63.7 / 21.2 / 260 | 65.1 / 22.7 / 188 | +1.4 / +1.5 | 62.8 / 15.9 / 215 | 64.1 / 17.0 / 180 | +1.3 / +1.1 |
| land-ruins | 67.6 / 24.4 / 240 | 71.3 / 28.2 / 168 | +3.7 / +3.8 | 67.7 / 19.6 / 155 | 68.7 / 20.4 / 120 | +1.0 / +0.8 |
| land-ashlands | 67.8 / 25.5 / 161 | 70.4 / 28.1 / 89 | +2.6 / +2.6 | 67.4 / 20.7 / 118 | 68.8 / 21.8 / 83 | +1.4 / +1.1 |
| duel-solo | 70.7 / 25.8 / 708 | 72.9 / 29.0 / 461 | +2.2 / +3.2 | 70.2 / 20.9 / 527 | 71.3 / 22.6 / 436 | +1.1 / +1.7 |
| tower | 58.5 / 15.8 / 594 | 59.9 / 17.2 / 485 | +1.4 / +1.4 | 56.5 / 10.0 / 297 | 58.0 / 11.2 / 262 | +1.5 / +1.2 |
| duel-pack | 62.6 / 19.6 / 497 | 64.1 / 21.1 / 429 | +1.5 / +1.5 | 60.3 / 13.4 / 324 | 63.2 / 16.2 / 292 | +2.9 / +2.8 |

| Gate (FIDELITY 1.6) | Worst reading | |
|---|---|---|
| Full: video memory +8 MB, malloc in use +8 MB against mannequins | +3.8 MB, +3.7 MB (land-ruins) | pass |
| Safe: video memory +3 MB, malloc in use +4 MB | +2.8 MB, +2.9 MB (duel-pack) | pass, with 0.2 MB to spare on video memory |
| wasm memory size stays at 96 MB | 96 MB at both, every stop | pass |
| Draw calls in a duel, 450 Full / 410 Safe | frozen duel 247 / 207. The survey's land duel, taken with the whole Meadows around it: 461 / 436, down from 708 / 527 with mannequins | pass on the frozen scene the gate names; **over by 11 and 26 in the survey's duel** |
| Draw calls on the land, 450 Full / 320 Safe | 365 / 296 at the village, the busiest stop | pass (not the 18-figure crowd, which was not built) |
| Character textures, 2.0 MB Full / 1.0 MB Safe | atlas 0.25 MB; grain 0.33 MB at Full only: 0.58 / 0.25 MB | pass |
| Download added, 1.5 MB gzip | the `--rig` pack is 4.18 MB gzip against 3.19 MB for the release pack built from the same tree: +0.99 MB | pass |

A phone is an estimate until one is measured: the Safe rows are a phone-shaped page on this machine.

### 3.4 Silhouettes (`python3 tools/proof_shots.py sil`)

The figure drawn black on white; difference = pixels in one outline and not the other, over pixels in either.
Sheet: `docs/art/proof/silhouettes-844.webp`.

| Pair | View | 844x390 | 817x645 | Gate | |
|---|---|---|---|---|---|
| Starting set against Warden set | land camera, idle | 29.1% | 30.3% | 12% / 8% | pass |
| Starting set against Warden set | duel camera, overhead wind-up | 36.3% | 25.3% | 12% / 8% | pass |
| Heir against Field Thrall | land camera, idle | 56.2% | 56.8% | 12% / 8% | pass |
| Heir against Field Thrall | duel camera, overhead wind-up | 55.1% | 48.5% | 12% / 8% | pass |
| Brand level 0 against 1 | duel camera, whole figure | 0.8% | 0.9% | desktop 8% | **fail** |
| Brand level 1 against 2 | duel camera, whole figure | 0.7% | 0.8% | desktop 8% | **fail** |
| Brand level 0 against 2 | duel camera, whole figure | 1.4% | 1.6% | desktop 8% | **fail** |
| Brand level 0 against 1 / 1 against 2 / 0 against 2 | the blade alone | 20.3% / 11.6% / 29.6% | 21.3% / 11.9% / 30.7% | none | recorded |

The upgrade levels fail the gate as FIDELITY wrote it. Each level does add shape, and the blades differ from each
other by 12% to 31% of their own outline, but a sword is a few percent of a figure that fills the duel camera's
corner, so no change to a blade alone can move the whole figure's outline by 8%. Either the gate for levels is
read on the weapon alone (then all three pass), or a level has to change something larger than the blade. This is
a question for the owner (section 4).

### 3.5 Size on screen (replaces the estimates of FIDELITY 1.4)

Height in CSS pixels, with everything worn.

| | 844x390 | 817x645 | FIDELITY's estimate |
|---|---|---|---|
| Heir on the land, starting set | 118 | 190 | 60 / 100 |
| Heir on the land, Warden set | 130 | 216 | |
| Heir in a duel (cut by the frame's bottom and left edge) | 211 visible | 341 visible | 160 / 270 |
| Today's mannequin heir on the land / in a duel | 118 / 233 | 194 / 365 | |
| Field Thrall at the land camera's distance | 126 | 206 | |

### 3.6 Checks

| Check | Pack | Result |
|---|---|---|
| `python3 tools/members.py` | | 2090 accesses checked, no fault |
| `node tools/check.js pin budget load duel-win quality rig` | release | 7 pass (`pin-content`, `pin-figures`, `pin-scenes` against untouched pin files, `budget`, `load`, `duel-win`, `quality`); `rig`, `rig-cycle`, `rig-tower-duel` skipped, as always on a release pack. `node tools/smoke.js` ok. The release pack grew by 3.6 KB (the switch code in `fighter_visual.gd` and its callers) |
| `node tools/check.js rig rig-cycle rig-tower-duel` | `--rig` | 3/3 pass (32 actions, contact at 0.05 s; six scene changes leak nothing; Safe with the flag alone holds no rig resource) |
| `AG_LOOK=a node tools/check.js duel --rig` (the proof on: `duel-win`, `duel-loss`, `duel-gear`, `duel-pack`, `duel-tower`, `duel-touch`) | `--rig` | 6/6 pass |

`rig-cycle` and `rig-tower-duel` test the R2 behaviour (flag without the look), which is unchanged. The six scene
changes were not repeated with the proof on.

## 4. What the owner is asked

Nothing needs uploading. The grain comes from `packed/detail`, which is already in the repo and was made from the
owner's Knight RPG pack; the pack's zip (`assets_src/_packs/knight_rpg_texture_starter_pack.zip`) is not on the
build machine and would only be needed to cut a new grain (a separate leather or bone channel).

To sign off, from `docs/art/proof/contact-sheet.webp` and the larger pictures beside it:

1. Does the heir look like Ashgrave's and not like a kit knight? Are the starting and Warden sets told apart at a
   glance? Is the Thrall told from the heir? (`hero-*`, `sets-*`, `cast-*`, `duel-*`)
2. Detail normals, yes or no: `hero-817.webp` (grain), `hero-bump-817.webp` (grain with relief),
   `hero-nodetail-817.webp` (neither).
3. Weapon upgrade levels: accept the levels as measured on the blade alone, or ask for a larger change per level
   (section 3.4, `brand-*`).
4. The helm at 0.68 of the art bible's head size, the cloak's red and the size of the Warden pauldrons.
5. The numbers of section 3 as the budget for the roll-out, knowing the draw-call reading in the survey's land
   duel is over the ceiling by 11 (Full) and 26 (Safe) while far under the mannequins'.
6. Still owed by FIDELITY section 3 and only possible on the owner's machine: one duel against the Thrall from the
   link (wind-ups readable, parry timing as before) and the frame-rate readout with and without `?rig=1&look=a`.

## 5. For whoever merges this

- The branch was cut before the engine moved to Godot 4.5.2. The rig's imported files under `game/.godot/imported/`
  were written by Godot 4.4.1; re-run `tools/import_assets.py` with the new engine after merging and repeat the rig
  checks.
- `game/.godot/uid_cache.bin` gained an entry for `ashgrave.glb`. That file is in the release pack, so the release
  pack's hash changes although no flagless behaviour does. This lane commits no `index.html` or `game_*.wasm`.
- To rebuild the assets: clone the two KayKit repositories of `docs/ASSETS.md` into a scratch folder, then
  `python3 tools/make_gear.py`, `python3 tools/pack_characters.py --src SCRATCH`, `python3 tools/import_assets.py`.
