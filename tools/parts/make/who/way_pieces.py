"""The wayside oddities (batch 21), for game/land/wayside.gd: `way_<site>` is what stands still, with its origin on the ground at the
site; the other pieces are its moving parts, each with its origin where the script holds it. All points are the game's own (x, y up, z)."""


def _oni_way():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "crow,cheese,dojo,box,kettle,desk,sauna,stones,tea,hop,snorkel,post").split(",")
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

    if "crow" in want:
        # A parson made of straw. The living is worth forty pound a year, and he has never missed a service.
        o = [L([(0, -.1, 0), (.02, .5, .01), (-.01, 1.2, 0), (0, 2.0, 0)], [.075, .060, .055, .050], WD, 8), L([(-1.02, 1.63, .01), (-.4, 1.60, -.01), (.3, 1.61, .0), (1.04, 1.64, -.01)], [.042, .050, .050, .038], WD, 7)]
        for i in range(8): a = 2 * pi * i / 8; o.append(rock((cos(a) * .24, -.06, sin(a) * .24), (.22, .17 + .04 * (i % 2), .18), (GRIT, GRIT2, GRIT3)[i % 3], -a, i, 7))
        CT = [(.62, .33, .25), (.80, .30, .215), (1.05, .235, .165), (1.20, .205, .150), (1.40, .245, .165), (1.58, .255, .160), (1.70, .16, .125), (1.79, .10, .095)]
        o.append(loft([[g((sin(2 * pi * j / 16) * w * (1 + .07 * (j % 2) * (y < 1.1)), y + .03 * (j % 3) * (y < .7), cos(2 * pi * j / 16) * d * (1 + .07 * (j % 2) * (y < 1.1)))) for j in range(16)] for y, w, d in CT], INDIGO))
        f = lambda x, y, k=0: (x, y, sqrt_(max(1 - (x / lerpt([(q[0], q[1]) for q in CT], y)[0]) ** 2, .02)) * lerpt([(q[0], q[2]) for q in CT], y)[0] + k)
        o.append(L([f(.0, y, .006) for y in (.66, .85, 1.05, 1.2, 1.4, 1.6)], .012, INDIGO2, 4)); o += [B(f(.05, y, .012), .020, BRASS, 7, 5, (1, 1, .6)) for y in (.95, 1.08, 1.33, 1.46, 1.58)]
        o.append(L([(sin(2 * pi * i / 16) * .222, 1.19 + .012 * (i % 2), cos(2 * pi * i / 16) * .165) for i in range(17)], .024, STRAW, 6)); o += [L([(-.07, 1.19, .165), (-.10 - .04 * i, 1.08, .20), (-.08 - .06 * i, .96 - .05 * i, .225)], [.022, .020, .026], STRAW, 5) for i in (0, 1)]
        for i in range(12): a = 2 * pi * i / 12 + .15; o.append(leaf((sin(a) * .27, .68, cos(a) * .20), (sin(a) * .35, -1, cos(a) * .30), (sin(a), .2, cos(a)), .22 + .06 * (i % 3), .07, STRAW if i % 3 else HORN, .1, 5))
        for s in (1, -1):
            o.append(L([(s * .16, 1.60, 0), (s * .42, 1.585, .0), (s * .66, 1.565, .0), (s * .86, 1.545, .0)], [.125, .120, .130, .165], INDIGO, 10, .92)); o.append(L([(s * .845, 1.545, 0), (s * .885, 1.542, 0)], [.172, .170], INDIGO2, 10, .92))
            for i in range(7): a = 2 * pi * i / 7; o.append(leaf((s * .86, 1.55 + sin(a) * .06, cos(a) * .06), (s, .35 * sin(a) - .12, .45 * cos(a)), (0, sin(a), cos(a)), .24 + .05 * (i % 2), .06, STRAW if i % 2 else HORN, .1, 5))
            o.append(slab((s * .062, 1.655, .150), (.075, .20, .016), PAPER, 0, .006))      # his bands
        o += [slab((.12, .93, .212), (.15, .16, .02), RED2, .25, .008)] + [L([(.05 + .05 * i, 1.012, .222), (.055 + .05 * i, .985, .228)], .008, PAPER, 4) for i in range(4)]   # a patch
        HD = [(1.76, .10, .10), (1.82, .165, .155), (1.93, .215, .20), (2.06, .225, .21), (2.18, .20, .19), (2.27, .13, .13)]
        o.append(loft([[g((sin(2 * pi * j / 14) * w, y, cos(2 * pi * j / 14) * d)) for j in range(14)] for y, w, d in HD], SACK)); o.append(L([(sin(2 * pi * i / 14) * .125, 1.785, cos(2 * pi * i / 14) * .12) for i in range(15)], .024, STRAW2, 5))
        for i in range(9): a = 2 * pi * i / 9; o.append(leaf((sin(a) * .10, 1.79, cos(a) * .10), (sin(a), -.45, cos(a)), (0, 1, 0), .13, .04, STRAW, .2, 4))
        h = lambda x, y, k=0: (x, y, sqrt_(1 - (x / .222) ** 2) * .203 + k)
        o += [L([h(-.105, 1.915), h(-.05, 1.895, .006), h(.03, 1.895, .006), h(.115, 1.93)], .010, INK, 4)] + [L([h(x, 1.875 + .06 * abs(x), .006), h(x, 1.93 + .06 * abs(x), .006)], .007, INK, 4) for x in (-.09, -.04, .01, .06, .10)]
        o += [B(h(-.082, 2.045, -.002), .042, INK, 10, 7, (1, 1, .5)), B(h(.085, 2.05, -.002), .036, BRASS, 10, 7, (1, 1, .5))] + [L([h(.085 - .012, 2.05, .018), h(.085 + .012, 2.05, .018)], .006, INK, 4)] + [L([h(-.13, 2.115), h(-.05, 2.10, .004)], .010, STRAW2, 4), L([h(.05, 2.115, .004), h(.13, 2.105)], .010, STRAW2, 4), H([h(0, 2.02, -.01), h(0, 1.985, .035), h(0, 1.97, .010)], [.02, .032, .01], [.02, .025, .01], STRAW2, 6)]
        # The hat: a parson's, wide, with one corner that something has been at.
        o.append(loft([[g((sin(2 * pi * j / 20) * r_ * (1 - .10 * (j == 3) * (r_ > .4)), 2.235 + y + .05 * (abs(sin(2 * pi * j / 20)) ** 2) * (r_ > .3), cos(2 * pi * j / 20) * r_)) for j in range(20)] for r_, y in ((.10, -.01), (.44, .0), (.47, .012), (.44, .026), (.24, .032), (.235, .10), (.225, .20), (.15, .235), (.03, .24))], CROW)); o.append(ring((0, 2.285, 0), .240, .022, RED, "y", 18, 5)); o += [leaf((-.20, 2.29, .13), (-.35, 1, -.15), (0, .1, 1), .26, .07, CROW2), leaf((-.205, 2.28, .12), (-.6, 1, .1), (0, .1, 1), .18, .05, PAPER)]
        o += [H([(-.13, 1.42, .165), (-.13, 1.48, .175), (-.13, 1.53, .185)], [.035, .042, .02], [.028, .034, .018], TWEED, 8), B((-.155, 1.545, .178), .018, PINK, 6, 5), B((-.105, 1.545, .178), .018, PINK, 6, 5), B((-.143, 1.515, .212), .007, INK, 4, 3), B((-.117, 1.515, .212), .007, INK, 4, 3), slab((-.13, 1.405, .172), (.12, .09, .03), INDIGO2, 0, .008)]    # the congregation
        o += tuft((.34, -.02, .25), MOSS, 5, .26, 1) + tuft((-.32, -.02, -.22), MOSS, 5, .3, 2)
        out("crow", o)
        o = [H([(0, .10, -.20), (0, .11, -.13), (0, .105, -.02), (0, .12, .09), (0, .18, .16), (0, .245, .185)], [.03, .085, .115, .105, .075, .05], [.025, .075, .105, .10, .075, .05], CROW, 12), B((0, .268, .20), .082, CROW, 12, 8, (.92, .95, 1.08))]
        o += [H([(0, .272, .26), (0, .272, .32), (0, .255, .38), (0, .232, .405)], [.036, .030, .017, .005], [.030, .026, .016, .005], IRON2, 8), H([(0, .245, .26), (0, .240, .32), (0, .232, .365)], [.028, .022, .005], [.012, .010, .005], IRON, 7)]
        for s in (1, -1):
            o.append(H([(s * .085, .15, .10), (s * .115, .135, .02), (s * .110, .115, -.10), (s * .06, .095, -.26)], [.02, .075, .07, .012], [.012, .022, .022, .010], CROW2, 8, (0, 1, 0))); o += [leaf((s * (.122 - .004 * i), .155 - .032 * i, .03 - .03 * i), (-s * .18, -.10, -1), (s, .1, 0), .25 - .02 * i, .05, CROW if i % 2 else CROW2, .05, 5) for i in range(3)]
            o += [L([(s * .045, .06, .0), (s * .05, .0, .02)], [.022, .013], IRON2, 6)] + [L([(s * .05, .006, .015), (s * .05 + (i - 1) * .025, .004, .075), (s * .05 + (i - 1) * .03, -.012, .095)], [.013, .010, .005], IRON2, 5) for i in range(3)]
            o += eye((s * .062, .285, .235), .019, (s, .1, .5), GOLD if s > 0 else BONE, .55)
        o += [leaf(((i - 1.5) * .025, .115, -.17), ((i - 1.5) * .10, -.12, -1), (0, 1, 0), .25, .06, CROW if i % 2 else CROW2, .0, 5) for i in range(4)] + [leaf((x, .19, .205), (x * 4, -1, .3), (0, .2, 1), .08, .035, CROW2, .1, 4) for x in (-.03, 0, .03)]
        o += [ring((.074, .285, .248), .034, .006, BRASS, "x", 14, 4), L([(.078, .255, .24), (.09, .19, .20), (.10, .15, .12)], .005, BRASS, 4)]          # his monocle
        o += [L([(sin(2 * pi * i / 12) * .070, .205, .175 + cos(2 * pi * i / 12) * .072) for i in range(13)], .017, PAPER, 5)] + [slab((s * .02, .165, .252), (.026, .06, .012), PAPER, 0, .004) for s in (1, -1)]       # he takes the collection
        out("crow_bird", o)
        base = lambda i: [rock((0, -.12, 0), (.84, .52, .74), GRIT, 0, 20 + i, 10, GRIT3), B((-.26, .33, .20), .10, MOSS, 8, 5, (1.2, .5, 1)), L([(cos(2 * pi * k / 18) * .43, .17 + .012 * (k % 2), sin(2 * pi * k / 18) * .39) for k in range(19)], .028, STRAW, 6)] + [loft([[g((x + (.032 if j % 2 else -.032) * (1 if j < 2 else 1), .15 - .055 * j, .405 + .01 * j)), g((x + (.032 if j % 2 else -.032) + .05, .15 - .055 * j, .405 + .01 * j)), g((x + (.032 if j % 2 else -.032) + .05, .15 - .055 * j, .393 + .01 * j)), g((x + (.032 if j % 2 else -.032), .15 - .055 * j, .393 + .01 * j))] for j in range(4)], PAPER) for x in (-.16, .10)]
        o = base(0) + [H([(0, .42, -.08), (0, .50, -.085), (0, .62, -.09), (0, .74, -.095), (0, .80, -.10)], [.095, .100, .098, .112, .120], [.115, .115, .105, .118, .125], WOOD, 12), H([(0, .46, -.17), (0, .465, -.02), (0, .455, .12), (0, .445, .21), (0, .44, .24)], [.075, .100, .108, .085, .03], [.055, .062, .060, .045, .02], WOOD, 12)]
        o += [slab((0, .405, .035), (.21, .03, .42), IRON, 0, .01), slab((0, .40, -.13), (.18, .05, .11), IRON, 0, .01), lathe((0, .80, -.10), [(.09, 0), (.128, .0), (.130, .025), (.10, .028), (.09, .0)], WOOD2, 14), L([(0, .80, -.225), (0, .87, -.235), (0, .80, -.245)], .012, WOOD2, 5)] + [L([(-.055, .54 + .055 * i, .012 - .012 * i), (0, .555 + .055 * i, .030 - .012 * i), (.055, .54 + .055 * i, .012 - .012 * i)], .010, RED, 4) for i in range(4)] + [L([(s * .01, .73, -.0), (s * .07, .69, .03), (s * .05, .63, .045)], .009, RED, 4) for s in (1, -1)] + [H([(0, .49, .20), (.0, .475, .27), (.0, .46, .31)], [.05, .045, .02], [.012, .014, .01], PINK, 7)]      # its tongue is out
        out("crow_boot", o)
        o = base(1) + [lathe((0, .41, 0), [(.15, 0), (.178, .0), (.182, .03), (.165, .05), (.158, .16), (.145, .25), (.11, .31), (.04, .335)], lambda r, c: BRASS2 if r in (2, 3) else BRASS, 18), ring((0, .57, 0), .162, .010, BRASS2, "y", 18, 4), ring((0, .66, 0), .148, .010, BRASS2, "y", 18, 4), L([(-.045, .735, 0), (-.05, .80, 0), (0, .84, 0), (.05, .80, 0), (.045, .735, 0)], .018, BRASS2, 6)]
        o += [B((sin(a) * .152, .70 - .03 * j, cos(a) * .152), .014, BRASS2, 5, 4) for j in (0,) for a in [2 * pi * i / 12 for i in range(12)]] + [L([(0, .84, 0), (.08, .80, .06), (.17, .62, .10), (.20, .46, .16)], [.016, .018, .018, .016], RED, 5), L([(.20, .47, .16), (.21, .41, .18)], [.022, .034], RED, 6), B((0, .435, .05), .035, IRON, 7, 5), B((0, .60, .160), .034, BRASS2, 9, 6, (1, 1, .4))]
        out("crow_bell", o)
        o = base(2) + [lathe((0, .40, 0), [(.09, 0), (.115, .015), (.118, .20), (.105, .26), (.05, .32), (.044, .42), (.055, .425), (.055, .45), (.04, .455)], GLASS, 14), lathe((0, .845, 0), [(.036, 0), (.040, .05), (.036, .06)], SACK, 9), L([(sin(2 * pi * i / 12) * .052, .755, cos(2 * pi * i / 12) * .052) for i in range(13)], .012, RED, 5), L([(.0, .75, .055), (.02, .66, .095), (.025, .56, .125)], [.010, .010, .022], RED, 5)]
        o += [loft([[g((sin(a) * r_, y, cos(a) * r_)) for a, r_ in [(R(-50 + 20 * i), .124) for i in range(6)] + [(R(50 - 20 * i), .112) for i in range(6)]] for y in (.455, .565)], PAPER)] + [L([(sin(a) * .128, .535, cos(a) * .128), (sin(a) * .128, .485, cos(a) * .128)], .008, INK, 4) for a in (-.35, .0, .35)] + [L([(-.10, .42, .18), (-.13, .435, .22)], [.03, .03], BONE, 8), lathe((-.17, .40, .16), [(.022, 0), (.03, .01), (.034, .05), (.028, .05), (.02, .02)], BONE, 9)]
        out("crow_bottle", o)

    if "cheese" in want:
        o = [lathe((0, 0, 0), [(.30, 0), (.345, .02), (.375, .20), (.385, .34), (.375, .48), (.345, .66), (.30, .68)], WOOD, 16)] + [ring((0, y, 0), r_, .016, IRON, "y", 18, 4) for y, r_ in ((.09, .362), (.22, .380), (.46, .380), (.59, .360))] + [L([(sin(a) * .352, .03, cos(a) * .352), (sin(a) * .388, .34, cos(a) * .388), (sin(a) * .350, .65, cos(a) * .350)], .008, TIMBER, 4) for a in [2 * pi * i / 12 for i in range(12)]]
        q = lambda a, r_, y: g((sin(a) * r_, y, cos(a) * r_))         # the cloth over it, hanging in folds
        o.append(loft([[q(2 * pi * j / 24, r_ + w * (j % 2), y - 2.2 * w * (j % 2)) for j in range(24)] for r_, y, w in ((.40, .47, .05), (.405, .60, .025), (.40, .70, .008), (.36, .73, 0), (.05, .735, 0))], PAPER)); o.append(limb([q(2 * pi * j / 24, .402 + .046 * (j % 2), .505 - .10 * (j % 2)) for j in range(25)], [.014] * 25, RED, 4))
        o += [lathe((0, .73, 0), [(.30, 0), (.33, .012), (.33, .03), (.26, .045), (.20, .10), (.36, .125), (.37, .15), (.06, .155)], WOOD2, 18)]
        o += [slab((-.62, .02, .35), (.42, .30, .30), WOOD2, .3, .02), slab((-.62 + .12 * cos(.3), .02, .35 - .12 * sin(.3)), (.035, .312, .312), IRON, .3, .006), slab((-.62 - .12 * cos(.3), .02, .35 + .12 * sin(.3)), (.035, .312, .312), IRON, .3, .006), lathe((-.60, .17, .36), [(.045, 0), (.085, .01), (.095, .07), (.05, .12), (.035, .14), (.06, .165), (.02, .16)], TWEED, 10), ring((-.60, .305, .36), .042, .010, RED, "y", 9)] + tuft((.55, -.02, -.35), MOSS, 5, .25, 4) + tuft((-.5, -.02, -.5), MOSS, 5, .2, 5)
        out("cheese", o)
        o = []
        for s in (1,):          # a banner at each side of the start, on the slope
            x = 0; o += [L([(x, -.1, 0), (x, 1.0, 0), (x + .01, 2.14, 0)], [.045, .036, .028], TIMBER, 7), L([(x, 2.06, -.04), (x, 2.06, 0.52)], .017, TIMBER, 5), B((x + .01, 2.17, 0), .048, BRASS, 9, 6)] + [rock((x + .14 * cos(a), -.05, 0 + .14 * sin(a)), (.17, .15, .15), GRIT, a, 40 + int(a * 3), 7) for a in (0, 1.6, 3.1, 4.7)]
            yz = [(2.04, 0), (1.80, .03), (1.55, -.01), (1.30, .035), (1.05, .0), (.86, .05)]; o.append(loft([[g((x + dx + e, y, z)) for z, e in ((.05, 0), (.28, .015 * s), (.50, 0))] + [g((x + dx + e - .010, y, z)) for z, e in ((.50, 0), (.28, .015 * s), (.05, 0))] for y, dx in yz], lambda r, c: RED if r < 5 else RED2)); o += [ring((x, y, .03), .040, .010, INK, "y", 8, 4) for y in (1.95, 1.5, 1.05)]
            for f in (1, -1):       # a cheese for a crest, one slice gone
                xx = x + .010 * f - .004 + (.018 * s); o.append(loft([[g((xx + e, 1.60, .28))] * 11 if False else [g((xx + e, 1.60 + .15 * sin(a), .28 + .15 * cos(a))) for a in [R(35 + 29 * i) for i in range(11)]] + [g((xx + e, 1.60, .28))] for e in (-.006 + .010 * f, .006 + .010 * f)], CHEESE)); o += [B((xx + .016 * f, 1.60 + dy, .28 + dz), .020, CHEESE2, 6, 4, (.4, 1, 1)) for dy, dz in ((.07, -.03), (-.05, .05), (-.05, -.07), (.03, -.10))]
        out("cheese_flag", o)
        o = [lathe((0, 0, 0), [(.30, -.118), (.372, -.112), (.405, -.085), (.415, -.05), (.415, .05), (.405, .085), (.372, .112), (.30, .118)], lambda r, c: CHEESE if r in (0, 1, 8, 7) else RED, 26), ring((0, .062, 0), .413, .012, RED2, "y", 26, 4), ring((0, -.062, 0), .413, .012, RED2, "y", 26, 4)]
        for s in (1, -1):
            o.append(lathe((0, s * .114, 0), [(.02, -.004), (.28, -.004), (.285, .004), (.02, .006)], CHEESE, 20)); o += [B((cos(a) * r_, s * .116, sin(a) * r_), k, CHEESE2, 8, 5, (1, .22, 1)) for a, r_, k in ((.4, .22, .036), (1.5, .30, .028), (2.3, .17, .044), (3.4, .27, .034), (4.3, .13, .026), (5.2, .25, .046), (5.9, .33, .022))]
            o += [ring((0, s * .117, 0), .080, .010, RED2, "y", 14, 4), L([(-.045, s * .120, .02), (0, s * .122, -.045), (.045, s * .120, .02)], .011, RED2, 4), L([(0, s * .120, -.04), (0, s * .120, .055)], .011, RED2, 4)]
        o += [slab((sin(a) * .414, 0, cos(a) * .414), (.12, .075, .02), PAPER, a, .006) for a in (0, 2.1, 4.2)]     # H for Hawton, no doubt, under the wax
        out("cheese_wheel", o)

    if "dojo" in want:
        o = [rock((1.8, -.14, 0), (1.75, .545, 1.5), GRIT, .2, 3, 12, GRIT3), rock((1.0, -.12, .55), (.6, .30, .5), GRIT2, .5, 4), rock((2.55, -.12, -.62), (.5, .34, .5), GRIT2, .2, 5), B((1.25, .36, -.45), .16, MOSS, 9, 5, (1.3, .35, 1)), slab((1.8, .405, 0), (1.15, .022, .84), STRAW, .0, .008)] + [L([(1.22, .418, .42 * s), (2.38, .418, .42 * s)], .016, INDIGO2, 4) for s in (1, -1)]
        for s in (1, -1): z = 1.5 * s; o += [L([(3.0, -.12, z * 1.03), (3.0, 1.1, z), (3.0, 2.24, z * .955)], [.10, .088, .080], RED, 10), L([(3.0, -.12, z * 1.03), (3.0, .16, z * 1.022)], [.128, .118], INK, 10), rock((3.0, -.12, z * 1.03), (.48, .17, .48), GRIT, 0, 6 + s, 9)]
        o += [loft([[g((3.0 + x, y + yy + .16 * (abs(z) / 1.95) ** 2.4, z)) for x, yy in ((-w, 0), (w, 0), (w * .85, h_), (-w * .85, h_))] for z in [-1.98 + .33 * i for i in range(13)]], m) for y, h_, w, m in ((2.22, .12, .115, RED), (2.33, .07, .155, INK))]
        o += [L([(3.0, 1.86, -1.72), (3.0, 1.86, 1.72)], .062, RED, 8), slab((3.0, 2.05, 0), (.07, .28, .26), PAPER, 0, .012), slab((3.0, 2.05, 0), (.055, .34, .32), INK, 0, .01)]
        for f in (1, -1): o += [H([(3.0 + .036 * f, 2.00, s * .038), (3.0 + .040 * f, 2.06, s * .034), (3.0 + .036 * f, 2.12, s * .012)], [.026, .024, .006], [.008, .009, .006], INK, 6, (0, 0, 1)) for s in (1, -1)]      # the school's mark: one hoof
        rp = [(2.98, 1.80 - .13 * sin(pi * i / 12), -1.42 + 2.84 * i / 12) for i in range(13)]; o.append(L(rp, [.030 + .022 * sin(pi * i / 12) for i in range(13)], STRAW, 7)); o += [loft([[g((2.97 + d, y0 - .06 * j, z + (.035 if j % 2 else -.035) + e)) for d, e in ((-.006, -.028), (-.006, .028), (.006, .028), (.006, -.028))] for j in range(5)], PAPER) for z, y0 in ((-.9, 1.68), (-.32, 1.62), (.32, 1.62), (.9, 1.68))]
        # The rack: three staffs and a crook.
        o += [L([(2.55, -.1, -1.02 + .5 * i), (2.55, .62, -1.02 + .5 * i)], .03, TIMBER, 6) for i in (0,)] + [L([(2.5, .0, -1.32), (2.62, .0, -.86)], .02, TIMBER, 5)]
        o += tuft((1.1, .02, -.75), MOSS, 5, .24, 7) + tuft((2.5, .02, .85), MOSS, 5, .24, 8)
        out("dojo", o)
        W_ = lambda r, c: WOOL
        o = [H([(.46, .52, 0), (.40, .54, 0), (.22, .58, 0), (-.02, .59, 0), (-.25, .60, 0), (-.40, .62, 0)], [.12, .25, .325, .335, .30, .16], [.12, .22, .28, .29, .275, .16], WOOL, 14, (0, 0, 1))]
        for i in range(46):        # curls
            y = 1 - 2 * (i + .5) / 46; a = i * 2.39996; r_ = sqrt_(1 - y * y); p = (.02 + .44 * r_ * cos(a), .585 + .275 * y, .325 * r_ * sin(a))
            if y > -.75: o.append(B(p, .090 + .014 * (i % 3), WOOL if i % 4 else WOOL2, 6, 4))
        for x in (.27, -.27):
            for s in (1, -1): o += [L([(x, .42, s * .17), (x + .01, .22, s * .175), (x, .07, s * .18)], [.072, .048, .042], INK, 7), H([(x + .02, .07, s * .18), (x - .01, .02, s * .18), (x - .03, .0, s * .18)], [.048, .056, .05], [.052, .062, .05], IRON2, 8, (0, 0, 1))]
        o += [H([(-.30, .70, 0), (-.44, .78, 0), (-.55, .815, 0), (-.68, .765, 0), (-.79, .695, 0), (-.83, .67, 0)], [.13, .135, .135, .105, .080, .04], [.13, .14, .145, .105, .075, .04], lambda r, c: INK if r >= 2 else WOOL, 12, (0, 0, 1)), B((-.50, .925, 0), .105, WOOL, 9, 6, (1.1, .75, 1.2)), B((-.60, .905, .0), .07, WOOL2, 8, 5, (1, .7, 1.3))]
        o.append(L([(-.845, .690, -.03), (-.85, .675, 0), (-.845, .690, .03)], [.012, .016, .012], PINK, 5)); o.append(L([(-.80, .645, -.045), (-.825, .635, 0), (-.80, .645, .045)], .008, WOOL2, 4))
        for s in (1, -1):
            o += eye((-.625, .815, s * .098), .033, (-.55, .05, s), GOLD, .6); o.append(L([(-.69, .845, s * .070), (-.635, .872, s * .105), (-.57, .865, s * .125)], [.012, .020, .008], WOOL, 5))
            hn = [(-.52 + .165 * (1 - .10 * i) * sin(.55 * i) * 1.0, .82 + .155 * (1 - .085 * i) * cos(.55 * i), s * (.13 + .022 * i)) for i in range(10)]; o.append(L(hn, [.066, .064, .060, .055, .050, .044, .037, .029, .020, .008], HORN, 9)); o += [L([V(hn[i]).lerp(V(hn[i + 1]), .3), V(hn[i]).lerp(V(hn[i + 1]), .5)], .066 - .005 * i, BRASS2, 9) for i in range(0, 7)]
            o.append(leaf((-.47, .80, s * .17), (.25, -.35, s), (0, .4, .2), .17, .075, INK, .2))
        # The headband, and a black belt round the wool. He was given neither.
        o += [L([(-.545 + .150 * cos(a) * 1.0, .885 + .030 * cos(a), .155 * sin(a)) for a in [2 * pi * i / 16 for i in range(17)]], [.030] * 17, RED, 6, .8), B((-.385, .915, 0), .040, RED, 8, 6)] + [L([(-.38, .915, 0), (-.27, .95, s * .06), (-.16, .92, s * .11), (-.07, .945, s * .13)], [.018, .036, .036, .026], RED, 5, .35) for s in (1, -1)]
        o += [L([(.06, .585 + .365 * cos(a), .395 * sin(a)) for a in [2 * pi * i / 20 for i in range(21)]], [.034] * 21, INK, 6), B((.055, .62, -.405), .048, INK, 8, 6)] + [L([(.055, .62, -.41), (.02 + .10 * i, .48, -.45), (.0 + .16 * i, .34, -.44)], [.026, .030, .030], INK, 5, .45) for i in (0, 1)] + [L([(.004 + .152 * i, .375, -.442), (.0 + .16 * i, .345, -.441)], .033, RED, 5, .5) for i in (0, 1)]
        o += [B((.52, .60, 0), .09, WOOL, 9, 6, (1, 1.1, .9))]
        out("dojo_ram", o)

    if "box" in want:
        o = [rock((-1.6 + .8 * k, -.16, .9 - .5 * (k % 2)), (.82, .245, 1.18), (LIME, LIME2, LIME)[k % 3], .1 * k, 50 + k, 11, LIME) for k in range(5)] + [rock((x, -.14, z), (.5, .22, .42), LIME2, x, 60 + int(9 * x), 8) for x, z in ((-.95, -.35), (.9, -.45), (.05, -.72))]
        PB = [(.33, -.10), (.335, .06), (.30, .08), (.275, .11), (.270, 1.22), (.285, 1.24), (.300, 1.27), (.300, 1.31), (.27, 1.33)]
        o += [lathe((0, 0, 0), PB, lambda r, c: INK if r <= 2 else RED, 20), ring((0, .42, 0), .276, .014, RED2, "y", 20, 4)]
        # A little shrine roof, since somebody asked it for rain once and it rained.
        rf = lambda t, y, k: [g((sx * k * (1 + .0 * t), y + .10 * (abs(sx) * abs(sz)) ** 2 * (k / .5), sz * k)) for sx, sz in [(-1, -1), (-.5, -1), (0, -1), (.5, -1), (1, -1), (1, -.5), (1, 0), (1, .5), (1, 1), (.5, 1), (0, 1), (-.5, 1), (-1, 1), (-1, .5), (-1, 0), (-1, -.5)]]
        o += [loft([rf(0, 1.335, .30), rf(0, 1.33, .47), rf(0, 1.365, .485), rf(0, 1.46, .27), rf(0, 1.56, .10), rf(0, 1.58, .04)], INDIGO2), B((0, 1.615, 0), .052, BRASS, 9, 7), B((0, 1.67, 0), .026, BRASS, 7, 5)] + [L([(sx * .475, 1.45, sz * .475), (sx * .27, 1.475, sz * .27), (sx * .08, 1.585, sz * .08)], [.022, .024, .018], IRON2, 5) for sx in (1, -1) for sz in (1, -1)]
        cz = lambda x, k=0: sqrt_(max(.272 ** 2 - x * x, 0)) + k
        o += [loft([[g((x, y, cz(x, .024))) for x in (-.19, -.10, 0, .10, .19)] + [g((x, y, cz(x, -.01))) for x in (.19, .10, 0, -.10, -.19)] for y in (y0, y1)], m) for y0, y1, m in ((.945, 1.095, RED2),)] + [loft([[g((x, y, cz(x, .034))) for x in (-.155, -.08, 0, .08, .155)] + [g((x, y, cz(x, .0))) for x in (.155, .08, 0, -.08, -.155)] for y in (.985, 1.055)], INK)]
        o += [L([(-.185, 1.105, cz(.185, .02)), (0, 1.115, cz(0, .055)), (.185, 1.105, cz(.185, .02))], [.018, .026, .018], RED, 6)]
        o += [loft([[g((x, y, cz(x, .014))) for x in (-.14, 0, .14)] + [g((x, y, cz(x, -.01))) for x in (.14, 0, -.14)] for y in (.60, .86)], PAPER)] + [L([(-.10, .80 - .05 * i, cz(.10, .018)), (0, .80 - .05 * i, cz(0, .020)), (.10 - .05 * (i == 3), .80 - .05 * i, cz(.10 - .05 * (i == 3), .018))], .007, RED if i == 0 else INK, 4) for i in range(4)] + [L([(.02, .30, cz(.02, .010)), (.02, .24, cz(.02, .010))], .016, INK, 6), ring((.02, .30, cz(0, .006)), .032, .009, BRASS, "z", 12)]
        o += [B((s * .105, 1.175, cz(.105, -.012)), .026, INK, 8, 6, (1, 1.2, .6)) for s in (1, -1)]       # two rivets. They are only rivets
        o += tuft((.36, .0, .16), MOSS, 5, .24, 9) + tuft((-.38, .0, -.10), MOSS, 5, .20, 10) + [B((-.30, .02, .22), .10, MOSS, 8, 5, (1.2, .45, 1))]
        out("box", o)
        o = [slab((0, -.004, -.05), (.10, .020, .22), PAPER, 0, .006), slab((0, -.004, .035), (.125, .026, .05), RED, 0, .008), slab((0, .0, .095), (.105, .026, .09), PAPER, 0, .008)] + [L([((i - 1.5) * .027, .0, .13), ((i - 1.5) * .031, .006, .185), ((i - 1.5) * .033, -.010, .215 + .012 * (i in (1, 2)))], [.013, .012, .008], PAPER, 5) for i in range(4)] + [L([(.05, .0, .075), (.082, .008, .11), (.086, .006, .14)], [.015, .013, .008], PAPER, 5)]
        out("box_hand", o)

    if "kettle" in want:
        o = []
        for k in range(7): a = 2 * pi * k / 7; o.append(rock((cos(a) * .72, -.16, sin(a) * .72), (.84, .41 + .10 * (k % 3), .74), (GRIT, GRIT2, GRIT)[k % 3], a, 70 + k, 9, HORN))
        o += [lathe((0, 0, 0), [(.62, -.1), (.58, .16), (.44, .25), (.30, .30), (.24, .31), (.22, .24), (.02, .22)], lambda r, c: HORN if r in (3, 4) else (STRAW if r == 5 else GRIT2), 14)] + [B((cos(a) * .50, .235 + .03 * sin(3 * a), sin(a) * .50), .085, (HORN, STRAW, BONE2)[i % 3], 7, 5, (1.2, .5, 1)) for i, a in enumerate([2 * pi * i / 11 for i in range(11)])]
        o += [L([(cos(a) * .40, .20, sin(a) * .40), (cos(a) * .30, .355, sin(a) * .30), (cos(a) * .17, .375, sin(a) * .17)], .020, IRON, 6) for a in (.5, 2.6, 4.7)] + [ring((0, .375, 0), .185, .018, IRON, "y", 16)]
        # The kettle: forty years old, and polished every morning of them.
        o += [lathe((0, .385, 0), [(.12, 0), (.21, .015), (.265, .09), (.275, .17), (.245, .26), (.17, .325), (.135, .335)], IRON2, 18), ring((0, .555, 0), .277, .010, BRASS, "y", 20, 4), lathe((0, .715, 0), [(.14, 0), (.155, .008), (.15, .025), (.07, .05), (.03, .055)], IRON, 16), B((0, .79, 0), .030, BRASS, 8, 6), L([(.23, .52, 0), (.33, .57, 0), (.38, .67, 0), (.44, .73, 0)], [.062, .046, .033, .028], IRON2, 8), L([(.43, .72, 0), (.455, .745, 0)], [.035, .034], BRASS, 8)]
        hp = [(0, .70 + .25 * sin(a), cos(a) * .19) for a in [pi * i / 12 for i in range(13)]]; o += [L(hp, .016, IRON, 6), L(hp[4:9], .028, STRAW, 7)]
        # His stool and his cups, and the wall of days he has kept.
        o += [lathe((-1.5, 0, .7), [(.02, .30), (.25, .30), (.27, .315), (.265, .345), (.24, .355), (.02, .355)], WOOD2, 14)] + [L([(-1.5 + cos(a) * .16, .31, .7 + sin(a) * .16), (-1.5 + cos(a) * .24, 0, .7 + sin(a) * .24)], [.030, .024], WOOD, 6) for a in (.4, 2.5, 4.6)] + [ring((-1.5, .13, .7), .195, .014, WOOD, "y", 12, 4)]
        cup = lambda c, t=0: [lathe(c, [(.036, 0), (.058, .03), (.064, .085), (.053, .085), (.02, .045)], lambda r, c_: BONE, 8), ring((c[0], c[1] + .05, c[2]), .063, .007, (INDIGO, RED2)[int(c[1] * 50) % 2], "y", 8, 3)]
        for dx, dz, n_ in ((-.12, .05, 4), (.10, .10, 3), (.02, -.11, 5)):
            for i in range(n_): o += cup((-1.5 + dx + .008 * (i % 3) * (1 if i % 2 else -1), .355 + .055 * i, .7 + dz))
        o += cup((-1.05, .0, 1.12)) + cup((-1.24, .0, 1.22)) + cup((-.95, .0, 1.30))
        o += [slab((-1.95, .40, -.35), (.56, .80, .05), WOOD, .75, .012)] + [slab((-1.95 + .03 * sin(.75) * 1.0, .42, -.35 + .03 * cos(.75)), (.48, .66, .02), PAPER, .75, .006)]
        for i in range(24):
            u = -.19 + .055 * (i % 8) + .008 * (i % 8 // 4); y = .66 - .20 * (i // 8); c = V((-1.95 + u * cos(.75) + .046 * sin(.75), y, -.35 - u * sin(.75) + .046 * cos(.75)))
            o.append(L([c + V((0, -.055, 0)), c + V((0, .055, 0))], .007, INK, 4) if i % 8 not in (4,) else L([c + V((-.17 * cos(.75), -.045, .17 * sin(.75))), c + V((-.0, .045, 0))], .007, RED, 4))
        o += tuft((-1.75, .0, 1.05), MOSS, 5, .2, 11) + tuft((1.15, .0, .35), MOSS, 5, .24, 12)
        out("kettle", o); puff("puff", 1.0)

    if "desk" in want:
        o = [slab((0, .775, 0), (1.56, .07, .86), WOOD, 0, .02), slab((0, .795, 0), (1.30, .056, .62), INDIGO, 0, .012), slab((0, .665, -.02), (1.36, .16, .70), WOOD, 0, .015)]
        for sx in (1, -1):
            for sz in (1, -1): o.append(L([(sx * .66, .72, sz * .32), (sx * .67, .56, sz * .33), (sx * .64, .30, sz * .31), (sx * .65, .06, sz * .32), (sx * .69, -.06, sz * .35)], [.052, .062, .034, .030, .044], TIMBER, 8))
        for i, x in enumerate((-.44, 0, .44)): z = .335 + (.09 if i == 2 else 0); o += [slab((x, .665, z), (.38, .115, .03), WOOD2, 0, .010), B((x, .665, z + .026), .022, BRASS, 7, 5)] + ([slab((x, .69, .37), (.35, .03, .10), BONE, .05, .006)] if i == 2 else [])
        o += [slab((.1, .830, .05), (.46, .012, .36), PAPER, .15, .004), slab((.13, .826, .06), (.44, .010, .36), BONE2, .02, .004)]
        for i in range(6): y = -.13 + .045 * i; o.append(L([(.1 + (-.19) * cos(.15) + y * sin(.15), .838, .05 + .19 * sin(.15) + y * cos(.15)), (.1 + (.17 - .14 * (i == 5)) * cos(.15) + y * sin(.15), .838, .05 - (.17 - .14 * (i == 5)) * sin(.15) + y * cos(.15))], .006, INK, 3))
        o += [slab((-.5 + .008 * sin(i * 2.7), .835 + .021 * i, -.1 + .006 * cos(i * 1.9)), (.33, .020, .28), BONE if i % 2 else BONE2, -.2 + .10 * sin(i * 1.7), .005) for i in range(8)] + [L([(-.5 - .165 * cos(.2), .84, -.1 - .165 * sin(.2)), (-.5 - .17 * cos(.2), 1.0, -.1 - .17 * sin(.2)), (-.5, 1.005, -.1), (-.5 + .17 * cos(.2), 1.0, -.1 + .17 * sin(.2)), (-.5 + .165 * cos(.2), .84, -.1 + .165 * sin(.2))], .014, RED, 4, .5)]
        o += [B((-.5, 1.01, -.1), .024, RED, 6, 5), leaf((-.5, 1.01, -.1), (.7, .3, .5), (0, 1, 0), .09, .05, RED), leaf((-.5, 1.01, -.1), (-.7, .3, .5), (0, 1, 0), .09, .05, RED)]
        o += [lathe((.55, .815, -.22), [(.075, 0), (.088, .01), (.085, .065), (.045, .09), (.045, .105), (.058, .110), (.056, .125), (.034, .125), (.03, .09), (.01, .085)], CROW2, 10), B((.42, .822, -.10), .035, INK, 8, 4, (1.3, .18, 1)), B((.34, .820, -.02), .014, INK, 6, 4, (1.3, .3, 1))]
        o += [lathe((-.62, .815, .26), [(.085, 0), (.095, .012), (.09, .025), (.03, .035), (.025, .07), (.055, .09), (.05, .10)], BRASS, 12), lathe((-.62, .91, .26), [(.042, 0), (.040, .15), (.034, .175), (.028, .165), (.01, .16)], BONE, 9), L([(-.62, 1.07, .26), (-.62, 1.105, .26)], .007, INK, 4)] + [L([(-.62 + .041 * cos(a), 1.06, .26 + .041 * sin(a)), (-.62 + .047 * cos(a), 1.06 - d, .26 + .047 * sin(a))], [.012, .017], BONE, 5) for a, d in ((.3, .07), (2.0, .11), (3.9, .05))]
        o += [slab((.36, .835, -.27), (.22, .04, .15), RED2, .3, .008), slab((.35, .868, -.27), (.20, .03, .14), INDIGO, .15, .008), lathe((.46, .885, -.28), [(.02, 0), (.045, .005), (.055, .03), (.050, .06), (.04, .062), (.035, .03), (.01, .02)], BONE, 10)]     # her books, and tea gone cold
        for i, (x, z, a) in enumerate(((.95, .5, .4), (.70, .72, 1.3), (-.85, .62, 2.0))): o.append(B((x, .05, z), .075, BONE, 7, 5, (1, .85, 1)))       # drafts
        o += tuft((.78, -.02, -.4), MOSS, 5, .26, 13) + tuft((-.8, -.02, -.3), MOSS, 5, .26, 14)
        out("desk", o)
        q0 = V((0, -.25, 0)); o = [L([(0, -.255, 0), (0, -.20, 0), (0, .05, .0), (0, .24, -.01)], [.005, .009, .009, .006], BONE, 5), H([(0, -.10, 0), (0, -.02, .004), (0, .12, .0), (0, .23, -.012), (0, .285, -.03)], [.008, .055, .065, .045, .008], [.010, .012, .012, .010, .006], BONE, 8, (0, 0, 1)), L([(0, -.258, 0), (0, -.225, 0)], [.005, .011], INK, 5)] + [L([(.010, -.02 + .07 * i, .0), (.010, .02 + .07 * i, .045)], .006, BONE2, 3) for i in range(4)]
        out("desk_quill", o)
        o = [H([(0, -.06, 0), (0, -.03, 0), (.004, .01, 0), (.0, .05, 0), (-.004, .085, 0)], [.014, .034, .032, .016, .005], [.014, .034, .032, .016, .005], GOLD, 8)]
        out("desk_flame", o)

    if "sauna" in want:
        o = [loft([[g((cos(2 * pi * j / 28) * (2.86 if k else 2.86), y, sin(2 * pi * j / 28) * 2.26)) for j in range(28)] for k, y in ((0, -.02), (1, .085))], WATER)]
        for rr, w in ((.55, .020), (.85, .016)): o.append(L([(.2 + cos(2 * pi * i / 22) * rr, .083, -.2 + sin(2 * pi * i / 22) * rr) for i in range(23)], [w] * 23, BONE, 4, .4))
        for k in range(20): a = 2 * pi * k / 20; o.append(rock((cos(a) * 3.1, -.20, sin(a) * 2.5), (1.02 + .2 * (k % 3), .40 + .12 * (k % 2) + .06 * (k % 3), .70), (GRIT, GRIT2, HORN, GRIT)[k % 4] if k % 4 != 2 else STRAW2, -a + pi / 2, 80 + k, 9, GRIT3 if k % 4 != 2 else HORN))
        o += [B((cos(a) * 2.72, .10, sin(a) * 2.14), .10, (BONE2, HORN)[i % 2], 7, 5, (1.4, .5, 1.1)) for i, a in enumerate([2 * pi * (i + .4) / 13 for i in range(13)])]
        o += [x for p, q_ in (((-1.3, .10, .9), 1), ((-1.05, .10, 1.12), 2), ((1.35, .10, .75), 3), ((.9, .10, -1.35), 4), ((-1.7, .10, -.5), 5)) for x in (B(p, .085, GOLD, 9, 7, (1, .88, 1)), B((p[0], p[1] + .073, p[2]), .014, MOSS, 5, 4))]        # yuzu in the water, as is proper
        # A bamboo spout that fills it.
        o += [L([(-.5, .05, -2.62), (-.5, .95, -2.62)], .055, STRAW, 8), L([(-.5, .78, -2.85), (-.5, .70, -2.5), (-.5, .60, -2.05)], .055, STRAW2, 8), L([(-.5, .60, -2.04), (-.5, .42, -1.95), (-.5, .08, -1.93)], [.035, .028, .036], WATER, 6)] + [ring((-.5, y, -2.62), .058, .010, STRAW2, "y", 9, 4) for y in (.35, .65, .93)]
        # On the rim: his robe, his sword across it, his sandals, a bucket and ladle.
        c = V((2.62, .28, 2.18)); o += [rock((2.62, -.10, 2.18), (1.15, .36, .85), GRIT, .4, 99, 10, GRIT3)] + [slab(c + V((0, .03 + .045 * i, 0)), (.66 - .04 * i, .05, .44 - .02 * i), (INDIGO, INDIGO2, INDIGO)[i], .4 + .05 * i, .018) for i in range(3)] + [slab(c + V((0, .155, 0)), (.10, .02, .45), RED, .4, .006)]
        d = V((sin(1.1), 0, cos(1.1))); s0 = c + V((0, .19, 0)); o += [L([s0 - d * .62 + V((0, .0, 0)), s0 - d * .2 + V((0, .018, 0)), s0 + d * .28], [.030, .034, .034], INK, 7, .75), L([s0 + d * .28, s0 + d * .305], .068, BRASS, 10), L([s0 + d * .30, s0 + d * .62], [.028, .030], RED, 7)] + [L([s0 + d * (.35 + .06 * i) + V((0, .024, 0)), s0 + d * (.37 + .06 * i) + V((0, .024, 0))], .012, INK, 4) for i in range(5)] + [L([s0 + d * .60, s0 + d * .635], .034, BRASS, 7)]
        for x, z, t in ((-2.2, 2.92, .1), (-1.95, 3.02, .25)): o += [slab((x, .075, z), (.13, .028, .30), WOOD2, t, .010)] + [slab((x + dz * sin(t), .032, z + dz * cos(t)), (.12, .06, .032), WOOD, t, .006) for dz in (-.075, .07)] + [L([(x + s * .055 * cos(t), .088, z - s * .055 * sin(t) - .02), (x + sin(t) * .06, .115, z + .06 * cos(t))], .011, RED, 4) for s in (1, -1)]
        o += [lathe((1.75, .22, 2.62), [(.11, 0), (.125, .01), (.15, .20), (.135, .20), (.115, .05), (.01, .04)], WOOD2, 12), ring((1.75, .27, 2.62), .130, .010, BRASS2, "y", 12, 4), ring((1.75, .37, 2.62), .147, .010, BRASS2, "y", 12, 4), L([(1.80, .36, 2.62), (1.95, .50, 2.70), (2.10, .60, 2.76)], .012, WOOD, 5), rock((1.75, -.12, 2.62), (.75, .34, .55), GRIT2, .2, 98, 9, GRIT3)]
        out("sauna", o)
        o = [L([(-.62, -.05, 0), (-.62, 1.52, 0)], [.050, .042], TIMBER, 7), L([(.62, -.05, 0), (.62, 1.52, 0)], [.050, .042], TIMBER, 7), slab((0, 1.23, 0), (1.52, .46, .055), BONE, 0, .014)] + [slab((0, 1.23 + s * .235, 0), (1.62, .055, .075), WOOD, 0, .012) for s in (1, -1)] + [slab((s * .775, 1.23, 0), (.055, .50, .070), WOOD, 0, .012) for s in (1, -1)]
        rf = [(-.17, .0), (-.10, .055), (0, .12), (.10, .055), (.17, 0)]; o.append(loft([[g((x, 1.53 + y + .05 * (abs(x) / .95) ** 2, z)) for z, y in rf] + [g((x, 1.505 + y + .05 * (abs(x) / .95) ** 2, z)) for z, y in reversed(rf)] for x in (-.95, -.6, -.2, .2, .6, .95)], INDIGO2)); o += [B((s * .62, 1.40, .055), .020, IRON, 6, 4) for s in (1, -1)] + tuft((-.62, -.02, .05), MOSS, 4, .24, 15) + tuft((.62, -.02, .05), MOSS, 4, .2, 16)
        out("sign", o)
        o = [slab((0, -.022, 0), (.34, .044, .28), BONE, 0, .018), slab((.0, .018, .0), (.31, .042, .25), BONE2, .06, .018), L([(-.171, -.02, .06), (.171, -.02, .06)], .008, RED, 4), slab((0, .018, .085), (.316, .046, .025), RED, .06, .008)]
        out("sauna_towel", o); puff("puff", 1.0)

    if "stones" in want:
        o = []
        for k in range(8):
            w, d = .98 - .08 * k, .84 - .07 * k; c = (.05 * sin(k * 2.1), .26 * k - .05, .05 * cos(k * 1.7)); rows = []; q = random.Random(k); jt = [1 + .13 * (q.random() - .5) for _ in range(11)]
            for t, e in ((0, .66), (.12, .88), (.42, 1.0), (.68, .98), (.90, .84), (1, .62)): rows.append([g((c[0] + cos(.7 * k + 2 * pi * j / 11) * w / 2 * 1.08 * e * jt[j], c[1] + .262 * t, c[2] + sin(.7 * k + 2 * pi * j / 11) * d / 2 * 1.08 * e * jt[(j + 4) % 11])) for j in range(11)])
            o.append(loft(rows, (GRIT, HORN2, GRIT3, GRIT2, STRAW2, GRIT, GRIT3, GRIT2)[k]))
        o += [B((-.30, .20, .24), .12, MOSS, 8, 5, (1.2, .4, 1)), B((.26, .47, -.2), .10, MOSS, 8, 5, (1.2, .4, 1))]
        ry = .60; o.append(L([(cos(2 * pi * i / 18) * .425, ry + .014 * (i % 2), sin(2 * pi * i / 18) * .375) for i in range(19)], .026, STRAW, 6)); o += [loft([[g((x + (.03 if j % 2 else -.03) + e, ry - .04 - .055 * j, .415 - .02 * abs(x) * 6 + z)) for e, z in ((-.024, .006), (.024, .006), (.024, -.006), (-.024, -.006))] for j in range(4)], PAPER) for x in (-.18, .12)]
        for k in range(7): a = 1.1 * k + .4; r_ = 1.6 + .3 * (k % 2); o.append(rock((cos(a) * r_, -.10, sin(a) * r_), (.52 + .06 * (k % 3), .26, .42), (GRIT2, GRIT, HORN2)[k % 3], a, 30 + k, 9))
        o += [L([(-1.75, -.05, -.25), (-1.72, .70, -.25)], .028, TIMBER, 6), slab((-1.72, .55, -.22), (.40, .28, .025), WOOD2, .2, .008)] + [L([(-1.86 + .05 * i, .60, -.18), (-1.86 + .05 * i, .50, -.18)] if i != 4 else [(-1.87, .50, -.165), (-1.66, .60, -.20)], .008, INK, 4) for i in (0, 1, 2, 3, 4)] + tuft((-1.7, -.02, -.2), MOSS, 5, .2, 17) + tuft((.55, -.02, .3), MOSS, 5, .22, 18)
        out("stones", o)
        rows = []
        for t, e in ((-.10, .60), (-.07, .88), (0, 1.0), (.05, .93), (.085, .72), (.10, .45)): rows.append([g((cos(2 * pi * j / 11) * .185 * e * (1 + .08 * sin(j * 2.3)), t, sin(2 * pi * j / 11) * .160 * e * (1 + .08 * cos(j * 1.7)))) for j in range(11)])
        o = [loft(rows, GRIT3), L([(cos(2 * pi * i / 14) * .189, .0, sin(2 * pi * i / 14) * .166) for i in range(15)], .013, RED, 5), B((.02, .0, .172), .024, RED, 7, 5), leaf((.02, .0, .175), (.8, .4, .3), (0, 0, 1), .08, .045, RED), leaf((.02, .0, .175), (-.8, .4, .3), (0, 0, 1), .08, .045, RED)]
        out("stones_ninth", o)

    if "tea" in want:
        def cloth(w, d, y0, y1, m, fold=.03, n=8):
            """A table cloth: its top flat, its skirts in folds."""
            pts = []
            for a, b in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1))):
                for i in range(n): t = i / n; pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            return loft([[g((x * w * k + x * fold * f * (i % 2) * (abs(x) == 1), y + (.02 * (i % 2) if y == y0 else 0), z * d * k + z * fold * f * (i % 2) * (abs(z) == 1))) for i, (x, z) in enumerate(pts)] for y, k, f in ((y0, 1.03, 1.6), ((y0 + y1) / 2, 1.0, 1.0), (y1 - .03, .985, .2), (y1, .96, 0))], m)
        o = [cloth(.45, .66, -.02, .745, BONE), cloth(.49, .70, .60, .768, RED, .015)]
        o += [L([(0, .76, 0), (0, 1.42, 0)], .016, BRASS, 7), ring((0, 1.465, 0), .045, .011, BRASS, "z", 12), lathe((0, .765, 0), [(.12, 0), (.11, .015), (.03, .03)], BRASS2, 12)]
        for k in range(3): r_ = .27 - .055 * k; o += [lathe((0, .85 + .2 * k, 0), [(.03, -.006), (r_ * .9, -.004), (r_, .012), (r_ * .97, .022), (.03, .012)], BONE, 18), ring((0, .867 + .2 * k, 0), r_, .008, BRASS, "y", 18, 4)]
        for i in range(5): a = 2 * pi * i / 5 + .3; c = (cos(a) * .165, .863, sin(a) * .165); o += [lathe(c, [(.045, 0), (.056, .012), (.054, .035), (.050, .042), (.056, .050), (.050, .072), (.02, .082)], lambda r, c_: BREAD if r > 1 else SKIN2, 9)]
        for i in range(4): a = 2 * pi * i / 4; c = V((cos(a) * .115, 1.065, sin(a) * .115)); o += [lathe(c, [(.030, 0), (.042, .035), (.01, .038)], PINK, 9), B(c + V((0, .048, 0)), .034, BONE, 7, 5, (1, .8, 1)), B(c + V((0, .078, 0)), .014, RED, 6, 4)]
        for i in range(3): a = 2 * pi * i / 3; c = (cos(a) * .08, 1.27, sin(a) * .08); o += [slab((c[0], 1.288, c[2]), (.065, .045, .065), TEA, a, .008), B((c[0], 1.318, c[2]), .014, BONE, 6, 4)]
        # The pot between them, two cups, the jam on Agnes's side and the cream on Nell's, and what each has to say about it.
        o += [lathe((0, .768, .45), [(.05, 0), (.075, .008), (.115, .055), (.112, .11), (.07, .15), (.05, .155)], INDIGO, 16), ring((0, .835, .45), .118, .007, BRASS, "y", 16, 4), lathe((0, .92, .45), [(.055, 0), (.05, .015), (.02, .025)], INDIGO2, 12), B((0, .955, .45), .016, BRASS, 6, 5), L([(-.09, .83, .47), (-.155, .85, .49), (-.175, .91, .50)], [.028, .020, .014], INDIGO, 7), L([(.10, .88, .44), (.165, .89, .43), (.17, .82, .43), (.11, .80, .44)], .012, INDIGO2, 5)]
        for s, m in ((-1, TEA), (1, TEA)): c = (s * .30, .770, -.10 * s + .12); o += [lathe(c, [(.085, 0), (.09, .008), (.04, .010)], BONE, 12), lathe((c[0], .778, c[2]), [(.028, 0), (.05, .02), (.058, .055), (.049, .055), (.04, .035), (.01, .033)], lambda r, c_: m if r >= 5 else BONE, 11), L([(c[0] + s * .05, .82, c[2]), (c[0] + s * .085, .815, c[2]), (c[0] + s * .06, .79, c[2])], .007, BONE, 4)]
        o += [lathe((-.28, .768, -.33), [(.05, 0), (.062, .01), (.062, .08), (.05, .09), (.054, .10), (.052, .115), (.01, .118)], lambda r, c_: RED if r < 4 else BONE, 11), slab((-.28, .812, -.268), (.06, .04, .006), BONE, 0, .003)] + [lathe((.28, .768, -.33), [(.045, 0), (.06, .01), (.065, .07), (.05, .085), (.04, .06), (.01, .062)], BONE, 11), B((.28, .845, -.33), .045, BONE, 8, 6, (1, .7, 1))]
        st = V((.28, .905, -.315)); o += [L([st, st + V((cos(a) * .055, sin(a) * .055, .02 * cos(a)))], [.016, .005], GRIT3, 5, .5) for a in [2 * pi * i / 4 + .5 for i in range(4)]] + [B(st, .014, IRON, 6, 4)]
        o += [L([(-.36, .775, -.45), (-.22, .782, -.50)], [.010, .008], GRIT3, 5, .5), L([(-.22, .782, -.50), (-.14, .785, -.53)], .012, BRASS, 5), L([(.20, .775, -.56), (.36, .782, -.46)], [.010, .006], GRIT3, 5, .5), L([(.20, .775, -.56), (.13, .778, -.60)], .013, INDIGO2, 5)]
        out("tea", o)

    if "hop" in want:
        o = [slab((0, .01, 0), (1.05, .10, 1.05), LIME, 0, .03)] + [L([(-.46, .062, s * .44), (.46, .062, s * .44)], .009, LIME2, 3) for s in (1, -1)] + [L([(s * .44, .062, -.46), (s * .44, .062, .46)], .009, LIME2, 3) for s in (1, -1)] + [L([(.30, .061, -.52), (.22, .061, -.36), (.34, .061, -.24), (.30, .061, -.14)], [.008, .009, .008, .005], LIME2, 3)] + [B((-.44, .06, .45), .07, MOSS, 7, 4, (1.3, .3, 1))] + tuft((.52, .0, .46), MOSS, 4, .15, 19)
        out("hop_slab", o)
        o = []; q = random.Random(5)
        for row in range(4):
            x = -1.72 + .12 * (row % 2) + .02 * row
            while x < 1.62 - .03 * row: w = min(.34 + .24 * q.random(), 1.74 - x); o.append(rock((x + w / 2, -.12 + .215 * row, -.6), (w * 1.05, .235, .50 - .03 * row + .05 * q.random()), (LIME2, LIME, BONE2, LIME2)[int(q.random() * 4)], 0, int(q.random() * 999), 8)); x += w
        for i in range(9): x = -1.55 + .385 * i; o.append(rock((x, .735, -.6), (.33, .15, .42), (LIME, LIME2)[i % 2], .15 * sin(i), 200 + i, 8)) if abs(x) > .30 else None       # copes, gone where he sits
        o += [B((-1.1, .86, -.52), .11, MOSS, 8, 5, (1.4, .35, 1)), B((1.3, .50, -.36), .12, MOSS, 8, 5, (1.2, .8, .4)), lathe((.62, .87, -.55), [(.05, 0), (.06, .01), (.055, .10), (.048, .10), (.04, .02)], BONE, 10)] + [B((.62 + .02 * cos(a), .97, -.55 + .02 * sin(a)), .020, (RED, INDIGO, GOLD)[i], 7, 5) for i, a in enumerate((0, 2.1, 4.2))]      # his marbles; he kept them
        o += tuft((-1.6, -.02, -.3), MOSS, 5, .26, 20) + tuft((1.2, -.02, -.28), MOSS, 5, .26, 21)
        out("hop", o)

    if "snorkel" in want:
        c = V((0, 0, 0)); o = [slab(c + V((0, .375, 0)), (.56, .055, .56), WOOD2, .2, .015)] + [L([c + V((sx * .19, .36, sz * .19)), c + V((sx * .24, -.05, sz * .24))], [.034, .028], WOOD, 6) for sx in (1, -1) for sz in (1, -1)] + [L([c + V((-.21, .15, s * .21)), c + V((.21, .15, s * .21))], .016, WOOD, 5) for s in (1, -1)]
        o += [slab(c + V((0, .425 + .04 * i, 0)), (.44 - .02 * i, .044, .36 - .015 * i), (RED2, RED, BONE)[i], .2 + .06 * i, .015) for i in range(3)] + [L([c + V((-.20, .53, .08)), c + V((.20, .53, .0))], .008, INDIGO, 4)]
        for s in (1, -1): p = c + V((s * .072, .575, .06)); o += [ring(p, .055, .018, IRON, "z", 12, 5), B(p + V((0, 0, -.004)), .048, WATER, 9, 6, (1, 1, .3))]
        o += [L([c + V((-.03, .58, .06)), c + V((.03, .58, .06))], .012, IRON, 5), L([c + V((.125, .575, .05)), c + V((.17, .55, -.06)), c + V((.05, .54, -.13)), c + V((-.12, .54, -.10)), c + V((-.125, .575, .05))], .012, RED, 5)]
        # The spare snorkel, hung on the stool; three cups for three years running; and the far reed's flag.
        o += [L([c + V((.33, .52, .10)), c + V((.34, .15, .12)), c + V((.35, .06, .17)), c + V((.35, .08, .23))], .024, STRAW, 7), ring(c + V((.335, .34, .11)), .027, .008, STRAW2, "y", 8, 4)]
        for i, (x, z, h) in enumerate(((-.52, .22, .20), (-.36, .46, .26), (-.62, .50, .16))): o += [lathe((x, 0, z), [(.06, 0), (.065, .02), (.03, .035), (.018, h * .45), (.05, h * .60), (.075, h), (.062, h), (.04, h * .7), (.01, h * .65)], BRASS, 11)] + [L([(x + s * .055, h * .92, z), (x + s * .105, h * .85, z), (x + s * .055, h * .62, z)], .008, BRASS, 4) for s in (1, -1)]
        out("snorkel_stool", o); o = []
        for x, z, n_ in ((0, 0, 1),):       # bulrushes
            for i in range(5): a = 2.4 * i + n_; p = V((x + .10 * cos(a), -.05, z + .10 * sin(a))); t = p + V((.08 * cos(a), .95 + .16 * (i % 3), .08 * sin(a))); o += [L([p, p.lerp(t, .5), t], [.012, .010, .008], MOSS, 5), L([t - V((0, .20, 0)), t - V((0, .03, 0))], .028, TEA, 7), leaf(p, (cos(a + 1) * .3, 1, sin(a + 1) * .3), (sin(a), .1, cos(a)), .75, .045, MOSS, .15, 4)]
        out("snorkel_rush", o)
        o = [L([(0, -.35, 0), (0, -.02, 0), (.01, .22, 0), (.03, .31, 0)], [.034, .032, .030, .030], STRAW, 8), L([(.03, .30, 0), (.045, .355, 0)], [.036, .040], BRASS, 8)] + [ring((0, y, 0), .034, .008, STRAW2, "y", 9, 4) for y in (-.18, .02, .20)] + [ring((0, -.235, 0), .10, .012, BONE, "y", 14, 4)]
        out("snorkel_reed", o)

    if "post" in want:
        MN = [(-.15, .50, .40), (.0, .49, .385), (.45, .455, .35), (.90, .44, .32), (1.25, .385, .28), (1.50, .27, .215), (1.62, .12, .11)]; q = random.Random(8); jt = [1 + .15 * (q.random() - .5) for _ in range(11)]
        o = [loft([[g((.06 * (y / 1.6) ** 2 + cos(.3 + 2 * pi * j / 11) * w * .92 * jt[j], y + .03 * sin(j * 2) * (0 < y < 1.4), sin(.3 + 2 * pi * j / 11) * d * .92 * jt[(j + int(y * 2)) % 11])) for j in range(11)] for y, w, d in MN], lambda r, c: GRIT3 if r >= 5 else GRIT)]
        o += [B((-.30, .16, .22), .16, MOSS, 9, 6, (1.2, .9, .6)), B((.12, 1.50, .02), .17, MOSS, 9, 5, (1.2, .45, 1)), B((.36, .60, -.12), .12, MOSS, 8, 5, (.5, 1.2, 1))]
        o.append(L([(.03 + cos(2 * pi * i / 18) * .400, 1.02 + .014 * (i % 2), sin(2 * pi * i / 18) * .298) for i in range(19)], .030, STRAW, 6)); o += [loft([[g((x + (.032 if j % 2 else -.032) + e, .98 - .06 * j, .332 - abs(x) * .28 + z)) for e, z in ((-.026, .007), (.026, .007), (.026, -.007), (-.026, -.007))] for j in range(4)], PAPER) for x in (-.18, .20)]
        # Nine years of what he has nailed up in passing: SLOW, and an arrow going round.
        c = V((.03, .60, .385)); o += [slab(c, (.42, .30, .03), WOOD2, 0, .010)]; ar = [c + V((cos(a) * .095, sin(a) * .085, .022)) for a in [R(120 - 30 * i) for i in range(10)]]; o += [L(ar, .014, RED, 5), L([ar[-1] + V((-.035, .045, 0)), ar[-1] + V((.0, -.005, 0)), ar[-1] + V((-.055, -.02, 0))], .013, RED, 5)] + [B(c + V((s * .18, t * .12, .02)), .014, IRON, 6, 4) for s in (1, -1) for t in (1, -1)]
        o += [slab((.42, .02, .42), (.20, .035, .16), BONE, .5, .008), slab((.45, .055, .40), (.18, .025, .15), BONE2, .2, .006), slab((.42, .085, .42), (.13, .05, .13), BREAD, .4, .012)] + tuft((-.45, -.02, .25), MOSS, 6, .28, 22) + tuft((.5, -.02, -.2), MOSS, 6, .28, 23)       # his dinner. He gets a bite a lap
        out("post", o)
        o = [slab((0, .0, .0), (1.26, .06, .46), PEAT, 0, .025), slab((0, .028, .27), (1.28, .07, .10), HORN2, 0, .03), slab((0, .026, -.27), (1.28, .065, .10), HORN2, 0, .03)] + [H([(x, .032, z - .08), (x, .036, z), (x, .032, z + .09)], [.035, .045, .035], [.008, .010, .008], INK, 7) if False else B((x, .030, z), .065, INK, 8, 4, (1.6, .14, .75)) for x, z in ((-.38, .07), (0, -.07), (.38, .07))]
        out("post_rut", o)
        o = [H([(0, -.155, 0), (0, -.13, 0), (0, .0, 0), (0, .11, 0), (0, .145, 0)], [.15, .185, .185, .17, .15], [.05, .085, .085, .070, .055], RED, 12), H([(0, .155, -.06), (0, .160, .04), (0, .11, .092), (0, .0, .102), (0, -.03, .098)], [.16, .165, .17, .165, .13], [.012, .016, .014, .012, .010], RED2, 10), slab((0, -.02, .108), (.07, .055, .018), BRASS, 0, .006), L([(0, .01, .112), (0, -.06, .108)], .012, INK, 5)]
        o += [slab((x, .165 + dy, -.01 + dz), (.15, .11, .014), m, t, .004) for x, dy, dz, m, t in ((-.05, .02, .012, BONE, .1), (.05, .03, -.014, BONE2, -.1), (.0, .045, -.035, BONE, .05))] + [B((-.03, .205, .022), .016, RED, 6, 4, (1, 1, .5)), L([(-.165, .10, 0), (-.13, .30, -.02), (-.05, .47, -.06), (.03, .50, -.08)], .016, TEA, 5), L([(.165, .10, 0), (.16, .30, -.03), (.10, .46, -.07), (.03, .50, -.08)], .016, TEA, 5)]
        o += [ring((s * .165, .10, .0), .022, .007, BRASS, "z", 8, 4) for s in (1, -1)]
        out("post_bag", o)


_oni_way()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
