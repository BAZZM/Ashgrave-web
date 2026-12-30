"""Malhollow's sheep and the far areas' landmarks (batch 22): more pieces of the wayside pack (`way_*`, tools/way_parts.py). Points are
the game's own (x, y up, z), each piece with its origin where the old boxes had it. A sheep faces +x."""


def _oni_mark():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "sheep,cairn,clock,lamp,sack").split(",")
    HUES = {"h_bone": "E9E2D4", "h_bone2": "C9C0AE", "h_ink": "1B1C24", "h_red": "D23A2A", "h_red2": "A8322A", "h_ember": "E0A03C", "h_straw": "B59A5E", "h_straw2": "8C7544", "h_owl": "8E7861", "h_owl2": "665543", "h_pale": "DCCBAE",
            "h_stone": "737A88", "h_stone2": "555B69", "h_stone3": "8F96A2", "h_moss": "5C7A4E", "h_brass": "C9A24A", "h_brass2": "967634", "h_iron": "2A2D3A", "h_iron2": "454A5C", "h_heron": "8C99A8", "h_heron2": "626E80", "h_tweed": "6F5A4C",
            "h_timber": "4A4252", "h_wood": "7C6A56", "h_wood2": "9A8468", "h_gold": "E8C352", "h_pink": "D98A8A", "h_horn": "D9C7A6", "h_horn2": "5A5148", "h_goat": "CFC6B4", "h_goat2": "8C8474", "h_skin": "D9A066", "h_skin2": "B27C48",
            "h_shell": "8A5A3C", "h_shell2": "5E3B28", "h_tea": "7A4A2A", "h_navy": "2C3557", "h_bread": "D9B77A",
            "h_lime": "D8D6C6", "h_lime2": "B9B7A6", "h_water": "A9DCCB", "h_peat": "3A342E", "h_indigo": "3A4670", "h_indigo2": "2C3557", "h_grit": "6E7690", "h_grit2": "535A70", "h_grit3": "8F97AD", "h_cheese": "E9C24E", "h_cheese2": "C99B38",
            "h_glass": "3E7A5C", "h_sack": "C9B98A", "h_crow": "20222E", "h_crow2": "3C4260", "h_wool": "E6E3D6", "h_wool2": "CBC8B8"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    BONE, BONE2, INK, RED, RED2, EMBER, STRAW, STRAW2, OWL, OWL2, PALE, STONE, STONE2, STONE3, MOSS, BRASS, BRASS2, IRON, IRON2, HERON, HERON2, TWEED, TIMBER, WOOD, WOOD2, GOLD, PINK, HORN, HORN2, GOAT, GOAT2, SKIN, SKIN2, SHELL, SHELL2, TEA, NAVY, BREAD, LIME, LIME2, WATER, PEAT, INDIGO, INDIGO2, GRIT, GRIT2, GRIT3, CHEESE, CHEESE2, GLASS, SACK, CROW, CROW2, WOOL, WOOL2 = HUES
    N = sg_builder("hi")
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

    limb = lambda pts, rad, m=BONE, n=7, **k: sg_sweep(nm(), [V(p) for p in pts], rad, m, n, **k)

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


    g = lambda p: V((p[0], -p[2], p[1]))

    def L(pts, rad, m, n=6, flat=1.0):
        return limb([g(p) for p in pts], rad if isinstance(rad, (list, tuple)) else [rad] * len(pts), m, n, flat=flat)

    def B(at, r, m, seg=10, rings=7, s=(1, 1, 1)):
        return ball(g(at), r, m, seg, rings, (s[0], s[2], s[1]))

    def H(path, wide, thick, m, seg=14, across=(1, 0, 0)):
        """A body: rings along a path, so wide and so thick."""
        return paddle([g(p) for p in path], wide, thick, g(across), m, seg)

    def leaf(at, d, face, ln, w, m, droop=0.0, seg=6):
        """A feather from `at` along d, its flat side to `face`."""
        a, d, f = g(at), g(d).normalized(), g(face).normalized()
        q = [a + d * (ln * t) - f * (droop * ln * t * t) for t in (0, .3, .68, .9, 1)]
        return paddle(q, [w * .30, w * .5, w * .46, w * .25, w * .05], [w * .09, w * .12, w * .10, w * .07, w * .03], d.cross(f), m, seg)

    def ring(c, r, tube, m, axis="y", n=18, k=5, s=(1, 1)):
        o = []
        for i in range(n + 1):
            a, b = cos(2 * pi * i / n + pi / 2) * r * s[0], sin(2 * pi * i / n + pi / 2) * r * s[1]
            o.append({"y": (c[0] + a, c[1], c[2] - b), "z": (c[0] + a, c[1] + b, c[2]), "x": (c[0], c[1] + b, c[2] + a)}[axis])
        return L(o, tube, m, k)

    def lathe(c, prof, m, n=16, axis="y"):
        """Rings of (radius, height) round an upright axis through c."""
        return loft([[g((c[0] + sin(2 * pi * j / n) * r, c[1] + h, c[2] + cos(2 * pi * j / n) * r)) for j in range(n)] for r, h in prof], m)

    def box(c, size, m, yaw=0.0, slim=1.0, pitch=0.0):
        w, h, d = size
        rows = []
        for y, f in ((-h / 2, 1), (h / 2, slim)):
            r_ = []
            for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                px, pz = x * w / 2 * f, z * d / 2 * f
                py, pz = y * cos(pitch) - pz * sin(pitch), y * sin(pitch) + pz * cos(pitch)
                r_.append(g((c[0] + px * cos(yaw) + pz * sin(yaw), c[1] + py, c[2] - px * sin(yaw) + pz * cos(yaw))))
            rows.append(r_)
        return loft(rows, m)

    def eye(at, r, d, white=BONE, pupil=.55, look=(0, 0, 0)):
        a, d = V(at), V(d).normalized()
        e = [B(a, r, white, 10, 7)] if white else []
        p = a + (d + V(look)).normalized() * r * (.72 if white else 0)
        e += [B(p, r * pupil if white else r, INK, 8, 6), B(p + d * r * (.34 if white else .72) + V((0, r * .28, 0)), r * .20, BONE, 5, 4)]
        return e

    def out(name, o):
        sg_plain("way_" + name, seen(o))

    import random
    sqrt_ = _sm.sqrt
    rnd = random.Random(7)

    def rock(c, size, m, yaw=0.0, seed=0, n=9, lit=None):
        """A stone standing on c: rounded, a little askew, its top nearly flat."""
        q = random.Random(seed); w, h, d = size; rows = []
        jit = [1 + .16 * (q.random() - .5) for _ in range(n)]
        for t, k in ((0, .88), (.14, 1.0), (.60, .97), (.86, .84), (1, .60)):
            r_ = []
            for i in range(n):
                a = 2 * pi * i / n; ca, sa = cos(a), sin(a); e = (abs(ca) ** 3 + abs(sa) ** 3) ** (-1 / 3)
                x, z = ca * e * w / 2 * k * jit[i], sa * e * d / 2 * k * jit[(i + 3) % n]
                r_.append(g((c[0] + x * cos(yaw) + z * sin(yaw), c[1] + h * t + (0 if t in (0, 1) else h * .05 * (q.random() - .5)), c[2] - x * sin(yaw) + z * cos(yaw))))
            rows.append(r_)
        return loft(rows, (lambda r, c_: lit if r >= 4 else m) if lit else m)

    def slab(c, size, m, yaw=0.0, bev=.02):
        """A plank or a cloth: a box with its edges taken off."""
        w, h, d = size; rows = []; bev = min(bev, h * .45)
        for y, k in ((-h / 2, bev), (-h / 2 + bev, 0), (h / 2 - bev, 0), (h / 2, bev)):
            r_ = []
            for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                x, z = sx * (w / 2 - k), sz * (d / 2 - k)
                r_.append(g((c[0] + x * cos(yaw) + z * sin(yaw), c[1] + y, c[2] - x * sin(yaw) + z * cos(yaw))))
            rows.append(r_)
        return loft(rows, m)

    def tuft(c, m, n=4, h=.22, seed=0):
        q = random.Random(seed); o = []
        for i in range(n): a = 2.4 * i + seed; o.append(leaf(c, (cos(a) * .55, 1, sin(a) * .55), (sin(a), .2, cos(a)), h * (.7 + .5 * q.random()), .035, m, .3, 4))
        return o

    def puff(name, k=1.0):
        out(name, [B((0, -.13 * k, 0), .085 * k, BONE, 9, 7), B((.05 * k, .0, .02 * k), .115 * k, BONE, 10, 7), B((-.03 * k, .13 * k, -.01 * k), .080 * k, BONE, 9, 7), L([(.03 * k, .15 * k, 0), (.09 * k, .22 * k, 0), (.05 * k, .28 * k, 0), (.0, .25 * k, 0)], [.05 * k, .035 * k, .022 * k, .010], BONE, 6)])

    PAPER, WD = BONE, WOOD
    WDARK = TIMBER

    def pennant(at, w, h, m, sway=.03, ax="z"):
        """A small flag flying along +z from `at`, its hoist at the top corner."""
        rows = []
        for z, e, k in ((0, 0, 1), (w * .35, sway, .82), (w * .7, -sway * .3, .64), (w, sway * .3, .48)):
            rows.append([g((at[0] + e + t, at[1] - h * .5 + y * h * .5 * k, at[2] + z)) for t, y in ((-.008, 1), (.008, 1), (.008, -1), (-.008, -1))])
        return loft(rows, m)

    if "sheep" in want:
        def flock(name, neck, head, look, extra=()):
            """`neck`: from the shoulders to the poll. `head`: the poll to the nose. `look`: how far the face is turned, as z a metre."""
            o = [H([(-.50, .68, 0), (-.40, .70, 0), (-.20, .72, 0), (.05, .72, 0), (.28, .73, 0), (.44, .75, 0)], [.10, .24, .31, .32, .28, .12], [.10, .20, .25, .25, .23, .12], WOOL, 12, (0, 0, 1))]
            for i in range(34):
                y = 1 - 2 * (i + .5) / 34; a = i * 2.39996; k = sqrt_(1 - y * y)
                c = V((-.03 + .43 * k * cos(a), .715 + .235 * y, .31 * k * sin(a)))
                if y > -.7: o.append(B(tuple(c), .092 + .016 * (i % 3), RED2 if min((c - V((-.27, .80, s * .24))).length for s in (1, -1)) < .125 else WOOL if i % 4 else WOOL2, 6, 4))      # red: whose it is, painted on
            for x in (.26, -.29):
                for s in (1, -1): st = .02 * s * (1 if x > 0 else -1); o += [L([(x, .56, s * .155), (x + st + (.015 if x < 0 else 0), .30, s * .165), (x + st, .06, s * .170)], [.062, .042, .038], INK, 6), L([(x + st, .075, s * .170), (x + st + .018, .0, s * .170)], [.046, .054], IRON2, 6)]
            o += [H([V(neck[0]), V(neck[0]).lerp(V(neck[1]), .5), V(neck[1])], [.165, .15, .11], [.16, .145, .11], WOOL, 10, (0, 0, 1)), B((-.55, .72, 0), .075, WOOL, 7, 5, (.8, 1.25, .9))]
            p, q = V(head[0]), V(head[1]); d = (q - p).normalized(); sd = V((-look, 0, 1)).normalized(); up = sd.cross(d).normalized(); up = up if up.y > 0 or abs(up.y) < .2 and up.x > 0 else -up
            o += [H([p - d * .05, p + d * .02, p + d * .10, p + d * .19, q - d * .015, q + d * .012], [.07, .105, .100, .074, .058, .03], [.07, .105, .105, .078, .055, .03], INK, 10, tuple(sd)), B(tuple(p + up * .085 - d * .01), .085, WOOL, 7, 5, (1.05, .8, 1.15)), B(tuple(p + up * .06 - d * .09), .10, WOOL2, 7, 5)]
            o += [L([q + up * .012 + sd * .024, q + up * .0 + d * .014, q + up * .012 - sd * .024], [.009, .013, .009], PINK, 5)]
            for s in (1, -1):
                o += eye(tuple(p + d * .085 + sd * s * .080 + up * .035), .026, tuple(sd * s + d * .5), GOLD, .6)
                o.append(leaf(tuple(p + sd * s * .085 + up * .03 - d * .01), tuple(sd * s + up * -.25 - d * .15), tuple(up), .16, .070, INK, .15))
            out(name, o + list(extra))
        flock("sheep_a", [(.36, .80, 0), (.56, .91, 0)], [(.60, .92, 0), (.83, .82, .0)], .0)
        # Grazing, with half of dinner still out of its mouth.
        flock("sheep_b", [(.36, .72, 0), (.60, .47, .02)], [(.64, .40, .02), (.76, .165, .03)], .1, [leaf((.77, .15, .03), (.6, .35, a), (0, 1, 0), .15, .022, MOSS, .5, 4) for a in (-.7, 0, .8)] + tuft((.80, -.02, .02), MOSS, 5, .15, 3))
        # Looking round at whoever is behind it. It has a bell, so it is in charge.
        flock("sheep_c", [(.34, .80, .02), (.50, .94, .09)], [(.52, .96, .11), (.60, .88, .335)], -3.0, [L([(.455 + .13 * cos(a) * .6, .885 - .075 * cos(a), .065 + .135 * sin(a)) for a in [2 * pi * i / 12 for i in range(13)]], .020, RED, 5), lathe((.555, .715, .10), [(.050, 0), (.054, .01), (.040, .06), (.022, .085)], BRASS, 9), B((.555, .715, .10), .020, IRON, 6, 4)])
        # What the dojo's five have on: a white belt. Nobody has passed yet.
        o = [L([(.02, .715 + .335 * cos(a), .405 * sin(a)) for a in [2 * pi * i / 18 for i in range(19)]], [.046] * 19, PAPER, 6), B((.02, .74, .415), .042, PAPER, 7, 5)] + [L([(.02, .74, .42), (-.03 + .10 * i, .62, .455), (-.05 + .15 * i, .50, .45)], [.034, .042, .040], PAPER, 5, .45) for i in (0, 1)]
        out("sheep_belt", o)

    if "cairn" in want:
        q = random.Random(4); o = [lathe((0, -.1, 0), [(.66, 0), (.58, .5), (.42, 1.0), (.26, 1.5), (.10, 1.95)], LIME2, 9)]
        y = -.14
        for k, (r_, n_, h_) in enumerate(((.66, 9, .44), (.56, 8, .40), (.45, 7, .37), (.335, 6, .34), (.22, 5, .31), (.11, 3, .27))):
            for i in range(n_): a = 2 * pi * (i + .5 * (k % 2)) / n_ + .12 * (q.random() - .5); w = 2 * pi * r_ / n_; o.append(rock((cos(a) * r_, y + .03 * (q.random() - .5), sin(a) * r_), (w * 1.18, h_ * (1.02 + .12 * q.random()), .44 - .03 * k), (LIME, LIME2, BONE2, LIME)[int(q.random() * 4)], pi / 2 - a, int(q.random() * 999), 8))
            y += h_ * .94
        o += [L([(0, 1.7, 0), (.01, 2.7, 0), (.0, 3.52, 0)], [.042, .034, .028], TIMBER, 7), B((0, 3.55, 0), .046, BRASS, 8, 6), pennant((0, 3.40, .02), .66, .42, RED, .05)] + [ring((0, z, .0), .038, .010, STRAW, "y", 9, 4) for z in (3.22, 3.36)]
        o += [B((cos(a) * r_, z, sin(a) * r_), .11, MOSS, 7, 5, (1.2, .6, 1)) for a, r_, z in ((.6, .74, .28), (2.7, .60, .68), (4.4, .50, 1.02), (5.4, .76, .26))]
        # The small stone fellow who minds the climbers, in his red bib, with a pebble for each who got here.
        c = V((.20, -.02, .86)); o += [rock(tuple(c + V((0, -.10, 0))), (.40, .20, .32), GRIT, .1, 5, 8, GRIT3), lathe(tuple(c + V((0, .10, 0))), [(.105, 0), (.120, .03), (.105, .17), (.075, .24), (.03, .26)], GRIT3, 10), B(tuple(c + V((0, .41, .01))), .092, GRIT3, 10, 8, (.95, 1.05, .95)), loft([[g(tuple(c + V((x * k, yy, z)))) for x, z in ((-1, .06), (-.5, .115), (0, .132), (.5, .115), (1, .06), (.5, .085), (0, .10), (-.5, .085))] for yy, k in ((.33, .070), (.26, .105), (.19, .095))], RED)]
        o += [L([tuple(c + V((s * .05, .425, .088))), tuple(c + V((s * .032, .418, .096))), tuple(c + V((s * .016, .425, .098)))], .006, INK, 4) for s in (1, -1)] + [L([tuple(c + V((-.018, .378, .096))), tuple(c + V((0, .372, .100))), tuple(c + V((.018, .378, .096)))], .005, INK, 4)] + [B(tuple(c + V((x, yy, z))), k, LIME2, 6, 5, (1, .6, 1)) for x, yy, z, k in ((-.26, .03, .02, .05), (.26, .02, .02, .055), (.265, .075, .02, .042), (.255, .115, .025, .030))]
        out("cairn", o)

    if "clock" in want:
        o = [rock((0, -.22, 0), (.80, .42, .80), GRIT, .2, 1, 10, GRIT3), rock((.05, -.10, .46), (.34, .24, .30), GRIT2, .3, 2, 8), L([(0, .10, 0), (0, .24, 0), (0, .30, 0), (0, 2.50, 0)], [.17, .17, .115, .095], TIMBER, 8), ring((0, 1.25, 0), .112, .018, BRASS, "y", 12, 4)]
        o += [L([(0, 2.12, s * .06), (0, 2.34, s * .24), (0, 2.52, s * .42)], [.045, .042, .040], TIMBER, 6) for s in (1, -1)] + [slab((0, 2.52, 0), (.38, .08, 1.08), TIMBER, 0, .015)]
        # The case, a face to the green, and hands that say it is always about to start.
        o += [slab((0, 3.05, 0), (.30, 1.00, .98), WOOD, 0, .04)] + [L([(x, 2.55, s * .47), (x, 3.55, s * .47)], .035, INK, 6) for s in (1, -1) for x in (.13, -.13)]
        disc = lambda x, r_, t, m, n=22: loft([[g((x + e, 3.05 + sin(2 * pi * i / n) * r_, cos(2 * pi * i / n) * r_)) for i in range(n)] for e in (-t, t)], m)
        o += [disc(.155, .43, .020, BRASS), disc(.180, .385, .010, PAPER)]
        for i in range(12): a = 2 * pi * i / 12; k = .30 if i % 3 == 0 else .325; o.append(L([(.194, 3.05 + cos(a) * k, -sin(a) * k), (.194, 3.05 + cos(a) * .355, -sin(a) * .355)], .013 if i % 3 == 0 else .008, INK, 4))
        for a, ln, w, m in ((R(-4), .29, .015, INK), (R(-33), .19, .020, RED)): dy, dz = cos(a), -sin(a); o.append(L([(.206, 3.05 - dy * .05, -dz * .05), (.206, 3.05 + dy * ln * .7, dz * ln * .7), (.206, 3.05 + dy * ln, dz * ln)], [w, w, w * .5], m, 5))
        o += [B((.208, 3.05, 0), .030, BRASS, 8, 6, (.6, 1, 1))]
        rf = lambda z: .11 * (abs(z) / .82) ** 2.2
        o += [loft([[g((x, y0 + rf(z), z)) for x, y0 in ((-.40, 3.58), (-.20, 3.70), (0, 3.86), (.20, 3.70), (.40, 3.58), (.38, 3.535), (0, 3.60), (-.38, 3.535))] for z in (-.82, -.6, -.3, 0, .3, .6, .82)], RED), L([(0, 3.87 + rf(z), z) for z in (-.85, -.6, -.3, 0, .3, .6, .85)], .040, INK, 6)] + [B((0, 3.88 + rf(.86), s * .87), .055, BRASS, 8, 6) for s in (1, -1)]
        o += [lathe((0, 2.18, .52), [(.075, 0), (.082, .012), (.062, .10), (.030, .14)], BRASS, 11), B((0, 2.17, .52), .025, IRON, 6, 5), L([(0, 2.31, .52), (0, 2.50, .50)], .010, STRAW, 4), L([(0, 2.16, .52), (.02, 1.86, .53)], .010, RED, 4), B((.02, 1.83, .53), .030, RED, 6, 5)]
        o += tuft((.10, -.02, -.42), MOSS, 5, .24, 4)
        out("clock", o)
        o = [rock((0, -.22, 0), (.80, .42, .76), GRIT, .5, 7, 10, GRIT3), L([(0, .1, 0), (.01, 2.4, 0), (0, 4.90, 0)], [.095, .078, .055], TIMBER, 8), lathe((0, 4.88, 0), [(.05, 0), (.09, .03), (.09, .07), (.04, .12), (.065, .17), (.02, .24)], BRASS, 10)]
        for k in range(7): y = 1.65 + .44 * k; o += [ring((0, y + .08, 0), .098 - .006 * k, .016, STRAW, "y", 9, 4), pennant((0, y, .07), .56, .34, RED if k % 2 == 0 else PAPER, .04 if k % 2 else -.04)]
        o += [slab((.10, 1.10, 0), (.03, .34, .46), WOOD2, 0, .008)] + [L([(.120, 1.19 - .09 * i, -.15), (.120, 1.19 - .09 * i, .15 - .10 * (i == 2))], .009, INK, 4) for i in range(3)]
        out("long_post", o)
        o = [rock((0, -.16, 0), (.46, .28, .46), GRIT, .3, 9, 9, GRIT3), L([(0, -.1, 0), (0, 1.6, 0), (0, 3.30, 0)], [.075, .064, .055], RED, 8), L([(0, -.1, 0), (0, .34, 0)], [.088, .084], INK, 8), B((0, 3.36, 0), .078, BRASS, 9, 7)] + [ring((0, y, 0), .070, .016, STRAW, "y", 10, 4) for y in (3.12, 3.16)]
        out("start_pole", o)
        sag = lambda z: 3.14 - .20 * (1 - (z / 2.6) ** 2)
        o = [L([(0, sag(z), z) for z in [-2.6 + .4 * i for i in range(14)]], .026, STRAW, 6)]
        for k in range(5):
            z = -2.0 + k; y = sag(z); o.append(loft([[g((e + t, y - .02 - .40 * v, z + zz * w)) for t, zz in ((-.008, -1), (.008, -1), (.008, 1), (-.008, 1))] for v, w, e in ((0, .19, 0), (.4, .16, .03), (.75, .10, -.01), (1, .035, .02))], RED if k % 2 == 0 else PAPER))
        out("start_cord", o)

    if "lamp" in want:
        # A stone lantern: six-sided, older than the village, with moss on the side the weather comes from.
        lx = lambda pts, m, y=0: lathe((0, y, 0), pts, m, 6)
        o = [rock((0, -.24, 0), (1.05, .30, 1.0), GRIT2, .2, 3, 11), lx([(.44, .02), (.46, .06), (.42, .17), (.30, .24), (.21, .27)], GRIT), lathe((0, 0, 0), [(.175, .26), (.160, .34), (.150, .74), (.160, 1.12), (.175, 1.20)], GRIT3, 12), ring((0, .74, 0), .158, .030, GRIT, "y", 12, 5)]
        o += [lx([(.20, 1.19), (.40, 1.30), (.42, 1.34), (.42, 1.41), (.38, 1.43)], GRIT), lx([(.355, 1.85), (.37, 1.88), (.36, 1.93)], GRIT2)]
        for i in range(6): a = 2 * pi * i / 6; o.append(L([(cos(a) * .315, 1.42, sin(a) * .315), (cos(a) * .315, 1.87, sin(a) * .315)], .050, GRIT, 5))
        for i in range(6):          # a rail across each window
            a, b = 2 * pi * i / 6, 2 * pi * (i + 1) / 6; o.append(L([(cos(a) * .315, 1.50, sin(a) * .315), (cos(b) * .315, 1.50, sin(b) * .315)], .034, GRIT3, 5))
        cap = []
        for r_, y, up in ((.36, 1.90, 0), (.62, 1.915, .075), (.635, 1.985, .085), (.40, 2.075, .02), (.20, 2.19, 0), (.13, 2.22, 0)): cap.append([g((cos(2 * pi * j / 12) * r_ * (1 if j % 2 == 0 else .90), y + up * (j % 2 == 0), sin(2 * pi * j / 12) * r_ * (1 if j % 2 == 0 else .90))) for j in range(12)])
        o += [loft(cap, GRIT), lathe((0, 2.21, 0), [(.12, 0), (.14, .03), (.09, .06), (.115, .13), (.085, .20), (.02, .27)], GRIT3, 10)]
        o += [B((-.34, 2.06, .18), .13, MOSS, 8, 5, (1.4, .4, 1)), B((-.10, 2.13, .24), .09, MOSS, 7, 4, (1.3, .5, 1)), B((-.36, .10, .20), .12, MOSS, 8, 5, (1.2, .6, 1))] + tuft((.46, -.04, .20), MOSS, 5, .24, 6) + tuft((-.40, -.04, -.34), MOSS, 5, .22, 7)
        out("lamp", o)
        o = [lathe((0, 0, 0), [(.12, -.215), (.19, -.18), (.215, -.06), (.215, .06), (.19, .16), (.10, .19)], GOLD, 10)]
        out("lamp_fire", o)
        # The home one: a red cloth round its neck, tied by someone who comes back every year.
        o = [L([(cos(2 * pi * i / 14) * .178, 1.10 + .012 * (i % 2), sin(2 * pi * i / 14) * .178) for i in range(15)], .050, RED, 6), B((.02, 1.09, .205), .058, RED, 8, 6)] + [L([(.02, 1.09, .21), (.02 + s * .06, .95, .245), (.02 + s * .10, .80, .235)], [.030, .045, .050], RED, 5, .4) for s in (1, -1)]
        out("lamp_cloth", o)

    if "sack" in want:
        # The coal sack of the fell race: carried on the back, the hero's back at -z, the painted side to whoever is behind.
        SB = [(-.44, .13, .10), (-.42, .23, .17), (-.30, .31, .245), (-.10, .315, .255), (.10, .29, .23), (.27, .22, .175), (.37, .115, .10)]
        o = [loft([[g((cos(2 * pi * j / 14) * w * (1 + .05 * sin(j * 2.1 + i)), y, sin(2 * pi * j / 14) * d * (1 + .05 * cos(j * 1.7 + i)))) for j in range(14)] for i, (y, w, d) in enumerate(SB)], SACK), loft([[g((cos(2 * pi * j / 14) * w * (1 + .10 * (j % 2)), y, sin(2 * pi * j / 14) * w * .9 * (1 + .10 * (j % 2)))) for j in range(14)] for y, w in ((.35, .11), (.41, .10), (.50, .165), (.565, .200), (.555, .165), (.50, .12))], SACK), L([(cos(2 * pi * i / 12) * .120, .405, sin(2 * pi * i / 12) * .108) for i in range(13)], .024, RED, 6), B((.02, .405, .125), .034, RED, 7, 5)]
        o += [L([(.02, .405, .13), (.02 + s * .05, .33, .165), (.02 + s * .07, .24, .215)], [.016, .020, .018], RED, 5, .6) for s in (1, -1)]
        o += [rock((x, y, z), (.15, .13, .14), m, a, i, 7) for i, (x, y, z, a, m) in enumerate(((-.07, .50, .03, .3, INK), (.07, .51, -.02, 1.1, IRON2), (.0, .56, .0, 2.0, INK)))]
        o += [L([(-.13, .06, .235), (-.13, -.28, .235)], .008, HORN2, 4)] + [L([(-.16, y, .228), (-.10, y, .240)], .008, HORN2, 4) for y in (.0, -.09, -.18, -.26)]        # stitched up after last year
        o += [slab((.10, -.24, .222), (.17, .15, .022), TWEED, 0, .006), ring((.06, -.05, .252), .078, .014, INK, "z", 14, 4), B((.06, -.05, .250), .040, INK, 7, 5, (1, 1, .4))]
        o += [L([(s * .10, .33, -.12), (s * .17, .28, -.24), (s * .19, .0, -.27), (s * .20, -.26, -.20)], .024, RED2, 5, .7) for s in (1, -1)]
        out("sack", o)


_oni_mark()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
