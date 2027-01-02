#!/usr/bin/env python3
"""A place's own dress for people and foes whose clothes are met in more than one place (docs/MODULAR_CAST.md, "Dressed for the place").

    python3 tools/tailor_places.py [--check]     after tailor_import, tailor_cast, nightfall and hollow; then `node tools/low_figures.mjs`

Writes outfits `kind@at_place` into models/mod_manifest.json and nothing else. mj_figure.gd picks one by where the figure stands when it is
dressed, on the desktop tier only. A place is a colour pair and one shape: Saltcote indigo and a dyer's yoke or hank, Toffley bath robes and
a towel, Howarth a mist cape and a lamp, Hawton a flat sedge hat and a fleece. Where a borrowed figure is another person by name
(game/land/folk.gd, byways.gd, wayside.gd) it has another face here too. Who stands where is read from those files; nothing checks it."""
import json
import sys

import tailor_import as ti
from tailor_import import (AUBURN, BELLS, BLACK, BROWN, CHESTNUT, COAT, COPPER, DARK, DEEP, FAIR, GREY, HAZEL, MOSS, OAK, PALE, PEACH, SANDY, SHORT,
                           SLATE, TAN, WHITE)
from tailor_modular import ROOT, publish

INKED = "hands_guardian2_wraps"  # a dyer's forearms (cloth_white is their colour)
MIST, LAMP, FLEECE, YOKE, HANK = "back_mist_cape", "belt_mist_lantern", "back_fell_fleece", "back_dye_yoke", "back_dye_hank"
STRAW, CREEL, ROPE, BEADS, SWORD = "back_rombald_mino", "belt_slinger_pouch", "belt_cragrat_rope", "belt_bellman_beads", "belt_bahtat_saya"
SMITH = ("legs_town_wraps",)

