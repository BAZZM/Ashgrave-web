"""The named town cast (batch 5, part 2), dressed from the civilian kit (civ.py) plus face_hair and plate pieces.
Exec'd inside make_modular.py's globals after civ.py and face_hair.py: run `MOD_SETS=civ,face_hair,plate,town`.
Outfit names are the game's rig kinds. Only one piece is town-only: head_town_face_embereye (Keeper Oswin's face
with one ember eye). Everything else comes from civ_* calls, which share one .glb between NPCs per colour.
"""


def _town_build():
    # ---------------------------------------------------------------- Oswin's face: one ember eye (figure's left)
    src = bpy.data.objects["face_hair_face"]
    eo = src.copy(); eo.data = src.data.copy(); eo.name = "town_face_embereye"; eo.data.name = eo.name
    bpy.context.scene.collection.objects.link(eo)
    civ_mat("ember")
    eo.data.materials.append(MAT["ember"])
    ie = list(eo.data.materials).index(MAT["ember"])
    eyes = [k for k, m_ in enumerate(eo.data.materials) if m_ is not None and m_.name == "eyes"]
    for p_ in eo.data.polygons:
        if p_.material_index in eyes and p_.center.x > 0:
            p_.material_index = ie
    # an ember glow just behind the sallet's visor slit (part of this face piece: no extra file)
    from mathutils.bvhtree import BVHTree as _TBVH
    dg = bpy.context.evaluated_depsgraph_get()
    sal = [_TBVH.FromObject(bpy.data.objects[n_], dg) for n_ in PLATE["head_plate_sallet"]]

    def sal_y(x, z):
        ys = [h[0].y for h in (b_.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0))) for b_ in sal) if h[0] is not None]
        return min(ys) if ys else None

    zs = [1.66 + 0.002 * k for k in range(60)]
    yc0 = [sal_y(0.0, z) for z in zs]
    # the slit: where the visor's front (y ~ -0.128) steps back to the skull's inner surface, up to the brow's lip
    k0 = next((k for k in range(1, len(zs)) if yc0[k] is not None and yc0[k - 1] is not None
               and yc0[k] - yc0[k - 1] > 0.008), None)
    k1 = next((k for k in range(k0 + 1, len(zs)) if yc0[k] is not None and yc0[k - 1] is not None
               and yc0[k - 1] - yc0[k] > 0.006), None) if k0 else None
    glow = []
    if k0 and k1:
        za, zb_ = zs[k0] + 0.002, zs[k1 - 1] - 0.002
        zm = (za + zb_) / 2
        rows = []
        for z in (za, zb_):
            row = []
            for x in np.linspace(-0.055, 0.055, 7):
                yy = sal_y(float(x), zm)
                row.append(Vector((float(x), (yy if yy is not None else yc0[k0]) - 0.004, z)))
            rows.append(row)
        g = grid_obj("town_visor_glow", rows, lambda r, c: "ember")
        g.vertex_groups["head"].add(list(range(len(g.data.vertices))), 1.0, "REPLACE")
        glow = [g.name]
        log(f"town: visor slit z {za:.3f}..{zb_:.3f}, glow y {rows[0][3].y:.3f}")
    PIECES.append(("head_town_face_embereye", "face", "underclothes", [eo.name, "face_hair_features"] + glow,
                   ["face_upper", "face_lower"], {}))
    globals().setdefault("FITTED_EXTRA", {})["head_town_face_embereye"] = [eo.name]

    face = "head_face_base"
    O = {}
    # Elder Maren: stern old man; charcoal robe to the ankles, open hood, blood-red shawl, long white beard
    O["npc_elder"] = ([civ_face_beard("hair_white", 0.075), civ_hood("robe_charcoal"), civ_shawl("blood_dark"),
                       civ_tunic("robe_charcoal"), civ_sleeves("robe_charcoal"), civ_trousers("cloth_soot"),
                       civ_boots("leather"), civ_gown("robe_charcoal")], {"lean": 0.6}, None)
    # Sister Wren, herb-sister: bone robe and hood, a brown apron over it
    O["npc_alchemist"] = ([face, civ_hood("cloth_bone"), civ_tunic("cloth_bone"), civ_sleeves("cloth_bone"),
                           civ_trousers("cloth_soot"), civ_boots("leather"), civ_gown("cloth_bone"),
                           civ_apron("leather_brown", bib=False, hem=0.40)],
                          {"lean": 0.4, "narrow_waist": 0.3}, None)
    # Brannoc the Smith: balding, dark beard, bare arms, grey shirt, heavy black leather apron with a bib
    O["npc_smith"] = ([civ_face_beard("hair", 0.04), civ_hair("balding", "hair"), civ_tunic("cloth_ash", caps=True),
                       civ_trousers("cloth_soot"), civ_boots("leather"), civ_apron("leather", bib=True, hem=0.40)],
                      {"thick_arms": 1.2, "broad": 0.9, "bulk": 0.8}, None)
    # the storekeeper: plump, red felt cap over cropped hair, linen shirt with rolled sleeves, brown vest
    O["npc_store"] = ([face, civ_hair("crop", "hair"), civ_cap("blood_dark"), civ_tunic("cloth_linen"),
                       civ_vest("leather_brown"), civ_sleeves("cloth_linen", rolled=True), civ_trousers("cloth_soot"),
                       civ_boots("leather")], {"bulk": 0.6, "heavy": 0.6}, None)
    # Old Tam, fisher: wide hat, long grey hair, grey beard, slate shirt rolled up, soot trousers, ash-wrapped shins
    O["npc_fisher"] = ([civ_face_beard("hair_grey", 0.0), civ_hair("long", "hair_grey"), civ_hat("leather_brown"),
                        civ_tunic("cloth_slate"), civ_sleeves("cloth_slate", rolled=True), civ_trousers("cloth_soot"),
                        civ_boots("leather", wraps="cloth_ash")], {"lean": 0.5}, None)
    # Warden Isolde, ranger: slate hood and long cloak with a mantle, soot tunic and trousers, brown jerkin
    O["npc_ranger"] = ([face, civ_hood("cloak_slate"), civ_cape("cloak_slate", hem=0.30, torn=False, mantle=True),
                        civ_tunic("cloth_soot"), civ_vest("leather_brown"), civ_sleeves("cloth_soot"),
                        civ_trousers("cloth_soot"), civ_boots("leather")], {"lean": 0.6, "narrow_waist": 0.2},
                       None)
    # Nan Harrow: an old woman, headscarf over white hair, ash shawl, long soot skirt
    O["npc_nan"] = ([face, civ_headscarf("cloth_ash", "hair_white"), civ_shawl("cloth_ash"), civ_tunic("cloth_soot"),
                     civ_sleeves("cloth_soot"), civ_trousers("cloth_soot"), civ_boots("leather"),
                     civ_gown("cloth_soot")], {"heavy": 0.5, "bulk": 0.3}, 0.9)
    # Keeper Oswin: the plate set, an ember eye under the sallet, a black rag cape
    O["npc_oswin"] = (["head_town_face_embereye", "head_plate_sallet", "torso_plate_cuirass", "arms_plate_vambraces",
                       "legs_plate_greaves", "feet_plate_sabatons", "shoulder_l_plate_pauldron",
                       "shoulder_r_plate_pauldron", civ_tunic("cloth_soot"), civ_sleeves("cloth_soot"),
                       civ_trousers("cloth_soot"), "hands_heir_gloves",
                       civ_cape("cloth_navy", hem=0.55, torn=True)], {"bulk": 0.4, "broad": 0.5}, None)
    # the task-giver: black hood and rag cape, ash tunic, soot sleeves and trousers
    O["npc_task"] = ([face, civ_hood("cloth_navy"), civ_cape("cloth_navy", hem=0.55, torn=True),
                      civ_tunic("cloth_ash"), civ_sleeves("cloth_soot"), civ_trousers("cloth_soot"),
                      civ_boots("leather")], {"lean": 0.3}, None)
    for k, (pcs, build, scale) in O.items():
        OUTFITS[k] = {"pieces": pcs, "default_build": build}
        if scale:
            OUTFITS[k]["scale"] = scale
    log("town outfits: " + ", ".join(O))
    if os.environ.get("CIV_KIT_TEST"):  # builder's check of kit parts no town NPC uses (never set for the game build)
        OUTFITS["civ_test_a"] = {"pieces": [civ_face_beard("hair", 0.0), civ_hair("bun", "hair_grey"),
                                            civ_tunic("cloth_linen", neck="skin_face"), civ_gown("cloth_ash", hem=0.55),
                                            civ_cape("blood_dark", torn=True, mantle=True)], "default_build": {}}
        OUTFITS["civ_test_b"] = {"pieces": [face, civ_hair("crop", "hair_white"), civ_hat("cloth_ash"),
                                            civ_hair("long", "hair")][:3], "default_build": {}}
        OUTFITS["civ_test_c"] = {"pieces": [face, civ_hair("long", "hair")], "default_build": {}}


_town_build()
