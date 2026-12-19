# The modular character: body + build sliders + outfits

## Batch 11 (v10): the heir's face filled out (D, E)

The owner found A, B and C "a bit too gaunt". Two fuller faces from B; QC: `qc_v10/heir_faces_de.jpg` (B, D, E). Procedural, no credits,
not wired, not tested in the game.

- **D:** `head_heir_face_d` (673 tris, 91 KB). B with full cheeks, a shorter nose-to-chin, the same broad jaw and heavy brows.
- **E:** `head_heir_face_e` (673 tris, 91 KB). Fuller still, squarer, larger eyes, slightly lighter brows.
- **Both:** no lines by the mouth or under the eyes, and only a short cheekbone accent. They bring their own burnt neck (`skin_char`), which removes the ragged seam and the skin slivers.
- **`neck_heir_shawl` changed again (same name):** the shelf under the chin is gone and the throat cracks are redrawn. Checked with the old hooded face too.
- **Outfits:** `heir3_d`, `heir3_e`. The glow names are unchanged (`ember_eye`, `ember_crack`, `ember`). A, B and C are kept.
- **Known issues:** the painted nose and cheek shadows do not move with the light, a small break shows where the jaw cracks meet the throat cracks, and the face does not move.

## Batch 10 (v10): a new face for the heir (A, B, C), wild hair, hood pushed back

Procedural, no AI, no credits. Not wired and not tested in the game: the owner picks a face first. QC in `qc_v10/`:
`heir_faces_abc.jpg` (the choice), `heir_glow_by_level.jpg` (the glow recoloured), `heir3_run.jpg`. Source: `tools/sets/zz_heir3.py`.

| Piece | Slot | Tris | KB |
|---|---|---|---|
| `head_heir_face_a` | face | 641 | 85 |
| `head_heir_face_b` | face | 657 | 87 |
| `head_heir_face_c` | face | 641 | 85 |
| `hair_heir_wild` | hair | 605 | 63 |
| `head_heir_hood_back` | head | 290 | 58 |

- **Faces:** one normal eye, one ember eye (his left), drawn brows, lids, nose, cheek hollows and mouth, no stubble. A: level eyes, straight brows. B: broad jaw, heavy brows, lines by the mouth. C: long jaw, eyes and brows swept up.
- **Glow by level:** the eye is material `ember_eye` and the jaw cracks `ember_crack`, one flat colour each. Throat and forearm cracks are `ember`. Recolour every material starting `ember` together.
- **Haircuts and beards later:** hair is its own piece and hides `head_top`. The lower face has nothing on it, so a beard can be a piece in a slot of its own.
- **`neck_heir_shawl` changed (same name):** its throat mark is now branching cracks that run up to the jaw.
- **Outfits:** `heir3_a`, `heir3_b`, `heir3_c` are `heir2` with the new face, hair and hood. The old hood, long hair and face files are unchanged.

### Known issues

- The shaded side of the nose and the cheek hollows are painted on, so they stay put when the light side changes.
- One throat crack runs level across the top of the throat, and there is a ragged black seam where the throat meets the jaw.
- Small skin slivers show below the jaw at the neck.
- At fighting distance A, B and C look nearly the same; hair, ember eye and cracks carry the look.
- The face does not move: no blink, no expressions.

## Batch 9 (v9): Jamsheed's broader head, and his beard in the fights

Closes the two known issues of batch 8. Same file names, outfit name and piece list, so the game needs no change. Only
`tools/sets/jamsheed.py` changed, plus a new checking tool, `tools/fight_check.py`. QC stills in `qc_v9/`:
`jamsheed_b9_head.jpg` (front, three-quarter, whole figure), `jamsheed_b9_vs_portrait.jpg`,
`jamsheed_b9_before_after.jpg` and `jamsheed_b9_fight.jpg` (worst frame of each pose, batch 8 above, batch 9 below).

### `head_jamsheed_skull` (851 to 975 tris, 107 to 100 KB)

- **Head:** 30-40% wider at the jaw and cheekbones, 20-25% wider over the brow and dome, 6-8% deeper. The height is unchanged. New ears.
- **Face:** the batch 8 features widen with the head. The grin is taller, the sockets are smaller, and each has a pale slit of eye. The moustache is now `iron_dark`.
- **Beard:** rebuilt as one closed mass with an underside. It starts on the cheeks, swells past the jaw and juts forward to a jagged spade end, with `stone_grey` streaks in front. The batch 8 beard read as a chin strap with a separate bib. Still rigid to the head.

### `neck_jamsheed_mantle` (1482 to 1450 tris, 161 to 158 KB)

The front fur lapels start about 4.5 cm lower, lie flatter and open wider under the jaw, so the beard hangs over them.

### Fight poses

Share of the beard's front with fur or chest within 10 cm in front of it: the mean over 13 frames of each clip, then the
worst frame. Some of it is fur beside the beard rather than through it, so compare the columns; zero is not the target.

| Pose (clip) | Batch 8 mean / worst | Batch 9 mean / worst |
|---|---|---|
| strike (Chop) | 40% / 52% | 17% / 24% |
| wide slice (Slice_Horizontal) | 65% / 86% | 42% / 75% |
| block (Blocking) | 50% / 52% | 24% / 26% |
| block hit (Block_Hit) | 49% / 62% | 22% / 40% |
| hurt (Hit_A) | 34% / 45% | 11% / 20% |
| hurt (Hit_B) | 36% / 47% | 12% / 20% |
| slam leap (Jump_Chop) | 37% / 48% | 15% / 30% |
| landing (Jump_Land) | 49% / 58% | 21% / 39% |
| combat stance (Idle_Combat) | 62% / 65% | 35% / 38% |
| idle (Idle) | 48% / 55% | 19% / 21% |
| head turned 50 degrees left (synthetic) | 91% / 92% | 89% / 91% |
| head turned 50 degrees right (synthetic) | 52% / 52% | 30% / 33% |
| nod 15 degrees further (synthetic) | 66% / 71% | 56% / 59% |

### What did not work

- **Hard left turn:** not fixed. The combat stance already turns the head left of the chest; 50 degrees more puts the beard into the shoulder fur. No clip tested goes that far.
- **Wide slice:** better, but at the widest part of the swing the raised shoulder still sweeps fur across the beard.
- **Lowering the fur further** helped the slice and the nod, but left a loose flap on the chest and let the red strap lining show behind the beard, so it was dropped.
- **Clearance table:** the head now shows 11-14 vertices inside the body, at worst -16.7 mm (batch 8: none, 3.5 mm clear). All of them are the beard's underside, tucked into the throat on purpose so no gap shows. The skull itself is clear.

### Checks

- Full rebuild `[mod] done`; worst clearance overall unchanged (-73.6 mm, neck_tg_hulkmantle at lean=1).
- Only Jamsheed's head and mantle files and the manifest changed (`neck_thrall_scarf.glb` restored after its usual mesh-name change). No new material names.
- Checked in Blender with the spring bones off, not in the game.

## Batch 9 (v9), gear: `heir2`, tiered blades, inner ink lines

Built for the two-tone ink shader (MJCEL plus its ink hull). Procedural only: no AI, no downloads, no credits. Not tested
in the game; every picture is from `tools/cel_qc.py`, a Blender copy of that shader. QC in `qc_v9/`:
`heir2_vs_painting.jpg`, `heir2_poses.jpg`, `heir2_ink_before_after.jpg`, `blades_<family>.jpg`.

### Rules the shader sets

- A colour below 0.05 linear luminance is drawn as solid ink. `cloth_navy` and `leather` are therefore spot blacks. Cloth that should show folds needs a colour just above that line.
- Normals are averaged per position within one material, so a hard edge needs a material change. Each side of the cloak's pleats is its own material (`cloth_storm`, `cloth_storm_b`).
- Open cloth edges get no hull line, so each torn hem carries its own `shadow` border.

### Outfit `heir2` (13 pieces, 8,440 tris, 929 KB)

