# Ashgrave Art Bible: the ink-and-cel look (`--look=cel`)

> **22 Dec 2026: the theme is Medieval Ninja Magic** (owner). The drawing method below stands; the colours, skies and
> falling ash of sections 3, 4 and 9 are replaced by section 10.

Lane mj2, 6 Dec 2026. The owner's brief of 6 Dec (section 1, "The style, for every asset") replaces Cinderlight with an
original 2000s action-anime cel style: bold black ink outlines, flat two-tone shading, a black, bone and ash world cut
with blood red and ember orange. This document is how the game draws it in 3D. It is a **look beside the others, not
the default**: `?look=cel` on the page URL, `--look=cel` as a game argument. Without it nothing changes (the three
`pin` scenarios and `budget` pass unchanged).

Pictures: `/mnt/project-files/mj-implement/lane2/` (each view as `<view>-default.png` and `<view>-cel.png`, three
`-cel-safe.png`, and `contact-sheet.jpg` with default on the left and cel on the right).

## 1. How it is built

The cel look runs on Cinderlight's frame: `Look.id()` is still `"a"` and `Look.cinder()` is true, so the cameras, the
villagers' heads, the tower tiers, the pyre's column and the ash keep working; `Look.cel()` says the frame wears the cel
palette, light and line. The shading itself is made in the material library:

- `Mats.cel()` reads `--look=cel` / `?look=cel` once. While it is true, **every `StandardMaterial3D` the library makes**
  (`Mats.fresh`, so `std` too) passes through `Mats._cel_std`, and **three programs have cel versions** (`Mats.CEL_OF`:
  `sky`, `beacon`, `cinder`; `Mats.cel_code`). No other script has to ask, so the tower, the arena, effects, gates,
  ore and trails are in the look without hooks of their own.
- `Look` supplies the palettes (`CEL`, `CEL_KIT`, `CEL_TIERS`, `_tint_cel`), the light (`_env_cel`, `_key_at`,
  `_indoors_cel`), the ash, and the ink line (`hull`, `hull_prop`, `_ink`).

| Part | Code |
|---|---|
| The flag | `Mats.cel()`, `Look.cel()` |
| Shading of every standard material | `Mats._cel_std`, `Mats.cel_color`, `Mats.cel_grey` |
| The figures (rigs) | `Mats.CINDER_CEL` (chosen for the program `cinder`); `RigLooks.cinder` adds `rim`, `RigVisual` sets `rim_c` and the hull |
| Sky, column | `Mats.SKY_CEL`, `Mats.BEACON_CEL` |
| Ink line | figures `Mats.FIGHULL` with `ink_line.gd`, the rest `Mats.CELHULL`; `Look.hull`, `Look.hull_prop`, `Look._ink`, `Look._inkable` |
| Region and tier palettes | `Look.CEL`, `Look.CEL_KIT`, `Look.CEL_TIERS`, `Look._tint_cel`, `Look.theme`, `Look.arena_theme` |
| Light, fog, sky values | `Look._env_cel` (land), `Look._indoors_cel` (tower, arena), `Look._key_at` |
| Ash | `Look._ash` (cel branch) |
| Golden view of the Ashlands themselves | `cl-ashlands` in `overworld_bot.gd` (`b1-land` stands in the Meadows) |

## 2. The ink line: inverted hull, and why

**Method.** Every inked mesh is drawn a second time, pushed outward and with only its back faces showing
(`Mats.CELHULL`, unshaded ink `#0E0C0B`, no fog, no depth write, so it casts no shadow and costs no shadow draw).