# kind@at_place: (set, headwear, what else is worn, colours, face as in tailor_import FOLK, build and scale; None: the kind's own)
PEOPLE = {
    # The plain villagers, a set a town. Only Ballusbag has any walking about today; `npc_villager2@at_edge` is Bartle.
    "npc_villager0@at_salt": ("farmer", "", (*SHORT, INKED, YOKE), "cloth_slate:35416C cloth_navy:222A49 cloth_bone:D9CDB0 cloth_white:2E3B6E", None, None),
    "npc_villager1@at_salt": ("shop", "hachimaki", (*BELLS, INKED, HANK), "cloth_navy:2C3557 cloth_slate:56658F cloth_bone:D9CDB0 cloth_white:2E3B6E", None, None),
    "npc_villager2@at_salt": ("weaver", "kerchief", (*BELLS, INKED, HANK), "cloth_slate:56658F cloth_navy:222A49 cloth_bone:D9CDB0 cloth_white:2E3B6E", None, None),
    "npc_villager0@at_spa": ("elder", "towel", BELLS, "cloth_bone:E9E0CC cloth_slate:5E8F8C cloth_navy:34506A", ("lad", "crop", "-", DEEP, BLACK, OAK), None),
    "npc_villager1@at_spa": ("haori", "towel", BELLS, "cloth_navy:5E8F8C cloth_slate:E9E0CC cloth_bone:B3342A", ("man", "crop", "-", PEACH, BLACK, OAK), None),
    "npc_villager2@at_spa": ("weaver", "towel", BELLS, "cloth_slate:E9E0CC cloth_navy:34506A cloth_bone:B3342A", ("bold", "bob", "-", TAN, AUBURN, HAZEL), None),
    "npc_villager0@at_edge": ("farmer", "zukin", (*SHORT, MIST, LAMP), "cloth_slate:5A5868 cloth_navy:34324A cloth_bone:B9BECb", None, None),
    "npc_villager1@at_edge": ("shop", "", (*BELLS, MIST, LAMP), "cloth_navy:4E4A62 cloth_slate:34324A cloth_bone:B9BECB", None, None),
    "npc_villager2@at_edge": ("weaver", "kerchief", (*BELLS, MIST, LAMP), "cloth_slate:5A5868 cloth_navy:34324A cloth_bone:B9BECB", ("gaffer", "wisps", "beard_full", TAN, GREY, SLATE), None),
    "npc_villager0@at_nab": ("farmer", "sedge", (*SHORT, FLEECE), "cloth_slate:6B7A4A cloth_navy:3A3A30 cloth_bone:CFC4A8", None, None),
    "npc_villager1@at_nab": ("shop", "sedge", (*BELLS, FLEECE), "cloth_navy:4E5E3A cloth_slate:3A3A30 cloth_bone:D9CDB0", None, None),
    "npc_villager2@at_nab": ("weaver", "sedge", (*BELLS, FLEECE), "cloth_slate:6B7A4A cloth_navy:5A3A2E cloth_bone:CFC4A8", None, None),
    # The regions' own people (folk.gd), the byways' and the waysides', who borrow a townsperson's figure.
    "npc_villager0@at_meadow": ("farmer", "kasa", (*SHORT, STRAW), "cloth_slate:A08A4E cloth_navy:5A6238 cloth_bone:B3342A", None, None),
    "npc_winnie@at_meadow": ("shop", "kerchief", BELLS, "cloth_navy:6F7F46 cloth_slate:4A5634 cloth_bone:E6D6A4", ("nan", "bun", "specs", PEACH, WHITE, OAK), None),
    "npc_shep@at_meadow": ("farmer", "kasa", SHORT, "cloth_slate:A98F55 cloth_navy:4A5634 cloth_bone:E6D6A4", None, None),
    "npc_nell@at_forest": ("smith", "kerchief", SMITH, "cloth_slate:4F6B45 cloth_navy:2E3A2B cloth_bone:A9683A", ("dame", "bun", "-", FAIR, CHESTNUT, MOSS), None),
    "npc_bob@at_forest": ("smith", "smithcloth", (*SMITH, STRAW), "cloth_slate:43654C cloth_navy:2A3428 cloth_bone:C9B98A", ("jolly", "crop", "beard_full", BROWN, DARK, MOSS),
                          dict(default_build=dict(bulk=1.0, broad=1.1, thick_arms=1.0), scale=1.16)),
    "npc_bywater@at_marsh": ("coat", "kasa", (*COAT, CREEL), "cloth_slate:4A6A60 cloth_navy:2C4645 cloth_bone:C9B98A", ("jolly", "wisps", "beard_tache", PALE, GREY, MOSS), None),
    "npc_fisher@at_marsh": ("weaver", "kasa", (*BELLS, CREEL), "cloth_slate:5F8074 cloth_navy:2C4645 cloth_bone:C9B98A", ("dame", "tail", "-", TAN, GREY, MOSS), dict(default_build=dict(heavy=.5), scale=.94)),
    "npc_silas@at_quarry": ("smith", "hachimaki", (*SMITH, "belt_oni_rope"), "cloth_slate:8A8478 cloth_navy:4A4A52 cloth_bone:D9A441 cloth_white:8A8478", ("grandad", "crop", "beard_tache", TAN, WHITE, SLATE), None),
    "npc_joss@at_quarry": ("smith", "smithcloth", SMITH, "cloth_slate:6E6660 cloth_navy:3A3A42 cloth_bone:B5533A", None, None),
    "npc_enoch@at_ruins": ("elder", "zukin", (*BELLS, BEADS), "cloth_bone:6A6676 cloth_slate:9A8450 cloth_navy:33303E", ("gaunt", "-", "beard_long", TAN, GREY, OAK), None),
    "npc_smith@at_ashlands": ("smith", "zukin", SMITH, "cloth_slate:4A3E40 cloth_navy:241E24 cloth_bone:C4562A", ("rogue", "crop", "beard_tache", PEACH, SANDY, SLATE), dict(default_build=dict(lean=.6, thick_arms=.5), scale=1.0)),
    "npc_prior@at_ashlands": ("elder", "zukin", BELLS, "cloth_bone:4A4246 cloth_slate:8E4A34 cloth_navy:241E24", ("gaffer", "-", "beard_long", BROWN, WHITE, OAK), None),
    "npc_villager1@at_moor": ("shop", "zukin", BELLS, "cloth_navy:5C4A66 cloth_slate:3A2F48 cloth_bone:D9CDB0", ("dame", "bun", "-", FAIR, AUBURN, MOSS), dict(default_build=dict(heavy=.3), scale=.94)),
    "npc_eddie@at_moor": ("coat", "zukin", COAT, "cloth_slate:5C4A66 cloth_navy:33283C cloth_bone:B89A5A", ("gaunt", "crop", "beard_tache", PEACH, GREY, SLATE), None),
    "npc_bran@at_cove": ("coat", "zukin", COAT, "cloth_slate:B9C6CC cloth_navy:4E6A78 cloth_bone:5F86A8", ("gaunt", "crop", "beard_tache", PEACH, GREY, SLATE), None),
    "npc_nipper@at_cove": ("farmer", "kasa", SHORT, "cloth_slate:C9D0CE cloth_navy:4E6A78 cloth_bone:5F86A8", None, None),
    "npc_dot@at_dale": ("weaver", "kerchief", BELLS, "cloth_slate:5E7A4A cloth_navy:3E5638 cloth_bone:E6D6A4", ("jolly", "bun", "-", PEACH, SANDY, HAZEL), dict(default_build=dict(heavy=.6, bulk=.3), scale=.94)),
    "npc_tick@at_dale": ("shop", "smithcloth", BELLS, "cloth_navy:CFC8B4 cloth_slate:5E7A4A cloth_bone:EFE7D2", ("gaffer", "crop", "beard_full", FAIR, WHITE, SLATE), None),
    "npc_nan@at_nab": ("shop", "sedge", (*BELLS, FLEECE), "cloth_navy:6B7A4A cloth_slate:5A3A2E cloth_bone:D9CDB0", ("dame", "bun", "-", BROWN, BLACK, OAK), None),
    "npc_shep@at_nab": ("farmer", "sedge", (*SHORT, FLEECE), "cloth_slate:5A6A42 cloth_navy:3A3A30 cloth_bone:B3342A", None, None),
    "npc_agnes@at_nab": ("elder", "zukin", (*BELLS, SWORD), "cloth_bone:3E4A34 cloth_slate:B3342A cloth_navy:262C22", ("nan", "-", "-", TAN, WHITE, OAK), None),  # jam first
    "npc_nell@at_nab": ("elder", "zukin", (*BELLS, SWORD), "cloth_bone:D9CDB0 cloth_slate:3E4A34 cloth_navy:6B7A4A", ("grandad", "-", "beard_long", FAIR, WHITE, SLATE), None),  # cream first
    "npc_wesley@at_edge": ("farmer", "kasa", (*SHORT, MIST, CREEL), "cloth_slate:8E3A34 cloth_navy:34324A cloth_bone:B9BECB", ("man", "crop", "beard_tache", PEACH, DARK, HAZEL), None),
    "npc_prior@at_brim": ("elder", "zukin", (*BELLS, ROPE), "cloth_bone:7A6A5C cloth_slate:A07C40 cloth_navy:2F3142", ("jolly", "-", "-", DEEP, BLACK, OAK), None),
    "npc_titus@at_brim": ("shop", "hachimaki", (*BELLS, ROPE), "cloth_navy:5A4F4A cloth_slate:43475E cloth_bone:D8CDB4", ("grandad", "crop", "beard_full", BROWN, GREY, OAK), None),
    "npc_titus@at_strid": ("elder", "zukin", (*BELLS, BEADS), "cloth_bone:CFC6B0 cloth_slate:2C3557 cloth_navy:43654C", None, None),
    "npc_sensei@at_strid": ("farmer", "zukin", SHORT, "cloth_slate:43654C cloth_navy:2A3A2E cloth_bone:CFC6B0 robe_charcoal:2A3A2E", None, None),
}
# The last guard of Kingsrubble: the old king's armour, as Keeper Oswin's, with the banner nobody has told him to take down.
GUARD = ("npc_ranger@at_ruins", "npc_oswin", ("back_pyre_banner",), "iron_dark:5A4A58 iron_grey:A9A39A cloth_bone:C9A24A", ("bold", "crop", "beard_full", PALE, GREY, SLATE))