| Piece | Slot | Tris | KB |
|---|---|---|---|
| `cloak_heir_ragged` | cloak | 666 | 84 |
| `head_heir_hood_open` | head | 350 | 48 |
| `head_heir_face` | face | 437 | 45 |
| `hair_heir_long` | hair | 250 | 37 |
| `neck_heir_shawl` | neck | 922 | 111 |
| `torso_heir_harness` | torso | 1292 | 136 |
| `arms_heir_cracks` | arms | 658 | 75 |
| `hands_heir_gloves` (existing) | hands | 520 | 40 |
| `legs_heir_kneeguards` | legs | 1112 | 96 |
| `feet_heir_bonecaps` | feet | 776 | 60 |
| `shoulder_l_heir_bone` | shoulder_l | 368 | 58 |
| `back_heir_sheath` | back (new slot) | 392 | 53 |
| `skirt_heir_tabard` (reworked) | skirt | 702 | 86 |

- Source: `tools/sets/zz_heir2.py`. Default build: lean 0.3, broad 0.2.
- **`skirt_heir_tabard` keeps its name, so the old `heir` outfit changes too:** dark slate, ragged, bone hip plates, and no front panel (chain `cloth_front` is gone from this piece).
- **To wire:** the cloak swings only if `cloak_l` and `cloak_r` join `CLOTH_PANELS` (chains `cloth_cloak_l_1..4`, `cloth_cloak_r_1..4`). Until then it follows the body stiffly. Hide `back_heir_sheath` when the sword is drawn: hilt and sheath are one piece.

### Blades (`tools/make_blades.py`, 15 files, 301 KB)

`wpn_<longsword|twin|greatsword>_t<1..5>.glb`, with rows in `weapons.json` (grip, axis, tip, butt). Tiers differ by silhouette.

| Family | Tris, tier 1 to 5 | KB |
|---|---|---|
| longsword | 364, 534, 580, 626, 686 | 14 to 25 |
| twin | 268, 382, 398, 534, 570 | 11 to 21 |
| greatsword | 448, 606, 704, 742, 858 | 16 to 30 |

### Inner ink lines

Thin `shadow` strips on cloth folds, plate edges, lames, belts, hems and blade fullers, joined into the part they lie on
so they move with it. On `heir2` they add 1,790 tris (6,650 without). `HEIR2_INK=0` builds without them.

### Known issues

- 8,440 tris is above the 7-8k of earlier outfits. The harness and leg pieces are the first places to trim.
- Shawl: up to 4 vertices sit up to 33 mm inside the body in the rest-pose check. No poke-through is visible in the renders.
- Some shawl and toe-cap lines break where the strip dips under a fold.
- The right skirt panel's torn points cross the knee guard as dark spikes in three-quarter view.
- The throat cracks read as one ember mark rather than fine veins. The belts read as one wide belt, not a clear cross.
- The model is stockier than the painting, because the shared body is. Cloth is simpler than the painting's fine tatters.
- Checked at one frame each of walk and run, and at bulk 1 and lean 1 standing. No fight poses.

## Batch 8 (v8): Jamsheed's face, beard and fur collar

The 3D Jamsheed read as a pale blank mask next to his portrait (`art/portrait_jamsheed.webp`: bald, three red claw
scars on the brow, heavy brow, a big grin with teeth, a full grey beard, a black fur collar). This batch changes only
`tools/sets/jamsheed.py`. The file names, the outfit name and the piece list are unchanged, so the game needs no
change. QC stills are in `qc_v8/`:
- `jamsheed_b8_head.jpg`: front and three-quarter close-ups, and the whole figure, at his default build in the Idle pose.
- `jamsheed_b8_vs_portrait.jpg`: the front close-up beside the portrait.
- `jamsheed_b8_before_after.jpg`: before and after.

### `head_jamsheed_skull`

- **Face:** the features are sized to read from about 6 m at scale 1.2:
  - thick dark brow bars standing 6 mm proud;
  - a dark socket under each brow, so the eyes read as deep-set;
  - a bigger wedge nose;
  - a wide grin: dark lips curving up at the corners round a band of teeth (`bone_ivory`);
  - a moustache.
- **Scars:** the one red scar is now three red claw slashes over his left brow (`blood_red`).
- **Beard (new object `jamsheed_beard`):**
  - A 6 x 17 grid from sideburn to sideburn. It sits below the grin in front, then juts forward and down below the chin as a spade beard, with jagged tufts.
  - Colours: `iron_dark` (#666D7A) with `stone_grey` streaks; the moustache is `stone_grey` too.
  - It is rigid to the head and listed in the manifest's `rigid_parts`.
  - It is placed clear of the body as his default build shapes it (bulk 1.2, broad 1.2, thick_arms 1, heavy 0.6), not the base body.
- **Jaw and cheeks:** the skull's own faces from the jaw to the cheeks and sideburns are now beard-coloured (`iron_dark`).
- **Tris:** 657 to 851. **Size:** 55 KB to 107 KB.

### `neck_jamsheed_mantle`

- **Fur collar:** the standing ruff behind the head is taller (a fourth row up to ear height) and ends in jagged dark spikes (`shadow`, with `robe_charcoal` tufts). It is still open in front, where the beard is. It uses 30 columns instead of 40, to stay under budget.
- **Throat:** the front of the neck skin, under the beard, is `iron_dark`.
- **Tris:** 1462 to 1482. **Size:** 154 KB to 161 KB.

### Materials

No new material names. I used existing ones, and the game bakes colour by material name:
- `iron_dark`: the beard, jaw and throat;
- `stone_grey`: the beard streaks and moustache;
- `bone_ivory`: the teeth.

I tried `hair_grey` first. Because Jamsheed's set runs before wight's, it changed the order of the shared material list, and that rewrote `head_wight_head.glb` (same look, different bytes). So I switched to `stone_grey`, which Jamsheed already used.

### What did not work first time, and why the beard is shaped as it is

The posed check is `rigwork/mod8/posed.py`, which ray-casts through the posed figure. It showed that in the Idle pose at his default build the head drops about 4 cm and pitches forward, while the throat and upper chest come forward under the chin. There is no neck bone. Here is what I tried:

1. **A long beard rigid to the head:** it disappeared into the chest.
2. **The lower half rigid to the chest:** it slid down onto the chest.
3. **The lower half weighted to the body:** the full shape-key transfer splayed it into a wide bib.

What shipped:
- the beard is one rigid piece, short and jutting forward under the chin;
- the skin under it (jaw, cheeks, throat) is beard-coloured, so wherever the pose brings skin in front, it reads as beard.

### Checks

- **Full rebuild:** `[mod] done`. The worst clearance overall is unchanged (-73.6 mm, neck_tg_hulkmantle at lean=1). Jamsheed's head clearance went from 2.6 to 3.5 mm.
- **Files:** only `head_jamsheed_skull.glb`, `neck_jamsheed_mantle.glb` and `manifest.json` changed.
  - `neck_thrall_scarf.glb` picks up its usual internal mesh-name change on a full build; I restored it.
- **Added size:** about 58 KB of models, under the 300 KB budget.

### Known issues

- **Head shape:** the base head is long and narrow, so he still reads more gaunt than the portrait's broad face. Widening the head would mean a new skull, not a feature pass.
- **Beard in fights:** in hard head turns in the fight clips the beard is rigid to the head. Its tips can graze the fur lapels or chest. I checked only the Idle pose, by ray-cast, and front, three-quarter and side renders.

## Batch 7 (v7): the tower foes that had no outfit

Outfits for the rig kinds lesser1-5, elite1-5, guardian3 and guardian4, named exactly as the kind. Three set files,
all named `tower_*.py`: they run after every foe set except `wight.py` and the `town*` files, and use civ.py's
functions. QC stills (front and three-quarter at each default build) are in `qc_v7/`.

Shared-piece caution: civ.py caches a piece by its file name, so the first caller's parameters win. tower_lesser.py
first asked for `civ_apron("leather")` with the default hem, which would have rebuilt the smith's apron; it now uses
the smith's parameters (hem 0.40), and every pre-existing piece outside Jamsheed's is byte-identical after this batch.

### Lesser foes (`tools/sets/tower_lesser.py`): cheap, mostly reused

| outfit | who | pieces (new in bold) | tris | default build |
|---|---|---|---|---|
| lesser1 | Ash Thrall | thrall skull, tunic, bare arms/hands, shorts, bare feet; **neck_tl_ashscarf** (the thrall scarf and mouth wrap in cloth_ash) | 5,258 | lean 0.9 |
| lesser2 | Cistern Lurker | wight head, **neck_tl_collar** (iron ring with hasp and broken chain on a bare pale neck), civ soot tunic, wight bare arms and trousers, bare feet, poacher loincloth | 4,231 | lean 1.0, narrow_waist 0.4 |
| lesser3 | Forge Hand | **head_tl_flue** (bucket helm with a chimney, ember in the flue, ember eyes), **neck_tl_brazier** (gorget with a cage of bars over an ember bed), civ soot tunic and trousers, leather apron, pyre braces and gauntlets, boots | 3,940 | broad 0.9, thick_arms 0.7, bulk 0.4, narrow_waist 0.5 |
| lesser4 | Rook Sentry | **head_tl_rook** (black helm, bone beak, crest, ember eyes), **neck_tl_feathers** (feather cowl in two tiers and a feather cloak on a chain), civ charcoal tunic and sleeves, heir gloves, poacher leggings, boots | 3,649 | lean 0.5, broad 0.2 |
| lesser5 | Pyre Guard | the pyre helm, gorget, pauldrons, tabard, gauntlets and sabatons over civ soot tunic, sleeves and trousers (no new piece) | 4,559 | bulk 0.3, broad 0.3; **scale 0.9** |

- New: 6 pieces, 0.52 MB, 181-668 tris each. No new materials.
- QC: `qc_v7/v7_lesser<n>_qc.jpg`, `v7_lesser_lineup.jpg`.
- Rough: the lurker's collar shell goes 3-7 mm inside at bulk or heavy 1 (hidden skin); the brazier cage is rigid to
  the chest, so arms raised overhead can pass through its rings; the Pyre Guard's pauldrons stand a little proud over
  plain cloth; the lurker wears the wight's face; the Ash Thrall has the recoloured scarf but no rag cape.

**Jamsheed's shins** (batch 6 feedback): the shin wraps and the part of the feet piece above the ankle (the feet
region runs up the shin) are now `cloth_slate` with thin `stone_grey` bands, like the arm wraps; the bare feet stay
pale. QC: `qc_v7/v7_jamsheed_sheet.jpg`.

