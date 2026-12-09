# Pilot 2: heir and bandit with new clips, cloth chains and a whole outline

Pilot 2 rebuilds two figures to test a better process before any wider rollout:
- the heir (batch 3, `char_heir_apose_s1`, cel)
- the bandit (batch 4, `foe_bandit_apose_s1`, cel)

Both stay on the game's KayKit skeleton: the same 41 bones, names and rest pose. The work is to judge, not yet a game build. Nothing in `game/` changed.

**Quickest look:** `qc/heir_old_vs_new_walk_run_slice.gif` and `qc/bandit_old_vs_new_walk_run_slice.gif` show the old rig with KayKit clips on the left and the new rig with the new clips on the right.

## What is here

| File | What |
|---|---|
| `anims_mj.glb` | Clip library: the KayKit skeleton with 28 clips at 30 fps under the game's clip names, plus one degenerate skinned triangle so Godot builds the Skeleton3D. Use it in place of the `anims.glb` clips. |
| `anims_mj.json` | Per clip: source, time warp, length and hips scale; also walk/run ground speed. |
| `qc_mj.json`, `qc_kaykit.json` | Skeleton checks for the new clips and for KayKit's own (see "Checks" below). |
| `rig/char_heir_apose_s1_rig.glb`, `rig/foe_bandit_apose_s1_rig.glb` | New rigs: KayKit's 41 bones plus 16 `cloth_*` bones. UniRig weights on the body, rig_fit weights on the cloth, outline normals. |
| `rig/*_rig_rigfit_only.glb` | The same rigs with rig_fit weights only, as a fallback. |
| `rig/*.rig.json`, `rig/*.fit.log`, `rig/*_outline_prep.json` | Fitting reports and the UniRig bone map. |
| `unirig/*_skel.fbx`, `unirig/*_skin.fbx` | UniRig's raw skeleton and skin output for both figures. |
| `qc/*_old_vs_new_walk_run_slice.gif` | Old and new side by side: walk, run and slice, each three times. |
| `qc/*_old_vs_new_all7.gif` | The same for walk, run, slice, chop, block, dodge left and hit. |
| `qc/*_contact_sheet.jpg` | The 7 clips × 6 frames, each clip as an old row over a new row. |
| `qc/*_turntable.gif` / `.jpg` | The new rig with outline, 8 views. |
| `tools/` | Every script used, plus the flash-attn shim (below). |
| `licences/` | Licences of UniRig, UAL 1 and 2, and KayKit. |

## 1. Clips (`anims_mj.glb`)

**Source:** the Quaternius Universal Animation Library 1 and 2 (CC0). These clips are motion-captured-style human animation, where KayKit's are stiff keyframed chibi clips.

**Retarget** (`tools/retarget_ual.py`, Blender 5.2.5 headless):
- Each mapped KayKit bone takes the source bone's change of world rotation from its T-pose rest. Both rigs rest in a T-pose facing the same way.
- The hips' movement is scaled by leg length (×0.45).
- Two-bone leg IK then puts each ankle where the source ankle is:
  - The source position is scaled, and the stance-width difference is turned with the foot's heading.
  - The knee stays in its bend plane.
  - Without the IK, the scaled hips made planted feet skate in every attack. With it, the stab, hits, idles, taunt and casts read 0.00–0.01 units/s of slide.
- Unmapped bones keep their rest: `handslot`, IK and control bones, and `wrist`, which takes the hand's rotation.

**Bone map**

| KayKit | UAL1 | UAL2 |
|---|---|---|
| hips | DEF-hips | pelvis |
| spine | DEF-spine.002 | spine_02 |
| chest | DEF-spine.003 | spine_03 |
| head | DEF-head | Head |
| upperarm | DEF-upper_arm | upperarm |
| lowerarm | DEF-forearm | lowerarm |
| wrist, hand | DEF-hand | hand |
| upperleg | DEF-thigh | thigh |
| lowerleg | DEF-shin | calf |
| foot | DEF-foot | foot |
| toes | DEF-toe | ball |

