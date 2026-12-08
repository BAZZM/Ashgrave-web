# TRELLIS batch 5 report (3 tower bosses, A-pose, weapon-free)

Generated 2026-12-08 03:50.

- Items in manifest: 6
- Attempted: 6
- Passed QC: 6
- Failed / needs attention: 0
- Total generation time: 0.50 h (avg 302 s per item)

## Needs manual attention


## All items

| id | seed | category | QC | seconds | raw | hi | web |
|---|---|---|---|---|---|---|---|
| boss_cinder_warden_apose_s1 | 1 | character | pass | 315.3 | 28970 | 38227 | 7532 |
| boss_cinder_warden_apose_s2 | 2 | character | pass | 322.0 | 41569 | 37960 | 7284 |
| boss_duelist_apose_s1 | 1 | character | pass | 289.3 | 10414 | 28916 | 5590 |
| boss_duelist_apose_s2 | 2 | character | pass | 280.7 | 12050 | 29854 | 5848 |
| boss_regent_apose_s1 | 1 | character | pass | 290.5 | 15744 | 30986 | 6092 |
| boss_regent_apose_s2 | 2 | character | pass | 312.4 | 18575 | 29872 | 5665 |

## Post-processing (cel clean, rig, poses) and seed picks

Same pipeline as batch 4 polish 1 (tools/post.sh): cel_clean.py (Laplacian smooth, ~8k tris, 5-colour 512 px) -> trim_mesh.py --ground
(new: TRELLIS built the art's drawn ground shadow as a flat sheet under the warden (both seeds) and regent s2; removed when the bottom
0.5% of the height spans more than 0.65H) -> rig_fit.py --no-weapon --arm-centreline --calm-cloth (KayKit 41 bones, no mirror, A-pose
cone arm search as fallback, calm cloth) -> rig_poses.py at a 40 deg arm correction (bind, Idle, Walking_A, Running_A, slash).
Duelist only: ribbons cut short with trim_mesh.py (--absx 0.28 --z 0.0 0.40) and RIG_ARM_CONE=lr (both arms by the cone).
Pick rule: both arms fitted to their own mesh, every leg/foot bone weighted, then the smaller walk gap; checked against the art.

| item | pick | arms | unweighted bones | walk gap l/r m @40deg | cloth travel walk p95/max m | run p95/max m | notes |
|---|---|---|---|---|---|---|---|
| boss_cinder_warden_apose_s1 |  | l: centreline, r: centreline | none | 0.285 / 0.148 | 0.1 / 0.469 | 0.176 / 0.529 | ground shadow sheet removed; not picked: cloak rides out like a wing on the right arm in the bind pose; larger walk gap |
| boss_cinder_warden_apose_s2 | PICKED | l: centreline, r: centreline | none | 0.228 / 0.132 | 0.052 / 0.345 | 0.172 / 0.316 | ground shadow sheet removed; cleaner cloak, smaller walk gap. Chest cage kept as mesh (rigid on chest) |
| boss_duelist_apose_s1 | PICKED | l: cone, r: cone | none | 0.319 / 0.033 | 0.121 / 0.354 | 0.183 / 0.349 | ribbons shortened (cut below 0.40H outside |x| 0.28H) and kept on hips/spine; arms by the A-pose cone (the slice search had taken the ribbons for arms). A few cut ribbon stubs hang near the knees |
| boss_duelist_apose_s2 |  | l: cone, r: cone | ['foot.r'] | 0.31 / 0.067 | 0.061 / 0.156 | 0.176 / 0.201 | not picked: right foot bone got no weight |
| boss_regent_apose_s1 | PICKED | l: centreline, r: centreline | none | 0.193 / 0.24 | 0.084 / 0.323 | 0.183 / 0.335 | wide cape follows hips/spine in walk/run; in the bind pose it rides out with the arms. The crown was not built by TRELLIS (both seeds) |
| boss_regent_apose_s2 |  | l: cone, r: centreline | none | 0.129 / 0.269 | 0.079 / 0.477 | 0.212 / 0.749 | ground shadow sheet removed; not picked: larger walk gap, cape travels up to 0.75 m in the run |

Picked: warden s2, duelist s1, regent s1. Sheets: rig/<id>_poses_arm40.jpg (all six), rig/all_bosses_arm40.jpg (the three picks,
front row). Renders web vs cel: render/<id>.jpg. One hang: warden s2's first try stopped in TRELLIS's UV step for 28 min; I stopped that
process and the next pass made it in 6 min. Untrimmed cel meshes (_cel_untrimmed, _cel_longribbons) are kept on the laptop only.
Still off: regent cape in the bind pose; duelist ribbon stubs; warden left hand 0.23 m out in the walk; no crown on the regent.
