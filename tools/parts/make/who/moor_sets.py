"""The moor's own (batch 12): Rombald the runaway giant, the Baht'at Ronin and the Moor Slinger, with their weapons."""


def _oni_moor_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "rombald,ronin,slinger").split(",")
    arc = lambda u, k=1.0: sin(pi * u) ** k
    SK = {"shadow": "121317"}

    def rope(T, mat, dark, z=1.010, r=.026, off=.040, end=.130, tie=None):
        path = [sg_trunk(2 * pi * i / 24, z, off)[0] for i in range(25)]
        o = [_civ_skinw(sg_rope(T + "rope", path, r, mat, dark, 6, strands=2, closed=True))]
        k = path[0] + V((0, -.020, 0))
        o.append(sg_ball(T + "knot", k, r * 1.35, tie or mat, 8, 5))
        for sg in (1, -1):
            o.append(sg_sweep(T + f"end{sg}", [k, k + V((sg * .024, -.014, -end * .46)), k + V((sg * .034, -.010, -end))], [r * .55, r * .7, r * .85], tie or mat, 6))
        return o

    def solid(o):
        b = _sbm.new(); b.from_mesh(o.data)
        _sbm.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
        _sbm.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=0)
        _sbm.ops.recalc_face_normals(b, faces=b.faces[:])
        if b.calc_volume(signed=True) < 0:
            _sbm.ops.reverse_faces(b, faces=b.faces[:])
        b.to_mesh(o.data); b.free()
        return o

    def drape(nm, over, a0, a1, z0, z1, off0, off1, mat, hem, inner, folds=7, n=20, m=7, depth=.018):
        """A thick cloth cape hung round the shoulders from angle a0 to a1 (0 is the front)."""
        v, f = [], []
        for q_ in over:
            k = len(v)
            v += [w.co[:] for w in q_.data.vertices]
            f += [[i + k for i in w.vertices] for w in q_.data.polygons]
        tr = __import__("mathutils").bvhtree.BVHTree.FromPolygons(v, f)
        f_, b_ = [], []
        last = [0] * (n + 1)
        for i in range(m + 2):
            t = min(i / m, 1) if i < m else (.94 if i == m else 1)
            of, ob, pq = [], [], []
            for c in range(n + 1):
                a = R(a0 + (a1 - a0) * c / n)
                z = z0 + (z1 - z0) * t
                p, q = sg_trunk(a, max(z, 1.02), 0)
                p = V((p.x, p.y, z))
                q = V((q.x, q.y, 0)).normalized()
                e = off0 + (off1 - off0) * t ** .8 + depth * t * cos(folds * (a - pi) * 2)
                hit = tr.ray_cast(p + q * .30, -q)[0]
                e = max(e, last[c] - .004, ((hit - p).dot(q) + .032) if hit is not None and abs(p.x) < .24 else 0)
                pq.append([p, q, e])
            es = [x[2] for x in pq]
            for c in range(n + 1):
                e = max(es[c], (es[max(c - 1, 0)] + es[min(c + 1, n)]) / 2)
                last[c] = e
                of.append(pq[c][0] + pq[c][1] * e)
                ob.append(pq[c][0] + pq[c][1] * (e - .015))
            f_.append(of); b_.append(ob)
        return solid(sg_grid(nm, f_ + b_[::-1] + [f_[0]], lambda r, c: hem if r in (m, m + 1) else mat if r < m else inner, hint=None))

    # ================================================================ Rombald: an old mountain hermit the size of a barn
    if "rombald" in want:
        C = {"skin": "7D838C", "cloth_bone": "C4C2B8", "ember": "3FE0B0", "cloth_slate": "69748F", "cloth_navy": "474D68", "leather": "A2905F", "iron_grey": "77684A", "blood_dark": "A3342B", "iron_dark": "686A6C", **SK}
        h = SgHead("rom", C)
        h.lathe([(1.520, .066), (1.560, .084), (1.620, .108), (1.700, .122), (1.780, .118), (1.838, .080), (1.850, .004)], "skin", 16, 1.10)
        B = SgFace(.118, .147, hy, [(0, 1.662, 10, .024, .038), (0, 1.690, 9, .024, .012), (-24, 1.716, 20, .014, .022), (24, 1.716, 20, .014, .022), (-24, 1.686, 12, .012, -.010), (24, 1.686, 12, .012, -.010), (-40, 1.648, 15, .018, .016), (40, 1.648, 15, .018, .016)])
        h.add(lambda nm: B.sheet(nm, -92, 92, lambda a: 1.560 + .050 * (abs(a) / 92) ** 2, lambda a: 1.815 - .015 * (abs(a) / 92) ** 2, "skin", 18, 13))
        h.add(sg_ball, B.at(0, 1.768, .003), .010, "ember", 8, 4)
        for r_, w_ in ((.024, .0052), (.041, .0048)):  # the cup and ring mark, open at the foot as the carved ones are
            h.add(sg_sweep, [B.at(r_ / .128 * 57.3 * sin(R(a)), 1.768 - r_ * cos(R(a)), .004) for a in range(24, 337, 24)], [w_ * .5] + [w_] * 12 + [w_ * .5], "ember", 5, up=V((0, -1, 0)), flat=.7)
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 11, sg * 37, lambda u: 1.678 - .004 * arc(u), lambda u: 1.682 + .013 * arc(u, .8), "shadow", .005, 6))
            h.add(sg_ball, B.at(sg * 23, 1.684, .003), .0070, "cloth_bone", 7, 4)
            h.add(lambda nm: B.brush(nm, [(sg * 5, 1.704), (sg * 22, 1.722), (sg * 44, 1.712), (sg * 62, 1.672)], [.012, .021, .019, .004], "cloth_bone", .004, 6))
            h.add(lambda nm: B.brush(nm, [(sg * 1, 1.632), (sg * 18, 1.626), (sg * 38, 1.594), (sg * 48, 1.540)], [.013, .025, .024, .002], "cloth_bone", .010, 6))
            h.add(sg_ball, h.p(sg * 90, .118, 1.670), .030, "skin", 8, 5, (.6, .9, 1.3))
            for an, z0, out, fall, r, sw in ((74, 1.735, .034, .200, .032, 6), (102, 1.750, .046, .270, .038, 6), (134, 1.755, .052, .300, .042, 4), (164, 1.755, .054, .310, .042, 2)):
                h.lock(sg * an, z0, out, fall, r, "cloth_bone", .104, .014, sg * sw, tip=.95)
        for an, z0, r, fall in ((0, 1.590, .046, .270), (24, 1.592, .042, .235), (-24, 1.592, .042, .235), (50, 1.600, .038, .180), (-50, 1.600, .038, .180)):
            h.lock(an, z0, .052, fall, r, "cloth_bone", .112, -.004, 0, tip=1.35)
        h.add(sg_sweep, [V((.034 * cos(q), hy - .186 + .034 * sin(q), 1.440)) for q in np.linspace(0, 2 * pi, 11)], .012, "blood_dark", 6, up=V((0, 0, 1)), cap=False)
        h.done("head_rombald")
        sg_paint(C)
        sg_plain("torso_rombald_robe", sg_kimono("drom_", "cloth_slate", "cloth_navy", "cloth_navy", .030) + rope("drom_", "leather", "iron_grey", 1.015, .034, .040, .170))
        sg_plain("belt_rombald_cord", [_civ_skinw(sg_sweep("crom_cord", [sg_trunk(2 * pi * i / 24, 1.066, .046)[0] for i in range(25)], .012, "blood_dark", 6, up=V((0, 0, 1)), cap=False))]
                 + [sg_sweep(f"crom_end{k}", [sg_trunk(R(-20), 1.066, .056)[0], sg_trunk(R(-21 - 3 * k), .990, .096)[0], sg_trunk(R(-22 - 5 * k), .990, .098)[0] + V((0, 0, -.13 - .05 * k))], [.010, .011, .015], "blood_dark", 6) for k in (0, 1)]
                 + [sg_ball("crom_knot", sg_trunk(R(-20), 1.066, .054)[0], .021, "blood_dark", 8, 5)])
        cape = sg_plates("brom_cape", lambda s, u: (sg_trunk(R(62 + 236 * u), max(1.475 - .43 * s, 1.03), .050 + .125 * s)[0] + V((0, 0, .030 * (2 * u - 1) ** 2 * (1 - s))), sg_trunk(R(62 + 236 * u), 1.40, 0)[1]), 5, 15, "leather", "iron_grey", lift=.017, edge=.26, thick=.018)
        sg_plain("back_rombald_mino", [cape])
        sg_plain("sleeves_rombald_short", sg_short_sleeves("vrom_", "cloth_slate", "cloth_navy", "cloth_navy", .370))
        sg_plain("arms_rombald_wraps", sg_arms("arom_", "cloth_navy", "leather", "cloth_navy", 3, (), .054, cap=False))
        sg_plain("legs_rombald_wraps", sg_legs("lrom_", "cloth_navy", "leather", "cloth_navy", 3, (), 0))
        sg_plain("skirt_rombald_hakama", sg_hakama("skrom_", "cloth_navy", top=.988, full=.095, folds=6) + sg_seat("skrom_", "cloth_navy"))
        # the club: a grit boulder lashed into the fork of a trunk
        ax = lambda z: V((0, 0, z))
        rr = __import__("random").Random(5)
        c = ax(.98)
        ph = [rr.uniform(0, 6.28) for _ in range(4)]
        rows = []
        for i in range(9):
            t = i / 8
            q = sin(pi * t) ** .62
            z = -cos(pi * t) * .215
            q *= 1 + .16 * sin(pi * t * 2 + .6)
            rows.append([c + V((sin(a) * .190 * q * (1 + .10 * sin(2 * a + ph[0]) + .09 * sin(3 * a + ph[1] + 3 * t)), .020 + cos(a) * .235 * q * (1 + .10 * sin(2 * a + ph[2] + t) + .07 * sin(5 * a + ph[1])), z * (1 + .16 * sin(a + ph[3])))) for a in [2 * pi * j / 14 for j in range(14)]])
        o = [sg_grid("wrb_rock", rows, "iron_dark", closed=True, hint=lambda p: p - c),
             sg_sweep("wrb_haft", [ax(-.36), ax(-.10), ax(.30), ax(.62), ax(.84)], [.030, .033, .038, .046, .058], "iron_grey", 9, up=V((0, 1, 0)))]
        t_ = __import__("mathutils").bvhtree.BVHTree.FromPolygons([v.co[:] for v in o[0].data.vertices], [p.vertices[:] for p in o[0].data.polygons])
        for k, d in enumerate((V((1, 0, 0)), V((-.5, .87, 0)), V((-.5, -.87, 0)))):  # three straps up and over
            pts = [ax(.66) + d * .050]
            for a in (28, 55, 85, 115, 145, 172):
                u_ = d * sin(R(a)) + V((0, 0, -cos(R(a))))
                pts.append(t_.ray_cast(c + u_ * .6, -u_)[0] + u_ * .008)
            o.append(sg_sweep(f"wrb_strap{k}", sg_curve(pts, 10), .017, "leather", 5, up=lambda p: p - c, flat=.6))
        o.append(sg_ball("wrb_top", t_.ray_cast(c + ax(.6), ax(-1))[0], .040, "leather", 8, 5, (1, 1, .5)))
        o += [sg_band("wrb_b1", .665, .064, .034, "leather"), sg_band("wrb_b2", -.36, .042, .024, "leather")]
        o.append(sg_sweep("wrb_wrap", [V((sin(2 * pi * 6 * i / 48) * .036, cos(2 * pi * 6 * i / 48) * .036, -.12 + .25 * i / 48)) for i in range(49)], .0080, "blood_dark", 4, up=lambda p: V((p.x, p.y, 0)), cap=False))
        sg_plain("wpn_boulder_club", o)

    # ================================================================ Baht'at Ronin: lean, bare-headed, drowned pale, everything whole and neat
    if "ronin" in want:
        C = {"skin": "B4BDBD", "robe_charcoal": "23252E", "cloth_navy": "474C6A", "cloth_slate": "6A739A", "cloth_bone": "C8C4BA", "blood_dark": "A3342B", "iron_grey": "8A7F66", **SK}
        h = SgHead("bah", C)
        h.lining(.090)
        B = SgFace(.112, .144, hy, [(0, 1.655, 8, .024, .024), (0, 1.690, 8, .022, .008), (-24, 1.690, 14, .012, -.008), (24, 1.690, 14, .012, -.008), (-38, 1.655, 13, .016, .013), (38, 1.655, 13, .016, .013), (-36, 1.612, 14, .018, -.010), (36, 1.612, 14, .018, -.010), (0, 1.548, 20, .018, .020)])
        h.add(lambda nm: B.sheet(nm, -90, 90, lambda a: 1.518 + .066 * (abs(a) / 90) ** 2, lambda a: 1.790, "skin", 18, 13))
        h.scalp("robe_charcoal", .128, 1.585, 1.850, 1.776)
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 10, sg * 38, lambda u: 1.674 + .006 * u - .005 * arc(u), lambda u: 1.678 + .006 * u + .015 * arc(u, .8), "robe_charcoal", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 16, sg * 31, lambda u: 1.678 + .004 * u - .002 * arc(u), lambda u: 1.678 + .004 * u + .008 * arc(u, .8), "cloth_bone", .010, 4))
            h.add(lambda nm: B.brush(nm, [(sg * 7, 1.704), (sg * 24, 1.716), (sg * 44, 1.712)], [.005, .0085, .002], "robe_charcoal", .003, 5))
            h.lock(sg * 62, 1.790, .016, .215, .021, "robe_charcoal", .104, .010, -sg * 6, tip=1.0)
            h.lock(sg * 160, 1.660, .026, .160, .034, "robe_charcoal", .104, .000, 0, tip=.9)
        h.add(lambda nm: B.lens(nm, -15, 15, lambda u: 1.592 - .003 * arc(u), lambda u: 1.594 + .005 * arc(u), "robe_charcoal", .004, 6))
        k = h.p(180, .040, 1.850, 1.0)
        h.add(sg_sweep, [k + V((0, 0, -.022)), k, k + V((0, .006, .030)), k + V((0, .010, .040))], [.030, .029, .026, .026], "blood_dark", 8)
        h.add(sg_sweep, sg_curve([k + V((0, .008, .034)), k + V((0, .020, .085)), k + V((0, -.030, .118)), k + V((0, -.100, .078)), k + V((0, -.128, .050))], 7), [.022, .031, .034, .033, .029, .024, .020, .012], "robe_charcoal", 7, up=V((1, 0, 0)))
        h.done("head_bahtat_ronin")
        sg_paint(C)
        sg_plain("torso_bahtat_robe", sg_kimono("dbah_", "cloth_navy", "cloth_slate", "cloth_bone", .024) + sg_sash("dbah_", "robe_charcoal", 1.032, .050, .034, "blood_dark"))
        sg_plain("sleeves_bahtat_sode", sg_sleeves("vbah_", "cloth_navy", "cloth_slate", "robe_charcoal", .135, end=.650, back=.045))
        sg_plain("skirt_bahtat_hakama", sg_hakama("skbah_", "robe_charcoal", top=.988, full=.090, folds=6) + sg_seat("skbah_", "robe_charcoal"))
        sg_plain("legs_bahtat_wraps", sg_legs("lbah_", "cloth_navy", "cloth_slate", "robe_charcoal", 3, (), 0))
        a = sg_trunk(R(68), 1.045, .054)[0]; b = a + V((.085, .560, -.250))
        d = (b - a).normalized()
        sg_plain("belt_bahtat_saya", [sg_sweep("bbah_saya", [a - d * .02, a, a.lerp(b, .5) + V((0, 0, -.012)), b, b + d * .012], [.018, .024, .023, .021, .012], lambda i, j: "iron_grey" if i in (0, 3) else "robe_charcoal", 8, flat=.7),
                                     sg_sweep("bbah_cord", [a + d * (.085 + .010 * k) + V((sin(k * 1.57) * .024, 0, cos(k * 1.57) * .030)) for k in range(13)], .007, "blood_dark", 5, cap=False)])

    # ================================================================ Moor Slinger: squat, a hooded heather cape, a bag of grit
    if "slinger" in want:
        C = {"cloth_slate": "6E6A7C", "cloth_navy": "474352", "robe_charcoal": "2E2C38", "leather": "6B5442", "iron_grey": "B08D4C", "skin": "A08878", "iron_dark": "7C7B78", "ember": "E8E2D0", "blood_dark": "A3342B", **SK}
        h = SgHead("sli", C)
        h.lining(.092)
        B = SgFace(.105, .121, hy, [(0, 1.668, 8, .022, .016), (-22, 1.704, 18, .012, .010), (22, 1.704, 18, .012, .010)])
        h.add(lambda nm: B.sheet(nm, -80, 80, lambda a: 1.625, lambda a: 1.775, "skin", 12, 6))
        F = SgFace(.116, .134, hy, [(0, 1.632, 13, .022, .020)])
        h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.505 + .030 * (abs(a) / 84) ** 2, lambda a: 1.652 + .014 * sg_bump(a, 0, 13), "robe_charcoal", 14, 6))
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 8, sg * 38, lambda u: 1.676 + .010 * u - .006 * arc(u), lambda u: 1.682 + .010 * u + .014 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 14, sg * 32, lambda u: 1.680 + .008 * u - .003 * arc(u), lambda u: 1.680 + .008 * u + .010 * arc(u, .8), "ember", .009, 4))
        h.hood("cloth_slate", "cloth_navy", (.070, 1.900), .146, 58, 1.500)
        # a red cord round the brow of the hood, and two long tail feathers of a moor pheasant stuck through it
        h.add(sg_sweep, sg_curve([h.p(a, .160 - .010 * sin(R(a / 2)), 1.812 - .030 * (1 - cos(R(a))) / 2, 1.10) for a in (-34, -80, -130, 180, 130, 80, 34)], 16), .016, "blood_dark", 6, up=lambda p: V((p.x, p.y - hy, 0)), flat=.7)
        for k, (x, L, t) in enumerate(((.118, .46, .30), (.128, .34, .62))):
            p = V((-x, hy - .050, 1.800))
            pts = sg_curve([p, p + V((-L * t * .45, -.01, L * .42)), p + V((-L * t * 1.05, .05, L * .78)), p + V((-L * t * 1.9, .14, L))], 9)
            rr_ = [.012, .026, .036, .040, .038, .034, .029, .022, .012, 0]
            h.add(sg_sweep, pts, rr_, lambda i, j: "shadow" if i in (3, 6) else "ember" if i > 1 else "iron_grey", 6, flat=.30, up=V((0, -1, .2)), cap=False)
        h.done("head_slinger_hood")
        sg_paint(C)
        ja = sg_kimono("dsli_", "robe_charcoal", "cloth_navy", "cloth_navy", .022) + sg_sash("dsli_", "leather", 1.030, .040, .036)
        sg_plain("torso_slinger_jacket", ja)
        hk = sg_hakama("sksli_", "cloth_navy", top=.988, full=.090, folds=6) + sg_seat("sksli_", "cloth_navy")
        cp = drape("bsli_cape", ja + hk, 40, 320, 1.500, .800, .046, .130, "cloth_slate", "cloth_navy", "robe_charcoal")
        p0, p1 = sg_trunk(R(34), 1.440, .058)[0], sg_trunk(R(-34), 1.440, .058)[0]
        q = sg_trunk(0, 1.425, .062)[0]
        sg_plain("back_slinger_cape", [cp, sg_sweep("bsli_strap", sg_curve([sg_trunk(R(48), 1.455, .050)[0], p0, q, p1, sg_trunk(R(-48), 1.455, .050)[0]], 10), .018, "leather", 6, up=lambda p: p - V((0, .045, 1.40)), flat=.45),
                                       sg_sweep("bsli_buckle", [q + V((sin(a) * .036, -.012, cos(a) * .032)) for a in np.linspace(0, 2 * pi, 13)], .0105, "iron_grey", 6, up=V((0, -1, 0)), flat=.7, cap=False)])
        sg_plain("sleeves_slinger_short", sg_short_sleeves("vsli_", "robe_charcoal", "cloth_navy", "shadow"))
        sg_plain("arms_slinger_wraps", sg_arms("asli_", "leather", "cloth_navy", "cloth_navy", 3, (), .046, cap=False))
        sg_plain("legs_slinger_wraps", sg_legs("lsli_", "leather", "cloth_navy", "cloth_navy", 3, (), 0))
        sg_plain("skirt_slinger_hakama", hk)
        c = V((-.215, -.060, .905))
        o = [sg_grid("psli_bag", [[c + V((sin(a) * .074 * k, -cos(a) * .064 * k, z)) for a in [2 * pi * j / 12 for j in range(12)]] for z, k in ((-.095, .05), (-.090, .60), (-.060, .96), (-.010, 1.06), (.035, .92), (.050, 1.04), (.066, 1.02), (.060, .70), (.030, .05))],
                     lambda r, _: "iron_grey" if r in (4, 5) else "leather", closed=True, hint=lambda p: p - c if p.z < c.z + .061 else V((0, 0, 1)))]
        for k, (x, y, r) in enumerate(((-.026, .012, .034), (.026, .018, .031), (.002, -.026, .033))):
            o.append(sg_ball(f"psli_stone{k}", c + V((x, y, .066)), r, "iron_dark", 7, 5, (1.05, 1, .85)))
        o.append(sg_sweep("psli_loop", [c + V((.040, .020, .040)), c + V((.055, .030, .100)), c + V((.070, .036, .135))], .014, "leather", 6))
        sg_plain("belt_slinger_pouch", o)
        T = "wsl_"
        rock = V((0, 0, .600))
        o = [sg_sweep(T + "handle", [V((0, 0, z)) for z in (-.070, -.060, 0, .060, .070)], [.012, .018, .020, .018, .012], "leather", 8)]
        for sg in (1, -1):
            o.append(sg_sweep(T + f"cord{sg}", sg_curve([V((0, 0, .055)), V((sg * .022, 0, .240)), V((sg * .046, 0, .440)), V((sg * .052, 0, .590))], 8), .0075, "cloth_navy", 6))
        cr = [[rock + V((x, y * k, -.052 * (1 - (x / .064) ** 2) ** .5 * (1 if j < 2 else .74))) for j, (y, k) in enumerate(((-.040, 1), (.040, 1), (.034, 1), (-.034, 1)))] for x in np.linspace(-.062, .062, 9)]
        o.append(solid(sg_grid(T + "cradle", cr, "leather", closed=True, hint=None)))
        o.append(sg_ball(T + "stone", rock + V((0, 0, .002)), .046, "iron_dark", 9, 6, (1.05, 1, .92)))
        sg_plain("wpn_sling", o)


_oni_moor_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