**Timing**
- Every clip has exactly KayKit's length, so `rig_clips.gd`'s seconds still apply.
- One-shots are time-warped piecewise-linearly so the key moment lands on the game's key time. The key moment is found in the source by measurement:
  - slice: fastest right hand → 0.255 s, the strike time
  - stab: furthest forward reach → 0.44 s
  - block hit: fastest hand → 0.133 s
  - death: lowest hips → 0.533 s
- Loops play whole source cycles in KayKit's length, so the last frame equals the first: Idle, Idle_Combat, Walking_A, Running_A, Blocking, Jump_Idle and 2H_Ranged_Aiming.

**Kept from KayKit:**
- The four dodges: UAL has no dodge. Ground travel is stripped, as NO_SIDEWAYS does.
- 1H_Melee_Attack_Chop and 1H_Melee_Attack_Jump_Chop. Every UAL sword clip that could serve is a combo piece: Sword_Regular_C is a spinning leap, and _A ends raised into _B. On these figures they tumbled in my test renders. Jump_Chop has its travel stripped.

### Clip table

"Slide" is the fastest horizontal speed of a planted foot, new / KayKit, in KayKit units per second. Flip and hands-in-body columns count frames.

| Clip | Length s | Source | Time warp (target s ← source s) | Knee flips | Elbow flips | Slide new / KayKit | Hands in body |
|---|---|---|---|---|---|---|---|
| Idle | 1.0667 | Idle_Loop (UAL1, 2.500 s) | loop: 1 cycle | 0 | 0 | 0.00 / 0.00 | 0 |
| Idle_Combat | 4.2667 | Sword_Idle (UAL1, 1.667 s) | loop: 3 cycles | 0 | 0 | 0.00 / 0.00 | 0 |
| Walking_A | 1.0667 | Walk_Loop (UAL1, 1.333 s) | loop: 1 cycle | 0 | 0 | 0.64 / 1.45 | 0 |
| Running_A | 0.8 | Jog_Fwd_Loop (UAL1, 0.933 s) | loop: 1 cycle | 0 | 0 | 3.05 / 3.72 | 0 |
| 1H_Melee_Attack_Slice_Horizontal | 1.0667 | Sword_Attack (UAL1, 1.533 s) | 0←0, 0.255←0.392, 1.067←1.533 | 0 | 0 | 5.17 / 0.11 | 0 |
| 1H_Melee_Attack_Chop | 1.0667 | KayKit, resampled | – | 0 | 0 | 0.10 / 0.10 | 0 |
| 1H_Melee_Attack_Stab | 1.6 | Punch_Cross (UAL1, 1.000 s) | 0←0, 0.44←0.298, 1.6←1.0 | 0 | 0 | 0.01 / 3.60 | 0 |
| Blocking | 1.0667 | Idle_Shield_Loop (UAL2, 2.500 s) | loop: 1 cycle | 0 | 33 | 0.00 / 0.00 | 0 |
| Block_Hit | 1.0667 | Shield_OneShot (UAL2, 0.833 s) | 0←0, 0.133←0.099, 1.067←0.833 | 0 | 17 | 0.01 / 0.00 | 0 |
| Hit_A | 0.6667 | Hit_Chest (UAL1, 0.333 s) | stretched | 0 | 0 | 0.00 / 0.44 | 0 |
| Hit_B | 0.8667 | Hit_Head (UAL1, 0.433 s) | stretched | 0 | 0 | 0.00 / 2.56 | 0 |
| PickUp | 1.3 | PickUp_Table (UAL1, 0.833 s) | stretched | 0 | 10 | 0.00 / 0.00 | 0 |
| Death_A | 0.8 | Death01 (UAL1, 2.400 s) | 0←0, 0.533←0.938, 0.8←2.4 | 8 | 0 | 0.65 / 0.12 | 0 |
| Dodge_Left / Right / Forward / Backward | 0.4 | KayKit, travel stripped | – | 0 | 0 | 0.49 / 0.56 / 0.52 / 1.63 | 0 |
| Taunt | 1.0333 | Punch_Enter (UAL1, 0.867 s) | stretched | 0 | 0 | 0.00 / 1.03 | 0 |
| Cheer | 1.6667 | Dance_Loop (UAL1, 1.000 s) | stretched | 0 | 0 | 0.01 / 0.14 | 0 |
| Jump_Start | 0.6 | Jump_Start (UAL1, 1.333 s) | compressed | 0 | 0 | 0.09 / 0.09 | 0 |
| Jump_Idle | 1.0667 | Jump_Loop (UAL1, 2.500 s) | loop: 1 cycle | 0 | 0 | 0.01 / 0.00 | 0 |
| Jump_Land | 0.6667 | Jump_Land (UAL1, 1.267 s) | compressed | 0 | 0 | 0.20 / 0.09 | 0 |
| 1H_Melee_Attack_Jump_Chop | 1.3333 | KayKit, travel stripped | – | 0 | 0 | 2.19 / 1.86 | 0 |
| 2H_Ranged_Aiming | 1.6 | Pistol_Idle_Loop (UAL1, 1.667 s) | loop: 1 cycle | 0 | 0 | 0.00 / 0.86 | 0 |
| 2H_Ranged_Shoot | 1.0667 | Pistol_Shoot (UAL1, 0.633 s) | stretched | 0 | 0 | 0.00 / 0.86 | 0 |
| Throw | 1.3667 | OverhandThrow (UAL2, 1.333 s) | about 1:1 | 0 | 0 | 0.25 / 3.69 | 0 |
| Spellcast_Shoot | 0.9333 | Spell_Simple_Shoot (UAL1, 0.500 s) | stretched | 0 | 0 | 0.00 / 0.94 | 0 |
| Spellcast_Raise | 2.1 | Spell_Simple_Enter + Spell_Simple_Idle_Loop (UAL1) | 2.1←2.633 | 0 | 0 | 0.00 / 0.30 | 0 |

