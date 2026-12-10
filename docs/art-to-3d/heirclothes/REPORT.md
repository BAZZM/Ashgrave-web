# Heir's clothes on the slim base body — first pass

`heir_slim.glb` is the slim base body (`../basebody/base_slim.glb`) dressed as the heir from
`../inputs3/char_heir_apose.jpg`. The clothes are all procedural Blender geometry made by
`tools/make_heir_clothes.py`. They use no downloaded assets.

## What was made

How the clothes are built:

- **Fitted clothes are shells of the body.**
  - The script copies the body faces for each region and pushes them out along the body normals by 5–45 mm.
  - The shells are relaxed (smoothed), then any vertex closer to the skin than a set clearance is pushed back out.
  - Each shell vertex keeps its body vertex's skin weights. That is the data-transfer, done exactly: a shell vertex was made from that body vertex.
  - The body faces under each shell are deleted. Only the face is left, dark in the hood's shadow.
  - Shells made this way:
    - the hood (deep, with a peaked crown, the front rim pulled forward over the face);
    - the cowl over the neck and mouth;
    - the scarf over the shoulders and chest, with a torn V edge;
    - the navy undershirt and sleeves;
    - the forearm wraps (dark, with about 22% of faces as the ember material);
    - gloves, navy trousers and boots;
    - two belts and a cross strap from the left shoulder to the right hip.
- **The tabard skirt is built from grids**, from the waist (z 1.00) to about mid-shin.
  - Panels: left-front, right-front and back. They are split at the sides and open at the front over a dark strap apron.
  - The hem is torn: columns of random length with notches.
  - The cloth is bone white, with slate patches toward the hem.
  - The vertex colour `Col` darkens the cloth from the waist to the hem, for a shader that wants a fade.
- **The mantle**: torn bone and slate cloth hanging behind the left shoulder to the waist.
- **Rigid steel**, each piece weighted 100% to one bone:
  - the pauldron on the left shoulder (a cap and three lames on `upperarm.l`, plus a neck guard on `chest`);
  - round kneecops (`lowerleg.l` / `lowerleg.r`);
  - steel toe caps (`toes.l` / `toes.r`).

## Skeleton

- The 41 KayKit bones are unchanged: names, parents and rest pose. The rest change is 0.0, checked in the script.
- 19 cloth chain bones are added:
  - `cloth_front/back/left/right_1..4`, with the parent `hips`;
  - `cloth_mantle_1..3`, with the parent `chest`.
- The skirt panels are weighted down their chains with a smooth falloff: `hips` at the waist, then a linear blend between neighbouring links.
- Part of each panel's weight goes to the upper leg on its side: 65% for the side panels and 60% for the back panel, growing over the top 12 cm. This keeps the legs inside the skirt in the walk and the run even with no spring bones running.

## Numbers

| | |
|---|---|
| Triangles (body + clothes) | 6,615 (budget 9,000) |
| Vertices | 4,002 |
| Bones | 60 (41 KayKit + 19 cloth) |
| Materials | cloth_slate, cloth_navy, cloth_bone, steel, ember, skin, plus **leather** (belts, boots, gloves, the darker part of the wraps) |

The counts per material are in `heir_slim.json`. `leather` is one material more than the brief listed. I added it so the black straps and boots read apart from the navy cloth. Folding it into `cloth_navy` is a one-line change in `COLOURS`.

## QC (`qc/`)

The renders use Workbench: the materials' flat colours, studio light, an inverted-hull outline, and cloth made two-sided by a thin slab. `tools/render_clips.py` was used with `--matcol --two-sided --light-bg --anim-units --no-spring`.

- `turnaround_vs_art.png`: the reference art, then front, side and back.
- `Idle_4f.png`, `Walking_A_4f.png`, `Running_A_4f.png`, `1H_Melee_Attack_Chop_4f.png`: 4 frames each from `anims_slim.glb`, played on the new armature.
- `clips_sheet.png`: all four strips stacked.

Poke-through, and what I did about it:

- **Shells cannot cross the skin**: each shell vertex moves exactly with its body vertex. The body faces under them are gone anyway.
- **The skirt and the legs.**
  - First build: the leg passed through the back panel in the run's back-kick, and the knee through the side panels in the walk.
  - Fix: I raised the panels' upper-leg weight share (0.45/0.22 → 0.65/0.60).
  - Still left: in the deepest run back-kick the boot can still show through the back panel's hem. The game's cloth springs on the `cloth_back_*` chain should swing it clear. I have not checked this in game.
- **The kneecops show in the front split.** That is intended: in the art the kneecops sit in front of the cloth. In the walk the front panels' edges pass close to them.

## Known issues / next pass

- **The scarf reads as a shell, not a draped cloth.** The art has a big loose cowl with folds that hangs in front of the chest. A real drape would need a hand-built shape (a cone of cloth with folds) instead of an offset shell.
- **The hood's face opening reads as a black visor.** The art shows a hint of a lower face. The `skin` colour (#2B211D) could be lighter, or the opening deeper.
- **The mantle is behind the shoulder, not under the pauldron.** In the art it is a white rag hanging down the outside of the upper arm. It is weighted to `chest`, so it does not follow the arm.
- **No sheathed blade on the diagonal strap.**
- **Gloves are 1,924 of the body's faces** (fingers). Decimating the hands would free about 1,500 triangles for folds elsewhere.
- **The skirt is not yet tested with the game's spring bones**; the renders are without springs.
- **Not imported into the game**: no game files were touched.

## Licence

Own work: the procedural geometry in `tools/make_heir_clothes.py`. The base body under it is CC0 (the Quaternius UAL mannequin on the KayKit skeleton). See `../basebody/licences/`.

## Rebuild

```
blender -b --factory-startup -P tools/make_heir_clothes.py -- ../basebody/base_slim.glb heir_slim.glb heir_slim.json
```
