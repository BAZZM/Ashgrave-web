"""The rest of the bosses' sets (batch 12): forearms, shins, hip plates or skirts, wide sleeves, and the two shared pairs of feet."""


def _oni_boss_sets():
    V = _sV
    want = os.environ.get("SG_SETS", "feet,furnace,kitsune").split(",")
    TAS = [("fc", -21, 21, "lr", False), ("fl", 26, 70, "l", False), ("fr", -70, -26, "r", False), ("sl", 75, 118, "l", False),
           ("sr", -118, -75, "r", False), ("bl", 123, 177, "l", True), ("br", -177, -123, "r", True)]

    if "feet" in want:
        sg_paint({"cloth_navy": "343A4C", "leather": "8C7A58", "blood_dark": "5A3B34", "shadow": "121317"})
        sg_plain("feet_tabi_waraji", sg_feet("ft_", "tabi", "cloth_navy", "leather", "blood_dark"))
        sg_paint({"robe_charcoal": "33343C", "iron_dark": "5B5D66", "iron_grey": "8B7F6B", "leather": "3F3732", "shadow": "121317"})
        sg_plain("feet_sabaton_heavy", sg_feet("fs_", "sabaton", "robe_charcoal", "leather", "leather", "iron_dark", "iron_grey"))

    if "furnace" in want:  # Cinder Warden: heavy, square to the ground; a glow behind the knees' and hands' plates only as studs
        C = {"iron_black": "3E424B", "iron_dark": "6A6460", "ember": "FFB347", "robe_charcoal": "33343C", "iron_grey": "8B7B66", "shadow": "121317"}
        sg_paint(C)
        sg_plain("arms_furnace_kote", sg_arms("afur_", "iron_black", "iron_dark", "robe_charcoal", 4, (-52, 0, 52), .064))
        sg_plain("legs_furnace_suneate", sg_legs("lfur_", "iron_black", "iron_dark", "robe_charcoal", 4, (-30, 30), .080))
        sg_plain("skirt_furnace_kusazuri", sg_tassets("sfur_", TAS, 1.000, .300, 3, "iron_black", "iron_dark", off=.062, bloom=.30))

    if "kitsune" in want:  # Duelist: light, wide sleeves and loose trousers, close shin guards
        sg_paint({"cloth_slate": "566079", "iron_grey": "8D8778", "cloth_navy": "2E3446", "blood_dark": "C23A2C", "cloth_bone": "CFC6B2", "shadow": "121317"})
        sg_plain("sleeves_kitsune_sode", sg_sleeves("vkit_", "cloth_slate", "cloth_bone", "cloth_navy", .150))
        sg_plain("arms_kitsune_kote", sg_arms("akit_", "cloth_slate", "iron_grey", "cloth_navy", 2, (0,), .052, cap=False))
        sg_plain("legs_kitsune_suneate", sg_legs("lkit_", "cloth_slate", "iron_grey", "cloth_navy", 2, (0,), 0))
        sg_plain("skirt_kitsune_hakama", sg_hakama("skit_", "cloth_navy", full=.085, folds=6) + sg_seat("skit_", "cloth_navy"))


_oni_boss_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