### Checks (`tools/qc_clips.py`, skeleton only, KayKit units)

**Knee and elbow flips.** The test counts a joint bent more than 10–15° whose middle sits more than 0.015 on the wrong side of the line between its ends. It is coarse:
- KayKit's own two-handed attacks and lying clips score 10–80 elbow frames on it.
- The flagged new clips are Blocking (33), Block_Hit (17), PickUp (10) and Death_A (8 knee frames).
- Blocking, Block_Hit and PickUp hold the arm raised forward. They look right in the contact sheets, which is the case the test misreads.
- Death_A's flags fall in the frames where the body lies on the ground. **Not looked at frame by frame:** treat it as unverified.

**Foot sliding**
- Walk and run are in-place loops, so their figure is the treadmill speed and is expected.
- The slice's 5.2 is the source's real step and pivot: the foot lifts within 2 cm of the ground. It is not a skate.
- Every other UAL clip is at or below 0.25.

**Hands inside the body:** none in any clip.

**Walk and run speed for the game.** The new loops cover less ground per second than KayKit's, measured by the median speed of a planted foot:

| | New | KayKit |
|---|---|---|
| Walk | 0.553 | 0.659 |
| Run | 0.732 | 1.223 |

To keep the feet from sliding in game, scale the movement-to-animation constants in `rig_clips.gd` by the same ratio:
- WALK_NATURAL 0.64 → about **0.54**
- RUN_NATURAL 3.2 → about **1.9**

The other choice is to play the loops faster.

## 2. Rigs: UniRig weights, cloth chains, outline

**UniRig** (VAST-AI-Research, MIT; code commit `6793c66`, weights from Hugging Face `VAST-AI/UniRig` snapshot `36842e2b`):
- It ran on the 8 GB card: skeleton prediction about 1 minute, skin about 1 minute per figure.
- Installed in `unirig/venv`: Python 3.11.9, torch 2.7.0+cu128, spconv 2.3.6, lightning 2.6.6, transformers 4.51.3, bpy 4.2.
- **flash-attn was not installed.** No official Windows wheel exists, and I did not use a third-party build. Instead:
  - `tools/flash_attn_shim/` is a local stand-in for the two flash-attn calls UniRig makes, written on PyTorch's `scaled_dot_product_attention`. It covers the cross-attention MHA, with the same parameter names so the checkpoint loads, and the variable-length packed attention.
  - The skeleton model's `_attn_implementation` is set to `sdpa`.
