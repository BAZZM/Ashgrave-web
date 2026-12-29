"""The masters of the dungeon halls: a head of its own for each, and the one or two pieces that make the outline (the rest of
their clothes are shared parts; who wears what is WEAR in tools/tailor_import.py, and docs/DUNGEONS.md says who they are).
MASTERS=heron,dashi draws only those."""


def _oni_masters():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    log(f"head centre y {hy:.3f}")
    want = os.environ.get("MASTERS", "heron,wickkeeper,unwritten,thirteenth,shears,thunderhide,glassblower,dashi").split(",")
    arc = lambda u, k=1.0: sin(pi * min(max(u, 0), 1)) ** k
    UP, FRONT = V((0, 0, 1)), V((0, -1, 0))
    cv = lambda pts, n: sg_curve([V(p) for p in pts], n)

    def rr(r, prof, n):
        """n + 1 radii: r times prof stretched over the path."""
        return [float(x) * r for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(prof)), prof)]

    def turned_face(prof, k=1.12):
        """A surface to paint on that follows a lathe's profile [(z, r)]."""
        f = SgFace(1, 1, hy, [])
        zs, rs = zip(*sorted(prof))
        f.at = lambda an, z, off=0.0: (lambda r: V((sin(R(an)) * (r + off), hy - cos(R(an)) * (r * k + off), z)))(float(np.interp(z, zs, rs)))
        return f

    def spun(name, c, ax, prof, mat, seg=12, up=UP):
        """A solid turned about ax: prof [(along, radius)], mat(row, column) or a name. Its ends close if the radius is small."""
        ax = V(ax).normalized()
        a = (up - ax * up.dot(ax)).normalized() if abs(up.dot(ax)) < .98 else ax.orthogonal().normalized()
        b = ax.cross(a)
        c = V(c)
        rows = [[c + ax * t + (a * cos(2 * pi * j / seg) + b * sin(2 * pi * j / seg)) * max(r, .0005) for j in range(seg)] for t, r in prof]
        o = sg_grid(name, rows, mat, closed=True)
        _civ_weld(o)
        b_ = _sbm.new(); b_.from_mesh(o.data)
        _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        b_.to_mesh(o.data); b_.free()
        return o

    def comma(name, c, ax, r, mat, turn=0.0, off=.004, n=7, run=165, fat=.27):
        """A thunder comma lying on a disc of middle c that faces ax: a round head and a tail that runs round the rim."""
        ax = V(ax).normalized()
        a = (UP - ax * UP.dot(ax)).normalized()
        b = ax.cross(a)
        pts, rad = [], []
        for i in range(n + 1):
            t = i / n
            an = R(turn + run * t)
            q = r * (.50 + .32 * t ** .7)
            pts.append(V(c) + ax * off + (a * cos(an) + b * sin(an)) * q)
            rad.append(r * fat * (1 - t) ** .85 * (.72 if i == 0 else 1))
        rad[-1] = 0
        return sg_sweep(name, pts, rad, mat, 6, flat=.22, up=ax)

    def inked(face, pts, rad, mat, off=.006, n=12, k=1.0):
        """A flat stroke of ink on a face through (angle, z) points, rad metres to each side of the line."""
        def make(nm):
            cu = sg_curve([V((p[0], p[1], 0)) for p in pts], n)
            wd = [float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(rad)), rad)]
            per = max((face.at(1, pts[0][1]) - face.at(0, pts[0][1])).length, 1e-4)  # metres in a degree
            rows = []
            for i, q in enumerate(cu):
                t = cu[min(i + 1, n)] - cu[max(i - 1, 0)]
                d = V((-t.y, t.x * per, 0)).normalized()
                rows.append([face.at(q.x + d.x * wd[i] * x / per, q.y + d.y * wd[i] * x, off) for x in (1, 0, -1)])
            return sg_grid(nm, rows, mat, hint=lambda p: p - V((0, hy + .02, p.z)))
        return make

    def stone(name, c, h, r, mat, lean=(0, 0), seed=0, seg=9, moss=None, flat=.72):
        """A rough standing stone: an uneven pillar with a round, sloping top."""
        rnd = np.random.RandomState(seed)
        ph = rnd.uniform(0, 2 * pi, 4)
        rows = []
        for t, q in ((-.06, .80), (.10, 1.0), (.42, .98), (.74, .84), (.92, .60), (1.0, .26)):
            row = []
            for j in range(seg):
                a = 2 * pi * j / seg
                w = r * q * (1 + .13 * cos(2 * a + ph[0]) + .07 * cos(3 * a + ph[1] + 2 * t) + .04 * cos(5 * a + ph[2]))
                x, y = sin(a) * w, -cos(a) * w * flat
                row.append(V(c) + V((x + lean[0] * t * h, y + lean[1] * t * h, t * h + .22 * r * sin(a + ph[3]) * sg_ss(.5, 1, t))))
            rows.append(row)
        rows.append([sum(rows[-1], V()) / seg + V((0, 0, .03 * h))] * seg)
        return sg_grid(name, rows, lambda k, c_: moss if moss and k == 0 else mat, closed=True,
                       hint=lambda p: p - V(c) - V((lean[0] * (p.z - c[2]), lean[1] * (p.z - c[2]), h * .45)))

    def rings(face, an, z, radii, t, mat, gap=0, n=16, off=.004):
        """(path, radius) of cup marks: rings cut round a point of a face; gap leaves the bottom open."""
        out = []
        for r in radii:
            pts = []
            for i in range(n + 1):
                a = R(180 + gap / 2 + (360 - gap) * i / n)
                p0 = face.at(an, z)
                k = _sm.degrees(r * sin(a) / max(.02, (p0 - V((0, hy, z))).length))
                pts.append(face.at(an + k, z + r * cos(a), off))
            out.append((pts, t))
        return out

    # ================================================================ the Still Heron: the bird's own long neck and beak, and its folded wings
    if "heron" in want:
        C = {"cloth_slate": "E2DCCB", "cloth_navy": "20263F", "iron_grey": "8FA3BA", "cloth_bone": "C8D4DE", "bone_ivory": "D9A441", "ember": "3FE0B0"}
        h = SgHead("her", C)
        h.add(sg_sweep, cv([(0, hy + .015, 1.440), (0, hy + .040, 1.560), (0, hy + .052, 1.690), (0, hy + .030, 1.800), (0, hy - .010, 1.880)], 8),
              rr(1, [.094, .072, .058, .056, .064], 8), "cloth_slate", 12, up=FRONT)
        c0, ax = V((0, hy - .020, 1.895)), (.088, .140, .084)

        def E(an, el, off=0.0):
            d = V((sin(R(an)) * cos(R(el)), -cos(R(an)) * cos(R(el)), sin(R(el))))
            return c0 + V((d.x * ax[0], d.y * ax[1], d.z * ax[2])) + d * off
        h.add(sg_ball, c0, 1.0, "cloth_slate", 14, 9, ax)
        # the beak: long, a little open, pointing down his nose at you
        b0, b1, b2 = V((0, hy - .120, 1.890)), V((0, hy - .330, 1.775)), V((0, hy - .560, 1.585))
        h.add(sg_sweep, sg_curve([b0, b1, b2], 7), rr(.052, [1, .92, .74, .56, .40, .22, 0], 7), "bone_ivory", 8, flat=.9, cap=False)
        h.add(sg_sweep, sg_curve([b0 + V((0, .010, -.030)), b1 + V((0, .030, -.036)), b2 + V((0, .070, .006))], 6), rr(.036, [1, .9, .7, .45, 0], 6), "iron_dark", 6, cap=False)
        for sg in (1, -1):
            # one stroke of ink from the beak over the eye that leaves the head as a plume
            h.add(sg_sweep, sg_curve([E(sg * 16, 6, .000), E(sg * 40, 26, .004), E(sg * 88, 36, .006), E(sg * 140, 30, .012), V((sg * .060, hy + .270, 1.975)), V((sg * .105, hy + .400, 1.900)), V((sg * .135, hy + .440, 1.720)), V((sg * .125, hy + .420, 1.560))], 16),
                  rr(.034, [.25, .80, 1.0, .95, .80, .66, .60, .40, 0], 16), "cloth_navy", 6, flat=.55, up=lambda p: (p - c0), cap=False)
            h.add(sg_ball, E(sg * 40, 6, -.004), .021, "shadow", 8, 5)
            h.add(sg_ball, E(sg * 38, 6, .010), .0135, "ember", 7, 4)
        h.add(sg_sweep, cv([(0, hy + .080, 1.955), (0, hy + .230, 2.060), (0, hy + .390, 2.010), (0, hy + .470, 1.830)], 8), rr(.026, [.7, 1, .8, .45, 0], 8), "cloth_navy", 6, cap=False)
        # the long feathers at the foot of the neck
        for a, L, r in ((0, .150, .036), (26, .130, .034), (-26, .130, .034), (54, .110, .033), (-54, .110, .033), (84, .10, .032), (-84, .10, .032), (120, .10, .034), (-120, .10, .034), (180, .10, .040)):
            q = h.p(a, .070, 1.560)
            h.add(sg_sweep, sg_curve([q, h.p(a, .140, 1.505), h.p(a, .186 if abs(a) < 60 else .165, 1.505 - L)], 5), rr(r, [.6, 1, 1, .7, 0], 5), "iron_grey" if a in (0, 54, -54, 180) else "cloth_bone", 6, flat=.45, up=lambda p: p - V((0, hy, p.z)), cap=False)
        h.done("head_heron")
        sg_paint(C)
        o = []
        for sg in (1, -1):
            j0, j1 = V((sg * .085, .185, 1.330)), V((sg * .330, .205, 1.620))  # by the spine, and the bend of the wing over the shoulder
            for k, (x, z, r, m_) in enumerate(((.060, .440, .050, "cloth_navy"), (.150, .400, .056, "cloth_navy"), (.245, .430, .058, "cloth_navy"), (.335, .530, .058, "cloth_navy"), (.410, .680, .054, "cloth_navy"), (.465, .860, .046, "cloth_navy"))):
                a = j0.lerp(j1, .25 + .15 * k)
                tip = V((sg * x, .330 - .010 * k, z))
                o.append(sg_sweep(f"wing_p{sg}{k}", sg_curve([a, a.lerp(tip, .5) + V((sg * .030, .070, 0)), tip], 5), rr(r, [.6, .95, 1.05, .95, .3], 5), m_, 6, flat=.30, up=V((sg * .25, 1, 0))))
            for k in range(5):
                a = j0.lerp(j1, .18 + .20 * k)
                tip = V((sg * (.085 + .088 * k), .375 - .012 * k, .860 + .035 * k + .018 * k * k))
                o.append(sg_sweep(f"wing_c{sg}{k}", sg_curve([a, a.lerp(tip, .5) + V((sg * .030, .105, 0)), tip], 4), rr(.064, [.7, 1, 1.05, .9, .3], 4), "iron_grey", 6, flat=.36, up=V((sg * .25, 1, 0))))
            o.append(sg_sweep(f"wing_arm{sg}", sg_curve([V((sg * .040, .165, 1.260)), j0 + V((sg * .02, .055, .06)), j1.lerp(j0, .35) + V((0, .050, .05)), j1 + V((0, .010, .010)), j1 + V((sg * .065, .010, -.110)), j1 + V((sg * .095, .030, -.260))], 9),
                              rr(.074, [.6, .9, 1, 1, .8, .25], 9), "cloth_bone", 8, flat=.75, up=V((0, 1, 0))))
        sg_plain("back_heron_wings", o)

    # ================================================================ the Wickkeeper: a lit paper lantern under a candle snuffer, and his flock
    if "wickkeeper" in want:
        C = {"robe_charcoal": "33242B", "cloth_slate": "A3442B", "iron_grey": "D9A441", "cloth_bone": "E8D9B0", "leather": "B8642A", "cloth_soot": "241C24", "ember": "FFB347"}
        h = SgHead("wic", C)
        big = [(1.496 + .324 * t, .080 + .078 * sin(pi * (.04 + .92 * t)) ** .62) for t in np.linspace(0, 1, 12)]
        prof, mats = [], []
        for i, (z, r) in enumerate(big):  # paper on fine hoops
            if i in (2, 4, 6, 8):
                prof += [(z - .0035, r), (z + .0035, r)]; mats += ["leather", "ember"]
            else:
                prof += [(z, r)]; mats += ["ember"]
        h.lathe(prof, lambda r, c: mats[r], 18, 1.0)
        h.lathe([(1.470, .050), (1.468, .088), (1.486, .098), (1.508, .092), (1.512, .060)], "robe_charcoal", 14, 1.0)
        F = turned_face(prof, 1.0)
        for sg in (1, -1):  # he is counting: eyes narrowed, mouth pursed
            h.add(lambda nm: F.lens(nm, sg * 11, sg * 50, lambda u: 1.668 + .012 * u - .006 * arc(u), lambda u: 1.674 + .034 * u ** .8 * (1 - u ** 7) + .010 * arc(u), "shadow", .005, 9))
            h.add(lambda nm: F.lens(nm, sg * 25, sg * 35, lambda u: 1.683 - .007 * arc(u, .5), lambda u: 1.683 + .007 * arc(u, .5), "ember", .010, 5))
        h.add(lambda nm: F.lens(nm, -9, 9, lambda u: 1.592 - .012 * arc(u, .5), lambda u: 1.592 + .012 * arc(u, .5), "shadow", .005, 6))
        # the snuffer: a tall bell with a brass lip and its handle
        bend = lambda z: .30 * max(z - 1.90, 0) ** 1.5
        h.lathe([(1.760, .120), (1.742, .166), (1.746, .180), (1.782, .180), (1.788, .170), (1.860, .160), (1.930, .140), (1.990, .110), (2.035, .070), (2.056, .036), (2.064, .003)],
                lambda r, c: "shadow" if r == 0 else "iron_grey" if r in (1, 2, 3) else "robe_charcoal", 18, 1.0)
        for v in h.o[-1].data.vertices:
            v.co.y += bend(v.co.z)
        h.add(sg_ball, V((0, hy + bend(2.08), 2.084)), .036, "iron_grey", 10, 6)
        h.add(sg_sweep, cv([(.160, hy - .010, 1.766), (.245, hy - .010, 1.764), (.345, hy, 1.786), (.420, hy, 1.860), (.408, hy, 1.950), (.335, hy, 1.962), (.314, hy, 1.895), (.360, hy, 1.872)], 14), [.013] * 14 + [.016], "iron_grey", 6)
        h.done("head_wickkeeper")
        sg_paint(C)
        rail = lambda a: V((sin(R(a)) * .520, .250, 1.330 + cos(R(a)) * .430))
        o = [sg_sweep("rack_rail", [rail(a) for a in range(-104, 105, 13)], .020, "robe_charcoal", 7, up=V((0, 1, 0))),
             sg_sweep("rack_post", [V((0, .180, 1.100)), V((0, .235, 1.250)), V((0, .250, 1.500)), rail(0)], [.030, .026, .022, .020], "robe_charcoal", 7),
             sg_sweep("rack_cross", [rail(-104), V((-.25, .235, 1.200)), V((0, .225, 1.190)), V((.25, .235, 1.200)), rail(104)], .018, "robe_charcoal", 6),
             sg_ball("rack_boss", V((0, .180, 1.190)), .056, "iron_grey", 9, 5, (1.2, .7, 1))]
        for k, a in enumerate((-96, -68, -40, 0, 40, 68, 96)):
            p, L = rail(a), (.115, .150, .120, .135, .160, .110, .140)[k]
            o.append(spun(f"rack_dish{k}", p, UP, [(.006, .010), (.014, .046), (.030, .050), (.030, .028)], "iron_grey", 8))
            o.append(spun(f"rack_candle{k}", p, UP, [(.020, .028), (L, .027), (L + .010, .018), (L + .008, .0)], "cloth_bone", 7))
            q = p + V((0, 0, L))
            o.append(sg_sweep(f"rack_flame{k}", [q, q + V((0, 0, .030)), q + V((.003, 0, .066)), q + V((-.004, 0, .115))], [.010, .026, .019, 0], "ember", 6, cap=False))
        sg_plain("back_wickkeeper_candles", o)

    # ================================================================ the Unwritten: a blank mask with one stroke on it, and a brush for a topknot
    if "unwritten" in want:
        C = {"cloth_slate": "EFE7D2", "cloth_bone": "EFE7D2", "cloth_navy": "20222E", "leather": "B8A47A", "iron_grey": "20222E", "ember": "D23A2A"}
        h = SgHead("unw", C)
        h.lining(.100)
        h.scalp("cloth_navy", .128, 1.56, 1.885, 1.845)
        F = SgFace(.112, .118, hy, [(0, 1.67, 60, .15, .030), (0, 1.655, 12, .055, .008)])
        zc, zr, n = 1.668, .178, 24
        rows = []
        for s, off in ((0.02, .0), (.30, 0), (.58, 0), (.82, 0), (.96, -.002), (1.0, -.014), (.96, -.026)):
            rows.append([F.at(78 * s * sin(2 * pi * j / n) * (1 - .10 * (cos(2 * pi * j / n) < 0) * cos(2 * pi * j / n) ** 2), zc + zr * s * cos(2 * pi * j / n), off) for j in range(n)])
        h.add(sg_grid, rows, lambda r, c: "leather" if r >= 5 else "cloth_slate", closed=True, hint=lambda p: p - V((0, hy + .05, zc)))
        # the first stroke of a name: pressed hard, drawn down, and left
        h.add(inked(F, [(27, 1.768), (17, 1.776), (5, 1.738), (-2, 1.680), (-12, 1.618), (-27, 1.578), (-38, 1.572)], [.012, .030, .033, .026, .025, .027, .019, .003], "cloth_navy", .004, 16))
        for dz in (.012, -.013):  # where the bristles parted
            h.add(inked(F, [(-31, 1.576 + dz), (-41, 1.576 + dz * 1.3), (-49, 1.584 + dz * 1.5)], [.004, .004, .001], "cloth_navy", .004, 4))
        # hair drawn up into a writing brush, dipped
        h.lathe([(1.850, .046), (1.862, .060), (1.885, .056), (1.960, .054), (1.972, .060), (1.985, .050)], lambda r, c: "ember" if r in (0, 4) else "leather", 12, 1.0)
        prof = [(1.975, .046), (2.020, .072), (2.080, .083), (2.150, .076), (2.165, .076), (2.230, .054), (2.300, .024), (2.350, .001)]
        h.lathe(prof, lambda r, c: "cloth_navy" if r >= 3 + (c % 4 < 2) else "cloth_slate", 12, 1.0)
        for v in [*h.o[-1].data.vertices, *h.o[-2].data.vertices]:
            t = max(v.co.z - 1.86, 0)
            v.co.y += .060 + .30 * t - .85 * max(t - .22, 0) ** 1.4
        for sg in (1, -1):
            for an, z0, out, fall, r, sw in ((96, 1.800, .040, .420, .050, -4), (134, 1.780, .030, .330, .052, -10)):
                h.lock(sg * an, z0, out, fall, r, "cloth_navy", .108, .010, sg * sw, n=6, tip=1.0)
        h.done("head_unwritten")
        sg_paint(C)
        # a book of blank pages opened behind the head, and the roll of paper that hangs from it
        cr, o, nf = V((0, .185, 1.420)), [], 22
        rows = []
        for r, y in ((.10, .0), (.27, .055), (.440, .100), (.462, .104)):
            rows.append([cr + V((sin(R(-112 + 224 * i / nf)) * r * 1.02, .070 + y * .5 + (.030 if i % 2 else -.022) * (r / .46), cos(R(-112 + 224 * i / nf)) * r)) for i in range(nf + 1)])
        back = [[p + V((0, .014, 0)) for p in row] for row in rows]
        o.append(sg_grid("page_fan", rows, lambda r, c: "cloth_navy" if r == 2 else "cloth_slate", hint=lambda p: FRONT))
        o.append(sg_grid("page_back", back, lambda r, c: "cloth_navy" if r == 2 else "cloth_bone", hint=lambda p: V((0, 1, 0))))
        o.append(sg_sweep("page_rim", [(a_ + b_) / 2 for a_, b_ in zip(rows[-1], back[-1])], .010, "cloth_navy", 5, up=V((0, 1, 0))))
        rl = V((0, .270, 1.330))
        o.append(sg_sweep("roll", [rl + V((x, 0, 0)) for x in (-.200, -.196, .196, .200)], [.046, .056, .056, .046], "cloth_slate", 10))
        for sg in (1, -1):
            o.append(sg_sweep(f"roll_end{sg}", [rl + V((sg * x, 0, 0)) for x in (.196, .232, .246, .262)], [.020, .020, .034, .026], "leather", 8))
        sh = []
        for i in range(13):
            t = i / 12
            sh.append((V((0, .322 + .080 * t + .030 * sin(7.5 * t), 1.330 - .800 * t)), .185 + .012 * sin(5 * t)))
        for dy, nn, m_ in ((0, 1, "cloth_slate"), (-.012, -1, "cloth_bone")):
            o.append(sg_grid(f"sheet{nn}", [[p + V((x * w, dy + .018 * x * x, 0)) for x in (-1, -.93, 0, .93, 1)] for p, w in sh], lambda r, c, m_=m_: "cloth_navy" if c in (0, 3) else m_, hint=lambda p, nn=nn: V((0, nn, 0))))
        e0 = sh[-1][0]
        o.append(sg_sweep("sheet_rod", [e0 + V((x, 0, 0)) for x in (-.215, -.205, .205, .215)], [.012, .020, .020, .012], "leather", 7))
        sg_plain("back_unwritten_pages", o)
        spec = [("a", -21, 21, "lr", False), ("b", 28, 66, "l", False), ("c", -66, -28, "r", False), ("d", 74, 114, "l", False), ("e", -114, -74, "r", False), ("f", 122, 176, "l", True), ("g", -176, -122, "r", True)]
        sg_plain("skirt_unwritten_sheets", sg_tassets("skunw_", spec, 1.000, .440, 1, "cloth_slate", "cloth_navy", off=.104, bloom=.36, cols=4, lift=.010))

    # ================================================================ the Thirteenth: a standing stone that stood up, wearing the twelve
    if "thirteenth" in want:
        C = {"iron_grey": "7C847F", "iron_black": "4F565C", "verdigris": "56705A", "ember": "3FE0B0", "robe_charcoal": "333A44", "cloth_bone": "D9D2BE"}
        h = SgHead("thi", C)
        prof = [(1.440, .118), (1.470, .150), (1.560, .164), (1.660, .168), (1.760, .160), (1.860, .152), (1.960, .142), (2.050, .130), (2.130, .108), (2.180, .070), (2.196, .003)]
        wob = lambda a, i: 1 + (.070 * cos(R(2 * a + 30)) + .060 * cos(R(3 * a + 70 + 9 * i)) + .030 * cos(R(5 * a + 50 * i))) * (.4 + .6 * abs(sin(R(a / 2))))
        h.lathe(prof, lambda r, c: "iron_black" if r == 0 else "iron_grey", 18, 1.0, wob)
        F = turned_face(prof, 1.0)
        at0 = F.at
        F.at = lambda an, z, off=0.0: at0(an, z, off + .004)

        def tip(v):  # it leans, and its top slopes away to one side
            t = max(v.co.z - 1.55, 0)
            v.co.x += .10 * t + .10 * t * t
            v.co.y += .10 * t
            v.co.z -= (.95 * v.co.x + .035 * cos(18 * v.co.x)) * sg_ss(1.93, 2.15, v.co.z)
        # the crack it looks out of
        zlo, zhi = (lambda u: 1.655 + .016 * sin(5 * u) - .030 * arc(u, .7)), (lambda u: 1.660 + .016 * sin(5 * u) + .030 * arc(u, .7))
        h.add(lambda nm: F.lens(nm, -56, 56, zlo, zhi, "shadow", .006, 14))
        for sg in (1, -1):
            h.add(lambda nm: F.lens(nm, sg * 13, sg * 37, lambda u: 1.654 + .006 * u - .008 * arc(u), lambda u: 1.656 + .014 * u + .013 * arc(u, .8), "ember", .012, 6))
        h.add(lambda nm: F.brush(nm, [(-66, 1.700), (-30, 1.712), (0, 1.704), (32, 1.722), (66, 1.704)], [.004, .020, .016, .022, .004], "iron_grey", .004, 10, 6, flat=.7))
        # the cup and its rings, with the groove that runs out of them
        h.add(sg_ball, F.at(-4, 1.905, .000), .021, "ember", 9, 5, (1, .6, 1))
        for pts, t in rings(F, -4, 1.905, (.048, .082), .0095, "ember", 0):
            h.add(sg_sweep, pts, t, "ember", 5, up=lambda p: p - V((0, hy, p.z)), flat=.6, cap=False)
        h.add(lambda nm: F.brush(nm, [(-4, 1.900), (-16, 1.862), (-30, 1.822), (-40, 1.770)], [.008, .010, .009, .002], "ember", .002, 5, 5, flat=.6))
        for a, z, r in ((70, 1.500, .062), (112, 1.505, .070), (-100, 1.500, .066), (-60, 1.490, .048), (160, 1.50, .06), (-150, 1.510, .066)):
            h.add(sg_ball, F.at(a, z, -.020), r, "verdigris", 8, 5, (1, 1, .62))
        for o_ in h.o:
            for v in o_.data.vertices:
                tip(v)
            o_.data.update()
        h.done("head_thirteenth")
        sg_paint(C)
        # the twelve, in their ring, on a collar of turf across his shoulders
        ring = lambda a, k=1.0: V((sin(R(a)) * .330 * k, .085 - cos(R(a)) * .210 * k, 1.545 - .060 * abs(sin(R(a))) ** 3 + .010 * cos(R(a))))
        o = [sg_sweep("ring_turf", [ring(a) for a in range(62, 299, 14)], rr(.056, [.7, 1, 1.05, 1.05, 1, .7], 16), "verdigris", 7, flat=.62, up=UP)]
        for k in range(12):
            a = 66 + 228 * k / 11
            p = ring(a, 1.03)
            H = (.190, .150, .215, .170, .240, .200, .230, .160, .220, .145, .200, .175)[k]
            o.append(stone(f"ring_{k}", p, H, (.050, .046, .054, .044, .056, .052, .054, .046, .054, .044, .052, .048)[k], "iron_grey" if k % 3 else "iron_black", (.10 * sin(R(a)) + .05 * (-1) ** k, .10 * -cos(R(a))), k + 3, 7))
        for sg in (1, -1):
            o.append(sg_sweep(f"ring_hold{sg}", [ring(180 + sg * 40), V((sg * .150, .200, 1.440)), V((sg * .110, .150, 1.330))], [.034, .040, .026], "iron_black", 6))
        sg_plain("back_thirteenth_ring", o)
        for sd, sg in (("l", 1), ("r", -1)):
            c, rnd = V((sg * .265, .065, 1.455)), np.random.RandomState(5 + sg)
            ph = rnd.uniform(0, 6.28, 3)
            b = sg_ball(f"sho_{sd}", c, .150, lambda t, a: "iron_grey", 12, 8, (1.0, .98, .86))
            for v in b.data.vertices:
                d = v.co - c
                an = _sm.atan2(d.y, d.z)
                v.co = c + d * (1 + .07 * cos(3 * an + ph[0]) + .06 * cos(5 * d.x * 6 + ph[1]))
                if (v.co.x - sg * .165) * sg < 0:  # flat where it meets the neck
                    v.co.x = sg * .165
            b.data.update()
            o = [b]
            top = V((.45 * sg, -.35, .85)).normalized()
            f0 = top.orthogonal().normalized(); g0 = top.cross(f0)
            for q, t in ((.052, .010),) + (((.088, .010),) if sg > 0 else ()):
                pts = []
                for i in range(15):
                    d = (top * .148 + (f0 * cos(2 * pi * i / 14) + g0 * sin(2 * pi * i / 14)) * q).normalized()
                    ok, loc, nn, _ = b.ray_cast(c + d * .4, -d)
                    pts.append((loc if ok else c + d * .15) + d * .003)
                o.append(sg_sweep(f"sho_ring{sd}{q}", pts, t, "ember", 5, up=top, flat=.6, cap=False))
            ok, loc, nn, _ = b.ray_cast(c + top * .4, -top)
            o.append(sg_ball(f"sho_cup{sd}", loc if ok else c + top * .148, .019, "ember", 7, 4))
            sg_plain(f"shoulder_{sd}_thirteenth_stone", o)

    # ================================================================ Grandfather Shears: a bonsai on his head, roots for a beard
    if "shears" in want:
        C = {"skin": "9A8A6A", "leather": "6B4A2E", "cloth_slate": "4F6B45", "cloth_navy": "2E3A4A", "iron_grey": "8FA08A", "verdigris": "6E8F5A", "iron_dark": "3F4A3A", "ember": "3FE0B0", "cloth_bone": "C9B98A"}
        h = SgHead("she", C)
        h.lining(.100)
        B = SgFace(.118, .130, hy, [(0, 1.665, 8, .030, .018), (-34, 1.640, 15, .022, .020), (34, 1.640, 15, .022, .020), (-22, 1.728, 20, .014, .022), (22, 1.728, 20, .014, .022), (-24, 1.690, 13, .012, -.012), (24, 1.690, 13, .012, -.012)])
        h.add(lambda nm: B.sheet(nm, -180, 180, lambda a: 1.560, lambda a: 1.825, "skin", 20, 8))
        h.add(sg_ball, B.at(0, 1.650, .006), .036, "skin", 9, 6, (1.05, 1.1, .9))
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 10, sg * 42, lambda u: 1.684 - .004 * u - .008 * arc(u), lambda u: 1.690 - .006 * u + .015 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 15, sg * 36, lambda u: 1.686 - .004 * u - .003 * arc(u), lambda u: 1.687 - .004 * u + .011 * arc(u, .8), "ember", .010, 5))
            h.add(lambda nm: B.brush(nm, [(sg * 5, 1.716), (sg * 24, 1.742), (sg * 48, 1.726), (sg * 60, 1.690)], [.016, .026, .024, .004], "verdigris", .006, 6))
            h.add(sg_sweep, sg_curve([B.at(sg * 4, 1.622, .012), B.at(sg * 24, 1.622, .030), B.at(sg * 44, 1.580, .040), B.at(sg * 50, 1.520, .050)], 6), rr(.026, [.8, 1, .8, .5, 0], 6), "leather", 6, cap=False)
        # the beard: thick roots that divide as they go down
        for a, L, r, sw in ((0, .400, .044, 8), (15, .330, .036, -10), (-15, .350, .036, -14), (31, .290, .036, 14), (-31, .280, .036, 0), (50, .240, .034, -12), (-50, .230, .034, 10), (72, .170, .030, 4), (-72, .180, .030, -4)):
            q0 = B.at(a, 1.605, -.006)
            d = B.nrm(a)
            pts = [q0, q0 + d * .030 + V((0, 0, -.060)), q0 + d * .060 + V((sin(R(sw * 4)) * .040, -.030, -L * .50)), q0 + d * .070 + V((-sin(R(sw * 4)) * .030, -.060, -L * .80)), q0 + d * .090 + V((sin(R(sw * 5)) * .030, -.085, -L))]
            h.add(sg_sweep, sg_curve(pts, 6), rr(r, [.8, 1, .86, .60, .36, 0], 6), "leather", 5, cap=False)
        for a in (104, -104, 136, -136, 168, -168):
            h.lock(a, 1.800, .030, (.42, .50, .56)[(abs(a) - 104) // 32], .046, "leather", .118, -.010, (6 if a > 0 else -6), n=5)
        # the dish he wears for a hat
        h.lathe([(1.785, .100), (1.790, .140), (1.812, .182), (1.862, .214), (1.878, .232), (1.900, .232), (1.904, .208), (1.892, .200)], lambda r, c: "iron_grey" if r in (3, 4, 5) else "cloth_navy", 18, 1.0)
        h.lathe([(1.888, .204), (1.922, .150), (1.945, .070), (1.950, .002)], "verdigris", 14, 1.0)
        tr = [(-.045, hy + .010, 1.915), (-.080, hy + .005, 1.990), (-.010, hy - .010, 2.060), (.050, hy + .000, 2.120), (.030, hy + .010, 2.200), (-.010, hy + .010, 2.250)]
        h.add(sg_sweep, cv(tr, 9), rr(.050, [1.25, .90, .78, .62, .50, .30], 9), "leather", 7)
        h.add(sg_sweep, cv([(-.020, hy - .008, 2.050), (-.120, hy - .020, 2.080), (-.200, hy - .020, 2.095)], 4), rr(.026, [1, .8, .5], 4), "leather", 6)
        h.add(sg_sweep, cv([(.050, hy, 2.115), (.130, hy + .010, 2.125), (.190, hy + .010, 2.150)], 4), rr(.024, [1, .8, .5], 4), "leather", 6)
        for r_, a in ((.050, 20), (.050, 150), (.045, 250)):
            h.add(sg_sweep, cv([(-.050, hy + .010, 1.965), (-.050 + sin(R(a)) * .055, hy + .01 - cos(R(a)) * .055, 1.945), (-.050 + sin(R(a)) * .115, hy + .01 - cos(R(a)) * .115, 1.905)], 3), [.022, .020, .016, .006], "leather", 5)
        pad = lambda t, a: "iron_dark" if t > .66 else "cloth_slate"
        for x, y, z, r, s_ in ((-.205, -.020, 2.130, .115, (1.05, .85, .52)), (.200, .010, 2.185, .110, (1.05, .85, .52)), (-.015, .010, 2.295, .145, (1.10, .88, .56)), (.070, -.090, 2.080, .070, (1.1, .9, .52))):
            c = V((x, hy + y, z))
            h.add(sg_ball, c, r, pad, 11, 6, s_)
            for v in h.o[-1].data.vertices:  # clipped into soft lobes, flat beneath
                a = _sm.atan2(v.co.x - x, -(v.co.y - hy - y))
                q = 1 + .09 * cos(5 * a + x * 30)
                v.co.x, v.co.y = x + (v.co.x - x) * q, hy + y + (v.co.y - hy - y) * q
                v.co.z = max(v.co.z, z - r * .30)
        h.done("head_shears")
        sg_paint(C)
        sg_plain("back_shears_mino", [sg_plates("bshe_cape", lambda s, u: (sg_trunk(R(100 + 160 * u), 1.470 - .480 * s, .050 + .120 * s)[0] + V((0, 0, .030 * (2 * u - 1) ** 2 * (1 - s))), sg_trunk(R(100 + 160 * u), 1.40, 0)[1]), 4, 12, "cloth_bone", "leather", lift=.018, edge=.26, thick=.016)])
        # the shears: two leaf blades on one round pin, a loop at the end of each handle
        sg_paint({"steel": "9AA79A", "cloth_bone": "D8DAD0", "iron_dark": "3F4A3A", "leather": "6B4A2E", "iron_grey": "C9A24A", "blood_dark": "B3342A"})
        o, zp = [], .400
        for sg in (1, -1):
            X = -sg * .011  # one blade each side of the other
            rows, m = [], 9
            for i in range(m + 1):
                t = i / m
                c = V((X, sg * (.020 + .125 * t - .020 * sin(pi * t)), zp - .020 + .930 * t))
                w = .006 + .082 * (sin(pi * min(.16 + .84 * t, 1)) ** .62 if t < 1 else 0)
                th = .012 * (1 - .5 * t)
                rows.append([c + V((x * th, sg * q * w, 0)) for x, q in ((1, -.35), (1.1, .25), (.5, .62), (-.5, .62), (-1.1, .25), (-1, -.35), (0, -.62))])
            cen = [sum(r_, V()) / 7 for r_ in rows]
            rows = [[cen[0]] * 7] + rows + [[cen[-1] + V((0, 0, .012))] * 7]
            o.append(sg_grid(f"sh_blade{sg}", rows, lambda r, c: "cloth_bone" if c in (0, 5, 6) else "steel", closed=True, hint=lambda p, cen=cen: (p - min(cen, key=lambda q: (q - p).length)) + V(((p.x - X) * 6, 0, 0))))
            hp = cv([(X, sg * .030, zp + .030), (X, -sg * .004, zp - .070), (X * .8, -sg * .026, zp - .200), (0, -sg * .024, 0), (0, -sg * .030, -.160), (0, -sg * .062, -.250)], 12)
            o.append(sg_sweep(f"sh_arm{sg}", hp, rr(.022, [1.2, 1.1, 1, 1, 1, .95], 12), "iron_dark", 7, up=V((1, 0, 0))))
            o.append(sg_sweep(f"sh_grip{sg}", [V((0, -sg * .024, z)) for z in (.130, .120, -.110, -.120)], [.022, .029, .029, .022], "leather", 8, up=V((1, 0, 0))))
            lc = V((0, -sg * .100, -.350))
            o.append(sg_sweep(f"sh_loop{sg}", [lc + V((0, sin(2 * pi * i / 14) * .082, cos(2 * pi * i / 14) * .108)) for i in range(15)], .021, "iron_dark", 7, up=V((1, 0, 0)), cap=False))
        o.append(spun("sh_pin", (-.034, 0, zp - .015), (1, 0, 0), [(0, 0), (.004, .030), (.012, .036), (.056, .036), (.064, .030), (.068, 0)], "iron_grey", 10))
        o.append(sg_ball("sh_cord", V((0, 0, -.225)), .030, "blood_dark", 8, 5))
        sg_plain("wpn_shears_giant", o)

    # ================================================================ Old Thunderhide: a storm of curls, a drum for a belly and seven at his back
    if "thunderhide" in want:
        C = {"skin": "6F6A8C", "cloth_bone": "E2D6B8", "cloth_navy": "2A2230", "bone_ivory": "D8CDB4", "iron_dark": "8E2A25", "iron_grey": "C9A24A", "ember": "FFB347", "leather": "7A4A2A"}
        h = SgHead("thu", C)
        h.lining(.096)
        B = SgFace(.118, .128, hy, [(0, 1.662, 10, .024, .026), (-36, 1.630, 16, .024, .024), (36, 1.630, 16, .024, .024), (-22, 1.728, 18, .014, .026), (22, 1.728, 18, .014, .026), (-23, 1.692, 13, .012, -.010), (23, 1.692, 13, .012, -.010), (0, 1.535, 30, .022, .030)])
        h.add(lambda nm: B.sheet(nm, -100, 100, lambda a: 1.500 + .070 * (abs(a) / 100) ** 2, lambda a: 1.800, "skin", 16, 11))
        for sg in (1, -1):
            h.add(lambda nm: B.lens(nm, sg * 8, sg * 42, lambda u: 1.676 + .012 * u - .010 * arc(u), lambda u: 1.682 + .018 * u + .020 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, sg * 12, sg * 36, lambda u: 1.680 + .012 * u - .006 * arc(u), lambda u: 1.681 + .013 * u + .015 * arc(u, .8), "ember", .011, 5))
            h.add(lambda nm: B.brush(nm, [(sg * 4, 1.704), (sg * 20, 1.730), (sg * 42, 1.752), (sg * 58, 1.744)], [.014, .025, .022, .006], "cloth_bone", .006, 6))
            h.add(lambda nm: B.lens(nm, sg * 3, sg * 13, lambda u: 1.640 + .003 * u, lambda u: 1.646 + .010 * arc(u, .6), "shadow", .005, 4))
        up_, dn_ = (lambda u: 1.606 + .026 * abs(2 * u - 1) ** 2), (lambda u: 1.606 + .026 * abs(2 * u - 1) ** 2 - .058 * arc(u, .5))
        h.add(lambda nm: B.lens(nm, -46, 46, lambda u: dn_(u) - .009 * arc(u, .4), lambda u: up_(u) + .009 * arc(u, .4), "iron_dark", .004, 12))
        h.add(lambda nm: B.lens(nm, -42, 42, dn_, up_, "shadow", .008, 12))
        for k in range(7):
            u = .14 + .12 * k
            h.add(lambda nm: B.lens(nm, -42 + 84 * (u - .052), -42 + 84 * (u + .052), lambda q: up_(u) - .024 + .004 * abs(2 * q - 1), lambda q: up_(u + (q - .5) * .1) - .002, "bone_ivory", .012, 2))
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([B.at(sg * 27, 1.560, .002), B.at(sg * 29, 1.596, .022), B.at(sg * 27, 1.640, .024)], 4), [.015, .017, .014, .008, 0], "bone_ivory", 6, cap=False)
        h.horn([(.070, -.085, 1.800), (.104, -.110, 1.880), (.150, -.100, 1.955), (.160, -.070, 2.040)], .040, "bone_ivory", "iron_grey", 7, 8)
        # the curls: a cloud, each one a ball with its groove
        for a, z, r in ((0, 1.880, .070), (38, 1.850, .072), (-38, 1.850, .072), (72, 1.770, .078), (-72, 1.770, .078), (92, 1.655, .076), (-92, 1.655, .076), (96, 1.545, .064), (-96, 1.545, .064), (138, 1.780, .092), (-138, 1.780, .092), (180, 1.780, .095), (148, 1.620, .098), (-148, 1.620, .098)):
            c = h.p(a, .108 if z < 1.84 else .072, z, 1.05)
            h.add(sg_ball, c, r, "cloth_bone", 8, 5, (1, 1, .92))
            if abs(a) < 100:
                out = (c - V((0, hy + .02, 1.70))).normalized()
                out = (out + FRONT * .9).normalized()
                f0 = out.orthogonal().normalized(); g0 = out.cross(f0)
                pts = [c + (out * _sm.sqrt(max(1 - q * q, 0)) + (f0 * cos(th) + g0 * sin(th)) * q).normalized() * r * .985 for q, th in ((.10 + .56 * i / 8, 5.6 * i / 8 + a) for i in range(9))]
                h.add(sg_sweep, pts, [.004] + [.0085] * 7 + [.002], "cloth_navy", 3, up=out, flat=.5, cap=False)
        h.add(sg_ball, V((0, hy + .02, 1.880)), .090, "cloth_bone", 8, 5)
        h.done("head_thunderhide")
        sg_paint(C)

        def drum(T, c, ax, r, d, marks, seg=14, tacks=0, skin="cloth_bone"):
            """A barrel drum of middle c whose face looks along ax."""
            ax = V(ax).normalized()
            o = [spun(T, c, ax, [(-d, 0), (-d, r * .92), (0, r * 1.13), (d * .70, r * 1.03), (d, r * .95), (d + .008, 0)],
                      lambda k, c_: skin if k in (0, 4) else "iron_grey" if k == 3 else "iron_dark", seg) if marks == 1 else spun(T, c, ax, [(-d, 0), (-d, r * .92), (-d * .84, r * .99), (-d * .60, r * 1.04), (0, r * 1.14), (d * .62, r * 1.04), (d * .86, r * 1.02), (d, r * .93), (d + .008, r * .60), (d + .010, 0)],
                      lambda k, c_: skin if k >= 7 or k == 0 else "iron_grey" if k in (6, 1, 2) and k != 2 else "iron_dark", seg)]
            f = V(c) + ax * (d + .008)
            for k in range(marks):
                o.append(comma(f"{T}m{k}", f, ax, r * (.90 if marks > 1 else .80), "cloth_navy", 360 * k / marks, n=8 if marks > 1 else 5, run=125 if marks > 1 else 190, fat=.20 if marks > 1 else .34))
            if tacks:
                a = UP; b = ax.cross(a)
                o.append(sg_studs(T + "tk", [(V(c) + ax * d * .74 + (a * cos(q) + b * sin(q)) * r * 1.03, a * cos(q) + b * sin(q)) for q in (2 * pi * i / tacks for i in range(tacks))], .017, .014, "iron_grey", 5))
            return o
        sg_plain("belt_thunderhide_drum", drum("belly", (0, -.105, 1.135), (0, -1, -.06), .200, .140, 3, 20, 14)
                 + [_civ_skinw(sg_sweep("belly_rope", [sg_trunk(R(a), 1.215 - .015 * cos(R(a)), .040)[0] for a in range(38, 323, 19)], .024, "iron_grey", 6))])
        rc, rad = V((0, .285, 1.500)), .500
        rim = lambda a: rc + V((sin(R(a)) * rad, 0, cos(R(a)) * rad))
        o = [sg_sweep("dr_ring", [rim(a) for a in range(-112, 113, 14)], .020, "iron_grey", 6, up=V((0, 1, 0))),
             sg_ball("dr_boss", V((0, .200, 1.300)), .060, "iron_dark", 9, 5, (1.4, .7, 1))]
        for a in (-112, 0, 112):
            o.append(sg_sweep(f"dr_strut{a}", [V((0, .205, 1.300)), rim(a) * .5 + V((0, .245, 1.300)) * .5, rim(a)], [.024, .020, .018], "iron_grey", 6))
        for k, a in enumerate((-105, -70, -35, 0, 35, 70, 105)):
            o += drum(f"dr{k}", rim(a), FRONT, .098, .058, 1, 12)
            for v in o[-1].data.vertices:  # each comma turned a step on from the last
                p = rim(a); q = R(35 * k)
                dx, dz = v.co.x - p.x, v.co.z - p.z
                v.co.x, v.co.z = p.x + dx * cos(q) + dz * sin(q), p.z - dx * sin(q) + dz * cos(q)
        sg_plain("back_thunderhide_drums", o)
        ax_ = lambda z: V((0, 0, z))
        o = [sg_sweep("ba_shaft", [ax_(z) for z in (-.235, .10, .45, .74)], [.027, .026, .028, .034], "leather", 8, up=V((0, 1, 0))),
             spun("ba_head", (0, 0, .66), UP, [(0, .030), (.018, .074), (.070, .100), (.140, .106), (.205, .092), (.250, .056), (.262, 0)], lambda k, c: "iron_dark" if k in (2, 3) else "cloth_bone", 12),
             spun("ba_butt", (0, 0, -.275), UP, [(0, 0), (.004, .030), (.022, .042), (.046, .036), (.050, .020)], "iron_grey", 9), sg_band("ba_b1", .650, .046, .022, "iron_grey")]
        for i in range(4):
            o.append(sg_band(f"ba_w{i}", -.105 + .070 * i, .0315, .020, "iron_dark", 8))
        sg_plain("wpn_thunderhide_bachi", o)

    # ================================================================ the Glassblower: cheeks like two stove doors, a flue on his head
    if "glassblower" in want:
        C = {"iron_black": "2F2A30", "iron_dark": "6B2E1E", "leather": "6A3A26", "iron_grey": "BFEFE6", "cloth_bone": "8A4A2A", "ember": "FF8A3A", "bone_ivory": "EFE0C0", "verdigris": "6FB8B0", "skin": "B5533A", "robe_charcoal": "231C20", "blood_dark": "D9A441"}
        h = SgHead("gla", C)
        h.lining(.100)
        F = SgFace(.120, .132, hy, [(0, 1.612, 14, .030, .030), (-22, 1.735, 22, .016, .020), (22, 1.735, 22, .016, .020)])
        h.add(lambda nm: F.sheet(nm, -180, 180, lambda a: 1.500 + .050 * (abs(a) / 180), lambda a: 1.815, "skin", 20, 9))
        for sg in (1, -1):
            # a cheek: a round fire door, its bars bowed out by the breath
            d = V((sg * .50, -.86, .02)).normalized()
            c = V((sg * .074, hy - .064, 1.590))
            h.add(sg_ball, c, .086, "skin", 12, 8, (1, 1, .96))
            f0 = (UP - d * UP.dot(d)).normalized(); g0 = d.cross(f0)
            on = lambda x, z, k=1.0: c + (d * _sm.sqrt(max(1 - x * x - z * z, 0)) + g0 * x + f0 * z).normalized() * .085 * k
            nt = 12
            h.add(sg_grid, [[on(q * cos(2 * pi * i / nt), q * sin(2 * pi * i / nt), k) for i in range(nt)] for q, k in ((.01, 1.05), (.36, 1.055), (.62, 1.06))], "ember", closed=True, hint=lambda p: d)
            h.add(sg_sweep, [on(.66 * cos(2 * pi * i / 14), .66 * sin(2 * pi * i / 14), 1.03) for i in range(15)], .0115, "iron_black", 5, up=d, cap=False)
            for x in (-.26, .26):
                h.add(sg_grid, [[on(x + w, z, 1.075) for z in (-.60, -.3, 0, .3, .60)] for w in (-.055, .055)], "iron_black", hint=lambda p: d)
            h.add(lambda nm: F.lens(nm, sg * 8, sg * 46, lambda u: 1.700 + .010 * u - .008 * arc(u), lambda u: 1.704 + .014 * u + .026 * arc(u, .8), "shadow", .005, 7))
            h.add(lambda nm: F.lens(nm, sg * 13, sg * 40, lambda u: 1.703 + .011 * u - .003 * arc(u), lambda u: 1.704 + .013 * u + .017 * arc(u, .8), "bone_ivory", .011, 6))
            h.add(sg_ball, F.at(sg * 23, 1.712, .008), .009, "shadow", 6, 4)
            h.add(lambda nm: F.brush(nm, [(sg * 5, 1.728), (sg * 22, 1.750), (sg * 44, 1.772), (sg * 60, 1.764)], [.013, .020, .018, .006], "iron_black", .008, 6))
        lip = F.at(0, 1.585, .012)
        h.add(spun, lip, V((0, -1, -.10)), [(-.02, .030), (.016, .033), (.032, .027), (.030, .014), (.004, .0)], lambda k, c: "ember" if k >= 3 else "iron_dark", 10)
        h.add(sg_ball, F.at(0, 1.660, .008), .026, "skin", 8, 5, (1, 1.1, 1))
        # the brow band and the flue
        g_ = [[F.at(a, 1.795 + dz, o_) for a in range(0, 360, 20)] for dz, o_ in ((-.024, -.010), (-.022, .010), (0, .016), (.022, .010), (.026, -.030))]
        h.add(sg_grid, g_, "bone_ivory", closed=True, hint=lambda p: p - V((0, hy, p.z)))
        prof = [(1.805, .122), (1.835, .112), (1.860, .090), (1.880, .082), (1.955, .080), (1.960, .092), (1.985, .092), (1.990, .079), (2.085, .077), (2.090, .100), (2.118, .108), (2.128, .098), (2.110, .072), (2.095, .0)]
        h.lathe(prof, lambda r, c: "ember" if r == 12 else "iron_dark" if r in (5, 6, 9, 10, 11) else "iron_black", 16, 1.0)
        for v in h.o[-1].data.vertices:
            v.co.y += .55 * max(v.co.z - 1.86, 0) ** 1.4
        q = V((0, hy + .080, 2.110))
        for x, y, z, r in ((0, 0, .020, .046), (.022, .020, .066, .036), (-.020, .030, .098, .026)):
            h.add(sg_ball, q + V((x, y, z)), r, "ember", 8, 5)
        h.done("head_glassblower")
        sg_paint(C)

        def glass(nm, c, r, lit=False):
            """A blown float: a dark foot, one broad shine, a pinch where the pipe let go."""
            c = V(c)
            o = [sg_ball(nm, c, r, lambda t, a: "ember" if lit and .30 < t < .85 else "verdigris" if t > .72 else "iron_grey", 11, 7)]
            return o
        o = [sg_ball("gl_boss", V((0, .180, 1.250)), .062, "leather", 9, 5, (1.6, .7, 1))]
        for k, (x, z, r, lit) in enumerate(((-.470, 1.420, .110, 0), (-.375, 1.700, .145, 0), (.355, 1.660, .120, 1), (.490, 1.440, .135, 0), (.200, 1.900, .085, 0), (-.165, 1.925, .075, 1))):
            c = V((x, .270, z))
            d = (c - V((0, .25, 1.22))).normalized()
            o += glass(f"gl{k}", c, r, lit)
            b = c - d * r
            o.append(sg_sweep(f"gl_rod{k}", [V((x * .10, .205, 1.250)), V((x * .45, .245, 1.220 + (z - 1.22) * .42)), b + d * .010], [.017, .015, .015], "iron_black", 6))
            o.append(spun(f"gl_cup{k}", b, d, [(-.034, .012), (-.026, .030), (.020, r * .56), (.030, r * .52)], "iron_dark", 8))
            s0 = (V((-.45, -.62, .55)) if x > -9 else UP).normalized()  # the shine, on the side the light comes from
            f0 = s0.orthogonal().normalized(); g0 = s0.cross(f0)
            pts = [c + (V((-.72 * cos(t) , -.55, .72 * sin(t)))).normalized() * r * 1.0 for t in np.linspace(.15, 1.25, 5)]
            o.append(sg_sweep(f"gl_shine{k}", pts, [.002, r * .10, r * .12, r * .10, .002], "bone_ivory", 5, up=lambda p, c=c: p - c, flat=.35, cap=False))
        sg_plain("back_glassblower_orbs", o)
        ax_ = lambda z: V((0, 0, z))
        o = [sg_sweep("bp_pipe", [ax_(z) for z in (-.930, -.3, .3, .900)], [.0175, .019, .019, .021], "iron_black", 8, up=V((0, 1, 0))),
             spun("bp_mouth", (0, 0, -.985), UP, [(0, .0), (.002, .024), (.020, .030), (.050, .022), (.070, .018)], "blood_dark", 8),
             sg_sweep("bp_grip", [ax_(z) for z in (-.150, -.140, .140, .150)], [.022, .028, .028, .022], "leather", 8, up=V((0, 1, 0))), sg_band("bp_b1", .420, .028, .022, "blood_dark"), sg_band("bp_b2", .820, .031, .030, "iron_dark"),
             spun("bp_gather", (0, 0, .860), UP, [(0, .024), (.030, .044), (.090, .092), (.170, .128), (.250, .128), (.320, .092), (.365, .044), (.390, .018), (.400, 0)], lambda k, c: "iron_grey" if k >= 6 else "ember", 14)]
        for k in range(3):  # colour wound on as it turns
            pr = lambda z: float(np.interp(z, [.89, .95, 1.03, 1.11, 1.18], [.044, .092, .128, .128, .092]))
            o.append(sg_sweep(f"bp_twist{k}", [V((sin(2 * pi * k / 3 + 2.2 * t) * pr(z), cos(2 * pi * k / 3 + 2.2 * t) * pr(z), z)) for t, z in ((i / 7, .90 + .28 * i / 7) for i in range(8))], rr(.013, [0, 1, 1, .8, 0], 7), "iron_grey", 5, up=lambda p: V((p.x, p.y, 0)), flat=.6, cap=False))
        sg_plain("wpn_glassblower_pipe", o)

    # ================================================================ Auntie Dashi: the biggest bun in Ballusbag, and the stock on her back
    if "dashi" in want:
        C = {"skin": "C89A78", "cloth_soot": "2B2A36", "iron_grey": "D9A441", "blood_dark": "C93A2C", "cloth_bone": "E8E2D2", "iron_dark": "3A3F4C", "leather": "8A5A34", "cloth_slate": "2C3557", "bone_ivory": "EFE7D2", "verdigris": "B9774F"}
        h = SgHead("das", C)
        h.lining(.100)
        B = SgFace(.130, .132, hy, [(0, 1.648, 9, .020, .022), (-38, 1.622, 22, .042, .026), (38, 1.622, 22, .042, .026), (0, 1.528, 40, .030, .020), (-22, 1.728, 20, .014, .012), (22, 1.728, 20, .014, .012)])
        h.add(lambda nm: B.sheet(nm, -110, 110, lambda a: 1.490 + .060 * (abs(a) / 110) ** 2, lambda a: 1.800, "skin", 20, 13))
        h.scalp("cloth_soot", .142, 1.560, 1.900, 1.785)
        for sg in (1, -1):
            # a hard stare, and brows that mean it
            el = .007 * (sg < 0)  # one brow up: she has seen your plate come back unfinished
            h.add(lambda nm: B.lens(nm, sg * 11, sg * 43, lambda u: 1.690 - .021 * arc(u, .6), lambda u: 1.690 + (.022 + el) * arc(u, .6), "shadow", .003, 8))
            h.add(lambda nm: B.lens(nm, sg * 14, sg * 40, lambda u: 1.689 - .015 * arc(u, .6), lambda u: 1.689 + (.014 + el) * arc(u, .6), "bone_ivory", .008, 8))
            h.add(lambda nm: B.lens(nm, sg * 18, sg * 31, lambda u: 1.689 - .014 * arc(u, .5), lambda u: 1.689 + (.013 + el) * arc(u, .5), "shadow", .013, 6))
            h.add(inked(B, [(sg * 6, 1.716 + el), (sg * 24, 1.738 + 3 * el), (sg * 50, 1.734 + 2 * el)], [.012, .015, .004], "cloth_soot", .010, 6))
            h.add(lambda nm: B.lens(nm, sg * 38, sg * 62, lambda u: 1.632 - .020 * arc(u, .5), lambda u: 1.632 + .020 * arc(u, .5), "verdigris", .003, 7))
            h.add(sg_ball, B.at(sg * 100, 1.560, .010), .024, "iron_grey", 8, 5)
        h.add(sg_ball, B.at(0, 1.652, .000), .027, "skin", 8, 5, (1.25, 1, .85))
        up_ = lambda u: 1.598 + .026 * abs(2 * u - 1) ** 2
        h.add(lambda nm: B.lens(nm, -36, 36, lambda u: up_(u) - .042 * arc(u, .6), up_, "shadow", .005, 12))
        h.add(lambda nm: B.lens(nm, -30, 30, lambda u: up_(.08 + .84 * u) - .017, lambda u: up_(.08 + .84 * u) - .001, "bone_ivory", .010, 10))
        h.add(lambda nm: B.brush(nm, [(-7, 1.536), (0, 1.532), (7, 1.536)], [.002, .006, .002], "verdigris", .001, 3, 4))
        # the headband, knotted at the front like a cook's
        band = SgFace(.140, .146, hy, [])
        g_ = [[band.at(a, 1.790 + dz + .012 * cos(R(a)), o_) for a in range(0, 360, 20)] for dz, o_ in ((-.026, -.012), (-.024, .006), (0, .012), (.024, .006), (.026, -.012))]
        h.add(sg_grid, g_, "blood_dark", closed=True, hint=lambda p: p - V((0, hy, p.z)))
        kn = band.at(-18, 1.812, .016)
        h.add(sg_ball, kn, .026, "blood_dark", 8, 5)
        for x, z in ((-.070, .052), (.052, .064)):
            h.add(sg_sweep, [kn, kn + V((x * .5, -.018, z * .6)), kn + V((x, -.012, z))], [.014, .026, .020], "blood_dark", 6, up=FRONT, flat=.5)
        # the bun, and the chopsticks through it
        bun = V((0, hy + .035, 1.985))
        h.add(sg_ball, bun, .125, "cloth_soot", 14, 9, (1.08, 1, .84))
        h.add(sg_sweep, [bun + V((sin(2 * pi * i / 14) * .086, -cos(2 * pi * i / 14) * .080, -.088)) for i in range(15)], .020, "blood_dark", 6, cap=False)
        for sg in (1, -1):
            d = V((sg * .80, -.10, .60)).normalized()
            p0 = bun + V((0, -.030 + .030 * sg, .030))
            h.add(sg_sweep, [p0 - d * .235, p0 + d * .20, p0 + d * .285, p0 + d * .295], [.008, .015, .018, .012], lambda i, j: "blood_dark" if i >= 1 else "iron_grey", 7)
        h.done("head_dashi")
        sg_paint(C)
        # the stockpot on its frame; a tower of bowls on one side of it and its steam on the other
        pc = V((0, .390, 1.020))
        o = [spun("pot", pc, UP, [(0, 0), (.004, .190), (.040, .262), (.130, .292), (.280, .280), (.345, .264), (.352, .296), (.384, .298), (.392, .264), (.372, .250), (.366, 0)],
                  lambda k, c: "iron_grey" if k in (6, 7, 8) else "leather" if k >= 9 else "iron_dark", 18)]
        for sg in (1, -1):
            o.append(sg_sweep(f"pot_ear{sg}", cv([(sg * .262, .390, 1.310), (sg * .350, .390, 1.330), (sg * .372, .390, 1.270), (sg * .345, .390, 1.215), (sg * .275, .390, 1.215)], 7), .017, "iron_grey", 6, up=V((0, 1, 0))))
            o.append(sg_sweep(f"pot_strap{sg}", cv([(sg * .140, .200, 1.120), (sg * .150, .175, 1.300), (sg * .150, .160, 1.440), (sg * .150, .080, 1.530)], 5), .024, "blood_dark", 6, up=V((0, 1, 0)), flat=.5))
        o.append(sg_ball("pot_egg", V((.120, .330, 1.392)), .052, "bone_ivory", 8, 5, (1, 1, .6)))
        z = 1.390
        for k in range(5):  # bowls, stacked by somebody in a hurry
            c = V((.215 + (.010, .022, .004, .026, .012)[k], .400, z))
            o.append(spun(f"bowl{k}", c, V(((-.05, .06, -.03, .05, -.08)[k], 0, 1)), [(0, .046), (.018, .050), (.050, .105), (.094, .128), (.106, .124), (.100, .100)], lambda r, c_: "blood_dark" if r in (3, 4) else "cloth_slate" if k % 2 else "bone_ivory", 12))
            z += .082
        for k, (x, y, z0, s) in enumerate(((-.230, .380, 1.360, 1.15), (-.060, .430, 1.370, .92))):
            pts = [V((x, y, z0)), V((x - .070 * s, y, z0 + .160 * s)), V((x + .045 * s, y, z0 + .330 * s)), V((x - .060 * s, y, z0 + .500 * s)), V((x - .020 * s, y, z0 + .625 * s)), V((x + .065 * s, y, z0 + .610 * s)), V((x + .060 * s, y, z0 + .530 * s)), V((x + .010 * s, y, z0 + .535 * s))]
            o.append(sg_sweep(f"steam{k}", sg_curve(pts, 16), rr(.040 * s, [.55, .95, 1, .9, .8, .6, .45, .25], 16), "cloth_bone", 6, up=V((0, 1, 0)), flat=.6))
        sg_plain("back_dashi_stockpot", o)


_oni_masters()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
