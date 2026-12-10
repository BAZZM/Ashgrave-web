# Slim base body on the KayKit skeleton

`base_slim.glb` is a realistic-proportion body for the in-house figures. It uses the game's KayKit 41-bone skeleton: the same bone names, parents and rest orientations. Only the joint positions moved, so every KayKit clip and `anims_mj.glb` plays on it unchanged.

| | |
|---|---|
| Height | 1.79 m |
| Heads tall | **7.4** (chin to crown 0.243 m) |
| Triangles | 4,499 (2,372 vertices) |
| Materials / UVs | one material (`base_body`, plain light clay), one UV map |
| Pose | KayKit's T-pose rest |
| Hands | relaxed, fingers curled; KayKit has no finger bones |

**Source:** the mannequin from the Quaternius Universal Animation Library (CC0). Ultimate Modular Men was not needed. The mannequin already has 7-head adult proportions, an upright stance and a clean skin.

**Changes I made to it** (`tools/build_base.py`):
- Fingers curled into a relaxed hand: 22° per joint, thumb 10°.
- Head scaled ×0.87 about the chin, taking it from 7.0 to 7.4 heads.
- Upper arms, forearms, thighs and shins pulled in ×0.92 toward their bones: slim, not skinny.
- Two materials merged into one.
- Decimated from 13.7k to 4.5k triangles.

**Rest pose:** the mesh is bound in KayKit's T-pose. The brief asked for an A-pose, but the clips need KayKit's rest orientations. The arms hang naturally in every clip, as the turntable (`Idle` frame 0) shows.

## Weights

Every mannequin skin group maps onto a KayKit bone:

| Mannequin | KayKit |
|---|---|
| hips | hips |
| spine.001 | ½ hips, ½ spine |
| spine.002 | spine |
| spine.003 | chest |
| neck | 0.4 chest, 0.6 head |
| head | head |
| clavicle | 0.6 chest, 0.4 upper arm |
| upper arm / forearm | upperarm / lowerarm |
| hand and all fingers | hand |
| thigh / shin / foot / toe | upperleg / lowerleg / foot / toes |

- No vertex is left unweighted and no group is unmapped.
- Rest orientations differ from KayKit's by at most 3.6e-7: they are identical.

## Clips (`qc/`)

**Library clips:**
- `anims_mj.glb` was fitted to KayKit's chibi proportions. Its leg IK plants KayKit's wide, short-legged stance, so on this body the feet sit too wide apart.
- I therefore also built **`anims_slim.glb`**: the same 28 clips, names, lengths and key times, made with `tools/retarget_ual.py` and `TARGET_RIG=base_slim.glb`. Its leg IK and hips motion fit this body.
- Its hips translation is already in this body's metres. If the game rescales hips motion per figure, give this body a factor of 1.
- `anims_mj` still plays on the body; only the stance is off.

**Every clip plays** on the body. `qc/all28_sheet_1.jpg` and `qc/all28_sheet_2.jpg` show `anims_slim`, five frames per clip. None breaks: no flipped knees, no collapsing limbs, no hands inside the body.

**Skeleton checks** (`qc_slim.json`; thresholds are in metres here):
- Knee flips: 0.
- Hands in body: 0.
- Elbow flags: Blocking, Block_Hit and PickUp only. These are arms held forward, the same false alarm as on KayKit's own clips.
- Foot speed:
  - The slice's 10 m/s is its real step.
  - Walk/run are treadmill speeds: walk 1.21 m/s, run 1.62 m/s planted-foot speed. Use these as the game's natural speeds for this body: WALK_NATURAL ≈ 1.2, RUN_NATURAL ≈ 1.6, in body metres.

**KayKit's own clips on this body** (`qc/six_clips_three_sets.jpg`, bottom row of each clip; `qc/base_slim_kaykit_vs_new.gif`):
- They play without breaking.
- They are chibi poses on an adult body: elbows out, arms held wide, small steps, and the jump-chop leap is scaled up with the hips.
- They are usable, but `anims_slim` reads as a person.

