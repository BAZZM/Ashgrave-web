# The character proof (Stage 3)

Lane `lane/h1-char-proof`, 3 Dec 2026. This is the proof step that `docs/FIDELITY.md` section 3 defines, built on
the owner's decisions of 3 Dec: Cinderlight, KayKit bodies under Ashgrave's own gear, and the phone gets them too
if they fit the Safe budget. Sections 1 to 6 are the record of the proof and the roll-out, when all of it sat behind
two flags and outside the release pack. **Section 7 is how it stands now:** since the Build 22 candidate these
characters are the game's default figures and there is no flag (the `--rig` pack, `?rig=1&look=a` and the R2
behaviour those sections mention are gone).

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
- To rebuild the assets: clone the two KayKit repositories of `docs/ASSETS.md` into a scratch folder (the roll-out also needs `Rogue.glb`, `Barbarian.glb` and `Mage.glb` of the Adventures pack), then
  `python3 tools/make_gear.py`, `python3 tools/pack_characters.py --src SCRATCH`, `python3 tools/import_assets.py`.

## 6. The roll-out (lane I1, 3 Dec 2026)

The owner signed the proof off on 3 Dec 2026 (docs/DECISIONS.md): roll out, relief finish on desktop Full only,
head 0.68, cloak red, Warden pauldrons and Brand levels accepted. This section records what the roll-out built and
how it measures. Everything is still behind the same two flags (`--rig` with `--look=a`, or `?rig=1&look=a`, on a
`python3 tools/build.py --rig` pack): the release pack holds none of it and normal play is as before.

Pictures: `docs/art/rollout/contact-sheet.webp` (the whole cast), with each row larger beside it and
`crowd.webp`. They are made by `python3 tools/proof_shots.py jobs J.json cast sil2 crowd perf`,
`node tools/look_shots.js --jobs=J.json --out=DIR`, then `proof_shots.py sheet DIR`, `sil2 DIR`, `crowd DIR`,
`perf DIR`. New debug scenes: `--looktest=proof-line` (`--proof-row=sets|kit|arms-a|arms-b|wild|guardians|elites|lessers|folk-a|folk-b`,
or `--proof-figs=a,b,c`; `--proof-mann` for the mannequins) and `--looktest=proof-crowd` (`--proof-n=12`,
`--proof-fullrate`).

### 6.1 What was built, by group

Who wears what is data: `game/data/rig.json` (docs/CONTENT_DATA.md), checked by `tools/content_lint.py`. The
pieces are written by `tools/make_gear.py`: 73 rigid meshes, 11,147 triangles (14 and 3,028 at the proof).

| Group | Done | Notes |
|---|---|---|
| 1. The heir's gear | Every weapon at upgrade levels 0 to 2 (Iron Longsword, Warden's Brand, Twin Fangs, Frostbite Pair, Pyre Greatsword, Stormcleaver; the pairs put the second blade in the off hand), every helm (Sallet, Great Helm, Hood), every armour (three mantles with their cloak or half cape), every shield (Heater, Tower Shield, Buckler), the bow on the back, the throwing knives' belt, the spell focus, the coal cage | Rings have no shape (they had none on the mannequin either). Elemental weapons take their fire's colour from the item's element |
| 2. Foes | The nine foes of the land, the tower's five guardians, the five tiers of Sworn (elites) and of lesser foes: 24 rows, each on one of five bodies (KayKit Knight, Skeleton Warrior, Rogue, Barbarian, Mage) with gear of Ashgrave's own | The three new bodies bring no texture: their colours are moved onto Ashgrave's swatch sheet, so the atlas is still one 256 px picture (0.25 MB). The tower picks a row by kind and tier (`FighterVisual.tower_key`) |
| 3. The people of the vale | Elder, Alchemist, Fisher, Ranger, Nan, Oswin, the Smith, the Storekeeper, the Notice keeper and three walkers: hoods, hats, scarves, shawls, aprons, satchels; a staff, a hammer or a rod and no weapon (the lint refuses one) | Other players are drawn as the heir with their own gear. Bare-faced villagers still show the KayKit face (brows, beard, mouth) faintly; the hood is large on the smaller bodies |
| 4. Relief finish | On at Full quality on a device without touch; off on touch devices and at Safe (which has no grain either). `--proof-nobump` turns it off for a comparison (`relief-off.webp`, `safe.webp`) | No tangents and no normal map: the relief is taken from the grain in the shader |
| 5. Owed by the proof | Half-rate animation: the nearest 6 figures (Full) or 4 (Safe) animate every frame, the rest every second frame with the time they skipped; beyond the nearest 18 (Full) or 12 (Safe) a figure is not drawn. The crowded-land measure (`proof-crowd`, section 6.3). Rigid pieces on one bone in one material are merged, so a figure stays within eight draws | Safe animates its nearest four every frame, not "every second frame outside a duel" as FIDELITY 2 has it: the heir at half rate was visibly rough |