- The skin checkpoint pickles a `box.Box` config. `sitecustomize.py` allow-lists that one class for torch's weights-only loader, rather than turning weights-only off.

**How the weights were used** (`rig_fit.py` with `RIG_UNIRIG=…_skin.fbx`):
- Joint positions are still fitted by rig_fit onto KayKit's 41 bones.
- Each UniRig bone is mapped to the nearest fitted KayKit bone segment:
  - heir: 39 UniRig bones onto 17 KayKit bones
  - bandit: 28 bones onto 18
  - the maps are in `rig.json`
- UniRig's weights replace rig_fit's on all non-cloth vertices: heir 1930 of 4012, bandit 2129 of 3977.
- In the renders the two weightings look nearly the same on these figures. Both versions are kept.
- UniRig's own predicted skeleton is not used, because the game needs KayKit's.

**Cloth chains** (`--cloth-chains`):
- The below-waist cloth and the cloak behind the trunk are split by direction around the body into back, front, left and right panels.
- Each panel big enough gets a chain of 4 bones, `cloth_<panel>_<n>`:
  - The first bone's parent is `hips`. Bones are numbered top to bottom.
  - They are added after KayKit's 41 bones, so the game can put a `SpringBoneSimulator3D` on each chain.
- The back panel and the cloak are weighted to their chain only.
- The front and side panels keep the capped upper-leg share from the calm-cloth rule, so legs do not poke through before physics is tuned. The rest goes to the chain.
- **In these renders the chains are rigid** and follow the hips. A simple spring stand-in I wrote for the renders made the robe flare in the slice, so I left it off (`--no-spring`). The real look depends on tuning the spring bones in Godot.

**Outline.** I found the cause of the broken outline:
- In every cel mesh each triangle carried its own three normals, with a 70° spread at shared points (p95). An inverted hull pushed out along those normals tears into separate triangles.
- `outline_prep.py` deletes pieces under 0.5% of the triangles (none on these two) and fills holes up to 12 edges (none needed). It also welds the seam vertices.
- `rig_fit --outline-normals` writes one area-weighted normal per position as the exported normals. The spread is now 0.0°, so the hull stays in one piece.
- Lighting is smooth across the faces rather than faceted.
- The turntables and GIFs show the hull drawn with Blender's Solidify modifier, flipped and black, as a stand-in for the game's shader.

## Known issues

- **Run lean:** the run comes from Jog_Fwd_Loop and leans forward more than KayKit's upright jog. On the hunched heir it reads as a stoop.
- **Slice:** a full-body swing with a step and a 45° hip turn. It is livelier than KayKit's arm-only swipe, but big on a robed figure.
- **Heir's robe:** it covers the legs entirely, so any stride shows the legs pressing the cloth. Spring tuning in Godot is the next lever.
- **Not done:** an in-game test. I built nothing in `game/` and ran no Godot checks.

## Commands

```bash
blender -b --factory-startup -P tools/retarget_ual.py -- anims_mj.glb anims_mj.json
blender -b --factory-startup -P tools/outline_prep.py -- CEL.glb PREP.glb
bash launch/inference/generate_skeleton.sh --input PREP.glb --output SKEL.fbx    # in unirig/, PYTHONPATH=flash_attn_shim
bash launch/inference/generate_skin.sh --input SKEL.fbx --output SKIN.fbx
RIG_UNIRIG=SKIN.fbx blender -b --factory-startup -P tools/rig_fit.py -- PREP.glb RIG.glb --no-weapon --arm-centreline --cloth-chains --outline-normals
blender -b --factory-startup -P tools/qc_clips.py -- anims_mj.glb qc_mj.json
bash tools/qc_render.sh && python tools/qc_sheets.py
```

## Licences

- Quaternius UAL 1 and 2: CC0.
- KayKit Character Pack Skeletons: CC0.
- UniRig: MIT.
- Credits used: 0.
