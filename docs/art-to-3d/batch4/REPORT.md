# TRELLIS batch 4 report (9 foes + Jamsheed, A-pose, weapon-free)

Generated 2026-12-08 02:22.

- Items in manifest: 11
- Attempted: 11
- Passed QC: 11
- Failed / needs attention: 0
- Total generation time: 0.86 h (avg 281 s per item)

## Needs manual attention


## All items

| id | seed | category | QC | seconds | raw | hi | web |
|---|---|---|---|---|---|---|---|
| char_jamsheed_apose2_s1 | 1 | character | pass | 280.9 | 21787 | 37202 | 5410 |
| char_jamsheed_apose2_s2 | 2 | character | pass | 280.9 | 16729 | 28510 | 5515 |
| foe_thrall_apose_s1 | 1 | character | pass | 269.3 | 10467 | 27064 | 5332 |
| foe_bandit_apose_s1 | 1 | character | pass | 268.0 | 9906 | 26183 | 5093 |
| foe_wight_apose_s1 | 1 | character | pass | 273.1 | 12390 | 28187 | 5487 |
| foe_brute_apose_s1 | 1 | character | pass | 300.9 | 19727 | 23331 | 4514 |
| foe_keeper_apose_s1 | 1 | character | pass | 283.0 | 14615 | 27754 | 5589 |
| foe_poacher_apose_s1 | 1 | character | pass | 279.3 | 13569 | 30673 | 5964 |
| foe_hexer_apose_s1 | 1 | character | pass | 292.9 | 18954 | 38496 | 7594 |
| foe_seer_apose_s1 | 1 | character | pass | 285.9 | 19437 | 32129 | 6396 |
| foe_pyre_apose_s1 | 1 | character | pass | 278.3 | 9544 | 38198 | 4702 |

## Per item (cel clean, rig, timings)

All: cel_clean.py (Laplacian smooth, ~8k tris, 5-colour posterize 512 px), rig_fit.py --no-weapon --arm-centreline
(KayKit 41 bones, no mirror, polish-1 cloth rules), rig_poses.py at a 40 deg in-game arm correction
(bind, Idle, Walking_A, Running_A, 1H_Melee_Attack_Slice_Diagonal; front and back). Gap = hand to nearest torso vertex.

| item | QC | gen s | post s | tris hi -> cel | arms (rig_fit) | walk gap l/r m @40deg | notes |
|---|---|---|---|---|---|---|---|
| char_jamsheed_apose2_s1 | pass | 280.9 | 24s | 37202 -> 8000 | l: fitted, r: fitted | 0.141 / 0.267 | PICKED: both arms found and bound by centreline; long skirt tails stream behind in walk/run |
| char_jamsheed_apose2_s2 | pass | 280.9 | 24s | 28510 -> 8000 | l: fitted, r: fitted | 0.115 / 0.231 | not picked: right foot bone got no weight |
| foe_bandit_apose_s1 | pass | 268.0 | 24s | 26183 -> 7999 | l: fitted, r: fitted | 0.36 / 0.126 |  |
| foe_brute_apose_s1 | pass | 300.9 | 22s | 23331 -> 7999 | l: fitted, r: fitted | 0.201 / 0.387 | a dark rod/strap sticks out on one side in the bind pose |
| foe_hexer_apose_s1 | pass | 292.9 | 24s | 38496 -> 7999 | l: fitted, r: fitted | 0.258 / 0.061 | right arm found short (0.18H, cloak sleeve); cloak flares in bind/walk |
| foe_keeper_apose_s1 | pass | 283.0 | 23s | 27754 -> 8000 | l: fitted, r: mirrored | 0.166 / 0.158 | right arm not found: mirrored from left |
| foe_poacher_apose_s1 | pass | 279.3 | 23s | 30673 -> 7999 | l: mirrored, r: fitted | 0.065 / 0.31 | left arm not found: mirrored from right; a cloth tail trails in the run |
| foe_pyre_apose_s1 | pass | 278.3 | 25s | 38198 -> 8000 | l: fitted, r: fitted | 0.276 / 0.134 |  |
| foe_seer_apose_s1 | pass | 285.9 | 24s | 32129 -> 7999 | l: mirrored, r: fitted | 0.032 / 0.168 | left arm not found: mirrored from right; cape flares in bind |
| foe_thrall_apose_s1 | pass | 269.3 | 23s | 27064 -> 7998 | l: fitted, r: fitted | 0.188 / 0.291 |  |
| foe_wight_apose_s1 | pass | 273.1 | 25s | 28187 -> 7999 | l: fitted, r: fitted | 0.265 / 0.125 |  |

Arm-in correction: 40 deg was used for the sheets (the heir needed 35, Jamsheed v3 about 45). Walk gaps mostly 0.1-0.3 m;
the remaining spread is natural arm swing in Walking_A. Sheets: rig/<id>_poses_arm40.jpg; all figures (front rows): rig/all_figures_arm40.jpg.
Renders of web vs cel: render/<id>.jpg. Unposterized _clean.glb files are kept on the laptop only (out/batch4/cel), to keep the repo small.
No failures, no VRAM retries needed (8 GB, fp16). Laptop kept awake by a process-level request (keepawake.py); no power settings changed.

## Polish 1 (rig fixes: arms, brute chains, calm cloth)