To hold Safe's memory, only the gear pieces somebody wears are kept in memory (the file is read again for a piece
not seen before), and the bodies are kept without the KayKit gear the Cinderlight figures never wear.

### 6.2 Triangles and draws (FIDELITY 1.2)

Drawn, with everything worn; meshes include the sword trail's one.

| Figures | Triangles | Meshes | Ceiling | |
|---|---|---|---|---|
| Heir: starting, Warden, Duelist sets | 4,336 / 4,704 / 4,083 | 8 | body 5,000 + worn 5,000; 8 draws | pass |
| Heir with bow and knives, with a spell focus, with a greatsword | 4,288 to 4,874 | 8 or 9 (8 and the trail) | same | pass on triangles; **one over on meshes** when the trail is counted with bow, knives or focus worn |
| Heir, each weapon at levels 0 / 1 / 2 | 4,336 to 4,508 | 8 | same | pass |
| The land's foes (9) | 3,364 (Brute) to 5,472 (Wight); Thrall 5,320 | 4 to 6 | grunt 6,000 | pass |
| Lesser foes, tiers 1 to 5 | 3,382 to 5,310 | 5 | grunt 6,000 | pass |
| Sworn, tiers 1 to 5 | 3,364 to 5,864 | 5 to 7 | elite 8,000 | pass |
| Guardians 1 to 5 | 3,436 to 5,906 | 5 to 7 | guardian 12,000 | pass |
| Villagers and named people (12) | 3,746 (Oswin) to 4,597 (Ranger); a walker with nothing on 4,263 | 3 to 6 | villager 4,000 | **fail for 11 of 12**: the KayKit body and head alone are 4,029 to 4,263 |
| Largest pieces | Warden mantle 506, Tower Shield 360, Kite 312; no weapon over 250, no helm over 320 | | body piece 2,000, shield 800, weapon 800, helm 1,200, cloak 400 | pass |

The villager ceiling cannot be met with these bodies as they are imported (no lower-detail meshes). Either the
ceiling is read as 4,600, or the import makes a second, lighter mesh for figures that are far away (FIDELITY 2,
item 7), which would also answer the Safe crowd below.

### 6.3 Frozen scenes and the crowded land

The proof's two scenes again (section 3.2), now with every foe and villager on the rig; and the crowd: the heir in
Hearthvale's square with 18 figures of mixed kinds around (12 at Safe). Mannequins to rigs.

