# Drawing the cast's parts

Everything here runs in the cloud or on any machine with `pip install bpy` (and, for pictures, a software GL: `apt-get install
libegl1 libgl1 libgl1-mesa-dri libegl-mesa0`). Own work: procedural geometry, no bought or generated models.

1. Draw: `who/<name>.py` builds parts with `kit.py`'s shapes. `python3 tools/parts/make/build.py <name>` writes them to `tools/parts/oni/`
   (about 3 seconds; a second argument writes somewhere else). End the file as the others do, with the `SG_ONLY` exit.
2. Look: `python3 tools/parts/make/build.py --look OUT.png --yaws 0,-40,180 --size 1800,700 --ortho 2.2 --cz 1 --gap 1
   --anims models/anims_slim.glb --clip Idle -- outfit:elite3 outfit:heron` (10 seconds) draws whole dressed figures as the game would.
   For a head alone: `--ortho .7 --cz 1.72 --gap .6 -- head.glb`; `+` lays files over one another.
3. Rig: `python3 tools/tailor_import.py` (`follow()` says how a part moves, by its name; `WEAR`, `TOWN`, `HEALERS` say who wears it), then
   `python3 tools/tailor_cast.py`, then `node tools/low_figures.mjs` for the phones' lighter copies.
4. In the game: `PROBE_SHOT_MS=4000 node tools/check.js --viewport=1600x560 --timeout=45 --probe
   "--looktest=proof-line --proof-figs=a,b,c --rig --proof-pose=idle" --shots=DIR`.

