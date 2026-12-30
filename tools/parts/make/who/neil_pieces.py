"""Neil the Seal (batch 17): modelled parts for the joints of game/scripts/neil_figure.gd, each with its joint at the origin.
Here x is the game's x, y its z (he faces -y) and z its y. The two colours that flash in a fight are n_hide and n_tell."""


def _oni_neil():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "body,chest,head,jaw,flipper,rope").split(",")
    HUES = {"n_hide": "69768F", "n_tell": "46506E", "n_belly": "B4B6B4", "n_ink": "0D0F1A", "n_red": "D23A2A", "n_pale": "EFE7D2", "n_rope": "D9A441", "n_rope2": "A87B32"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    HIDE, TELL, BELLY, INK, RED, PALE, ROPE, ROPE2 = HUES
    N = sg_builder("nl")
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

    def barnacles(at, n, spots):
        o = []
        a = n.orthogonal().normalized(); b = n.cross(a)
        for u, v, r in spots:
            p = at + a * u + b * v
            o.append(limb([p - n * r * .4, p + n * r * .9], [r, r * .62], PALE, 6))
            o.append(limb([p + n * r * .86, p + n * r * .95], [r * .36, r * .34], INK, 5))
        return o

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

    if "body" in want:
        # The great belly on the ground: fat that spreads where it lies, with rolls behind the chest and before the tail.
        TB = [(-.44, .50, .30, .30), (-.36, .52, .47, .46), (-.15, .54, .60, .56), (.15, .56, .64, .585), (.55, .55, .635, .575), (.95, .47, .55, .49), (1.35, .37, .41, .385), (1.75, .255, .275, .265), (2.05, .18, .17, .16), (2.22, .15, .11, .09)]
        ys = [-.44, -.36, -.22, -.06, .04, .112, .130, .24, .345, .363, .44, .60, .80, 1.00, 1.14, 1.24, 1.385, 1.403, 1.52, 1.62, 1.775, 1.791, 1.92, 2.06, 2.22]
        n = 20; rows = []
        for y in ys:
            c, rx, rz = lerpt(TB, y)
            fold = .055 * (bump(y, .24, .12) + bump(y, .02, .12)) - .030 * bump(y, .12, .04) - .022 * bump(y, .355, .04) + .030 * bump(y, 1.24, .13) - .020 * bump(y, 1.40, .07) + .018 * bump(y, 1.62, .11) - .014 * bump(y, 1.78, .06)
            ring = []
            for j in range(n):
                a = pi - spread((n // 2 - j) % n, n, 3, .98)
                up = max(0, cos(a)) ** .5
                k = 1 + fold / rx * (.35 + .65 * up)
                x, z = sin(a) * rx * k, c + cos(a) * rz * k
                low = max(0, 1 - z / .34)
                x *= 1 + .10 * low * low
                ring.append(V((x, y, max(z, .012))))
            rows.append(ring)
        o = [loft(rows, lambda r, c: TELL if r in (6, 9, 17, 21) and (c < 6 or c >= n - 6) else BELLY if 7 <= c <= 12 and 1 < r < 24 else HIDE)]
        for s in (1, -1):   # the tail's two flukes, five toes each
            o.append(paddle([V((s * .02, 2.06, .14)), V((s * .10, 2.22, .13)), V((s * .19, 2.40, .115)), V((s * .27, 2.56, .10))], [.09, .125, .155, .165], [.075, .060, .046, .034], UX, TELL, 10))
            for i in range(5):
                u = (i - 2) / 2
                q = V((s * .27 + u * .135 * 1.0, 2.55, .10)); d = V((s * .42 + u * .42, 1, -.10)).normalized()
                o.append(limb([q - d * .30, q + d * .06, q + d * (.21 - .05 * abs(u)), q + d * (.27 - .06 * abs(u))], [.022, .036, .026, .006], TELL, 6))
        for x, y, z, r, ln in ((.44, .52, .86, 24, .19), (.38, .72, .885, 30, .22), (.47, .66, .80, 27, .13), (-.40, .92, .82, -28, .20), (-.46, .80, .76, -34, .14)):   # old scars
            c = V((x, y, z)); d = V((sin(R(r)), cos(R(r)), -.05)); nn = V((x, 0, z - .5)).normalized()
            p, rx, rz = lerpt(TB, y)
            def on(q):
                m, ax, az = lerpt(TB, q.y); e = V((q.x / ax, 0, (q.z - m) / az)); e = e / max(e.length, 1e-6)
                return V((e.x * ax, q.y, m + e.z * az))
            o.append(limb([on(c - d * ln) + nn * .004, on(c) + nn * .010, on(c + d * ln) + nn * .004], [.006, .020, .006], BELLY, 5))
        for y, a, sp in ((1.06, 38, ((0, 0, .038), (.07, .03, .028), (.02, .075, .024), (-.05, .05, .020))), (.62, -52, ((0, 0, .034), (.06, -.02, .024), (.01, .06, .028))), (1.60, -20, ((0, 0, .026), (.05, .02, .020)))):
            m, ax, az = lerpt(TB, y); nn = V((sin(R(a)), .1, cos(R(a)))).normalized()
            o += barnacles(V((sin(R(a)) * ax, y, m + cos(R(a)) * az)), nn, sp)
        sg_plain("neil_body", seen(o))

    if "chest" in want:
        TC = [(-.44, .02, .25), (-.32, .0, .44), (-.12, -.012, .545), (.10, -.035, .565), (.42, -.10, .485), (.64, -.132, .410), (.82, -.16, .355), (1.00, -.185, .318), (1.14, -.2, .292), (1.27, -.2, .20)]
        zs = [-.44, -.32, -.18, -.02, .14, .30, .46, .56, .64, .74, .84, .905, .952, .968, 1.03, 1.087, 1.103, 1.17, 1.27]
        TB_ = [(-.44, .25), (-.32, .55), (-.10, .92), (.20, 1.02), (.60, .90), (.90, .72), (1.10, .52), (1.27, .30)]
        n = 22; rows = []
        for z in zs:
            cy, r = lerpt(TC, z)
            fold = .034 * bump(z, .54, .10) - .020 * bump(z, .66, .05) + .046 * (bump(z, .895, .06) + bump(z, 1.03, .06)) - .016 * (bump(z, .96, .03) + bump(z, 1.095, .03))
            ring = []
            for j in range(n):
                a = spread(j, n, 4, lerpt(TB_, z)[0])
                f = max(0, cos(a))
                k = r + fold * (.45 + .55 * f) + .055 * f ** 3 * bump(z, .12, .55) - .018 * bump(a, 0, .22) * bump(z, .20, .40)
                ring.append(V((sin(a) * k * 1.08, cy - cos(a) * k, z)))
            rows.append(ring)
        o = [loft(rows, lambda r, c: TELL if r in (13, 16) and (c < 7 or c >= n - 7) else BELLY if 1 < r < 17 and (c < 4 or c >= n - 4) else HIDE)]
        for x, z, r, ln in ((.17, .30, 24, .13), (.24, .24, 18, .10), (-.20, .42, -30, .12)):   # scars of the front, dark on the pale
            d = V((sin(R(r)), 0, cos(R(r)))); c = V((x, 0, z))
            def on(q):
                cy, k = lerpt(TC, q.z); k += .055 * bump(q.z, .12, .55) * .8
                return V((q.x, cy - (max(.01, k * k - (q.x / 1.08) ** 2)) ** .5 - .004, q.z))
            o.append(limb([on(c - d * ln), on(c), on(c + d * ln)], [.005, .015, .005], TELL, 5))
        o += barnacles(V((-.50, .12, .30)), V((-1, .25, .15)).normalized(), ((0, 0, .032), (.055, .02, .024), (-.01, .06, .022)))
        sg_plain("neil_chest", seen(o))

    if "rope" in want:   # the shrine rope, three strands twisted, on the chest's joint; the knot is at his nape
        t = R(-10); path = []
        for i in range(33):
            a = 2 * pi * i / 32
            x, y = sin(a) * .418, -cos(a) * .405
            path.append(V((x, -.15 + y * cos(t), .76 - y * sin(t) * -1)))
        o = [sg_rope(nm(), path[:-1], .078, ROPE, ROPE2, 5, closed=True)]
        k = V((0, .275, .80))
        o += [ball(k + V((s * .035, .02, 0)), .085, m, 10, 7, (1.1, .8, .8)) for s, m in ((1, ROPE), (-1, ROPE2))]
        for s in (1, -1):
            o.append(limb([k + V((s * .04, .03, -.03)), k + V((s * .11, .10, -.15)), k + V((s * .14, .16, -.30))], [.040, .044, .046], ROPE, 7))
            o.append(limb([k + V((s * .137, .152, -.27)), k + V((s * .142, .165, -.31))], [.056, .056], RED, 8))
            o.append(limb([k + V((s * .142, .165, -.30)), k + V((s * .150, .19, -.42))], [.044, .070], ROPE2, 8))
        sg_plain("neil_rope", seen(o))

    if "head" in want:
        TH = [(-.40, .12, .17, .16), (-.34, .10, .24, .225), (-.22, .07, .295, .275), (-.06, .06, .322, .298), (.10, .055, .318, .290), (.22, .05, .275, .25), (.31, .04, .17, .16)]
        rows = []
        for y in (-.40, -.34, -.26, -.16, -.05, .06, .16, .25, .31):
            c, rx, rz = lerpt(TH, y)
            rows.append([V((sin(2 * pi * j / 18) * rx, y, c + cos(2 * pi * j / 18) * rz)) for j in range(18)])
        o = [loft(rows, lambda r, c: HIDE)]
        # The nose such a seal is named for: rolls on rolls, out over the mouth and down.
        pth = [V((0, -.20, .11)), V((0, -.29, .150)), V((0, -.36, .155)), V((0, -.43, .148)), V((0, -.50, .118)), V((0, -.565, .070)), V((0, -.615, .005)), V((0, -.640, -.065)), V((0, -.640, -.130)), V((0, -.625, -.165))]
        o.append(sg_sweep(nm(), pth, [.13, .185, .142, .186, .138, .176, .124, .152, .118, .065], TELL, 14, flat=.96))
        for i in (2, 4, 6):   # and the lines between them
            q, d = pth[i], (pth[i + 1] - pth[i - 1]).normalized(); u_ = UX.cross(d); w_ = (.142, 0, .138, 0, .124)[i - 2] + .004
            o.append(limb([q + UX * (sin(R(a)) * w_) - u_ * (cos(R(a)) * w_ * .96) * (1 if u_.z < 0 else -1) for a in range(-80, 81, 20)], [.004, .009, .010, .010, .010, .010, .010, .009, .004], INK, 4))
        for s in (1, -1):
            o.append(ball((s * .048, -.750, -.095), .032, INK, 7, 5, (.8, .5, 1.15)))   # nostrils
            o.append(ball((s * .118, -.375, -.040), .128, BELLY, 12, 8, (1.05, 1.05, .82)))   # whisker pads
            for u, v in ((-.03, .02), (.035, .015), (0, -.035)):
                q = V((s * (.16 + u * .8), -.475 + abs(u) * .4 + .02 * (v < 0), -.035 + v))
                o.append(ball(q, .0125, INK, 5, 4))
            # The eye, and the lid that he would like to shut.
            e = V((s * .205, -.275, .135)); f = V((s * .62, -.78, .02)).normalized()
            o.append(ball(e, .082, INK, 12, 8))
            o.append(ball(e + f * .066 + V((s * .012, 0, .020)), .017, PALE, 6, 4))
            o.append(limb([e + V((-s * .098, -.060, .010)), e + V((-s * .045, -.080, .062)), e + V((s * .030, -.052, .088)), e + V((s * .092, .012, .072)), e + V((s * .115, .075, .030))], [.022, .042, .048, .040, .016], HIDE, 7))
            o.append(limb([e + V((-s * .070, -.066, -.052)), e + V((s * .010, -.052, -.082)), e + V((s * .078, .012, -.060))], [.012, .026, .012], TELL, 6))
            o.append(limb([V((s * .285, .10, .06)), V((s * .312, .115, .055))], [.026, .020], INK, 6))   # the ear, a hole
        o += [limb([V((s_ * .10, -.335, .245)), V((s_ * .02, -.365, .220))], [.014, .020], TELL, 5) for s_ in (1, -1)]   # a frown
        sg_plain("neil_head", seen(o))

    if "jaw" in want:
        o = [paddle([V((0, .08, 0)), V((0, -.02, -.022)), V((0, -.13, -.036)), V((0, -.23, -.040)), V((0, -.30, -.034)), V((0, -.335, -.028))], [.10, .172, .160, .128, .080, .030], [.05, .098, .088, .066, .044, .020], UX, BELLY, 12)]
        o.append(sg_sweep(nm(), [V((0, .02, .035)), V((0, -.10, .046)), V((0, -.20, .036)), V((0, -.25, .022))], [.07, .090, .072, .03], RED, 8, flat=.36))
        for s in (1, -1):   # two teeth left
            o.append(limb([V((s * .082, -.205, -.004)), V((s * .080, -.212, .066))], [.020, .006], PALE, 6))
        o.append(limb([V((-.10, -.10, -.112)), V((0, -.13, -.124)), V((.10, -.10, -.112))], [.010, .018, .010], TELL, 5))
        sg_plain("neil_jaw", seen(o))

    if "flipper" in want:   # the one on his +x side; mirrored for the other
        P = [V((-.10, 0, .06)), V((.03, 0, .0)), V((.13, -.012, -.12)), V((.21, -.03, -.27)), V((.265, -.055, -.43)), V((.29, -.085, -.57)), V((.295, -.105, -.66))]
        UY = V((0, 1, 0))
        o = [paddle(P, [.10, .155, .195, .205, .195, .175, .150], [.06, .085, .088, .078, .064, .050, .034], UY, TELL, 12)]
        for i in range(5):
            u = (i - 2) / 2
            q = V((.291, -.095 + u * .125, -.60)); d = V((.02, -.12 + u * .30, -1)).normalized()
            ln = .19 - .045 * abs(u + .25)
            o.append(limb([q - d * .34 + V((0, -u * .0, 0)), q - d * .10, q + d * .06, q + d * ln], [.018, .040, .039, .022], TELL, 7))
            o.append(limb([q + d * (ln - .025) + V((.012, 0, 0)), q + d * (ln + .055) + V((.006, 0, 0))], [.017, .006], INK, 5))
        sg_plain("neil_flipper", seen(o))


_oni_neil()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