| Scene | Draw calls | Gate | Primitives | Gate | Video memory | Gate |
|---|---|---|---|---|---|---|
| Duel, 817x645 Full | 449 to 216 | 450 pass | 97,155 to 69,276 | 200k pass | +2.9 MB | +8 pass |
| Duel, 1920x1080 Full | 434 to 214 | 450 pass | 94,003 to 68,572 | 200k pass | +3.0 MB | +8 pass |
| Duel, 844x390@2 Safe | 271 to 176 | 410 pass | 51,172 to 39,904 | 95k pass | +1.1 MB (an earlier run +2.8) | +3 pass |
| Land, 817x645 Full | 173 to 101 | 450 pass | 42,202 to 31,938 | 220k pass | +1.4 MB | +8 pass |
| Land, 1920x1080 Full | 201 to 129 | 450 pass | 49,738 to 39,474 | 220k pass | +1.4 MB | +8 pass |
| Land, 844x390@2 Safe | 146 to 111 | 320 pass | 43,004 to 37,998 | 80k pass | +1.1 MB | +3 pass |
| Crowd of 18, 817x645 Full | 1,492 to 265 | 450 pass | 403,242 to 205,734 | 220k pass | +1.2 MB | +8 pass |
| Crowd of 18, 1920x1080 Full | 1,527 to 289 | 450 pass | 415,216 to 211,250 | 220k pass, with 9k to spare | +1.2 MB | +8 pass |
| Crowd of 12, 844x390@2 Safe | 589 to 177 | 320 pass | 173,779 to 101,204 | 80k **fail** | +0.7 MB | +3 pass |

