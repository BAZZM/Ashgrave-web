"""The nine at the top of the climbs (batch 20), for the moving nodes of game/scripts/overworld_high.gd, each piece with its node at
the origin. All points here are the game's own (x, y up, z; they look to +z); g() turns them into Blender's."""


def _oni_high():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "brenda,hoots,gary,cock,geoff,whistle,daisy,billy,reg").split(",")
    HUES = {"h_bone": "E9E2D4", "h_bone2": "C9C0AE", "h_ink": "1B1C24", "h_red": "D23A2A", "h_red2": "A8322A", "h_ember": "E0A03C", "h_straw": "B59A5E", "h_straw2": "8C7544", "h_owl": "8E7861", "h_owl2": "665543", "h_pale": "DCCBAE",
            "h_stone": "737A88", "h_stone2": "555B69", "h_stone3": "8F96A2", "h_moss": "5C7A4E", "h_brass": "C9A24A", "h_brass2": "967634", "h_iron": "2A2D3A", "h_iron2": "454A5C", "h_heron": "8C99A8", "h_heron2": "626E80", "h_tweed": "6F5A4C",
            "h_timber": "4A4252", "h_wood": "7C6A56", "h_wood2": "9A8468", "h_gold": "E8C352", "h_pink": "D98A8A", "h_horn": "D9C7A6", "h_horn2": "5A5148", "h_goat": "CFC6B4", "h_goat2": "8C8474", "h_skin": "D9A066", "h_skin2": "B27C48",
            "h_shell": "8A5A3C", "h_shell2": "5E3B28", "h_tea": "7A4A2A", "h_navy": "2C3557", "h_bread": "D9B77A"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    BONE, BONE2, INK, RED, RED2, EMBER, STRAW, STRAW2, OWL, OWL2, PALE, STONE, STONE2, STONE3, MOSS, BRASS, BRASS2, IRON, IRON2, HERON, HERON2, TWEED, TIMBER, WOOD, WOOD2, GOLD, PINK, HORN, HORN2, GOAT, GOAT2, SKIN, SKIN2, SHELL, SHELL2, TEA, NAVY, BREAD = HUES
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
        sg_plain("high_" + name, seen(o))

    import random
    rnd = random.Random(7)

    if "brenda" in want:
        o = [lathe((0, 0, 0), [(.40, 0), (.56, .03), (.64, .12), (.60, .23), (.47, .25), (.36, .16), (.05, .13)], lambda r, c: STRAW2 if r in (0, 5, 6) else STRAW, 20)]
        for i in range(54):
            a = i * 2.399; r = .53 + .10 * rnd.random(); y = .05 + .20 * rnd.random(); t = a + 1.45 + .5 * rnd.random(); h = .15 + .10 * rnd.random()
            c = V((sin(a) * r, y, cos(a) * r)); d = V((sin(t), (rnd.random() - .4) * .45, cos(t)))
            o.append(L([c - d * h, c + d * h * .1 + V((sin(a), .3, cos(a))) * .02, c + d * h], [.010, .015, .007], (STRAW, STRAW2, HORN)[i % 3], 4))
        for (x, y, z), t in (((.40, .33, .18), .10), ((.36, .31, -.12), -.25)):
            o.append(H([(x - t * .13, y - .12, z), (x - t * .10, y - .09, z), (x, y, z), (x + t * .08, y + .07, z), (x + t * .12, y + .115, z)], [.02, .062, .088, .064, .012], [.02, .062, .088, .064, .012], HORN, 10))
        o.append(ring((.402, .355, .18), .083, .011, INK, "y", 12)); o.append(L([(.33, .36, .15), (.28, .33, .12), (.25, .335, .07)], [.012, .016, .010], INK, 4)); o.append(B((.42, .357, .262), .018, RED, 6, 5, (1, 1, .5)))   # the elder egg is in training
        out("brenda_n", o)
        P = [(0, .17, -.40), (0, .10, -.33), (0, .02, -.18), (0, -.03, .0), (0, -.01, .16), (0, .08, .29), (0, .20, .335), (0, .33, .315)]
        o = [H(P, [.05, .16, .275, .315, .295, .225, .155, .115], [.05, .14, .23, .27, .265, .21, .150, .110], lambda r, c: BONE, 16)]
        for i, (a, ln, w, m) in enumerate(((-34, .30, .14, BONE2), (34, .30, .14, BONE2), (-17, .37, .15, BONE), (17, .37, .15, BONE), (0, .43, .16, BONE))):
            o.append(leaf((sin(R(a)) * .06, .12, -.32), (sin(R(a)) * .55, .95, -.62), (0, .5, .8), ln, w, m, .10))
        for s in (1, -1):
            o.append(H([(s * .20, .10, .22), (s * .285, .07, .12), (s * .325, .02, -.04), (s * .285, .02, -.20), (s * .20, .05, -.32)], [.03, .13, .17, .13, .03], [.03, .05, .055, .045, .015], BONE, 8, (0, 1, 0)))
            for row, (y, z, ln, w, m) in enumerate(((-.05, .06, .27, .12, BONE2), (.02, .10, .22, .11, BONE), (.09, .14, .18, .10, BONE2))):
                for i in range(3):
                    o.append(leaf((s * (.368 + .008 * row), y + .015 * i, z - .085 * i), (-s * .30, -.12 + .10 * i, -1), (s, .1, 0), ln, w, m, .10))
        for row in range(3):       # the bib
            for i in range(5 - row % 2):
                u = (i - (4 - row % 2) / 2) * .34; y = .17 - .085 * row; z = .335 + .035 * row - .02 * (row == 2)
                o.append(leaf((sin(u) * (.17 + .05 * row), y + .05, z * cos(u) - .02 + .02 * row), (sin(u) * .25, -1, .18), (sin(u), .1, cos(u)), .13, .105, BONE if (i + row) % 2 else BONE2, .12))
        # A black belt. She awarded it to herself; nobody up here was fit to.
        q = lambda a, k=0: (sin(a) * (.316 + k), -.03 - cos(a) * (-.272 - k), -.02)
        o.append(L([q(2 * pi * i / 20) for i in range(21)], .024, INK, 5)); kn = (.29, .10, -.005)
        o.append(B(kn, .038, INK, 8, 6)); o += [L([kn, (.36, .03 - .03 * i, .06 - .09 * i), (.36, -.09, .10 - .15 * i)], [.018, .022, .020], INK, 5, .5) for i in (0, 1)]; o += [L([(.361, -.065, .092 - .138 * i), (.361, -.088, .099 - .149 * i)], .024, RED, 5, .55) for i in (0, 1)]
        out("brenda_body", o)
        o = [B((0, 0, 0), .145, BONE, 14, 10, (.98, 1.08, 1.0))]
        for i, (y, z, r) in enumerate(((.135, .095, .040), (.175, .045, .052), (.185, -.015, .054), (.155, -.070, .042))): o.append(B((0, y, z), r, RED, 8, 6, (.55, 1.15, .9)))
        o.append(H([(0, .005, .115), (0, .0, .165), (0, -.022, .215), (0, -.045, .235)], [.052, .043, .022, .006], [.034, .030, .017, .005], EMBER, 8)); o.append(H([(0, -.030, .115), (0, -.035, .155), (0, -.045, .190)], [.040, .030, .008], [.018, .014, .005], BRASS2, 7))
        for s in (1, -1):
            o.append(B((s * .034, -.085, .158), .036, RED, 8, 6, (.75, 1.45, .7))); o.append(B((s * .098, .012, .080), .056, RED2, 9, 6, (.6, 1, .8)))
            o += eye((s * .112, .018, .096), .030, (s * .7, 0, .7), GOLD, .55)
            o.append(L([(s * .045, .040, .140), (s * .095, .062, .122), (s * .150, .048, .075), (s * .185, .010, .055)], [.010, .021, .018, .004], BONE, 5))    # an old master's eyebrows
        o.append(L([(sin(2 * pi * i / 18) * .131, .080 + .012 * cos(2 * pi * i / 18), cos(2 * pi * i / 18) * .134) for i in range(19)], .019, INK, 5)); o.append(B((0, .094, .142), .025, RED, 8, 6, (1, 1, .5)))
        o.append(B((0, .07, -.146), .028, RED, 7, 5)); o += [L([(0, .07, -.16), (s * .05, .03, -.23), (s * .06, -.07, -.27), (s * .10, -.16, -.29)], [.012, .024, .024, .016], RED, 5, .4) for s in (1, -1)]
        out("brenda_head", o)

    if "hoots" in want:
        o = [L([(0, 0, 0), (0, .06, 0), (.015, .5, .01), (0, 1.0, 0)], [.16, .065, .052, .050], WOOD, 8), L([(-.46, .985, .01), (-.2, 1.0, 0), (.15, .995, .01), (.47, 1.02, -.01)], [.038, .050, .046, .034], WOOD, 8), L([(.30, 1.01, .0), (.37, 1.08, .05), (.40, 1.15, .06)], [.022, .016, .008], WOOD, 5)]
        o += [L([(0, .03, 0), (sin(a) * .18, .035, cos(a) * .18), (sin(a) * .30, .0, cos(a) * .30)], [.05, .04, .022], WOOD, 6) for a in (.5, 2.1, 3.6, 5.2)]; o.append(leaf((.40, 1.14, .06), (.6, .6, .3), (0, .5, 1), .12, .07, MOSS)); o.append(leaf((-.45, .99, .01), (-1, .3, .2), (0, .6, 1), .11, .06, MOSS))
        c = V((.75, 0, .1)); o.append(L([c, c + V((0, .05, 0)), c + V((0, .45, 0)), c + V((0, .82, 0))], [.17, .045, .034, .05], WOOD2, 8)); t = R(18)
        at = lambda u, v, w: c + V((u, .84 + w * cos(t) - v * sin(t), w * sin(t) + v * cos(t)))   # on the slope: across, down it, off it
        slab = lambda u0, u1, v0, v1, w0, w1, m: loft([[g(at(u, v, w)) for u, v in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))] for w in (w0, w1)], m)
        o += [slab(-.31, .31, -.22, .23, -.03, .0, WOOD), slab(-.31, .31, .20, .235, 0, .04, WOOD), slab(-.275, .275, -.19, .19, .0, .018, RED2)]
        for s in (1, -1):         # the pages, risen in the middle
            o.append(loft([[g(at(s * u, v, w)) for u, w in ((.005, .03), (.05, .075), (.13, .070), (.258, .045), (.262, .018), (.005, .018))] for v in (-.175, .175)], BONE))
            for i in range(6): o.append(loft([[g(at(s * u, -.135 + .048 * i + d, .078 - .10 * (u - .05) ** 1.0 * .9 + e)) for u in (.045, .13, .23 - .05 * (i % 3))] + [g(at(s * u, -.135 + .048 * i + d, .070 - .10 * (u - .05) * .9)) for u in (.23 - .05 * (i % 3), .13, .045)] for d, e in ((-.006, 0), (.006, 0))], INK if i != 4 else RED))
        o.append(loft([[g(at(u, v, w)) for u, w in ((.06, w0), (.095, w0), (.095, w0 - .008), (.06, w0 - .008))] for v, w0 in ((.0, .085), (.17, .085), (.20, .05), (.30, .0))], RED))
        o += [lathe(at(-.37, -.13, .0), [(.045, 0), (.052, .02), (.05, .05), (.026, .065), (.026, .085)], IRON, 9), L([at(-.31, -.13, -.015), at(-.43, -.13, -.015)], .03, WOOD, 5, .4)]
        q0 = at(-.37, -.13, .06); o.append(L([q0, q0 + V((-.05, .12, -.02)), q0 + V((-.12, .34, -.05))], [.006, .008, .006], BONE, 4)); o.append(leaf(q0 + V((-.035, .10, -.015)), (-.32, .95, -.12), (.2, .1, 1), .30, .085, BONE, -.12))
        o.append(L([(-.30, .99, 0), (-.30, .86, 0)], .006, INK, 4)); o += [L([(-.30 + x, .62, 0), (-.30 + x, .86, 0)], .012, WOOD2, 4) for x in (-.10, .10)] + [L([(-.42, y, 0), (-.18, y, 0)], .012, WOOD2, 4) for y in (.62, .86)]   # his abacus
        for i, y in enumerate((.67, .72, .77, .82)):
            o.append(L([(-.40, y, 0), (-.20, y, 0)], .004, INK, 3)); o += [B((-.385 + .032 * j + (.05 if j > 1 + i % 3 else 0), y, 0), .017, RED if (i + j) % 3 == 0 else BRASS, 6, 4, (.75, 1, 1)) for j in range(4)]
        out("hoots_n", o)
        P = [(0, -.36, .02), (0, -.31, .02), (0, -.18, .025), (0, .0, .02), (0, .17, .01), (0, .31, 0), (0, .40, 0)]
        W, T = [.09, .185, .255, .275, .25, .205, .15], [.09, .165, .225, .245, .225, .19, .15]
        def coat(r, c):       # seg 20: c 0 is +x and it goes round; the front is where the ring's own normal looks to +z
            f = abs(((c + .5) / 20 * 360 - 270 + 180) % 360 - 180)
            return OWL
        o = [H(P, W, T, coat, 20)]
        sk = lambda a, y, k=0: (sin(a) * (lerpt([(p[1], w) for p, w in zip(P, W)], y)[0] + k), y, .02 + cos(a) * (lerpt([(p[1], w) for p, w in zip(P, T)], y)[0] + k))
        # A tweed waistcoat, four brass buttons and his watch chain; the wood's books are not done in feathers alone.
        for s in (1, -1):
            o.append(loft([[g(sk(s * a, y, k)) for a, k in ((a0, .020), ((a0 + 1.25) / 2, .024), (1.25, .016), (1.25, -.01), (a0, -.01))] for y, a0 in ((-.31, .20), (-.25, .06), (-.10, -.03), (.06, -.03), (.18, .16), (.29, .42))], lambda r, c: SHELL))
            o.append(loft([[g(sk(s * a, y, k)) for a, k in ((a0, .030), (a0 + w, .034), (a0 + w, .010), (a0, .010))] for y, a0, w in ((.03, .00, .04), (.10, .06, .22), (.18, .17, .20), (.29, .44, .14))], OWL2))   # lapels
            o.append(L([sk(s * (.50), -.13, .028), sk(s * .72, -.135, .028), sk(s * .92, -.13, .026)], .010, OWL2, 4))
        o += [B(sk(.04, y, .03), .017, BRASS, 7, 5, (1, 1, .6)) for y in (-.21, -.135, -.06, .015)]
        o.append(L([sk(.05, -.06, .034), sk(.25, -.125, .040), sk(.48, -.145, .040), sk(.66, -.115, .036)], .007, GOLD, 4))
        for row in range(2):
            for i in range(4 - row): u = (i - (3 - row) / 2) * .26; o.append(leaf(sk(u, .33 - .07 * row, .01), (sin(u) * .2, -1, .10), (sin(u), .1, cos(u)), .13, .085, PALE if (i + row) % 2 else BONE2, .1))
        for s in (1, -1):
            o.append(H([(s * .22, .27, -.01), (s * .285, .14, -.02), (s * .305, -.04, -.03), (s * .27, -.22, -.06), (s * .20, -.36, -.10)], [.04, .12, .155, .12, .04], [.03, .045, .045, .035, .015], OWL2, 8, (0, 0, 1)))
            for row, (y, ln, w, m) in enumerate(((-.05, .32, .11, OWL2), (.05, .25, .10, OWL), (.15, .20, .095, OWL2))):
                for i in range(3): o.append(leaf((s * (.315 + .007 * row), y - .01 * i, .06 - .075 * i), (-s * .18, -1, -.10 - .06 * i), (s, .05, 0), ln, w, m, .06))
            o.append(L([(s * .10, -.30, .04), (s * .10, -.34, .05)], [.055, .045], PALE, 7))
            for i in range(3): x = s * (.10 + (i - 1) * .040); o.append(L([(s * .10, -.335, .03), (x, -.318, .075), (x + s * (i - 1) * .006, -.355, .105)], [.022, .021, .008], EMBER, 5)); o.append(L([(x, -.345, .098), (x, -.385, .100)], [.012, .003], INK, 4))
        for i in range(4): o.append(leaf(((i - 1.5) * .06, -.20, -.19), ((i - 1.5) * .12, -1, -.28), (0, .2, -1), .30, .11, OWL if i % 2 else OWL2, .05))
        out("hoots_body", o)
        o = [B((0, 0, 0), .23, OWL, 18, 12, (1.14, .94, 1.0))]
        for s in (1, -1):
            for i in range(14):        # the round face: short feathers out from each eye
                a = 2 * pi * i / 14; cx = s * .112; o.append(leaf((cx + cos(a) * .035, .02 + sin(a) * .035, .212 - .02 * abs(cos(a))), (cos(a), sin(a), -.42 - .25 * (cos(a) * s > .5)), (cos(a) * .3, sin(a) * .3, 1), .105, .062, PALE if i % 2 else BONE2, .0))
            o += eye((s * .112, .02, .196), .058, (s * .12, 0, 1), GOLD, .62)
            o.append(ring((s * .115, .02, .262), .086, .0105, GOLD, "z", 18)); o.append(L([(s * .20, .03, .258), (s * .262, .04, .12), (s * .262, .03, .02)], .007, BRASS, 4))
            o.append(leaf((s * .13, .14, .06), (s * .48, .95, -.12), (0, .2, 1), .27, .115, OWL2, -.08)); o.append(leaf((s * .115, .15, .075), (s * .40, .95, -.05), (0, .2, 1), .19, .08, PALE, -.08))
            o.append(L([(s * .018, .065, .245), (s * .10, .125, .225), (s * .205, .165, .14)], [.018, .026, .008], OWL2, 5))
        o.append(L([(-.032, .035, .266), (0, .048, .276), (.032, .035, .266)], .008, BRASS, 4))
        o.append(H([(0, .012, .215), (0, -.02, .262), (0, -.065, .272), (0, -.10, .256)], [.018, .032, .022, .005], [.018, .028, .020, .005], EMBER, 7))
        for i in range(7): a = pi + (i - 3) * .36; o.append(leaf((sin(a) * .20, .06, cos(a) * .19), (sin(a) * .25, -1, cos(a) * .25), (sin(a), .2, cos(a)), .24, .13, OWL2 if i % 2 else OWL, .1))
        out("hoots_head", o)

    if "gary" in want:
        o = [H([(0, .0, -.02), (0, .06, -.02), (0, .24, .0), (0, .46, -.02), (0, .66, -.04), (0, .82, .0), (0, .93, .06)], [.32, .37, .385, .35, .315, .24, .16], [.28, .33, .34, .30, .26, .20, .15], STONE, 14)]
        for i in range(4): o.append(L([(-.20 + .02 * i, .26 + .11 * i, .27 - .025 * i), (0, .22 + .115 * i, .325 - .025 * i), (.20 - .02 * i, .26 + .11 * i, .27 - .025 * i)], [.02, .042, .02], STONE3, 6))   # the ribs his mason was proud of
        for s in (1, -1):
            o.append(L([(s * .22, .20, .10), (s * .27, .24, .34), (s * .27, .20, .56), (s * .27, .05, .66)], [.15, .135, .115, .085], STONE, 9)); o.append(H([(s * .27, .06, .62), (s * .27, .03, .72), (s * .28, .0, .86)], [.085, .115, .10], [.075, .062, .040], STONE2, 9))
            for i in range(3): x = s * .28 + (i - 1) * .072; o.append(L([(x, .02, .82), (x, .035, .90), (x, -.02, .985)], [.036, .036, .007], STONE2, 6))
            o.append(L([(s * .30, .76, .02), (s * .40, .60, .10), (s * .37, .40, .26), (s * .16, .24, .40)], [.115, .105, .082, .068], STONE, 8)); o.append(B((s * .14, .21, .43), .085, STONE2, 9, 6, (1, .7, 1)))
            for i in range(3): o.append(L([(s * .10 + .045 * i * s, .22, .46), (s * .09 + .05 * i * s, .20, .53), (s * .09 + .05 * i * s, .12, .55)], [.026, .024, .006], STONE2, 5))
            # Wings, folded: three fingers and the skin between.
            sh, tips = V((s * .15, .72, -.10)), [V((s * .92, .62, -.42)), V((s * .84, .22, -.46)), V((s * .56, .02, -.42)), V((s * .26, .06, -.34))]; el = V((s * .56, 1.16, -.36))
            for q in tips[:3]: o.append(L([el, el.lerp(q, .5) + V((0, .03, -.05)), q], [.042, .032, .010], STONE2, 6))
            o.append(L([sh, sh.lerp(el, .5) + V((s * .02, .03, -.02)), el], [.075, .058, .050], STONE2, 7)); o.append(L([el, el + V((s * .02, .12, .02))], [.036, .006], STONE3, 6))
            ed = [sh + V((0, -.12, 0))] + [x for i in range(4) for x in ([tips[i]] if i == 0 else [(tips[i - 1] + tips[i]) / 2 + (el - (tips[i - 1] + tips[i]) / 2) * .16, tips[i]])]
            ed = [el] + ed[1:] + [V((s * .16, .30, -.30))]
            o.append(loft([[g(p + V((0, 0, w))) for p in ed] for w in (.014, -.022)], STONE))
        o += [H([(.10, .87, .0), (.24, .87, .02), (.36, .76, .03), (.42, .64, .06)], [.10, .15, .13, .04], [.045, .055, .05, .02], MOSS, 9, (0, 0, 1)), B((-.12, .16, -.30), .15, MOSS, 9, 6, (1.2, .7, .5)), B((-.33, .10, .10), .09, MOSS, 8, 5, (.6, .8, 1.3)), B((.27, .335, .32), .07, MOSS, 8, 5, (1.2, .4, 1.4))]
        for x, z, h in ((.26, .02, .10), (.31, .06, .07)): o.append(L([(x, .90, z), (x + .01, .90 + h, z)], .006, MOSS, 4)); o += [B((x + .01 + cos(a) * .020, .905 + h, z + sin(a) * .020), .014, BONE, 5, 4) for a in (0, 1.26, 2.5, 3.8, 5.0)] + [B((x + .01, .912 + h, z), .012, GOLD, 5, 4)]
        o.append(L([(-.16, .74, .21), (-.21, .62, .26), (-.15, .52, .285), (-.20, .40, .31)], [.004, .011, .009, .003], INK, 4))
        out("gary_n", o)
        o = [H([(0, .02, -.27), (0, .04, -.21), (0, .05, -.04), (0, .02, .12), (0, -.07, .26), (0, -.11, .40), (0, -.115, .475)], [.10, .23, .29, .265, .205, .165, .10], [.10, .20, .25, .215, .155, .115, .07], STONE, 14)]
        o.append(H([(0, -.175, .05), (0, -.22, .22), (0, -.235, .38), (0, -.215, .455)], [.17, .18, .145, .06], [.04, .055, .045, .025], STONE2, 10)); o.append(B((0, -.165, .455), .062, INK, 8, 6, (1.5, .75, .6))); o.append(L([(0, -.17, .30), (0, -.165, .46), (0, -.185, .505)], [.050, .046, .030], IRON2, 8, .5))   # the lead pipe he speaks through
        for s in (1, -1):
            o.append(H([(s * .03, .095, .235), (s * .13, .115, .245), (s * .25, .10, .17), (s * .32, .13, .06)], [.045, .062, .05, .012], [.035, .045, .040, .01], STONE2, 7, (0, 0, 1)))
            o.append(L([(s * .14, .20, -.05), (s * .21, .31, -.09), (s * .30, .41, -.19), (s * .33, .53, -.24)], [.070, .058, .038, .007], STONE2, 8)); o += [ring((s * (.185 + .045 * i), .265 + .065 * i, -.075 - .045 * i), .058 - .009 * i, .010, STONE3, "y", 8, 4) for i in range(3)]
            o.append(leaf((s * .25, .04, -.02), (s, .32, -.35), (0, .1, 1), .34, .20, STONE, 0, 8)); o.append(leaf((s * .27, .045, .004), (s, .32, -.35), (0, .1, 1), .24, .11, STONE2, 0, 6))
            o.append(L([(s * .10, -.13, .43), (s * .105, -.20, .46), (s * .10, -.27, .455)], [.024, .021, .004], BONE, 6)); o.append(B((s * .055, -.045, .46), .024, INK, 6, 5)); o.append(L([(s * .12, -.065, .36), (s * .17, -.03, .28), (s * .20, -.04, .20)], [.012, .02, .008], STONE3, 5))
            o.append(B((s * .138, .022, .290), .056, INK, 9, 6, (1.05, .70, .9)))
        o += [B((.05, .262, -.05), .16, MOSS, 10, 6, (1.1, .32, 1.0)), B((-.14, .23, -.02), .08, MOSS, 8, 5, (1, .4, 1.1))]
        # A sparrow has the lease on the top of his head.
        o.append(lathe((.05, .285, -.05), [(.06, 0), (.10, .02), (.105, .055), (.075, .06), (.05, .03)], lambda r, c: STRAW if (r + c) % 2 else STRAW2, 10)); o += [H([(.03, .345, -.10), (.045, .35, -.06), (.055, .375, -.02), (.058, .41, .01), (.058, .435, .015)], [.012, .035, .042, .034, .014], [.012, .030, .038, .032, .014], TWEED, 8), leaf((.03, .35, -.09), (-.1, .35, -1), (0, 1, .2), .09, .04, OWL2), L([(.058, .415, .04), (.058, .41, .070)], [.010, .002], EMBER, 5)] + [B((.058 + s * .024, .422, .030), .007, INK, 5, 4) for s in (1, -1)]
        out("gary_head", o)

    if "cock" in want:
        o = [lathe((0, 0, 0), [(.27, 0), (.29, .03), (.25, .07), (.13, .10), (.055, .16), (.042, .30)], IRON, 12), L([(0, .2, 0), (0, 1.0, 0), (0, 1.70, 0)], [.040, .034, .026], IRON, 8), B((0, 1.0, 0), .085, BRASS, 12, 8), ring((0, .90, 0), .045, .016, BRASS, "y", 10), ring((0, 1.09, 0), .040, .014, BRASS, "y", 10), ring((0, 1.62, 0), .036, .014, BRASS, "y", 10)]
        for i in range(4):         # a smith's scrolls
            a = pi / 4 + i * pi / 2; f = lambda r, y: (sin(a) * r, y, cos(a) * r)
            o.append(L([f(.20, .07), f(.25, .20), f(.19, .34), f(.09, .44), f(.045, .56)], [.016, .017, .016, .015, .012], IRON2, 5)); o.append(L([f(.10 + .055 * cos(t), .27 + .055 * sin(t)) if t > .3 else f(.16, .30) for t in (0, 1, 2.2, 3.4, 4.6, 5.6)], [.013, .013, .012, .011, .010, .010], IRON2, 5))
        out("cock_n", o)
        o = [ring((0, 0, 0), .058, .018, IRON2, "y", 10)]
        for i in range(4):
            a = i * pi / 2; f = lambda r, y, w=0.0: (sin(a) * r + cos(a) * w, y, -cos(a) * r + sin(a) * w)
            m = RED if i == 0 else BRASS
            o.append(L([f(.05, 0), f(.46, 0)], .015, IRON, 5))
            if i == 0: o += [H([f(.44, 0), f(.47, 0), f(.64, 0)], [.02, .085, .006], [.016, .018, .006], m, 6, f(0, 0, 1)), L([f(.40, 0), f(.45, 0)], .024, m, 6)]
            else: o += [ring(f(.52, 0), .055, .016, m, "z" if i == 2 else "x", 12), B(f(.52, 0), .022, m, 6, 5)]
        out("cock_card", o)
        o = [L([(0, 0, -.52), (0, 0, .62)], .020, IRON, 6), H([(0, 0, .58), (0, 0, .61), (0, 0, .84)], [.03, .085, .006], [.016, .018, .006], IRON2, 6, (0, 1, 0)), B((0, 0, 0), .045, BRASS2, 8, 6)]
        o += [leaf((0, .0, -.40), (0, s * .40, -1), (1, 0, 0), .26, .11, IRON2) for s in (1, -1)]
        BD = [(0, .30, -.27), (0, .26, -.20), (0, .215, -.06), (0, .22, .08), (0, .30, .18), (0, .43, .225), (0, .53, .235), (0, .60, .24)]
        o.append(H(BD, [.03, .072, .105, .112, .095, .072, .062, .055], [.03, .090, .135, .140, .120, .092, .075, .062], BRASS, 12))
        for i in range(7):         # hammered neck feathers
            for s in (1, -1): y = .55 - .045 * i; o.append(leaf((s * (.050 + .008 * i), y, .235 - .02 * (i % 2) - .005 * i), (s * .20, -1, -.35 + .22 * (i % 2)), (s, .2, 0), .15, .062, BRASS2 if i % 2 else BRASS, .1))
        for i, (a, ln, m) in enumerate(((12, .52, BRASS2), (30, .60, BRASS), (48, .62, BRASS2), (66, .56, BRASS), (84, .46, BRASS2), (102, .34, BRASS))):     # the sickles of his tail
            x = (-1) ** i * .012; a = R(a); d = V((0, cos(a), -sin(a))); u = V((0, -sin(a) * .9, -cos(a))); b = V((x, .28, -.20))
            o.append(H([b, b + d * ln * .35 + u * -.01, b + d * ln * .75 + u * .05, b + d * ln * .98 + u * .16, b + d * ln * .97 + u * .27], [.012, .014, .013, .011, .005], [.022, .050, .058, .042, .008], m, 7))
        for s in (1, -1):
            o.append(H([(s * .095, .30, .12), (s * .122, .27, .02), (s * .110, .25, -.10), (s * .07, .25, -.21)], [.03, .085, .075, .012], [.016, .020, .018, .008], BRASS2, 8, (0, 1, 0))); o += [leaf((s * (.128 - .004 * i), .25 + .03 * i, .0 - .02 * i), (-s * .12, -.12 + .12 * i, -1), (s, 0, 0), .20, .06, BRASS, .05) for i in range(3)]
            o.append(L([(s * .045, .11, .03), (s * .05, .03, .04)], [.032, .020], EMBER, 6)); o += [L([(s * .05, .025, .035), (s * .05 + (i - 1) * .02, .024, .09)], [.014, .006], EMBER, 5) for i in range(3)]
        o.append(B((0, .60, .255), .078, BRASS, 12, 8, (.82, 1, 1.05))); o.append(H([(0, .600, .315), (0, .595, .355), (0, .575, .395), (0, .555, .405)], [.030, .024, .012, .004], [.026, .020, .011, .003], EMBER, 7))
        for s in (1, -1): o.append(B((s * .020, .515, .318), .023, RED, 7, 5, (.7, 1.5, .8))); o += eye((s * .056, .612, .286), .019, (s, .0, .45), BONE, .6); o.append(L([(s * .030, .640, .325), (s * .066, .640, .285), (s * .070, .632, .245)], [.007, .011, .004], BRASS2, 4))
        cr = (0, .672, .245); o.append(lathe(cr, [(.050, 0), (.062, .003), (.064, .028), (.054, .030), (.050, .012)], GOLD, 10))
        for i in range(5): a = 2 * pi * i / 5; q = V((sin(a) * .060, .69, .245 + cos(a) * .060)); o.append(L([q, q + V((sin(a) * .010, .045, cos(a) * .010))], [.020, .008], GOLD, 5)); o.append(B(q + V((sin(a) * .011, .055, cos(a) * .011)), .011, RED if i % 2 else BONE, 6, 4))
        # The robe of state, in tin, painted: red with a white edge.
        cp = lambda u, v, k: g((sin(u) * (.085 + .085 * v + k) , .485 - .27 * v - .02 * abs(sin(u * 3)) * v, .175 - .05 * v - cos(u) * (.055 + .20 * v + k)))
        us = [R(-100 + 20 * i) for i in range(11)]
        o.append(loft([[cp(u, v, .012) for u in us] + [cp(u, v, -.004) for u in reversed(us)] for v in (0, .3, .65, 1)], RED)); o.append(limb([cp(u, 1.0, .004) for u in us], [.017] * 11, BONE, 5)); o.append(limb([cp(u, .02, .006) for u in us], [.020] * 11, BONE, 5))
        o += [limb([cp(u, 1.0, .018), cp(u, .95, .022)], [.007, .004], INK, 4) for u in us[1::2]]; o.append(B((0, .455, .325), .020, GOLD, 7, 5)); o.append(L([(-.09, .47, .20), (-.05, .455, .30), (0, .452, .322), (.05, .455, .30), (.09, .47, .20)], .008, GOLD, 4))
        out("cock_spin", o)

    if "geoff" in want:
        # He stands on the one leg (x .06); the body leans back, and the waistcoat was his father's.
        o = [L([(.06, .80, 0), (.065, .44, .0), (.06, .42, .005), (.06, .03, 0)], [.024, .020, .026, .018], EMBER, 7), B((.063, .43, .003), .030, EMBER, 8, 6)]
        o += [L([(.06, .02, 0), (.06 + sin(a) * .07, .026, cos(a) * .07), (.06 + sin(a) * .155, .010, cos(a) * .155)], [.020, .015, .008], EMBER, 5) for a in (0, .75, -.75, pi)]
        o.append(L([(-.07, .82, .02), (-.09, .66, .12), (-.085, .64, .115), (-.07, .58, -.04), (-.07, .54, -.07)], [.024, .018, .024, .016, .014], EMBER, 6)); o += [L([(-.07, .55, -.065), (-.07 + x, .49, -.10), (-.07 + x * 1.2, .43, -.085)], [.014, .012, .007], EMBER, 5) for x in (-.045, 0, .045)]
        P = [(0, .80, -.37), (0, .83, -.30), (0, .88, -.16), (0, .93, .0), (0, 1.0, .14), (0, 1.07, .25), (0, 1.12, .31)]
        o.append(H(P, [.03, .10, .155, .17, .155, .105, .055], [.025, .10, .165, .19, .17, .115, .055], HERON, 14))
        for s in (1, -1):
            o.append(H([(s * .13, 1.05, .18), (s * .175, 1.0, .06), (s * .185, .92, -.12), (s * .14, .83, -.32), (s * .06, .76, -.48)], [.04, .11, .13, .085, .012], [.02, .032, .034, .026, .010], HERON2, 8, (0, 1, .3)))
            for row, (dy, m, ln) in enumerate(((-.06, INK, .30), (.0, HERON2, .26), (.055, HERON, .22))): o += [leaf((s * (.200 + .006 * row), .95 + dy - .03 * i, .04 - .10 * i), (-s * (.06 + .10 * i), -.42, -1), (s, .1, 0), ln, .085, m, .04) for i in range(3)]
        o += [leaf(((i - 1) * .04, .84, -.32), ((i - 1) * .10, -.55, -1), (0, 1, -.4), .24, .09, INK if i == 1 else HERON2) for i in range(3)]
        for i in range(7): u = (i - 3) * .16; o.append(leaf((sin(u) * .11, 1.08 - .015 * (i % 2), .27 + .05 * cos(u)), (sin(u) * .5, -1, .10 + .25 * (i % 2)), (0, .2, 1), .17 - .02 * abs(i - 3), .05, BONE if i % 2 else BONE2, .15))     # long breast plumes
        # A strap across him for the creel, and three flies he tied himself.
        o.append(L([(-.09, 1.10, .22), (-.02, 1.06, .335), (.09, .96, .275), (.185, .86, .10)], [.018] * 4, TWEED, 5, .5))
        for x, y, z, m in ((-.055, 1.082, .30, RED), (.02, 1.03, .345, GOLD), (.085, .972, .30, NAVY)): o += [B((x, y, z), .018, m, 6, 5), leaf((x, y, z), (.5, .7, .5), (0, 0, 1), .055, .024, BONE)]
        # The rod: from under his wing to where the line's node hangs (.486, 2.17, 2.825).
        a, b = V((.2, .95, .1)), V((.486, 2.17, 2.825)); at = lambda t, dy=0: a.lerp(b, t) + V((0, dy, 0))
        o += [L([at(-.10), at(.12)], [.026, .022], WOOD2, 7), L([at(.10), at(.4, .015), at(.75, .02), at(1)], [.015, .013, .010, .008], WOOD, 6)] + [L([at(t - .006), at(t + .006)], [r_, r_], m, 7) for t, r_, m in ((-.10, .032, BRASS), (.12, .026, RED), (.4, .020, RED), (.75, .017, RED))]
        o += [L([at(.05) + V((-.03, -.05, 0)), at(.05) + V((.03, -.05, 0))], [.055, .055], BRASS, 12), L([at(.05) + V((.03, -.05, 0)), at(.05) + V((.055, -.05, 0)), at(.05) + V((.055, -.10, .02))], .009, IRON2, 4), B(at(.05) + V((.062, -.10, .02)), .014, WOOD2, 6, 5), L([at(.05), at(.05, -.05)], .014, BRASS2, 5)]
        o.append(L([(s_, .93, .11) for s_ in (.15, .24)], [.05, .035], HERON2, 7))
        # The creel, and the one that did not get away.
        c = (-.34, 0, -.06)
        o += [lathe(c, [(.13, 0), (.165, .03), (.175, .12), (.15, .20), (.14, .22)], lambda r, c: WOOD2 if r in (0, 2) else STRAW, 14), lathe((c[0], .215, c[2]), [(.155, 0), (.165, .015), (.13, .04), (.02, .055)], STRAW, 14), ring((c[0], .10, c[2]), .178, .010, TWEED, "y", 14, 4), L([(c[0], .23, c[2] + .12), (c[0], .19, c[2] + .17), (c[0], .12, c[2] + .19)], [.018] * 3, TWEED, 5, .5)]
        o += [H([(c[0] + .10, .20, c[2] + .06), (c[0] + .17, .26, c[2] + .10), (c[0] + .21, .33, c[2] + .12)], [.03, .034, .014], [.02, .022, .010], HERON, 7), leaf((c[0] + .205, .32, c[2] + .118), (.9, .8, .1), (0, 0, 1), .10, .05, HERON2), leaf((c[0] + .205, .32, c[2] + .118), (-.3, 1, .1), (0, 0, 1), .10, .05, HERON2)]
        out("geoff_n", o)
        o = [L([(0, -.03, -.01), (0, .07, .055), (0, .20, .085), (0, .33, .055), (0, .45, .015), (0, .57, .010), (0, .66, .035), (0, .71, .065)], [.082, .070, .056, .048, .045, .045, .047, .050], BONE, 10)]
        o += [L([(s * .022, .15 + .10 * i, .128 - .035 * i), (s * .022, .20 + .10 * i, .112 - .035 * i)], [.012, .008], INK, 4) for s in (1, -1) for i in range(4)]
        # A muffler. It is cold up here and he has been here some time.
        o += [ring((0, .30, .062), .066, .030, RED2, "y", 12, 6), ring((0, .345, .050), .060, .026, RED2, "y", 12, 6), L([(.035, .30, .11), (.06, .20, .16), (.055, .08, .17)], [.030, .036, .036], RED2, 6, .4), L([(.056, .10, .172), (.055, .075, .172)], .039, BONE, 6, .42)]
        out("geoff_neck", o)
        o = [H([(0, .005, -.13), (0, .012, -.09), (0, .012, -.01), (0, .0, .075), (0, -.008, .13)], [.02, .062, .078, .058, .034], [.02, .060, .074, .054, .030], BONE, 12)]
        o += [H([(0, .004, .10), (0, .002, .20), (0, -.012, .38), (0, -.030, .52)], [.036, .028, .018, .005], [.018, .015, .011, .005], EMBER, 7), H([(0, -.018, .10), (0, -.022, .20), (0, -.030, .36), (0, -.036, .49)], [.030, .023, .014, .005], [.012, .011, .008, .005], BRASS2, 6)]
        for s in (1, -1):
            o.append(H([(s * .050, .040, .09), (s * .076, .044, .01), (s * .066, .035, -.08), (s * .035, .02, -.15), (s * .03, -.03, -.27), (s * .03, -.09, -.36)], [.010, .024, .026, .020, .014, .006], [.008, .012, .014, .012, .010, .005], INK, 6, (0, 1, 0)))
            o += eye((s * .060, .018, .066), .020, (s, 0, .5), GOLD, .55); o.append(L([(s * .045, .035, .098), (s * .073, .036, .066), (s * .078, .028, .035)], [.006, .010, .005], BONE2, 4))
        cap = lambda k: [(.108 * k, 0), (.128 * k, .018), (.122 * k, .045), (.075 * k, .066), (.01, .072)]
        o.append(loft([[g((sin(2 * pi * j / 16) * r_ * 1.02, .062 + h + (.012 * cos(2 * pi * j / 16) * (h > .03)), -.02 + cos(2 * pi * j / 16) * r_ * 1.12)) for j in range(16)] for r_, h in cap(1)], TWEED)); o.append(H([(0, .070, .06), (0, .066, .13), (0, .056, .175)], [.095, .085, .045], [.012, .012, .008], TWEED, 10)); o += [B((0, .137, -.02), .014, TWEED, 6, 4), B((-.085, .092, .062), .013, RED, 5, 4), leaf((-.092, .094, .055), (-.10, .35, -1), (-1, .1, 0), .10, .04, BONE)]
        out("geoff_head", o)

    if "whistle" in want:
        ring4 = lambda w, d, r_, n=4: [(sx * (w - r_ + r_ * cos(a)), sz * (d - r_ + r_ * sin(a))) for sx, sz, q in ((1, 1, 0), (-1, 1, 1), (-1, -1, 0), (1, -1, 1)) for a in ([R(90 * i / (n - 1)) for i in range(n)] if not q else [R(90 - 90 * i / (n - 1)) for i in range(n)])]
        tb = lambda w, d, y0, y1, m, r_=.10: loft([[g((x, y, z)) for x, z in ring4(w * k, d * k, r_)] for y, k in ((y0, .97), ((y0 + y1) / 2, 1), (y1, .985))], m)
        o = [tb(.75, .475, .265, .335, WOOD), tb(.68, .41, .20, .27, TIMBER, .06)]
        for sx in (1, -1):
            for sz in (1, -1): o.append(L([(sx * .60, .22, sz * .34), (sx * .67, .17, sz * .39), (sx * .66, .07, sz * .385), (sx * .72, .0, sz * .42)], [.055, .050, .032, .036], TIMBER, 7))
        # A cloth with a white edge, one corner over the front; the brazier on it.
        o += [tb(.37, .33, .334, .346, BONE, .05), tb(.345, .305, .335, .352, RED2, .05), loft([[g((x, y, z + dz)) for x in (-w, 0, w)] + [g((x, y, z + dz - .010)) for x in (w, 0, -w)] for y, z, w, dz in ((.350, .33, .22, 0), (.340, .487, .21, 0), (.25, .492, .12, 0), (.15, .490, .015, 0))], RED2)]
        o.append(lathe((0, .35, 0), [(.20, 0), (.27, .01), (.285, .055), (.255, .075), (.215, .070), (.20, .03), (.02, .03)], IRON2, 18)); o += [L([(sin(a) * .24, .40, cos(a) * .24), (sin(a) * .20, .455, cos(a) * .20)], [.026, .020], IRON2, 6) for a in (.5, 2.6, 4.7)]
        o += [B((sin(i * 2.4) * .045 * (i % 5), .392, cos(i * 2.4) * .045 * (i % 5)), .035, INK, 6, 4, (1.2, .7, 1)) for i in range(11)]
        # Dango for whoever sits down, a caddy, and a scoop.
        o.append(lathe((.52, .335, .24), [(.05, 0), (.12, .012), (.13, .024), (.115, .026), (.03, .014)], BONE, 14))
        for k in range(3): z = .19 + .05 * k; o += [L([(.40, .375, z), (.64, .375, z)], .006, WOOD2, 4)] + [B((.45 + .055 * i, .378, z), .027, (PINK, BONE, MOSS)[i], 8, 6) for i in range(3)]
        o += [lathe((.55, .335, -.26), [(.06, 0), (.075, .01), (.075, .10), (.078, .10), (.078, .135), (.06, .145), (.015, .150)], lambda r, c: BRASS if r >= 2 else NAVY, 12), B((.55, .492, -.26), .015, BRASS, 6, 4), L([(.28, .345, -.36), (.36, .350, -.37), (.42, .352, -.375)], [.010, .010, .022], WOOD2, 5, .6)]
        out("whistle_n", o)
        PR = [(.14, -.265), (.20, -.255), (.275, -.17), (.318, -.04), (.312, .06), (.265, .16), (.185, .225), (.155, .232)]
        o = [lathe((0, 0, 0), PR, IRON2, 22)]; rad = lambda y: lerpt([(h, r_) for r_, h in PR], y)[0]
        for row, y in enumerate((-.17, -.115, -.06, -.005, .05, .105)):       # hobnails, all round but her face
            for i in range(22): a = 2 * pi * (i + .5 * (row % 2)) / 22; d = abs((a + pi) % (2 * pi) - pi); o += [B((sin(a) * rad(y), y, cos(a) * rad(y)), .016, IRON, 5, 3)] if d > .85 else []
        o += [ring((0, .19, 0), rad(.19) + .004, .012, IRON, "y", 18, 4), L([(.27, .0, 0), (.37, .05, 0), (.42, .16, 0), (.475, .235, 0)], [.085, .062, .040, .034], IRON2, 9), L([(.462, .222, 0), (.490, .252, 0)], [.042, .040], IRON, 9), B((.488, .250, 0), .028, INK, 7, 5)]
        for s in (1, -1): o += [L([(0, .17, s * .22), (0, .235, s * .245)], [.034, .028], IRON2, 6), B((0, .24, s * .245), .036, IRON, 8, 6)]
        hp = [(0, .245 + .285 * sin(a), cos(a) * .245) for a in [pi * i / 14 for i in range(15)]]; o += [L(hp, [.018] * 15, IRON, 6), L(hp[4:11], [.032] * 7, STRAW, 7)] + [L([hp[i], V(hp[i]).lerp(V(hp[i + 1]), .3)], .037, STRAW2, 7) for i in range(4, 10)]
        for s in (1, -1): o += [B((0, .49, s * .155), .022, RED, 6, 5), leaf((0, .49, s * .155), (.8, .6, 0), (0, 0, s), .10, .055, RED), leaf((0, .49, s * .155), (-.8, .6, 0), (0, 0, s), .10, .055, RED)] if s > 0 else []
        for s in (1, -1):
            f = lambda a, y, k=0: (sin(s * a) * (rad(y) + k), y, cos(a) * (rad(y) + k))
            o += [B(f(.40, .055), .060, BONE, 12, 8, (.95, 1.12, .55)), B(f(.37, .048, .024), .032, INK, 9, 6, (.95, 1.2, .6)), B(f(.40, .072, .042), .011, BONE, 5, 4), B(f(.72, -.045), .044, PINK, 9, 6, (1, .62, .5)), L([f(.20, .115, .012), f(.40, .142, .014), f(.60, .115, .010)], [.007, .014, .006], IRON, 5)]
            o += [L([f(.56 + .06 * i, .098 - .03 * i, .008), f(.68 + .06 * i, .125 - .035 * i, .022)], [.008, .004], INK, 4) for i in range(2)]
        f = lambda a, y, k=0: (sin(a) * (rad(y) + k), y, cos(a) * (rad(y) + k)); o.append(L([f(-.24, -.045, .004), f(-.13, -.080, .006), f(0, -.092, .007), f(.13, -.080, .006), f(.24, -.045, .004)], [.007, .012, .013, .012, .007], RED, 5))
        out("whistle_pot", o)
        o = [lathe((0, 0, 0), [(.155, -.03), (.178, -.018), (.182, .004), (.13, .032), (.05, .046), (.02, .047)], IRON2, 18), ring((0, .012, 0), .165, .010, IRON, "y", 18, 4), lathe((0, .045, 0), [(.020, 0), (.022, .012), (.046, .030), (.044, .052), (.012, .066)], BRASS, 10)]
        out("whistle_lid", o)
        o = [lathe((0, 0, 0), [(.030, 0), (.036, .008), (.050, .020), (.058, .055), (.059, .080), (.050, .080), (.047, .062), (.01, .060)], lambda r, c: TEA if r >= 6 else BONE, 12), ring((0, .040, 0), .055, .006, NAVY, "y", 12, 4)]
        out("whistle_cup", o)

    if "daisy" in want:
        o = [lathe((-.75, 0, .5), [(.09, 0), (.125, .02), (.15, .11), (.125, .22), (.088, .28), (.10, .335), (.112, .345), (.095, .345), (.078, .30), (.01, .295)], lambda r, c: BONE2 if r < 1 else BONE, 16), ring((-.75, .235, .5), .118, .010, NAVY, "y", 16, 4), ring((-.75, .06, .5), .140, .010, NAVY, "y", 16, 4), L([(-.84, .30, .5), (-.93, .30, .5), (-.945, .20, .5), (-.89, .11, .5)], [.020, .022, .020, .018], BONE, 6), H([(-.66, .325, .5), (-.61, .345, .5), (-.60, .350, .5)], [.05, .025, .01], [.02, .014, .008], BONE, 7, (0, 0, 1))]
        for x, z in ((-.62, .78), (-.98, .22), (.70, .86), (.86, -.52), (-.76, -.74)):     # her namesakes
            for i in range(3): o.append(leaf((x + .03 * (i - 1), 0, z), ((i - 1) * .6, 1, .3 * (i % 2)), (0, .2, 1), .13, .035, MOSS, .2))
            o.append(L([(x, 0, z), (x + .01, .15, z)], .007, MOSS, 4)); o.append(B((x + .01, .155, z), .018, GOLD, 6, 4, (1, .6, 1))); o += [leaf((x + .01 + cos(a) * .01, .155, z + sin(a) * .01), (cos(a), .15, sin(a)), (0, 1, 0), .052, .030, BONE, 0, 4) for a in [2 * pi * i / 7 for i in range(7)]]
        out("daisy_n", o)
        P = [(0, .02, -.86), (0, .03, -.78), (0, .02, -.55), (0, -.03, -.18), (0, -.03, .20), (0, .02, .52), (0, .10, .74), (0, .24, .86), (0, .36, .93)]
        WD, TH = [.12, .30, .43, .50, .485, .40, .29, .215, .17], [.12, .28, .375, .385, .38, .37, .32, .235, .19]
        o = [H(P, WD, TH, BONE, 18), L([(0, .345, -.76), (0, .372, -.40), (0, .345, .0), (0, .37, .35), (0, .40, .62)], [.03, .055, .05, .055, .03], BONE, 6)]
        for x, y, z, r_, k in ((.40, .12, .30, .25, (.55, .95, 1.25)), (-.41, .10, -.22, .26, (.50, .85, 1.4)), (.14, .33, -.42, .22, (1.35, .42, 1.2)), (-.20, .33, .42, .19, (1.2, .42, 1.1)), (.42, -.02, -.52, .20, (.5, 1, 1.1)), (-.30, .10, .66, .15, (.6, 1.1, .9)), (.44, -.04, .12, .17, (.5, .9, 1.2)), (.36, .20, .46, .13, (.7, .8, 1.1)), (-.45, -.06, -.02, .16, (.5, .8, 1.1)), (-.36, .22, -.46, .15, (.8, .7, 1)), (.0, .36, -.24, .13, (1.2, .4, 1)), (-.34, .22, .28, .13, (.8, .7, 1.1)), (.36, .14, -.62, .13, (.7, .9, .9))): o.append(B((x, y, z), r_, INK, 12, 8, k))
        for s in (1, -1):
            o += [H([(s * .27, -.10, .50), (s * .33, -.25, .66), (s * .33, -.33, .86), (s * .30, -.345, 1.02)], [.13, .13, .085, .065], [.13, .12, .075, .060], BONE, 9), H([(s * .30, -.345, 1.0), (s * .295, -.35, 1.10), (s * .29, -.375, 1.19)], [.075, .085, .06], [.062, .062, .035], INK, 8)]
            o += [H([(s * .34, .06, -.66), (s * .45, -.12, -.50), (s * .47, -.24, -.24), (s * .40, -.30, -.06)], [.10, .20, .17, .08], [.14, .22, .16, .08], BONE, 9), H([(s * .42, -.33, -.10), (s * .50, -.35, -.28), (s * .50, -.355, -.46)], [.07, .062, .055], [.065, .058, .055], BONE, 8), H([(s * .50, -.355, -.44), (s * .505, -.36, -.54), (s * .50, -.385, -.62)], [.066, .074, .05], [.056, .056, .03], INK, 8)]
        o += [B((.27, -.30, -.12), .17, PINK, 10, 7, (1.1, .7, 1.1))] + [L([(.36 + .02 * i, -.32, -.20 + .11 * i), (.43 + .02 * i, -.36, -.20 + .11 * i)], [.026, .018], PINK, 6) for i in range(2)]
        # First prize, fourteen years running; and a straw rope with a bell, since the Cow is somebody's holy hill.
        rg = [V((sin(a) * .275, .165 - cos(a) * .242, .80 + cos(a) * .200)) for a in [2 * pi * i / 18 for i in range(19)]]
        o.append(L(rg, [.036] * 19, STRAW, 6)); o += [L([p + V((0, .03, 0)), p + V((0, -.03, 0))], .040, STRAW2, 6) for p in rg[1:-1:3]]
        ro = V((0, .10, 1.055)); o += [leaf(ro + V((cos(a) * .03, sin(a) * .03, 0)), (cos(a), sin(a), -.12), (cos(a) * .2, sin(a) * .2, 1), .085, .062, RED) for a in [2 * pi * i / 12 for i in range(12)]] + [L([ro + V((0, 0, .0)), ro + V((0, 0, .022))], [.055, .048], GOLD, 12), L([ro + V((-.020, .018, .026)), ro + V((.002, .026, .027)), ro + V((.002, -.026, .027))], .007, RED2, 4)] + [H([ro + V((s * .02, -.03, -.01)), ro + V((s * .05, -.12, .005)), ro + V((s * .075, -.21, .01))], [.03, .034, .036], [.010, .010, .008], RED, 6) for s in (1, -1)]
        o += [lathe((-.14, -.095, .985), [(.055, 0), (.050, .03), (.040, .07), (.018, .09)], BRASS, 10), B((-.14, -.10, .985), .018, IRON, 6, 4)]
        out("daisy_body", o)
        o = [H([(0, .10, -.20), (0, .10, -.10), (0, .06, .06), (0, -.03, .20), (0, -.10, .30), (0, -.115, .40), (0, -.115, .445)], [.13, .205, .215, .165, .150, .165, .11], [.12, .195, .20, .15, .125, .115, .075], lambda r, c: PINK if r >= 5 else BONE, 14)]
        o += [B((.125, .125, .03), .135, INK, 10, 7, (.8, 1, 1.25)), B((0, .27, .0), .105, BONE, 10, 6, (1.1, .65, 1)), L([(0, .28, .03), (.03, .25, .12), (0, .19, .19)], [.06, .05, .008], BONE, 6), L([(-.05, .29, .02), (-.06, .24, .13)], [.045, .008], BONE, 5), L([(-.075, -.155, .435), (0, -.17, .452), (.075, -.155, .435)], [.006, .008, .006], INK, 4)]
        for s in (1, -1):
            o += [B((s * .068, -.085, .438), .024, INK, 7, 5, (.8, 1.2, .6)), L([(s * .13, .23, -.05), (s * .23, .27, -.05), (s * .29, .35, -.02), (s * .28, .42, .0)], [.046, .038, .026, .008], HORN, 8), L([(s * .265, .385, -.008), (s * .28, .428, .002)], [.021, .006], HORN2, 7)]
            m = INK if s > 0 else BONE; o += [leaf((s * .17, .13, -.09), (s, -.10, -.15), (0, .25, 1), .29, .17, m, .15, 8), leaf((s * .20, .122, -.075), (s, -.10, -.15), (0, .25, 1), .20, .10, PINK, .15, 6)]
            o += eye((s * .158, .085, .165), .050, (s * .55, 0, .85), BONE, .62); o.append(H([(s * .11, .125, .20), (s * .165, .132, .195), (s * .205, .11, .135)], [.012, .030, .010], [.010, .018, .008], INK if s > 0 else BONE2, 6, (0, .6, .8))); o += [L([(s * (.155 + .025 * i), .125 - .012 * i, .205 - .02 * i), (s * (.185 + .032 * i), .155 - .015 * i, .225 - .02 * i)], [.008, .004], INK, 4) for i in range(2)]
        c = V((-.17, .24, -.02)); o += [leaf(c + V((cos(a) * .012, sin(a) * .012, 0)), (cos(a), sin(a), .15), (-.3, .1, 1), .070, .036, BONE) for a in [2 * pi * i / 8 for i in range(8)]] + [B(c + V((0, 0, .012)), .024, GOLD, 8, 5, (1, 1, .7))]
        out("daisy_head", o)
        o = [H([(0, .035, -.10), (0, .02, .02), (0, .012, .10), (0, .015, .145)], [.09, .135, .13, .07], [.05, .055, .045, .025], PINK, 10), L([(.05, .035, .12), (.12, .05, .17), (.21, .03, .20), (.26, .06, .21)], .007, MOSS, 4), leaf((.25, .055, .208), (.6, .7, .1), (0, 0, 1), .06, .035, GOLD), leaf((.25, .055, .208), (.9, -.1, .1), (0, 0, 1), .06, .035, GOLD)]
        out("daisy_jaw", o)
        o = [L([(0, .06, .10), (0, .02, -.03), (0, -.14, -.08), (0, -.32, -.10), (0, -.40, -.13)], [.05, .042, .030, .024, .020], BONE, 7), H([(0, -.36, -.12), (0, -.44, -.145), (0, -.53, -.18), (0, -.585, -.23)], [.025, .058, .048, .008], [.025, .050, .040, .008], INK, 8)]
        out("daisy_tail", o)

    if "billy" in want:
        o = [L([(.62, .025, -.42), (.90, .03, .20), (1.18, .025, .82)], [.016, .020, .014], WOOD2, 7), L([(1.165, .026, .79), (1.20, .024, .865)], [.024, .010], RED, 6), L([(.62, .025, -.42), (.605, .025, -.455)], [.026, .024], IRON2, 6)]
        for i in range(4): o.append(ring((-.95 + .012 * (i % 2), .035 + .055 * i, -.2), .195 - .012 * i, .032, RED if i % 2 == 0 else RED2, "y", 18, 6))
        o += [L([(-.95 + sin(a) * .165, .235, -.2 + cos(a) * .165), (-.95 + sin(a) * .235, .13, -.2 + cos(a) * .235), (-.95 + sin(a) * .22, .02, -.2 + cos(a) * .22)], .018, INK, 5) for a in (.7, 2.8, 4.9)]; o.append(L([(-.78, .20, -.10), (-.68, .10, .02), (-.62, .02, .12), (-.70, .02, .22)], [.024, .024, .024, .020], RED, 5))   # its shop band, still on
        o += [loft([[g((.3 + x, y, 1.0 + z)) for x, z in ((-.13, -.10), (.13, -.10), (-.03, .13))] for y in (y0, y1)], m) for y0, y1, m in ((.012, .036, BREAD), (.058, .084, BREAD))]; o += [loft([[g((.3 + x * k, y, 1.0 + z * k)) for x, z in ((-.13, -.10), (.0, -.125), (.13, -.10), (.06, .035), (-.03, .13), (-.095, .01))] for y, k in ((.034, 1.0), (.047, 1.12), (.060, 1.0))], MOSS), loft([[g((.3 + .02 * w + (x) * .9, y, 1.0 + z * .9)) for x, z in ((-.13, -.10), (.13, -.10), (-.03, .13))] for y, w in ((.044, 0), (.057, 0))], GOLD)]
        o.append(loft([[g((.3 + x, y, 1.0 + z)) for x, z in ((-.24, -.17), (.20, -.20), (.24, .14), (-.18, .20))] for y in (0, .010)], BONE)); o += [lathe((-.55, 0, .82), [(.05, 0), (.058, .01), (.058, .17), (.035, .20), (.035, .205), (.042, .205), (.042, .25), (.01, .255)], lambda r, c: BRASS if r >= 5 else NAVY, 10), ring((-.55, .10, .82), .060, .008, BRASS, "y", 10, 4)]
        out("billy_n", o)
        P = [(0, .03, -.55), (0, .02, -.48), (0, -.01, -.30), (0, -.03, .0), (0, -.01, .26), (0, .03, .42), (0, .07, .54)]
        o = [H(P, [.08, .20, .29, .315, .285, .20, .135], [.06, .13, .17, .175, .17, .15, .12], GOAT, 14)]
        for row in range(6):      # a shaggy coat, laid back to front in locks
            z = -.46 + .165 * row; w, h, y0 = (lerpt([(p[2], a) for p, a in zip(P, q)], z)[0] for q in ([.08, .20, .29, .315, .285, .20, .135], [.06, .13, .17, .175, .17, .15, .12], [p[1] for p in P]))
            for i in range(9):
                a = R(-92 + 23 * i + (11 if row % 2 else 0)); o.append(leaf((sin(a) * w * .98, y0 + cos(a) * h * .98, z + .03), (sin(a) * .75, -abs(sin(a)) * .55 + .08, -1), (sin(a), cos(a), 0), .20, .10, GOAT if (i * 3 + row) % 4 else BONE2, .10))
        for s in (1, -1):         # every leg out as far as it goes
            for z, zz in ((.30, .40), (-.32, -.44)):
                kn = (s * .47, -.085, (z + zz) / 2); o += [L([(s * .20, -.03, z), kn, (s * .66, -.135, zz)], [.090, .052, .036], GOAT, 8), B(kn, .052, GOAT2, 8, 6)] + [leaf((s * (.27 + .06 * i), -.01 - .02 * i, z + .05 * (i % 2)), (s * .8, -.5, -.15), (0, 1, .3), .15, .07, GOAT if i % 2 else BONE2) for i in range(3)]
                o += [H([(s * .64, -.13, zz + d), (s * .70, -.145, zz + d * 1.3), (s * .765, -.175, zz + d * 1.5)], [.030, .032, .020], [.032, .038, .018], INK, 6, (0, 0, 1)) for d in (.024, -.024)]
        o += [H([(0, .06, -.50), (0, .15, -.57), (0, .23, -.60)], [.05, .06, .01], [.03, .035, .008], GOAT, 7)]
        for z in (-.10, .03):     # the rope, twice round him; it is tied to nothing
            w, h = .345, .205; o.append(L([(sin(a) * w, -.02 + cos(a) * h, z + .02 * sin(a)) for a in [2 * pi * i / 20 for i in range(21)]], [.024] * 21, RED, 6))
        o += [B((.10, .185, -.035), .045, RED, 8, 6), L([(.10, .19, -.035), (.19, .24, -.10), (.27, .16, -.15), (.23, .19, -.04), (.11, .19, -.03)], .018, RED, 5), L([(.10, .19, -.03), (.02, .22, .03), (-.05, .20, -.02), (.09, .19, -.05)], .018, RED, 5), L([(.10, .19, -.03), (.17, .20, .08), (.26, .13, .17)], [.018, .018, .016], RED2, 5)]
        out("billy_body", o)
        o = [H([(0, .02, -.16), (0, .03, -.08), (0, .02, .06), (0, -.02, .17), (0, -.05, .26), (0, -.06, .30)], [.09, .135, .135, .095, .078, .045], [.09, .135, .13, .088, .068, .04], lambda r, c: GOAT2 if r >= 3 else GOAT, 12), L([(-.045, -.075, .295), (0, -.090, .305), (.045, -.075, .295)], [.006, .009, .006], INK, 4)]
        o += [H([(0, -.08, .20), (0, -.16, .21), (0, -.25, .18), (0, -.285, .15)], [.030, .048, .032, .006], [.020, .032, .022, .006], BONE2, 7)] + [L([(0, -.062, .305), (s * .022, -.045, .300), (s * .030, -.03, .285)], [.006, .008, .004], INK, 4) for s in (1, -1)]
        for s in (1, -1):
            o += [leaf((s * .12, .01, -.05), (s, -.45, -.25), (0, .3, 1), .21, .085, GOAT, .2), leaf((s * .135, .005, -.040), (s, -.45, -.25), (0, .3, 1), .15, .050, PINK, .2)]
            o += [B((s * .098, .045, .125), .056, BONE, 11, 8), B((s * .118, .040, .172), .016, INK, 7, 5, (1.5, .75, .7))]      # as wide as they go
            hn = [(s * .055, .15, -.05), (s * .075, .25, -.09), (s * .10, .30, -.18), (s * .125, .29, -.28), (s * .145, .22, -.34)]; o.append(L(hn, [.040, .036, .030, .022, .008], HORN2, 8)); o += [L([V(hn[i]).lerp(V(hn[i + 1]), t), V(hn[i]).lerp(V(hn[i + 1]), t + .14)], [.041 - .005 * i] * 2, HORN, 8) for i in range(1, 3) for t in (.1, .6)]
            o.append(L([(s * .145, .055, .0), (s * .13, -.05, .06), (s * .05, -.125, .10), (0, -.135, .11)], .009, INK, 4))
        # The helmet: red lacquer in plates, a peak and a neck guard, a size too small.
        o.append(loft([[g((sin(2 * pi * j / 16) * a * (1.02 if j % 2 else .98), .075 + h - .0 * j, -.03 + cos(2 * pi * j / 16) * b * (1.02 if j % 2 else .98))) for j in range(16)] for a, b, h in ((.155, .170, -.01), (.168, .184, .0), (.162, .176, .05), (.125, .135, .105), (.055, .06, .135), (.01, .01, .138))], RED))
        o += [ring((0, .072, -.03), .170, .012, INK, "y", 18, 5, (1, 1.09)), H([(0, .085, .125), (0, .075, .185), (0, .060, .215)], [.13, .105, .05], [.012, .012, .007], RED2, 9), B((0, .213, -.03), .022, BRASS, 7, 5)]
        o += [loft([[g((sin(a) * (r_ + k), y, -.03 - cos(a) * (r_ * 1.05 + k))) for a, k in [(R(-70 + 20 * i), 0) for i in range(8)] + [(R(70 - 20 * i), -.012) for i in range(8)]] for y, r_ in ((y0, r0), (y0 - .045, r0 + .022))], m) for y0, r0, m in ((.070, .172, RED2), (.030, .190, RED))]
        out("billy_head", o)

    if "reg" in want:
        o = []
        for s in (1, -1): o += [L([(s * .55, 0, 1), (s * .55, .40, 1)], [.030, .022], TIMBER, 7), lathe((s * .55, 0, 1), [(.07, 0), (.06, .025), (.03, .04)], STONE2, 9), B((s * .55, .425, 1), .040, BRASS, 9, 7), ring((s * .55, .165, 1), .032, .014, RED2, "y", 9)]
        o.append(loft([[g((x, y + .012 * -(1 - (x / .55) ** 2), z)) for y, z in ((.140, .994), (.182, .994), (.182, 1.005), (.140, 1.005))] for x in [-.55 + .1 * i for i in range(12)]], RED))
        for s in (1, -1): o += [loft([[g((s * .55 + x, y, z)) for x, z in ((-.008, 1.0), (.0, 1.008), (.008, 1.0), (0, .992))] for y in (.44, .62)], TIMBER), loft([[g((s * (.555 + x), y + .01 * sin(x * 40), z)) for y, z in ((.53, .996), (.62, .996), (.62, 1.005), (.53, 1.005))] for x in (0, .05, .10, .15)], BONE if s > 0 else RED)]
        o += [lathe((.75, 0, 1.3), [(.05, 0), (.105, .02), (.12, .09), (.085, .155), (.045, .185), (.075, .225), (.06, .225), (.01, .20)], TWEED, 12), ring((.75, .186, 1.3), .048, .013, RED, "y", 12, 5)] + [L([(.75 + x, y, 1.3 + z), (.75 + x + .003, y + .010, 1.3 + z)], [.034, .034], GOLD, 9) for x, y, z in ((.15, .0, .06), (.165, .011, .055), (.10, 0, .15), (-.12, 0, .13), (.0, .205, .01))]
        for i in range(6): sd = -.5 if i % 2 == 0 else .5; o.append(loft([[g((sd + x + .012 * sin(i * 3 + z * 9), y, -.4 - i * .7 + z)) for x, z in ((-.024, -.15), (.022, -.14), (.028, .14), (-.020, .16))] for y in (0, .010)], BONE))
        # The spectators he turned up with.
        for x, z, h, m in ((-.78, .80, .085, RED2), (-.86, .92, .06, TWEED), (-.74, 1.0, .05, RED2)): o += [L([(x, 0, z), (x + .006, h, z)], [.022, .016], BONE2, 7), lathe((x + .006, h - .01, z), [(.030, 0), (.052, .004), (.045, .026), (.022, .044), (.004, .048)], m, 10)] + [B((x + .006 + cos(a) * .034, h + .020, z + sin(a) * .034), .008, BONE, 5, 4) for a in (.6, 2.2, 4.0)] + [B((x + .018 * k + .004, h * .55, z + .016), .006, INK, 4, 3) for k in (-.5, .5)]
        out("reg_n", o)
        ZB = [(0, .022, -.33), (0, .035, -.24), (0, .055, -.08), (0, .062, .10), (0, .075, .24), (0, .12, .33), (0, .19, .365), (0, .235, .365)]
        o = [H(ZB, [.012, .055, .095, .100, .088, .078, .074, .045], [.012, .030, .050, .058, .062, .070, .068, .040], SKIN, 12), H([(0, .010, -.35), (0, .012, -.1), (0, .012, .18), (0, .012, .34)], [.02, .115, .118, .06], [.010, .012, .012, .010], SKIN2, 10)]
        o += [B((s * (.085 + .01 * (i % 2)), .065 + .012 * (i % 2), .20 - .09 * i), .017, SKIN2, 5, 4) for s in (1, -1) for i in range(5)]
        # The shell: one tube wound in on itself, lacquered, with his stripe down the back.
        c = V((0, .315, -.075)); pts, rr = [], []
        for i in range(44):
            t = i / 43; a = -1.9 + t * 4.6 * pi; r_ = .150 * (1 - t) ** .85 + .004; pts.append(c + V((0, sin(a) * -r_, cos(a) * r_))); rr.append(.090 * (1 - t) ** .70 + .016)
        o.append(L(pts, rr, SHELL, 9)); o.append(L([(0, .11, .06), (0, .14, -.02), pts[0], pts[1]], [.05, .085, .09, .09], SHELL, 9))
        o += [L([pts[i], pts[i].lerp(pts[i + 1], .35)], rr[i] + .005, SHELL2, 9) for i in range(2, 21, 3)]
        st = [c + (p - c).normalized() * ((p - c).length + q + .002) for p, q in zip(pts[1:18], rr[1:18])]; o.append(L(st, [.020] * len(st), RED, 5, .6))
        for s in (1, -1):         # seven, of forty
            o += [L([(s * .070, .315, -.075), (s * .112, .315, -.075)], [.080, .076], BONE, 14), L([(s * .115, .355, -.075 - s * .034), (s * .116, .355, -.075 + s * -.034 + s * .068), (s * .116, .275, -.075 - s * .010)], [.011, .012, .011], INK, 4)]
        # His banner: a rider has one, so he has one.
        o += [L([(0, .40, -.20), (0, .56, -.235), (0, .76, -.275)], [.010, .008, .007], WOOD2, 5), L([(-.005, .75, -.272), (.13, .75, -.272)], .007, WOOD2, 4), loft([[g((x, y, -.272 + .012 * sin(y * 24) + d - (y - .75) * .2)) for x, d in ((.008, .005), (.125, .005), (.125, -.005), (.008, -.005))] for y in (.745, .69, .63, .575, .53)], RED), L([(.04, .70, -.250), (.095, .70, -.250), (.062, .60, -.232)], .008, BONE, 4), L([(.04, .70, -.274), (.095, .70, -.274), (.062, .60, -.258)], .008, BONE, 4)]
        o += [ring((0, .195, .362), .074, .013, RED, "y", 14, 5), L([(-.028, .125, .398), (0, .112, .402), (.028, .125, .398)], [.005, .007, .005], SHELL2, 4)]
        out("reg_body", o)
        o = []
        for s in (1, -1): o += [L([(s * .028, -.02, .015), (s * .045, .07, .025), (s * .066, .155, .045)], [.022, .014, .012], SKIN, 6), B((s * .068, .172, .048), .030, BONE, 9, 7), B((s * .066, .172, .073), .013, INK, 6, 5), L([(s * .040, .185, .068), (s * .068, .200, .070), (s * .095, .192, .055)], [.007, .012, .007], SKIN2, 5), L([(s * .022, -.05, .05), (s * .036, -.045, .085)], [.012, .010], SKIN, 5)]
        out("reg_stalks", o)



_oni_high()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