### Elite foes, the Sworn (`tools/sets/tower_sworn.py`)

One shared base and one signature piece each. Base (4,574 tris): **torso_ts_surcoat** (charcoal surcoat, blood
collar, belt, bone sun sigil; hides torso and neck), **skirt_ts_skirt** (two front panels riding their thighs and a
longer back panel on chains), plus civ charcoal sleeves and soot trousers, plate vambraces, greaves and sabatons, heir
gloves.

| outfit | who | signature pieces (new in bold) | tris | default build |
|---|---|---|---|---|
| elite1 | Sworn Blade | **head_ts_barbute** (steel, blood crest, open face) over head_face_base | 5,939 | lean 0.5, narrow_waist 0.3 |
| elite2 | Sworn Maul | **neck_ts_sunmantle**, **shoulder_l/r_ts_pauldron**, **head_ts_hood** with **head_ts_eyes** (ember) | 5,823 | bulk 1.0, broad 0.8, heavy 0.6, thick_arms 0.6 |
| elite3 | Sworn Keeper | head_ts_hood with **head_ts_mask** (bone mask, ember eyes) | 4,960 | lean 0.6 |
| elite4 | Sworn Warden | **head_ts_tallhelm** (ember slit, bone sun on the crown), **neck_ts_cloak** (bone sun on the back) | 5,956 | broad 0.4, bulk 0.2 |
| elite5 | Sworn Keeper II | neck_ts_cloak, head_ts_hood, head_ts_eyes | 5,581 | lean 0.3 |

- New: 11 pieces, 0.60 MB, 12-928 tris each. No new materials; no `scale`.
- QC: `qc_v7/v7_elite<n>_qc.jpg`, `v7_sworn_lineup.jpg`.
- Rough: the front skirt stops above the knee (the plate knee cops poked through a longer hem) and is pushed out over
  the greaves, so `plate.py` must be in the same build; at the deepest sprint frames the raised thigh's steel shows a
  little at the skirt split and the cloak passes through the trailing leg (renders without springs); the surcoat has
  6 vertices 6 mm inside at bulk 1 (hidden); elite1's crest is a thin line from dead front; hunch and long legs are
  left to the rig.

### Tower bosses guardian3 and guardian4 (`tools/sets/tower_guardians.py`)

| outfit | who | pieces (all new except the reused guardian5 gloves) | tris | default build |
|---|---|---|---|---|
| guardian3 | Gravemaul, "The weight of the mountain" | head_tg_gravehelm (bone tombstone face plate, ember eyes), neck_tg_hulkmantle (bone humps, spined back), torso_tg_gravecage (bone ribs, ember bars), shoulder_l/r_tg_boneslab, arms_tg_boneplates, legs_tg_gravewraps (ash wraps, bone knees), feet_tg_bonefeet, skirt_tg_bonetassets (charcoal kilt, bone blades) | 4,568 | bulk 1.4, heavy 1.2, broad 1.4, thick_arms 1.3; **scale 1.2** |
| guardian4 | Keeper of the Grave Gate, "None have passed" | head_tg_widowhelm (bone crown, ember eyes), neck_tg_widowveil (soot veil down the back), torso_tg_widowbodice (high collar, bone boning, red lacing), shoulder_l/r_tg_widowspaulder, arms_tg_widowgauntlets, legs_tg_widowgreaves, feet_tg_widowsabatons, skirt_tg_widowgown (navy, 6 columns riding the legs, red slit lining, hem and sash) | 3,949 | lean 0.9, narrow_waist 0.8; **scale 1.18** |

- New: 18 pieces, 1.08 MB, 42-1,064 tris each. No new materials. From `inputs/boss_gravemaul.jpg` and
  `inputs/char_widow.jpg`.
- QC: `qc_v7/v7_guardian3_qc.jpg`, `v7_guardian4_qc.jpg` and their `_sprint.jpg` strips (gown and tassets ride the thighs).
- Rough: only Idle and Sprint_A at the default builds were looked at; the hulk mantle sits 0.4 mm into the body at
  default and is the batch's worst slider case (-73.6 mm at lean 1, a build Gravemaul never uses); limbs and torso
  go 15-27 mm inside at lean 1 (as guardian5); the widow's veil hangs on her back only (ember eyes rather than a pale
  face) and stands out stiffly without springs; her sabatons' top edge is ragged black on black; her spaulder spikes
  point outward rather than up.

### Batch 7 totals
12 new outfits; 35 new pieces, about 2.2 MB (lesser 0.52, Sworn 0.60, guardians 1.08), under the 3 MB budget; every
new piece under 1,100 tris. Every hooded or helmed head has a face or ember eyes. Not tested in Godot from here.

---

## Batch 6 (v6): faces, the hero's back, Jamsheed's wraps

Pushed one item per commit; QC stills in `qc_v6/`.

### 1. Hooded foe faces
In game the foes' hoods hide the body's face and the opening read as an empty black hole. Each hooded outfit now has
a slot `face` piece (layer underclothes, rigid to `head`), built in its own set file and added to its outfit:

| file | tris | what |
|---|---|---|
| head_keeper_face | 52 | a `shadow` eye slot over the visor with two `ember` almond slits |
| head_seer_face | 52 | the same over the bandaged face |
| head_hexer_face | 24 | two `shadow` eye holes in the veil, an `ember` slit in each |
| head_bandit_face | 132 | a `skin_bare` eye band with dark eyes and a doubled indigo band on the mask's top |
| head_poacher_face | 172 | a `cloth_slate` lower-face wrap, a `skin_bare` eye band and dark eyes |

- The keeper's hood no longer hides the `face` slot (`hides_slots` is now `["hair"]`); the other hoods only hid hair.
- The hoods already fill their openings, so keeper/seer/hexer got eyes on the existing shadow rather than a new face plane.
- Checked at default, bulk 1, lean 1 and heavy 1 (Idle): nothing pokes through the hoods.
- QC: `qc_v6/v6_face_<outfit>.jpg` (close front, close 3/4, front/side/back).
- Rough: the keeper's shadow slot barely shows against the navy visor; the ember eyes carry it.

