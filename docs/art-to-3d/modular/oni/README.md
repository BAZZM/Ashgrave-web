# Oni parts: plain meshes for the Medieval Ninja Magic cast (batch 12)

One GLB a part: no bones, no weights, no build shapes, flat colours, in the T-pose of `../body.glb` (+Y up, facing +Z,
not recentred). Weapons have the grip at the origin and the head or blade along +Y. The game side adds the bones.
Own work, procedural Blender geometry: `../tools/oni/kit.py` (shared shapes) and `../tools/oni/<who>.py`.

    bash ../tools/oni/build.sh gravemaul SOME_WORK_DIR

rebuilds a character's parts here (about 10 seconds) and leaves a posed copy in `SOME_WORK_DIR/qc` for pictures.
`qc_<who>.jpg` is drawn with `../tools/cel_qc.py`, a Blender copy of the game's shader, not in the game itself.

| Part | Rides on | Notes |
|---|---|---|
| `head_oni_gravemaul` | head | |
| `shoulder_l_oni_sode`, `shoulder_r_oni_sode` | upperarm.l, upperarm.r | |
| `torso_oni_do` | body weights; the stone face on spine | has its own dark undershirt up the neck |
| `skirt_oni_kusazuri` | seven panels on cloth chains, share on the thighs | |
| `arms_oni_kote`, `legs_oni_suneate` | lowerarm, lowerleg | scale each side as one piece, so the splints stay on |
| `belt_oni_rope` | body weights; bell and knot on hips | extra, not on the list |
| `wpn_gravemaul` | hand | |
