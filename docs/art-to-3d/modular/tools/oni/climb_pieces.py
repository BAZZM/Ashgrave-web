"""What the six climbs are built of (batch 23): the `climb_*` pack (tools/climb_parts.py). Points are the game's own (x, y up, z).
Everything is in greys, which the game multiplies by each place's own stone, wood and leaf colours. A piece that stands in for a box
is a box of SIZES (land/climb_parts.gd), its longest side along y, its next along z: that script turns and stretches it to the box it replaces."""


def _oni_climb():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "stone,wood,rope,giant,bent,roof,odd,tor,brim,cart").split(",")
    HUES = {"g_a": "FFFFFF", "g_p": "F2F2F2", "g_b": "E2E2E2", "g_c": "C4C4C4", "g_d": "A2A2A2", "g_e": "7E7E7E", "g_k": "34343A",
            "c_wood": "8A6440", "c_oak": "A67C50", "c_dark": "4A3226", "c_tile": "3A4775", "c_rib": "4E5A88", "c_ind": "2C3557", "c_red": "C8392B", "c_paper": "EFE7D2",
            "c_brass": "D9A441", "c_ice": "BFE8EE", "c_box": "C89A63", "c_lid": "E0B982", "c_ink": "14161F", "c_cloth": "2F7A5B", "c_iron": "646B80", "c_steel": "959DB1"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    GA, GP, GB, GC, GD, GE, GK = list(HUES)[:7]
    BONE = INK = GA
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
        sg_plain("climb_" + name, seen(o))

    import random
    rnd = random.Random(23)

    def plain(name, o):
        """As it is, with nothing hidden taken away: for closed shapes that touch nothing of their own."""
        q = sg_join(nm(), o)
        q.data.transform(q.matrix_world); q.matrix_world = M4()
        sg_plain("climb_" + name, [q])

    def unit(o, size, mid=(0, 0, 0)):
        """A piece made at the size it is mostly used at, which land/climb_parts.gd's SIZES has too (so that its ink line is even)."""
        return o

    def poly(verts, faces, m):
        me = bpy.data.meshes.new(nm()); me.from_pydata([g(v) for v in verts], [], faces); me.update()
        bm = _sbm.new(); bm.from_mesh(me); _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
        q = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(q)
        me.materials.append(MAT[m])
        return q

    def hewn(size, cuts, m, bevel, chip=.0):
        """A box with its edges struck off, and `cuts` corners knocked away: flat faces, as stone breaks."""
        bm = _sbm.new(); _sbm.ops.create_cube(bm, size=1.0)
        S = V((size[0], size[2], size[1]))
        for v in bm.verts:
            v.co = V((v.co.x * S.x, v.co.y * S.y, v.co.z * S.z))
        def cut(at, n):
            r = _sbm.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=n, clear_outer=True, dist=1e-5)
            e = [x for x in r["geom_cut"] if isinstance(x, _sbm.types.BMEdge)]
            if e: _sbm.ops.contextual_create(bm, geom=e)
        for a in range(3):
            for s1 in (-1, 1):
                for s2 in (-1, 1):
                    n = V((0, 0, 0)); p = V((0, 0, 0)); b, c = (a + 1) % 3, (a + 2) % 3
                    n[b], n[c] = s1 * rnd.uniform(.7, 1.3), s2 * rnd.uniform(.7, 1.3)
                    n[a] = rnd.uniform(-.07, .07)
                    d = bevel * rnd.uniform(.6, 1.5)
                    p[b], p[c] = s1 * (S[b] / 2 - d), s2 * S[c] / 2
                    cut(p, n.normalized())
        for _ in range(cuts):
            s_ = [rnd.choice((-1, 1)) for _ in range(3)]
            n = V((s_[0] * rnd.uniform(.4, 1), s_[1] * rnd.uniform(.4, 1), s_[2] * rnd.uniform(.4, 1))).normalized()
            k = V((s_[0] * S.x / 2, s_[1] * S.y / 2, s_[2] * S.z / 2))
            cut(k - n * chip * rnd.uniform(.6, 1.2), n)
        me = bpy.data.meshes.new(nm()); _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
        q = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(q)
        me.materials.append(MAT[m])
        return q

    def skin(rows, mat, ends=0):
        """One closed skin over rings of points (the game's x, y, z), its faces coloured by mat(row, column). One skin, because the
        ink line behind one thin sheet shows through the sheet that lies on it."""
        n = len(rows[0]); v = [p for r_ in rows for p in r_]
        fc = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(rows) - 1) for j in range(n)]
        ms = [mat(i + ends, j) for i in range(len(rows) - 1) for j in range(n)] + [mat(0, 0), mat(len(rows) - 1 + ends, 0)]
        q = poly(v, fc + [tuple(range(n)), tuple(range(len(v) - n, len(v)))], GA)
        names = sorted(set(ms)); q.data.materials.clear()
        for m in names: q.data.materials.append(MAT[m])
        q.data.polygons.foreach_set("material_index", [names.index(m) for m in ms]); q.data.update()
        return q

    if "stone" in want:
        for i, (n, m) in enumerate((("a", GA), ("b", GB), ("d", GC))):
            plain("stone_" + n, unit([hewn((.5, 3.1, 1.5), (2, 1, 2)[i], m, .09, .26)], (.5, 3.1, 1.5)))
        # Paving, 5 m square: slabs of no one shape, a finger's gap between. Thin axis x is up.
        for n in "a":
            P = [((i + rnd.uniform(.2, .8)) * 5 / 4 - 2.5, (j + rnd.uniform(.2, .8)) * 5 / 4 - 2.5) for i in range(4) for j in range(4)]
            o = []
            for i, (px, pz) in enumerate(P):
                q = [(-2.5, -2.5), (2.5, -2.5), (2.5, 2.5), (-2.5, 2.5)]
                for j, (ox, oz) in enumerate(P):
                    if i == j: continue
                    nx, nz = ox - px, oz - pz; mx, mz = (ox + px) / 2, (oz + pz) / 2
                    f = lambda a: (a[0] - mx) * nx + (a[1] - mz) * nz
                    r = []
                    for a, b in zip(q, q[1:] + q[:1]):
                        fa, fb = f(a), f(b)
                        if fa <= 0: r.append(a)
                        if (fa < 0) != (fb < 0) and fa != fb:
                            t = fa / (fa - fb); r.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
                    q = r
                q = [a for k, a in enumerate(q) if (a[0] - q[k - 1][0]) ** 2 + (a[1] - q[k - 1][1]) ** 2 > .012]
                k = len(q); cx, cz = sum(a[0] for a in q) / k, sum(a[1] for a in q) / k
                sink = rnd.choice((0, 0, .015, .03))
                ins = lambda a, d: ((a[0] - cx) * (1 - d) + cx, (a[1] - cz) * (1 - d) + cz)
                rows = [(-.225, .03), (.16 - sink, .03), (.225 - sink, .09)]
                v = [(y, *ins(a, d)) for y, d in rows for a in q]
                fc = [tuple(range(2 * k, 3 * k))] + [(r_ * k + a, r_ * k + (a + 1) % k, (r_ + 1) * k + (a + 1) % k, (r_ + 1) * k + a) for r_ in (0, 1) for a in range(k)] + [tuple(range(k))]
                o.append(poly(v, fc, (GA, GP, GP, GA, GB)[i % 5]))
            plain("pave_" + n, unit(o, (.45, 5, 5)))
        # Basalt: a six-sided column, its head broken across, 1.35 wide and 8 high; and the pale head by itself.
        for n, tilt in (("a", .05),):
            w = [1.0 + rnd.uniform(-.10, .10) for _ in range(6)]
            pt = lambda k, y, f: (sin(pi / 3 * k + .2) * .74 * f * w[k % 6], y, cos(pi / 3 * k + .2) * .74 * f * w[k % 6])
            rows = [[pt(k, y, f) for k in range(6)] for y, f in ((-4, 1), (-1.3, 1.02), (-1.24, .97), (2.0, 1), (2.06, .95))] + [[(p[0], 3.93 + tilt * p[0], p[2]) for p in (pt(k, 0, .98) for k in range(6))], [(p[0], 4.0 + tilt * p[0], p[2]) for p in (pt(k, 0, .88) for k in range(6))]]
            v = [p for r in rows for p in r]
            fc = [tuple(range(6)), tuple(range(len(v) - 6, len(v)))] + [(r * 6 + a, r * 6 + (a + 1) % 6, r * 6 + 6 + (a + 1) % 6, r * 6 + 6 + a) for r in range(len(rows) - 1) for a in range(6)]
            plain("column_" + n, unit([poly(v, fc, GA)], (1.35, 8, 1.35)))
        v = [(y, sin(pi / 3 * k + .2) * r, cos(pi / 3 * k + .2) * r) for y, r in ((-.05, .70), (.02, .70), (.05, .62)) for k in range(6)]
        plain("head", unit([poly(v, [tuple(range(6)), tuple(range(12, 18))] + [(r * 6 + a, r * 6 + (a + 1) % 6, r * 6 + 6 + (a + 1) % 6, r * 6 + 6 + a) for r in (0, 1) for a in range(6)], GA)], (.1, 1.2, 1.2)))

    if "wood" in want:
        # Boards: 6 m by .85 by .16, worn along their edges, split at the ends; x is the thickness.
        for n, m in (("a", GA), ("c", GC)):
            zs = [-.425, -.30, -.02 + rnd.uniform(-.08, .08), .27, .425]
            ends = [[rnd.uniform(-.13, .0) for _ in zs] for _ in (0, 1)]
            ends[0][2] -= .10; ends[1][3] -= .12
            ys = (0, .08, .5, .92, 1)
            thin = lambda i: .055 if i in (0, 4) else .08
            v = []
            for side in (1, -1):
                for t in ys:
                    for i, z in enumerate(zs):
                        y0, y1 = -3 - ends[0][i], 3 + ends[1][i]
                        wob = .018 * sin(t * 9 + i + ord(n)) if i in (0, 4) else 0
                        v.append((side * (thin(i) - (.012 if t in (0, 1) else 0)), y0 + (y1 - y0) * t, z + wob * (1 if t not in (0, 1) else 2)))
            K = len(zs); Y = len(ys); F = K * Y
            fc = []
            for r in range(Y - 1):
                for i in range(K - 1):
                    a = r * K + i
                    fc += [(a, a + 1, a + K + 1, a + K), (F + a, F + a + K, F + a + K + 1, F + a + 1)]
            for r in range(Y - 1):
                for i in (0, K - 1):
                    a = r * K + i; fc.append((a, a + K, F + a + K, F + a))
            for i in range(K - 1):
                for r in (0, Y - 1):
                    a = r * K + i; fc.append((a, a + 1, F + a + 1, F + a))
            o = [poly(v, fc, m)]
            o += [L([(.074, y, z), (.094, y, z)], .022, GE, 6) for y in (-2.62, 2.62) for z in (-.20, .20)]
            plain("board_" + n, unit(o, (.17, 6.1, .87)))
        # A beam: 3 m by .26, adzed: eight sides, no two alike, a check down one of them.
        for n, m in (("a", GA),):
            rows = []
            for y, f in ((-1.5, .88), (-1.46, 1), (-.6, 1), (.35, .97), (1.46, 1), (1.5, .88)):
                r_ = []
                for sx, sz in ((-1, -.62), (-.62, -1), (.62, -1), (1, -.62), (1, .62), (.62, 1), (-.62, 1), (-1, .62)):
                    r_.append(g((sx * .13 * f + rnd.uniform(-.006, .006), y, sz * .13 * f + rnd.uniform(-.006, .006))))
                rows.append(r_)
            o = [loft(rows, m)]
            for q in o:
                for f in q.data.polygons: f.use_smooth = False
            plain("beam_" + n, unit(o, (.26, 3.0, .26)))
        # A felled log, 7 m by .95: bark in ridges, both ends sawn pale with their rings.
        N_ = 16
        bark = [(-3.5, 1), (-3.0, 1.03), (-1.2, .97), (.6, 1.02), (2.4, .98), (3.5, 1.0)]
        f_ = lambda j: .455 * (1 + (.035 if j % 2 else -.035))
        end = [(3.52, .93, 0), (3.535, .53, 0), (3.535, .47, 0), (3.535, .27, 0), (3.535, .21, 0)]
        prof = [(-y, r_) for y, r_, _ in reversed(end)] + bark + [(y, r_) for y, r_, _ in end]
        rows = [[(sin(2 * pi * j / N_) * f_(j) * f, y, cos(2 * pi * j / N_) * f_(j) * f) for j in range(N_)] for y, f in prof]
        o = [skin(rows, lambda i, j: {0: GA, 1: GC, 2: GA, 3: GC, 4: GA, 5: GD}.get(min(i, len(prof) - i), GD), 1)]
        o += [L([(.40, 1.3, .1), (.56, 1.42, .14)], [.10, .08], GD, 7), L([(-.1, -1.9, .42), (-.13, -1.8, .54)], [.08, .06], GD, 7)]
        plain("log", unit(o, (.95, 7.1, .95)))

    if "rope" in want:
        # Three strands laid together: .56 m of it is a third of a turn, so lengths stand end to end. Width 1 is .2 m.
        def lay(y0, y1, r, thick, turns, k=5):
            n = max(2, int(round(turns * 12)))
            return [L([(sin(a0 + 2 * pi * turns * i / n) * r, y0 + (y1 - y0) * i / n, cos(a0 + 2 * pi * turns * i / n) * r) for i in range(n + 1)], thick, m, k) for a0, m in ((0, GA), (2 * pi / 3, GB), (4 * pi / 3, GA))]
        plain("rope", lay(-.29, .29, .046, .056, .58 / .56 * 2 / 3))
        # Its foot: a fat knot, a bound neck and a tassel; its foot at y 0.
        o = [ring((0, .74, 0), .10, .072, GA, "y", 14, 7), ring((.0, .80, .0), .085, .066, GB, "x", 14, 7, (1, .8)), B((0, .76, 0), .12, GB, 10, 7), lathe((0, .50, 0), [(.10, 0), (.125, .03), (.125, .10), (.09, .14)], GC, 12)]
        for i in range(9):
            a = 2 * pi * i / 9
            o.append(L([(sin(a) * .06, .54, cos(a) * .06), (sin(a) * .105, .34, cos(a) * .105), (sin(a) * .135, .06, cos(a) * .135)], [.040, .050, .040], (GA, GB)[i % 2], 6))
        out("rope_foot", o)
        # Its head: the great knot it hangs by, y 0 at the ledge's top.
        o = [B((0, -.10, 0), .13, GB, 12, 8, (1, .9, 1)), ring((0, -.22, 0), .085, .055, GA, "y", 14, 7), ring((0, .0, 0), .13, .062, GA, "x", 16, 7, (1, .9)), ring((0, .02, 0), .12, .058, GB, "z", 16, 7, (1, .9)), B((0, .10, 0), .075, GA, 9, 7)]
        out("rope_head", o)
        # A paper lantern on its post: the post and its little roof; the ribs; and the paper, which glows.
        o = [L([(0, -.05, 0), (.015, .8, .0), (0, 1.9, 0)], [.085, .072, .062], GB, 8), lathe((0, 1.86, 0), [(.06, 0), (.17, .05), (.17, .10), (.13, .12)], GD, 10), lathe((0, -.04, 0), [(.14, 0), (.15, .12), (.10, .20)], GD, 8)]
        o += [lathe((0, 2.62, 0), [(.12, 0), (.15, .03), (.15, .07), (.06, .10)], GD, 10)]
        o += [L([(sin(a) * .20, 1.94, cos(a) * .20), (sin(a) * .275, 2.05, cos(a) * .275), (sin(a) * .30, 2.30, cos(a) * .30), (sin(a) * .275, 2.55, cos(a) * .275), (sin(a) * .13, 2.66, cos(a) * .13)], .017, GD, 5) for a in (.4, .4 + pi / 2, .4 + pi, .4 + 1.5 * pi)]
        # four slopes of roof, their corners turned up
        c4 = lambda r, y, up: [(sx * r, y + up, sz * r) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rows = []
        for r, y, up in ((.40, 2.74, .07), (.42, 2.79, .08), (.20, 2.90, .0), (.05, 3.02, 0)):
            a = c4(r, y, up); r_ = []
            for p, q in zip(a, a[1:] + a[:1]):
                r_ += [g(p), g(((p[0] + q[0]) / 2 * .94, p[1] - up * .9, (p[2] + q[2]) / 2 * .94))]
            rows.append(r_)
        o += [loft(rows, GC), B((0, 3.05, 0), .055, GA, 8, 6), L([(0, 2.70, 0), (0, 2.80, 0)], .05, GD, 6)]
        out("lamp", o)
        plain("lamp_paper", [lathe((0, 1.95, 0), [(.12, 0), (.19, .02), (.25, .12), (.272, .24), (.272, .46), (.25, .58), (.19, .68), (.12, .70)], GA, 14)])

    def tree(path, rad, folds, deep, m, n=20):
        """A trunk along a path: `folds` ridges of bark that wind a little."""
        rows = []
        for i, (p, r) in enumerate(zip(path, rad)):
            rows.append([g((p[0] + sin(2 * pi * j / n) * r * (1 + deep * (1 if j % 2 else -1) * (1 + .4 * sin(j * 1.9)) + .06 * sin(3 * 2 * pi * j / n + i * .5)), p[1], p[2] + cos(2 * pi * j / n) * r * (1 + deep * (1 if j % 2 else -1) * (1 + .4 * sin(j * 1.9)) + .06 * sin(3 * 2 * pi * j / n + i * .5)))) for j in range(n)])
        return loft(rows, m)

    def pad(c, rx, rz, h, m, seed, n=14):
        """A cushion of needles: lumpy round the rim, domed above, nearly flat beneath."""
        a0 = seed * 1.7
        rim = lambda j: 1 + .10 * sin(5 * 2 * pi * j / n + a0) + .07 * sin(3 * 2 * pi * j / n + seed)
        return loft([[g((c[0] + sin(2 * pi * j / n) * rx * f * rim(j), c[1] + h * y, c[2] + cos(2 * pi * j / n) * rz * f * rim(j))) for j in range(n)] for f, y in ((.30, -.24), (.80, -.20), (1.0, 0), (.93, .28), (.66, .58), (.28, .76))], m)

    if "giant" in want:
        # A giant pine, made 27 high on a foot of 1.6: x and z are in feet of 1, y in heights of 1.
        H_ = 27.0
        ys = [-.6, 0, .7, 1.6, 3.2, 6, 9.5, 13, 16.7, 20, 23.5, 26]
        rs = [2.5, 2.25, 1.95, 1.72, 1.6, 1.54, 1.48, 1.42, 1.34, 1.12, .82, .42]
        path = [(.35 * sin(y * .16) + max(0, y - 16) * -.06, y, .25 * sin(y * .21 + 1)) for y in ys]
        o = [tree(path, rs, 9, .055, GB, 22)]
        for i in range(6):
            a = 2 * pi * i / 6 + .3; d = (sin(a), cos(a)); k = 1 + .2 * sin(i * 2.4)
            o.append(L([(d[0] * 1.2, 2.3 * k, d[1] * 1.2), (d[0] * 1.75, 1.0 * k, d[1] * 1.75), (d[0] * 2.35, .35, d[1] * 2.35), (d[0] * 3.0 * k, -.25, d[1] * 3.0 * k)], [.36, .46, .40, .20], (GB, GA)[i % 2], 8))
        def side(y, a, k=1.0):
            i = max(1, sum(1 for q in ys if q < y)); t = (y - ys[i - 1]) / (ys[i] - ys[i - 1])
            r_ = (rs[i - 1] + (rs[i] - rs[i - 1]) * t) * k
            return (path[i - 1][0] + (path[i][0] - path[i - 1][0]) * t + sin(a) * r_, y, path[i - 1][2] + (path[i][2] - path[i - 1][2]) * t + cos(a) * r_)
        for i in range(15):          # plates of bark that run up it and wander
            a = 2.39996 * i; y0 = 1.4 + (i * 3.7) % 13; ln = 3.2 + (i * 1.3) % 3
            o.append(L([side(y0 + ln * t, a + .10 * sin(t * 5 + i), .985) for t in (0, .2, .5, .8, 1)], [.05, .17, .21, .16, .04], (GA, GC, GD)[i % 3], 6))
        at_ = lambda y: tuple(path[max(0, min(len(ys) - 1, sum(1 for q in ys if q < y) - 1))][k] for k in (0, 2))
        BR = [(18.6, .6, 4.4, 1.9), (19.8, 2.8, 4.6, 1.6), (21.0, 4.7, 4.0, 1.7), (22.6, 1.7, 3.4, 1.3), (23.6, 3.7, 3.4, 1.4), (24.6, 5.7, 2.8, 1.0)]
        pads = []
        for i, (y, a, ln, up) in enumerate(BR):
            x0, z0 = at_(y); d = (sin(a), cos(a))
            o.append(L([(x0, y, z0), (x0 + d[0] * ln * .45, y + up * .25, z0 + d[1] * ln * .45), (x0 + d[0] * ln * .85, y + up, z0 + d[1] * ln * .85)], [.42, .28, .14], GC, 7))
            s = 1.35 - .09 * i
            pads += [pad((x0 + d[0] * ln * .92, y + up + .3, z0 + d[1] * ln * .92), 2.5 * s, 2.1 * s, 1.5, GA, i), pad((x0 + d[0] * ln * .60 + d[1] * 1.3, y + up * .7 + 1.1, z0 + d[1] * ln * .60 - d[0] * 1.3), 1.7 * s, 1.5 * s, 1.2, GB, i + 9)]
        x0, z0 = path[-1][0], path[-1][2]
        pads += [pad((x0, 25.9, z0), 2.6, 2.3, 1.7, GA, 20), pad((x0 + .4, 27.0, z0 - .3), 1.6, 1.5, 1.3, GA, 21)]
        for y, a in ((7.6, 2.1), (11.8, 5.0), (15.0, 3.3)):          # where boughs came down
            x0, z0 = at_(y); d = (sin(a), cos(a))
            o.append(L([(x0 + d[0] * 1.1, y, z0 + d[1] * 1.1), (x0 + d[0] * 1.9, y + .25, z0 + d[1] * 1.9), (x0 + d[0] * 2.25, y + .45, z0 + d[1] * 2.25)], [.36, .25, .20], GC, 7))
        S_ = (1.6, H_, 1.6)
        out("giant", unit(o, S_)); out("giant_crown", unit(pads, S_))

    if "bent" in want:
        # The Delf's pine, bent by the wind; made at the size it is called 1.
        P = [(0, -.3, 0), (.10, .2, .0), (.52, .85, .04), (.92, 1.45, .05), (.70, 2.05, 0), (.28, 2.65, -.05), (.62, 3.05, -.08), (1.25, 3.40, -.06)]
        o = [tree(P, [.46, .33, .26, .23, .20, .17, .14, .09], 7, .06, GB, 14)]
        o += [L([(sin(a) * .16, .30, cos(a) * .16), (sin(a) * .42, .04, cos(a) * .42), (sin(a) * .74, -.16, cos(a) * .74)], [.13, .12, .06], (GB, GA)[i % 2], 7) for i, a in enumerate((.3, 1.7, 3.0, 4.3, 5.4))]
        o += [L([(.35, 2.55, 0), (-.40, 2.65, .35), (-1.1, 2.72, .6)], [.12, .09, .05], GC, 6), L([(.90, 3.2, -.05), (1.8, 2.95, -.35), (2.6, 2.98, -.5)], [.10, .08, .05], GC, 6), L([(.85, 1.4, .05), (1.25, 1.5, .42), (1.45, 1.62, .72)], [.10, .07, .05], GC, 6)]
        out("bent", o)
        out("bent_crown", [pad((1.45, 3.55, 0), 1.45, 1.15, .75, GA, 1), pad((-1.0, 2.85, .55), 1.1, .9, .58, GA, 2), pad((2.65, 3.10, -.5), 1.0, .85, .55, GB, 3), pad((1.15, 4.10, -.2), .95, .8, .62, GA, 4), pad((-.15, 3.25, -.55), .75, .7, .5, GB, 5), pad((1.5, 1.72, .75), .55, .5, .36, GB, 6)])

    if "roof" in want:
        # Roof tiles, 1.2 m across and 1 m down the slope (+z): a pan and a roll, each course lapping the next. The slab's own top
        # is y 0; all of it stays within a hand of that.
        def tile(cx, w, h, y, m, k=7):
            v = []
            for z, r in ((-.55, .86), (.44, 1.0), (.5, .94)):
                for i in range(k):
                    a = pi * i / (k - 1); v.append((cx - cos(a) * w * r, y + sin(a) * h * r + (.02 if z > -.5 else -.02), z))
                v += [(cx + w * r, y - .07, z), (cx - w * r, y - .07, z)]
            K = k + 2
            fc = [tuple(range(K)), tuple(range(2 * K, 3 * K))] + [(r * K + a, r * K + (a + 1) % K, r * K + K + (a + 1) % K, r * K + K + a) for r in (0, 1) for a in range(K)]
            return poly(v, fc, m)
        plain("tile", [tile(-.42, .20, .035, .0, GC), tile(.18, .20, .035, .0, GD), tile(-.12, .115, .12, .02, GA), tile(.48, .115, .12, .02, GB)])
        # Thatch, 1.5 m by 1 m of slope: bundles of straw whose ends hang over the course below.
        o = []
        for i in range(5):
            x = -.6 + .3 * i; j = rnd.uniform(-.05, .05); m = (GA, GC, GB, GA, GD)[i]
            o.append(loft([[g((x + cos(2 * pi * q / 8) * w, y + sin(2 * pi * q / 8) * t, z)) for q in range(8)] for z, w, t, y in ((-.56, .15, .05, -.04), (-.1, .175, .08, -.02), (.40 + j, .185, .095, .0), (.56 + j, .15, .075, -.02))], m))
        plain("thatch", o)
        # The end of a ridge: a scowling tile with two horns.
        o = [H([(0, -.35, 0), (0, -.05, .02), (0, .25, .03), (0, .48, 0)], [.34, .42, .36, .20], [.14, .18, .17, .10], GB, 14)]
        o += [L([(s * .22, .40, .02), (s * .40, .62, .04), (s * .42, .86, .10)], [.085, .065, .03], GA, 8) for s in (-1, 1)]
        o += [B((s * .15, .16, .15), .075, GA, 9, 7) for s in (-1, 1)] + [L([(s * .04, .20, .19), (s * .16, .27, .20), (s * .28, .34, .14)], [.045, .05, .03], GD, 7) for s in (-1, 1)]
        o += [B((0, .06, .20), .075, GC, 9, 7), L([(-.22, -.12, .16), (0, -.17, .22), (.22, -.12, .16)], .042, GE, 7)] + [L([(s * .12, -.10, .20), (s * .13, -.24, .22)], [.035, .018], GA, 6) for s in (-1, 1)]
        o += [ring((s * .36, -.24, .06), .11, .045, GC, "z", 12, 6) for s in (-1, 1)]
        out("ridge", o)


    if "odd" in want:
        # The boat drawn up and turned over, 7 long, its keel at 2.4: five strakes a side, each lapping the one below.
        o = []
        X = [(-3.55, .16, .80), (-3.2, .42, .90), (-2.5, .72, .96), (-1.4, .93, .99), (0, 1, 1), (1.4, .93, .99), (2.5, .72, .96), (3.2, .42, .90), (3.55, .16, .80)]
        sec = lambda a: (1.78 * abs(cos(a)) ** .55 * (1 if cos(a) > 0 else -1), 2.28 * abs(sin(a)) ** .55)
        A = [.0, .16, .40, .78, 1.18, pi / 2]
        rows = []
        for x, w, h in X:
            half = []
            for k in range(5):
                (z0, y0), (z1, y1) = sec(max(A[k] - (.05 if k else 0), 0)), sec(A[k + 1])
                half += [(z0 * w + .075, y0 * h), (z1 * w + .02, y1 * h + .01)]
            rows.append([(x, y, z) for z, y in half] + [(x, y, -z) for z, y in reversed(half)])
        C_ = (GB, GA, GC, GB, GA)
        o = [skin(rows, lambda i, j: (GD if j % 2 or j == 19 else C_[min(j, 18 - j) // 2]))]
        o += [H([(x, y, 0) for x, y in ((-3.75, .25), (-3.62, 1.2), (-3.35, 2.10), (-2.6, 2.30), (0, 2.36), (2.6, 2.30), (3.35, 2.10), (3.62, 1.2), (3.75, .25))], [.10] * 9, [.11] * 9, GD, 6, (0, 0, 1))]
        o += [L([(x, .12, s * z) for x, z in ((-3.4, .40), (-2.5, 1.32), (-1.4, 1.70), (0, 1.84), (1.4, 1.70), (2.5, 1.32), (3.4, .40))], .075, GD, 7) for s in (1, -1)]
        plain("boat", o)
        # The hamlet's bell: bronze-shaped, with its bands, nipples and the striking boss; its crown at y 0.
        o = [lathe((0, -1.5, 0), [(.50, 0), (.62, .0), (.64, .08), (.60, .16), (.565, .5), (.54, 1.0), (.47, 1.28), (.28, 1.42), (.10, 1.46)], GB, 20)]
        o += [ring((0, y, 0), r_, .028, GA, "y", 20, 5) for y, r_ in ((-1.22, .595), (-.86, .565), (-.32, .515))]
        o += [B((sin(a) * .54, y, cos(a) * .54), .042, GA, 7, 5) for y in (-.72, -.52) for a in [2 * pi * i / 12 for i in range(12)]]
        o += [B((sin(a) * .585, -1.05, cos(a) * .585), .10, GA, 10, 6, (1, 1, 1)) for a in (0, pi)] + [ring((0, .04, 0), .11, .04, GC, "z", 12, 6)]
        out("bell", o)
        # A banner, 1.1 wide and 3 long, from its pole at x 0 and its top at y 0; the last of it lifts in the wind.
        rows = []
        for i in range(9):
            t = i / 8; q = []
            for j in range(7):
                u = j / 6; q.append((u * 1.1 * (1 - .06 * t), -3 * t - (.22 * (1 - abs(2 * u - 1)) * -1 if i == 8 else 0), .13 * sin(t * 6 + u * 2.2) * (.25 + t)))
            rows.append([g((x, y, z + .02)) for x, y, z in q] + [g((x, y, z - .02)) for x, y, z in reversed(q)])
        o = [loft(rows, GA)]
        o += [L([(.02, -3 * t, .13 * sin(t * 6) * (.25 + t)) for t in (.0, .2, .4, .6, .8, 1)], .035, GC, 6)] + [L([(0, 0, 0), (1.12, 0, 0)], .045, GC, 7)]
        plain("flag", o)


    if "tor" in want:
        # Brimstone's gritstone, carved by the wind: beds with a worn groove between, a joint or two down the face. Each stands for one of
        # the script's boxes, y from -h/2 to h/2, its top flat.
        def tor(name, size, prof, seed, joints, n=18):
            rr = random.Random(seed)
            wob = [1 - .055 * rr.random() for _ in range(n)]
            for j in joints: wob[j] -= .055
            tilt = (rr.choice((-1, 1)) * rr.uniform(.05, .10), rr.uniform(-.07, .07))
            rows = []
            for k, (y, f) in enumerate(prof):
                row = []
                slide = (rr.uniform(-.02, .02), rr.uniform(-.02, .02)) if 0 < k < len(prof) - 2 else (0, 0)
                for j in range(n):
                    a = 2 * pi * (j + .5) / n; ca, sa = cos(a), sin(a)
                    q = 1 / (abs(ca) ** 5 + abs(sa) ** 5) ** .2          # between a circle and a square
                    w = f * wob[j] * (1 + .018 * sin(j * 2.3 + k * 1.1))
                    x, z = (ca * q * w + slide[0]) * size[0] / 2 * 1.03, (sa * q * w + slide[1]) * size[2] / 2 * 1.03
                    dip = (x * tilt[0] + z * tilt[1]) if 0 < k < len(prof) - 2 else 0
                    row.append((x, (y - .5) * size[1] + dip, z))
                rows.append(row)
            low = [i for i, (y, f) in enumerate(prof) if 0 < i < len(prof) - 1 and f < prof[i - 1][1] - .03 and f < prof[i + 1][1] - .03]
            tone = [rr.choice((GA, GP, GB)) for _ in prof]
            worn = {(i, j): rr.random() for i in range(len(prof)) for j in range(n)}
            plain(name, [skin(rows, lambda i, j: (GD if worn.get((i, j), 1) < .5 else GC if worn.get((i, j), 1) < .8 else GB) if i in low or i + 1 in low else (GC if j in joints and i < len(prof) - 3 else tone[i]))])
        CAP = [(0, .74), (.05, .86), (.20, .97), (.26, .90), (.32, .99), (.55, 1.02), (.60, .94), (.66, 1.0), (.88, 1.0), (.965, .985), (1, .95)]
        tor("tor_cap_a", (7, 2.6, 7), CAP, 3, (4, 11)); tor("tor_cap_b", (8, 3.4, 12), CAP[:5] + [(.44, 1.03), (.49, .95), (.55, 1.0), (.74, 1.02), (.79, .95), (.85, 1.0), (.96, .985), (1, .955)], 8, (2, 9, 14))
        tor("tor_neck", (2.1, 3.6, 2.1), [(0, 1.25), (.10, 1.05), (.30, .98), (.35, .86), (.40, .96), (.62, .90), (.67, .80), (.72, .92), (.90, 1.02), (1, 1.3)], 5, (6,), 12)
        tor("tor_foot", (4.3, 2.2, 4.3), [(0, 1.06), (.20, 1.03), (.42, 1.0), (.50, .90), (.58, .97), (.86, .93), (1, .74)], 6, (3, 12), 16)
        tor("tor_mass", (5, 6, 5), [(0, 1.05), (.14, 1.02), (.19, .94), (.24, 1.0), (.42, 1.0), (.47, .92), (.52, .98), (.70, 1.0), (.75, .93), (.80, .99), (.93, .98), (.98, .97), (1, .94)], 9, (1, 7, 13))

    if "brim" in want:
        # The Idol's gate, 3 between its posts and 3.7 high.
        o = [lathe((s * 1.5, -.1, 0), [(.20, 0), (.18, .5), (.165, 2.0), (.15, 3.3)], GA, 10) for s in (1, -1)] + [lathe((s * 1.5, -.1, 0), [(.27, 0), (.27, .50), (.22, .60)], GK, 10) for s in (1, -1)]
        o += [H([(x, 2.72, 0) for x in (-1.95, 0, 1.95)], [.09] * 3, [.13] * 3, GA, 8, (0, 0, 1))]
        o += [H([(x, 3.34 + .055 * x * x * .6, 0) for x in (-2.15, -1.2, 0, 1.2, 2.15)], [.15] * 5, [.13] * 5, GA, 8, (0, 0, 1)), H([(x, 3.55 + .065 * x * x * .6, 0) for x in (-2.45, -1.3, 0, 1.3, 2.45)], [.24, .23, .22, .23, .24], [.10] * 5, GK, 8, (0, 0, 1))]
        o += [box((0, 3.02, 0), (.42, .52, .12), GK)]
        out("gate", o)
        # The hermits' shelter: four poles and a cloth over them that sags; its front to +z.
        rows = []
        for i in range(6):
            t = i / 5; q = []
            for j in range(9):
                u = j / 8 * 2 - 1; q.append((u * 2.6, 2.62 - 1.38 * t - .22 * sin(pi * t) * (1 - .5 * u * u) + .05 * cos(u * 9) * t, 1.9 - 3.8 * t))
            rows.append([g(p) for p in q] + [g((p[0], p[1] - .05, p[2])) for p in reversed(q)])
        o = [loft(rows, GA)] + [L([(x, -.1, z), (x * .99, h, z)], [.075, .06], GD, 7) for x, z, h in ((-2.2, 1.6, 2.66), (2.2, 1.6, 2.66), (-2.2, -1.6, 1.42), (2.2, -1.6, 1.42))]
        o += [L([(-2.65, 2.62, 1.9), (0, 2.60, 1.92), (2.65, 2.62, 1.9)], .055, GC, 6)]
        out("shelter", o)
        # Mam Shipton's line, 7.8 long along x and 2.1 up: what was hung on it to dry has turned to stone.
        ln = 7.8; sag = lambda x: 2.1 - .26 * sin(pi * x / ln)
        o = [L([(ln * i / 10, sag(ln * i / 10), 0) for i in range(11)], .03, GC, 5)]
        hang = lambda x, d: L([(x, sag(x) + .02, 0), (x, sag(x) - d, 0)], .02, GC, 4)
        x = 1.0                                           # long johns
        o += [H([(x, sag(x) - .02, 0), (x, sag(x) - .10, 0), (x, sag(x) - .55, 0), (x, sag(x) - .72, 0)], [.30, .29, .22, .25], [.05, .08, .09, .08], GA, 10)]
        o += [L([(x + s * .13, sag(x) - .66, 0), (x + s * .17, sag(x) - 1.0, .03 * s), (x + s * .19, sag(x) - 1.32, .05)], [.11, .09, .075], GA, 8) for s in (1, -1)] + [L([(x + s * .27, sag(x) - .06, 0), (x + s * .42, sag(x) - .34, .04), (x + s * .40, sag(x) - .60, .08)], [.08, .07, .055], GP, 8) for s in (1, -1)]
        x = 2.55; y = sag(x) - .62                        # the teapot
        o += [hang(x, .36), B((x, y, 0), .25, GB, 14, 9, (1, .85, 1)), lathe((x, y + .16, 0), [(.15, 0), (.13, .05), (.04, .09), (.05, .14)], GA, 10), L([(x + .20, y - .04, 0), (x + .36, y + .05, 0), (x + .44, y + .20, 0)], [.07, .045, .035], GB, 7), L([(x - .20, y + .12, 0), (x - .38, y + .10, 0), (x - .38, y - .08, 0), (x - .21, y - .12, 0)], .032, GB, 6)]
        x = 4.0; y = sag(x)                               # a boot, by its laces
        o += [hang(x, .30), H([(x, y - .28, 0), (x, y - .50, 0), (x + .01, y - .74, 0)], [.12, .115, .13], [.13, .12, .13], GC, 10), H([(x - .13, y - .80, 0), (x + .05, y - .79, 0), (x + .24, y - .83, 0), (x + .35, y - .86, 0)], [.12, .13, .12, .07], [.09, .10, .075, .045], GC, 10, (0, 0, 1)), H([(x - .15, y - .91, 0), (x + .10, y - .91, 0), (x + .37, y - .91, 0)], [.12, .13, .10], [.03] * 3, GD, 10, (0, 0, 1))]
        x = 5.3; y = sag(x)                               # a round hat
        o += [hang(x, .30), lathe((x, y - .56, 0), [(.33, 0), (.35, .03), (.31, .05), (.20, .06), (.20, .18), (.15, .27), (.05, .30)], GA, 14), ring((x, y - .47, 0), .205, .02, GD, "y", 14, 5)]
        x = 6.6; y = sag(x)                               # a cat, that sat on it too long
        o += [B((x, y + .17, 0), .16, GB, 10, 8, (1.25, 1.05, .9)), B((x + .20, y + .36, 0), .115, GB, 10, 8), L([(x - .17, y + .10, 0), (x - .30, y - .08, .02), (x - .28, y - .34, .03), (x - .20, y - .44, .03)], [.045, .042, .04, .03], GB, 7)]
        o += [L([(x + .20, y + .44, s * .06), (x + .20, y + .53, s * .075)], [.045, .015], GB, 6) for s in (1, -1)] + [L([(x + .12, y + .16, s * .07), (x + .16, y - .06, s * .08)], [.05, .04], GB, 6) for s in (1, -1)]
        o += [L([(xx, -.1, 0), (xx + .02, 1.1, .01), (xx, 2.18, 0)], [.10, .085, .075], GD, 8) for xx in (0, ln)]
        out("washing", o)


    if "cart" in want:
        # Harry's handcart, in its own colours: the origin is the ground under its middle, the road is towards +z. Its writing is the game's.
        W, O, D = "c_wood", "c_oak", "c_dark"
        o = []
        # The bed: planks a little uneven, a rail round it with worn corners, two shafts that curve up to a crossbar.
        o += [box((-1.25 + .5 * i, .80 + .008 * (i % 3), 0), (.485, .10, 1.26), (W, O, W, W, O, W)[i], .008 * (-1) ** i) for i in range(6)]
        o += [H([(-1.52, .96, z), (0, .985, z * 1.01), (1.52, .96, z)], [.115, .125, .115], [.045] * 3, D, 8, (0, 1, 0)) for z in (-.64, .64)] + [H([(x, .96, -.62), (x, .96, .62)], [.115] * 2, [.045] * 2, D, 8, (0, 1, 0)) for x in (-1.5, 1.5)]
        o += [L([(1.3, .70, z), (-1.4, .70, z), (-1.95, .74, z * .96), (-2.4, .92, z * .92), (-2.6, .96, z * .92)], [.06, .06, .055, .05, .045], D, 8) for z in (-.5, .5)]
        o += [L([(-2.45, .935, -.56), (-2.45, .935, .56)], .042, O, 8)] + [L([(-1.25, .74, z), (-1.32, .36, z), (-1.27, 0, z)], [.06, .05, .065], D, 7) for z in (-.5, .5)]
        # Wheels: a rim with an iron tyre, eight spokes, a hub.
        for z in (-.80, .80):
            c = (.72, .60, z); q = 1 if z > 0 else -1
            o += [ring(c, .53, .062, O, "z", 20, 7), ring((c[0], c[1], z), .585, .028, "c_iron", "z", 20, 6)]
            o += [L([c, (c[0] + cos(a) * .27, c[1] + sin(a) * .27, z), (c[0] + cos(a) * .52, c[1] + sin(a) * .52, z)], [.045, .030, .036], W, 6) for a in [pi / 4 * k + .2 for k in range(8)]]
            o += [H([(c[0], c[1], z - .11 * q), (c[0], c[1], z), (c[0], c[1], z + .13 * q), (c[0], c[1], z + .16 * q)], [.09, .125, .085, .04], [.09, .125, .085, .04], "c_brass", 10)]
        o += [L([(.72, .60, -.8), (.72, .60, .8)], .045, "c_iron", 7)]
        # Four posts with a brace at each head.
        for x in (-1.36, 1.36):
            for z in (-.55, .55):
                o += [L([(x, .8, z), (x * .99, 1.8, z), (x, 2.78, z)], [.058, .050, .055], D, 8)]
                o += [L([(x, 2.36, z), (x - .16 * (1 if x > 0 else -1), 2.60, z), (x - .40 * (1 if x > 0 else -1), 2.72, z)], .032, D, 6)]
        # The roof: a hipped one that dips and turns up at its corners, one skin; rolls of tile down it; a ridge with curled ends.
        def rf(t, u, v):                                            # t 0 at the eave .. 1 at the ridge; u, v -1..1 round the edge
            hx, hz = 1.98 - .62 * t, 1.16 * (1 - t) + .05 * t
            lift = .20 * (abs(u) * abs(v)) ** 5 * (1 - t) ** 2
            return (u * hx, 2.70 + .30 * t + .34 * t * t + lift, v * hz)
        edge = [(-1 + i / 4, 1) for i in range(8)] + [(1, 1 - i / 2) for i in range(4)] + [(1 - i / 4, -1) for i in range(8)] + [(-1, -1 + i / 2) for i in range(4)]
        rows = [[(p[0] * .93, p[1] - .10, p[2] * .90) for p in (rf(0, u, v) for u, v in edge)], [(p[0], p[1] - .07, p[2]) for p in (rf(0, u, v) for u, v in edge)]] + [[rf(t, u, v) for u, v in edge] for t in (0, .33, .66, 1)]
        o += [skin(rows, lambda i, j: "c_ink" if i < 1 else "c_red" if i == 1 else "c_tile")]
        for s in (1, -1):
            for k in range(-4, 5):
                u = k / 4.6
                o += [L([(p[0], p[1] + .012, p[2]) for p in (rf(t, u, s) for t in (0, .33, .66, .97))], [.058, .05, .046, .042], "c_rib", 6)]
        o += [L([(-1.62, 3.50, 0), (-1.42, 3.40, 0), (-.8, 3.37, 0), (.8, 3.37, 0), (1.42, 3.40, 0), (1.62, 3.50, 0)], [.05, .085, .08, .08, .085, .05], "c_ind", 8)]
        # The fringe: one cloth, cut into tongues, hung from a pole.
        o += [L([(-1.78, 2.60, 1.06), (1.78, 2.60, 1.06)], .028, D, 6)]
        for i in range(8):
            x = -1.54 + .44 * i; m = ("c_red", "c_paper")[i % 2]
            o += [H([(x, 2.63, 1.07), (x, 2.45, 1.10), (x + .01, 2.31, 1.08 + .02 * (i % 3)), (x + .01, 2.23, 1.08 + .02 * (i % 3))], [.205, .215, .19, .10], [.022] * 4, m, 10)]
        # The board over it and the lamp's bracket.
        o += [box((0, 3.23, 1.20), (2.78, .76, .07), "c_ink", 0, 1, -.0), box((0, 3.23, 1.235), (2.60, .60, .05), "c_cloth")]
        o += [L([(s * 1.15, 2.72, 1.0), (s * 1.15, 3.0, 1.16)], .035, D, 6) for s in (1, -1)] + [L([(1.36, 2.62, .55), (1.34, 2.60, .80), (1.3, 2.52, .95), (1.3, 2.38, .95)], .02, "c_iron", 6)]
        # Laid out: tartan paint, a bucket of steam (its steam is the game's), the glass hammer, boxes of nowt (open, and empty), a long weight.
        T = .86
        o += [lathe((-1.12, T, .30), [(.165, 0), (.17, .02), (.17, .10), (.17, .30), (.18, .31), (.18, .34), (.15, .345)], "c_red", 14)] + [ring((-1.12, T + h, .30), .171, q, m, "y", 14, 4) for h, q, m in ((.09, .024, "c_ind"), (.17, .012, "c_paper"), (.23, .024, "c_ind"))]
        o += [L([(-1.12 + sin(a) * .172, T + .03, .30 + cos(a) * .172), (-1.12 + sin(a) * .172, T + .29, .30 + cos(a) * .172)], .013, m, 4) for a, m in ((-.7, "c_brass"), (-.1, "c_ind"), (.5, "c_brass"), (1.1, "c_ind"))]
        o += [L([(-1.12 + .17 * cos(a), T + .30 + .20 * sin(a), .30) for a in [pi * k / 6 for k in range(7)]], .010, "c_steel", 5)]
        prof = [(.15, 0), (.165, .02), (.225, .33), (.24, .35), (.215, .36), (.19, .26)]
        o += [lathe((-.58, T, .32), prof, "c_steel", 14), ring((-.58, T + .12, .32), .186, .012, "c_iron", "y", 14, 4), ring((-.58, T + .27, .32), .216, .012, "c_iron", "y", 14, 4)]
        o += [H([(-.24, T + .035, .32), (.42, T + .035, .32)], [.20] * 2, [.035] * 2, "c_ind", 10, (0, 0, 1)), L([(-.16, T + .13, .38), (.24, T + .13, .30)], [.034, .028], "c_ice", 8), H([(.26, T + .13, .13), (.27, T + .13, .22), (.27, T + .13, .38), (.26, T + .13, .47)], [.075, .06, .06, .075], [.075, .06, .06, .075], "c_ice", 9)]
        for x, y, z, yaw in ((.74, 0, .30, .12), (1.10, 0, .26, -.14), (.93, .285, .27, .35)):
            c = lambda px, py, pz: (x + px * cos(yaw) + pz * sin(yaw), T + y + py, z - px * sin(yaw) + pz * cos(yaw))
            o += [box((x, T + y + .012, z), (.29, .024, .29), "c_box", yaw)] + [box(c(px, .14, pz), (sx, .26, sz), "c_box", yaw) for px, pz, sx, sz in ((.137, 0, .018, .29), (-.137, 0, .018, .29), (0, .137, .29, .018), (0, -.137, .29, .018))]
            o += [box(c(px, .295, pz), (sx, .014, sz), "c_lid", yaw, 1.0, pt) for px, pz, sx, sz, pt in ((0, .20, .27, .13, -.35), (0, -.20, .27, .13, .35))]
        o += [lathe((.05, T, -.30), [(.22, 0), (.24, .03), (.24, .50), (.20, .57), (.085, .61), (.075, .74), (.10, .76), (.10, .80), (.03, .82)], "c_iron", 14), ring((.05, T + .90, -.30), .075, .024, "c_iron", "z", 12, 6)]
        # A ladder against its end, longer than anyone needs.
        o += [L([(2.72, 0, z), (2.22, 2.4, z), (1.78, 4.6, z)], [.05, .044, .04], O, 7) for z in (-.21, .21)] + [L([(2.72 - .94 * k, 4.6 * k, -.24), (2.72 - .94 * k, 4.6 * k, .24)], .026, W, 6) for k in [(i + .7) / 9.6 for i in range(9)]]
        # The crate the skyhook holds up, in its sling; and the little sign that is always out.
        x, y, z, yw = -2.6, .88, .9, .3
        o += [box((x, y, z), (.58, .48, .58), "c_box", yw)]
        c = lambda px, py, pz: (x + px * cos(yw) + pz * sin(yw), y + py, z - px * sin(yw) + pz * cos(yw))
        o += [box(c(px, 0, pz), (.07, .54, .07), W, yw) for px in (-.28, .28) for pz in (-.28, .28)] + [box(c(0, py, pz), (.62, .06, .05), O, yw) for py in (-.22, .22) for pz in (-.30, .30)] + [box(c(px, py, 0), (.05, .06, .62), O, yw) for py in (-.22, .22) for px in (-.30, .30)]
        o += [L([c(px, .26, pz), (x, 1.36, z)], .015, "c_paper", 5) for px in (-.28, .28) for pz in (-.28, .28)]
        o += [L([(2.05, -.05, 2.25), (2.06, .7, 2.25), (2.05, 1.36, 2.25)], [.055, .045, .04], D, 7), H([(1.60, 1.05, 2.31), (1.63, 1.05, 2.31), (2.47, 1.05, 2.31), (2.50, 1.05, 2.31)], [.22, .26, .26, .22], [.03] * 4, "c_paper", 8, (0, 1, 0))]
        out("cart", o)


_oni_climb()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
