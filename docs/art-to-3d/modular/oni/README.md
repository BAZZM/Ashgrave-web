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

## The rest of batch 12

Built by `boss_heads`, `foe_heads`, `boss_armour`, `boss_sets`, `weapons` and `map_rocks` (`SG_ONLY=1 bash build.sh <file> DIR` writes only the
plain parts). Pictures are Blender drawings of the parts laid on the T-pose body; none of this has been seen in the game yet.

| Set | Parts |
|---|---|
| Cinder Warden (guardian1), amber | `head_oni_furnace`, `torso_furnace_do`, `shoulder_l/r_furnace_sode`, `arms_furnace_kote`, `legs_furnace_suneate`, `skirt_furnace_kusazuri`, `feet_sabaton_heavy`, weapon `wpn_kanabo` |
| Duelist (guardian2), vermilion | `head_kitsune_duelist`, `torso_kitsune_do` (sash and bow in it), `sleeves_kitsune_sode`, `arms_kitsune_kote`, `legs_kitsune_suneate`, `skirt_kitsune_hakama`, `feet_tabi_waraji`, weapon `wpn_katana` |

- `sleeves_*`: two solids a side. The tube over the shoulder rides on upperarm, the bell on lowerarm.
- `skirt_kitsune_hakama`: one tube a leg, and a `seat` round the hips that rides on hips.
- `feet_*`: one object a side, all of it on the foot bone. The sole's underside is 6 mm below 0.
- Heads hide the hair and face under them, as Gravemaul's does.
- `rock_cow`, `rock_calf`, `rock_grit_1..3`: metres, true size, origin on the ground in the middle, face to +Z. The Cow and
  Calf run 0.6 m below 0 so they can sit in a slope. Colours: `iron_grey` stone, `iron_dark` undersides, `verdigris` turf.