### 2. Town face
The shared face (`build_face()` in `tools/sets/face_hair.py`) read mask-like up close. The eyes are now small almonds
(25 x 14 mm, were about 40 x 34) with the inner corners 19 mm off centre, under a thicker brow bar; the nose is a flat
five-face wedge whose two sides shade differently, and the mouth line is wider. Same file names, so no outfit changed;
the beards are kept.

| file | tris before | after |
|---|---|---|
| head_face_base | 427 | 437 |
| head_town_face_embereye | 439 | 449 |
| head_civ_face_beard_white / _dark | 651 | 661 |
| head_civ_face_beard_grey_short | 591 | 601 |

- QC: `qc_v6/v6_town_face_after_before.jpg` (face demo, elder, fisher, smith; after above, before below).

### 3. The hero's back
The heir's back read as a flat grey slab with small black rectangles. Changed in
`../heirclothes/tools/make_heir_clothes.py` (and `shirt_back` added to `torso_heir_shirt` in `tools/make_modular.py`):
- The black rectangles were the `belts` and `strap` objects: stair-stepped copies of body faces, with the hip belt
  cutting through the back skirt's top edge. Both are now clean bands; the hip belt sits over the skirt top.
- A bevelled `leather` baldric from the left shoulder to the right hip with a steel buckle low on the back.
- A new `shirt_back` part: a spine seam, two folds over each shoulder blade and one above the belt.
- The back sheath is shorter (to mid-back), thicker and closer in, with a steel throat and chape; hilt unchanged.
- The scarf's back hem is torn to points instead of square notches; the pauldron's mantle is grey only as a ragged
  hem band instead of scattered squares.

| file | tris before | after |
|---|---|---|
| torso_heir_shirt | 1,070 | 1,366 |
| neck_heir_scarf | 562 | 590 |
| shoulder_l_heir_pauldron | 378 | 378 |

- QC: `qc_v6/v6_heir_back_after_before.jpg` (front, 3/4 back, back, close-up, Running_A from behind; after above).
- Rough: leather, navy and shadow are all near-black, so the new detail reads through relief, the ink outline and the
  steel fittings rather than colour; the hip belt is slightly wider at the back; lean 1 and Walking_A not rendered.
  The fused one-mesh heir in `heirclothes/` was not re-exported.

### 4. Jamsheed's wraps
`arms_jamsheed_wraps` and `hands_jamsheed_wraps` read pure white in game. The arm wraps are now `cloth_slate` with a
thin `stone_grey` trim band about every 6 cm; the hand wraps are `cloth_slate`. Tris unchanged (1,038 and 520). His
bare skin (`skin_ash`, fingers and upper arms) stays pale as in the art, and the shin wraps keep `stone_grey`.
- QC: `qc_v6/v6_jamsheed_sheet.jpg`.

### Batch 6 totals
Five new face pieces (432 tris, 129 KB) and 11 rebuilt pieces; every other file is byte-identical.
Not tested in Godot from here.

---

## Batch 5 (v5): Jamsheed, the town cast, the new cast, villagers

Outfits are named exactly as the rig kind in `game/data/rig.json` `figures`, so the game picks them up with no code.
Pushed in reviewed parts; QC images are in `qc_v5/` (JPEG, to keep the folder small).

### Part 1: Jamsheed, and the sprint fixes

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| jamsheed | bald pale skull with a stern face and one blood-red scar, shaggy two-layer fur mantle with a standing ruff and a heavy torn cloak to the calves (two halves on chains, blood-dark hem), pale chest with crossed straps and a red spiral disc, wrapped arms with layered bracers, fingerless wraps, baggy torn black trousers with shin wraps, sandals, sash + three stacked belts + two layers of plate tassets per thigh + a long torn tail on his right | 6,936 (8 pieces, 0.70 MB) | bulk 1.2, broad 1.2, thick_arms 1.0, heavy 0.6; **scale 1.2** | inputs4/char_jamsheed_apose2.jpg |

- Weapon-free, as asked. New materials: `skin_ash` #D3D5D9 (his pale skin, near-white band), `blood_red` #A3201A
  (accent). One review round: the mantle was a thin collar and is now the art's broad dark triangle; the forehead
  stripes became one scar; a barely visible shoulder-lame piece was dropped.
- QC: `qc_v5/v5_jamsheed_vs_art.jpg`, `v5_jamsheed_sheet.jpg`, `v5_jamsheed_sprint.jpg`.
- Known issues: the ears push the skull grid out (a faint line down each side of the face); the fur reads as glossy
  tufts rather than feathers; with bulk or lean at 1, 1-8 strap/shin-wrap vertices sit 1-10 mm inside (hidden).

**Sprint fixes** (no file, slot, layer or material changed):
- seer, hexer: the gown/robe front is now two halves, each riding its own leg (1.5 cm overlap hides the slit); sides
  ride their own leg, the back splits between the legs, the lower leg carries the cloth below the knee
  (seer skirt 1,358 -> 1,382 tris, hexer 1,250 -> 1,266).
- wight: coat panels take lower-leg weight below the knee; the left side panel follows the left leg.
- pyre, keeper: a centre split opened a 15-20 cm gap in Idle and broke the cross/sigil, so they stay one tabard with
  more thigh weight (0.9) and lower-leg weight near the hem.
- guardian1, guardian5: each side of the centre column follows its own thigh, blended over 6 cm.
- guardian2 (duelist) streamers: 6 chain bones instead of 4, the body holds only the top 6% (was 8-10%), and they hang
  4-6 cm further back and out, clear of the arm's swing.
- QC: `qc_v5/v5_fix_<outfit>_before_after.jpg` (Sprint_A before over after, then Idle sheets before/after) and
  `v5_fix_guardian2_walk_idle_before_after.jpg`.
- Still rough: the seer's raised knee shows a little through the gown at full lift; keeper's sigil and pyre's cross
  distort mid-stride; seer and hexer show a faint centre line in Idle. With the render's stand-in springs (no
  collision) guardian2's streamers drop onto the legs in Walking_A; untested in Godot.

### Part 2: the civilian kit and the named town cast

`tools/sets/civ.py` is a shared kit of parametric civilian pieces; each call builds one piece per colour once and
returns its file name, so NPCs share files (its header documents every function, parameter and colour).
`tools/sets/town.py` assembles the nine town outfits from it. Run them after `face_hair` and `plate` (the file names
sort that way). Kit pieces in this part (tris): faces with beards `head_civ_face_beard_white/_dark/_grey_short`
(591-651); hair `hair_civ_balding_dark` 330, `crop_dark` 312, `long_grey` 796 (clumped strands); open hoods
`head_civ_hood_charcoal/_bone/_cloakslate/_navy` 292 (hide hair, face shows); `head_civ_cap_blood` 312,
`head_civ_hat_brown` 264 (hair shows under both), `head_civ_headscarf_ash` 139 (hides hair, white fringe); shawls
`neck_civ_shawl_blood/_ash` 332, `neck_civ_cloak_cloakslate` 632, `neck_civ_ragcape_navy` 442; tunics
`torso_civ_tunic_<charcoal|bone|ash|linen|slate|soot>` 720, `torso_civ_tunic_ash_caps` 876 (cap sleeves),
`torso_civ_vest_brown` 524 (armour layer); `arms_civ_sleeves_<charcoal|bone|soot>` 710, `arms_civ_rolled_<linen|slate>`
534; `legs_civ_trousers_soot` 630; `feet_civ_boots_leather` 416, `feet_civ_shoewraps_leather_ash` 528; gowns
`skirt_civ_gown_<charcoal|bone|soot>` 1,052 (6 overlapping columns, each riding its own leg), aprons
`skirt_civ_apron_leather` 252 (bib) and `_brown_nobib` 172 (armour layer, over a gown). Town-only:
`head_town_face_embereye` 439 (Oswin's face plus an ember strip behind the sallet's visor slit).

