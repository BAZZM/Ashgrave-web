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
