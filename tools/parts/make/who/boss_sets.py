"""The rest of the bosses' sets (batch 12): forearms, shins, hip plates or skirts, wide sleeves, and the two shared pairs of feet."""


def _oni_boss_sets():
    V = _sV
    want = os.environ.get("SG_SETS", "feet,furnace,kitsune,regent,emperor,widow,abbess,precentor,gaz,jamsheed").split(",")
    TAS = [("fc", -21, 21, "lr", False), ("fl", 26, 70, "l", False), ("fr", -70, -26, "r", False), ("sl", 75, 118, "l", False),
           ("sr", -118, -75, "r", False), ("bl", 123, 177, "l", True), ("br", -177, -123, "r", True)]

    if "feet" in want:
        sg_paint({"cloth_navy": "343A4C", "leather": "8C7A58", "blood_dark": "5A3B34", "shadow": "121317"})
        sg_plain("feet_tabi_waraji", sg_feet("ft_", "tabi", "cloth_navy", "leather", "blood_dark"))
        sg_paint({"robe_charcoal": "33343C", "iron_dark": "5B5D66", "iron_grey": "8B7F6B", "leather": "3F3732", "shadow": "121317"})
        sg_plain("feet_sabaton_heavy", sg_feet("fs_", "sabaton", "robe_charcoal", "leather", "leather", "iron_dark", "iron_grey"))

    if "feet" in want:  # a plain pair for under any armour, to be dyed like its undershirt
        sg_paint({"robe_charcoal": "33343C", "shadow": "121317"})
        sg_plain("sleeves_armour_short", sg_short_sleeves("vund_", "robe_charcoal", "robe_charcoal", "shadow", .360))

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
        sg_plain("skirt_kitsune_hakama", sg_hakama("skit_", "cloth_navy", full=.090, folds=6) + sg_seat("skit_", "cloth_navy"))


    sin, cos, pi, R = _sm.sin, _sm.cos, _sm.pi, _sR
    if "regent" in want:  # Regent: long narrow rows, bone trim, gold only on his sun and knots
        sg_paint({"iron_dark": "4B4458", "iron_grey": "857B6C", "bone_ivory": "D6CBB0", "ember": "E3AE45", "robe_charcoal": "322E3E", "leather": "8A7448", "shadow": "121317"})
        sg_plain("arms_regent_kote", sg_arms("areg_", "bone_ivory", "iron_grey", "robe_charcoal", 3, (-40, 0, 40), .056))
        sg_plain("legs_regent_suneate", sg_legs("lreg_", "bone_ivory", "iron_grey", "robe_charcoal", 3, (-40, 0, 40), .070))
        sg_plain("skirt_regent_kusazuri", sg_tassets("sreg_", TAS, 1.010, .470, 6, "iron_dark", "iron_grey", off=.056, bloom=.20))

    if "emperor" in want:  # King: shell rows, a rope collar, a shell boss
        sg_paint({"iron_black": "3B4550", "iron_grey": "7F8878", "verdigris": "4F8578", "bone_ivory": "C3BCA6", "robe_charcoal": "2C343E", "leather": "5C6358", "shadow": "121317", "ember": "3FE0B0"})
        o = sg_do("demp_", "iron_black", "verdigris", "robe_charcoal", lames=4, swell=.034)
        hy = SG_HC.y
        ring_ = [V((sin(a) * .146, hy + .014 - cos(a) * .138 - .022 * max(cos(a), 0), 1.506 - .050 * max(cos(a), 0) ** 1.5)) for a in [2 * pi * i / 24 for i in range(25)]]
        o.append(_civ_skinw(sg_rope("demp_rope", ring_, .036, "iron_grey", "leather", 7, closed=True)))
        c0 = sg_trunk(0, 1.330, .058)[0]  # a scallop shell: nine fat ribs fanning from one point
        for k in range(7):
            a = R(-66 + 22 * k)
            e = c0 + V((sin(a) * .078, 0, -.040 + cos(a) * .088))
            o.append(sg_sweep(f"demp_shell{k}", [c0 + V((0, -.006, -.046)), (c0 + V((0, -.012, -.040))).lerp(e, .6) + V((0, -.014, 0)), e + V((0, -.004 + 2.2 * e.x ** 2, 0))], [.010, .015, .016], "bone_ivory", 6, up=V((0, -1, 0)), flat=.8))
        o.append(sg_ball("demp_pearl", c0 + V((0, -.020, -.046)), .021, "ember", 10, 6))
        sg_plain("torso_emperor_do", o)
        sg_plain("arms_emperor_kote", sg_arms("aemp_", "iron_black", "verdigris", "robe_charcoal", 4, (-46, 46), .062))
        sg_plain("legs_emperor_suneate", sg_legs("lemp_", "iron_black", "verdigris", "robe_charcoal", 3, (-34, 34), .078))
        sg_plain("skirt_emperor_kusazuri", sg_tassets("semp_", TAS, 1.005, .520, 5, "iron_black", "verdigris", off=.060, bloom=.24))

    if "widow" in want:  # Widow: a long narrow bell of a robe, hanging sleeves, a great stiff bow behind
        sg_paint({"cloth_navy": "34324A", "blood_dark": "A82A42", "iron_grey": "8C8172", "cloth_soot": "252432", "shadow": "121317", "cloth_bone": "D9CDB6"})
        o = sg_kimono("dwid_", "cloth_navy", "cloth_bone", "cloth_soot") + sg_sash("dwid_", "cloth_soot", 1.060, .082, .034, "blood_dark")
        kb = sg_trunk(pi, 1.070, .070)[0]
        for sg in (1, -1):
            o.append(sg_sweep(f"dwid_bow{sg}", sg_curve([kb, kb + V((sg * .070, .050, .080)), kb + V((sg * .170, .050, .070)), kb + V((sg * .185, .035, -.030)), kb + V((sg * .080, .028, -.050)), kb], 9),
                              [.022, .034, .042, .046, .046, .042, .036, .028, .020], "blood_dark", 6, up=V((0, 1, 0)), flat=.45))
        o.append(sg_ball("dwid_bowknot", kb + V((0, .024, 0)), .044, "cloth_soot", 10, 6, (.9, .8, 1.2)))
        sg_plain("torso_widow_kimono", o)
        sg_plain("sleeves_widow_sode", sg_sleeves("vwid_", "cloth_navy", "blood_dark", "cloth_soot", .185, back=.080))
        sg_plain("skirt_widow_robe", sg_robe("swid_", "cloth_navy", "cloth_soot", "blood_dark", 1.020, .120, .070, 9, .070, gap=11, lean=.05))

    for who, C, ac in (("abbess", {"cloth_slate": "3E5660", "robe_charcoal": "2F3F49", "iron_grey": "8FA39B", "cloth_bone": "D8D2C2"}, {"ember": "3FE0B0"}),
                       ("precentor", {"cloth_slate": "564750", "robe_charcoal": "3E343C", "iron_grey": "93815F", "cloth_bone": "D8D2C2"}, {"ember": "C2304A"})):
        if who not in want:
            continue
        T = who[0] + "ch_"
        sg_paint({**C, **ac, "shadow": "121317"})
        sg_plain(f"torso_{who}_robe", sg_kimono("d" + T, "cloth_slate", "cloth_bone", "robe_charcoal") + sg_sash("d" + T, "robe_charcoal", 1.035, .050, .034, "iron_grey") + sg_beads("d" + T, "ember", "iron_grey"))
        sg_plain(f"sleeves_{who}_sode", sg_sleeves("v" + T, "cloth_slate", "iron_grey", "robe_charcoal", .165, back=.065))
        sg_plain(f"skirt_{who}_robe", sg_robe("s" + T, "cloth_slate", "iron_grey", "robe_charcoal", 1.010, .090, .120 if who == "abbess" else .090, 9, .080))
        o = []
        if who == "abbess":  # a great open ring standing behind her shoulders, with bells
            c = V((0, .285, 1.500))
            o.append(sg_sweep("back_ring", [c + V((sin(R(a)) * .330, 0, -cos(R(a)) * .330)) for a in range(24, 337, 12)], [.008] + [.019] * 25 + [.008], "iron_grey", 7, up=V((0, 1, 0)), flat=.8))
            for a in (60, 100, 140, 180, 220, 260, 300):
                p = c + V((sin(R(a)) * .330, 0, -cos(R(a)) * .330))
                d = (p - c).normalized()
                o.append(sg_sweep(f"back_pin{a}", [p, p + d * .050], [.012, .010], "iron_grey", 6, up=V((0, 1, 0))))
                o.append(sg_ball(f"back_bell{a}", p + d * .062, .030, lambda t, q: "ember" if .50 < t < .66 else "iron_grey", 10, 7))
            for sg in (1, -1):  # two struts from the sash's back up to the ring
                o.append(sg_sweep(f"back_strut{sg}", sg_curve([V((sg * .050, .150, 1.130)), V((sg * .070, .230, 1.200)), c + V((sg * .150, 0, -.294))], 5), [.013] * 5, "robe_charcoal", 6))
            o.append(sg_ball("back_boss", V((0, .165, 1.140)), .060, "robe_charcoal", 10, 6, (1.3, .7, 1)))
            sg_plain("back_abbess_ring", o)
        else:  # a temple bell carried on a short yoke over his back
            c = V((0, .320, 1.420))
            prof = [(.150, .004), (.150, .060), (.128, .100), (.060, .122), (-.060, .136), (-.120, .148), (-.140, .162), (-.170, .164), (-.172, .140), (-.060, .118), (.060, .100), (.080, .004)]
            rows = [[c + V((sin(2 * pi * j / 18) * r, cos(2 * pi * j / 18) * r, z)) for j in range(18)] for z, r in prof]
            g = sg_grid("back_bell", rows, lambda r, _: "shadow" if r >= 8 else "robe_charcoal" if r in (3, 5) else "iron_grey", closed=True, hint=lambda p: p - c)
            b_ = _sbm.new(); b_.from_mesh(g.data); _sbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=1e-5); _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
            f = max(b_.faces, key=lambda f: f.calc_center_median().z)
            if f.normal.z < 0:
                _sbm.ops.reverse_faces(b_, faces=b_.faces[:])
            b_.to_mesh(g.data); b_.free()
            o += [g, sg_studs("back_nails", [(c + V((sin(a) * .131, cos(a) * .131, z)), V((sin(a), cos(a), 0))) for z in (.030, -.010) for a in [2 * pi * k / 9 for k in range(9)]], .012, .014, "ember")]
            o.append(sg_sweep("back_hook", [c + V((0, -.030, .145)), c + V((0, -.020, .190)), c + V((0, .020, .190)), c + V((0, .030, .145))], .014, "iron_grey", 6, up=V((1, 0, 0))))
            o.append(sg_sweep("back_yoke", sg_curve([V((-.300, .230, 1.560)), V((-.15, .290, 1.600)), c + V((0, 0, .186)), V((.15, .290, 1.600)), V((.300, .230, 1.560))], 9), [.016, .021, .023, .024, .024, .024, .023, .021, .016], "robe_charcoal", 8))
            for sg in (1, -1):
                o.append(sg_sweep(f"back_strap{sg}", sg_curve([V((sg * .130, .285, 1.592)), V((sg * .120, .200, 1.540)), V((sg * .105, .150, 1.440))], 5), .014, "robe_charcoal", 6))
            sg_plain("back_precentor_bell", o)

    if "gaz" in want:  # Big Gaz: bare arms and chest, a belly band, one strap, a hide apron, a rope as thick as a wrist
        sg_paint({"skin": "9A6A52", "leather": "4A3A34", "iron_dark": "5C5A5E", "bone_ivory": "CDBD9C", "iron_grey": "8F7A52", "shadow": "121317", "cloth_navy": "2C2B33"})
        b = sg_plates("dgaz_band", lambda s, u: sg_trunk(2 * pi * u, 1.235 - .215 * s, .030 + .020 * sin(pi * s)), 3, 18, "leather", "iron_grey", lift=.010, closed=True, edge=.20, back=False)
        o = [_civ_skinw(sg_out(b, .020))]
        dn = [sg_trunk(R(a), z, .032)[0] for a, z in ((-34, 1.200), (-18, 1.270), (2, 1.340), (24, 1.400))]
        up_ = [sg_trunk(R(a), z, .032)[0] for a, z in ((150, 1.400), (178, 1.330), (204, 1.260), (222, 1.200))]
        top = [V((.120, SG_HC.y - .030, 1.500)), V((.130, SG_HC.y + .055, 1.512))]
        o.append(_civ_skinw(sg_sweep("dgaz_strap", sg_curve(dn + top + up_, 17), .034, "leather", 6, up=lambda p: p - V((.02, .03, 1.30)), flat=.36)))
        o.append(sg_studs("dgaz_nails", [(p + d * .012, d) for p, d in (sg_trunk(R(a), z, .032) for a, z in ((-26, 1.235), (-8, 1.305), (13, 1.372)))], .014, .012, "bone_ivory"))
        path = [sg_trunk(2 * pi * i / 28, 1.005, .054)[0] + V((0, 0, -.018 * (.5 + .5 * cos(2 * pi * i / 28)))) for i in range(29)]
        o.append(_civ_skinw(sg_rope("dgaz_rope", path, .036, "bone_ivory", "iron_grey", 6, closed=True)))
        sg_plain("torso_gaz_band", o)
        sg_plain("arms_gaz_wraps", sg_arms("agz_", "iron_dark", "bone_ivory", "cloth_navy", 4, (0,), .058, cap=False))
        sg_plain("legs_gaz_wraps", sg_legs("lgz_", "iron_dark", "bone_ivory", "cloth_navy", 4, (), .072))
        sg_plain("skirt_gaz_hide", sg_tassets("sgz_", [("fc", -30, 30, "lr", False), ("sl", 38, 108, "l", False), ("sr", -108, -38, "r", False), ("bl", 114, 178, "l", True), ("br", -178, -114, "r", True)],
                                              1.000, .400, 2, "leather", "iron_grey", off=.054, bloom=.20, cols=5))

    if "jamsheed" in want:  # Jamsheed: a worn wanderer, grey cloth and dark trousers, a bedroll slung behind
        sg_paint({"iron_dark": "55525E", "iron_grey": "8B8890", "cloth_navy": "33303C", "blood_dark": "B02E2A", "leather": "7D6A50", "shadow": "121317", "cloth_bone": "A8A292"})
        sg_plain("torso_jamsheed_kimono", sg_kimono("djam_", "iron_grey", "cloth_navy", "iron_dark") + sg_sash("djam_", "cloth_navy", 1.030, .046, .036, "blood_dark"))
        sg_plain("sleeves_jamsheed_sode", sg_sleeves("vjam_", "iron_grey", "iron_dark", "cloth_navy", .125, end=.640, back=.040))
        sg_plain("arms_jamsheed_cuffs", sg_arms("ajam_", "leather", "iron_dark", "cloth_navy", 3, (), .050, cap=False))
        sg_plain("legs_jamsheed_wraps", sg_legs("ljam_", "leather", "iron_dark", "cloth_navy", 3, (), 0))
        sg_plain("skirt_jamsheed_hakama", sg_hakama("sjam_", "iron_dark", full=.090, folds=6) + sg_seat("sjam_", "iron_dark"))
        a, b = V((-.230, .235, 1.130)), V((.250, .215, 1.420))
        d = (b - a).normalized()
        o = [sg_sweep("jroll", [a, a + d * .012, a.lerp(b, .33), a.lerp(b, .66), b - d * .012, b], [.058, .074, .078, .078, .074, .058], "leather", 10)]
        o += [sg_sweep(f"jtie{t}", [a.lerp(b, t) - d * .016, a.lerp(b, t) - d * .012, a.lerp(b, t) + d * .012, a.lerp(b, t) + d * .016], [.070, .087, .087, .070], "blood_dark", 10) for t in (.26, .74)]
        o.append(sg_sweep("jstrap", sg_curve([a.lerp(b, .26) + V((0, -.070, .010)), sg_trunk(R(-128), 1.150, .034)[0], sg_trunk(R(-88), 1.200, .040)[0], sg_trunk(R(-34), 1.270, .044)[0], sg_trunk(R(4), 1.350, .046)[0], V((.098, SG_HC.y - .052, 1.480)), V((.128, SG_HC.y + .040, 1.515)), a.lerp(b, .74) + V((-.01, -.066, .040))], 17), .016, "cloth_navy", 6, up=lambda p: p - V((0, .03, 1.30)), flat=.5))
        sg_plain("back_jamsheed_roll", o)

_oni_boss_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