| outfit | who | look | tris | default build |
|---|---|---|---|---|
| npc_elder | Elder Maren | white beard, charcoal hood, tunic, sleeves and gown, blood-red shawl | 4,803 | lean 0.6 |
| npc_alchemist | Sister Wren | bone hood, tunic, sleeves and gown, brown apron | 4,419 | lean 0.4, narrow_waist 0.3 |
| npc_smith | Brannoc | dark beard, balding, ash cap-sleeve tunic, bare arms, black leather bib apron | 3,155 | thick_arms 1.2, broad 0.9, bulk 0.8 |
| npc_store | storekeeper | crop hair, red cap, linen tunic with rolled sleeves, brown vest | 3,883 | bulk 0.6, heavy 0.6 |
| npc_fisher | Old Tam | grey short beard, long grey hair, wide brown hat, slate tunic, rolled sleeves, shoe wraps | 4,063 | lean 0.5 |
| npc_ranger | Warden Isolde | slate hood and long cloak, soot tunic and sleeves, brown jerkin | 4,359 | lean 0.6, narrow_waist 0.2 |
| npc_nan | Nan Harrow | ash headscarf and shawl, soot tunic, sleeves and gown | 4,426 | heavy 0.5, bulk 0.3; **scale 0.9** |
| npc_oswin | Keeper Oswin | the plate set with ember visor glow, soot tunic and sleeves under it, heir gloves, navy rag cape | 5,808 | bulk 0.4, broad 0.5 |
| npc_task | task-giver | navy hood and rag cape, ash tunic, soot sleeves | 3,637 | lean 0.3 |

- New material: `hair_white` #DCD8D0. Everything else reuses existing names.
- 2.08 MB of new .glb (43 pieces) for this part.
- One review round: the wide hat's lumpy crown became a clean crown with a band; the long hair became clumped strands;
  the apron columns now follow the same legs as the gown columns under them; vest lapel and smith armholes cleaned up.
- QC: `qc_v5/v5_town_lineup.jpg`, `v5_town_heads.jpg`, `v5_npc_<name>_sheet.jpg` and `_sprint.jpg`.
- Known issues: in Sprint_A Wren's apron still dips behind her gown in some frames and the trousers show between gown
  columns now and then; the shared face piece reads a little mask-like under a hood (large dark eyes); a few skin
  flecks may show on top of the smith's shoulder (may be the preview renderer); the vest lapel keeps a small step at
  the very top. With a slider at 1 some tunic/sleeve/trouser vertices sit up to 8 mm inside, the vest -22 mm and the
  long hair -26 mm at lean 1 (hidden; same class as the heir shirt). At the default builds nothing is inside.

### Part 3: the new cast

`tools/sets/town_cast.py` (named to sort after `civ.py`; it calls the kit and some of its helpers) builds a few pieces
of its own and new colour variants through the kit.

| outfit | who | look | tris | default build |
|---|---|---|---|---|
| npc_hobb | Old Hobb, the Gravekeeper | grey stubble, balding white hair, ash shawl, soot tunic and sleeves, brown vest, long brown coat with a grave-mud hem | 5,313 | lean 0.8 |
| npc_kayleigh | Kayleigh, a lit child | face, dark plaits, blood-red scarf with ember edges, charcoal cloak, ash tunic and dress, bone sleeves | 5,131 | lean 0.3, narrow_waist 0.2; **scale 0.78** |
| npc_ketch | Brother Ketch, Ember Warden | tonsure, ash rag cape with mantle, charcoal robe, ember cord sash | 4,975 | lean 0.4, broad 0.2 |
| npc_dunn | Ledger Dunn, Head Tallyman | crop hair, navy wide hat with a bone band, stiff bone collar, navy coat, chest chain, ledger and satchel on the hip | 4,851 | lean 0.7, narrow_waist 0.4; **scale 1.06** |
| npc_tyler | Tyler, the Hush-Boy | navy hood, blood-red hush cloth over the mouth, bone smock and short skirt, navy rag cape, shoe wraps | 4,418 | lean 0.6; **scale 0.9** |
| npc_daz | Daz the Pedlar | dark beard, brown cap, slate tunic, bone vest, rolled sleeves, belt with four pouches and a back pack | 4,467 | bulk 0.9, heavy 0.8, broad 0.3 |

- Own pieces: `hair_cast_plaits` 616, `neck_cast_scarf` 96, `neck_cast_collar` 160, `torso_cast_ledger` 160,
  `mask_cast_hush` 37 (a new slot `mask`; the game only needs a slot for `hides_slots`), `skirt_cast_sash` 80,
  `skirt_cast_pedlar` 360. Kit variants: gowns brown (grave-mud hem), ash, navy; short skirt bone; cloak charcoal;
  rag cape ash with mantle; tunic and sleeves navy; vest bone; hat navy; cap brown; hair balding white.
- New material: `grave_mud` #8A7E6C.
- 0.96 MB of new .glb (19 pieces).
- QC: `qc_v5/v5_cast_lineup.jpg`, `v5_npc_<name>_sheet.jpg` and `_sprint.jpg`.
- Known issues: no hunch in the meshes (Hobb's and Ketch's hunch must come from the rig); Kayleigh's short cloak
  stands a little stiff in side view; Ketch's charcoal robe is close in value to Dunn's navy coat; the rigid hip
  boxes (Dunn's ledger, Daz's pouches) may brush the gown or thigh at full sprint. Kit variants are cached by name, so
  a later caller must use the same parameters for a name that already exists (`head_civ_hat_navy` carries the bone
  band because town_cast called it first).

### Part 4: villagers

`tools/sets/town_villagers.py` (needs `town_cast.py` too: it reuses its strap and box helpers).

| outfit | look | tris | default build |
|---|---|---|---|
| npc_villager0 | bareheaded working man: crop hair, bone tunic, rolled linen sleeves, soot trousers, boots | 3,039 | broad 0.4, bulk 0.2 |
| npc_villager1 | brown felt cap over crop hair, soot tunic and sleeves, brown vest, shoe wraps | 4,171 | heavy 0.4, lean 0.2 |
| npc_villager2 | woman in a blood-red headscarf, linen tunic, rolled sleeves, soot gown, brown apron, satchel on a strap | 4,170 | narrow_waist 0.4, lean 0.2 |

- New pieces: `head_civ_headscarf_blood_dark` (139 tris) and `torso_vil_satchel` (80 tris), 52 KB; the rest is reused.
- QC: `qc_v5/v5_villager_lineup.jpg`, `v5_npc_villager<n>_sheet.jpg`, `v5_npc_villager2_sprint.jpg`.
- Known issues: from a distance the red headscarf can read as red hair; the satchel sits close to the gown in the sprint.

### Batch 5 totals
- 36 outfits and 189 pieces in `manifest.json`; batch 5 adds 19 outfits (jamsheed + 18 NPCs) and about 3.8 MB of new
  .glb (Jamsheed 0.70, town 2.08, new cast 0.96, villagers 0.05), under the 6 MB target. Every piece is under 2,000
  tris and every outfit under 7,000.
- A plain run of `make_modular.py` (no MOD_SETS) rebuilds all of it; an unchanged set rebuilds byte-identical files.
- Not tested in Godot from here: the outfits are picked by rig kind with no code, but held props (staffs, rods,
  hammers, satchels as KayKit gear) are whatever the game hangs on the hands.

---

## Batch 4 (v4), part 1: fixes, wight, pyre

Three builder agents at a time; I review each against its art and its walk/sprint frames before it is built in.
Batch 4 is pushed in reviewed parts; later parts add the remaining foes and the tower bosses to this section.

### Fixes
- **Thrall face** (`sets/thrall.py`): `head_thrall_skull` is now its own 26x13 grid round the head (rounder cranium,
  narrower jaw, softer brow) with the whole face below the brow in `shadow` and the ember eyes the only bright faces;
  the mouth scarf is a loose grid ring up to just under the eyes, with sag and fold tucks. Skull 331 -> 827 tris,
  scarf 353 -> 668; thrall total ~5,860.
- **Sleeve vs vambrace** (`sets/plate.py`): the vambrace starts lower on the forearm and the elbow end flares 13 mm
  more; no graze in Running_A or Sprint_A. Tris unchanged.
