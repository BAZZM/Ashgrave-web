"""Bodies for the common foes (batch 12), and heads for the four that had none. Leaner than the bosses: they come in groups.
Each has one thing on its outline that no other has: a hat, a shell, a straw cape, a moon, a banner."""


def _oni_foe_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "thrall,bandit,poacher,hexer,brute,wight,keeper,seer,pyre,raider").split(",")
    arc = lambda u, k=1.0: sin(pi * u) ** k
    TAS = [("fc", -24, 24, "lr", False), ("sl", 30, 104, "l", False), ("sr", -104, -30, "r", False), ("bl", 110, 177, "l", True), ("br", -177, -110, "r", True)]
    SK = {"shadow": "121317"}

    def rope(T, mat, dark, z=1.010, r=.026, off=.040):
        path = [sg_trunk(2 * pi * i / 24, z, off)[0] for i in range(25)]
        o = [_civ_skinw(sg_rope(T + "rope", path, r, mat, dark, 6, strands=2, closed=True))]
        k = path[0] + V((0, -.020, 0))
        o.append(sg_ball(T + "knot", k, r * 1.35, mat, 8, 5))
        for sg in (1, -1):
            o.append(sg_sweep(T + f"end{sg}", [k, k + V((sg * .024, -.014, -.060)), k + V((sg * .034, -.010, -.130))], [r * .55, r * .7, r * .85], mat, 6))
        return o

    def eyes(h, B, a0, a1, z, tilt=.012, white="ember"):
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * a0, sg * a1, lambda u: z + tilt * u - .006 * arc(u), lambda u: z + .006 + tilt * u + .014 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * (a0 + 5), sg * (a1 - 5), lambda u: z + .004 + tilt * u - .003 * arc(u), lambda u: z + .004 + tilt * u + .010 * arc(u, .8), white, .009, 4))

    def hat(h, main, rim, z, wide, high, tilt=(0, 0), bands=()):
        """A straw hat: a wide soft cone with a rolled rim, leaning by tilt degrees (forward, sideways)."""
        prof = [(z, .100), (z - .012, wide - .010), (z - .002, wide), (z + .012, wide - .006), (z + high * .42, wide * .62), (z + high * .78, wide * .28), (z + high * .97, wide * .08), (z + high, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else rim if r in (1, 2) or r in bands else main, 20, 1.0)
        from mathutils import Euler
        M = Euler((R(tilt[0]), R(tilt[1]), 0)).to_matrix(); c = V((0, hy, z + .03))
        for v in h.o[-1].data.vertices:
            v.co = M @ (v.co - c) + c

    # ================================================================ thrall: a dead farm hand in a straw hat, sickle in hand
    if "thrall" in want:
        C = {"cloth_bone": "C9BE9E", "cloth_navy": "39425C", "leather": "A08A58", "iron_grey": "7D6B45", "cloth_slate": "59627A", "ember": "3FE0B0", **SK}
        h = SgHead("thr", C)
        h.lathe([(1.530, .052), (1.560, .072), (1.620, .100), (1.700, .114), (1.770, .106), (1.830, .066), (1.845, .004)], "cloth_bone", 14, 1.12)
        F = SgFace(.110, .130, hy, [(-22, 1.692, 15, .018, -.012), (22, 1.692, 15, .018, -.012), (-38, 1.655, 14, .020, .012), (38, 1.655, 14, .020, .012), (0, 1.560, 26, .022, .012)])
        h.add(lambda nm: F.sheet(nm, -76, 76, lambda a: 1.520 + .070 * (abs(a) / 76) ** 2, lambda a: 1.775, "cloth_bone", 14, 9))
        for sg in (1, -1):
            h.add(lambda nm: F.lens(nm, sg * 9, sg * 38, lambda u: 1.678 - .014 * arc(u, .6), lambda u: 1.690 + .022 * arc(u, .6), "shadow", .004, 7))
            h.add(sg_ball, F.at(sg * 23, 1.688, .004), .010, "ember", 7, 4)
            h.add(sg_sweep, sg_curve([V((sg * .118, hy - .010, 1.770)), V((sg * .106, hy - .055, 1.640)), V((sg * .060, hy - .095, 1.545)), V((0, hy - .112, 1.518))], 6), .010, "cloth_navy", 6)
        h.add(lambda nm: F.lens(nm, -7, 7, lambda u: 1.640 + .000 * u, lambda u: 1.640 + .026 * arc(u, .7), "shadow", .004, 4))
        h.add(lambda nm: F.lens(nm, -34, 34, lambda u: 1.590 + .012 * abs(2 * u - 1) ** 2 - .004, lambda u: 1.594 + .014 * abs(2 * u - 1) ** 2 + .003 * arc(u), "shadow", .004, 8))
        for a in (-20, -10, 0, 10, 20):
            h.add(lambda nm: F.brush(nm, [(a, 1.606), (a, 1.580)], [.0045, .0035], "shadow", .002, 2, 4))
        hat(h, "leather", "iron_grey", 1.768, .236, .150, (6, 7), (4,))
        h.done("head_thrall_kasa")
        sg_paint(C)
        sg_plain("torso_thrall_rags", sg_kimono("dthr_", "cloth_slate", "cloth_navy", "cloth_navy", .022) + rope("dthr_", "leather", "iron_grey"))
        sg_plain("sleeves_thrall_short", sg_short_sleeves("vthr_", "cloth_slate", "cloth_navy", "cloth_navy"))
        sg_plain("arms_thrall_wraps", sg_arms("athr_", "cloth_navy", "cloth_navy", "cloth_bone", 3, (), .044, cap=False))
        sg_plain("legs_thrall_wraps", sg_legs("lthr_", "cloth_navy", "cloth_navy", "cloth_bone", 3, (), 0))
        sg_plain("skirt_thrall_straw", sg_tassets("sthr_", TAS, 1.000, .260, 2, "leather", "iron_grey", off=.036, bloom=.30))

    # ================================================================ bandit: a masked cutpurse with an iron brow plate
    if "bandit" in want:
        C = {"cloth_navy": "2E3654", "cloth_slate": "46507A", "iron_grey": "8B8A8E", "skin": "9A7A66", "ember": "E8E2D0", "blood_dark": "A3342B", "leather": "4C3F3A", "iron_dark": "565B69", **SK}
        h = SgHead("ban", C)
        B = SgFace(.106, .122, hy, [(-22, 1.706, 18, .012, .012), (22, 1.706, 18, .012, .012), (0, 1.668, 8, .022, .016)])
        h.add(lambda nm: B.sheet(nm, -92, 92, lambda a: 1.625, lambda a: 1.772, "skin", 14, 6))
        h.scalp("cloth_navy", .124, 1.540, 1.860, 1.742)
        F = SgFace(.115, .134, hy, [(0, 1.636, 12, .024, .024), (0, 1.545, 26, .020, .018)])
        h.add(lambda nm: F.sheet(nm, -90, 90, lambda a: 1.512 + .045 * (abs(a) / 90) ** 2, lambda a: 1.655 + .018 * sg_bump(a, 0, 13), "cloth_slate", 16, 7))
        eyes(h, B, 8, 38, 1.676)
        g_ = [h.p(a, .130, 1.752 + .012 * cos(R(a)), 1.12) for a in range(0, 361, 24)]
        h.add(sg_sweep, g_, .017, "blood_dark", 6, up=lambda p: p - V((0, hy, p.z)), flat=.55, cap=False)
        h.add(sg_sweep, [h.p(a, .139, 1.766 - .004 * (abs(a) / 34), 1.12) for a in (-36, -34, -17, 0, 17, 34, 36)], [.018, .026, .028, .029, .028, .026, .018], "iron_grey", 6, up=lambda p: p - V((0, hy, p.z)), flat=.36)
        kb = h.p(180, .142, 1.738, 1.12)
        h.add(sg_ball, kb, .024, "blood_dark", 8, 5)
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([kb, kb + V((sg * .036, .040, -.050)), kb + V((sg * .070, .064, -.190 + .03 * sg))], 5), [.012, .024, .028, .029, .026, .016], "blood_dark", 6, up=V((0, 1, 0)), flat=.34)
        h.done("head_bandit_brow")
        sg_paint(C)
        o = sg_kimono("dban_", "cloth_slate", "cloth_navy", "cloth_navy", .022) + sg_sash("dban_", "cloth_navy", 1.035, .052, .034, "blood_dark")
        o.append(_civ_skinw(sg_sweep("dban_strap", sg_curve([sg_trunk(R(a), z, .034)[0] for a, z in ((-46, 1.110), (-22, 1.200), (4, 1.290), (28, 1.385))], 7), .021, "leather", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.45)))
        sg_plain("torso_bandit_jacket", o)
        sg_plain("shoulder_l_bandit_pad", sg_sode("sban_", 1, "iron_dark", "iron_grey", "blood_dark", n=3, size=.80, length=.160)[0])
        sg_plain("sleeves_bandit_short", sg_short_sleeves("vban_", "cloth_slate", "cloth_navy", "cloth_navy"))
        sg_plain("arms_bandit_wraps", sg_arms("aban_", "iron_dark", "cloth_slate", "cloth_navy", 3, (0,), .046, cap=False))
        sg_plain("legs_bandit_wraps", sg_legs("lban_", "iron_dark", "cloth_slate", "cloth_navy", 3, (), 0))
        sg_plain("skirt_bandit_hakama", sg_hakama("skban_", "cloth_navy", full=.090, folds=6) + sg_seat("skban_", "cloth_navy"))

    # ================================================================ poacher: a hunter under a deep straw hat, straw cape and quiver
    if "poacher" in want:
        C = {"leather": "A98F55", "iron_grey": "7F6A42", "cloth_slate": "3F5A50", "cloth_navy": "2B3B3A", "skin": "9A7A66", "ember": "E8E2D0", "iron_dark": "5A4636", "cloth_bone": "C9BE9E", "blood_dark": "A3342B", **SK}
        h = SgHead("poa", C)
        h.lining(.094)
        B = SgFace(.106, .122, hy, [(0, 1.668, 8, .022, .016), (-22, 1.702, 18, .012, .010), (22, 1.702, 18, .012, .010)])
        h.add(lambda nm: B.sheet(nm, -90, 90, lambda a: 1.625, lambda a: 1.772, "skin", 12, 6))
        F = SgFace(.116, .136, hy, [(0, 1.632, 13, .022, .020)])
        h.add(lambda nm: F.sheet(nm, -92, 92, lambda a: 1.508 + .030 * (abs(a) / 92) ** 2, lambda a: 1.652 + .014 * sg_bump(a, 0, 13), "cloth_slate", 14, 6))
        eyes(h, B, 8, 36, 1.676, .006)
        hat(h, "leather", "iron_grey", 1.722, .220, .215, (4, 0), (3, 5))
        h.done("head_poacher_kasa")
        sg_paint(C)
        sg_plain("torso_poacher_jacket", sg_kimono("dpoa_", "cloth_slate", "cloth_navy", "cloth_navy", .022) + sg_sash("dpoa_", "cloth_navy", 1.035, .046, .034, "leather"))
        cape = sg_plates("bpoa_cape", lambda s, u: (sg_trunk(R(104 + 152 * u), 1.455 - .400 * s, .040 + .105 * s)[0] + V((0, 0, .030 * (2 * u - 1) ** 2 * (1 - s))), sg_trunk(R(104 + 152 * u), 1.40, 0)[1]), 4, 11, "leather", "iron_grey", lift=.014, edge=.30, thick=.016)
        o = [cape]
        a, b = V((-.120, .285, 1.060)), V((-.190, .245, 1.560))
        d = (b - a).normalized()
        o.append(sg_sweep("bpoa_quiver", [a, a + d * .014, a.lerp(b, .5), b - d * .014, b], [.036, .048, .054, .062, .054], lambda i, j: "blood_dark" if i == 3 else "iron_dark", 10))
        for k, (x, y, L) in enumerate(((-.024, 0, .150), (.022, .012, .175), (0, -.026, .130), (.002, .030, .155))):
            p = b + V((x, y, -.03))
            o.append(sg_sweep(f"bpoa_arrow{k}", [p, p + d * L], .0085, "iron_grey", 5))
            o.append(sg_ball(f"bpoa_flight{k}", p + d * (L - .010), .022, "cloth_bone", 6, 5, (.8, .8, 1.9)))
        sg_plain("back_poacher_mino", o)
        sg_plain("sleeves_poacher_short", sg_short_sleeves("vpoa_", "cloth_slate", "leather", "cloth_navy"))
        sg_plain("arms_poacher_cuffs", sg_arms("apoa_", "iron_dark", "leather", "cloth_navy", 3, (0,), .046, cap=False))
        sg_plain("legs_poacher_wraps", sg_legs("lpoa_", "iron_dark", "leather", "cloth_navy", 3, (), 0))
        sg_plain("skirt_poacher_hakama", sg_hakama("skpoa_", "cloth_navy", full=.090, folds=6) + sg_seat("skpoa_", "cloth_navy"))

    # ================================================================ hexer: a court sorcerer, tall black cap, paper over the face
    if "hexer" in want:
        C = {"cloth_soot": "2B2838", "cloth_slate": "5B5478", "cloth_navy": "38324E", "cloth_bone": "DAD3C2", "iron_grey": "8E84A8", "ember": "3FE0B0", "blood_dark": "A3342B", **SK}
        h = SgHead("hex", C)
        h.lining(.100)
        h.scalp("cloth_soot", .118, 1.560, 1.850, 1.770)
        rows = []
        for t, rx, ry in ((0, .096, .112), (.10, .104, .120), (.45, .092, .104), (.80, .076, .076), (.97, .056, .046), (1.0, .010, .008)):
            c = V((0, hy + .012 + .120 * t ** 2.2, 1.800 + .260 * t))
            rows.append([c + V((sin(2 * pi * j / 14) * rx, -cos(2 * pi * j / 14) * ry, .012 * cos(2 * pi * j / 14) * (1 - t))) for j in range(14)])
        h.add(sg_grid, rows, lambda r, c: "iron_grey" if r == 0 else "cloth_soot", closed=True, hint=lambda p: p - V((0, hy + .012 + .120 * max(0, (p.z - 1.80) / .26) ** 2.2, min(p.z, 1.95))))
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([V((sg * .104, hy - .010, 1.800)), V((sg * .108, hy - .050, 1.650)), V((sg * .060, hy - .098, 1.540)), V((0, hy - .118, 1.514))], 6), .009, "iron_grey", 6)
        P = lambda x, z, o=0: V((x, hy - .150 + 2.2 * x * x - .030 * (1.79 - z) / .28 - o, z))
        xs = np.linspace(-.066, .066, 7)
        f_ = [[P(x, z + .006 * cos(x * 50) * (i == 5), .004) for x in xs] for i, z in enumerate((1.800, 1.750, 1.690, 1.630, 1.570, 1.510))]
        b_ = [[P(x, z + .006 * cos(x * 50) * (i == 5), -.004) for x in xs] for i, z in enumerate((1.800, 1.750, 1.690, 1.630, 1.570, 1.510))]
        h.add(sg_grid, f_ + b_[::-1] + [f_[0]], "cloth_bone", hint=lambda p: V((0, -1, 0)) if p.y < P(p.x, p.z).y else V((0, 1, 0)))
        h.add(sg_sweep, [P(sin(R(a)) * .036, 1.690 - cos(R(a)) * .040, .010) for a in range(30, 331, 25)], [.004] + [.008] * 11 + [.004], "ember", 5, up=V((0, -1, 0)), flat=.6)
        h.add(sg_sweep, [P(0, z, .010) for z in (1.628, 1.600, 1.560, 1.535)], [.004, .009, .008, .003], "blood_dark", 5, up=V((0, -1, 0)), flat=.6)
        h.done("head_hexer_eboshi")
        sg_paint(C)
        sg_plain("torso_hexer_robe", sg_kimono("dhex_", "cloth_slate", "cloth_bone", "cloth_navy") + sg_sash("dhex_", "cloth_navy", 1.035, .050, .034, "blood_dark"))
        sg_plain("sleeves_hexer_sode", sg_sleeves("vhex_", "cloth_slate", "cloth_navy", "cloth_soot", .160, back=.060))
        sg_plain("skirt_hexer_long", sg_robe("shex_", "cloth_slate", "cloth_navy", "cloth_soot", 1.010, .150, .080, 9, .080))

    # ================================================================ brute: the stone lion-dog's body
    if "brute" in want:
        sg_paint({"iron_dark": "77726A", "iron_grey": "5A5A5E", "bone_ivory": "CFC3A8", "robe_charcoal": "3A3A40", "blood_dark": "8A3A2C", "leather": "4C453E", **SK})

        def curl(nm, c, r, d):
            sd = V((0, 0, 1)).cross(d).normalized(); up = d.cross(sd)
            return [sg_ball(nm, c, r, "iron_grey", 9, 6), sg_sweep(nm + "s", [c + d * r * (.985 - .30 * q ** 2) + (sd * cos(w) + up * sin(w)) * r * q for w, q in ((0, .12), (1.7, .30), (3.4, .46), (5.1, .62))], [.003, .007, .006, .003], "shadow", 4, up=d, flat=.7)]
        o = sg_do("dbru_", "iron_dark", "iron_grey", "robe_charcoal", lames=3, swell=.036)
        for k, a in enumerate((-58, -20, 20, 58)):  # the mane spills on to the breast
            p, d = sg_trunk(R(a), 1.405 - .035 * (abs(a) < 40), .056)
            o += curl(f"dbru_c{k}", p, .052, d)
        o += rope("dbru_", "blood_dark", "leather", 1.005, .032, .052)
        sg_plain("torso_brute_do", o)
        for sg, sd in ((1, "l"), (-1, "r")):
            c = V((sg * .235, .064, 1.470)); ax = V((sg * .62, -.25, .74)).normalized()
            o = [sg_dome(f"sbru_{sd}", c, ax, V((0, 1, 0)), .150, .105, "iron_dark", "iron_grey", f"upperarm.{sd}", 14)]
            sdv = ax.cross(V((0, 1, 0))).normalized(); u2 = ax.cross(sdv)
            o.append(sg_sweep(f"sbru_s{sd}", [c + (sdv * cos(w) + u2 * sin(w)) * .150 * q + ax * (.112 * (1 - q ** 2.1) + .004) for w, q in ((0, .08), (1.2, .20), (2.4, .32), (3.6, .43), (4.8, .54), (6.0, .64), (7.2, .73))], [.005, .011, .013, .014, .013, .011, .005], "shadow", 5, up=ax, flat=.6))
            o.append(sg_ball(f"sbru_p{sd}", V((sg * .200, .064, 1.448)), .100, "robe_charcoal", 10, 6, (1.15, 1, .95)))
            sg_plain(f"shoulder_{sd}_brute_stone", o)
        sg_plain("arms_brute_granite", sg_arms("abru_", "iron_dark", "iron_grey", "iron_dark", 2, (-60, 0, 60), .070))
        sg_plain("legs_brute_stone", sg_legs("lbru_", "iron_dark", "iron_grey", "iron_dark", 2, (-36, 36), .086))
        sg_plain("skirt_brute_stone", sg_tassets("skbru_", TAS, 1.000, .270, 2, "iron_dark", "iron_grey", off=.060, bloom=.26))

    # ================================================================ wight: the river goblin's shell, pale belly, reed skirt
    if "wight" in want:
        sg_paint({"verdigris": "5C7F74", "cloth_soot": "39464C", "bone_ivory": "B9A779", "iron_grey": "8FA79B", "iron_dark": "3E5350", "leather": "7A7448", **SK})
        o = [_civ_dec(shell("dwig_skin", sg_trunk_faces("neck"), .010, "verdigris", smooth=6, clear=.008), 340, .008)]
        sg_cover(o[0], sg_trunk_faces("neck"), .006)
        o.append(_civ_skinw(sg_out(sg_plates("dwig_belly", lambda s, u: sg_trunk(R(-46 + 92 * u), 1.400 - .370 * s, .022 + .014 * sin(pi * s) + .012 * arc(u)), 5, 8, "bone_ivory", "leather", lift=.008, edge=.14, back=True), .012)))
        o += rope("dwig_", "leather", "cloth_soot", 1.005, .024, .036)
        sg_plain("torso_wight_belly", o)
        yb = sg_trunk(pi, 1.230, .0)[0].y
        S_ = lambda x, z, o=0: V((x, yb + .004 + (.125 + o) * max(0, 1 - (x / .205) ** 2 - ((z - 1.225) / .262) ** 2) ** .62, z))
        rows = []
        for q, dy, e in ((.86, -.020, 0), (1.03, -.012, 0), (1.06, .012, 0), (.99, .026, 0), (.86, 0, 1), (.62, 0, 1), (.34, 0, 1), (.02, 0, 1)):
            row = []
            for j in range(20):
                a = 2 * pi * j / 20
                x, z = sin(a) * .205 * q, 1.225 + cos(a) * .262 * q
                p = S_(x, z) if e else V((x, yb + .012 + dy, z))
                row.append(p)
            rows.append(row)
        o = [sg_grid("bwig_shell", rows, lambda r, c: "leather" if r < 3 else "iron_dark", closed=True, hint=lambda p: p - V((p.x * .6, yb - .06, 1.225 + (p.z - 1.225) * .6)))]
        for k, (x, z, w, hh) in enumerate([(0, 1.225, .070, .066), (0, 1.372, .056, .052), (0, 1.078, .056, .052)] + [(sg * .112, z, .046, .056) for sg in (1, -1) for z in (1.300, 1.150)]):
            p = S_(x, z)  # raised plates
            d = V((x * 2.6, .16, (z - 1.225) * 1.6)).normalized()
            up = (V((0, 0, 1)) - d * d.z).normalized(); sd = d.cross(up)
            rr = [[p + (sd * sin(2 * pi * j / 6 + pi / 6) * w + up * cos(2 * pi * j / 6 + pi / 6) * hh) * q + d * o_ for j in range(6)] for q, o_ in ((1.0, -.022), (.94, .008), (.70, .018), (.02, .022))]
            o.append(sg_grid(f"bwig_p{k}", rr, "verdigris", closed=True, hint=lambda v, p=p, d=d: v - (p - d * .06)))
        sg_plain("back_wight_shell", o)
        sg_plain("sleeves_wight_short", sg_short_sleeves("vwig_", "cloth_soot", "leather", "cloth_soot"))
        sg_plain("arms_wight_wraps", sg_arms("awig_", "iron_dark", "leather", "cloth_soot", 3, (0,), .046, cap=False))
        sg_plain("legs_wight_wraps", sg_legs("lwig_", "iron_dark", "leather", "cloth_soot", 3, (0,), 0))
        sg_plain("skirt_wight_reeds", sg_tassets("skwig_", TAS, 1.000, .250, 2, "cloth_soot", "leather", off=.034, bloom=.30))

    # ================================================================ keeper: the temple guard, long plates and a cloth front
    if "keeper" in want:
        sg_paint({"iron_dark": "4E5A60", "iron_grey": "A08A5C", "cloth_bone": "B9B3A2", "robe_charcoal": "33393F", "leather": "5A4A36", "cloth_slate": "3F5E60", **SK})
        o = sg_do("dkee_", "iron_dark", "iron_grey", "robe_charcoal", lames=3, swell=.020) + rope("dkee_", "cloth_bone", "leather", 1.008, .028, .048)
        sg_plain("torso_keeper_do", o)
        for sg, sd in ((1, "l"), (-1, "r")):
            sg_plain(f"shoulder_{sd}_keeper_sode", sg_sode("skee_", sg, "iron_dark", "iron_grey", "cloth_bone", n=4, size=.96)[0])
        sg_plain("arms_keeper_kote", sg_arms("akee_", "iron_dark", "iron_grey", "robe_charcoal", 3, (-46, 46), .056))
        sg_plain("legs_keeper_suneate", sg_legs("lkee_", "iron_dark", "iron_grey", "robe_charcoal", 3, (-34, 34), .070))
        sg_plain("skirt_keeper_kusazuri", sg_tassets("skkee_", TAS, 1.000, .400, 4, "iron_dark", "iron_grey", off=.054, bloom=.20))

    # ================================================================ seer: the moon at the shoulders
    if "seer" in want:
        sg_paint({"robe_charcoal": "3E3E58", "cloth_slate": "77769A", "cloth_bone": "E0DBCB", "iron_grey": "A9A69A", "ember": "3FE0B0", "cloth_soot": "2A2A3C", **SK})
        sg_plain("torso_seer_robe", sg_kimono("dsee_", "robe_charcoal", "cloth_slate", "cloth_soot") + sg_sash("dsee_", "cloth_soot", 1.035, .050, .034, "cloth_slate"))
        sg_plain("sleeves_seer_sode", sg_sleeves("vsee_", "robe_charcoal", "cloth_slate", "cloth_soot", .170, back=.070))
        sg_plain("skirt_seer_robe", sg_robe("ssee_", "robe_charcoal", "cloth_slate", "cloth_soot", 1.010, .100, .090, 9, .080))
        c = V((0, .270, 1.430))
        n = 21
        o = [sg_sweep("bsee_moon", [c + V((sin(R(a)) * .290, 0, .040 - cos(R(a)) * .290)) for a in np.linspace(-142, 142, n)], [.004 + .046 * sin(pi * i / (n - 1)) ** .9 for i in range(n)], "cloth_bone", 7, up=V((0, 1, 0)), flat=.42),
             sg_ball("bsee_boss", V((0, .175, 1.170)), .058, "cloth_soot", 10, 6, (1.3, .8, 1)), sg_sweep("bsee_strut", [V((0, .180, 1.170)), V((0, .235, 1.180)), c + V((0, 0, -.250))], .020, "cloth_soot", 7)]
        for sg in (1, -1):
            p = c + V((sin(R(142)) * .290 * sg, 0, .040 - cos(R(142)) * .290))
            o.append(sg_ball(f"bsee_bead{sg}", p, .026, "ember", 8, 6))
        sg_plain("back_seer_moon", o)

    # ================================================================ pyre: red lacquer, and a long war banner behind
    if "pyre" in want:
        sg_paint({"iron_dark": "7C3B2C", "iron_grey": "A07B4C", "robe_charcoal": "33303A", "cloth_bone": "C9B894", "leather": "4A3630", "ember": "FFA040", **SK})
        sg_plain("torso_pyre_do", sg_do("dpyr_", "iron_dark", "iron_grey", "robe_charcoal", lames=4, swell=.018))
        for sg, sd in ((1, "l"), (-1, "r")):
            sg_plain(f"shoulder_{sd}_pyre_sode", sg_sode("spyr_", sg, "iron_dark", "iron_grey", "robe_charcoal", n=4, size=.90, length=.200)[0])
        sg_plain("arms_pyre_kote", sg_arms("apyr_", "iron_dark", "iron_grey", "robe_charcoal", 3, (-44, 0, 44), .052))
        sg_plain("legs_pyre_suneate", sg_legs("lpyr_", "iron_dark", "iron_grey", "robe_charcoal", 3, (-40, 0, 40), .066))
        sg_plain("skirt_pyre_kusazuri", sg_tassets("skpyr_", TAS, 1.000, .300, 3, "iron_dark", "iron_grey", off=.052, bloom=.20))
        o = [sg_sweep("bpyr_pole", [V((-.100, .215, z)) for z in (1.080, 1.4, 1.9, 2.330)], [.015, .015, .014, .012], "leather", 7), sg_sweep("bpyr_arm", [V((x, .215, 2.290)) for x in (-.125, 0, .140)], .011, "leather", 6),
             sg_ball("bpyr_top", V((-.100, .215, 2.345)), .022, "iron_grey", 8, 5), sg_ball("bpyr_boss", V((-.080, .180, 1.150)), .056, "robe_charcoal", 10, 6, (1.3, .8, 1))]
        W_ = lambda x, z: V((x, .215 + .020 * sin((2.28 - z) * 7 + x * 6), z))
        zs, xs = np.linspace(2.285, 1.560, 10), np.linspace(-.095, .125, 6)
        f_ = [[W_(x, z) + V((0, .0055, 0)) for x in xs] for z in zs]
        b_ = [[W_(x, z) - V((0, .0055, 0)) for x in xs] for z in zs]
        o.append(sg_grid("bpyr_flag", f_ + b_[::-1] + [f_[0]], lambda r, c: "iron_dark" if r in (7, 8, 9, 10, 11) else "cloth_bone", hint=lambda p: V((0, 1, 0)) if p.y > W_(p.x, p.z).y else V((0, -1, 0))))
        for s_ in (1, -1):
            o.append(sg_sweep(f"bpyr_mark{s_}", [W_(.015 + sin(R(a)) * .062, 2.090 - cos(R(a)) * .066) + V((0, s_ * .009, 0)) for a in range(28, 333, 25)], [.004] + [.012] * 11 + [.004], "iron_dark", 5, up=V((0, 1, 0)), flat=.45))
        sg_plain("back_pyre_banner", o)

    # ================================================================ raider: bandaged chest, one shield on the sword arm, wide trousers
    if "raider" in want:
        sg_paint({"iron_dark": "4A4F5C", "iron_grey": "8B8272", "bone_ivory": "CDBD9C", "cloth_bone": "BDB5A2", "cloth_navy": "3A332F", "blood_dark": "A5412C", "leather": "55453A", **SK})
        o = [_civ_skinw(sg_out(sg_plates("drai_wrap", lambda s, u: sg_trunk(2 * pi * u, 1.330 - .300 * s, .016 + .006 * sin(pi * s)), 6, 16, "cloth_bone", "iron_grey", lift=.006, closed=True, edge=.10, back=False), .010))]
        ring_ = [V((sin(a) * .124, hy + .014 - cos(a) * .120 - .016 * max(cos(a), 0), 1.505 - .036 * max(cos(a), 0) ** 1.5)) for a in [2 * pi * i / 18 for i in range(19)]]
        o.append(sg_sweep("drai_scarf", ring_, [.040, .046, .038] * 6 + [.040], "blood_dark", 7, up=V((0, 0, 1)), cap=False))
        b = V((.030, hy + .125, 1.495))
        o.append(sg_sweep("drai_tail", sg_curve([b, b + V((.020, .050, -.110)), b + V((.050, .056, -.260)), b + V((.056, .070, -.400))], 6), [.026, .036, .044, .048, .050, .048, .036], "blood_dark", 6, up=V((0, 1, 0)), flat=.30))
        o += sg_sash("drai_", "cloth_navy", 1.030, .052, .036) + rope("drai_", "blood_dark", "leather", 1.030, .020, .056)
        sg_plain("torso_raider_wrap", o)
        sg_plain("shoulder_r_raider_sode", sg_sode("srai_", -1, "iron_dark", "iron_grey", "blood_dark", n=4, size=1.0)[0])
        sg_plain("arms_raider_wraps", sg_arms("arai_", "iron_dark", "cloth_bone", "cloth_navy", 4, (0,), .050, cap=False))
        sg_plain("legs_raider_wraps", sg_legs("lrai_", "iron_dark", "cloth_bone", "cloth_navy", 3, (0,), 0))
        sg_plain("skirt_raider_hakama", sg_hakama("skrai_", "cloth_navy", full=.090, folds=6) + sg_seat("skrai_", "cloth_navy"))


_oni_foe_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
