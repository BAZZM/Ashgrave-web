# TRELLIS batch 3 report (weapons, gear, A-pose figures)

Generated 2026-12-07 22:47.

- Items in manifest: 12
- Attempted: 12
- Passed QC: 12
- Failed / needs attention: 0
- Total generation time: 1.72 h (avg 515 s per item)

## Needs manual attention


## All items

| id | seed | category | QC | seconds | raw | hi | web |
|---|---|---|---|---|---|---|---|
| wpn_pyre_greatsword_s1 | 1 | weapon | pass | 401.1 | 3322 | 39002 | 1944 |
| wpn_ballad_breaker_s1 | 1 | weapon | pass | 361.6 | 3663 | 25860 | 1276 |
| wpn_warden_bell_mace_s1 | 1 | weapon | pass | 347.0 | 7038 | 24634 | 1656 |
| wpn_ember_glass_blade_s1 | 1 | weapon | pass | 354.0 | 3186 | 27554 | 1216 |
| wpn_throwing_knives_s1 | 1 | weapon | pass | 422.0 | 5191 | 35376 | 1709 |
| wpn_hush_s1 | 1 | weapon | pass | 419.1 | 1558 | 34130 | 1432 |
| gear_watchers_helm_s1 | 1 | gear | pass | 598.1 | 45641 | 38842 | 4465 |
| gear_molten_crown_s1 | 1 | gear | pass | 614.0 | 18860 | 22028 | 1730 |
| char_heir_apose_s1 | 1 | character | pass | 630.2 | 20873 | 29000 | 5781 |
| char_heir_apose_s2 | 2 | character | pass | 632.9 | 16249 | 28428 | 5747 |
| char_jamsheed_apose_s1 | 1 | character | pass | 670.2 | 32938 | 38657 | 7482 |
| char_jamsheed_apose_s2 | 2 | character | pass | 727.9 | 29381 | 29693 | 5569 |

## Seeds picked (figures)

- char_heir_apose: **s1** (arms stand clear of the body; s2 merges the arms into cloak flaps)
- char_jamsheed_apose: **s1** (A-pose arms separated; s2 has the arms pressed into the torso)

## Cel clean (cel_clean.py, Blender)