Changes in rig_fit.py (tools/rig_fit.py):
- A-pose arm search (`cone_arm`): where the height-slice centreline finds no arm (an A-pose arm 30-50 deg below horizontal does not
  separate from the body in horizontal slices), the hand is taken as the furthest mesh point from the shoulder inside the cone 42-88 deg
  from vertical (cloaks hanging down the sides stay below 42 deg); the arm cluster is the tube to it plus the hand blob around the tip.
  Used only as the fallback: forcing it on both arms of every figure (RIG_ARM_CONE=lr) gave smaller walk gaps on paper but bent the
  hands of figures whose hands hang below the cone (bandit, wight, brute), so it was rejected.
- `--calm-cloth`: below the waist, every vertex off the leg itself (more than 0.03H from a shin/0.05H from a thigh bone) keeps at most
  30% leg weight, all on the upper leg (shin weight made cloth swing back when the knee bends), falling smoothly to 0 by 0.10H away;
  the rest goes to hips (spine near the waist). Cloak more than 0.06H behind the trunk's back surface: hips/spine/chest only.
- Brute: trim_mesh.py removed the chains hanging from both wrists (box |x| > 0.30H, 0.28-0.47H) from the cel mesh before rigging.

New measure in rig_poses.py: cloth travel = how far below-hips vertices more than 0.1 m from the leg bones at rest move from their
rest place, with the hips' own movement taken out (95th percentile and max, metres). Before = the batch 4 rigs measured the same way.

| item | arms (before -> after) | walk gap l/r m (before -> after) | cloth travel walk p95/max | cloth travel run p95/max | change |
|---|---|---|---|---|---|
| char_jamsheed_apose2_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.141/0.267 -> 0.141/0.267 | 0.16/0.568 -> 0.054/0.316 | 0.239/0.771 -> 0.151/0.25 | calm cloth: skirt tails no longer stream in walk/run |
| char_jamsheed_apose2_s2 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.115/0.231 -> 0.115/0.231 | 0.094/0.602 -> 0.054/0.427 | 0.183/0.957 -> 0.161/0.422 | calm cloth (still not picked: right foot bone unweighted) |
| foe_bandit_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.36/0.126 -> 0.36/0.126 | 0.283/0.621 -> 0.116/0.306 | 0.48/0.883 -> 0.184/0.538 | calm cloth: coat tails stay with the hips |
| foe_brute_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.201/0.387 -> 0.209/0.266 | 0.124/0.62 -> 0.062/0.188 | 0.182/0.755 -> 0.175/0.223 | chains cut from both wrists (trim_mesh.py, 685 of 23943 glTF vertices; the rod in the bind pose was the right-wrist chain); calm cloth |
| foe_hexer_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.258/0.061 -> 0.258/0.061 | 0.246/0.463 -> 0.1/0.335 | 0.395/0.683 -> 0.161/0.287 | calm cloth: cloak no longer flares in bind/walk; right arm still short (0.18H, wide sleeve) |
| foe_keeper_apose_s1 | l: centreline, r: mirrored -> l: centreline, r: cone | 0.166/0.158 -> 0.166/0.268 | 0.111/0.494 -> 0.058/0.228 | 0.17/0.767 -> 0.163/0.234 | right arm now fitted to its own mesh (A-pose cone), no longer mirrored; calm cloth |
| foe_poacher_apose_s1 | l: mirrored, r: centreline -> l: cone, r: centreline | 0.065/0.31 -> 0.091/0.31 | 0.16/0.623 -> 0.062/0.137 | 0.212/0.83 -> 0.155/0.247 | left arm now fitted to its own mesh (A-pose cone), no longer mirrored; cloth tail calm in the run |
| foe_pyre_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.276/0.134 -> 0.276/0.134 | 0.451/0.621 -> 0.095/0.406 | 0.568/0.846 -> 0.19/0.38 | calm cloth |
| foe_seer_apose_s1 | l: mirrored, r: centreline -> l: cone, r: centreline | 0.032/0.168 -> 0.028/0.157 | 0.167/0.467 -> 0.081/0.186 | 0.203/0.569 -> 0.141/0.246 | left arm now fitted to its own mesh (A-pose cone), no longer mirrored; calm cloth. Still off: a cape panel rides on the right arm in the bind pose |
| foe_thrall_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.188/0.291 -> 0.188/0.291 | 0.267/0.601 -> 0.117/0.352 | 0.466/0.73 -> 0.181/0.345 | calm cloth: robe no longer kicks out in the run |
| foe_wight_apose_s1 | l: centreline, r: centreline -> l: centreline, r: centreline | 0.265/0.125 -> 0.265/0.125 | 0.246/0.631 -> 0.119/0.474 | 0.336/0.757 -> 0.198/0.546 | calm cloth (tails still move up to ~0.5 m in the run, the most of the set) |

Walk gaps barely move: the arm fits are unchanged except the three fixed arms (keeper right 0.16 -> 0.27 m: its own arm is shorter (0.20H vs 0.28H) and stands further out than
the mirrored copy did; brute right 0.39 -> 0.27 with the chain gone; poacher left 0.07 -> 0.09; seer left 0.03 -> 0.03). Gaps are still mostly 0.1-0.3 m at the 40 deg correction.
Still off: seer cape panel on the right arm in the bind pose; hexer short right arm; wight and bandit tails still move ~0.5 m
in the run (from ~0.9); Jamsheed s2 still rejected. Sheets: rig/<id>_poses_arm40.jpg, rig/all_figures_arm40.jpg,
rig/polish_before_after.jpg (bind/walk/run front, before | after). The rig GLBs keep their names (rig/<id>_rig.glb).