Mesh buffers are +2.25 MB in the duel (the duel stands on the land, so the village's bodies are loaded too) and
+0.75 MB on the open land. With every figure animating every frame the crowd draws 284 / 325 / 191 calls and
228,202 / 248,454 / 119,383 primitives: half rate and the draw cap take 10 to 15% off, and without them the
1920 crowd would be over the primitive ceiling. The Safe crowd is 42% under the mannequins' but over FIDELITY's
ceiling of 80,000, which was written for today's land with nobody on it (38,000 of it is the land itself): twelve
figures of 4,000 to 5,000 triangles do not fit in what is left. A lighter far mesh, or a Safe cap of 8 figures,
would be needed; neither is built. The wasm memory size stayed at 96 MB in every run.

### 6.4 The budget survey

`AG_LOOK=a BUDGET_PRINT=1 node tools/check.js budget` on the `--rig` pack, without and with `--rig`. Malloc in
use / video memory in MB / draw calls. (The survey's own limits are the release game's, so with the look on it
prints failures on both sides; only the difference is read here.)

| Stop | Full: mannequin | Full: rigs | Full: added | Safe: mannequin | Safe: rigs | Safe: added |
|---|---|---|---|---|---|---|
| title | 62.9 / 19.7 / 523 | 63.4 / 21.8 / 149 | +0.5 / +2.1 | 62.2 / 13.6 / 332 | 62.7 / 15.3 / 124 | +0.5 / +1.7 |
| land-village | 69.3 / 22.1 / 437 | 69.4 / 25.1 / 187 | +0.1 / +3.0 | 67.8 / 16.0 / 329 | 68.0 / 18.8 / 185 | +0.2 / +2.8 |
| land-meadow | 70.4 / 21.9 / 204 | 69.9 / 25.1 / 130 | -0.5 / +3.2 | 68.9 / 16.1 / 252 | 68.5 / 19.0 / 148 | -0.4 / +2.9 |
| land-forest | 68.0 / 21.4 / 260 | 68.3 / 23.5 / 115 | +0.3 / +2.1 | 66.6 / 15.8 / 216 | 66.8 / 17.6 / 93 | +0.2 / +1.8 |
| land-marsh | 68.2 / 21.4 / 383 | 68.4 / 23.7 / 153 | +0.2 / +2.3 | 66.8 / 15.9 / 263 | 67.0 / 17.8 / 133 | +0.2 / +1.9 |
| land-quarry | 68.8 / 22.0 / 270 | 68.9 / 24.0 / 168 | +0.1 / +2.0 | 67.4 / 16.0 / 247 | 67.4 / 17.6 / 180 | 0 / +1.6 |
| land-ruins | 75.8 / 26.4 / 240 | 75.1 / 27.8 / 104 | -0.7 / +1.4 | 72.3 / 19.1 / 155 | 73.6 / 22.0 / 88 | +1.3 / +2.9 |
| land-ashlands | 75.5 / 26.3 / 160 | 74.4 / 27.0 / 88 | -1.1 / +0.7 | 72.6 / 19.9 / 118 | 73.6 / 21.7 / 83 | +1.0 / +1.8 |
| duel-solo | 78.2 / 26.6 / 708 | 76.4 / 28.4 / 253 | -1.8 / +1.8 | 75.3 / 20.2 / 529 | 75.6 / 23.0 / 247 | +0.3 / +2.8 |
| tower | 59.8 / 16.6 / 594 | 60.1 / 18.6 / 170 | +0.3 / +2.0 | 57.2 / 10.6 / 297 | 57.6 / 12.2 / 105 | +0.4 / +1.6 |
| duel-pack | 67.9 / 22.0 / 526 | 66.3 / 22.5 / 212 | -1.6 / +0.5 | 62.7 / 14.0 / 324 | 64.7 / 17.2 / 166 | +2.0 / +3.2 |

| Gate (FIDELITY 1.6) | Worst reading | |
|---|---|---|
| Full: video memory +8 MB, malloc in use +8 MB against mannequins | +3.2 MB (land-meadow), +0.5 MB (title) | pass |
| Safe: video memory +3 MB | +3.2 MB in the tower's pack duel; +2.9 at the meadow and the ruins, +2.8 at the village and the land duel | **over by 0.2 MB at one stop**, within 0.2 MB at four more. The same reading moves by 1 to 2 MB between runs of one scene on this machine; before the two memory savings of 6.1 three stops were over (+3.2, +3.3, +3.5) |
| Safe: malloc in use +4 MB | +2.0 MB (duel-pack) | pass |
| wasm memory size stays at 96 MB | 96 MB at both, every stop | pass |
| Draw calls in a duel, 450 Full / 410 Safe | the land duel 253 / 247 (461 / 436 at the proof, when its foe could be a mannequin); the pack duel 212 / 166 | pass |
| Draw calls on the land, 450 Full / 320 Safe | 187 / 185 at the village; the crowd 289 / 177 | pass |
| Character textures, 2.0 MB Full / 1.0 MB Safe | atlas 0.25 MB (unchanged: no texture was added); grain 0.33 MB at Full only | pass |
| Download added, 1.5 MB gzip | the `--rig` pack is 4.90 MB gzip against 3.35 MB for the release pack of the same tree: +1.55 MB, of which 0.02 MB is test scripts that would not ship | **over by about 0.04 MB**. About 0.1 MB of it is KayKit gear only the older `--rig` look without `--look=a` uses (`gear.glb`, the swords, shields and helmets inside `knight.glb` and `skeleton_warrior.glb`); dropping that look at release brings it under |

Most of the Safe video memory is per figure, not per file: a skinned figure keeps its own copy of its vertices,
which a mannequin does not. A phone is still an estimate: the Safe rows are a phone-shaped page on this machine.

### 6.5 Silhouettes (`python3 tools/proof_shots.py sil2`)

Whole figure, black on white, as in section 3.4. Gate 12% at 844x390, 8% at 817x645.

| Pair | View | 844x390 | 817x645 | |
|---|---|---|---|---|
| Starting against Duelist set | land, idle / duel, overhead wind-up | 26.9% / 21.5% | 26.9% / 14.0% | pass |
| Warden against Duelist set | land / duel | 41.3% / 39.4% | 41.2% / 27.4% | pass |
| Starting against Warden set | land | 29.8% | 30.1% | pass |
| Lesser against Sworn against guardian (tier 1; lesser1-elite4, elite4-guardian1, lesser1-guardian1) | foe camera, idle | 65.4% / 41.4% / 77.4% | 66.0% / 41.5% / 77.6% | pass |
| Lesser against guardian, tier 5 | foe camera | 72.7% | 71.8% | pass |
| Foes of the land, pairs most alike (Thrall-Wight, Bandit-Poacher, Hexer-Seer, Keeper-Pyre Guard, Thrall-Bandit, Brute-Keeper) | foe camera | 23.5% to 56.2% | 23.7% to 62.3% | pass (lowest: Bandit against Poacher) |
| Villagers (Elder-Fisher, Nan-walker) and a walker against the heir | land | 15.3%, 26.5%, 51.1% | 15.7%, 27.3%, 51.8% | pass (no gate is written for villagers) |
| Weapon families, heir in the starting set: longsword-twin blades, longsword-greatsword, twin blades-greatsword | duel, overhead wind-up | 5.2% / 8.4% / 11.3% | 2.9% / 7.5% / 8.4% | **fail** but for one reading |
| Weapons of one family: Longsword-Brand, Fangs-Frostbite, Pyre-Stormcleaver | duel | 3.8% / 2.1% / 3.3% | 3.7% / 1.9% / 3.4% | **fail** at 8% (no phone gate) |

The weapon rows fail for the reason the upgrade levels did (section 3.4): a weapon is a few percent of the whole
figure's outline. The owner accepted the levels on the blade alone; the families were not put to the owner.

### 6.6 Checks

| Check | Pack | Result |
|---|---|---|
| `python3 tools/content_lint.py` (now also `rig.json`) | | ok: 22 items, 30 recipes, 14 foes, 26 quests |
| `python3 tools/members.py` | | 2088 accesses checked, no fault |
| `node tools/smoke.js`; `node tools/check.js pin budget load duel-win quality` | release | smoke ok; 7/7 pass (`pin-content`, `pin-figures`, `pin-scenes` against untouched pin files, `budget`, `load`, `duel-win`, `quality`). The release pack is 3,965,179 bytes (Build 21's 3,960,267): the switch code in `fighter_visual.gd` and its callers |
| `node tools/check.js rig rig-cycle rig-tower-duel` | `--rig` | 3/3 pass |
| `AG_LOOK=a node tools/check.js duel tower gather load pvp --rig` (the roll-out on) | `--rig` | 12/12 pass: `load`, `duel-win`, `duel-loss`, `duel-gear`, `duel-pack`, `duel-tower`, `duel-touch`, `tower-walls`, `tower-unstuck`, `gather`, `pvp`, `pvp-2relay` |

Not run with the roll-out on: the quest bots, `quality` and the pins (which describe the release game).

### 6.7 Left for the owner or the next lane

1. Misses above: the villager triangle ceiling (11 of 12 over, by up to 600); the Safe crowd's primitives (101k
   against 80k); Safe video memory at the pack duel (+3.2 MB against +3, with four stops within 0.2 MB); the
   download (+1.55 MB against +1.5); weapon families on the whole-figure silhouette gate; nine meshes on an heir
   who wears bow, knives or focus when the trail is counted.
2. A lighter far mesh for the five bodies would answer the first two and ease the third.
3. Before a release: move `data/rig.json`, `assets/rig/` and the three rig scripts into the release pack
   (`tools/build.py`), drop the older `--rig` look and its KayKit gear, re-make the pins and the budget limits
   with the roll-out on, and run the quest bots with it on.
4. Still only possible on the owner's machine: a duel from the link, and the frame rate with and without
   `?rig=1&look=a`, now also in Hearthvale's square.
5. The three new KayKit files were fetched one by one from the repository's `main` branch; pin their commit in
   docs/ASSETS.md at the next repack.

## 7. The Build 22 candidate: the characters as the default (lane J1, 3 Dec 2026)

Everything section 6.7 item 3 asked for before a release. Pictures: `docs/art/build22/`. Not released: the first
restyled build waits for the owner.

| What | How it stands |
|---|---|
| The switch | `FighterVisual.proof()` is true in Cinderlight, which is now the default look (`Look.id`), when the pack holds the rig: at Full and at Safe. `?look=classic` (`--look=classic`) gives the code-built figures in the old look, kept for one release; `?rig=0` (`--rig=off`) gives Cinderlight on the code-built figures, for measuring one against the other (`AG_RIG=0` in `check.js`). `?rig=1` and `?look=a` are no longer needed and do nothing |
| The pack | `tools/build.py` puts `assets/rig/`, `data/rig.json`, `packed/detail` and the rig scripts in every pack, the four debug scripts (`rig_check`, `rig_looktest`, `rig_cycle`, `rig_proof`: 0.02 MB in gzip) among them, so the pack that is tested is the pack that ships. `--rig` is accepted and ignored |
| The older `--rig` look (R1, R2) | Dropped: its shader, the `LOOKS` table, `rig_looks.map`, the code-built fin, spikes, knife belt and orb, the MeshKit and Skeleton_Blade weapons, the swap to the code-built hero for a duel and the release of the rig at Safe are out of `rig_visual.gd`, `rig_looks.gd` and `fighter_visual.gd` (about 400 lines). `gear.glb` (KayKit's Skeleton_Blade, Dagger and Crossbow) is removed from the repo and `tools/pack_characters.py` no longer writes it. Still in `knight.glb` and `skeleton_warrior.glb`: KayKit's own swords, shields, helmets and cape (under 0.1 MB of download). The game frees them when it opens a body (`RigVisual._bare`), so they cost no memory; taking them out of the files needs the raw KayKit packs and a re-import, which this lane did not have |
| `check.js rig` | Runs on the release pack and checks the Cinderlight figures: the 32 actions and their key poses as before; the heir's blade and the Thrall's billhook follow the hand (was: a MeshKit blade and KayKit's Skeleton_Blade); one figure on each of the five bodies, proportions off, agrees with the knight to 1 mm over 21 bones (was: knight against skeleton warrior); the clash point lies between the hips and the head at two scales (was: within 0.3 of the code-built figure's, which a rig.json `clash` per body no longer is); 20 rebuilds and 20 extra rigs load nothing again and leak nothing |
| `check.js rig-cycle` | The hero is the rig at Full and at Safe in the land and the tower, six scene changes leak nothing at either level, and the classic look shows the code-built hero and never loads the rig script |
| `check.js classic` (new; `rig-tower-duel` is gone with the swap it tested) | The fallback loads the land with the code-built hero and a bot wins a duel in it |
| Quest bots with the characters on | `act1`, `act2`, `act2-keep`, `act1-reload`, `act1-die`, `act1-vet`, `duel-touch`, `quest-save` pass in the full run (section 6.6 had not run them) |
| Pins | `pin-content` is untouched (the content did not change). `pin-figures` now runs in the classic look and its file is untouched: the fallback's figures are Build 21's. `pin-scenes` was re-made: the three views now hold rigs (`docs/PERF_BUDGET.md`) |
| Budgets | Three runs with the characters on; every limit that moved is in `docs/PERF_BUDGET.md`, "Build 22" |
| Feet | The stride follows a figure's bulk (`_locomotion`): the heir's planted foot slid 20 to 23% of his speed at a run and now slides 9 to 12% (the rig check's gait rows; its limit is 15%) |
| Faces | Skin is lit as one plane that faces the viewer and takes no edge light, so KayKit's brows, mouth and cheeks, which are shapes in the mesh, no longer show faintly on a bare face. Hair, a beard and brows in the hair colour stay |

Still open from section 6.7: the villager triangle ceiling (11 of 12 over), the Safe crowd's primitives, the weapon
families' whole-figure silhouettes, nine meshes on an heir with bow, knives or focus, a lighter far mesh, the KayKit
commits to pin in `docs/ASSETS.md`, and everything that needs the owner's machine (a duel from the link, frame rate).
The download and Safe video memory are answered by measurement in `docs/PERF_BUDGET.md`.