- **Figures**: the rigs' shared material carries the hull as its `next_pass` (`RigVisual.cinder_material`), so every
  copy (body, weapon, cloak) has it; the cloak's hull sways with the cloak (`Look.hull(1.0)`). Width 0.034 m at up to
  6.7 m from the camera, growing with distance up to 3.5 times so it keeps its weight on screen: about 2% of a figure's
  height at the normal view (the brief's thick outer contour). Pushed along the (smooth) normals.
- **Everything built** (houses, trees, rocks, the tower's walls and pillars, the arena): from the moment a land, the
  tower or an arena is built, every solid mesh that enters the tree gets the hull as its `material_overlay`
  (`Look._ink`, through `SceneTree.node_added`; shared materials are not touched). Width 0.05 m, up to 6 times with
  distance. Pushed away from the mesh's origin (`radial = 1`), because boxes and the lathes of `MeshKit` have split
  normals and a hull along them opens a gap at every corner. Not inked (`_inkable`): the ground, water, glass and
  anything transparent, unshaded or glowing, a mesh over 60 m across (a whole floor), and a mesh under 1 m (a cup, a
  pebble: the two tones carry it and the line would cost a draw for a few pixels).

**The screen-space line was tried first and does not work here** (tried again on 10 Dec 2026 at a 3D scale of 1 and
dropped: section 9). A full-screen card reading the depth buffer
(`hint_depth_texture`, a depth-edge test on the inverse view depth) is the cheap way to ink everything in one draw. In
the Compatibility renderer on WebGL2 (headless Chromium) the engine cannot make the buffer it copies depth into: every
frame logs `Could not create 3D back buffers, status: 36054` (`render_scene_buffers_gles3.cpp`) and
`glTexImage2D: Invalid combination of format, type and internalFormat`, and the card draws nothing. It would also cost
a render target of the canvas size (about 2 MB at 817x645) and break the rule that Safe reads no screen. So the line is
geometry, at the price of draws (section 6).

**Not done: thin inner lines.** The hull only draws contours. Creases inside a figure or a house would need a second
test (a screen pass, which fails as above, or line meshes per model); the flat two tones and the hard terminator carry
the form instead.

## 3. Palette and how every colour is mapped

The brief's palette, as constants in `mats.gd`: ink `#0E0C0B` (`CEL_INK`), deep ash `#3A3633` (`CEL_DEEP`), ash grey
`#8A8580` (`CEL_ASH`), bone `#E8E0CF` (`CEL_BONE`), blood red `#B3121B` (`CEL_BLOOD`), ember orange `#FF6A1A`
(`CEL_EMBER`), ember gold `#F2B33D` (`CEL_GOLD`).

**Any colour** (`Mats.cel_color`), used for every standard material's albedo and glow:

- strongly red (S > 0.5, V > 0.3, hue within 0.035 of red): blood red (darkened 45% when V < 0.45);
- strongly orange or yellow (S > 0.5, V > 0.6, hue < 0.16): ember;
- anything else: the grey of the palette with the same luminance (`cel_grey`: a ramp through ink, deep ash, ash
  grey and bone, each placed at its own luminance, so a palette grey maps to itself). Skin, wood, leather and cloth
  become warm greys this way; no other hue survives.

**A glow** (emission) is one flat colour: kept only when it is a real light (bright, or saturated), mapped as above, at
energy 1 over a black albedo, so a fire or a window is ember, not a blown-out white. Cinderlight's "lift" emission
(a dull copy of the albedo that fills the shadow) is dropped.

**Hand-set colours** (`look.gd`), all greys of the palette or between two:

| Region (`Look.CEL`) | ground (lit) | canopies | stone | fog / horizon | sky top | cloud | pyre glow on cloud |
|---|---|---|---|---|---|---|---|
| Hearthvale | `#DCD4C4` | `#2A2624` | `#A8A29A` | `#B4AEA4` | `#6E6964` | `#3A3633` | 0.8 |
| Meadows | `#C8C1B3` | `#2E2A28` | `#9C968E` | `#A8A39A` | `#64605B` | `#3A3633` | 0.7 |
| Greywood | `#9A958E` | `#151312` | `#8A8580` | `#6E6A65` | `#3A3633` | `#1E1B1A` | 0.6 |
| Mirefen | `#8A8580` | `#1E1B1A` | `#7A7570` | `#7E7A75` | `#4A4642` | `#2A2725` | 0.6 |
| The Scar | `#B8B1A6` | `#262220` | `#A09A92` | `#A09A92` | `#5A5550` | `#3A3633` | 0.8 |
| Old Ruins | `#A8A29A` | `#1E1B1A` | `#8A8580` | `#8A8580` | `#4A4642` | `#262220` | 0.8 |
| Ashlands | `#5A5550` | `#0E0C0B` | `#3A3633` | `#4A3E3A` | `#1E1A19` | `#0E0C0B` | 1.3 |

Ash lies on everything, so the vale is nearly bone and darkens toward the burned north. Roads and shores keep how much
lighter or darker they are than their region's ground. Bark is deep ash (ink in Greywood and the Ashlands).

Buildings (`Look.CEL_KIT`): walls deep ash `#3A3633`, timber `#1E1B1A`, roofs grey-white with settled ash `#CFC7B8`
(the Hearthvale reference grid: dark houses under white roofs), gold trim ember gold. The Ashgrave is ink and takes no
fog, so it stands black against the sky from anywhere.

The tower (`Look.CEL_TIERS`): stone ash grey (tier 1), darker in the Cisterns and the Foundry, pale in the Rookery,
dark in the Pyre Court; each tier's own light is ember (gold at the Pyre Court); the Cisterns' teal and the Rookery's
blue become bone.

**Figures** (`Mats.CINDER_CEL`, the rig program's classes): each class one flat colour with one step down where the
painted swatch is dark (a strap, a rivet, a fold). Plate and mail: the grey of the figure's metal colour; bone: ash grey
to bone; leather: deep ash; skin: a warm grey from the skin's own luminance (the vale's people light, fighters dark);
cloth: what `RigLooks` gives it. Who is who:

| | cloth | rim (right edge) | eye-slit / seam |
|---|---|---|---|
| The heir (and other players) | near-ink `#2A2624` | ember | ember |
| Land foes | blood red | blood red | bone |
| The Sworn (tower guards) | blood red | blood red | ember |
| People of the vale | the grey of their own colour | none | none |

Weapons keep their element's colour (frost, storm) as the brief allows; a tell or a swing glow keeps its gameplay colour.

## 4. Shading and light

**Two tones.** Standard materials are `DIFFUSE_TOON` with roughness 0 (a hard terminator), no specular, no rim, metallic
0 (`Mats._cel_std`). Metal (metallic over 0.45 before the change) keeps a `SPECULAR_TOON` highlight at roughness 0.12:
the brief's third tone, on metal only. The figures' program has its own `light()`: lit or not (N·L > 0.02, and
shadow), a hard highlight on plate and mail, no fall-off. Shadows are hard (`SHADOW_QUALITY_HARD`, blur 0).

**One light.** The key comes from the upper left of the frame and a little from in front, always: it turns with the
camera's heading (`Look._key_at`, every frame on the land and indoors), so the second tone sits on the right and below in
every shot. Lit tone = albedo x (shadow light + key), shadow tone = albedo x shadow light; with `CEL_AMB` 0.31 and
`CEL_KEY` 0.3 (as measured on screen, below) bone in shadow reads as ash grey and ash grey as deep ash, so the palette's
steps are the shading's steps. White light, linear tone mapping.

Measured on screen (817x645, headless Chromium): the Hearthvale ground, `#DCD4C4`, reads 238 lit and 126 in shadow. The
web renderer lights a directional light that casts no shadow about 3.7 times dimmer than one that does (ground 163
against 238, walls 106 against 152, figures 29 against 38 before the correction), so where the key casts none (Safe) its
energy is raised by `CEL_UNSHADOWED` = 3.7; after it Safe reads 237 / 170 / 48 against Full's 238 / 167 / 38.

**The rim.** A hard band on the right-hand silhouette of every figure (view-space normal facing right and away), ember on
the heir, blood red on foes: the brief's "red or ember rim light from behind right". It is drawn by the figures' program
(no light, no pass). The world takes no rim.

**No lamps.** Omni and spot lights (fires, torches, the coal, the arena's fill and rim) light nothing in this look
(`light_cull_mask = 0`, `Look._ink`): their fall-off would be a gradient on every wall. A fire is its own flat ember
colour. The heir's carried coal is off on the land and indoors. This also saves the renderer a pass per lamp.

**Sky and air.** The sky (`SKY_CEL`) is two flat bands (horizon ash below, deeper ash above, with a slightly wavy edge),
hard-edged cloud shapes, and the pyre lighting the cloud near the tower in two hard steps of ember. Fog is light
(0.0042 on the land, at most 0.008 indoors) and does not touch the sky; the ink line takes no fog. The frame's edge
(Cinderlight's veil) is not drawn.

**The column** (`BEACON_CEL`): a flat flame with a gold core and ember tongues, hard edges, drawn over the sky rather
than added to it.

**Ash** always falls: bone-white flecks with one in three ash grey (0.04 m), 220 on the land and 110 indoors at Full,
90 and 40 at Safe. They are see-through so they never get ink.

**Textures are off** (`Look.flat_world()` is true): the ground and trees take the flat path, and the figures drop the
grain and relief. Grain fights the flat style, and dropping it gives back video memory (section 6).

## 5. Safe quality

Safe keeps the palette, the two tones, the rim, the drawn sky (not the painted one), the column and the ash (fewer flecks). It has no shadows (as
always at Safe), so the second tone comes only from the terminator; the key is raised so the lit tone matches Full.
**Only the figures are inked at Safe** (the props' overlay costs a draw per mesh). Nothing at either level adds a
viewport or a screen read; Full adds one sky texture on the land (section 9), Safe no texture.

## 6. What it costs

`BUDGET_PRINT=1 node tools/check.js budget` (default) and `AG_LOOK=cel BUDGET_PRINT=1 node tools/check.js budget`
on this branch, one run each, 6 Dec 2026 (the method and limits: `docs/PERF_BUDGET.md`, "Budgets that fail the
build"). Each cell: default, then cel. MB is 1,048,576 bytes. **Bold**: over the default look's limit.

**817x645, Full**

| Stop | malloc in use, MB | video memory, MB | draw calls (limit) |
|---|---|---|---|
| title | 56.8, 56.6 | 21.8, 17.4 | 149, **230** (190) |
| land-village | 62.8, 62.7 | 25.1, 20.7 | 187, **261** (240) |
| land-meadow | 63.3, 63.2 | 25.1, 20.8 | 130, **188** (170) |
| land-forest | 61.7, 61.6 | 23.5, 19.5 | 114, 136 (150) |
| land-marsh | 61.8, 61.8 | 23.7, 19.7 | 148, **210** (200) |
| land-quarry | 62.3, 62.2 | 24.0, 19.5 | 167, **233** (210) |
| land-ruins | 66.2, 66.7 | 25.7, 21.2 | 103, 123 (130) |
| land-ashlands | 67.3, 65.9 | 26.2, 20.6 | 88, 101 (110) |
| duel-solo | 69.2, 67.8 | 27.6, 21.8 | 280, 274 (360) |
| tower | 53.7, 53.6 | 18.6, 14.6 | 170, **231** (220) |
| duel-pack | 59.0, 60.7 | 21.6, 19.0 | 216, 254 (270) |

**844x390 at pixel ratio 2, Safe**

| Stop | malloc in use, MB | video memory, MB | draw calls (limit) |
|---|---|---|---|
| title | 56.1, 56.1 | 15.3, 15.0 | 124, 152 (160) |
| land-village | 61.3, 61.3 | 18.8, 18.4 | 185, 214 (240) |
| land-meadow | 61.8, 61.8 | 19.0, 18.6 | 146, 162 (190) |
| land-forest | 60.3, 60.3 | 17.6, 17.3 | 94, 111 (120) |
| land-marsh | 60.4, 60.4 | 17.8, 17.5 | 132, 147 (170) |
| land-quarry | 60.9, 60.8 | 17.6, 17.3 | 181, 190 (230) |
| land-ruins | 68.0, 66.3 | 22.2, 20.3 | 88, 98 (120) |
| land-ashlands | 67.2, 67.2 | 21.5, 21.4 | 83, 89 (110) |
| duel-solo | 69.1, 69.1 | 22.7, 22.6 | 237, 276 (320) |
| tower | 51.1, 51.1 | 12.2, 11.9 | 105, 135 (140) |
| duel-pack | 56.6, 58.2 | 15.7, 16.9 | 168, 192 (220) |

The wasm memory stays at 96 MB in both looks at both levels. The pack grows by 20.7 KB raw, 0.005 MB gzipped (4.596
against 4.591 MB; the limit is 4.85), all of it script text.

What the numbers say:

- **Malloc**: the same within the run-to-run spread at every stop.
- **Video memory: 2.6 to 5.8 MB less at Full** (no grain textures on the ground, trees and figures, no relief), the
  same within 0.4 MB at Safe, where those were already off.
- **Draw calls: up by 15 to 60% at Full**, and six stops pass the default look's limits (by 10 to 40 draws, the title by
  40). The line is geometry: each inked mesh is drawn twice. Where they go, from `--perfdump` in Hearthvale (147 draws
  default, 222 cel): figures 37 to 56 and the hero 12 to 19 (their hulls), houses and props 27 to 41, trees and
  rocks 15 to 30, gathering nodes 23 to 34; shadows 40 to 45 (the hull casts none). The land duel reads about the same
  (280, 274: the lamps' extra passes are gone), the pack duel 38 more. **At Safe every stop is within its limit** (+6 to +39 draws: the
  figures' hulls).
- If the cel look becomes the default, either the Full draw limits of those six stops move by the measured amount under
  the rule in `PERF_BUDGET.md` (the orchestrator's call), or the line is thinned: ink only what is within, say, 40 m
  (a second, nearer copy of each chunk's props), or no line on gathering nodes and rocks.

Not measured: a real GPU (frame time), a phone, 1920x1080.

## 7. Known ugly spots

1. **Hull artefacts.** Pushing from a mesh's origin closes the line round boxes and lathes, but on merged meshes (a
   house built of several parts) and long thin ones the line is uneven: thick on one side, thin on another. Far away
   the line can be heavier than the object (thin poles, fence rails).
2. **No inner lines** (section 2). Figures read as a contour and two flat tones; a helm's visor or a belt shows only as a
   darker swatch.
3. **The ground is one flat tone.** Vertex colours cannot change with a hard edge, so the ground's own patches are
   smooth; there is no ink on it and no ash piles or dirt marks, which the Hearthvale reference has. The fog at the far
   edge is a soft gradient (aerial perspective) against the brief's "no soft gradients".
4. **The key turns with the camera**, so shadows swing when the camera turns (most visible on the title, which orbits).
5. **Fires are flat ember balls** (the hearth, the tower's bowls); there is no flame shape yet. The column is the one
   drawn flame.
6. **The HUD and menus are Cinderlight's** (lane 1 owns 2D art), so the duel bars and frames are still the soot-and-
   ember style over a bone-and-ink world.
7. **The tower hall** reads as grey boxes: its walls are big flat planes with lines only at their edges.
8. **Safe's second tone** is weaker without shadows: a figure's own shadow on the ground is gone, only the terminator is
   left.

## 8. To see it

```bash
python3 tools/build.py
python3 tools/cinderlight_shots.py jobs OUT.json --look=cel --sizes=817x645
node tools/look_shots.js --jobs=OUT.json --out=DIR --conc=2
```

`tools/cinderlight_shots.py jobs OUT.json --look=cel` makes the golden list in this look; `--golden=cl-ashlands` is the
Ashlands view. `AG_LOOK=cel node tools/check.js budget` measures it.

## 9. Painted skies (Full only)

Ported from PR 15 on 10 Dec 2026. The land's only (`Look.env`); the tower and the arena are as before.

**Painted skies** (`Look.SKY_ART`, `SKY_CEL`'s `pano_*`). A strip of painting is wrapped round the horizon in every
region (13 Dec 2026, owner): `art/sky_<region>.webp` (1024 wide, 6 to 12 KB each), at the site root outside the pack,
each fetched the first time its region is the current one. All ten are drawn by `tools/sky_ninja.py` in greys (29 Dec
2026; the Midjourney crop and the composites of `tools/sky_prep.py` before that are gone): cedars and roofs, sealing
stones and torn banners, the lagoon and its gate, the snow mountain and paddies, the cut cliffs and their guardian, the
fallen castle. `sky_moor` (the moor and Howarth Edge) is on every tier; for the desktop tier alone (`Look.SKY_DESK`), as the Strid Woods' is: `sky_brim` (Brimstone Rocks, Malhollow, the Three Nabs); a phone keeps the borrowed strips there.
Four copies go round, each the mirror of the next so they meet without a seam; the mirror lines lie on the diagonals (north-east and so on), not along the road. Above
the strip the sky is one flat colour (the row's `top`, about the strip's top rows). No strip paints the tower: the game draws the real one, and a painted one would show four
times round the horizon.

**BOOOKINESS grades the painting** (`Look._sky_grade`). Every strip is grey; at run time its tones are mapped onto a
ramp of the region's blue, a haunted violet while the region is WELL BOOKY, clearing to moonlit blue as it calms.
On 11 Dec only the Ashlands kept a painting because the shared dark meadow strip hid the level; the grade is what lets
every region have one. Ballusbag is always blue and the Ashlands always violet.

**Entering a region cross-fades its sky.** Once the new region has been the current one for 0.7 s (`SKY_SETTLE_MS`,
so walking along a border does not flicker), its painting fades in over the last one in 3.2 s (`SKY_FADE_MS`, eased);
turning back mid-fade runs it backwards, and a third region waits for the fade more than half done to finish first.
The first painting on the land fades in over the drawn sky in 1.5 s. Two paintings are held as textures only during a
fade (the coming one becomes the shown one at the end); the files' bytes (about 90 KB for all ten) stay so a
region seen before is not fetched again. During a fade the sky's parameters change in steps of 1/40 (each change
re-bakes its reflection map). Everything is let go on leaving the land.

**Safe gets nothing new**: no fetch, no texture; its sky is the drawn one. (Measured once with the painting let
through at Safe: +1.2 MB video on the land, +1.5 MB in the Ashlands, malloc and draw calls unchanged, all stops still
under their limits. It is held back because the phone tier is the one closest to its memory ceiling.)

**Cost at Full** (budget stops, 817x645, as measured in the port): +1.3 MB video on the land (+1.4 MB in the
Ashlands), malloc within 0.2 MB of before, no draw call; the tower and the arena hold nothing of it.

**Rough edges.** The mirror shows as a symmetric shape when the camera faces a diagonal, so the edges of a strip are kept
plain (the Delf's waterfall is half drawn there on purpose: the copies make one fall between two guardians). A strip's
own ground stands above the game's horizon and does not move with the walk.

**The ink pass was tried and dropped** (review of 10 Dec 2026). The port also drew one quad over the whole frame: an
ink line where the depth jumps, diagonal hatching in the deep greys and falling specks. It read the frame back, which
the web engine can only do at a 3D scale of 1, so the scale was snapped up to 1 in windows under about 752 px, and
that raised the 3D resolution in the tower and the arena too. The hatching read as a display fault on dark walls, the
line's taps sat on texel boundaries, the quad drew over transparent things, and in larger windows only the specks
were left. None of it ships: no quad, no screen read, and `Quality.apply` sets the scale as it did before.

## 10. Medieval Ninja Magic (22 Dec 2026)

The owner locked the theme on 22 Dec 2026 ("Not ash and grave stuff its Medieval Ninja Magic") and chose looks first,
names and story later. The full guide with pictures: https://claude.ai/artifact/R8CSX1DaX5imDGSxRyM3en . What the game
does of it so far is the world's colours, skies, air and tower; menus and the HUD are a separate change.

**Palette** (`mats.gd`; the constants keep their old names, so every caller follows):

| Constant | Colour | Is now |
|---|---|---|
| `CEL_INK` | `#0D0F1A` | night ink |
| `CEL_DEEP` | `#2C3557` | indigo: timber, tiles, the heir's cloth |
| `CEL_ASH` | `#69768F` | moonlit slate: stone, steel |
| `CEL_BONE` | `#EFE7D2` | paper: plaster, pale things |
| `CEL_BLOOD` | `#D23A2A` | vermilion, the one loud accent |
| `CEL_EMBER` | `#FFB347` | lantern amber: fires, windows |
| `CEL_GOLD` | `#D9A441` | brass |
| `CEL_SPIRIT` | `#3FE0B0` | spirit jade: magic's light only |
| `CEL_LEAF` | `#6FA67A` | what leaf crowns are lifted toward on the desktop tier |

`cel_color` also lets two more hues through: a strong bright blue-green becomes spirit jade, and a leaf or moss green
stays a green (its saturation held between 0.25 and 0.5). `CEL_RAMP` in the shaders is the same ramp as `cel_grey`;
change both together.

**Regions** (`Look.CEL`): pale earth in Ballusbag, grass in the Pale Acres, deep green in Gibbet Wood, teal in Mirefen,
slate in the Delf, grey-green in Kingsrubble, violet in the Ashlands. Roads turn toward pale earth.

**BOOOKINESS** no longer burns red: a booky region is dim and violet, as if haunted, and clears to moonlit blue and
brighter grass as it calms (`_booky`'s targets, `SMOKE` and `DUSK` in `overworld_dress.gd`, `_sky_grade`).

**Sky.** The painted strips are the same files, read almost wholly (`grade_k` 0.95) onto a ramp of the region's blue; no
new download. A moon with one hard ring stands in the north-west (`MOON_DIR`), drawn by the sky program on both tiers.

**Air.** Ash is gone: leaves, petals and fireflies by region (`Look.AIR`), 130 at Full and 60 at Safe on the land (220 and
90 before).

**Tower.** Night ink with jade cuts and a jade spirit fire (`BEACON_CEL`, the `buttress` prop, `kit_tint` for `pyre` and
`ashglow`). Inside, `CEL_TIERS`: amber lanterns on tiers 1 and 3, spirit light on 2 and 5, moonlight on 4.

**Figures.** The heir's rim is moonlight and the counter-light on drawn figures is pale blue. Their own colours, weapons
and icons are unchanged.

**Town** (desktop tier, `overworld_cel_town.gd`). Every house, the church and the warehouses have a curved tiled roof
(`baked("tiles")`: dark ribs, a pale line of tile ends, lifted eaves, a ridge that turns up at both ends); gate and keep
towers have four-sided caps, and two timbered storeys rise out of the keep. The roof stays close to the straight slope a
body stands on. Doors have a curtain or a paper lantern; banners carry a crest, one brushed ring that is not closed and
one stroke. These meshes hold their colours in their vertices and share `Kit.baked_mat`. The phone keeps its plain
houses in the new colours.

**Props** (`overworld_dress.gd`). Gibbets became waymarks with paper charms and a lantern, gravestones stone lanterns
(`toro`), crosses charm posts; lantern strings hang over the market. Two bare trees in three are bonsai pines (`pads`).

**Clan camps** (desktop tier, `game/land/clan_camp.gd`, made by `overworld_clan_land.gd` `draw`). Tall banners by the gate (two,
then four once it is stone), a curtain on the stretches beside the gate and the middle of every other side, a streamer over the
clan's own banner, pennants on the outer land's stakes, paper lanterns with the mask, a ring of stones, and heaps by the vault
that grow with each fifth of it filled (the player's own clan only: a rival's wealth is not told). Cloth moves in eight drawings
held 0.13 s each, not by a shader. A curtain is gone once its stretch is under 70% of its health, the streamer once the banner is
down. None of it is solid. The Scar Map's picture is `game/land/scar_ink.gd`: the clan's ground in the land map's washes, walls by
tier, red cuts where a wall was hit, a red heap where it fell, sacks' ways in footprints.

**Homes and forts.** `piece(key)` gives overworld_build.gd a finer mesh for a box of the same size: tiles for `thatch` and
`tile`, a crest for `cloth_red`, and a clan's own mark for `crest_fox`, `crest_helm`, `crest_reed` and `crest_crow`.

**Title.** The name is painted straight on the view, paper with an ink edge over one vermilion stroke, and the camera
stands low so the town, keep, moon and tower fill the screen. The old paper strip is no longer loaded in this look. The
loading picture is made by `tools/make_splash.py` from a painting of the town.

Not done: foes, icons, cutscene paintings, menus (a separate change), names and story.

**Clean shapes, for every figure** (23 Dec, the owner: "always diamonds and hovering bits of outline ... make sure all
are the same"):

- **One closed ink line.** `ink_line.gd` gives every place on a figure one direction to be pushed in, across all its
  colours, and pushes an open rim (a hem, a scarf, a paper charm) outward from the sheet. A dressed figure's line is a
  mesh of its own (`MJInk`, made in `mj_figure.gd` `_merge`), one draw for the whole figure; gear in the hand carries the
  directions in CUSTOM0. `Mats.FIGHULL` pushes across the picture only and sets the line behind the figure. Tangents do
  not work for this: on the web renderer a skinned mesh's tangents reach a shader as one value a bone.
- **Quiet colours, one accent (owner, 23 Dec).** Ink, indigo, slate, bone and earth carry a figure; one accent takes about a
  tenth of it. The table is `DYES` in `tools/tailor_cast.py`.
- **Smooth, not boxy (owner, 23 Dec).** Every piece is rounded as it is saved (`tools/tailor_round.py`), and chipped stone and
  bone have their dents ironed out (`IRON`). Gravemaul (`guardian3`) is the standard for new parts: real samurai armour
  drawn in Blender as plain meshes (`tools/parts/oni/`), given bones and build shapes by `tools/tailor_import.py`. Look at a
  new figure moving as well as standing (`--proof-move=walk|run|fight`).
- **Nothing hovers.** What a figure carries hangs from, or is pegged to, something on the body.
- **No diamonds.** Gems, studs, buckles and beads are round: `Cut.stone()` draws them all.
- **Whole cloth.** No torn hems, holes or patches: `tailor_ninja.WEAR` swaps those pieces for the plain ones, and
  `tailor_modular.mend()` weaves the heir's cloaks as one sheet. New clothes start from the `civ` pieces.
- **Chest gear lies on the clothes.** Plates, chains, straps and brooches were drawn up to 160 mm in front of the body and
  hung in the air when a figure bent. `Gear.save()` in `tools/tailor_gear.py` now presses them onto the torso and neck
  pieces named in `Gear.over`, for the body at rest and for each build shape. Give new chest gear its `over`.
- No pale rim light on figures: beside the ink it broke into dashes.

**Foes** (first four, 23 Dec; `tools/tailor_ninja.py`, written into the pieces by `tools/tailor_cast.py`). A foe says what it
does by its outline first, then its colour, and matches the roles of a group fight:

| Role | Outline | Colour | Now |
| --- | --- | --- | --- |
| Striker | close cowl, half mask, brow plate, long headband tails | dark indigo, vermilion scarf and tails | `bandit` |
| Archer | antlers over a painted deer mask, bow, a fan of arrows above the shoulder | ochre cloth, pine cape (all pine vanished in the forest) | `poacher` |
| Hexer | tall lacquer hat, paper charms round the brim and pegged on a wooden hoop carried on the back | plum, jade marks | `hexer` |
| Healer | round domed straw hat, a ring of big prayer beads | pale robes, one jade bead in six, scarf and shawl by region | `mender`, `herbalist`, `chanter`, `bonesetter`, `sutra`, `tender` (foes come with the group fights) |
| Thrall | wide straw hat, one charm over the face: the charm commands it | straw and indigo, grey skin | `thrall` |

Vermilion on a foe's body belongs to strikers. Jade is magic only.

## 11. The regions' own buildings (29 Dec 2026)

Between its landmarks each region has things that say whose land it is (desktop tier; about 160, of 26 kinds):

| Region | What stands there |
| --- | --- |
| Pale Acres, Wharrdale | thatched farms, flooded rice paddies, sheaves on racks, a scarecrow in a red scarf, watermills |
| Gibbet Wood, Strid Woods | cedars tied with straw rope, stone foxes in red bibs, charcoal kilns, hunters' lodges |
| Mirefen | huts on piles, boardwalks, flat boats, fish racks |
| the Delf | smelters, a seated guardian half cut out of the rock, blocks on sledges |
| Kingsrubble | castle corners, a pagoda that leans, breached white walls, the guardian's fallen head |
| the Ashlands | swords the height of a house, sealing stones in jade, basalt columns, war banners |
| any road | tea houses with a red parasol, signal towers |

`tools/region_parts.py` draws them in code (`--sheet OUT.png` shows them), `tools/region_plan.py` finds each group the nearest
free ground to its wish and writes `game/land/regions.json`, and `game/land/regions.gd` puts them up and holds what of each is
solid. For a new one: a function in the first (in `PIECES`), its size in the second, its solid shapes in the third (`BUILT`). The
plan keeps off roads, water, steep ground and every spot named in the scripts and data; run it again after adding a place to the
land. Where a clan or a home takes the ground, the pieces on it go. Rules: no graves, red on a tenth at most, jade is magic only. Who stands at them and what they want is
`docs/ODD_JOBS.md`.

**No two alike (2 Jan 2027, F3-15).** `game/land/region_kit.gd`: each land has its own tile, thatch and shingle colours (`ROOFS`; red tiles at the Nabs, green in
the dale, grey thatch on the Edge), and 18 houses have something of their own (`OWN`, by where the house stands: a nest, cloth fish, a washing line, barrels, a pair of
legs through the thatch), drawn by `tools/region_more/hidden.py` `x_*`. After `region_plan.py` moves a house its row in `OWN` must move too. Houses that can be seen
from Hearthvale and Greywood (`KEPT`) stay as they were; eight more rows of `OWN` wait there.