# Foes who go about in another region's company: (what comes off, by how it begins; what goes on; colours over their own).
FOES = {
    "bandit@at_meadow": (("head_",), ("head_poacher_kasa",), "cloth_navy:2C3557 cloth_slate:8C7A4A cloth_bone:CFC4A8"),  # the After-You Brothers
    "seer@at_ashlands": (("back_",), ("back_pyre_banner",), "cloth_slate:7E3A2C cloth_navy:2E2229 robe_charcoal:33242B cloth_bone:E2BF86"),  # the toll inspectors'
    "bonesetter@at_brim": ((), (ROPE,), "cloth_bone:B9A68C cloth_slate:43475E cloth_navy:2F3142"),
    "slinger@at_nab": (("back_slinger_cape",), (FLEECE,), "cloth_slate:6B7A4A cloth_navy:3A4632 robe_charcoal:2E3426"),
    "chanter@at_cove": ((), (), "cloth_bone:DCE4EA cloth_slate:5F86A8 cloth_navy:35405A"),
    "hexer@at_edge": ((), (MIST,), "cloth_slate:6A6672 cloth_navy:34324A robe_charcoal:34324A"),
}

# The Regent's place once an heir has taken the throne (mj_figure.gd `_place_of`): the last heir's own hood, scarf, boots and torn cloak,
# the Regent's plates, and the crown (tools/parts/make/who/usurper.py).
USURPER = ("head_heir_hood", "head_usurper_crown", "neck_heir_oxblood", "torso_regent_do", "shoulder_l_regent_sode", "shoulder_r_regent_sode",
           "arms_heir_wraps", "hands_heir_gloves", "skirt_regent_kusazuri", "legs_heir_trousers", "legs_regent_suneate", "feet_heir_boots",
           "cloak_heir_ragged")


