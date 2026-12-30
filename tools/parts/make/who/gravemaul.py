"""guardian3 Gravemaul: a mountain oni in samurai armour of grave stone and bone. The ember in his eyes is the one accent.
Outline first: thick ox horns from a ribbed war helmet, a pale snarling mask with two tusks, round shoulder shields as big
as his head, a shrine rope as thick as an arm round his waist."""


def _oni_gravemaul():
    T = "og_"
    ST, TR, BN, CL, CO = "iron_dark", "iron_grey", "bone_ivory", "robe_charcoal", "leather"
    sg_paint({ST: "63666B", TR: "978B75", BN: "D3C4A0", CL: "363B4B", CO: "4A3F38", "ember": "FF7A1F", "shadow": "121317",
              "cloth_soot": "4B4A4C"})
    V, R = _sV, _sR
    hy = SG_HC.y
    head = []
    HD = lambda o: head.append(_civ_rigid(o, "head"))

    # ================================================================ head_oni_gravemaul
    rx, ry, zr, zt = 0.138, 0.156, 1.728, 1.905
    def bowl(an, t, off=0.0):  # t 0 rim .. 1 crown
        k = _sm.cos(t * _sm.pi / 2) ** 0.80
        return V((_sm.sin(an) * (rx + off) * k, hy - _sm.cos(an) * (ry + off) * k, zr + (zt - zr) * _sm.sin(t * _sm.pi / 2) + off * t))
    angs = [a + d for a in range(0, 360, 36) for d in (-3.5, 3.5, 18)]  # ten ribs, each a narrow dark column
    rows = [[bowl(R(a), t, o + (0.006 if i % 3 == 2 and t > 0.14 else 0)) for i, a in enumerate(angs)] for t, o in
            ((0.0, -0.012), (0.0, 0.012), (0.13, 0.013), (0.15, 0.0), (0.45, 0), (0.74, 0), (0.95, 0))]
    HD(sg_grid(T + "bowl", rows, lambda r, c: TR if r < 3 else ("shadow" if c % 3 == 0 else ST), closed=True, hint=lambda p: p - V((0, hy, 1.74))))
    HD(sg_ball(T + "knob", V((0, hy, zt - 0.006)), 0.034, TR, 10, 4, (1, 1, 0.8)))
    # inside: a dark lining from the chin to the bowl
    lin_ = [[V((_sm.sin(R(a)) * w, hy + 0.004 - _sm.cos(R(a)) * w * 1.08, z)) for a in range(0, 360, 36)]
            for z, w in ((1.535, 0.070), (1.60, 0.094), (1.69, 0.108), (1.76, 0.112))]
    HD(sg_grid(T + "lining", lin_, "shadow", closed=True, hint=lambda p: p - V((0, hy, p.z))))
    pk = []
    for t, o, dz in ((0, 0.000, 0.016), (0.5, 0.026, 0.010), (1, 0.044, -0.002), (1.05, 0.043, -0.012), (0.5, 0.0, -0.004)):
        pk.append([V((_sm.sin(R(a)) * (rx + o * _sm.cos(R(a) * 0.9) ** 0.5), hy - _sm.cos(R(a)) * (ry + o), zr + dz + 0.012 * (a / 70) ** 2))
                   for a in range(-70, 71, 14)])
    HD(sg_grid(T + "peak", pk, lambda r, c: ("shadow" if r == 3 else TR if r == 2 else ST),
               hint=lambda p: V((0, -0.3, 1)) if p.z > zr - 0.003 else V((0, 0, -1))))

    def nape(s, u):
        an = R(68 + 224 * u)
        fl = 0.010 + 0.092 * s ** 0.85
        return (V((_sm.sin(an) * (rx + fl), hy - _sm.cos(an) * (ry + fl * 0.8), zr + 0.012 - 0.176 * s + 0.030 * s * abs(2 * u - 1) ** 3)),
                V((_sm.sin(an), -_sm.cos(an), 0.45)).normalized())
    HD(sg_plates(T + "nape", nape, 4, 11, ST, TR, lift=0.010, edge=0.22))
    for sg in (1, -1):
        fl_ = []  # turned-back flap: a thick curled tab
        for i in range(5):
            t = i / 4
            a = R(72 - 34 * _sm.sin(t * 1.35))
            o = 0.016 + 0.070 * t
            c_ = V((sg * _sm.sin(a) * (rx + o), hy - _sm.cos(a) * (ry + o * 0.35), 1.700 + 0.012 * t))
            w = 0.036 * (1 - 0.35 * t ** 2)
            fl_.append([c_ + V((0, 0, w * q)) + V((sg * 0.3, -1, 0)).normalized() * d for q, d in
                        ((-1, 0), (-0.75, 0.008), (0.75, 0.008), (1, 0), (0.75, -0.008), (-0.75, -0.008))])
        fc = [sum(row, V()) / 6 for row in fl_]
        HD(sg_grid(T + f"flap{sg}", fl_ + [[fc[-1]] * 6], lambda r, c: TR if r >= 3 or c in (0, 2, 3, 5) else ST, closed=True,
                   hint=lambda p: p - min(fc, key=lambda q: (q - p).length)))
        pts = [V((sg * 0.085, hy - 0.075, 1.782)), V((sg * 0.170, hy - 0.105, 1.797)), V((sg * 0.243, hy - 0.105, 1.848)),
               V((sg * 0.262, hy - 0.095, 1.925)), V((sg * 0.222, hy - 0.100, 1.998))]
        HD(sg_sweep(T + f"horn{sg}", sg_curve(pts, 9), [0.043, 0.047, 0.041, 0.039, 0.036, 0.032, 0.027, 0.021, 0.013, 0.0],
                    lambda i, j: TR if i < 2 else BN, 8, cap=False))

    # ---- the mask: broad cheeks, a short flat nose, a snarl with tusks
    F = SgFace(0.114, 0.138, hy, [
        (0, 1.650, 10, 0.020, 0.030), (0, 1.678, 8, 0.024, 0.014), (-11, 1.640, 6, 0.011, 0.014), (11, 1.640, 6, 0.011, 0.014),
        (-38, 1.642, 17, 0.022, 0.022), (38, 1.642, 17, 0.022, 0.022), (-22, 1.706, 22, 0.012, 0.016), (22, 1.706, 22, 0.012, 0.016),
        (-23, 1.676, 12, 0.012, -0.010), (23, 1.676, 12, 0.012, -0.010), (0, 1.545, 26, 0.022, 0.030), (0, 1.592, 30, 0.012, -0.004)])
    zlo = lambda an: 1.520 + 0.060 * (abs(an) / 78) ** 2.2
    sheet = F.sheet(T + "mask", -78, 78, zlo, lambda an: 1.738, BN, 18, 12)
    HD(sheet)
    for sg in (1, -1):
        HD(F.lens(T + f"sock{sg}", sg * 6, sg * 44, lambda u: 1.662 + 0.012 * u - 0.008 * _sm.sin(_sm.pi * u),
                  lambda u: 1.668 + 0.040 * u ** 0.8 * (1 - u ** 5) + 0.012 * u, "shadow", 0.005, 7))
        HD(F.lens(T + f"eye{sg}", sg * 11, sg * 37, lambda u: 1.668 + 0.013 * u - 0.006 * _sm.sin(_sm.pi * u),
                  lambda u: 1.668 + 0.013 * u + 0.012 * _sm.sin(_sm.pi * u) ** 0.8, "ember", 0.010, 6))
        HD(F.brush(T + f"brow{sg}", [(sg * 3, 1.680), (sg * 17, 1.699), (sg * 36, 1.722), (sg * 56, 1.736)],
                   [0.013, 0.019, 0.017, 0.006], TR, 0.004, 6, 6))
        HD(F.brush(T + f"fold{sg}", [(sg * 13, 1.640), (sg * 31, 1.624), (sg * 43, 1.592), (sg * 40, 1.560)],
                   [0.004, 0.007, 0.007, 0.003], "shadow", 0.003, 5, 4))
        HD(sg_sweep(T + f"tusk{sg}", sg_curve([F.at(sg * 27, 1.560, -0.004), F.at(sg * 30, 1.588, 0.016), F.at(sg * 29, 1.616, 0.022), F.at(sg * 25, 1.640, 0.018)], 5),
                    [0.016, 0.016, 0.015, 0.012, 0.008, 0.0], TR, 7, cap=False))
    HD(F.lens(T + "mouth", -36, 36, lambda u: 1.606 - 0.040 * _sm.sin(_sm.pi * u) ** 0.55 - 0.004 * abs(2 * u - 1),
              lambda u: 1.606 + 0.012 * _sm.sin(_sm.pi * u) ** 0.7 - 0.004, "shadow", 0.005, 10))
    for k in range(4):
        a_ = -13.5 + 9 * k
        HD(F.lens(T + f"tooth{k}", a_ - 3.7, a_ + 3.7, lambda u: 1.594 - 0.004 * _sm.sin(_sm.pi * u), lambda u: 1.612, BN, 0.009, 2))

    # ================================================================ shoulders
    sh = {}
    for s_, sg in (("l", 1), ("r", -1)):
        def sode(s, u, sg=sg):
            an = R(-100 + 200 * u)
            x = 0.190 + 0.226 * s
            w = 0.142 + 0.030 * _sm.sin(_sm.pi * (0.25 + 0.6 * s))
            h = 0.112 + 0.024 * _sm.sin(_sm.pi * (0.30 + 0.5 * s)) + 0.016 * s
            ca, sa = _sm.cos(an), _sm.sin(an)
            q = V((sg * x, 0.065 + w * abs(sa) ** 0.85 * (1 if sa > 0 else -1), 1.441 + h * (abs(ca) ** 0.85 * (1 if ca > 0 else -1))))
            return q, V((0.22 * sg, sa, ca)).normalized()
        pl = sg_plates(T + f"sode_{s_}", sode, 5, 8, ST, TR, lift=0.013, edge=0.22)
        rows = []
        for t in (0.0, 0.35, 0.72, 1.0):  # the round cap over the joint, tucked under nothing: it meets the first plate
            row = []
            for c in range(9):
                p, n_ = sode(0.0, c / 8)
                p0 = V((sg * 0.128, 0.065 + (p.y - 0.065) * 0.35, 1.441 + 0.070))
                row.append(p0.lerp(p, t) + V((0, 0, 1)) * 0.040 * _sm.sin(_sm.pi * t) * max(n_.z, 0) + n_ * 0.013 * t)
            rows.append(row)
        rows.append([q - V((0, 0, 0.010)) - sode(0, c / 8)[1] * 0.012 for c, q in enumerate(rows[-1])])
        cap = sg_grid(T + f"cap_{s_}", rows, lambda r, c: ("shadow" if r == 3 else TR if r == 2 else ST),
                      hint=lambda p, sg=sg: p - V((sg * 0.20, 0.065, 1.40)))
        kn = []
        for k in range(1, 5):
            for u in (0.24, 0.5, 0.76):
                p, n_ = sode((k + 0.34) / 5, u)
                kn.append((p + n_ * 0.006, n_))
        cords = sg_studs(T + f"cords_{s_}", kn, 0.015, 0.012, CO)
        sh[s_] = [_civ_rigid(o, f"upperarm.{s_}") for o in (pl, cap, cords)]

    # ================================================================ torso_oni_do
    base = _civ_dec(shell(T + "shirt", _civ_faces("torso", "neck"), 0.012, CL, smooth=8, clear=0.010), 260, 0.010)
    tor = [base]
    belly = sg_plates(T + "belly", lambda s, u: sg_trunk(2 * _sm.pi * u, 1.262 - 0.250 * s, 0.032 + 0.014 * _sm.sin(_sm.pi * s)),
                      4, 18, ST, TR, lift=0.011, closed=True, edge=0.18, back=False)
    tor.append(_civ_skinw(sg_out(belly, 0.020)))
    for nm, cen in (("breast", 0.0), ("back", 180.0)):
        g_ = []
        for r in range(8):
            t = r / 7
            z = 1.440 - 0.186 * t
            ha = 62 * (0.70 + 0.52 * sg_ss(0.0, 0.75, t))
            row = []
            for c in range(11):
                u = 2 * c / 10 - 1
                p, d = sg_trunk(R(cen + ha * u), z, 0.038 + 0.024 * _sm.sin(_sm.pi * min(t * 0.75 + 0.2, 1)) * (1 - u * u))
                if abs(u) == 1 or r in (0, 7):
                    p -= d * 0.018
                p.z += -0.020 * (1 - u * u) * (1 - t)
                row.append(p)
            g_.append(row)
        tor.append(_civ_skinw(sg_out(sg_grid(T + nm, g_, lambda r, c: TR if r == 0 or c in (0, 9) else ST,
                                            hint=lambda p: p - V((0, SG_YC, p.z))), 0.020)))
    rg = []  # an open brushed ring on the back
    for i in range(13):
        a = R(28 + 304 * i / 12)
        rg.append(sg_trunk(R(180) - _sm.asin(0.060 * _sm.sin(a) / 0.17), 1.330 + 0.060 * _sm.cos(a), 0.064)[0])
    tor.append(_civ_skinw(sg_sweep(T + "ring", rg, [0.006] + [0.011] * 11 + [0.006], BN, 6, up=V((0, 1, 0)), flat=0.7)))
    # the stone face low in the middle
    fy = sg_trunk(0, 1.135, 0.040)[0].y
    G_ = SgFace(0.080, 0.050, fy + 0.030, [
        (0, 1.140, 14, 0.018, 0.020), (-40, 1.128, 22, 0.018, 0.014), (40, 1.128, 22, 0.018, 0.014),
        (-30, 1.172, 26, 0.011, 0.012), (30, 1.172, 26, 0.011, 0.012), (0, 1.080, 34, 0.016, 0.010)])
    fc_ = [G_.sheet(T + "stoneface", -88, 88, lambda an: 1.052 + 0.075 * (abs(an) / 88) ** 2.4, lambda an: 1.204 - 0.050 * (abs(an) / 88) ** 2.4, BN, 10, 8)]
    for sg in (1, -1):
        fc_.append(G_.lens(T + f"sfeye{sg}", sg * 14, sg * 56, lambda u: 1.138 + 0.010 * u, lambda u: 1.142 + 0.024 * u ** 0.7 * (1 - u ** 5) + 0.008 * u, "shadow", 0.004, 5))
        fc_.append(sg_sweep(T + f"sfhorn{sg}", sg_curve([G_.at(sg * 24, 1.182, -0.008), G_.at(sg * 44, 1.210, 0.004), G_.at(sg * 46, 1.240, 0.002)], 4),
                            [0.016, 0.016, 0.013, 0.009, 0.0], BN, 6, cap=False))
    fc_.append(G_.lens(T + "sfmouth", -48, 48, lambda u: 1.104 - 0.018 * _sm.sin(_sm.pi * u) ** 0.6, lambda u: 1.104 + 0.004 * _sm.sin(_sm.pi * u), "shadow", 0.004, 7))
    tor += [_civ_rigid(o, "spine") for o in fc_]

    # ================================================================ arms and shins: plates round the limb, three raised splints
    arms, legs = [], []
    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        prof = lambda s: 0.058 + 0.012 * s
        arms.append(sg_guard(T + f"kote_{s_}", a, b, f"lowerarm.{s_}", 0.10, 0.97, 3, prof, CL, TR, cols=10, clear=0.018, lift=0.006))
        first = len(arms) - 1
        for k, an in enumerate((-48, 0, 48)):
            path = [a.lerp(b, 0.14 + 0.76 * i / 4) + V((0, _sm.sin(R(an)), _sm.cos(R(an)))) * (prof(i / 4) + 0.009 + 0.004 * _sm.sin(_sm.pi * i / 4)) for i in range(5)]
            arms.append(_civ_rigid(sg_sweep(T + f"splint_{s_}{k}", path, [0.013, 0.021, 0.022, 0.021, 0.013], ST, 6, flat=0.55,
                                            up=V((0, _sm.sin(R(an)), _sm.cos(R(an))))), f"lowerarm.{s_}"))
        arms[first:] = [sg_join(T + f"forearm_{s_}", arms[first:])]
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        mid_ = lambda t: V((sg * 0.089, float(np.interp(t, [0, 0.3, 1], [0.010, 0.030, 0.045])), a.z + (b.z - a.z) * t))
        ps = lambda s: 0.078 + 0.012 * _sm.sin(_sm.pi * min(s * 1.25, 1)) - 0.010 * s
        legs.append(sg_guard(T + f"shin_{s_}", mid_(0), mid_(1), f"lowerleg.{s_}", 0.20, 0.92, 3, ps, CL, TR, cols=12, clear=0.024, lift=0.006))
        first = len(legs) - 1
        for k, an in enumerate((-44, 0, 44)):
            d = V((_sm.sin(R(an)), -_sm.cos(R(an)), 0))
            path = []
            for i in range(5):
                c = mid_(0.24 + 0.62 * i / 4)
                hit, _, _, _ = BODY_BVH.ray_cast(c + d * 0.3, -d)
                path.append(c + d * (max(ps(i / 4), (hit - c).length + 0.024) + 0.008))
            legs.append(_civ_rigid(sg_sweep(T + f"greave_{s_}{k}", path, [0.016, 0.026, 0.027, 0.025, 0.015], ST, 6, flat=0.55, up=d), f"lowerleg.{s_}"))
        hit, _, _, _ = BODY_BVH.ray_cast(V((sg * 0.089, -0.6, 0.515)), V((0, 1, 0)))
        legs.append(sg_dome(T + f"knee_{s_}", hit + V((0, -0.022, 0)), V((0, -1, 0.10)), V((0, 0, 1)), 0.074, 0.044, ST, TR, f"lowerleg.{s_}", 12))
        legs[first:] = [sg_join(T + f"shinguard_{s_}", legs[first:])]

    # ================================================================ hip plates; and, an extra, the shrine rope with its bell
    Z0 = 1.012
    sk = sg_tassets(T + "tas_", [("fc", -21, 21, "lr", False), ("fl", 26, 70, "l", False), ("fr", -70, -26, "r", False),
                                 ("sl", 75, 118, "l", False), ("sr", -118, -75, "r", False),
                                 ("bl", 123, 177, "l", True), ("br", -177, -123, "r", True)], Z0, 0.385, 4, ST, TR, off=0.060, bloom=0.22)
    n = 36
    path = [sg_trunk(2 * _sm.pi * i / n, 1.010, 0.056)[0] + V((0, 0, -0.026 * (0.5 + 0.5 * _sm.cos(2 * _sm.pi * i / n)))) for i in range(n + 1)]
    rope = [_civ_skinw(sg_rope(T + "rope", path, 0.040, TR, CO, 6, closed=True))]
    fr = path[0]
    rope.append(_civ_rigid(sg_ball(T + "bell", fr + V((0, -0.060, -0.034)), 0.052, lambda t, a: "shadow" if 0.5 < t < 0.68 and (a < 62 or a > 298) else ST, 14, 8), "hips"))
    rope.append(_civ_rigid(sg_sweep(T + "knot", sg_curve([fr + V((-0.034, -0.026, 0.036)), fr + V((-0.022, -0.060, 0.010)), fr + V((0.022, -0.060, 0.010)),
                                                          fr + V((0.034, -0.026, 0.036))], 6), 0.021, CO, 7), "hips"))

    # ================================================================ wpn_gravemaul: grip at the origin, head up, striking face to the front
    w = []
    shaft = [V((0, 0, z)) for z in (-0.45, -0.20, 0.10, 0.45, 0.85, 1.22)]
    w.append(sg_sweep(T + "shaft", shaft, [0.022, 0.024, 0.024, 0.022, 0.024, 0.026], lambda i, j: CO if i in (1, 2) else ST, 8, up=V((0, -1, 0))))
    w.append(sg_ball(T + "butt", V((0, 0, -0.455)), 0.040, TR, 10, 5))
    for z in (-0.20, 0.45, 0.80):
        w.append(sg_sweep(T + f"collar{z}", [V((0, 0, z - 0.022)), V((0, 0, z - 0.012)), V((0, 0, z + 0.012)), V((0, 0, z + 0.022))], [0.024, 0.036, 0.036, 0.024], TR, 10, up=V((0, -1, 0))))
    zc = 1.03
    dr = [(-0.232, 0.060, BN), (-0.234, 0.118, BN), (-0.228, 0.140, TR), (-0.205, 0.160, TR), (-0.168, 0.170, "shadow"), (-0.160, 0.164, ST), (-0.08, 0.186, ST),
          (0.0, 0.192, ST), (0.08, 0.186, ST), (0.160, 0.164, "shadow"), (0.168, 0.170, TR), (0.205, 0.160, TR), (0.228, 0.140, BN), (0.234, 0.118, BN), (0.232, 0.060, None)]
    g_ = [[V((_sm.sin(2 * _sm.pi * j / 18) * r_, y, zc + _sm.cos(2 * _sm.pi * j / 18) * r_)) for j in range(18)] for y, r_, _ in dr]
    g_ = [[V((0, -0.230, zc))] * 18] + g_ + [[V((0, 0.230, zc))] * 18]
    w.append(sg_grid(T + "drum", g_, lambda r, c: BN if r in (0, len(dr)) else dr[r - 1][2], closed=True,
                     hint=lambda p: p - V((0, p.y * 0.6, zc))))
    w.append(sg_studs(T + "nails", [(V((_sm.sin(2 * _sm.pi * j / 10) * 0.166, y, zc + _sm.cos(2 * _sm.pi * j / 10) * 0.166)),
                                     V((_sm.sin(2 * _sm.pi * j / 10), 0, _sm.cos(2 * _sm.pi * j / 10)))) for j in range(10) for y in (-0.188, 0.188)], 0.016, 0.014, CO))
    for sg in (1, -1):
        w.append(sg_sweep(T + f"mark{sg}", [V((0.066 * _sm.sin(R(28 + 304 * i / 12)), sg * 0.236, zc + 0.066 * _sm.cos(R(28 + 304 * i / 12)))) for i in range(13)],
                          [0.006] + [0.012] * 11 + [0.006], CO, 6, up=V((0, sg, 0)), flat=0.6))
    for o in w:
        _civ_rigid(o, "hand.r")
    sg_plain("wpn_gravemaul", w)

    H = ["head_top", "face_upper", "face_lower"]
    o = [sg_reg("head_oni_gravemaul", "head", "armour", head, H, {"hides_slots": ["hair", "face"]}),
         sg_reg("shoulder_l_oni_sode", "shoulder_l", "armour", sh["l"], []),
         sg_reg("shoulder_r_oni_sode", "shoulder_r", "armour", sh["r"], []),
         sg_reg("torso_oni_do", "torso", "armour", tor, ["torso", "neck"], None, [base]),
         sg_reg("skirt_oni_kusazuri", "skirt", "armour", sk, []),
         sg_reg("belt_oni_rope", "belt", "armour", rope, []),
         sg_reg("arms_oni_kote", "arms", "armour", arms, []),
         sg_reg("legs_oni_suneate", "legs", "armour", legs, []),
         civ_sleeves("robe_charcoal"), civ_trousers("cloth_soot"), civ_boots("leather"), "hands_guardian5_gloves"]
    OUTFITS["oni_gravemaul"] = {"pieces": o, "default_build": {"bulk": 1.2, "heavy": 1.0, "broad": 1.2, "thick_arms": 1.0}, "scale": 1.2}


_oni_gravemaul()