`who/` also keeps the scripts that drew the parts already in the game (their `*_low` and `_pieces` files made the map's things).
What follows is the hand-over list of those parts, as it was written with them.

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

### Identities for the figures that looked alike (`identities.py`)

Each has one mass no other figure has, made from its trade. The rest of what they wear is shared parts, dyed (`WEAR`). Parts are named so that
`whole(head, TAG)` finds them. A dye colours its material on every piece of the outfit, so a piece that must keep its own colour uses a name the row does not dye.

| Who | Tag | Parts |
|---|---|---|
| elite1, floor 1, amber | `sblade` | `back_sblade_rack` (winged shoulders, four swords), `torso_sblade_kimono`, `skirt_sblade_hakama` |
| elite2, floor 2, vermilion | `smaul` | `torso_smaul_do`, `shoulder_l/r_smaul_cask`, `skirt_smaul_kusazuri` |
| elite3, floor 3, hide and brass | `svault` | `back_svault_store` (strongbox and keys) |
| elite4, floor 4, crimson | `stower` | `skirt_stower_robe` (three eaves), `shoulder_l/r_stower_eave`, `torso_stower_do` (lit window) |
| elite5, floor 5, gold | `smoon` | `back_smoon_horo` (a moon of stretched cloth) |
| lesser1, lesser2 | `sthrall`, `slurker` | `back_sthrall_wood`; `back_slurker_sail`, `arms_slurker_fins`, `back_slurker_tail` |
| guardian2 | | `back_foxfan_tails` (rides on the hips) |
| Abbess | `tide` | `head_tide_abbess`, `back_tide_ring`, `sleeves_tide_sode`, `skirt_tide_robe` |
| Precentor | `cantor` | `head_cantor_cap`, `back_cantor_belfry`, `torso_cantor_robe`, `skirt_cantor_robe` |
| Jamsheed | `slayer` | `head_slayer_mane`, `torso_slayer_coat`, `sleeves_slayer_sode`, `shoulder_l_slayer_sode`, `skirt_slayer_tails`, `back_slayer_ledger` |
| Knocker-Up, Bath-chair Bandit, Mayor | | `head_town_nightcap`, `back_knocker_clock`; `head_town_icebag`, `back_chair_basket`; `back_mayor_lamps` |

The Usurper King's crown and letters are in `usurper.py` (worn as `guardian5@at_throne`, once an heir has taken the throne).
The last ones are in `last_foes.py`:

| Who | Parts |
|---|---|
| The Unburied King (`king`) | `head_spade_king` (a crown of spades), `back_king_cape` (the hill he came up through, its ore still lit), `wpn_king_spade`; the rest is his `emperor` armour, dyed |
| lesser3, the Forge Hand | `back_forge_bellows`, `wpn_forge_sledge` |
| lesser5, the Pyre Guard | `back_pyreguard_flames` |
| elite2, the Mayor, the Moor Slinger | `shield_smaul_lid`; `wpn_mayor_mace`; `belt_stones_strap` (and the feathers on `head_slinger_hood`, `moor_sets.py`) |

A two-handed weapon wants its name in `HAFTS` (`game/scripts/rig_clips.gd`), or a duel's foe swings it in one hand.

They replace `head_choir_*`, `back_abbess_ring`, `skirt_abbess_robe`, `head_ronin_jamsheed`, Jamsheed's kimono, sleeves, hakama and roll, and
`back_boss_fox_tail`: the older scripts still draw those, and they are deleted again after such a run. After `tailor_cast.py` run
`tools/nightfall.py` and `tools/hollow.py` too: both add to the manifest it writes.

## The rest of batch 12

Built by `boss_heads`, `foe_heads`, `boss_armour`, `boss_sets`, `hero_sets`, `weapons` and `map_rocks` (`SG_ONLY=1 bash build.sh <file> DIR` writes only the
plain parts). Pictures are Blender drawings of the parts laid on the T-pose body; none of this has been seen in the game yet.

| Set | Parts |
|---|---|
| Cinder Warden (guardian1), amber | `head_oni_furnace`, `torso_furnace_do`, `shoulder_l/r_furnace_sode`, `arms_furnace_kote`, `legs_furnace_suneate`, `skirt_furnace_kusazuri`, `feet_sabaton_heavy`, weapon `wpn_kanabo` |
| Duelist (guardian2), vermilion | `head_kitsune_duelist`, `torso_kitsune_do` (sash and bow in it), `sleeves_kitsune_sode`, `arms_kitsune_kote`, `legs_kitsune_suneate`, `skirt_kitsune_hakama`, `feet_tabi_waraji`, weapon `wpn_katana` |
| Regent (guardian5), gold | `head_shogun_regent`, `torso_regent_do`, `shoulder_l/r_regent_sode`, `arms_regent_kote`, `legs_regent_suneate`, `skirt_regent_kusazuri`, `feet_sabaton_heavy`, weapon `wpn_nodachi` |
| King, jade | `head_emperor_king` (gone: `head_spade_king`), `torso_emperor_do`, `shoulder_l/r_emperor_sode`, `arms_emperor_kote`, `legs_emperor_suneate`, `skirt_emperor_kusazuri`, `feet_sabaton_heavy`, weapon `wpn_naginata` |
| Widow (guardian4), crimson | `head_hannya_widow`, `torso_widow_kimono`, `sleeves_widow_sode`, `skirt_widow_robe`, `feet_tabi_waraji`, weapon `wpn_twin_kama` |
| Abbess, jade | `head_choir_abbess`, `torso_abbess_robe`, `sleeves_abbess_sode`, `skirt_abbess_robe`, `back_abbess_ring`, `feet_tabi_waraji`, weapon `wpn_bell_staff` |
| Precentor, crimson | `head_choir_precentor`, `torso_precentor_robe`, `sleeves_precentor_sode`, `skirt_precentor_robe`, `back_precentor_bell`, `feet_tabi_waraji`, weapon `wpn_bell_staff` |
| Big Gaz, amber | `head_oni_gaz`, `torso_gaz_band` (bare chest, strap, rope), `shoulder_l_gaz_lid`, `arms_gaz_wraps`, `legs_gaz_wraps`, `skirt_gaz_hide`, `feet_sabaton_heavy`, weapon `wpn_kanabo` |
| Jamsheed, red | `head_ronin_jamsheed`, `torso_jamsheed_kimono`, `sleeves_jamsheed_sode`, `arms_jamsheed_cuffs`, `legs_jamsheed_wraps`, `skirt_jamsheed_hakama`, `back_jamsheed_roll`, `feet_tabi_waraji`, weapon `wpn_katana` |
| Hero: Ronin, Shogun, Fox, Raven | `head_`, `torso_`, `shoulder_l_`, `shoulder_r_`, `arms_`, `legs_`, `skirt_`, `shield_` + `ronin`, `shogun`, `fox`, `raven`; feet `feet_tabi_waraji` |

- The weapon beside each boss is a suggestion.
- `skirt_*_robe`: one bell round both legs, open at the bottom; the Widow's is slit down the front. Give it cloth or body
  weights, never left and right by solid. `back_*` rides on chest.
- Hero heads leave the eyes and brows showing, so hide the hair but keep the face.
- `shield_*`: grip at the origin, outer face to +Z, up +Y.
- `sleeves_*`: two solids a side. The tube over the shoulder rides on upperarm, the bell on lowerarm.
- `skirt_kitsune_hakama`: one tube a leg, and a `seat` round the hips that rides on hips.
- `feet_*`: one object a side, all of it on the foot bone. The sole's underside is 6 mm below 0.
- Heads hide the hair and face under them, as Gravemaul's does.
- `rock_cow`, `rock_calf`, `rock_grit_1..3`: metres, true size, origin on the ground in the middle, face to +Z. The Cow and
  Calf run 0.6 m below 0 so they can sit in a slope. Colours: `iron_grey` stone, `iron_dark` undersides, `verdigris` turf.

### The common foes (`foe_sets.py`, picture `qc_foe_sets.jpg`)

| Foe | Parts, besides the feet |
|---|---|
| thrall | `head_thrall_kasa`, `torso_thrall_rags`, `sleeves_thrall_short`, `arms_thrall_wraps`, `legs_thrall_wraps`, `skirt_thrall_straw` |
| bandit | `head_bandit_brow`, `torso_bandit_jacket`, `sleeves_bandit_short`, `shoulder_l_bandit_pad`, `arms_bandit_wraps`, `legs_bandit_wraps`, `skirt_bandit_hakama` |
| poacher | `head_poacher_kasa`, `torso_poacher_jacket`, `sleeves_poacher_short`, `back_poacher_mino` (straw cape and quiver), `arms_poacher_cuffs`, `legs_poacher_wraps`, `skirt_poacher_hakama` |
| hexer | `head_hexer_eboshi`, `torso_hexer_robe`, `sleeves_hexer_sode`, `skirt_hexer_long` |
| brute | `head_komainu_brute`, `torso_brute_do`, `shoulder_l/r_brute_stone`, `arms_brute_granite`, `legs_brute_stone`, `skirt_brute_stone` |
| wight | `head_oni_wight`, `torso_wight_belly`, `sleeves_wight_short`, `back_wight_shell`, `arms_wight_wraps`, `legs_wight_wraps`, `skirt_wight_reeds` |
| keeper | `head_guard_keeper`, `torso_keeper_do`, `shoulder_l/r_keeper_sode`, `arms_keeper_kote`, `legs_keeper_suneate`, `skirt_keeper_kusazuri` |
| seer | `head_moon_seer`, `torso_seer_robe`, `sleeves_seer_sode`, `skirt_seer_robe`, `back_seer_moon` |
| pyre | `head_oni_pyre`, `torso_pyre_do`, `shoulder_l/r_pyre_sode`, `arms_pyre_kote`, `legs_pyre_suneate`, `skirt_pyre_kusazuri`, `back_pyre_banner` |
| raider | `head_oni_raider`, `torso_raider_wrap`, `shoulder_r_raider_sode`, `arms_raider_wraps`, `legs_raider_wraps`, `skirt_raider_hakama` |

Feet: `feet_sabaton_heavy` for brute, keeper and pyre, `feet_tabi_waraji` for the rest. `sleeves_*_short` ride on upperarm.
Dye the wight's skin like its face (`verdigris`); the pictures show the plain test body underneath.

### Shrine gates and pines (`map_shrine.py`, picture `qc_shrine.jpg`)

`gate_torii` (5.4 m wide, 4.5 m high, 2.7 m clear between the posts at the foot), `gate_torii_old` (one post snapped, the lintel leaning),
`pine_wind` (5.1 m high), `pine_tall` (7.7 m), `pine_low` (2.5 m). Metres, true size, front to +Z, origin on the ground; they run
0.4 m below 0 for slopes. Collide with the posts and trunks only.

### Foe weapons (`foe_weapons.py`, picture `qc_foe_weapons.jpg`)

Grip at the origin, head along +Y, cutting edge toward +Z. Shields face +Z with the hand at the origin.

| Foe | Weapon |
|---|---|
| brute | `wpn_kusarigama` (chain and weight hang from the butt, one rigid piece) |
| seer | `wpn_lantern_crook` (lamp glows, `ember`) |
| keeper | `wpn_pole_axe`, `shield_keeper_tall` |
| raider | `wpn_cleaver`, `wpn_tanto` |
| wight | `wpn_pickaxe` (the point is toward +Z) |
| poacher | `wpn_yumi` (belly of the bow toward +Z, string toward -Z) |
| hexer | `wpn_charm_staff` (gem glows, `ember`) |
| thrall | `wpn_farm_sickle` |
| bandit | `wpn_wakizashi`, `shield_bandit_round` |

### Townsfolk (`town_sets.py`, picture `qc_town_sets.jpg`)

The heads are headwear only, drawn over `head_heir_face`; keep the game's own faces, and hair under the headband. All wear `feet_tabi_waraji`.

| Who | Parts |
|---|---|
| farmer | `head_town_kasa`, `torso_town_farmer`, `sleeves_town_farmer`, `skirt_town_farmer`, `legs_town_wraps` |
| shopkeeper | `head_town_hachimaki`, `torso_town_shop`, `sleeves_town_shop`, `skirt_town_shop` (apron in it) |
| smith | `head_town_smithcloth`, `torso_town_smith`, `sleeves_town_smith`, `arms_town_smith`, `skirt_town_smith` (apron in it) |
| weaver | `head_town_kerchief`, `torso_town_weaver`, `sleeves_town_weaver`, `skirt_town_weaver` |
| elder | `head_town_zukin`, `torso_town_elder`, `sleeves_town_elder`, `skirt_town_elder` |

Farmer and smith sleeves are short and ride on upperarm; the others are split like `sleeves_*_sode`. The aprons are solids of their own:
give them the skirt's weights, or hips if a knee comes through.

### Hero extras (`hero_extras.py`, picture `qc_hero_extras.jpg`)

Extra choices that replace nothing: `hair_heir_locks`, `head_heir_menpo` (over `head_heir_face`), `shoulder_l_heir_sode`.
Short sleeves to close the armholes: `sleeves_fox_short`, `sleeves_raven_short`, and `sleeves_armour_short` to dye for any armour.

### The moor (`moor_sets.py`, picture `qc_moor_sets.jpg`)

Built at a man's size like every other set; the game scales them. All wear `feet_tabi_waraji`.

| Who | Parts |
|---|---|
| Rombald | `head_rombald`, `torso_rombald_robe` (rope belt in it), `belt_rombald_cord`, `back_rombald_mino`, `sleeves_rombald_short`, `arms_rombald_wraps`, `legs_rombald_wraps`, `skirt_rombald_hakama`, weapon `wpn_boulder_club`; body skin `7D838C` |
| Baht'at Ronin | `head_bahtat_ronin`, `torso_bahtat_robe`, `sleeves_bahtat_sode`, `legs_bahtat_wraps`, `skirt_bahtat_hakama`, `belt_bahtat_saya` (scabbard, on hips), weapon `wpn_nodachi` or `wpn_katana`; body skin `B4BDBD` |
| Moor Slinger | `head_slinger_hood`, `torso_slinger_jacket`, `back_slinger_cape`, `sleeves_slinger_short`, `arms_slinger_wraps`, `legs_slinger_wraps`, `skirt_slinger_hakama`, `belt_slinger_pouch` (on hips), weapon `wpn_sling` (stone and cords are solids of their own) |

The cape hangs from the chest to the hips: give its lower half hip and thigh weights as for the straw capes. Rombald's cord is a loop on the
body's weights with a knot and two ends on hips.

### Dungeon pieces (`hall_pieces.py`, picture `qc_hall_pieces.jpg`)

Each keeps the size and the pivot of the boxes in `dungeon_build.gd` and `dungeon_piece_*.gd` it stands for. The colour `ember` is lamp amber here.

| Part | Origin | Stands for |
|---|---|---|
| `hall_door_l`, `hall_door_r` | middle of the door, on the floor | the two sliding leaves, for a door 2.4 m wide and 3.2 high: scale x to the door |
| `hall_door_seal` | its middle (y 1.65 on the door) | the paper seal, both faces |
| `hall_gate` | its top | the hung gate, 2.4 x 3.2 |
| `hall_counterweight_frame`, `hall_counterweight` | floor; middle of the stone | the counterweight gate's puzzle, rope in the weight |
| `hall_lever_base`, `hall_lever_arm` | floor; the pivot (put it at y 0.5) | lever |
| `hall_log_mid`, `hall_log_end` | top of the log, middle | balance log, 0.9 m wide along Z: repeat the 2 m middle, then an end (its cut face is toward -Z; turn one round) |
| `hall_log_post`, `hall_log_weight` | the log's top; where it hangs | end post; swinging weight, 3.3 m of rope |
| `hall_lantern_post`, `hall_lantern_post_lit`, `hall_lantern_light` | floor; the light's middle (y 1.75) | lantern line: the light is its own part so it can be lit or dark |
| `hall_lantern_stand` | floor | floor lantern |
| `hall_plate` | floor | pressure plate, 1.6 m |
| `hall_bell`, `hall_gong`, `hall_gong_frame` | middle | bell order; deflect target. Let the frame's posts down by scaling or add a post below |
| `hall_statue_archer`, `hall_statue_eye` | floor | deflect statue; its eyes are a part of their own |
| `hall_statue_guard`, `hall_statue_sword` | floor; the grip | sign lock's swordsman: turn the sword to the stroke |
| `hall_chest`, `hall_chest_lid` | floor; the hinge (put it at y 0.575, z -0.37) | chest |

### Toffley, the spa village (`village_pieces.py`, picture `qc_toffley.jpg`)

True size, front to +Z, origin on the ground in the middle of the walls unless it says otherwise. Sizes are those of `overworld_toff.gd`, so its solids and walkable surfaces still hold. `ember` is lamp amber, except on the carved stone, where it is jade. Each is one merged mesh: place it once, do not repeat the big ones.

| Part | Size | Notes |
|---|---|---|
| `toff_bathhouse` | 8.4 x 5.6, walls 3.5, ridge 5.8 | y 0 is the floor; stone foot runs 3 m down; three steps; louvred steam vent on the ridge, so let steam out at y 6.2 |
| `toff_bath_gate` | 3.2 clear between posts, 4.3 high | posts at x +-1.75; stands across the path |
| `toff_steam_lid` | 0.84 across | grated stone vent for the ground, steam out of its top |
| `toff_teahouse` | 10.6 x 6.6, walls 5.4, ridge 8.2 | tiled porch at x 2.4 reaches z 5.5 with its posts at z 5.05; cake shelf at x -3.2 |
| `toff_bridge` | 6 x 22 | y 0 is the world's 0, not the ground; origin at (322, 16). The setts follow the deck height formula; arches, piers and cutwaters stand where the boxes did, for water at -0.55 |
| `toff_bandstand` | 6 m across, floor at 0.6 | new, so it needs a solid and a walkable floor; steps on +Z |
| `toff_cottage` | 5 x 5.5, walls 4.5, ridge 6.7 | gritstone, single house; for a row, set them side by side |
| `toff_signpost` | 3.2 high | three arms with brush marks, no words |
| `toff_tub_a`, `toff_tub_b` | 0.84 across | red and white, white and gold |
| `toff_ring_stone` | 3.6 x 2.7, top at 0.85 | scale for the other two stones |

### The hero's starter outfit (`hero_start.py`, picture `qc_hero_start.jpg`)

An option. It replaces nothing until the owner has seen it. Wear all of: `torso_start_kimono`, `sleeves_start_short`, `arms_start_wraps`, `legs_start_wraps`, `skirt_start_hakama`, `shoulder_l_start_sode`, `belt_start_pouch`, with `feet_tabi_waraji` and `hair_heir_locks`. The strap in `belt_start_pouch` runs over the right shoulder and is skinned to the trunk like the other straps. The scarf's tail is part of the torso.

### Clan camp (`camp_pieces.py`, picture `qc_camp.jpg`)

True size, the edge along X, outside to +Z, y 0 at the piece's base, feet running 0.6 below it. Each is the whole, finished piece for one 4 m edge of `overworld_build.gd`; keep the boxes for one that is damaged or down.

| Part | Stands for | Triangles |
|---|---|---|
| `camp_fence` | `pale` | 776 |
| `camp_palisade` | `palisade` | 1,600 |
| `camp_rampart` | `rampart` | 2,168 |
| `camp_gate` | `campgate` | 1,432 |
| `camp_timbergate`, `camp_stonegate` | `timbergate`, `stonegate` | 3,064, 3,120 |
| `camp_watchtower` | `watch` | 2,964; deck at 3.6, ladder on the back |
| `camp_standard`, `camp_standard_cloth` | `standard` | 456, 432; the cloth is its own part so it can take the clan's colour (`blood_dark`); lay the crest at x 0.56, y 4.1, z 0.09 |
| `camp_vault` | `vault` | 560 |

### The clan keep (`keep_pieces.py`, picture `qc_keep.jpg`: full above, phone below)

Sizes of `overworld_clan_keep.gd` on `claude/project-thread-1k2f9c`. Outside to +Z, y 0 at the piece's base, feet 0.6 below it.

| Part | Stands for |
|---|---|
| `keep_bastion` | `bastion`, one 4 m edge, 4.8 to the wall's top |
| `keep_gate` | `keepgate`: iron-bound stone posts at x +-1.7, two roofs; its old iron plate at y 4.62 is hidden by the lower roof: hang `clan_plate` and the mask as in "Clan masks" below |
| `keep_tower_1` to `keep_tower_4` | `tenshu` in the four stages of `_grown`: legs and floor, lower storey, skirt roof and upper storey, crown. All four share one origin: show 1 to n |
| `keep_hanging` | the clan's cloth, origin at its top edge: put it at y 6.45 on the lower storey's front, 2.75 out; the crest lies 0.05 before it |

### Phone versions (`*_low.glb`, pictures `qc_low.jpg`, `qc_keep.jpg`)

Built by the same scripts with `SG_LOW=1`, so outline, footprint, origin and colours are those of the full piece. Left out: window bars, rope lashings, studs, balusters, tile relief (the tile lines stay as colour), ladder rungs.

| Part | Full | Phone |
|---|---|---|
| `camp_fence_low` | 776 | 208 |
| `camp_gate_low` | 1,432 | 856 |
| `camp_palisade_low` | 1,600 | 406 |
| `camp_rampart_low` | 2,168 | 826 |
| `camp_standard_cloth_low` | 432 | 408 |
| `camp_standard_low` | 456 | 244 |
| `camp_stonegate_low` | 3,120 | 1,366 |
| `camp_timbergate_low` | 3,064 | 1,270 |
| `camp_vault_low` | 560 | 256 |
| `camp_watchtower_low` | 2,964 | 1,736 |
| `keep_bastion_low` | 2,544 | 730 |
| `keep_gate_low` | 4,264 | 1,830 |
| `keep_hanging_low` | 148 | 148 |
| `keep_tower_1_low` | 2,420 | 1,444 |
| `keep_tower_2_low` | 1,532 | 540 |
| `keep_tower_3_low` | 2,424 | 920 |
| `keep_tower_4_low` | 2,580 | 1,404 |
| `toff_bandstand_low` | 4,528 | 2,368 |
| `toff_bath_gate_low` | 2,892 | 1,170 |
| `toff_bathhouse_low` | 7,244 | 2,824 |
| `toff_bridge_low` | 5,832 | 1,976 |
| `toff_cottage_low` | 6,780 | 2,770 |
| `toff_steam_lid_low` | 152 | 92 |
| `toff_teahouse_low` | 10,516 | 3,652 |

### Damaged forts (picture `qc_ruins.jpg`), each with a `_low`

Cut from the whole pieces, same origin and footprint. The game's height for a damaged piece slides (`_whole`: 0.35 to 1 of `_high`), so pick by it: whole at 1, `_hurt` from 0.70 (its top is about 0.86), `_broken` below that (about 0.54), `_down` at 0. Scale y by up to a sixth if the top must meet the solid's exactly; the feet are deep enough.

| Part | Stages | Stands for |
|---|---|---|
| `camp_fence`, `camp_palisade`, `camp_rampart`, `keep_bastion` | `_hurt`, `_broken`, `_down` | `pale`, `palisade`, `rampart`, `bastion` |
| `camp_gate`, `camp_timbergate`, `camp_stonegate`, `keep_gate` | `_hurt`, `_broken`, `_down` | the four gates; nothing hangs or lies in the way through until it is down |
| `camp_watchtower` | `_hurt` (deck at 3.02), `_broken` (deck at 1.87), `_down` | `watch`: its deck stands at 3.6 x `_whole` |
| `camp_standard_down` | | `standard` at 0 |
| `keep_tower_down` | | `tenshu`, `_grown` 0 |
| `keep_tower_break_1`, `_2`, `_3` | | torn edge for `_grown` 1, 2, 3: show with `keep_tower_1` to `keep_tower_n`, same origin |

### Ballusbag, the older town (`town_pieces.py`, picture `qc_town_kit.jpg`), each with a `_low`

True size, front to +Z. Sizes are those of `overworld_places.gd` on `claude/project-thread-1pzekd`, so solids and roads stay. Skipton is the real town Ballusbag is drawn from: there is one town in the game, not two.

| Part | Made at | Stands for, and how to scale it |
|---|---|---|
| `town_house`, `town_house_stone` | 7.0 x 6.0, walls 3.2, rise 2.6 | `_add_house` (stone north of z 0): use as it is |
| `town_row_timber`, `town_row_shop`, `town_row_stone` | 4.0 wide, 6.0 deep, walls 5.4, rise 2.4 | `_terrace`: scale x by w/4, z by d/6, y by (h + rise)/7.8. Roofs meet edge to edge. The timber ones jetty 0.35 over the street as the drawn-on houses do. Shops on the market and Canal Ward rows. Mirror x for variety (flip the winding with it) |
| `town_wall` | 4.0 long, walk at 3.6, merlons to 4.6 | one length of the ring wall, y 0 at its `y` (0.5 under the ground): scale x to the length |
| `town_gate_tower` | 3 x 3, eaves at 7, tip 9.7 | gate towers, y 0 at `qy`; its red hangings are on +Z and -Z: turn it so they face along the ring as now |
| `town_stall` | 1.9 x 3.0, awning 2.1 to 2.8 | the market stalls; the open side with the goods is +X |
| `town_well` | ring 0.9, roof tip 3.1 | the `well` prop |
| `town_cross` | 3.7 across, 5.6 high | the market cross blocks at (-3.6, -6) |
| `town_canal_bridge` | 6 x 16, deck level at 0.75 | the south-west and south-east road bridges; y 0 is the world's 0, runs along Z. For the 4 m one scale x by 0.67; the footbridge at (20, 63) is 4 x 9 |
| `town_lock_gate` | 9 m across along Z, beams to 9.1 | one of the two gates at `LOCK_X` +-5; y 0 is the world's 0; it points to +X, so turn the far one round or keep both pointing upstream |
| `town_lock_wall` | 12 x 0.8, top at 1.0 | the lock's two sides at z +-4.6 |

Still blocks: the church, the two warehouses and the keep. They are one-off buildings, not kit.

### The wild land (`wild_pieces.py`, picture `qc_wild.jpg`), each with a `_low`

True size, origin on the ground, front to +Z, undersides sunk a little for slopes. Rocks are flat-faced on purpose.

| Part | Triangles, full / low | Stands for |
|---|---|---|
| `wild_rock_1` | 70 / 44 | the scatter `rock`: 1.2 high, about 1 m in radius, near the old 1.25 at size 1 |
| `wild_rock_2` | 100 / 66 | `rock1`: 1.9 high, as its solid |
| `wild_rock_3` | 174 / 110 | new, a group 4 x 2.7 and 2.2 high: needs a solid |
| `wild_fallen_tree` | 760 / 426 | new, 5.9 long along X, trunk about 0.8 high: needs a solid |
| `wild_stump` | 276 / 224 | `stump`, 0.54 high |
| `wild_bamboo_1`, `_2` | 3612, 2064 / 1092, 624 | new, 5 m clumps: use few of the full ones |
| `wild_reeds` | 700 / 312 | one clump for the four `reed` stalks |
| `wild_shrine`, `wild_shrine_light` | 1370 + 90 / 696 + 36 | new, 2.2 high; the light is separate, jade, meant to glow |
| `wild_guardian` | 458 / 210 | new, 1.15 high, for waysides and crossings |
| `wild_grave_1`, `_2`, `_3` | 264, 442, 416 / 128, 258, 244 | new: upright stone, five rings, warrior's mound |

The game tints scattered rock and leaf by biome. These carry their own colours, so tint lightly or only the stone.

### Ballusbag's one-off buildings (`town_landmarks.py`, picture `qc_town_landmarks.jpg`), each with a `_low`

True size, front to +Z, same footprints as `TOWN_BLOCKS`, `TOWN_ROOFS` and `_add_town`. One mesh each: they replace every block, `TRIM` piece and cel addition of that building.

| Part | Triangles, full / low | Where it goes |
|---|---|---|
| `town_church` | 15494 / 5580 | origin is the nave's middle: (16.7, -14.5), y 0 on the ground, no turn. Tower on -X with the west door, chancel on +X. The tower has an open bell loft at 8.9 to 12.3 and a tiled roof from 12.5 to 15.6 where the flat top was: give its entry in `TOWN_ROOFS` a rise of about 2.6 |
| `town_warehouse_1` | 6100 / 2454 | (21, 95), y 0 at world height 0.9, turned half round so the doors face the quay. Eaves at 7.0 in the world, rise 2.6, as now |
| `town_warehouse_2` | 5660 / 2378 | (31.5, 95), the same way. Eaves at 7.8 |
| `town_keep` | 24172 / 9564 | `Land.KEEP`, y 0 at `ky`, no turn, gate to +Z. Corner towers' roofs start at 11.0, the storeys' at 13.0 and 16.8, tip at 21: the present solids fit |

Roofs overhang the footprints by 0.3 to 0.95 m, above head height. The keep is the heaviest piece in the kit: use the light one beyond the castle ward.

### Clan masks (`clan_masks.py`, picture `qc_clan_masks.jpg`), each with a `_low`

One for each entry of `MASKS` in `clan.gd`. True size, front to +Z, origin at the middle of the back.

| Part | Triangles, full / low |
|---|---|
| `clan_mask_fox` | 1190 / 776 |
| `clan_mask_helm` | 1400 / 920 |
| `clan_mask_reed` | 1750 / 972 |
| `clan_mask_crow` | 1414 / 952 |
| `clan_plate` | 228 / 204 |

The knots and tassels alone are named `blood_dark`: tint that name with the clan's `CORDS` colour.

`clan_plate` is 0.72 x 0.70, its back at 0 and its front at 0.07. Put both at x 0, on the gate's own origin:

| Gate | Plate at y, z | Mask at y, z |
|---|---|---|
| `camp_gate` | 3.38, 0.17 | 3.38, 0.24 |
| `camp_timbergate` | 3.76, 0.20 | 3.76, 0.27 |
| `camp_stonegate` | 4.02, 0.20 | 4.02, 0.27 |
| `keep_gate` | 3.94, 0.55 | 3.94, 0.62 |

For the inner side as well, turn both half round and negate z. Hide them once the gate is not whole: its beams go first.

### The odd things the quests talk about (`gag_*`)

Made by `tools/oni/gag_pieces.py` (`SG_SETS` bell, sheep, prof, horse, drain, small, heron, signs). Same rules as every other piece: metres, one plain mesh,
flat named colours, +Y up, front +Z, foot at y 0 unless said; `_low` for phones. Positions are for the city scripts of PR 191 as read at 5ab22db.
None of them moves by itself. Picture: `qc_gags.jpg`.

| Part | Triangles (full / low) | What and where |
|---|---|---|
| `gag_bell_novice` | 5200 / 2106 | `city_bell`: the Priory's cracked bell in the grass, a novice asleep in it. 2 m wide, mouth to +Z. Take it away once Enoch has the bell. |
| `gag_bell_mended` | 2972 / 1076 | The same bell, riveted. **Origin is the top of its loop**; it hangs 1.46 m down and is 1.13 m wide. For `_bell_frame`: on the hook, about 3.1 m over the stone foot, and move the striking log 0.55 m further out along x or it stands inside the bell. Swings about its origin. |
| `gag_sheep` | 3208 / 1590 | A plain sheep with an opinion; for the crosses, Malhollow's flock (`cove_flock`), anywhere. 1 m high. |
| `gag_sheep_bishop` | 3596 / 1934 | `city_hall`: the sheep at the Three Crosses that is down as the Bishop. |
| `gag_straw_professor` | 1678 / 1148 | `city_hall`: Professor of Being Hit. Stands in for one of the dojo's `STRAWS` (same height and arm span; the post goes 0.3 m into the ground). |
| `gag_horse_blue` | 4670 / 2462 | `city_stage`: Nell's all-blue horse, for two people. 2.1 m to the ears, 2.8 m long, nose to +Z. By the chapel or the Market Cross once the play is on. |
| `gag_drain_river` | 1202 / 832 | `city_waters`: the drain at the Tenter Fields. 1.85 m wide, back at z -0.5, dye runs out to z +0.9; the slab goes 0.1 m into the ground. |
| `gag_goldfish` | 1204 / 578 | `city_waters`: 0.3 m long, **origin at its middle**. In the Pump Pagoda's basin, water at 1.0 m; turn it round the pump's barrel at 0.55 m from the middle. |
| `gag_flask_frog` | 1496 / 896 | `city_home_cove`: Jenny's flask of Foss with her ambassador in it. 0.4 m, on the basin's step. |
| `gag_stamp_shortbread` | 1616 / 1032 | `city_market`: the royal stamp and what Hetty pressed with it, on a plate 0.45 m wide. |
| `gag_slate_owl` | 740 / 728 | `city_school`: MISS PEGG IS A OWL, as a drawing. Leans on its own prop; by the school door or the mill. |
| `gag_heron` | 2292 / 1276 | `city_home_nab`: the heron at the weir, in a hat and a red scarf, on one leg. 1.45 m. |
| `gag_sign_cit`, `gag_sign_y` | 1990 / 726, 1390 / 598 | `city_charter` torn in half: one gate sign each. Boards at 1.5 to 2.4 m, posts go 0.3 m into the ground, 3.0 m and 2.0 m wide. |

### Hats for the two cities' people (`head_town_*`)

Made by `tools/oni/city_hats.py`. Worn over the game's own face in place of the hair (what hair shows is part of the hat), rigid on the head:
`tools/tailor_import.py` `follow()` already treats any `head_town_*` that way. Copy the GLB to `tools/parts/oni/`, name it in the person's `TOWN`
row in place of the old head part, take the `hair_*` piece out of the person's `NEW_FACES` row, run `tailor_import.py`, `tailor_cast.py`, then `node tools/low_figures.mjs`
(that makes the phone version, so there is no `_low` here). Picture on the game's faces: `qc_city_hats.jpg`.

| Part | Triangles | Who | What |
|---|---|---|---|
| `head_town_flatcap` | 1196 | `npc_sensei` | A shinobi's hood and red knot, and over it the flat cap. |
| `head_town_starch` | 918 | `npc_ada` | A coif starched into two wings, 0.64 m across, brass badge of the Waters. |
| `head_town_threehats` | 972 | `npc_winnie` | Three hats on one head, the price on the brim. |
| `head_town_alderman` | 872 | `npc_gideon` | A tall lacquered hat with the CITY sign already on it. |
| `head_town_preacher` | 770 | `npc_enoch` | A wide black hat, a loom shuttle for a feather. |
| `head_town_owlbun` | 1104 | `npc_pegg` | Hair in two owl's points, a bun held by a ruler and a pencil. Brings its own spectacles: choose a face without any (`kayleigh` is fine). |
| `head_town_dyer` | 1136 | `npc_silas` | An indigo cloth with tenterhooks stuck through the band and a skein hung behind. |
| `head_town_diva` | 1672 | `npc_ottoline` | A paper crown and the two masks of the trade over long red hair. |

### Headgear for the rival clans and the Nowt Sea (`head_town_*`, batch 14)

Made by `tools/oni/band_hats.py`; worn as the city hats are. Fitted on branch `claude/project-thread-b4ckei-bands`: the sea's people by their `TOWN` rows, a
clan's raiders by `band_<mask>` rows of `models/mod_wear.json`, which `raid.gd` `_dress` asks for. Pictures: `qc_band_hats.jpg`, in the game `qc_band_hats_game.jpg`.

| Part | Triangles | Who | What |
|---|---|---|---|
| `head_town_kite` | 1405 | the Ashen Kite (mask `fox`) | A court clerk's cap with the form pasted on, stamped; ledger and brush behind the ears, a kite's tails. |
| `head_town_moth` | 1962 | the Salt Moths (`reed`) | A dusty hood with a moth's eyes and feelers, and the lantern they follow on a rod in front. |
| `head_town_kettle` | 2134 | the Quiet Kettle (`helm`) | A kettle, with its handle, spout and tag. |
| `head_town_crow` | 2754 | Crow's Wedding (`crow`) | A crow's hood with a bill, a wreath and an eleven-year-old veil. |
| `head_town_maud` | 1814 | `npc_maud` | A cocked hat with its lamps lit, two plumes, red hair. |
| `head_town_halyard` | 1352 | `npc_halyard` | A captain's cap over a ninja's hood; the badge is a throwing star. |
| `head_town_peg` | 1010 | `npc_peg` | An oilskin hat with a gull living on it. |
| `head_town_verna` | 990 | `npc_verna` | A flier's cap, goggles, a griffin's feather and a herring in the band. |

### The Midnight Noodle House (`hall_*`, `wpn_dashi_ladle`, batch 15)

Made by `tools/oni/noodle_pieces.py` for the hall of that name. True size, origin on the ground, front +Z; none of them moves. Each has a `_low`. Picture: `qc_noodle_house.jpg`.

| Part | Triangles (full / `_low`) | What |
|---|---|---|
| `hall_cat_asleep` | 1356 / 660 | The house cat, a lucky cat off duty, curled on its own tail. |
| `hall_stockpot` | 1910 / 1108 | The great stockpot, 1.2 m across, rim at 1.05 m, on its brick fire; the paddle in it reaches 1.41 m. The fire's mouth is the front. `ember` is the fire. |
| `hall_noodle_bowl` | 148 / 112 | A bowl with an egg, chopsticks across it. |
| `hall_noodle_rack` | 2340 / 912 | Noodles drying on two rails, 2 m wide. |
| `wpn_dashi_ladle` | 1006 / 620 | Auntie Dashi's ladle: a stockpot on a pole, 2.17 m in all. As the other polearms: grip at the origin, pole along +Y, the pot's mouth to -Z (the striking side). |

### The griffins of the Midnight (`griffin_*`, batch 16)

Made by `tools/oni/griffin_pieces.py`. Five parts, so that they move: `griffin_body` (3195 triangles), `griffin_head` (1213, origin on the neck at 0, 2.02, 0.86), `griffin_tail` (338, origin at its root, 0, 1.36, -1.26), `griffin_wing_in` (269, origin at the shoulder) and `griffin_wing_out` (256, hangs from the inner half at 1.15, 0.16, 0.28). The wings are the +X ones; mirror them for the other side. Faces nothing can see are taken out. Each has a `_low`, which the game does not use: the sea's pack is one for all tiers. Pictures: `qc_griffins.jpg`, `qc_griffins_game.jpg`.
In the game: `tools/sea_parts.py --griffins` writes them into the sea's pack; `game/sea/sea_deck.gd` turns the heads and tails (`_looks`) and lets the wing tips trail (`_fold`).

### Neil the Seal (`neil_*`, batch 17)

Made by `tools/oni/neil_pieces.py` for the joints of `game/scripts/neil_figure.gd`, each part with its joint at the origin: `neil_body` (1894 triangles), `neil_chest` (968), `neil_head` (1141), `neil_jaw` (238), `neil_flipper` (426, his +X side; mirrored for the other) and `neil_rope` (872, on the chest's joint). The materials `n_hide` and `n_tell` are the ones that light up in a fight. No `_low`: phones keep the plain shapes. Picture: `qc_neil_game.jpg`.
In the game: `tools/neil_parts.py` writes them into the desktop's map pack (`game/land/neil.bin`), and `game/land/neil_parts.gd` hangs them.

### Doreen the kraken and the wool barge (`kraken_*`, batch 18)

Made by `tools/oni/kraken_pieces.py` for `game/sea/sea_wool.gd`, each where the part of the same name stood: `kraken_doreen` (3783 triangles; bun, two oars, fins, glasses, a knitted patch), `kraken_jumper` (840), `kraken_arm` (1361; its tip goes once round the needle), `kraken_sleeve` (476; white and grey, the game dyes it), `kraken_barge` (1489; deck flat at 1.3, 16 by 12) and `kraken_glow` (140, her lamps). Picture: `qc_kraken_game.jpg`.
In the game: `tools/sea_parts.py --kraken` writes them into the sea's pack. No `_low`: phones get the same ones.

### The Night Foreman (`foreman_*`, batch 19)

Made by `tools/oni/foreman_pieces.py` for the joints of `game/scripts/foreman_figure.gd`, each with its joint at the origin: `foreman_chest` (7675 triangles; the bell, his face, the belt and the rota), `foreman_hat` (2331), `foreman_arm` (935) and `foreman_leg` (654), both his +X side and mirrored for the other, and `foreman_log` (1379). `f_hide` and `f_tell` are the ones that light up in a fight. No `_low`: phones keep the plain shapes. Picture: `qc_foreman_game.jpg`.
In the game: `tools/neil_parts.py` writes them into the desktop's map pack (`game/land/foreman.bin`), and `foreman()` in `game/land/neil_parts.gd` hangs them.

### The nine at the top of the climbs (`high_*`, batch 20)

Made by `tools/oni/high_pieces.py` for the moving nodes of `game/scripts/overworld_high.gd`, each piece with its node at the origin. `_n` is what stands still.

| Who | Pieces |
|---|---|
| Sensei Brenda, a hen | `high_brenda_n` (nest, two eggs, one in training), `_body`, `_head` |
| Mr Hoots, an owl | `high_hoots_n` (perch, ledger, abacus), `_body`, `_head` |
| Gary, a gargoyle | `high_gary_n`, `_head` (with a sparrow's nest) |
| The Royal Weathercock | `high_cock_n`, `_card` (the compass, red end north), `_spin` |
| Long Geoff, a heron | `high_geoff_n` (one leg, rod, creel), `_neck`, `_head` |
| Mrs Whistle, a kettle | `high_whistle_n` (table, brazier, dango), `_pot`, `_lid`, `_cup` |
| Daisy, a cow | `high_daisy_n` (jug, daisies), `_body`, `_head`, `_jaw`, `_tail` |
| Old Billy, a goat | `high_billy_n` (stick, coil, sandwich), `_body`, `_head` |
| Sir Reginald Slow, a snail | `high_reg_n` (tape, purse, course), `_body`, `_stalks` |

About 46,800 triangles in all, one creature in sight at a time. No `_low`: phones do not show them. Picture: `qc_high_game.jpg`.
In the game: `tools/high_parts.py` writes them into the desktop's map pack (`game/land/high.bin`), and `game/land/high_parts.gd` hangs them.

### Batch 21: the wayside oddities (`tools/oni/way_pieces.py`)

Twelve strange things by the road (`game/land/wayside.gd`), modelled in place of their boxes. `way_<site>` stands still, with its origin on the ground at the site; the rest move, each with its origin where the script holds it.

| Site | Pieces |
|---|---|
| The riddling crow | `way_crow` (a straw parson, a mouse in his pocket), `_bird` (monocle), `_boot`, `_bell`, `_bottle` on their stones |
| The cheese roll | `way_cheese` (barrel, cloth, purse), `_flag`, `_wheel` |
| The dojo | `way_dojo` (gate, rock, mat), `_ram` |
| The postman | `way_post` (standing stone), `_rut`, `_bag`; `way_box`, `way_box_hand` |
| The watched kettle | `way_kettle` (kettle, cups, tally board), `way_puff` |
| The writing desk | `way_desk`, `_quill`, `_flame` |
| The occupied spring | `way_sauna`, `_towel`, `way_puff`, `way_sign` |
| The ninth stone | `way_stones`, `_ninth` |
| Tea, jam or cream first | `way_tea` |
| Hopscotch | `way_hop` (wall, marbles), `_slab` |
| Bog snorkelling | `way_snorkel_stool`, `_rush`, `_reed`, `way_sign` |

About 48,700 triangles in all. No `_low`: phones do not show them. Picture: `qc_way_game.jpg`.
In the game: `tools/way_parts.py` writes them into the desktop's map pack (`game/land/way.bin`), and `game/land/way_parts.gd` hangs them.

### Batch 22: Malhollow's sheep and the far areas' landmarks (`tools/oni/mark_pieces.py`)

More pieces of the wayside pack (`way_*`, packed by `tools/way_parts.py`), each with its origin where the old boxes had it.

| Thing | Pieces |
|---|---|
| Malhollow's sheep | `way_sheep_a` (looking ahead), `_b` (grazing), `_c` (looking round, with a bell), facing +x; `way_sheep_belt`, the white belt of the dojo's five |
| Summit cairns of the Nabs | `way_cairn` (red pennant; a small stone guardian in a red bib) |
| Hawton | `way_clock`, `way_long_post` (seven pennants), `way_start_pole`, `way_start_cord` |
| Howarth Edge's stone lanterns | `way_lamp`, `way_lamp_fire`, `way_lamp_cloth` (the home one's) |
| The fell race's coal sack | `way_sack` |

About 14,000 triangles in all. No `_low`: phones keep the boxes. Picture: `qc_mark_game.jpg`.

### The masters of the dungeon halls (`masters.py`)

Each has a head of its own and one or two pieces; the rest of its clothes are shared (`WEAR` in `tailor_import.py`). `back_*` ride on the chest, the
shoulders on upperarm; `belt_thunderhide_drum` is stiff on the spine and grows with him (`follow()` has a line for it). `MASTERS=heron,dashi` draws only those.

| Who | Parts |
|---|---|
| heron | `head_heron`, `back_heron_wings` |
| wickkeeper | `head_wickkeeper`, `back_wickkeeper_candles` |
| unwritten | `head_unwritten`, `back_unwritten_pages`, `skirt_unwritten_sheets` (over the hakama) |
| thirteenth | `head_thirteenth`, `back_thirteenth_ring` (the twelve), `shoulder_l/r_thirteenth_stone` |
| shears | `head_shears`, `back_shears_mino`, `wpn_shears_giant` (opens in the plane of the swing) |
| thunderhide | `head_thunderhide`, `belt_thunderhide_drum`, `back_thunderhide_drums`, `wpn_thunderhide_bachi` |
| glassblower | `head_glassblower`, `back_glassblower_orbs`, `wpn_glassblower_pipe` |
| dashi | `head_dashi`, `back_dashi_stockpot` (she keeps `wpn_dashi_ladle`) |

# The dungeon halls' sets for the hero (`who/hall_sets.py`; `SG_SETS=heron,wick,paper,cairn,moss,drum,glass` picks some)

Each hall has `head_hs_*` (rigid on the head, the hero's eyes and brows showing), `torso_hs_*`, `shoulder_l/r_hs_*` and `shield_hs_*`; the Vault and
the Drum also `back_hs_*` (rigid on the chest). Sleeves, legs, skirts and feet are the cast's, dyed by `models/mod_wear.json`.
`build.py --look OUT.png ... -- item:heron_kasa,heron_robe,heron_lily` draws the hero in any mix of them.

| Hall | Name | What it is |
|---|---|---|
| Still Water | `heron` | reed hat with a heron's crest, breast plumes, folded wings, a lily pad |
| Lantern Vault | `wick` | a lamp hung before the hood, a bandolier of candles and two dishes of them behind, set wax, a pierced brazier lid |
| Paper Keep | `paper` | a helmet folded from a page, pleated shoulders, a written page down the front, a two-lobed war fan |
| The Twelve | `cairn` | antlers on a dry-stone cap, dry-stone belly and shoulders, a kerbstone with cup and ring |
| Root Court | `moss` | a bonsai on a moss hat, bark staves, shelf fungus, a slice of trunk with a shoot |
| Hollow Drum | `drum` | an iron hat with a thunder comma, a laced drum for a belly, the ring of drums behind, a drum |
| Glass Kiln | `glass` | a raised visor and a breathing mask, scales of glass, three crown panes a shoulder, a leaded pane |

# Shapes for places and for the commonest foes (`who/region_pieces.py`; `SG_SETS=mane,yoke,...` picks some)

One big shape each, to be told apart at a third of the size. `back_*` ride on the chest, the lantern on the hips.

| Part | Who |
|---|---|
| `back_gytrash_mane` | gytrash: two tiers of fur as wide as the lane and a fan of hackles behind the head |
| `back_kappa_dome` | wight: a turtle's shell to be seen past both shoulders (in place of `back_wight_shell`) |
| `head_poacher_antlers` | poacher: `head_poacher_kasa` with a deer's antlers lashed on (drawn onto that file, so make it again after that one) |
| `back_bahtat_muffler` | the Baht'at Ronin: no hat, but a muffler, frozen as the wind left it |
| `back_stone_creel`, `wpn_sling` | Moor Slinger: a basket of stones, and a sling of two bowed cords with daylight between |
| `head_crowlad` | Crow Lad: a crow, in place of the hero's raven mask |
| `back_mist_cape`, `belt_mist_lantern` | Howarth |
| `back_dye_yoke`, `back_dye_hank` | Saltcote |
| `head_town_towel` (over the wearer's own hair) | Toffley |
| `head_town_sedge`, `back_fell_fleece` | Hawton |