def face(outfit, kind, who):
    """Another person's face on an outfit that is already whole."""
    ti.FOLK[kind] = who
    own, dyes = ti.folk(kind, next((p[10:] for p in outfit["pieces"] if p.startswith("head_town_")), ""))
    outfit["pieces"] = own+[p for p in outfit["pieces"] if "_folk_" not in p]
    outfit["dyes"].update(dyes)


def places(outfits):
    """kind@at_place -> outfit, from the outfits of the manifest."""
    out = {}
    copy = lambda kind: json.loads(json.dumps(outfits[kind]))
    for key, (set_, head, more, dyes, who, build) in PEOPLE.items():
        kind = key.split("@")[0]
        o = copy(kind)
        o.update(json.loads(json.dumps(build or {})))
        ti.TOWN[key], ti.FOLK[key] = (set_, head, more, dyes), who or ti.FOLK[kind]
        ti.town(key, o)
        out[key] = o
    key, kind, more, dyes, who = GUARD
    o = copy(kind)
    o["pieces"] += more
    o["dyes"].update(ti.dyed(dyes))
    face(o, key, who)
    out[key] = o
    for key, (off, on, dyes) in FOES.items():
        o = copy(key.split("@")[0])
        o["pieces"] = [p for p in o["pieces"] if not (off and p.startswith(off))]+list(on)
        o["dyes"].update(ti.dyed(dyes))
        out[key] = o
    o = copy("guardian5")
    o["pieces"] = list(USURPER)
    o["dyes"].update(ti.dyed("cloth_slate:262A36 cloth_oxblood:7E2F2A"))
    out["guardian5@at_throne"] = o
    return out


def main(check):
    path = ROOT/"mod_manifest.json"
    manifest = json.loads(path.read_bytes())
    known = {p["file"][:-4] for p in manifest["pieces"]}
    outfits = {k: o for k, o in manifest["outfits"].items() if "@at_" not in k}
    new = places(outfits)
    for key, o in new.items():
        for p in o["pieces"]:
            assert p in known and (ROOT/f"mod_{p}.glb").exists(), f"{key}: no piece {p}"
        assert len(o["pieces"]) == len(set(o["pieces"])), key
        assert all(len(h) == 6 and int(h, 16) >= 0 for h in o["dyes"].values()), key
    manifest["outfits"] = {**outfits, **new}
    publish(path, (json.dumps(manifest, ensure_ascii=False, separators=(",", ":"))+"\n").encode(), check)
    print(f"{len(new)} outfits of places {'verified' if check else 'written'}")


if __name__ == "__main__":
    main("--check" in sys.argv)
