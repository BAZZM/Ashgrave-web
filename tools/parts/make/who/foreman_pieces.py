"""The Night Foreman (batch 19): modelled parts for the joints of game/scripts/foreman_figure.gd, each with its joint at the origin.
Here x is the game's x, y its z (he faces -y) and z its y. f_hide and f_tell are the two that flash in a fight."""


def _oni_foreman():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "chest,arm,log,hat,leg").split(",")
    HUES = {"f_hide": "4F8A78", "f_tell": "2C3557", "f_patina": "86AE9C", "f_brass": "D9A441", "f_wood": "8A6440", "f_wood2": "B08A5C", "f_straw": "C9AE74", "f_straw2": "A98E58", "f_ink": "0D0F1A", "f_red": "D23A2A", "f_red2": "A8322A", "f_paper": "EFE7D2", "f_weed": "7FA06A", "f_weed2": "B4C896", "f_lamp": "FFB347", "f_cloth": "232A45"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    HIDE, TELL, PATINA, BRASS, WOOD, WOOD2, STRAW, STRAW2, INK, RED, RED2, PAPER, WEED, WEED2, LAMP, CLOTH = HUES
    N = sg_builder("fm")
    ball, nm = N.ball, N.nm
    UX, UZ = V((1, 0, 0)), V((0, 0, 1))

    def big(o):
        return o

    def bump(x, c, w):
        return max(0.0, 1 - ((x - c) / w) ** 2) if abs(x - c) < w else 0.0

    def loft(rows, mat):
        """Rings of points, closed round, each end drawn to its middle."""
        a, b = sum(rows[0], V()) / len(rows[0]), sum(rows[-1], V()) / len(rows[-1])
        rows = [[a.copy() for _ in rows[0]]] + rows + [[b.copy() for _ in rows[0]]]
        mid = [sum(r, V()) / len(r) for r in rows]
        o = sg_grid(nm(), rows, mat, closed=True)
        bm = _sbm.new(); bm.from_mesh(o.data)
        _sbm.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
        _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:])
        for f in bm.faces: f.smooth = True
        bm.to_mesh(o.data); bm.free()
        return o

    def lerpt(tab, x):
        """A row of a table (x, values...) at x, run smoothly between its rows."""
        for p, q in zip(tab, tab[1:]):
            if x <= q[0]:
                t = max(0, min(1, (x - p[0]) / (q[0] - p[0])))
                return [u + (v - u) * t for u, v in zip(p[1:], q[1:])]
        return list(tab[-1][1:])

    def spread(j, n, K, b):
        """The angle of column j of n, when the first K on each side of the front lie within the angle b."""
        k = j if j <= n / 2 else j - n
        a = b * abs(k) / K if abs(k) <= K else b + (pi - b) * (abs(k) - K) / (n / 2 - K)
        return a if k >= 0 else -a

    limb = lambda pts, rad, m=HIDE, n=7, **k: sg_sweep(nm(), [V(p) for p in pts], rad, m, n, **k)

    def paddle(path, wide, thick, across, mat, seg=12):
        rows = []
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            w = (across - t * across.dot(t)).normalized(); n = t.cross(w)
            rows.append([p + w * (wide[i] * cos(2 * pi * j / seg)) + n * (thick[i] * sin(2 * pi * j / seg)) for j in range(seg)])
        return loft(rows, mat)

    def seen(objs):
        """One object without the faces that nothing outside can see: feather roots and all that is buried in the body."""
        from mathutils.bvhtree import BVHTree
        o = sg_join(nm(), [q for q in objs if not (SG_LOW and q.get("trifle"))])
        o.data.transform(o.matrix_world); o.matrix_world = M4()
        big(o)
        bm = _sbm.new(); bm.from_mesh(o.data)
        _sbm.ops.triangulate(bm, faces=bm.faces[:])
        tree = BVHTree.FromBMesh(bm)
        rays = []
        for i in range(90):
            z = 1 - 2 * (i + .5) / 90; r = (1 - z * z) ** .5
            rays.append(V((r * cos(2.39996 * i), r * sin(2.39996 * i), z)))
        gone = []
        for f in bm.faces:
            c = f.calc_center_median(); n = f.normal
            pts = [c] + [c.lerp(v.co, .85) for v in f.verts]
            if not any(d.dot(n) > .06 and tree.ray_cast(p + n * .0015 + d * .0005, d)[0] is None for p in pts for d in rays):
                gone.append(f)
        log(f"hidden: {len(gone)} of {len(bm.faces)}")
        _sbm.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(o.data); bm.free()
        return [o]

    def curve(pts, k=4):
        """Points run smoothly (Catmull-Rom), k to a stretch."""
        P = [V(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; o = []
        for i in range(1, len(P) - 2):
            for j in range(k):
                t = j / k; a, b, c, d = P[i - 1:i + 3]
                o.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2)
        return o + [P[-2].copy()]


    TB = [(0, .665), (.05, .675), (.10, .655), (.17, .612), (.30, .598), (.50, .586), (.70, .578), (.90, .566), (1.02, .552), (1.12, .526), (1.21, .475), (1.28, .405), (1.34, .28), (1.375, .12), (1.38, .02)]
    rad = lambda z: lerpt(TB, z)[0]

    def on(a, z, out=0.0):
        """A place on the bell: a round from his front to his +x side."""
        q = rad(z) + out
        return V((sin(a) * q, -cos(a) * q, z))

    ringed = lambda z, r, m, out=0.0, n=24, k=5: limb([on(pi + 2 * pi * i / n, z, out) for i in range(n + 1)], [r] * (n + 1), m, k)

    if "chest" in want:
        zs = [0, .05, .10, .17, .30, .50, .70, .90, 1.02, 1.12, 1.21, 1.28, 1.34, 1.375]; n = 28
        rows = [[on(2 * pi * j / n, z) + V((0, 0, .022 * abs(cos(2 * pi * j / n * 3.5)) if z == 0 else 0)) for j in range(n)] for z in zs]
        rows = [[V((p.x * .86, p.y * .86, .10)) for p in rows[0]], [V((p.x * .93, p.y * .93, p.z)) for p in rows[0]]] + rows
        o = [loft(rows, lambda r, c: INK if r <= 1 else HIDE)]
        o += [ringed(.20, .026, BRASS), ringed(.52, .020, BRASS), ringed(.80, .020, BRASS)]
        o += [ringed(.145, .014, HIDE, k=4), ringed(.56, .010, HIDE, k=4), ringed(1.19, .016, HIDE, k=4)]
        for a in (62, 118, 180, 242, 298):      # the bands down him, in pairs
            for d in (-3.2, 3.2):
                o.append(limb([on(R(a + d), z, .002) for z in (.21, .35, .52, .66, .80, .93, 1.06, 1.16)], [.013] * 8, HIDE, 4))
        for i in range(13):                       # studs, but for where his face is
            a = R(66 + 19 * i)
            for z in (.90, 1.00, 1.10):
                p, q = on(a, z, -.01), on(a, z, .05)
                o.append(limb([p, p.lerp(q, .7), q], [.036, .031, .010], BRASS, 5))
        # The lotus where the log used to land: on his back these days, he says, where all of it ends up.
        c = on(pi, .665, .0); o.append(ball(c, .055, BRASS, 10, 6, (1, .5, 1)))
        for i in range(8):
            t = 2 * pi * i / 8; q = lambda r, u: on(pi + (sin(t + u) * r) / .59, .665 + cos(t + u) * r * .7, .010)
            o.append(limb([q(.06, 0), q(.115, 0), q(.165, 0)], [.018, .034, .006], PATINA, 5))
        # The crack he sank with, and the three brass staples that hold it.
        ck = [(43, .92), (37, .82), (45, .72), (38, .62), (46, .47), (41, .40)]
        o.append(limb([on(R(a), z, .004) for a, z in ck], [.005, .016, .022, .018, .020, .005], INK, 5))
        for a, z in ((41, .77), (41.5, .67), (42, .56)):
            o.append(limb([on(R(a - 7), z - .012, -.01), on(R(a - 6), z - .012, .022), on(R(a + 6), z + .012, .022), on(R(a + 7), z + .012, -.01)], [.013] * 4, BRASS, 5))
        for a, z0, z1 in ((-52, .79, .62), (-60, .79, .70), (78, .79, .58), (142, 1.18, .98), (205, .79, .60), (222, .79, .69), (-100, 1.18, 1.02), (30, .19, .09), (-24, .19, .10)):   # where the lake ran down him
            o.append(limb([on(R(a), z0, .002), on(R(a + .5), z0 + (z1 - z0) * .6, .004), on(R(a), z1, .002)], [.016, .020, .008], PATINA, 5))

        # His face: a slot in the bell with two lamps in it, lids that have done a double shift, a brass nose and a moustache of weed.
        F = 1.005
        def slot(t, k, out):
            u, v = cos(t), sin(t)
            return on(.60 * u * k, F + .108 * v * k * (1.0 if v > 0 else .92), out)
        m = 22
        o.append(loft([[slot(2 * pi * j / m, k, w) for j in range(m)] for k, w in ((.05, .004), (.5, .004), (.98, .006), (.98, -.03))], INK))
        o.append(limb([slot(2 * pi * j / m, 1.0, .010) for j in range(m + 1)], [.022] * (m + 1), BRASS, 6))
        for s in (1, -1):
            e = on(.255 * s, F - .006, -.022)
            nn = V((sin(.17 * s), -cos(.17 * s), 0)); tx = V((cos(.17 * s), sin(.17 * s), 0))
            o.append(ball(e, .078, LAMP, 14, 8, (1.0, .8, .96)))
            o.append(ball(e + nn * .062 - tx * (.012 * s) + V((0, 0, -.012)), .024, INK, 8, 5, (.9, .5, 1.15)))
            lid = []
            for w in (1.0, .55, .1):                # the lids, lower at the outer ends
                lid.append([e + tx * (s * .092 * x) + nn * ((.088 * (1 - (x * .92) ** 2) ** .5 + .010) * (1 - (1 - w) ** 2 * .6)) + V((0, 0, .022 - .020 * x + (1 - w) * .062 * (1 - .5 * x * x))) for x in (-1, -.7, -.35, 0, .35, .7, 1)])
            o.append(sg_grid(nm(), lid, HIDE)); o.append(limb(lid[0], [.006, .010, .011, .011, .011, .010, .006], INK, 5))
            o.append(limb([on(s * a, z, .012) for a, z in ((.13, .888), (.25, .868), (.40, .880))], [.006, .013, .005], PATINA, 5))    # and what is under them
            # Brows: three leaves each.
            for a0, z0, a1, z1, a2, z2, w, mm in ((.05, 1.105, .28, 1.150, .62, 1.085, .044, WEED), (.12, 1.125, .36, 1.175, .72, 1.15, .028, WEED2), (.05, 1.095, .22, 1.120, .47, 1.085, .026, WEED2)):
                o.append(limb(curve([on(s * a0, z0, .035), on(s * a1, z1, .060), on(s * a2, z2, .035)], 3), [.016, w * .8, w, w, w * .8, w * .45, .006], mm, 6))
            # The moustache.
            for (pts, w, mm) in (([(.02, .855, .06), (.20, .868, .085), (.40, .78, .075), (.50, .62, .06), (.47, .47, .075)], .060, WEED), ([(.03, .835, .06), (.16, .825, .095), (.29, .73, .09), (.34, .58, .085), (.29, .45, .10)], .046, WEED2),
                                 ([(.05, .865, .05), (.26, .888, .07), (.49, .83, .06), (.66, .72, .05), (.72, .60, .055)], .036, WEED2), ([(.01, .83, .05), (.08, .79, .085), (.15, .69, .085), (.17, .58, .09)], .036, WEED)):
                q = curve([on(s * a, z, w_) for a, z, w_ in pts], 2); L = len(q) - 1
                o.append(limb(q, [max(.006, w * (.55 + .45 * min(1, i / 2)) * (1 - max(0, i / L - .30) / .70 * .92)) for i in range(L + 1)], mm, 7, flat=.75))
        c = on(0, .885, .055); o.append(ball(c, .066, BRASS, 12, 8, (1.05, .95, .92)))
        c = on(-.36, .80, .13); o += [ball(c + V((.030 * cos(2 * pi * i / 5), -.012, .030 * sin(2 * pi * i / 5))), .020, PAPER, 6, 4, (1, .6, 1)) for i in range(5)] + [ball(c + V((0, -.022, 0)), .015, BRASS, 6, 4)]   # a water lily has moved in
        # Weed over one shoulder, still wet.
        for a, z1, w, mm in ((112, .70, .026, WEED), (124, .84, .022, WEED2), (101, .88, .020, WEED2)):
            o.append(limb(curve([on(R(a + 8), 1.27, .012), on(R(a + 2), 1.14, .05), on(R(a), (1.14 + z1) / 2, .055), on(R(a - 3), z1, .03)], 2), [.010, w, w, w * .9, w * .8, w * .5, .005], mm, 5))

        # The rope belt, its knot, and the rota tucked behind it.
        bz = .36; bp = [V((sin(2 * pi * i / 40) * .634, -cos(2 * pi * i / 40) * .634, bz)) for i in range(40)]
        o.append(sg_rope(nm(), bp, .064, RED, RED2, 6, closed=True))
        k = V((0, -.70, bz)); o += [ball(k + V((s * .035, 0, .004 * s)), .066, mm, 9, 6, (1.05, .85, .95)) for s, mm in ((1, RED), (-1, RED2))]
        for s in (1, -1):
            o.append(limb([k + V((s * .03, .0, -.03)), k + V((s * .055, -.02, -.13)), k + V((s * .05, .015, -.23))], [.026, .028, .027], RED, 6))
            o.append(limb([k + V((s * .05, .012, -.215)), k + V((s * .05, .015, -.245))], [.036, .036], BRASS, 7)); o.append(limb([k + V((s * .05, .015, -.24)), k + V((s * .052, .02, -.31))], [.028, .046], RED2, 7))
        def card(a, w, h, roll, rows_, top=.455):
            def at(u, v, out=0.0):       # u across, v from its top down (0..1)
                x = u * w / 2; z = -v * h
                x, z = x * cos(R(roll)) - z * sin(R(roll)), x * sin(R(roll)) + z * cos(R(roll))
                q = .710 + .022 * v * v + .012 * (1 - abs(2 * v - 1)) + out - (.03 if v < .1 else 0)
                b = a + x / .70
                return V((sin(b) * q, -cos(b) * q, top + z))
            out = [loft([[at(u, v, .005) for u in (-1, -.33, .33, 1)] + [at(u, v, -.005) for u in (1, .33, -.33, -1)] for v in (0, .15, .4, .7, 1)], PAPER)]
            for v, u1, mm in rows_:
                out.append(loft([[at(u, v + d, .010) for u in (-.72, -.1, u1)] + [at(u, v + d, .002) for u in (u1, -.1, -.72)] for d in (0, .038)], mm))
            return out
        o += card(-.47, .27, .42, 5, ((.36, .72, INK), (.50, .60, INK), (.64, .72, INK), (.80, .0, RED)))
        o += card(.42, .23, .34, -7, ((.44, .70, INK), (.60, .5, INK), (.78, .1, RED)))
        o += card(.98, .19, .36, 4, ((.44, .70, INK), (.60, .7, INK), (.78, .2, RED))); o += card(-1.15, .21, .40, -5, ((.40, .70, INK), (.55, .4, INK), (.75, .7, RED)))
        sg_plain("foreman_chest", seen(o))

    if "arm" in want:   # the one on his +x side; mirrored for the other
        P = [V((-.10, 0, .02)), V((.0, 0, .035)), V((.085, 0, -.03)), V((.115, 0, -.16)), V((.13, .01, -.31)), V((.14, .015, -.45)), V((.142, .02, -.535))]
        X_ = [.075, .125, .150, .150, .160, .180, .200]; Y_ = [.09, .155, .180, .190, .215, .245, .275]
        rows = []
        for i, p in enumerate(P):
            t = (P[min(i + 1, 6)] - P[max(i - 1, 0)]).normalized(); w = t.cross(V((0, 1, 0))).normalized()
            rows.append([p + w * (cos(2 * pi * j / 16) * X_[i]) + V((0, 1, 0)) * (sin(2 * pi * j / 16) * Y_[i] * (1.0 + .10 * max(0, sin(2 * pi * j / 16)) * (i > 3))) - V((0, 0, .045 * max(0, sin(2 * pi * j / 16)) * (i > 4))) for j in range(16)])
        rim = [V((q.x, q.y, q.z)) for q in rows[-1]]; mid = sum(rim, V()) / 16
        rows += [[mid + (q - mid) * .86 + V((0, 0, .004)) for q in rim], [mid + (q - mid) * .72 + V((0, 0, .12)) for q in rim]]
        o = [loft(rows, lambda r, c: INK if r >= 7 else TELL)]
        o.append(limb([q for q in rim] + [rim[0]], [.017] * 17, RED, 5))
        for y, d in ((-.10, .02), (.06, -.02), (.16, .015)):     # its folds
            fx = lambda px, wx, wy, v: px + wx * (1 - min(.95, v / wy) ** 2) ** .5 + .001
            o.append(limb([V((fx(.105, .150, .188, y * .6), y * .6, -.12)), V((fx(.127, .158, .211, y), y, -.28)), V((fx(.14, .181, .247, y + d), y + d, -.46))], [.004, .012, .009], INK, 4))
        o.append(limb([V((-.02, 0, .15)), V((.06, 0, .165)), V((.16, 0, .115)), V((.225, 0, .02))], [.03, .052, .052, .02], HIDE, 7, flat=1.0))   # a strip of his own bronze on the shoulder
        for u in (.065, .15): o.append(ball((u, 0, .205 if u < .1 else .172), .022, BRASS, 6, 4))
        o.append(limb([V((.14, .01, -.40)), V((.14, .005, -.53))], [.062, .070], BRASS, 8))
        o.append(ball((.14, 0, -.605), .098, BRASS, 10, 7, (.92, 1.06, .95)))
        for i in range(4):
            y = -.075 + .050 * i
            o.append(limb([V((.225, y, -.575)), V((.250, y, -.625)), V((.210, y, -.690)), V((.140, y, -.705)), V((.085, y, -.675))], [.024, .029, .029, .027, .018], BRASS, 6))
        o.append(limb([V((.07, -.03, -.555)), V((.045, -.09, -.60)), V((.085, -.125, -.645))], [.030, .032, .020], BRASS, 6))
        sg_plain("foreman_arm", seen(o))

    if "log" in want:   # on the joint in his right hand, along y; the end that strikes is at -y
        LT = [(-1.10, .112), (-1.085, .134), (-1.0, .138), (-.60, .126), (-.20, .118), (.20, .112), (.46, .104), (.50, .088)]
        n = 14; ys = [-1.10, -1.085, -.90, -.60, -.30, 0, .25, .46, .50]
        rows = [[V((sin(2 * pi * j / n) * lerpt(LT, y)[0] * (1 - .07 * (j % 2) * (-1.05 < y < .45)), y, cos(2 * pi * j / n) * lerpt(LT, y)[0] * (1 - .07 * (j % 2) * (-1.05 < y < .45)))) for j in range(n)] for y in ys]
        o = [loft(rows, lambda r, c: WOOD2 if r in (0, 1, 8, 9) else WOOD)]
        for y, r in ((-1.104, .072), (-1.106, .036), (.504, .055)):
            o.append(limb([V((sin(2 * pi * i / 12) * r, y, cos(2 * pi * i / 12) * r)) for i in range(13)], [.007] * 13, WOOD, 4))
        for y in (-.97, -.80, .33):
            q = lerpt(LT, y)[0] + .008
            for d, m in ((-.024, RED), (.024, RED2)):
                o.append(limb([V((sin(2 * pi * i / 14) * q, y + d, cos(2 * pi * i / 14) * q)) for i in range(15)], [.029] * 15, m, 6))
        for y, d in ((-.885, .05), (.33, -.03)):   # what is left of the ropes it swung from
            o.append(limb([V((.0, y, .12)), V((.015, y + d * .3, .185)), V((.03, y + d * 1.4, .20)), V((.045, y + d * 2.2, .15))], [.026, .025, .023, .021], RED2, 6)); o.append(limb([V((.045, y + d * 2.1, .16)), V((.05, y + d * 2.5, .10))], [.021, .036], PAPER, 6))
        o.append(ball((.112, -.45, .05), .030, INK, 7, 4, (.4, 1.3, .9))); o.append(ball((-.112, .14, .03), .024, INK, 7, 4, (.4, 1.3, .9)))
        o.append(limb([V((.07, -.30, .09)), V((.085, -.36, .16)), V((.08, -.40, .20))], [.012, .010, .008], WOOD, 5)); o.append(ball((.082, -.42, .215), .030, WEED2, 6, 4, (.5, 1.2, .8)))   # it still thinks that it is a tree
        sg_plain("foreman_log", seen(o))

    if "hat" in want:
        n = 30; T = [(.03, .345), (.12, .325), (.28, .245), (.46, .145), (.63, .045), (.77, -.045), (.815, -.075), (.80, -.10), (.70, -.045), (.46, .10), (.20, .23), (.04, .27)]
        wob = lambda j, r: 1 + (.018 * sin(j * 2.4) + .014 * (j % 2)) * (r > .7)
        rows = [[V((sin(2 * pi * j / n) * r * wob(j, r), -cos(2 * pi * j / n) * r * wob(j, r), z - (.018 * (1 + sin(j * 1.7)) if r > .75 else 0) - (.012 * (j % 2) if .1 < r < .75 and i < 6 else 0))) for j in range(n)] for i, (r, z) in enumerate(T)]
        o = [loft(rows, lambda r, c: STRAW2 if r > 6 or r in (3, 6) else STRAW)]
        for r, z in ((.63, .058), (.37, .208), (.79, -.048)):
            o.append(limb([V((-sin(2 * pi * i / 26) * r, cos(2 * pi * i / 26) * r, z)) for i in range(27)], [.014 if r < .7 else .022] * 27, WOOD, 5))
        o.append(limb([V((sin(2 * pi * i / 14) * .115, -cos(2 * pi * i / 14) * .115, .335)) for i in range(15)], [.034] * 15, RED, 6))
        # The loop he hung by: two dragons nose to tail, worn smooth.
        o.append(limb([V((cos(R(a)) * .105, 0, .385 + sin(R(a)) * .105)) for a in range(-50, 231, 28)], [.040, .036, .032, .032, .036, .040, .036, .032, .032, .036, .040][:len(range(-50, 231, 28))], HIDE, 7))
        for s in (1, -1):
            o.append(limb([V((s * .095, 0, .40)), V((s * .155, 0, .385)), V((s * .205, 0, .395))], [.040, .040, .022], HIDE, 7)); o.append(limb([V((s * .11, 0, .43)), V((s * .085, 0, .485)), V((s * .095, 0, .53))], [.020, .015, .005], BRASS, 5))
            for y in (1, -1): o.append(ball((s * .150, y * .033, .408), .012, INK, 5, 4))
        o.append(ball((0, 0, .50), .034, BRASS, 8, 6))
        # A night lamp, as every foreman must have on his hat.
        c = V((0, -.42, .19))
        o.append(limb([c + V((0, .07, -.03)), c + V((0, -.02, -.035)), c + V((0, -.02, .0))], [.03, .03, .055], INK, 6))
        o.append(limb([c + V((0, -.02, .0)), c + V((0, -.02, .03)), c + V((0, -.02, .09)), c + V((0, -.02, .12))], [.045, .060, .060, .045], LAMP, 8))
        o.append(limb([c + V((0, -.02, .115)), c + V((0, -.02, .135)), c + V((0, -.02, .165))], [.072, .068, .014], RED, 8))
        for i in range(4): t = pi / 4 + i * pi / 2; o.append(limb([c + V((cos(t) * .060, -.02 + sin(t) * .060, 0)), c + V((cos(t) * .060, -.02 + sin(t) * .060, .125))], [.010, .010], INK, 4))
        # The lake's repairs to its edge, and a sheet from last week's rota that the wind put there.
        for a, w in ((118, 1), (131, .8), (243, 1), (-38, .7)):
            q = V((sin(R(a)), -cos(R(a)), 0)); o.append(limb([q * .70 + V((0, 0, .012)), q * .815 + V((0, 0, -.045)), q * .84 + V((0, 0, -.15 * w)), q * .82 + V((0, 0, -.25 * w))], [.012, .022, .017, .005], WEED if w == 1 else WEED2, 5))
        sg_plain("foreman_hat", seen(o))

    if "leg" in want:   # the one on his +x side
        o = [limb([(0, 0, .12), (0, 0, .02), (.012, .005, -.10), (.012, .01, -.19), (.004, .0, -.245)], [.15, .178, .186, .165, .105], CLOTH, 12)]
        o.append(limb([(.002, 0, -.225), (0, 0, -.25), (0, 0, -.33), (0, -.005, -.385)], [.098, .102, .088, .080], PAPER, 10))
        for z in (-.262, -.300, -.338): o.append(limb([(sin(2 * pi * i / 10) * .097 * (1 + (z + .262) * 1.6), -cos(2 * pi * i / 10) * .097 * (1 + (z + .262) * 1.6), z + .008 * sin(2 * pi * i / 10)) for i in range(11)], [.008] * 11, INK, 4))
        o.append(paddle([V((0, .09, -.405)), V((0, .05, -.400)), V((0, -.04, -.398)), V((0, -.13, -.415)), V((0, -.195, -.425)), V((0, -.222, -.430))], [.05, .082, .088, .098, .080, .035], [.030, .055, .060, .045, .030, .014], UX, PAPER, 10))
        o.append(limb([(-.035, -.225, -.428), (-.03, -.16, -.385)], [.007, .007], INK, 4))
        o.append(paddle([V((0, .20, -.482)), V((0, .18, -.482)), V((0, -.05, -.482)), V((0, -.25, -.482)), V((0, -.275, -.482))], [.085, .115, .122, .115, .085], [.024, .026, .026, .026, .024], UX, WOOD, 8))
        for y in (-.17, .09):
            o.append(limb([(-.0, y, -.49), (0, y, -.62)], [.105, .118], WOOD, 4, flat=.34) if 0 else paddle([V((-.112, y, -.555)), V((.112, y, -.555))], [.070, .070], [.034, .034], V((0, 0, 1)), WOOD2, 6))
        for s in (1, -1): o.append(limb([(-.02, -.175, -.445), (s * .055, -.12, -.372), (s * .102, -.02, -.44)], [.014, .017, .015], RED, 5))
        sg_plain("foreman_leg", seen(o))


_oni_foreman()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