Hi tier -> merge by distance -> figures: Laplacian smooth (2 its, volume-preserving), decimate to ~8k tris, re-placed 1.8 m tall;
weapons/gear: decimate to ~2k tris. Albedo k-means to 5 colours seeded near-black / dark ash / light ash / bone / blood red
(the centres then move to each model's own colours), 5 px mode filter, 512 px PNG. Figures keep an unposterized `_clean.glb`
(same mesh, original 2048 px texture). Renders: cel/chars_cel_render.png (original | cel, front+back), cel/weapons_cel_render.png.

| item | tris before (hi) | tris after | 5 colours (RGB) |
|---|---|---|---|
| char_heir_apose_s1 | 29000 | 8000 | #1a1b20 #494c53 #6c6e71 #969798 #a26a39 |
| char_jamsheed_apose_s1 | 38657 | 7999 | #030407 #202537 #66606b #b7b0b2 #8c1a16 |
| gear_molten_crown_s1 | 22028 | 2000 | #040303 #281b1b #726f6f #f0f0f0 #ac1503 |
| gear_watchers_helm_s1 | 38842 | 2000 | #060606 #1c1c1d #3d3f40 #717071 #8c1a16 |
| wpn_ballad_breaker_s1 | 25860 | 2000 | #131315 #3e362c #605443 #9f9277 #8c1a16 |
| wpn_ember_glass_blade_s1 | 27554 | 2000 | #090707 #3d1f12 #a86026 #d79972 #6f3312 |
| wpn_hush_s1 | 34130 | 2000 | #171717 #434446 #5c5d61 #78797b #8c1a16 |
| wpn_pyre_greatsword_s1 | 39002 | 2000 | #090505 #271a1b #4c2324 #5b575c #b22920 |
| wpn_throwing_knives_s1 | 35376 | 2000 | #181315 #332e30 #595356 #aaaaaa #781d2a |
| wpn_warden_bell_mace_s1 | 24634 | 2000 | #13110d #3a3b35 #966e1a #ba9a34 #56350c |

Note: the batch's own preview/*.png point-splat previews make every model look speckled (back faces show through);
the Blender renders are the true look.

## Weapons: grip and length (meta)

| weapon | length_m | grip (glTF, Y up) | note |
|---|---|---|---|
| wpn_ballad_breaker_s1 | 1.3766 | [0.0007, 0.1054, -0.4029] | longest axis is diagonal, so longer than the 1 m bounding box |
| wpn_ember_glass_blade_s1 | 1.0001 | [-0.0011, 0.0776, -0.4221] |  |
| wpn_hush_s1 | 1.0 | [-0.0028, 0.0513, 0.3989] | both ends equally thin: hilt end is a guess |
| wpn_pyre_greatsword_s1 | 0.9992 | [0.4012, 0.0406, 0.0386] |  |
| wpn_throwing_knives_s1 | 0.8541 | [0.3482, 0.7517, -0.0017] | several knives in one model: one grip is not meaningful |
| wpn_warden_bell_mace_s1 | 1.1822 | [0.3838, 0.1517, 0.0009] |  |

Nothing scaled: the batch normalised each weapon's bounding box to 1 m longest side; grips are in those file units.

## Rig (rig_fit.py --no-weapon, KayKit 41 bones)

rig/char_heir.glb and rig/char_jamsheed.glb, from the cel meshes, no mirroring. Bone names and local rotations match KayKit (max diff 1.1e-5).
New in rig_fit for these weapon-free A-pose figures (`--no-weapon`): only vertices within 0.06H of the hand bones keep hand weights
(robe beside the hands no longer swings with them); cloak taken off the arms goes to hips below 0.5H, spine, chest above 0.7H;
arms are made symmetric from the narrower side (a cloak widens one side's outline and put that shoulder too far out).
Pose sheets: rig/*_poses.png = bind, Idle, Walking_A mid-stride, Running_A mid-stride, 1H_Melee_Attack_Slice_Diagonal; front and back.

### Arm float (hands from the body)

KayKit's clips hold the arm ~44 deg from vertical in Idle and ~54 deg in Walking_A (measured on the knight): right for its very wide body,
but on our slimmer figures it leaves the hands out from the sides. Gap = hand to nearest torso vertex; side = hand sideways from the hips.

| figure | Idle gap l/r (m) | Walk gap l/r (m) | Walk side l/r (m) |
|---|---|---|---|
| v2 heir (last night) | 0.36 / 0.28 | 0.38 / 0.49 | 0.58 / 0.69 |
| v3 heir, as exported | 0.174 / 0.159 | 0.341 / 0.282 | 0.592 / 0.579 |
| v3 heir, +35 deg upper-arm correction | 0.068 / 0.173 | 0.265 / 0.195 | 0.436 / 0.362 |
| v3 jamsheed, as exported | 0.26 / 0.142 | 0.178 / 0.226 | 0.693 / 0.706 |
| v3 jamsheed, +35 deg upper-arm correction | 0.048 / 0.078 | 0.1 / 0.117 | 0.477 / 0.552 |

A shorter clavicle (shoulders at 0.09H) was tried on the heir: walk gap fell to 0.26-0.28 m, but the cloak panels then rode on the
arm bones and swung out like wings, so it was not kept. The remaining float comes from the clips, not the fit. The fix that works is a
35 deg extra downward rotation of each upper arm (about the figure's forward axis) on top of every clip, in the game. It is shown in
rig/*_poses_arm35.png and brings the hands to the sides in idle, walk and run.

### Still wrong

- Heir: one robe flap still follows the right hand at hip height (front view).
- Jamsheed: his left arm is much wider in the art than his right; with symmetric arms the left arm mesh is only loosely bound (a thin
  stretched sliver in some poses). Without symmetry a large cloak wing lifts with that arm instead, which looked worse.
- The bind (T-pose) column always looks wrong for cloaked figures (cloak follows the raised arms); the game never shows the bind pose.
- Godot: keep only the rotation tracks of the KayKit clips (plus hips position, scaled): the clips' constant position tracks would snap
  the fitted joints back to the knight's proportions.

## Polish 1 (rigs re-exported: rig/char_heir.glb, rig/char_jamsheed.glb, same 8k cel meshes)

rig_fit.py additions (only with `--no-weapon`):
- Skirt: below the waist (hips height + 0.05H) only the hand itself (within 0.05H of the wrist/hand bones) may weigh on an arm;
  every other vertex there moves its arm weight to hips (70%) and that side's upper leg (30%). Heir: 611 vertices moved.
- `--arm-centreline`: below the shoulder the forearm and hand hang clear of the body, so in each 0.05H slice they are the outer
  cluster past the widest gap in |x|. The arm runs from the shoulder to the lowest point of that cluster, with its own length.
  Those vertices weigh only on their own arm chain, and mantle/fur within 0.12H of the shoulder that is off the arm goes to chest/spine.
  `RIG_CENTRE_SIDES=r` fits one side and mirrors it; the other side's outer cluster is treated as a belt prop and pinned to the hips.

Heir (`--no-weapon`, symmetric arms): no skirt piece follows a hand in walk, run or slash any more. The flap at hip height on the
figure's right is part of the coat in the art and now stays with the hips.

Jamsheed (`--no-weapon --arm-centreline`, RIG_CENTRE_SIDES=r): the right arm is fitted to its own mesh (hand end at 0.44H,
arm 0.36H long, 21 deg from vertical) and is now bound cleanly: it hangs and swings with the clips. The left side cannot be fitted:
**the input picture cuts off his left arm at the frame edge** and he still wears a sheathed sword at the belt, so TRELLIS invented a
flat left arm, and what sticks out on that side at 0.55H is the sheath. The left arm is mirrored from the right, and the sheath is
pinned to the hips (67 vertices), so no sheath swings with the hand, but the invented left arm still looks like a dark stretched
limb. **Fix: new art for Jamsheed with both arms fully in frame and no belt weapon.**

Hand-to-body gap (m, left / right), Walking_A mid-stride:

| figure | as exported | with the 35 deg in-game arm correction |
|---|---|---|
| heir v3 | 0.34 / 0.28 | 0.27 / 0.20 |
| heir polish 1 | 0.32 / 0.27 | 0.21 / 0.21 |
| Jamsheed v3 | 0.18 / 0.23 | 0.10 / 0.12 |
| Jamsheed polish 1 | 0.05 / 0.37 | 0.11 / 0.37 |

Jamsheed's right gap grew because his right hand is now bound where the art draws it, wide of the body (0.31H out); the v3 number was
smaller only because his hand mesh was not following the hand bone. A larger correction (about 45 deg) would suit him; the heir
is right at 35 deg.
