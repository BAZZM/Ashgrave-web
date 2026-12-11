"""Plain townsfolk (batch 5, part 4): npc_villager0..2, dressed from pieces civ / town / town_cast already build.
Exec'd after town_cast.py (uses its _cast_* box/strap helpers): run
`MOD_SETS=civ,face_hair,plate,town,town_cast,town_villagers`. Objects are prefixed `vil_`.
New here: torso_vil_satchel (a satchel on a strap) and one civ variant, head_civ_headscarf_blood_dark (a blood-red
headscarf with a dark fringe). Everything else is a shared piece.
"""


def vil_satchel():
    fn = "torso_vil_satchel"
    _civ_mats("leather", "leather_brown")
    strap = _civ_ribbon("vil_satchel_strap", _cast_strap_path(-0.120, 1.47, 0.15, 1.00), 0.030, 0.030,
                        "leather_brown")
    h_, d = _cast_trunk_pt(105, 0.975)
    bag = _cast_box("vil_satchel_bag", h_ + d * 0.078, d, (0.150, 0.056, 0.130), "leather_brown")
    flap = _cast_box("vil_satchel_flap", h_ + d * 0.108 + Vector((0, 0, 0.032)), d, (0.156, 0.010, 0.070), "leather")
    _civ_rigid(bag, "hips"); _civ_rigid(flap, "hips")
    return _cast_reg(fn, "torso", "armour", [strap, bag, flap], [], fitted=[strap])


def _vil_build():
    face = "head_face_base"
    O = {}
    # villager0: a working man, bareheaded, cropped dark hair, bone tunic with rolled linen sleeves
    O["npc_villager0"] = ([face, civ_hair("crop", "hair"), civ_tunic("cloth_bone"),
                           civ_sleeves("cloth_linen", rolled=True), civ_trousers("cloth_soot"), civ_boots("leather")],
                          {"broad": 0.4, "bulk": 0.2}, None)
    # villager1: brown felt cap, soot shirt and sleeves under a brown jerkin, wrapped shins
    O["npc_villager1"] = ([face, civ_hair("crop", "hair"), civ_cap("leather_brown"), civ_tunic("cloth_soot"),
                           civ_vest("leather_brown"), civ_sleeves("cloth_soot"), civ_trousers("cloth_soot"),
                           civ_boots("leather", wraps="cloth_ash")], {"heavy": 0.4, "lean": 0.2}, None)
    # villager2: a woman in a blood-red headscarf, linen blouse with rolled sleeves, soot skirt, brown apron, satchel
    O["npc_villager2"] = ([face, civ_headscarf("blood_dark", "hair"), civ_tunic("cloth_linen"),
                           civ_sleeves("cloth_linen", rolled=True), civ_trousers("cloth_soot"), civ_boots("leather"),
                           civ_gown("cloth_soot"), civ_apron("leather_brown", bib=False, hem=0.40), vil_satchel()],
                          {"narrow_waist": 0.4, "lean": 0.2}, None)
    for k, (pcs, build, scale) in O.items():
        OUTFITS[k] = {"pieces": pcs, "default_build": build}
        if scale:
            OUTFITS[k]["scale"] = scale
    log("villager outfits: " + ", ".join(O))


_vil_build()