- **Skirts follow the legs** (`make_heir_clothes.py`, `sets/bandit.py`, `sets/thrall.py`): front and side panels
  take weight from their own thigh, building to 0.85 from mid-thigh down (part on the lower leg below the knee); back
  panels follow the trailing legs at 0.45; heir apron 0.4 on both. So the raised thigh carries the panel even with
  springs off. Geometry unchanged. Remaining: at hard hip flex the top of the heir side panel still meets the thigh
  at the hip crease. (The fused heir in `heirclothes/` was not re-exported; the modular pieces carry the fix.)

### New outfits

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| wight | head, scarf, coat, coat skirt (4 panels), bare arms, hands, trousers, sandals | 5,377 | lean 0.5, broad 0.2 | inputs4/foe_wight_apose.jpg |
| pyre | helm, gorget, cuirass, 2 pauldrons, braces, gauntlets, greaves, sabatons, tabard | 4,802 | bulk 0.3, broad 0.4 | inputs4/foe_pyre_apose.jpg |

- Wight: spiky grey hair, black scarf with goggles, chest strap with a glowing lamp, torn stained bone-white coat
  open over the right leg, navy trousers, ankle wraps, sandals.
- Pyre: dark plate (its own `iron_pyre`, not the light plate set), bucket helm with visor slit and ember eye, white
  X straps, ember glow at ribs and elbows, hip-wide white tabard with a black cross (3 columns, each following its
  thigh) over torn side and back flaps.
- New materials, each in one cel band: `hair_grey` #8A9098 (mid), `leather_brown` #5A4A3C (dark), `iron_pyre`
  #414856 (dark), `iron_grey` #8E949E (mid).

### v4 QC (part 1)
`qc/v4_wight_vs_art.png`, `qc/v4_wight_walk_sprint.png`, `qc/v4_pyre_vs_art.png`, `qc/v4_pyre_walk_sprint.png`,
`qc/v4_fix_thrall_face.png`, `qc/v4_fix_vambrace_run.png`, `qc/v4_fix_skirts_sprint.png` (before/after rows).
Sprint_A vs Sprint_B: `../basebody/qc/Sprint_A_vs_B_side8.png`.

### Part 2: brute, hexer, seer (+ a material fix)

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| brute | stone helm, collar, chest slab with chains, 2 boulder pauldrons, stone arms with hanging chains, gauntlets, pillar legs, stone feet, shard kilt | 5,354 | bulk 1.4, heavy 1.0, broad 1.3, thick_arms 1.2; **scale 1.1** | inputs4/foe_brute_apose.jpg |
| hexer | peaked hood with veil, long torn cape, tunic with bones and herb bag, sleeves, hands, robe (3 front columns), leg wraps, boots | 5,931 | lean 0.8 | inputs4/foe_hexer_apose.jpg |
| seer | cream hood with bandaged face, mantle with ragged overcloak, corset bodice, flared sleeves, gloves, floor-length gown, hose, bare feet | 5,441 | lean 0.7 | inputs4/foe_seer_apose.jpg |

- New materials: `stone_pale` #E4E0D8, `stone_grey` #868991, `iron_black` #1D1E23, `blood_dark` #7A1A14 (brute);
  `bone_ivory` #E8E0CA (hexer); `robe_charcoal` #3B4050, `brass_dark` #5E5838, `paper_bone` #E9E1CC (seer).