| Clip (6 checked) | anims_slim | anims_mj | KayKit's own |
|---|---|---|---|
| Walking_A | natural | natural, feet wide | arms out, stiff |
| Running_A | natural jog | natural, feet wide | ok |
| Slice | full-body swing with a step | same, wide stance | arm swipe |
| Chop | KayKit chop (kept), fits | KayKit chop, stance scaled | KayKit chop |
| Blocking | arms raised guard | same | arms out |
| Dodge_Left | KayKit dodge, no travel | same | travels sideways |

## Proportions for `tools/make_gear.py`

**Joint positions** (Blender, metres; +X = figure's left, −Y = front, Z = up):

| Joint | Position (x, y, z) |
|---|---|
| hips | (0, 0.050, 0.917) |
| spine | (0, 0.000, 1.174) |
| chest | (0, 0.005, 1.315) |
| head (neck base) | (0, 0.011, 1.488) |
| upperarm.l | (0.192, 0.065, 1.441) |
| lowerarm.l | (0.466, 0.070, 1.441) |
| wrist.l | (0.739, 0.065, 1.441) |
| hand.l | (0.779, 0.065, 1.441) |
| handslot.l | (0.829, 0.055, 1.411) |
| upperleg.l | (0.089, −0.001, 0.932) |
| lowerleg.l | (0.089, 0.001, 0.532) |
| foot.l | (0.089, 0.036, 0.104) |
| toes.l | (0.089, −0.113, 0.015) |

The right side mirrors in X. The full list, including IK bones, is in `base_slim.json`.

**Measures:**

| Measure | Value |
|---|---|
| Crown | 1.793 m |
| Chin | 1.550 m |
| Head height | 0.243 m |
| Shoulder joints apart | 0.384 m |
| Chest width at 1.35 m / 1.30 m | 0.344 m / 0.333 m |
| Chest depth at 1.35 m | 0.286 m |
| Waist width (1.10 m) | 0.250 m |
| Hip width (0.95 m) | 0.255 m |
| Arm, shoulder to wrist | 0.547 m |
| Leg, hip to ankle | 0.829 m |
| Hips height | 0.917 m (×2.26 KayKit's 0.406) |

### Offset of each joint from its parent: KayKit vs new

| Bone | Parent | KayKit m | New m | Ratio |
|---|---|---|---|---|
| hips | root | 0.4057 | 0.9181 | 2.263 |
| spine | hips | 0.192 | 0.2617 | 1.363 |
| chest | spine | 0.375 | 0.1413 | 0.377 |
| head | chest | 0.2688 | 0.1729 | 0.643 |
| upperarm.l/r | chest | 0.2509 | 0.2374 | 0.946 |
| lowerarm.l/r | upperarm | 0.2419 | 0.2744 | 1.135 |
| wrist.l/r | lowerarm | 0.26 | 0.2726 | 1.048 |
| hand.l/r | wrist | 0.0738 | 0.04 | 0.542 |
| handslot.l/r | hand | 0.112 | 0.0592 | 0.528 |
| upperleg.l/r | hips | 0.2052 | 0.104 | 0.507 |
| lowerleg.l/r | upperleg | 0.2271 | 0.4003 | 1.763 |
| foot.l/r | lowerleg | 0.1494 | 0.4295 | 2.874 |
| toes.l/r | foot | 0.1657 | 0.1733 | 1.046 |

Read the ratios as "how far apart the joints are now". KayKit's chibi body has a long chest and head and short legs, so one uniform scale cannot turn KayKit gear into this body's gear. Gear should be placed per bone from the joint table above. In particular:
- KayKit's knee sits much higher; its `foot` joint is at 0.145 m.
- `upperarm` sits closer to the chest centre than on KayKit.

## Files

| File | What |
|---|---|
| `base_slim.glb` | The body (KayKit skeleton, 41 joints). |
| `base_slim.json` | Build report: measures, joints, bone offsets, weight map. |
| `anims_slim.glb`, `anims_slim.json` | The 28 library clips fitted to this body. |
| `qc_slim.json` | Skeleton checks on those clips. |
| `qc/all28_sheet_1.jpg`, `qc/all28_sheet_2.jpg` | Every clip on the body. |
| `qc/six_clips_three_sets.jpg` | Walk, run, slice, chop, block and dodge, each with anims_slim, anims_mj and KayKit's own clips. |
| `qc/base_slim_kaykit_vs_new.gif` | KayKit clips (left) vs anims_slim (right). |
| `qc/turntable.jpg` | 8 views. |
| `tools/` | `build_base.py`, `retarget_ual.py` (now takes `TARGET_RIG`), `render_clips.py` (`--anim-units`, `--clay`, `--outline`), `qc_clips.py`, and the render and sheet scripts. |

```bash
blender -b --factory-startup -P tools/build_base.py -- base_slim.glb base_slim.json [--head 0.87] [--slim 0.92] [--tris 4500]
TARGET_RIG=base_slim.glb blender -b --factory-startup -P tools/retarget_ual.py -- anims_slim.glb anims_slim.json
```

## Licences

- Quaternius Universal Animation Library 1 and 2: CC0. The mannequin and the clips come from it.
- KayKit Character Pack Skeletons: CC0.
- Credits used: 0.

## Added: Jog_A and Sprint_A (gait loops for speed-based running)

- **Sources:** both come from the CC0 Quaternius UAL, retargeted like the other 28 clips with `tools/retarget_gait.py`, a copy of retarget_ual.py.
  - **Jog_A** is UAL `Jog_Fwd_Loop`, time-compressed 1.217×, with the ground-contact time re-timed.
  - **Sprint_A** is UAL `Sprint_Loop`, time-compressed 1.25×, with +12° of trunk lean, arm swing ×1.6 and thigh swing ×1.25 while in the air.
  - In both, the planted foot is corrected to slide straight back at a constant speed.
- **Merging:** `tools/merge_gait.py` appended the two clips to anims_slim.glb. All 28 existing clips are byte-identical (`qc/gait_merge_check.txt`), and the existing animation indices are unchanged.
- **Measured:** by `tools/measure_gait.py`. Every loop runs in place: the hips don't move forward, and the feet sweep back.

| loop | planted-foot speed | cycle | left-foot touchdown phase |
|---|---|---|---|
| Walking_A | 1.32 m/s | 1.067 s | — |
| Running_A | **~6.9 m/s** (see below) | 0.800 s | — |
| Jog_A | 3.0 m/s | 0.767 s | 0.962 |
| Sprint_A | 6.8 m/s | 0.533 s | 0.971 |

**Running_A's figure:** the 1.62 m/s quoted earlier for Running_A was a median over all frames, frames with no foot down included. Counted only while a foot is planted, it is about 6.9 m/s. Its ground contact is short, about 17% of the cycle.

So the game should use these clips by speed:
- Walking_A for about 1.3 m/s;
- Jog_A for about 3 m/s;
- Sprint_A for about 6.8 m/s.

Played at about 1.6 m/s, Running_A will slide its feet.

QC: `qc/Jog_A_side8.png` and `qc/Sprint_A_side8.png` (8 frames from the side). There are no knee flips, no elbow flips and no hands inside the body.

## Added: Sprint_B, and re-measured gait numbers

- **`Sprint_B`:** the same speed (6.8 m/s), cycle (0.533 s) and foot contacts as Sprint_A. Its stance feet match Sprint_A's to under a micrometre.
  - It leans much less: a trunk pitch of 29.4° against Sprint_A's 49.0°, which is 60%. For comparison, Running_A is 23.1°.
  - The head is level (0.2° against 28.1°), so it reads upright when he holds a greatsword.
  - It is appended to the file, so there are now 31 clips. All 30 earlier clips are byte-identical (`qc/gait_merge_check.txt`).
- **anims_slim.json:**
  - Walking_A and Running_A now carry the planted-foot speeds measured on stance frames only: 1.32 and 6.92 m/s. The old all-frames medians are kept as `speed_all_frames_median_u_per_s`.
  - Every loop has `touchdown_phase` {l, r}: Walking 0.969/0.469, Running 0.042/0.542, Jog 0.957/0.478, Sprint A/B 0.938/0.500.
  - Sprint_A and Sprint_B have `trunk_pitch_deg_mean` and `head_pitch_deg_mean`.
- **QC:** `qc/Sprint_A_vs_B_side8.png` (A in the top row, B below) and `qc/Sprint_B_side8.png`.
