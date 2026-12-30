"""The five masters of the tower (guardian1-5), each drawn from the trick they play in the fight (docs/BOSS_ACTS.md): the Cinder
Warden is a kettle on the boil with his toll of garlic strung up behind him, the Duelist a white fox with three tails, the Gravemaul
a boar in a horned helmet, the Gate Keeper a barred door under its own roof with its two leaves open at her back, the Hollow Regent
an empty helmet with his three orders on flags. SG_SETS=warden,fox,boar,gate,regent builds only some."""


def _oni_tower_bosses():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "warden,fox,boar,gate,regent").split(",")
    H = lambda x, y, z: V((x, hy + y, z))
    Y = lambda x, y, z: V((x, SG_YC + y, z))
    arc = lambda u, k=1.0: max(sin(pi * u), 0) ** k
    rr = lambda r, prof, n: [r * float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(prof)), prof)]

    def slab(add, pts, t, mat, edge=None, o=(0, 0, 0), ax=(1, 0, 0), dep=(0, 1, 0)):
        """A flat shape: pts [(along ax, up)] round its outline, t thick each way along dep, its rim eased."""
        o, ax, dep = V(o), V(ax).normalized(), V(dep).normalized()
        mx, mz = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        at = lambda x, z, d: o + ax * x + V((0, 0, z)) + dep * d
        ring = lambda k, d: [at(mx + (x - mx) * k, mz + (z - mz) * k, d) for x, z in pts]
        rows = [ring(.02, -t), ring(.93, -t), ring(1, -t * .45), ring(1, t * .45), ring(.93, t), ring(.02, t)]
        m = at(mx, mz, 0)
        return add(sg_grid, rows, lambda r, c: (edge or mat) if r in (1, 2, 3) else mat, closed=True, hint=lambda p: (p - m) * .2 + dep * (dep.dot(p - m) * 6))

    class Back:
        def __init__(self, tag, cols):
            self.T, self.o = tag, []
            sg_paint({"shadow": "121317", **cols})

        def add(self, fn, *a, **k):
            self.o.append(fn(f"{self.T}{len(self.o)}", *a, **k))
            return self.o[-1]

        def done(self, name):
            sg_plain(name, self.o)

    # ================================================================ the Cinder Warden: an iron kettle on the boil
    if "warden" in want:
        C = {"iron_dark": "3A3B4A", "iron_grey": "8C6A44", "ember": "FFA23A", "bone_ivory": "E6DDC4", "cloth_bone": "9A3A30", "leather": "5A4436", "verdigris": "6E8A4C"}
        h = SgHead("tbw", C)
        h.lathe([(1.500, .100), (1.520, .128), (1.575, .166), (1.650, .186), (1.725, .184), (1.790, .158), (1.832, .116), (1.840, .108)], "iron_dark", 20, 1.04)
        h.lathe([(1.828, .122), (1.842, .130), (1.856, .124), (1.880, .086), (1.900, .036), (1.904, .002)], lambda r, c: "iron_grey" if r < 2 else "iron_dark", 18, 1.04)
        h.add(sg_ball, H(0, 0, 1.920), .034, "iron_grey", 10, 6, (1, 1, .9))
        h.add(sg_studs, [(h.p(a, .186, z, 1.04), h.p(a, 1, 0, 1.04) - V((0, hy, 0))) for z, r0 in ((1.700, 0), (1.655, 12)) for a in range(84 + r0, 285, 24)], .013, .010, "iron_grey", 6)
        # the bail over the top, and a spout curling up at either side like a horn, steam's fire in its mouth
        h.add(sg_sweep, sg_curve([H(-.150, 0, 1.800), H(-.178, 0, 1.930), H(-.110, 0, 2.055), H(0, 0, 2.090), H(.110, 0, 2.055), H(.178, 0, 1.930), H(.150, 0, 1.800)], 16), [.015] * 5 + [.022] * 7 + [.015] * 5, lambda i, j: "cloth_bone" if 4 < i < 11 else "iron_grey", 8)
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([H(s * .150, -.020, 1.690), H(s * .235, -.040, 1.690), H(s * .285, -.050, 1.760), H(s * .305, -.055, 1.870)], 8), [.056, .052, .046, .042, .038, .034, .032, .032, .038], lambda i, j: "iron_grey" if i > 6 else "iron_dark", 9)
            h.add(sg_sweep, sg_curve([H(s * .304, -.055, 1.862), H(s * .310, -.055, 1.900), H(s * .298, -.055, 1.940), H(s * .312, -.055, 1.985)], 5), [.028, .032, .028, .018, .010, 0], "ember", 7)
        # the stove door of a face: two slanting eyes, a grate for a mouth with the fire behind it
        F = SgFace(.186, .1935, hy, [])
        for s in (1, -1):
            h.add(lambda nm: F.lens(nm, s * 7, s * 38, lambda u: 1.700 + .012 * u - .004 * arc(u), lambda u: 1.706 + .034 * u + .020 * arc(u, .8), "ember", .008, 6))
            h.add(lambda nm: F.brush(nm, [(s * 3, 1.716), (s * 20, 1.746), (s * 43, 1.764)], [.012, .019, .008], "iron_grey", .010, 7))
        h.add(lambda nm: F.lens(nm, -40, 40, lambda u: 1.588 + .030 * (2 * u - 1) ** 2, lambda u: 1.654 + .020 * (2 * u - 1) ** 2, "ember", .004, 12))
        for z0, z1 in ((1.584, .036), (1.656, .022)):
            h.add(sg_sweep, [F.at(a, z0 + z1 * (a / 40) ** 2, .010) for a in range(-42, 43, 7)], .013, "iron_grey", 6)
        for a in (-30, -18, -6, 6, 18, 30):
            h.add(sg_sweep, [F.at(a, 1.580 + .034 * (a / 40) ** 2, .010), F.at(a, 1.660 + .022 * (a / 40) ** 2, .010)], .0085, "iron_dark", 6)
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([F.at(s * 24, 1.588, .012), F.at(s * 26, 1.640, .034), F.at(s * 25, 1.690, .030)], 4), [.018, .018, .013, .007, 0], "bone_ivory", 7)
        h.done("head_boss_kettle")
        b = Back("twt", C)  # the toll: a yoke over the shoulders with garlic plaited down from both ends
        b.add(sg_beam, [Y(0, .150, .98), Y(0, .175, 1.40), Y(0, .180, 1.935)], .046, .036, "leather")
        b.add(sg_sweep, sg_curve([Y(-.52, .165, 1.905), Y(-.30, .180, 1.950), Y(0, .185, 1.965), Y(.30, .180, 1.950), Y(.52, .165, 1.905)], 10), [.020, .024] + [.027] * 7 + [.024, .020], "leather", 8)
        for s in (1, -1):
            b.add(sg_sweep, [Y(s * .455, .168, 1.915), Y(s * .455, .168, 1.925), Y(s * .475, .168, 1.918)], .031, "cloth_bone", 8)
            b.add(sg_sweep, sg_curve([Y(s * .46, .168, 1.90), Y(s * .465, .172, 1.60), Y(s * .46, .172, 1.30)], 5), [.014, .018, .018, .018, .014, .004], "verdigris", 6)
            for k in range(6):
                t = 1 if k % 2 else -1
                c = Y(s * .462 + t * .034, .150 - .012 * (k % 3), 1.815 - .088 * k)
                q = .050 - .002 * k
                b.add(sg_ball, c, q, "bone_ivory", 9, 6, (1, 1, .88))
                b.add(sg_sweep, [c + V((0, 0, q * .6)), c + V((-t * .006, 0, q * 1.25)), c + V((-t * .018, .004, q * 1.7))], [q * .46, q * .22, .004], "bone_ivory", 6)
        b.done("back_boss_toll")

    # ================================================================ the Ashbound Duelist: a white fox who bows before she cuts
    if "fox" in want:
        C = {"cloth_bone": "EDE6D6", "blood_dark": "A5332B", "iron_dark": "2B2E3E", "ember": "FFB347", "cloth_white": "DDD5C6", "bone_ivory": "D9A441"}
        h = SgHead("tbf", C)
        h.lining(.098)
        # one smooth face from the brow to a small black nose
        st = [(.02, 1.700, .112, .096, .118), (-.050, 1.700, .110, .090, .108), (-.100, 1.686, .090, .074, .080), (-.150, 1.662, .054, .046, .046), (-.205, 1.646, .030, .026, .026), (-.236, 1.642, .016, .014, .014)]
        q = [[float(x[0]) for x in sg_curve([V((s_[k], 0, 0)) for s_ in st], 11)] for k in range(5)]
        rows = [[H(sin(R(a)) * w, y, z + (cos(R(a)) * (u if cos(R(a)) > 0 else d))) for a in range(0, 360, 20)] for y, z, w, u, d in zip(*q)]
        rows.append([H(0, -.240, 1.642)] * 18)
        h.add(sg_grid, rows, "cloth_bone", closed=True, hint=lambda p: p - H(0, max(p.y - hy, -.19) + .02, 1.690 if p.y - hy > -.12 else 1.648))
        h.add(sg_ball, H(0, -.238, 1.653), .015, "shadow", 8, 5, (1.2, .8, .8))
        from mathutils.bvhtree import BVHTree
        me = h.o[-2].data
        tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [list(p.vertices) for p in me.polygons])
        def fr(x, z, off=.004):
            c = tree.ray_cast(V((x, hy - 1, z)), V((0, 1, 0)))
            p = c[0] or tree.find_nearest(V((x, hy - .1, z)))[0]
            return p + V((x * .6, -1, .25)).normalized() * off
        for s in (1, -1):
            for lo, hi, m, o in (([(.026, 1.692), (.052, 1.692), (.092, 1.724)], [(.026, 1.697), (.058, 1.722), (.092, 1.727)], "shadow", .005),
                                 ([(.036, 1.697), (.056, 1.700), (.080, 1.717)], [(.036, 1.699), (.060, 1.715), (.080, 1.719)], "ember", .010)):
                a, b_ = sg_curve([V((x, z, 0)) for x, z in lo], 7), sg_curve([V((x, z, 0)) for x, z in hi], 7)
                h.add(sg_grid, [[fr(s * p.x, p.y, o) for p in a], [fr(s * (p.x + r.x) / 2, (p.y + r.y) / 2, o + .002) for p, r in zip(a, b_)], [fr(s * p.x, p.y, o) for p in b_]], m, hint=lambda p: V((p.x, -1, .2)))
            for pts, w in (([(.020, 1.732), (.050, 1.756), (.088, 1.762)], .0085), ([(.058, 1.672), (.082, 1.676), (.100, 1.692)], .0070), ([(.050, 1.654), (.074, 1.654), (.094, 1.668)], .0060)):  # red brush strokes
                h.add(sg_sweep, sg_curve([fr(s * x, z, .002) for x, z in pts], 6), rr(w, [.3, 1, .9, .1], 6), "blood_dark", 6, flat=.5, up=V((0, -1, 0)))
            h.add(sg_sweep, sg_curve([fr(s * .004, 1.624, .001), H(s * .034, -.180, 1.626), H(s * .066, -.120, 1.634)], 6), rr(.0055, [.5, 1, .1], 6), "shadow", 5)
            # tall ears, red inside
            e0, e1 = H(s * .070, .010, 1.775), H(s * .118, .020, 1.985)
            n_ = V((s * .30, -1, 0)).normalized()
            for w, m, o in ((.052, "cloth_bone", 0), (.031, "blood_dark", .017)):
                h.add(sg_sweep, sg_curve([e0 + n_ * o, e0.lerp(e1, .5) + V((s * .016, 0, 0)) + n_ * o, e1 + n_ * o * .4 - V((0, 0, o))], 6), rr(w, [.80, 1, .90, .60, 0], 6), m, 8, flat=.42, up=n_, cap=False)
            h.add(sg_sweep, sg_curve([H(s * .108, -.010, 1.740), H(s * .138, .010, 1.690), H(s * .150, .020, 1.560), H(s * .128, .010, 1.440)], 6), rr(.032, [.5, 1, 1, .8, 0], 6), "cloth_white", 7, flat=.6, up=lambda p: V((p.x, p.y - hy, 0)), cap=False)  # side locks
        h.add(sg_ball, fr(0, 1.752, .000), .013, "blood_dark", 8, 5, (1, .5, 1.3))
        h.scalp("cloth_white", .118, 1.580, 1.850, 1.785)
        # a long white tail of hair, bound in red, falling over one shoulder blade
        h.add(sg_ball, H(0, .085, 1.850), .040, "blood_dark", 10, 6, (1, 1, .75))
        for k, (x, y, z, r) in enumerate(((0, .300, 1.220, .050), (.075, .270, 1.330, .040), (-.075, .270, 1.300, .040))):
            h.add(sg_sweep, sg_curve([H(0, .080, 1.850), H(x * .3, .190, 1.905), H(x * .8, .265, 1.760), H(x * 1.2, .270, 1.500), H(x, y, z)], 10), rr(r, [.55, .9, 1, 1.05, .95, .6, 0], 10), "cloth_white", 8, flat=.7, up=V((0, 1, 0)), cap=False)
        h.done("head_boss_fox")
        b = Back("tft", C)  # three tails, bone white, dipped in red
        for k, (dx, w) in enumerate(((0, 1.06), (1, 1), (-1, 1))):
            path = sg_curve([Y(dx * .035, .110, .985), Y(dx * .110, .245, .950), Y(dx * .235, .345, .860), Y(dx * .335, .395, .700), Y(dx * .390, .440, .520), Y(dx * .480, .465, .420)], 12)
            b.add(sg_sweep, path, rr(.074 * w, [.38, .48, .80, 1.05, 1.12, .95, .55, 0], 12), lambda i, j: "blood_dark" if i > 8 else "cloth_bone", 9, up=V((1, 0, 0)), cap=False)
        b.done("back_boss_fox_tail")

    # ================================================================ the Gravemaul: a boar under bull's horns, maned like a mountain
    if "boar" in want:
        C = {"iron_dark": "3C3F4C", "iron_grey": "8E7C58", "skin": "6B4A42", "leather": "4A332E", "bone_ivory": "E2D6B8", "ember": "FFB347", "cloth_white": "CFC6B4", "cloth_bone": "9A3A30"}
        h = SgHead("tbb", C)
        h.lining(.110)
        st = [(.05, 1.690, .128, .090, .130), (-.040, 1.690, .136, .080, .130), (-.105, 1.668, .118, .070, .100), (-.165, 1.640, .084, .060, .068), (-.225, 1.622, .068, .056, .056), (-.262, 1.618, .070, .058, .056)]
        q = [[float(x[0]) for x in sg_curve([V((s_[k], 0, 0)) for s_ in st], 10)] for k in range(5)]
        rows = [[H(sin(R(a)) * w, y, z + (cos(R(a)) * (u if cos(R(a)) > 0 else d))) for a in range(0, 360, 20)] for y, z, w, u, d in zip(*q)]
        h.add(sg_grid, rows, "skin", closed=True, hint=lambda p: p - H(0, p.y - hy + .02, 1.660 if p.y - hy > -.12 else 1.620))
        # the disc of the snout, and two nostrils
        h.add(sg_grid, [[H(sin(R(a)) * w, y, 1.619 + cos(R(a)) * w * .84) for a in range(0, 360, 24)] for y, w in ((-.250, .070), (-.262, .080), (-.280, .078), (-.286, .064), (-.280, .004))], lambda r, c: "leather" if r < 3 else "skin", closed=True, hint=lambda p: p - H(0, -.262, 1.619))
        for s in (1, -1):
            h.add(sg_ball, H(s * .026, -.284, 1.622), .017, "shadow", 8, 5, (.75, .4, 1.15))
            c = H(s * .072, -.112, 1.714)
            h.add(sg_ball, c, .026, "shadow", 9, 6)
            h.add(sg_ball, c + V((s * .003, -.012, -.001)), .017, "ember", 9, 6)
            h.add(sg_sweep, sg_curve([H(s * .026, -.142, 1.712), H(s * .070, -.142, 1.740), H(s * .124, -.092, 1.764)], 6), rr(.027, [.5, 1, .8, .2], 6), "leather", 7)  # a scowl
            for x, y, z, L, r in ((.074, -.176, 1.600, .175, .030), (.092, -.128, 1.592, .095, .021)):  # tusks, a great one and a small one
                h.add(sg_sweep, sg_curve([H(s * x, y, z), H(s * (x + .052), y - .034, z + L * .12), H(s * (x + .072), y - .040, z + L * .58), H(s * (x + .046), y - .030, z + L)], 7), rr(r, [.85, 1, .95, .75, .45, 0], 7), "bone_ivory", 8, cap=False)
            h.add(sg_sweep, sg_curve([H(s * .066, -.230, 1.592), H(s * .100, -.160, 1.584), H(s * .126, -.080, 1.606)], 5), rr(.008, [.5, 1, .1], 5), "shadow", 5)
            h.add(sg_sweep, [H(s * .074, -.271, 1.640), H(s * .096, -.272, 1.620), H(s * .080, -.271, 1.598)], .008, "iron_grey", 6)  # a ring through the snout's side
        h.kabuto("iron_dark", "iron_grey", rx=.150, ry=.150, zr=1.765, zt=1.915, brim=.040, flare=.125, drop=.20, lames=5)
        h.horn([(.120, -.030, 1.815), (.235, -.030, 1.800), (.335, -.040, 1.880), (.350, -.060, 2.020), (.300, -.080, 2.110)], .056, "bone_ivory", "iron_grey", 11, 9)
        h.add(sg_sweep, [H(-.070, -.166, 1.835), H(0, -.182, 1.822), H(.070, -.166, 1.835)], [.016, .024, .016], "cloth_bone", 7)
        for k, x in enumerate((-.045, 0, .045)):  # a bristling crest over the helmet, front to back
            h.add(sg_sweep, sg_curve([H(x * .7, -.050, 1.890), H(x, .030, 2.000 - abs(x) * .7), H(x * 1.3, .160, 1.965 - abs(x) * .5), H(x * 1.6, .270, 1.820)], 7), rr(.044, [.6, 1, 1, .85, .5, 0], 7), "cloth_white", 7, cap=False)
        h.done("head_boss_boar")
        b = Back("tbm", C)  # his mane, over the shoulders and down the back
        n = 0
        for z, off, wd, L, r in ((1.18, .070, 56, .30, .056), (1.32, .080, 74, .31, .060), (1.45, .080, 88, .30, .060)):
            for i in range(-3, 4):
                a, d = sg_trunk(R(180 + wd * i / 3), z, off)
                a.z = z
                L_ = L * (1 - .05 * abs(i))
                b.add(sg_sweep, sg_curve([a - d * .05 + V((0, 0, .03)), a + d * .035 + V((0, 0, -L_ * .15)), a + d * .080 + V((0, 0, -L_ * .6)), a + d * .115 + V((0, 0, -L_))], 6),
                      rr(r, [.55, 1, 1.02, .75, 0], 6), "cloth_white" if (i + n) % 2 else "leather", 6, flat=.6, up=d, cap=False)
            n += 1
        b.done("back_boss_mane")

    # ================================================================ the Keeper of the Grave Gate: a barred door that looks at you
    if "gate" in want:
        C = {"iron_dark": "34384A", "iron_grey": "9A8458", "cloth_bone": "B0342E", "blood_dark": "7E2630", "leather": "4A3630", "ember": "7FE0C0", "bone_ivory": "D9A441", "cloth_soot": "252432", "robe_charcoal": "252432"}
        h = SgHead("tbg", C)
        h.lathe([(1.500, .080), (1.520, .118), (1.600, .132), (1.760, .138), (1.800, .120)], "cloth_soot", 16, 1.08)
        F = SgFace(.142, .156, hy, [])
        for s in (1, -1):  # the two leaves, a crack of light between them, eyes behind a slit
            h.add(lambda nm: F.sheet(nm, min(s * 2.6, s * 54), max(s * 2.6, s * 54), lambda a: 1.505 + .030 * (abs(a) / 54) ** 2, lambda a: 1.782, "cloth_bone", 7, 6, .008))
            h.add(sg_sweep, [F.at(s * 54, z, .008) for z in (1.535, 1.62, 1.70, 1.782)], .013, "blood_dark", 6)
            for a in (19, 37):  # boards
                h.add(sg_sweep, [F.at(s * a, 1.520, .009), F.at(s * a, 1.775, .009)], .0045, "blood_dark", 5)
            h.add(lambda nm: F.lens(nm, s * 9, s * 41, lambda u: 1.662 + .010 * u - .004 * arc(u), lambda u: 1.676 + .034 * u + .030 * arc(u, .8), "shadow", .013, 6))
            h.add(lambda nm: F.lens(nm, s * 14, s * 36, lambda u: 1.672 + .012 * u - .003 * arc(u), lambda u: 1.678 + .026 * u + .022 * arc(u, .8), "ember", .018, 5))
            h.add(sg_studs, [(F.at(s * a, z, .010), F.nrm(s * a)) for z in (1.740, 1.548) for a in (10, 28, 46)], .012, .012, "bone_ivory", 7)
        h.add(lambda nm: F.lens(nm, -2.4, 2.4, lambda u: 1.508, lambda u: 1.780, "ember", .002, 3))
        # three bolts across: brow, and two over the mouth; each in its staples
        for z, y0, w in ((1.758, 0, .200), (1.628, .0, .212), (1.578, 0, .186)):
            L = 62
            h.add(sg_sweep, [F.at(a, z, .032) for a in range(-L, L + 1, 12)][:-1] + [F.at(L, z, .032)], .0155, "iron_dark", 6)
            for s in (1, -1):
                h.add(sg_ball, F.at(s * L, z, .034), .024, "iron_grey", 8, 5)
                h.add(sg_sweep, [F.at(s * 24, z - .026, .014), F.at(s * 24, z - .018, .050), F.at(s * 24, z + .018, .050), F.at(s * 24, z + .026, .014)], .0085, "bone_ivory", 6)
        # the gate's roof for a hat: a wide sweep of tiles with its ends turned up
        def eave(hw, hd, z, lift, seg=8):
            row = []
            for q_ in range(4):
                for i in range(seg):
                    t = -1 + 2 * i / seg
                    x, y = [(t, -1), (1, t), (-t, 1), (-1, -t)][q_]
                    row.append(H(x * hw, y * hd + .010, z + lift * abs(x) ** 3 * (.55 + .45 * abs(y))))
            return row
        z0 = 1.790
        rows = [eave(.120, .110, z0 - .006, 0), eave(.330, .215, z0 - .018, .070), eave(.345, .225, z0 - .006, .080), eave(.345, .225, z0 + .016, .080), eave(.275, .150, z0 + .050, .046), eave(.225, .080, z0 + .098, .040), eave(.205, .022, z0 + .158, .040)]
        h.add(sg_grid, rows, lambda r, c: "leather" if r < 1 else "cloth_bone" if r in (1, 2) else ("iron_grey" if c % 2 == 0 else "iron_dark"), closed=True, hint=lambda p: V((p.x * .4, p.y - hy, .20 if p.z > z0 + .012 + .080 * (abs(p.x) / .345) ** 3 - .010 else -.8)))
        h.add(sg_sweep, sg_curve([H(-.250, .010, 2.030), H(-.205, .010, 1.985), H(0, .010, 1.958), H(.205, .010, 1.985), H(.250, .010, 2.030)], 12), rr(.026, [.35, .9, 1, 1, 1, .9, .35], 12), "bone_ivory", 8)
        for s in (1, -1):  # a red cord and a key from each corner
            c = H(s * .300, -.170, z0 + .040)
            h.add(sg_sweep, [c, c + V((s * .004, 0, -.170))], .007, "cloth_bone", 5)
            k = c + V((s * .004, 0, -.200))
            h.add(sg_sweep, [k + V((sin(R(a)) * .026, 0, cos(R(a)) * .026)) for a in range(0, 361, 45)], .008, "bone_ivory", 6, up=V((0, -1, 0)), cap=False)
            h.add(sg_sweep, [k + V((0, 0, -.026)), k + V((0, 0, -.120))], .008, "bone_ivory", 6)
            for z in (-.095, -.116):
                h.add(sg_sweep, [k + V((0, 0, z)), k + V((s * .034, 0, z))], .008, "bone_ivory", 6)
        for a in (145, 180, 215):  # black hair down behind
            h.add(sg_sweep, sg_curve([h.p(a, .100, 1.740), h.p(a, .160, 1.660), h.p(a, .175, 1.450), h.p(a, .165, 1.220)], 7), rr(.062, [.7, 1, 1, .9, .55, 0], 7), "cloth_soot", 7, flat=.5, up=lambda p: V((p.x, p.y - hy, 0)), cap=False)
        h.done("head_boss_gate")
        b = Back("tgl", C)  # the gate's two leaves, standing open behind her shoulders
        for s in (1, -1):
            o, ax = Y(s * .085, .200, 0), V((s, .42, 0)).normalized()
            dep = V((-s * .42, 1, 0)).normalized()
            top = lambda x: 1.660 + .10 * (x / .40) ** 2
            pts = [(0, .640), (.20, .640), (.40, .640), (.40, 1.15), (.40, top(.40)), (.30, top(.30)), (.20, top(.2)), (.10, top(.1)), (0, top(0)), (0, 1.15)]
            slab(b.add, pts, .017, "cloth_bone", "blood_dark", o, ax, dep)
            at = lambda x, z, d: o + ax * x + V((0, 0, z)) + dep * d
            for d in (-.022, .022):
                for x in (.135, .268):
                    b.add(sg_sweep, [at(x, .665, d * .75), at(x, top(x) - .03, d * .75)], .005, "blood_dark", 4)
                for z in (.780, 1.130, 1.480):  # iron straps with round studs
                    b.add(sg_beam, [at(.008, z, d), at(.392, z, d)], .046, .012, "iron_dark")
                    b.add(sg_studs, [(at(x, z, d * 1.2), dep * d) for x in (.06, .20, .34)], .015, .014, "bone_ivory", 6)
            b.add(sg_sweep, [at(.335 + sin(R(a)) * .036, 1.300 + cos(R(a)) * .036, -.034) for a in range(0, 361, 45)], .009, "bone_ivory", 6, up=dep, cap=False)
            b.add(sg_sweep, [at(0, .600, 0), at(0, 1.720, 0)], .021, "iron_dark", 8)
        b.done("back_boss_gate")

    # ================================================================ the Hollow Regent: nobody in the helmet, and three orders on his flags
    if "regent" in want:
        C = {"iron_dark": "3B3448", "iron_grey": "8C7A52", "bone_ivory": "D9A441", "ember": "FFD24A", "cloth_bone": "EAE2CE", "blood_dark": "9A2E34", "cloth_white": "DAD3C6", "cloth_soot": "2C2936", "robe_charcoal": "2C2936"}
        h = SgHead("tbr", C)
        # the inside of the helmet, open at the front: dark all the way down, and two lights in it
        h.add(sg_grid, [[h.p(a, r, z, 1.06) for a in range(74, 287, 14)] for z, r in ((1.500, .098), (1.600, .124), (1.700, .130), (1.790, .120))], "shadow", hint=lambda p: V((0, hy, p.z)) - p)
        h.add(sg_grid, [[h.p(a, r, z, 1.06) for a in range(74, 287, 14)] for z, r in ((1.500, .106), (1.600, .132), (1.700, .138), (1.790, .130))], "cloth_soot", hint=lambda p: p - V((0, hy, p.z)))
        h.add(sg_ball, H(0, .035, 1.660), .100, "shadow", 12, 8, (1, .8, 1.35))
        for s in (1, -1):
            c = H(s * .042, -.052, 1.700)
            h.add(sg_sweep, [c + V((-s * .024, .004, -.008)), c + V((0, -.004, 0)), c + V((s * .028, .006, .012))], [.007, .0135, .004], "ember", 7)
        # a gold jaw, held on by its cords: the mouth is all that is left of him, and it is open
        F = SgFace(.128, .146, hy, [(0, 1.530, 22, .022, .030)])
        lo, hi = (lambda a: 1.505 + .080 * (abs(a) / 82) ** 1.6), (lambda a: 1.655 + .040 * (abs(a) / 82))
        ml, mh = (lambda a: 1.556 + .034 * (a / 34) ** 2), (lambda a: 1.624 - .000 * (a / 34) ** 2)
        for a0, a1, z0, z1 in ((-82, -34, lo, hi), (34, 82, lo, hi), (-34, 34, lo, ml), (-34, 34, mh, lambda a: 1.660 + .014 * sg_bump(a, 0, 16))):
            for off, back in ((0, False), (-.012, True)):
                h.add(lambda nm: F.sheet(nm, a0, a1, z0, z1, "shadow" if back else "bone_ivory", 8, 4, off))
        rim = [F.at(a, ml(a), .003) for a in range(-34, 35, 8)] + [F.at(a, mh(a), .003) for a in range(34, -35, -8)]
        h.add(sg_sweep, rim + [rim[0]], .009, "iron_grey", 6, cap=False)
        for k in range(-2, 3):  # teeth
            a = k * 11
            h.add(sg_sweep, [F.at(a, 1.626, .000), F.at(a, 1.600, .000)], [.0105, .008], "cloth_bone", 6)
        for s in (1, -1):
            h.add(lambda nm: F.brush(nm, [(s * 18, 1.650), (s * 44, 1.610), (s * 46, 1.550)], [.004, .010, .003], "iron_grey", .003, 6))
            h.add(sg_sweep, sg_curve([F.at(s * 20, 1.640, .006), F.at(s * 40, 1.622, .034), F.at(s * 48, 1.560, .050), F.at(s * 46, 1.470, .044)], 6), rr(.018, [.5, 1, .9, .6, 0], 6), "cloth_white", 6, cap=False)  # moustache
            h.add(sg_sweep, sg_curve([H(s * .150, -.020, 1.745), H(s * .142, -.060, 1.640), H(s * .078, -.130, 1.515), H(0, -.170, 1.492)], 7), .0095, "blood_dark", 6)
        h.add(sg_sweep, sg_curve([F.at(0, 1.520, .000), F.at(0, 1.490, .030), F.at(0, 1.400, .040), F.at(0, 1.320, .024)], 6), rr(.036, [.6, 1, 1, .7, 0], 6), "cloth_white", 7, flat=.6, up=V((0, 1, 0)), cap=False)
        h.kabuto("iron_dark", "iron_grey", rx=.152, ry=.166, zr=1.745, zt=1.945, ribs=12, brim=.052, flare=.130, drop=.200, lames=5)
        # a sun with a crescent round it, wide as his shoulders
        cr = [(sin(R(a)), -cos(R(a))) for a in range(-118, 119, 12)]
        n = len(cr) - 1
        h.add(sg_sweep, [H(x * .235, -.176 - .012 * abs(x), 2.040 + z * .215) for x, z in cr], [max(.0375 * sin(pi * (i / n)) ** .7, .001) for i in range(n + 1)], "bone_ivory", 8, up=V((0, 1, 0)), flat=.42, cap=False)
        h.add(sg_grid, [[H(sin(R(a)) * w, y, 2.030 + cos(R(a)) * w) for a in range(0, 360, 20)] for y, w in ((-.170, .002), (-.170, .072), (-.180, .080), (-.192, .076), (-.198, .060), (-.200, .002))], lambda r, c: "ember" if r > 2 else "bone_ivory", closed=True, hint=lambda p: p - H(0, -.184, 2.030))
        for s in (1, -1):  # turned back plates at the temples
            h.add(sg_sweep, sg_curve([H(s * .140, -.070, 1.742), H(s * .196, -.104, 1.752), H(s * .226, -.074, 1.786)], 5), [.034, .042, .042, .036, .026, .008], "blood_dark", 7, flat=.35, up=V((0, -.4, 1)), cap=False)
        for k, a in enumerate((130, 155, 180, 205, 230)):  # white hair from under the neck guard
            h.add(sg_sweep, sg_curve([h.p(a, .100, 1.640), h.p(a, .190, 1.560), h.p(a, .205, 1.380), h.p(a, .195, 1.180 + .04 * abs(k - 2))], 7), rr(.052, [.6, 1, 1, .85, .5, 0], 7), "cloth_white", 7, flat=.5, up=lambda p: V((p.x, p.y - hy, 0)), cap=False)
        h.done("head_boss_hollow")
        b = Back("trf", C)
        b.add(sg_beam, [Y(-.30, .185, 1.150), Y(.30, .185, 1.150)], .040, .036, "leather")
        for k, (x, lean, zt) in enumerate(((-.27, -.150, 2.16), (0, 0, 2.36), (.27, .150, 2.16))):  # KNEEL, RISE, BOW
            P = lambda t, z: Y(x + lean * (z - 1.05) / 1.1 + t, .190 + .030 * (k == 1), z)
            b.add(sg_sweep, [P(0, 1.05), P(0, 1.6), P(0, zt + .02)], .014, "leather", 7)
            b.add(sg_ball, P(0, zt + .034), .026, "bone_ivory", 8, 6)
            s = -1 if k == 0 else 1
            w, z1, z0 = .200, zt - .020, zt - .560
            half = (w / 2) if k == 1 else 0
            X = lambda u: s * (u * w + .010) if k != 1 else (u - .5) * w
            b.add(sg_sweep, [P(X(0) - (.02 if k == 1 else 0), z1), P(X(1) + s * .015, z1)], .010, "leather", 6)
            rows = [[P(X(u), z1 + (z0 - z1) * v - (.030 * abs(2 * u - 1) if v == 1 else 0)) + V((0, .012 * sin(v * 5 + u * 3), 0)) for u in (0, .25, .5, .75, 1)] for v in (0, .2, .4, .6, .8, 1)]
            mt = lambda r, c: "blood_dark" if r in (0, 4) else "cloth_bone"
            b.add(sg_grid, [[p + V((0, -.004, 0)) for p in r_] for r_ in rows], mt, hint=lambda p: V((0, -1, 0)))
            b.add(sg_grid, [[p + V((0, .004, 0)) for p in r_] for r_ in rows], mt, hint=lambda p: V((0, 1, 0)))
            zc = (z1 + z0) / 2 + .030
            ink = [[(.18, 0), (.50, .012), (.84, .002)], [(.40, -.120), (.52, 0), (.50, .130)], [(.46, .130), (.52, 0), (.40, -.120)]][k]  # a bar held level, a stroke up, a stroke down
            for d in (-1, 1):
                b.add(sg_sweep, sg_curve([P(X(u), zc + z) + V((0, d * .022, 0)) for u, z in ink], 6), rr(.026, [.4, .8, 1, .9, .5, .15] if k == 1 else [1, 1, .9, .7, .4, .1] if k == 2 else [.7, 1, 1, .8, .3], 6), "shadow", 6, flat=.35, up=V((0, 1, 0)))
        b.done("back_boss_orders")


_oni_tower_bosses()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