- **Material fix:** bandit and thrall both defined `cloth_ash` with different colours (#B4B2AC / #4A5560), so the
  thrall's dark shorts were built light grey. The thrall's is now `cloth_soot` #4A5560. Set builders now must not
  redefine an existing material name.
- Review rounds: hexer/seer front panels showed their rim edge-on in side view (now curve back round the thigh);
  hexer cape hem widened past the elbows.
- QC: `qc/v4_brute_vs_art.png`, `qc/v4_brute_walk_sprint.png`, `qc/v4_hexer_*`, `qc/v4_seer_*`.
- Known issues: the brute's "MASONIK" lettering is left out; its rigid stones sit up to -27 mm at lean 1 and the
  shard kilt sticks out a little in Sprint_A. The seer's floor-length gown is passed through by the raised and the
  back-kicked leg in Sprint_A (hexer's robe less so). Hexer veil reads slightly beaked in 3/4; seer hood has a mild
  peak.

### Part 3: keeper

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| keeper | white hood with black visor, mantle with a draped dark cloak (two halves on 3-bone chains), robe with belts and chest book, bracers, thigh plates, pointed shoes, tabard with sigil; reuses `hands_heir_gloves` | 4,501 | lean 0.4, broad 0.3 | inputs4/foe_keeper_apose.jpg |

- New materials: `cloak_slate` #3A464B, `plate_pale` #D9DCDF (`paper_bone` shared with the seer).
- Two review rounds: the cloak first came as a new "cape" slot the game does not know (now inside the neck piece) and
  then stood off the body like boards (now drapes from the shoulder blades with a torn hem).
- QC: `qc/v4_keeper_vs_art.png`, `qc/v4_keeper_walk_sprint.png`.
- Known issues: torso piece -11.5 mm at default (7 vertices at the hip crease, hidden); the tabard leans with
  whichever thigh rises in Sprint_A.

### Part 4: poacher and guardian2 (the duelist, tower boss)

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| poacher | antlered hood, shaggy two-layer fur mantle with bone clasps and slate cape, tunic with belts, rope, quiver and bow, arm wraps, leggings, foot wraps, loincloth | 5,519 | lean 0.5, broad 0.2 | inputs4/foe_poacher_apose.jpg |
| guardian2 | bandaged head, white hood, navy chest with ember cracks, bandaged arms/hands/legs, spiked cuffs, loincloth with long navy back panel and two ground-length streamers | 6,007 | lean 0.8, narrow_waist 0.3; **scale 1.15** | inputs5/boss_duelist_apose.jpg |

- New material: `antler_dark` #24262B.
- Review: the poacher's mantle first barely read; one round made it the art's dominant shaggy shape.
- QC: `qc/v4_poacher_*`, `qc/v4_guardian2_*`.
- Known issues: `neck_guardian2_hood` reports 1-3 vertices up to 25 mm inside in every clearance case (cause not found;
  hidden region, nothing shows in renders); the duelist's streamers hang stiffly on unsprung chains and can be grazed by
  the arm; its ember cracks read as patches. The poacher's cape lifts with the trailing leg in Sprint_A.

### Part 5: guardian1 (cinder warden) and guardian5 (regent), tower bosses

| outfit | pieces | tris | default build | from |
|---|---|---|---|---|
| guardian1 | iron lantern-cage head with chimney and embers, cape from both shoulders, white surcoat with belts, dark plate arms, gauntlets, greaves, sabatons, hip-wide tabard with brown cross | 6,834 | bulk 0.6, broad 0.6, thick_arms 0.4; **scale 1.2** | inputs5/boss_cinder_warden_apose.jpg |
| guardian5 | skull face with black hair and spired crown, high collar and huge torn cloak, slate chest with black ribcage, bone pauldrons, bone arm and leg plates, black gloves, bone sabatons, slate front panel between torn tassets | 5,680 | lean 0.7, narrow_waist 0.3, broad 0.3; **scale 1.2** | inputs5/boss_regent_apose.jpg |

- No new materials: both reuse existing names and colours.
- Review: the warden's tabard first came as a narrow strip and its cape showed on one side only; one round fixed both.
- QC: `qc/v4_guardian1_*`, `qc/v4_guardian5_*`.
- Known issues: the warden's cross is smaller than the art's, its cage bottom ring sits as a wide flat bowl, and its
  gauntlets are 1.8 mm inside at default; the regent's pauldron fins barely read. Both: 18-27 mm dips at lean,
  heavy or narrow_waist 1 (hidden; same pattern as the heir shirt's), and the front panels cross a raised thigh
  slightly in Sprint_A.

### Batch 4 totals
Ten new outfits plus heir, plate, bandit, thrall: 121 pieces in `manifest.json`, outfits listed under `outfits` with
their default builds (and `scale` for brute 1.1, guardian2 1.15, guardian1 1.2, guardian5 1.2; the game applies it).
Every outfit is under budget (foes < 6,000 tris, bosses < 8,000). Not yet tested in Godot.

### Known issues (part 1)
- A raised thigh in Sprint_A still passes partly through the hem of pyre's tabard and wight's left-front coat panel.
- Clearance at extreme sliders (rest pose, hidden regions, no poke-through in renders): pyre cuirass -33.6 mm (one
  vertex, lean 1), greaves about -20 mm (lean 1, narrow_waist 1), braces -17 mm; wight coat about -10 mm. At the
  default builds nothing is worse than -1.5 mm.
- Pyre's ember seams follow the body's faces, so their edges are a little jagged; wight's chest strap is thin from the
  front.

---

## Batch 3 (v3): what's new

This batch was built by four builder agents working in parallel. Each wrote one plug-in set file in `tools/sets/`, and I reviewed every set against its art and its walk/run renders, with one fix round for the face and one for the bandit. One combined run of `tools/make_modular.py` then builds everything: the body, the heir, the test pieces and all four sets. Every existing file name and every existing manifest field is kept.

### 1. Stronger sliders
- **The six shape-key deltas are now 2.2× the v2 deltas** (`shape_key_gain` in the manifest). Full bulk is about +26% girth; the largest move is 42 mm on bulk, 35 mm on heavy and 29 mm on broad.
  - Height and joints are still fixed. The only vertical moves are up to 16 mm of girth on the horizontal T-pose arms.
  - The keys are re-transferred to every piece.
- **Rigid steel now follows the build:** a least-squares translation plus a uniform scale about the part's centre, so plate grows with a bigger build.
- **The body's bare skin is now #C69C7E,** to match `skin_face`.

### 2. New manifest fields
- **`outfits`:** each outfit's pieces and its default build.
- **`hides_slots` per piece:** hoods and helms hide `hair`, and the heir hood also hides `face`.
- **`equip_key` per piece (`<slot>.<layer>`), plus an `equip_rule`:** one piece per equip key. So vambraces (`arms.armour`) can be worn over the heir sleeves (`arms.underclothes`), and greaves over trousers.
- **`body_regions.json` gets `hides_slots_rule`.**

### 3. Outfits

| outfit | pieces | tris | default build |
|---|---|---|---|
| heir | 9 (unchanged) | 6,107 | — |
| plate | 7 plate pieces + heir sleeves, gloves and trousers | 4,343 | bulk 0.4, broad 0.3 |
| bandit | 8 `*_bandit_*` | 5,061 | lean 0.3, broad 0.3 |
| thrall | 8 `*_thrall_*` | 5,045 | lean 0.8 |
| face_demo / face_demo2 | `head_face_base` + `hair_short_messy` / `hair_topknot` | 763 / 859 | — |

- **Face and hair** (`sets/face_hair.py`):
  - `head_face_base` (slot `face`, 427 tris): a stylised cel face that wraps the head and neck. Its almond eyes are faces of the face mesh in the material `eyes`, and its skin is the material `skin_face`.
  - `hair_short_messy` (336 tris) and `hair_topknot` (432 tris): slot `hair`, material `hair`, rigid to `head`.
- **Plate** (`sets/plate.py`): every piece is under 600 tris. They are built from lofted rings sized by ray casts against the body, not body shells, so no muscle shows through, and they have turned-out rims.
  - `head_plate_sallet` (visor slit, flared tail) and `torso_plate_cuirass` (breast with a ridge, back, gorget, arming-doublet fill, spaulders, a 3-lame fauld, side straps).
  - `arms_plate_vambraces`, `legs_plate_greaves` (cuisses, poleyns with wings, greaves), `feet_plate_sabatons`, and `shoulder_l_plate_pauldron` / `shoulder_r_plate_pauldron`.
- **Bandit** (`sets/bandit.py`, from `inputs4/foe_bandit_apose.jpg`):
  - a peaked indigo hood with the face in shadow;
  - a scarf with a hanging tail on a 4-bone chain;
  - a white tunic with crossed bandoliers, belts and a pouch;
  - an open-front white skirt with chains;
  - wrapped arms, fingerless gloves, knee-pad trousers, foot wraps.
  - New colours: cloth_indigo, cloth_white, cloth_ash, iron_dark, skin_bare.
- **Thrall** (`sets/thrall.py`, from `inputs4/foe_thrall_apose.jpg`):
  - a bald pinned skull with ember eyes;
  - a navy mouth scarf;
  - a torn white tunic showing ribs;
  - rag tails and loincloth on chains;
  - bare pale arms with wrist cords and stone shackle discs;
  - torn shorts, bare feet with cords.
  - New colours: skin_pale, skin_dusk, cloth_linen, stone.

### v3 QC (`qc/`)
The default builds are applied. The animation renders use the committed `anims_slim.glb` (28 clips).
- `v3_outfits_vs_art.png`: heir, plate, bandit and thrall turnarounds (front, side, back) next to their art. The plate set has no art; it's our own design.
- `v3_plate_builds.png`: the plate set at default (keys 0), bulk 1 and lean 1.
- `v3_face_hair_closeup.png`: the face with each hair piece, front and 3/4. This one is rendered without `--two-sided`, which draws false rings round material borders (the eyes) in this preview renderer only.
- `v3_walk_run.png`: plate, bandit and thrall, Walking_A and Running_A, 4 frames each.

### Known issues (v3)
- **Skirts with the springs off:** the raised thigh in Running_A passes through the front skirt panels of the heir, bandit and thrall. The game's cloth springs on the `cloth_*` chains are meant to swing them clear; this is not yet tested in Godot.
- **Clearance table:**
  - The cuirass's hidden doublet fill dips up to 11 mm inside the body at bulk, heavy or broad 1. The torso is hidden, and nothing shows in the renders.
  - The heir shirt's old armpit spots are unchanged (down to −32 mm at lean 1). They sit over skin that is hidden.
  - The thrall tunic dips to −9 mm in the armpit at lean 1.
  - The face piece has 0 vertices inside the body in every case.
- **Plate in motion:** when the elbow bends hard in the run, the heir sleeve can graze the vambrace's top edge, and the fauld lames crumple slightly at the deepest stride.
- **Hair:** one nape tip of `hair_short_messy` is 2.8 mm inside the neck at heavy 1.
- **Thrall:** the face is coarse and the mouth scarf reads a little like a visor. The feet are the mannequin's, with no modelled toes.
- **Whites read grey** in these Workbench renders: cloth_white and cloth_linen are set near-white in the files.
- **Size:** `modular/` is about 8.9 MB: 37 pieces (2.1 MB) plus the QC images.

### How to add an outfit set now
Write `tools/sets/<set>.py`. It runs inside `make_modular.py`'s globals: build the objects with `shell()`, `grid_obj()`, `wrap_out()`, `body_weights()` and `add_chain()`, then append to `PIECES`, `OUTFITS` and `FITTED_EXTRA`. Run `MOD_SETS=<set> blender ... make_modular.py -- ... <scratch_out> <scratch_qc>` while working on it. A plain run, with no MOD_SETS, rebuilds everything into `modular/`. The full API and the rules that builders follow are in the set files and below.

---

# v2: the heir as a modular character

The heir is rebuilt as one **base body with build sliders** plus **outfit pieces by slot**. Every file uses the same
skeleton, so armour sets, builds driven by stats and customisation can be mixed at run time.
Two test pieces, a breastplate and an open-face helm, show that swapping works.

Built by `tools/make_modular.py`. It runs `../heirclothes/tools/make_heir_clothes.py` (the pass-2 clothes) up to that
script's fuse step and takes over from there:

```
blender -b --factory-startup -P tools/make_modular.py -- ../basebody/base_slim.glb ../heirclothes/tools/make_heir_clothes.py . <qc_dir>
```

## Files

| file | slot | layer | tris | size | hides body regions |
|---|---|---|---|---|---|
| body.glb | — | skin | 4,499 | 257 KB | — |
| head_heir_hood.glb (hood, lining, face wrap, eye band) | head | cloak | 349 | 45 KB | head_top, face_upper, face_lower |
| neck_heir_scarf.glb (cowl + loose drape) | neck | cloak | 562 | 58 KB | neck |
| torso_heir_shirt.glb (shirt, belts, cross strap, sheath) | torso | underclothes | 1,070 | 102 KB | torso |
| arms_heir_wraps.glb (sleeves, ember wraps) | arms | underclothes | 654 | 66 KB | upper_arms, forearms |
| hands_heir_gloves.glb | hands | underclothes | **520** (was 1,924) | 39 KB | hands |
| legs_heir_trousers.glb (trousers + kneecops) | legs | underclothes | 822 | 60 KB | legs |
| feet_heir_boots.glb (boots + toe caps) | feet | underclothes | 394 | 35 KB | feet |
| skirt_heir_tabard.glb (3 panels + apron, 16 chain bones) | skirt | cloak | 1,358 | 101 KB | — |
| shoulder_l_heir_pauldron.glb (pauldron, neck guard, arm mantle) | shoulder_l | armour | 378 | 51 KB | — |
| torso_plate_test.glb | torso | armour | 450 | 118 KB | torso |
| head_helm_test.glb (open-face sallet) | head | armour | 94 | 30 KB | head_top |

- **The full heir is 6,107 triangles.** Every body region is hidden under his outfit, so the body draws nothing.
- With the swap set on (plate and helm in place of the shirt and hood), the face, the lower face and the neck show bare skin.
- `manifest.json` has, for every piece: slot, layer, file, tris, bytes, bones weighted, cloth chains, materials, regions hidden, shape keys, rigid parts, the KayKit rest check (0.0 everywhere) and the licence.

## Skeleton

- Every file has the same 41 KayKit bones, with the same names, parents and rest pose (checked: 0.0 change).
- A piece adds only the `cloth_*` bones it is weighted to:
  - the tabard: `cloth_front/back/left/right_1..4`;
  - the scarf: `cloth_scarf_1..2`;
  - the pauldron: `cloth_mantle_1..3`, parented to `upperarm.l`.

## Build sliders (shape keys on the body and on every piece)

All the sliders are mesh deltas only. The bones are untouched and there is **no height slider**, so reach in a fight never changes.

| key | what | largest move |
|---|---|---|
| bulk | +12% girth on chest/arms, +10% spine/thighs, +6–8% hips/shins | 19 mm |
| lean | −10% limbs and waist, −4% chest | 11 mm |
| broad | chest and shoulders +10% wider, from the lower ribs up | 13 mm |
| thick_arms | upper arm and forearm girth +12% | 10 mm |
| heavy | torso depth +10%, neck +10% | 16 mm |
| narrow_waist | −10% round the waist (peak at z 1.10) | 11 mm |

- **No key moves the crown or the soles.** Girth is scaled perpendicular to each bone segment, and head, hands and feet are excluded.
  - The only vertical moves are up to 7 mm on the horizontal T-pose arms, which is girth, not height.
- **Transfer to pieces:** each piece vertex takes the delta of the nearest body surface point, interpolated over the nearest face.
  - Rigid steel (pauldron, kneecops, toe caps, sheath, helm) takes one mean translation instead, so it keeps its shape.
- **The sliders read small at 1.0** (`qc/b_build_sheet.png`) because the brief asked for 10–12%. A game can drive them past 1.0 (1.5–2.0 still keeps the joints put), or I can raise the deltas.

## Body regions and hiding

- **`body.glb`:** it has one material per region, named `hide_<region>`, so each region is its own glTF primitive (a Godot surface). To hide a region, hide that surface.
  - The regions are head_top, face_upper, face_lower, neck, torso, upper_arms, forearms, hands, legs and feet.
- **`body_regions.json`:**
  - each region's material and face count;
  - its Blender face indices, for tools;
  - for each slot, which regions each piece hides.
- **Game rule:** a region is hidden when any equipped piece hides it.

## Layers (recorded in manifest.json)

| layer | order | gap from skin | used for |
|---|---|---|---|
| underclothes | 0 | 5–14 mm | shirt, sleeves, gloves, trousers, boots (fitted shells) |
| armour | 1 | 22–45 mm | plate, helm, pauldron, kneecops/toe caps |
| cloak | 2 | 30–70 mm (≥ 8 mm over armour) | hood, scarf, tabard |

A heir piece can mix layers: the kneecops and toe caps are steel parts inside the underclothes pieces for legs and feet, because they belong to that outfit.

## QC (`qc/`)

The renders use Workbench with material colours and an outline. `tools/render_clips.py --shape key=value,...` sets the sliders.

- `a_assembled_vs_pass2.png`: the pass-2 fused heir above, the modular heir assembled from body + 9 pieces below. They match. The only difference is the gloves, now 520 tris.
- `b_build_sheet.png`: default, then each key at 1.0, then all six at 0.5. The top row is clothed; the bottom row is the bare body.
- `c_swap_sheet.png`: the heir, then the heir with `torso_plate_test` and `head_helm_test` swapped in. The body regions that are no longer covered show skin.
- `d_walk_run_bulk_lean.png`: walk and run, 4 frames each, at bulk 1 and at lean 1.

**Clearance check** (manifest `clearance_check`): the signed distance from every fitted piece vertex to the body, at rest, for each key at 1.0, all six at 0.5, and the default.

- **Head, neck and feet:** clear in every case (minimum +1.3 mm, +4.1 mm and +5.5 mm).
- **Torso, arms, hands, legs and the plate:** these show a few "inside" vertices *already at default*, for example 19 on the torso and 58 on the decimated gloves.
  - These are spots where the nearest-face sign is unreliable or the shell sits on a fold: the armpits, the crotch, between the fingers. In every pass those spots sit over body regions that piece hides.
  - The keys add at most 7 such vertices to any piece.
- **In motion:** the walk and run renders show no poke-through at bulk 1 or lean 1. The run's back-kick still pushes the boot against the back hem, as in pass 2.

## Known issues

- **The test plate:** smoothing plus planar decimation leaves some chest relief, so it reads as a muscle cuirass, not a flat-faceted plate. The edges are not rolled.
- **The test helm:** the edge is ragged, because it is a shell of the hood region. Both test pieces are only there to prove swapping, not to ship as art.
- **Bare face:** with the helm, the face is the plain mannequin face (no eyes, no features). The project has no face piece yet.
- **Untested in game:** the shape keys have not been tested in Godot, and the spring bones have not been tested on the chains.

## How to add a new piece (the recipe a future outfit follows)

1. **Pick the slot and layer.** The slots are head, neck, torso, arms, hands, legs, feet, skirt, shoulder_l / shoulder_r, or a new one. The layer sets the gap from the skin given in the table above.
2. **Build the geometry in the clothes script's style.**
   - Fitted parts: `shell()` over the body faces of the regions the piece covers (`REGION` / `cls`), offset by the layer's gap, smoothed, with `clear=` set to the layer's minimum gap.
   - Loose cloth: grids pushed out from the body with `wrap_out()`.
   - Steel: lathes or shells weighted 100% to one bone.
3. **Weight it.** Fitted parts and loose cloth take the body's weights at the nearest surface; a shell keeps them automatically. Rigid parts get one bone. Cloth that should swing gets a `cloth_<name>_1..n` chain, parented to the bone it hangs from.
4. **Add it to `PIECES` in `make_modular.py`:** `(file name <slot>_<set>_<part>, slot, layer, [objects], [regions it hides])`. The script then:
   - adds the shape keys by transfer;
   - exports the piece with only its chain bones;
   - writes it into `manifest.json` and `body_regions.json`;
   - runs the clearance check.
5. **Use only the shared material names** (cloth_slate, cloth_navy, cloth_bone, steel, ember, skin, leather, shadow), or add a new named flat colour. Recolouring and dyes then work by name.
6. **QC:** assemble it in `assemble()`, render a turnaround and walk/run at bulk 1 and lean 1, and check the clearance table.

## Licence

Own work: the procedural geometry in this script and in `../heirclothes/tools/make_heir_clothes.py`. It sits over the CC0 Quaternius UAL mannequin body on the CC0 KayKit skeleton (see `../basebody/licences/`).
