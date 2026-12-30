"""The other bosses' heads (batch 12), each with one accent: the furnace keeper, the fox duelist, the ghost bride, the
skeleton shogun, the drowned emperor, the cookhouse bull, the blindfolded champion and the two of the choir."""


def _oni_boss_heads():
    sin, pi = _sm.sin, _sm.pi
    hy = SG_HC.y
    arc = lambda u, k=1.0: sin(pi * u) ** k

    # ================================================================ guardian1 Warden: a round iron lantern for a helmet
    h = SgHead("fur", {"iron_black": "3E424B", "iron_dark": "6A6460", "ember": "FFB347", "iron_grey": "8B7B66"})
    h.lathe([(1.53, 0.040), (1.54, 0.088), (1.60, 0.112), (1.67, 0.122), (1.74, 0.114), (1.79, 0.090), (1.80, 0.04)], "ember", 16)
    for k in range(10):
        a = 18 + 36 * k
        h.add(sg_sweep, sg_curve([h.p(a, r, z) for r, z in ((0.100, 1.525), (0.146, 1.590), (0.158, 1.665), (0.146, 1.745), (0.105, 1.800))], 6),
              0.0135, "iron_black", 6, up=lambda p: _sV((p.x, p.y - hy, 0)))
    ringp = lambda z, r, t=0.013: [(z - t, r - t * .6), (z - t * .7, r + t * .8), (z + t * .7, r + t * .8), (z + t, r - t * .6)]
    h.lathe([(1.505, 0.088), (1.510, 0.122), (1.535, 0.128), (1.552, 0.112), (1.55, 0.09)], "iron_dark", 18)
    h.lathe(ringp(1.612, 0.150), "iron_grey", 20)
    # the roof: a stone lantern's, its eaves turned up
    eave = lambda a, i: 1 + (0.09 * max(0, _sm.cos(_sR(a * 6))) ** 2 if i in (1, 2, 3) else 0)
    h.lathe([(1.782, 0.100), (1.786, 0.176), (1.800, 0.192), (1.812, 0.178), (1.832, 0.130), (1.862, 0.092), (1.880, 0.084), (1.884, 0.02)],
            lambda r, c: "iron_grey" if r in (1, 2) else "iron_black", 24, wob=eave)
    for x, y, zt in ((0, -0.030, 1.985), (0.052, 0.034, 1.955), (-0.052, 0.034, 1.955)):
        v0 = _sV((x, hy + y, 0))
        h.add(sg_sweep, [v0 + _sV((0, 0, z)) for z in (1.850, zt - 0.030, zt - 0.028, zt, zt + 0.001, zt - 0.02)],
              [0.034, 0.029, 0.040, 0.042, 0.028, 0.024], lambda i, j: "iron_grey" if i in (1, 2, 3) else ("ember" if i == 4 else "iron_black"), 10, up=_sV((0, -1, 0)))
    F = SgFace(0.158, 0.178, hy, [(0, 1.70, 16, 0.05, 0.010)])
    h.add(F.sheet if False else (lambda nm: F.sheet(nm, -66, 66, lambda a: 1.648 + 0.030 * (abs(a) / 66) ** 2, lambda a: 1.752 - 0.012 * (abs(a) / 66) ** 2, "iron_dark", 14, 4)))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 9, sg * 46, lambda u: 1.676 + 0.014 * u - 0.004 * arc(u), lambda u: 1.682 + 0.036 * u ** .8 * (1 - u ** 6) + 0.008 * u, "shadow", 0.004, 7))
        h.add(lambda nm: F.lens(nm, sg * 14, sg * 41, lambda u: 1.683 + 0.015 * u - 0.004 * arc(u), lambda u: 1.683 + 0.015 * u + 0.015 * arc(u, .8), "ember", 0.009, 6))
        h.add(lambda nm: F.brush(nm, [(sg * 2, 1.690), (sg * 20, 1.718), (sg * 44, 1.744), (sg * 64, 1.752)], [0.012, 0.019, 0.017, 0.008], "iron_black", 0.004, 6))
    h.done("head_oni_furnace")

    # ================================================================ guardian2 Duelist: a smooth white fox
    h = SgHead("fox", {"cloth_bone": "DCD3C0", "blood_dark": "C23A2C", "cloth_navy": "2E3446", "iron_grey": "8D8778"})
    h.lining(0.100)
    h.scalp("cloth_navy", 0.121, 1.60, 1.852, 1.757)
    F = SgFace(0.112, 0.124, hy, [(0, 1.612, 17, 0.030, 0.070), (0, 1.622, 9, 0.016, 0.020), (0, 1.665, 9, 0.030, 0.022), (-38, 1.640, 18, 0.028, 0.012), (38, 1.640, 18, 0.028, 0.012),
                                   (-24, 1.688, 13, 0.014, -0.008), (24, 1.688, 13, 0.014, -0.008), (0, 1.735, 40, 0.03, 0.010)])
    h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.548 + 0.085 * (abs(a) / 84) ** 1.7, lambda a: 1.768 - 0.050 * (abs(a) / 84) ** 2, "cloth_bone", 20, 13))
    h.add(sg_ball, F.at(0, 1.622, 0.000), 0.014, "shadow", 8, 5, (1.2, .8, .8))
    h.add(lambda nm: F.lens(nm, -30, 30, lambda u: 1.592 + 0.030 * abs(2 * u - 1) ** 1.6 - 0.005 * arc(u), lambda u: 1.592 + 0.030 * abs(2 * u - 1) ** 1.6 + 0.004 * arc(u), "shadow", 0.004, 12))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 11, sg * 42, lambda u: 1.678 + 0.026 * u - 0.008 * arc(u), lambda u: 1.680 + 0.030 * u + 0.010 * arc(u, .8), "shadow", 0.004, 7))
        h.add(lambda nm: F.brush(nm, [(sg * 10, 1.704), (sg * 26, 1.722), (sg * 46, 1.738)], [0.004, 0.011, 0.003], "blood_dark", 0.000, 5, flat=.5))
        for k, z in enumerate((1.640, 1.614)):
            h.add(lambda nm: F.brush(nm, [(sg * (40 - 4 * k), z), (sg * (56 - 4 * k), z + 0.010), (sg * (70 - 6 * k), z + 0.026)], [0.004, 0.009, 0.003], "blood_dark", 0.000, 4, flat=.5))
        # ears: broad, cupped, red inside
        b, t = _sV((sg * 0.068, hy - 0.030, 1.785)), _sV((sg * 0.108, hy - 0.026, 1.960))
        rows = []
        for q, w in ((0, .046), (.25, .047), (.5, .039), (.75, .024), (.93, .010)):
            c = b.lerp(t, q) + _sV((sg * 0.012 * sin(pi * q), 0, 0))
            rows.append([c + _sV((sin(_sR(a)) * w, -_sm.cos(_sR(a)) * w * (.42 if abs(a - 180) > 90 else .75) * (0.15 if a in (0,) else 1), 0)) for a in range(0, 360, 45)])
        rows.append([t] * 8)
        h.add(sg_grid, rows, lambda r, c: "blood_dark" if c in (7, 0) and r < 4 else "cloth_bone", closed=True, hint=lambda p: p - (b.lerp(t, min(max((p.z - b.z) / (t.z - b.z), 0), 1)) + _sV((sg * .006, .006, 0))))
    h.add(lambda nm: F.lens(nm, -5, 5, lambda u: 1.735 - 0.022 * arc(u, .7), lambda u: 1.735 + 0.026 * arc(u, .7), "blood_dark", 0.004, 6))
    # the topknot: tied high at the back, five fat locks
    k0 = _sV((0, hy + 0.070, 1.850))
    h.add(sg_ball, k0, 0.036, "blood_dark", 10, 6, (1, 1, .8))
    for i, (dx, r) in enumerate(((0, .040), (.045, .032), (-.045, .032), (.022, .030), (-.022, .030))):
        y = 0.018 * (i > 2)
        pts = [k0 + _sV((dx * .2, .010, .010)), k0 + _sV((dx * .8, .075 + y, .070)), k0 + _sV((dx * 1.5, .150 + y, .020)), k0 + _sV((dx * 2.0, .165 + y, -.120 - .05 * (i < 1))), k0 + _sV((dx * 1.6, .130 + y, -.250 - .06 * (i < 1)))]
        h.add(sg_sweep, sg_curve(pts, 8), [float(q) * r for q in np.interp(np.linspace(0, 1, 9), [0, .25, .6, .85, 1], [.6, 1, .9, .5, 0])], "cloth_navy", 6, flat=.75, up=_sV((1, 0, 0)), cap=False)
    h.done("head_kitsune_duelist")

    # ================================================================ guardian4 Widow: the horned bride
    h = SgHead("han", {"cloth_bone": "D9CDB6", "blood_dark": "A82A42", "cloth_navy": "2B2A3A", "iron_grey": "8C8172", "ember": "E8506A"})
    h.lining(0.098)
    h.scalp("cloth_navy", 0.122, 1.58, 1.866, 1.772)
    F = SgFace(0.106, 0.128, hy, [(0, 1.648, 8, 0.024, 0.026), (0, 1.672, 7, 0.020, 0.012), (-34, 1.648, 14, 0.016, 0.020), (34, 1.648, 14, 0.016, 0.020), (-20, 1.712, 18, 0.012, 0.014),
                                   (20, 1.712, 18, 0.012, 0.014), (-22, 1.684, 12, 0.012, -0.012), (22, 1.684, 12, 0.012, -0.012), (0, 1.553, 18, 0.018, 0.026)])
    h.add(lambda nm: F.sheet(nm, -76, 76, lambda a: 1.522 + 0.080 * (abs(a) / 76) ** 1.8, lambda a: 1.790, "cloth_bone", 18, 13))
    up_ = lambda u: 1.604 + 0.026 * abs(2 * u - 1) ** 1.8
    dn_ = lambda u: up_(u) - 0.036 * arc(u, .5)
    h.add(lambda nm: F.lens(nm, -44, 44, lambda u: dn_(u) - .009 * arc(u, .5), lambda u: up_(u) + .009 * arc(u, .5), "blood_dark", 0.003, 12))
    h.add(lambda nm: F.lens(nm, -40, 40, dn_, up_, "shadow", 0.006, 12))
    h.add(lambda nm: F.lens(nm, -30, 30, lambda u: up_(.12 + .76 * u) - .011, lambda u: up_(.12 + .76 * u) - .001, "cloth_bone", 0.009, 8))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 7, sg * 40, lambda u: 1.672 + 0.010 * u - 0.007 * arc(u), lambda u: 1.676 + 0.026 * arc(u, .8) + 0.014 * u, "shadow", 0.004, 7))
        h.add(lambda nm: F.lens(nm, sg * 15, sg * 32, lambda u: 1.678 + 0.006 * u - 0.003 * arc(u), lambda u: 1.679 + 0.006 * u + 0.013 * arc(u, .7), "ember", 0.009, 5))
        h.add(lambda nm: F.brush(nm, [(sg * 3, 1.690), (sg * 14, 1.722), (sg * 32, 1.732), (sg * 48, 1.716)], [0.010, 0.015, 0.012, 0.004], "cloth_bone", 0.002, 6))
        h.add(sg_sweep, sg_curve([F.at(sg * 22, up_(.75) + .002, .000), F.at(sg * 23, 1.592, .012), F.at(sg * 21, 1.570, .010)], 3), [.010, .010, .007, 0], "cloth_bone", 6, cap=False)
        for an, z0, out, fall, r, sw in ((60, 1.800, .030, .470, .036, 6), (84, 1.790, .052, .530, .043, -16), (112, 1.785, .050, .480, .046, 8)):
            h.lock(sg * an, z0, out, fall, r, "cloth_navy", .100, .012, sg * sw, n=8, tip=(1.5 if an == 84 else .9))
    h.lock(180, 1.80, .045, .560, .062, "cloth_navy", .100, .005, 0, n=8)
    h.horn([(.052, -.095, 1.775), (.072, -.118, 1.835), (.112, -.104, 1.905), (.128, -.070, 1.985)], .023, "cloth_bone", "blood_dark", 7, 7)
    pts = [_sV((.215 * sin(_sR(a)), hy + .135, 1.800 - .215 * _sm.cos(_sR(a)))) for a in range(-128, 129, 16)]
    h.add(sg_sweep, pts, [float(x) for x in .030 * np.sin(np.linspace(0, pi, 17)) ** .8], "iron_grey", 6, up=_sV((0, 1, 0)), flat=.4, cap=False)
    h.done("head_hannya_widow")

    # ================================================================ guardian5 Regent: the skeleton shogun
    h = SgHead("reg", {"iron_dark": "4B4458", "iron_grey": "857B6C", "bone_ivory": "D6CBB0", "ember": "E3AE45"})
    h.lining(0.100)
    h.kabuto("iron_dark", "iron_grey", 0.140, 0.156, 1.732, 1.900, 10, 0.046, 0.140, 0.150, 4)
    F = SgFace(0.106, 0.124, hy, [(0, 1.650, 8, 0.016, 0.006), (-40, 1.640, 13, 0.018, 0.022), (40, 1.640, 13, 0.018, 0.022), (-56, 1.590, 14, 0.030, -0.014), (56, 1.590, 14, 0.030, -0.014),
                                   (0, 1.598, 26, 0.018, 0.020), (0, 1.545, 20, 0.014, 0.020), (0, 1.715, 40, 0.012, 0.014)])
    h.add(lambda nm: F.sheet(nm, -78, 78, lambda a: 1.528 + 0.060 * (abs(a) / 78) ** 2, lambda a: 1.742, "bone_ivory", 18, 12))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 8, sg * 40, lambda u: 1.683 - 0.030 * arc(u, .5) + .004 * u, lambda u: 1.683 + 0.017 * arc(u, .5) + .010 * u, "shadow", 0.005, 7))
        h.add(sg_ball, F.at(sg * 23, 1.678, 0.004), 0.0105, "ember", 7, 4)
        h.add(lambda nm: F.lens(nm, sg * 1.5, sg * 8, lambda u: 1.636 + .002 * u, lambda u: 1.660 - 0.018 * u, "shadow", 0.005, 2))
        h.add(lambda nm: F.lens(nm, sg * 46, sg * 64, lambda u: 1.598 - .020 * arc(u, .6), lambda u: 1.606 + .010 * arc(u, .6), "shadow", 0.004, 4))
    h.add(lambda nm: F.lens(nm, -38, 38, lambda u: 1.576 + .010 * abs(2 * u - 1) ** 2 - .006 * arc(u), lambda u: 1.614 + .006 * abs(2 * u - 1) ** 2, "shadow", 0.004, 10))
    for k in range(6):
        a = -27.5 + 11 * k
        for z0, z1 in ((1.5965, 1.612), (1.578, 1.5925)):
            h.add(lambda nm: F.lens(nm, a - 4.6, a + 4.6, lambda u: z0 + .000012 * a * a, lambda u: z1 + .000010 * a * a, "bone_ivory", 0.009, 2))
    # the sun: a disc with a ring of short round rays, standing on the brow
    sc_ = _sV((0, hy - 0.186, 1.862))
    disc = [[sc_ + _sV((sin(2 * pi * j / 22) * r, y, _sm.cos(2 * pi * j / 22) * r)) for j in range(22)] for y, r in ((-.016, .002), (-.014, .050), (-.018, .056), (-.018, .070), (-.004, .078), (.010, .072), (.012, .002))]
    h.add(sg_grid, disc, lambda r_, c: "iron_grey" if r_ in (2, 3, 4) else "ember", closed=True, hint=lambda p: p - sc_)
    h.horn([(.030, -.176, 1.772), (.085, -.190, 1.800), (.118, -.190, 1.870), (.112, -.186, 1.965)], .021, "iron_grey", None, 8, 6)
    h.add(sg_sweep, [_sV((0, hy - .150, 1.745)), _sV((0, hy - .176, 1.790)), sc_ + _sV((0, .004, -.040))], .016, "iron_grey", 7)
    h.done("head_shogun_regent")

    # ================================================================ king: the drowned emperor
    h = SgHead("emp", {"iron_black": "3B4550", "iron_grey": "7F8878", "bone_ivory": "C3BCA6", "verdigris": "4F8578", "ember": "3FE0B0"})
    h.lining(0.112, 1.77)
    h.lathe([(1.722, .118), (1.716, .140), (1.746, .142), (1.752, .122), (1.810, .118), (1.870, .112), (1.920, .100), (1.955, .078), (1.972, .044), (1.976, .004)],
            lambda r, c: "iron_grey" if r < 3 else "iron_black", 18)
    for v in h.o[-1].data.vertices:  # tall, and leaning back as a court cap does
        t = max(0, v.co.z - 1.752)
        v.co.y += .9 * t ** 1.5
        v.co.z += .22 * t
    rows = [[_sV((x * w, hy - .148 + .020 * abs(x) ** 2 + dy, z)) for x in (-1, -.5, 0, .5, 1)] for z, w, dy in ((1.745, .040, 0), (1.80, .052, -.006), (1.86, .050, .006), (1.905, .032, .022))]
    for dy, sgn in ((0, -1), (.020, 1)):
        h.add(sg_grid, [[p + _sV((0, dy, 0)) for p in r] for r in rows], "verdigris", hint=lambda p: _sV((0, sgn, 0)))
    edge = [r[0] for r in rows] + [rows[-1][2]] + [r[-1] for r in rows[::-1]]
    h.add(sg_sweep, [p + _sV((0, .010, 0)) for p in edge], .013, "iron_grey", 6, up=_sV((0, -1, 0)))
    h.ring((0, -.162, 1.828), .030, .009, "ember", n=12)
    h.horn([(.108, -.010, 1.790), (.180, .000, 1.830), (.245, -.010, 1.905), (.262, -.030, 1.990), (.235, -.040, 2.065)], .030, "bone_ivory", "verdigris", 9, 7)
    h.horn([(.195, -.004, 1.842), (.200, -.040, 1.905), (.180, -.070, 1.965)], .020, "bone_ivory", None, 5, 6)
    h.horn([(.245, -.012, 1.910), (.300, -.020, 1.945), (.330, -.040, 1.995)], .019, "bone_ivory", None, 5, 6)
    F = SgFace(0.108, 0.128, hy, [(0, 1.640, 9, 0.020, 0.024), (-36, 1.625, 16, 0.020, 0.016), (36, 1.625, 16, 0.020, 0.016), (0, 1.550, 24, 0.020, 0.026)])
    h.add(lambda nm: F.sheet(nm, -80, 80, lambda a: 1.522 + 0.060 * (abs(a) / 80) ** 2, lambda a: 1.664 + 0.012 * (abs(a) / 80) ** 2 + 0.010 * sg_bump(a, 0, 12), "bone_ivory", 18, 9))
    h.add(lambda nm: F.lens(nm, -30, 30, lambda u: 1.586 + .008 * arc(u), lambda u: 1.586 + .018 * arc(u, .8), "shadow", 0.004, 8))
    B = SgFace(0.104, 0.118, hy, [])
    h.add(lambda nm: B.sheet(nm, -80, 80, lambda a: 1.650, lambda a: 1.728, "shadow", 12, 2))
    for sg in (1, -1):
        h.add(lambda nm: B.lens(nm, sg * 12, sg * 40, lambda u: 1.684 + .010 * u - .003 * arc(u), lambda u: 1.685 + .012 * u + .013 * arc(u, .8), "ember", 0.006, 6))
        h.add(lambda nm: F.brush(nm, [(sg * 6, 1.612), (sg * 24, 1.604), (sg * 42, 1.590), (sg * 54, 1.600)], [.006, .011, .009, .0], "iron_grey", .002, 6))
    h.add(sg_studs, [(F.at(a, z, .002), F.nrm(a)) for a, z in ((52, 1.634), (62, 1.612), (-56, 1.625), (-48, 1.606), (66, 1.640))], .013, .010, "verdigris")
    h.done("head_emperor_king")

    # ================================================================ gaz: the cookhouse bull
    h = SgHead("gaz", {"skin": "9A6A52", "leather": "4A3A34", "iron_dark": "5C5A5E", "bone_ivory": "CDBD9C", "ember": "FFB347", "cloth_navy": "2C2B33"})
    h.lining(0.092)
    B = SgFace(0.106, 0.122, hy, [(-22, 1.708, 18, .012, .016), (22, 1.708, 18, .012, .016), (-22, 1.684, 12, .011, -.008), (22, 1.684, 12, .011, -.008), (0, 1.665, 8, .03, .012)])
    h.add(lambda nm: B.sheet(nm, -100, 100, lambda a: 1.620, lambda a: 1.775, "skin", 16, 8))
    h.scalp("cloth_navy", .124, 1.60, 1.855, 1.766)
    F = SgFace(0.114, 0.134, hy, [(0, 1.612, 20, .026, .042), (-34, 1.625, 16, .022, .018), (34, 1.625, 16, .022, .018), (0, 1.545, 26, .020, .026)])
    h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.518 + .060 * (abs(a) / 84) ** 2, lambda a: 1.640 + .030 * (abs(a) / 84) + .022 * sg_bump(a, 0, 12), "iron_dark", 18, 9))
    h.add(lambda nm: F.brush(nm, [(-83, 1.668), (-45, 1.655), (0, 1.660), (45, 1.655), (83, 1.668)], [.011] * 5, "bone_ivory", .000, 14))
    h.add(lambda nm: F.lens(nm, -34, 34, lambda u: 1.572 - .026 * arc(u, .5) + .010 * abs(2 * u - 1) ** 2, lambda u: 1.580 + .010 * abs(2 * u - 1) ** 2, "shadow", .004, 10))
    for k in range(5):
        a = -20 + 10 * k
        h.add(lambda nm: F.lens(nm, a - 4, a + 4, lambda u: 1.560, lambda u: 1.580, "bone_ivory", .009, 2))
    for sg in (1, -1):
        h.add(lambda nm: F.lens(nm, sg * 5, sg * 15, lambda u: 1.608 + .004 * u, lambda u: 1.614 + .012 * arc(u, .6) + .004 * u, "shadow", .004, 4))
        h.add(lambda nm: B.lens(nm, sg * 8, sg * 38, lambda u: 1.676 + .012 * u - .006 * arc(u), lambda u: 1.682 + .016 * u + .020 * arc(u, .8), "shadow", .004, 6))
        h.add(lambda nm: B.lens(nm, sg * 13, sg * 33, lambda u: 1.681 + .012 * u - .005 * arc(u), lambda u: 1.681 + .012 * u + .013 * arc(u, .8), "ember", .010, 5))
        h.add(lambda nm: B.brush(nm, [(sg * 5, 1.704), (sg * 22, 1.728), (sg * 46, 1.744)], [.010, .015, .005], "cloth_navy", .004, 5))
    nc = F.at(0, 1.600, .012)
    h.add(sg_sweep, [nc + _sV((.026 * sin(_sR(a)), -.004, -.012 - .026 * _sm.cos(_sR(a)))) for a in range(-140, 141, 28)], .0075, "ember", 6, up=_sV((0, -1, 0)))
    h.horn([(.092, -.020, 1.740), (.180, -.030, 1.748), (.258, -.050, 1.790), (.285, -.080, 1.875), (.262, -.100, 1.950)], .046, "bone_ivory", "leather", 9, 8)
    k0 = _sV((0, hy + .040, 1.868))
    h.add(sg_ball, k0, .032, "leather", 10, 5, (1, 1, .8))
    for dx, r in ((0, .036), (.030, .028), (-.030, .028)):
        h.add(sg_sweep, sg_curve([k0, k0 + _sV((dx, .015, .065)), k0 + _sV((dx * 2, .085, .080)), k0 + _sV((dx * 2.2, .150, .010))], 6), [.6 * r, .95 * r, r, r, .85 * r, .5 * r, 0], "cloth_navy", 6, cap=False)
    h.done("head_oni_gaz")

    # ================================================================ jamsheed: the wandering champion
    h = SgHead("jam", {"skin": "A89B92", "blood_dark": "B02E2A", "iron_dark": "55525E", "iron_grey": "8B8890", "bone_ivory": "D2C6AE", "cloth_navy": "33303C"})
    h.lining(0.090)
    B = SgFace(0.108, 0.124, hy, [(0, 1.652, 9, .022, .028), (0, 1.680, 8, .022, .010), (-36, 1.645, 15, .018, .014), (36, 1.645, 15, .018, .014), (0, 1.550, 26, .020, .022)])
    h.add(lambda nm: B.sheet(nm, -84, 84, lambda a: 1.525 + .060 * (abs(a) / 84) ** 2, lambda a: 1.766, "skin", 16, 11))
    h.scalp("cloth_navy", .121, 1.60, 1.850, 1.757)
    band = SgFace(0.120, 0.136, hy, [(0, 1.67, 13, .05, .020)])
    g_ = [[band.at(a, 1.688 + dz + .010 * _sm.cos(_sR(a)) * -1, o) for a in range(0, 360, 20)] for dz, o in ((-.030, -.012), (-.029, .002), (0, .006), (.029, .002), (.030, -.012))]
    h.add(sg_grid, g_, "blood_dark", closed=True, hint=lambda p: p - _sV((0, hy, p.z)))
    kn = _sV((0, hy + .142, 1.698))
    h.add(sg_ball, kn, .028, "blood_dark", 8, 5)
    for sg in (1, -1):
        h.add(sg_sweep, sg_curve([kn, kn + _sV((sg * .035, .050, .000)), kn + _sV((sg * .060, .085, -.090)), kn + _sV((sg * .050, .080, -.200))], 6), [.012, .020, .026, .028, .028, .026, .018], "blood_dark", 6, flat=.42, up=_sV((0, 1, 0)))
        h.add(lambda nm: B.brush(nm, [(sg * 2, 1.622), (sg * 20, 1.618), (sg * 40, 1.592), (sg * 48, 1.560)], [.010, .018, .016, .0], "iron_grey", .004, 6))
        h.horn([(sg * .062, -.090, 1.790), (sg * .078, -.110, 1.835), (sg * .100, -.100, 1.890)], .024, "bone_ivory", None, 5, 7, mirror=False)
        for an, z0, out, fall, r, sw in ((38, 1.805, .050, .110, .030, 30), (64, 1.810, .066, .220, .038, 14), (92, 1.800, .078, .270, .042, 10), (122, 1.790, .082, .300, .044, 6), (152, 1.780, .078, .320, .044, 4)):
            h.lock(sg * an, z0, out, fall, r, "cloth_navy", .102, .030, sg * sw)
        for an, z0, out, fall, r in ((64, 1.615, .020, .110, .026), (40, 1.590, .030, .130, .030)):
            h.lock(sg * an, z0, out, fall, r, "iron_dark", .098, .000, -sg * 8, tip=1.1)
    h.lock(180, 1.80, .085, .330, .048, "cloth_navy", .102, .030, 0)
    for an, r, fall, m_ in ((0, .036, .165, "iron_grey"), (20, .030, .150, "iron_dark"), (-20, .030, .150, "iron_dark")):
        h.lock(an, 1.580, .030, fall, r, m_, .104, -.004, 0, tip=1.2)
    h.add(lambda nm: B.lens(nm, -18, 18, lambda u: 1.594 - .004 * arc(u), lambda u: 1.596 + .006 * arc(u), "shadow", .012, 6))
    h.done("head_ronin_jamsheed")

    # ================================================================ the choir: smooth masks with no face, under tall soft hoods
    for who, cols, peak, wide in (("abbess", {"robe_charcoal": "3A4A50", "cloth_slate": "6C8480", "cloth_bone": "DAD4C4", "ember": "3FE0B0"}, (.050, 1.975), .150),
                                  ("precentor", {"robe_charcoal": "4A4048", "cloth_slate": "8B7D66", "cloth_bone": "DAD4C4", "blood_dark": "B02A3C"}, (.110, 2.020), .152)):
        h = SgHead("ch" + who[0], cols)
        ac = "ember" if who == "abbess" else "blood_dark"
        h.lining(.098)
        h.hood("robe_charcoal", "cloth_slate", peak, wide, 58, 1.500, .004)
        F = SgFace(.104, .130, hy, [(0, 1.66, 34, .07, .010)])
        h.add(lambda nm: F.sheet(nm, -80, 80, lambda a: 1.528 + .075 * (abs(a) / 80) ** 2, lambda a: 1.800 - .040 * (abs(a) / 80) ** 2, "cloth_bone", 16, 9))
        if who == "abbess":
            h.ring((0, -.146, 1.705), .034, .009, "ember", n=12)
            for sg in (1, -1):
                h.add(lambda nm: F.brush(nm, [(sg * 14, 1.652), (sg * 26, 1.642), (sg * 40, 1.652)], [.002, .006, .002], "shadow", .000, 5, 4))
        else:
            h.add(lambda nm: F.lens(nm, -6, 6, lambda u: 1.690 - .120 * arc(u, .6), lambda u: 1.690 + .070 * arc(u, .6), ac, .004, 6))
            for sg in (1, -1):
                h.add(lambda nm: F.brush(nm, [(sg * 18, 1.672), (sg * 30, 1.662), (sg * 44, 1.644)], [.003, .007, .002], "shadow", .000, 5, 4))
        # a collar of big round beads, one in the accent
        for k in range(-3, 4):
            h.add(sg_ball, h.p(k * 17, .150 - .004 * abs(k), 1.506 + .003 * k * k, 1.15), .019, ac if k == 0 else "cloth_slate", 8, 5)
        h.done("head_choir_" + who)


_oni_boss_heads()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
