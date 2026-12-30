"""Heads for the foes seen most (batch 12): river goblin, lion-dog, temple guard, moon seer, two open horned masks, the
crow, and the soldier's iron hat."""


def _oni_foe_heads():
    sin, pi = _sm.sin, _sm.pi
    hy = SG_HC.y
    arc = lambda u, k=1.0: sin(pi * u) ** k

    # ================================================================ wight: the river goblin, a dish of water on his crown
    h = SgHead("kap", {"verdigris": "5C7F74", "cloth_soot": "39464C", "bone_ivory": "B9A779", "ember": "E9C15A", "iron_grey": "8FA79B", "cloth_bone": "BFD3CE"})
    F = SgFace(.126, .134, hy, [(-26, 1.720, 15, .020, .016), (26, 1.720, 15, .020, .016), (-46, 1.640, 18, .03, .012), (46, 1.640, 18, .03, .012)])
    h.lathe([(1.528, .050), (1.540, .080), (1.585, .114), (1.650, .136), (1.720, .138), (1.780, .116), (1.815, .070), (1.822, .004)], "verdigris", 18, 1.06)
    h.lathe([(1.806, .050), (1.818, .096), (1.856, .124), (1.868, .114), (1.850, .088), (1.848, .004)], lambda r, c: "cloth_bone" if r == 4 else "iron_grey", 18, 1.06)
    for k in range(11):  # a fringe of fat wet locks under the dish
        a = 62 + 236 * k / 10
        h.lock(a, 1.800, .040, .165 + .03 * (k % 2), .034, "cloth_soot", .108, .004, (6 if k % 2 else -6), n=5, tip=.95)
    for sg in (1, -1):
        h.lock(sg * 34, 1.806, .034, .055, .024, "cloth_soot", .108, .004, sg * 10, n=5, tip=1.0)
        G = SgFace(.137, .146, hy, [])
        h.add(lambda nm: G.lens(nm, sg * 7, sg * 44, lambda u: 1.684 + .010 * u - .010 * arc(u), lambda u: 1.688 + .018 * u + .016 * arc(u, .8), "shadow", .004, 7))
        h.add(lambda nm: G.lens(nm, sg * 13, sg * 37, lambda u: 1.687 + .011 * u - .006 * arc(u), lambda u: 1.687 + .011 * u + .012 * arc(u, .8), "ember", .009, 6))
        h.add(lambda nm: G.brush(nm, [(sg * 3, 1.692), (sg * 20, 1.716), (sg * 40, 1.738), (sg * 54, 1.742)], [.012, .020, .019, .006], "iron_grey", .002, 6))
    # the beak: two broad rounded shells
    for z0, tip, hgt, up_ in ((1.640, 1.606, .040, 1), (1.612, 1.596, .020, -1)):
        rows = []
        for t in (0, .3, .6, .85, 1.0):
            w = .064 * (1 - t ** 2.2) ** .6 + .004
            c = _sV((0, hy - .108 - .115 * t * (1 if up_ > 0 else .86), z0 + (tip - z0) * t))
            rows.append([c + _sV((sin(_sR(a)) * w, 0, _sm.cos(_sR(a)) * (hgt * (1 - .55 * t) if _sm.cos(_sR(a)) * up_ > 0 else .007))) for a in range(0, 360, 30)])
        rows.append([sum(rows[-1], _sV()) / 12 + _sV((0, -.002, 0))] * 12)
        h.add(sg_grid, rows, "bone_ivory", closed=True, hint=lambda p, z0=z0: p - _sV((0, max(p.y, hy - .18), z0 - .003)))
    for sg in (1, -1):
        h.add(sg_studs, [(_sV((sg * .018, hy - .150, 1.668)), _sV((sg * .3, -.5, 1)))], .006, .004, "shadow")
    h.done("head_oni_wight")

    # ================================================================ brute: the lion-dog, a stone guardian with a curled mane
    h = SgHead("kom", {"iron_dark": "77726A", "iron_grey": "5A5A5E", "bone_ivory": "CFC3A8", "ember": "FF8A2A", "blood_dark": "7A2F2A"})
    h.lathe([(1.520, .070), (1.560, .108), (1.640, .126), (1.720, .124), (1.790, .100), (1.830, .056), (1.840, .004)], "iron_dark", 16, 1.10)
    F = SgFace(.124, .140, hy, [(0, 1.640, 22, .034, .046), (0, 1.668, 13, .016, .020), (-26, 1.712, 15, .017, .022), (26, 1.712, 15, .017, .022), (-34, 1.625, 14, .022, .020), (34, 1.625, 14, .022, .020),
                                (-22, 1.688, 10, .010, -.010), (22, 1.688, 10, .010, -.010), (0, 1.548, 28, .018, .034)])
    h.add(lambda nm: F.sheet(nm, -80, 80, lambda a: 1.518 + .05 * (abs(a) / 80) ** 2, lambda a: 1.770, "iron_dark", 18, 13))
    h.add(lambda nm: F.lens(nm, -46, 46, lambda u: 1.606 - .046 * arc(u, .45) + .010 * abs(2 * u - 1), lambda u: 1.606 + .010 * abs(2 * u - 1) + .004, "shadow", .004, 12))
    h.add(lambda nm: F.lens(nm, -22, 22, lambda u: 1.564 - .001 * arc(u), lambda u: 1.564 + .013 * arc(u, .6), "blood_dark", .008, 6))
    h.add(lambda nm: F.brush(nm, [(-12, 1.664), (0, 1.672), (12, 1.664)], [.010, .016, .010], "iron_grey", .002, 5))
    for k in range(4):
        a = -13.5 + 9 * k
        h.add(lambda nm: F.lens(nm, a - 3.6, a + 3.6, lambda u: 1.592, lambda u: 1.609, "bone_ivory", .010, 2))
    for sg in (1, -1):
        h.add(sg_sweep, sg_curve([F.at(sg * 28, 1.612, -.004), F.at(sg * 29, 1.592, .012), F.at(sg * 27, 1.566, .012)], 4), [.014, .014, .012, .008, 0], "bone_ivory", 7, cap=False)
        h.add(lambda nm: F.lens(nm, sg * 9, sg * 38, lambda u: 1.684 + .010 * u - .006 * arc(u), lambda u: 1.688 + .012 * u + .016 * arc(u, .8), "shadow", .004, 6))
        h.add(lambda nm: F.lens(nm, sg * 13, sg * 34, lambda u: 1.688 + .008 * u - .003 * arc(u), lambda u: 1.688 + .008 * u + .012 * arc(u, .8), "ember", .009, 5))
        for k, z in enumerate((1.730, 1.742)):  # curled brows
            pts = [F.at(sg * (10 + 30 * t), z + .012 * sin(pi * t) + .004 * k, .006 + .006 * k) for t in (0, .35, .7, 1.0)]
            if k == 0:
                h.add(sg_sweep, sg_curve(pts, 6), [.010, .016, .018, .018, .017, .015, .010], "iron_grey", 6)
        b = _sV((sg * .098, hy - .040, 1.800))  # short round ears laid back
        h.add(sg_sweep, sg_curve([b, b + _sV((sg * .036, .004, .036)), b + _sV((sg * .062, .026, .048))], 4), [.026, .034, .034, .024, 0], "iron_dark", 7, flat=.6, cap=False)
    # the mane: a ruff of round snail curls, each a flattened ball with a dark swirl
    for a, z, r in [(0, 1.822, .044)] + [(a, 1.800, .046) for a in (62, -62, 125, -125, 180)] + [(a, 1.708, .056) for a in (76, -76, 122, -122, 180)] + \
            [(a, 1.592, .058) for a in (72, -72, 118, -118, 180)]:
        d = h.p(a, 1.0, 0, 1.0) - _sV((0, hy, 0))
        c = h.p(a, (.060 if a == 0 else .086) if z > 1.79 else .112, z, 1.08)
        h.add(sg_ball, c, r, "iron_grey", 10, 6)
        if a != 0 and abs(a) < 170:
            d = (d + _sV((0, 0, .5 if z > 1.79 else 0))).normalized(); sd = _sV((0, 0, 1)).cross(d).normalized(); up = d.cross(sd)
            sg = 1 if a > 0 else -1
            h.add(sg_sweep, [c + d * r * (.985 - .30 * q ** 2) + (sd * _sm.cos(w * sg) + up * sin(w * sg)) * r * q for w, q in ((0, .12), (1.5, .28), (3.0, .42), (4.5, .56), (6.0, .68))],
                  [.003, .006, .007, .006, .003], "shadow", 4, up=d, flat=.7)
    h.done("head_komainu_brute")

    # ================================================================ keeper: the temple guard, a war helmet over a plain face plate
    h = SgHead("grd", {"iron_dark": "4E5A60", "iron_grey": "A08A5C", "cloth_bone": "B9B3A2", "ember": "FFB347"})
    h.lining(.100)
    h.kabuto("iron_dark", "iron_grey", .138, .154, 1.735, 1.895, 8, .040, .070, .190, 4)
    F = SgFace(.112, .134, hy, [(0, 1.655, 7, .040, .016), (0, 1.555, 24, .020, .014)])
    h.add(lambda nm: F.sheet(nm, -78, 78, lambda a: 1.518 + .055 * (abs(a) / 78) ** 2, lambda a: 1.744, "cloth_bone", 14, 9))
    h.add(lambda nm: F.lens(nm, -44, 44, lambda u: 1.674 + .012 * abs(2 * u - 1), lambda u: 1.692 + .020 * abs(2 * u - 1), "shadow", .004, 10))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 13, sg * 34, lambda u: 1.682 + .009 * u, lambda u: 1.690 + .012 * u, "ember", .008, 3))
        h.add(lambda nm: F.brush(nm, [(sg * 5, 1.640), (sg * 20, 1.622), (sg * 34, 1.590), (sg * 32, 1.560)], [.003, .006, .006, .002], "shadow", .001, 5, 4))
        h.add(lambda nm: F.brush(nm, [(sg * 4, 1.704), (sg * 24, 1.716), (sg * 50, 1.722)], [.010, .014, .006], "iron_grey", .002, 5))
    h.add(lambda nm: F.lens(nm, -21, 21, lambda u: 1.586 + .012 * arc(u) - .004 * arc(u, .5), lambda u: 1.586 + .012 * arc(u) + .005 * arc(u, .5), "shadow", .004, 8))
    h.add(lambda nm: F.lens(nm, -9, 9, lambda u: 1.545 + .000 * u, lambda u: 1.545 + .020 * arc(u, .5), "iron_grey", .004, 5))
    h.add(sg_sweep, [_sV((0, hy - .150, 1.745)), _sV((0, hy - .170, 1.800)), _sV((0, hy - .160, 1.880)), _sV((0, hy - .120, 1.935))], [.014, .022, .019, .010], "iron_grey", 7, up=_sV((1, 0, 0)), flat=.8)
    h.done("head_guard_keeper")

    # ================================================================ seer: a smooth moon under a soft hood
    h = SgHead("moo", {"robe_charcoal": "3E3E58", "cloth_slate": "77769A", "cloth_bone": "E0DBCB", "iron_grey": "A9A69A", "ember": "3FE0B0"})
    h.lining(.098)
    h.hood("robe_charcoal", "cloth_slate", (.040, 1.925), .154, 64, 1.500, .005)
    c0 = _sV((0, hy - .075, 1.672))
    prof = ((-.052, .002), (-.050, .050), (-.040, .085), (-.020, .108), (.000, .114), (.020, .108), (.024, .002))
    disc = [[c0 + _sV((sin(2 * pi * j / 22) * r, y - .030, _sm.cos(2 * pi * j / 22) * r * 1.10)) for j in range(22)] for y, r in prof]
    h.add(sg_grid, disc, "cloth_bone", closed=True, hint=lambda p: p - c0 - _sV((0, .01, 0)))
    face = lambda x, z, o=0: _sV((x, c0.y - .030 - .053 + .060 * ((x / .114) ** 2 + ((z - c0.z) / .125) ** 2) ** 1.3 - o, z))
    rows = [[face(x, z, .003) for x, z in ((.105 * _sm.cos(q) - d, c0.z + .112 * sin(q)) for q in np.linspace(-1.25, 1.25, 11))] for d in (0.004, None) if d is not None]
    out_ = [face(.100 * _sm.cos(q), c0.z + .110 * sin(q), .003) for q in np.linspace(-1.35, 1.35, 11)]
    in_ = [face(.100 * _sm.cos(q) - .040 * _sm.cos(q / 1.35 * pi / 2), c0.z + .110 * sin(q), .004) for q in np.linspace(-1.35, 1.35, 11)]
    h.add(sg_grid, [out_, in_], "iron_grey", hint=lambda p: _sV((0, -1, 0)))
    for sg in (1, -1):  # closed lids
        h.add(sg_sweep, sg_curve([face(sg * .018, 1.690, 0), face(sg * .040, 1.678, 0), face(sg * .064, 1.692, 0)], 5), [.003, .006, .007, .007, .006, .003], "shadow", 5)
    h.add(sg_ball, face(0, 1.735, 0), .012, "ember", 8, 5)
    h.done("head_moon_seer")

    # ================================================================ pyre and raider: open half masks with horns
    for who, cols, big in (("pyre", {"iron_dark": "7C3B2C", "iron_grey": "A07B4C", "bone_ivory": "CDBD9C", "skin": "7B6358", "cloth_navy": "33303A", "ember": "FFA040"}, 0),
                           ("raider", {"iron_dark": "4A4F5C", "iron_grey": "8B8272", "bone_ivory": "CDBD9C", "skin": "93705C", "cloth_navy": "3A332F", "ember": "E8E2D0"}, 1)):
        h = SgHead("on" + who[0], cols)
        h.lining(.092)
        B = SgFace(.106, .122, hy, [(-22, 1.708, 18, .012, .012), (22, 1.708, 18, .012, .012), (0, 1.668, 8, .022, .016)])
        h.add(lambda nm: B.sheet(nm, -96, 96, lambda a: 1.625, lambda a: 1.772, "skin", 14, 7))
        h.scalp("cloth_navy", .121, 1.58, 1.856, 1.760)
        F = SgFace(.114, .132, hy, [(0, 1.632, 10, .018, .024), (-36, 1.626, 16, .020, .020), (36, 1.626, 16, .020, .020), (0, 1.545, 26, .020, .030)])
        h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.518 + .060 * (abs(a) / 84) ** 2, lambda a: 1.648 + .026 * (abs(a) / 84) + .014 * sg_bump(a, 0, 14), "iron_dark", 18, 9))
        h.add(lambda nm: F.lens(nm, -38, 38, lambda u: 1.596 - .036 * arc(u, .5) + .010 * abs(2 * u - 1) ** 2, lambda u: 1.598 + .012 * abs(2 * u - 1) ** 2, "shadow", .004, 10))
        for k in range(5):
            a = -20 + 10 * k
            h.add(lambda nm: F.lens(nm, a - 4, a + 4, lambda u: 1.580, lambda u: 1.598, "bone_ivory", .009, 2))
        # a brow band carries the horns
        g_ = [[h.p(a, r_, 1.752 + dz + .016 * _sm.cos(_sR(a)), 1.12) for a in range(0, 360, 20)] for dz, r_ in ((-.022, .112), (-.018, .130), (.018, .130), (.022, .112))]
        h.add(sg_grid, g_, "iron_grey", closed=True, hint=lambda p: p - _sV((0, hy, p.z)))
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([F.at(sg * 30, 1.560, -.004), F.at(sg * 32, 1.590, .014), F.at(sg * 30, 1.622, .016)], 4), [.013, .013, .011, .007, 0], "bone_ivory", 6, cap=False)
            h.add(lambda nm: B.lens(nm, sg * 8, sg * 38, lambda u: 1.674 + .012 * u - .005 * arc(u), lambda u: 1.680 + .016 * u + .016 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 13, sg * 33, lambda u: 1.679 + .011 * u - .004 * arc(u), lambda u: 1.679 + .011 * u + .011 * arc(u, .8), "ember", .009, 5))
            h.add(lambda nm: B.brush(nm, [(sg * 5, 1.696), (sg * 22, 1.718), (sg * 46, 1.732)], [.009, .014, .005], "cloth_navy", .004, 5))
        if big:  # one tall horn, one broken
            h.horn([(.082, -.080, 1.775), (.118, -.105, 1.835), (.128, -.095, 1.915), (.098, -.080, 1.990)], .030, "bone_ivory", "iron_grey", 8, 7, mirror=False)
            b = _sV((-.082, hy - .080, 1.775))
            h.add(sg_sweep, [b, b + _sV((-.024, -.018, .036)), b + _sV((-.036, -.022, .066)), b + _sV((-.036, -.021, .070))], [.030, .028, .025, .014], lambda i, j: "iron_grey" if i == 0 else "bone_ivory", 7)
            for a, z, o, f_, r in ((150, 1.80, .05, .22, .042), (-150, 1.80, .05, .22, .042), (180, 1.82, .06, .26, .046), (112, 1.79, .04, .19, .036), (-112, 1.79, .04, .19, .036)):
                h.lock(a, z, o, f_, r, "cloth_navy", .108, .02)
        else:
            h.horn([(.078, -.085, 1.775), (.128, -.110, 1.820), (.150, -.095, 1.885), (.122, -.075, 1.960)], .029, "bone_ivory", "iron_grey", 8, 7)
            k0 = _sV((0, hy + .030, 1.850))
            for dx, dy in ((0, 0), (.034, .012), (-.034, .012)):  # hair standing up as a flame
                h.add(sg_sweep, sg_curve([k0 + _sV((dx, dy, -.02)), k0 + _sV((dx * 1.3, dy + .02, .06)), k0 + _sV((dx * .8, dy + .05, .13 - abs(dx)))], 5), [.030, .040, .038, .028, .015, 0], "cloth_navy", 6, cap=False)
        h.done("head_oni_" + who)

    # ================================================================ lesser4: the crow
    h = SgHead("kar", {"iron_black": "434B5E", "cloth_navy": "566079", "iron_grey": "8C7F64", "ember": "FFB347", "blood_dark": "A3302A"})
    F = SgFace(.118, .132, hy, [(-26, 1.716, 16, .018, .016), (26, 1.716, 16, .018, .016)])
    h.lathe([(1.525, .070), (1.545, .096), (1.610, .118), (1.690, .124), (1.760, .114), (1.810, .084), (1.835, .040), (1.840, .004)], "iron_black", 16, 1.10)
    rows = []
    for t in (0, .25, .5, .75, .92):
        w = .056 * (1 - t) ** .75 + .004
        c = _sV((0, hy - .105 - .200 * t, 1.668 - .010 * t - .070 * t ** 2.6))
        rows.append([c + _sV((sin(_sR(a)) * w, 0, _sm.cos(_sR(a)) * w * (1.0 if _sm.cos(_sR(a)) > 0 else .72))) for a in range(0, 360, 36)])
    rows.append([_sV((0, hy - .300, 1.585))] * 10)
    h.add(sg_grid, rows, lambda r, c: "iron_grey" if r > 0 or True else None, closed=True, hint=lambda p: p - _sV((0, min(p.y + .02, hy - .1), 1.668 - .070 * max(0, (hy - .105 - p.y) / .2) ** 2.6)))
    for sg in (1, -1):
        h.add(sg_sweep, sg_curve([_sV((sg * .050, hy - .128, 1.652)), _sV((sg * .034, hy - .200, 1.644)), _sV((sg * .012, hy - .270, 1.612))], 6), [.003, .005, .005, .005, .004, .003, .002], "shadow", 4)
        h.add(lambda nm: F.lens(nm, sg * 18, sg * 50, lambda u: 1.700 - .006 * arc(u) + .008 * u, lambda u: 1.702 + .010 * u + .024 * arc(u, .7), "shadow", .004, 6))
        h.add(sg_ball, F.at(sg * 33, 1.712, .000), .013, "ember", 8, 5)
        h.add(lambda nm: F.brush(nm, [(sg * 10, 1.712), (sg * 30, 1.740), (sg * 54, 1.744)], [.008, .015, .006], "cloth_navy", .002, 5))
        for a, z, o, f_, r in ((70, 1.80, .034, .19, .036), (100, 1.81, .050, .24, .040), (132, 1.81, .056, .27, .042)):
            h.lock(sg * a, z, o, f_, r, "cloth_navy", .108, .012, sg * 8, flat=.45)
    h.lock(180, 1.81, .060, .29, .046, "cloth_navy", .108, .012, 0, flat=.45)
    for a, L in ((0, .15), (-24, .12), (24, .12)):  # a crest of three broad feathers, swept back
        b = _sV((sin(_sR(a)) * .03, hy - .04, 1.825)); d = _sV((sin(_sR(a)) * .5, .75, .62)).normalized()
        h.add(sg_sweep, sg_curve([b, b + d * L * .5 + _sV((0, 0, .02)), b + d * L * 1.1], 5), [.018, .026, .030, .027, .017, 0], "iron_black", 6, flat=.5, cap=False)
    # a small round cap tied on the brow, as mountain monks wear
    h.add(sg_ball, _sV((0, hy - .118, 1.796)), .028, "blood_dark", 10, 5, (1, .8, 1))
    h.done("head_karasu_lesser4")

    # ================================================================ the soldier's wide iron hat with a cloth neck guard
    h = SgHead("ash", {"iron_dark": "4B5468", "iron_grey": "8D8471", "robe_charcoal": "3A3C49", "skin": "9A7A66", "ember": "E8E2D0", "blood_dark": "A3302A"})
    h.lining(.092)
    B = SgFace(.104, .120, hy, [(0, 1.655, 8, .022, .024), (-22, 1.700, 18, .012, .010), (22, 1.700, 18, .012, .010)])
    h.add(lambda nm: B.sheet(nm, -90, 90, lambda a: 1.630, lambda a: 1.790, "skin", 12, 7))
    M = SgFace(.112, .130, hy, [(0, 1.640, 11, .020, .020), (0, 1.550, 26, .020, .018)])
    h.add(lambda nm: M.sheet(nm, -88, 88, lambda a: 1.515 + .045 * (abs(a) / 88) ** 2, lambda a: 1.655 + .010 * sg_bump(a, 0, 14), "robe_charcoal", 14, 6))
    for sg in (1, -1):
        h.add(lambda nm: B.lens(nm, sg * 10, sg * 34, lambda u: 1.680 + .006 * u - .004 * arc(u), lambda u: 1.682 + .008 * u + .011 * arc(u, .8), "shadow", .004, 5))
        h.add(lambda nm: B.lens(nm, sg * 15, sg * 29, lambda u: 1.6825 + .004 * u, lambda u: 1.683 + .005 * u + .006 * arc(u), "ember", .008, 3))
        h.add(lambda nm: B.brush(nm, [(sg * 6, 1.698), (sg * 22, 1.712), (sg * 40, 1.712)], [.006, .009, .003], "shadow", .002, 4))
    h.lathe([(1.722, .100), (1.712, .236), (1.720, .246), (1.732, .238), (1.768, .176), (1.812, .108), (1.846, .052), (1.858, .004)],
            lambda r, c: "shadow" if r == 0 else "iron_grey" if r in (1, 2) else "iron_dark", 22, 1.0)
    h.add(sg_ball, _sV((0, hy, 1.856)), .020, "iron_grey", 8, 4)
    h.ring((0, -.192, 1.782), .026, .009, "blood_dark", n=10, face=(0, -.7, .7))
    cl_ = lambda o: [[h.p(a, r_ + o + .006 * _sm.cos(_sR(a * 7)) * t, 1.722 - .185 * t, 1.08) for a in np.linspace(70, 290, 23)] for t, r_ in ((0, .128), (.35, .138), (.7, .150), (1, .160))]
    f_, b_ = cl_(0), cl_(-.010)
    h.add(sg_grid, f_ + b_[::-1], lambda r, c: "iron_grey" if r in (2, 3, 4) else "robe_charcoal", hint=None)
    h.done("head_ashigaru")


_oni_foe_heads()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
