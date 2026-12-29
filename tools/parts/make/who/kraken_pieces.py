"""Doreen the kraken, her knitting and the wool barge (batch 18), for game/sea/sea_wool.gd. Here x is the game's x, y its z (she faces -y),
z its y; everything stands where the parts of the same names stood before (tools/sea_parts.py)."""


def _oni_kraken():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "doreen,jumper,arm,sleeve,barge,glow").split(",")
    HUES = {"k_skin": "57446C", "k_lit": "7A668F", "k_dark": "382D4C", "k_ink": "0D0F1A", "k_pale": "EFE7D2", "k_brass": "D9A441", "k_blush": "C98A8C", "k_red": "D23A2A", "k_red2": "A8322A",
            "k_indigo": "2C3557", "k_slate": "69768F", "k_wood": "7C6A56", "k_wood2": "8D7A63", "k_wood3": "5E5144", "k_amber": "FFB347", "k_white": "FFFFFF", "k_wool": "F4F4F4", "k_grey": "8E8E8E", "k_grey2": "B9B9B9"}
    for new, hx in HUES.items():
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    SKIN, LIT, DARK, INK, PALE, BRASS, BLUSH, RED, RED2, INDIGO, SLATE, WOOD, WOOD2, WOOD3, AMBER, WHITE, WOOL, GREY, GREY2 = HUES
    N = sg_builder("kr")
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

    limb = lambda pts, rad, m=SKIN, n=7, **k: sg_sweep(nm(), [V(p) for p in pts], rad, m, n, **k)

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

    def solid(pts, faces, mats):
        me = bpy.data.meshes.new(nm()); me.from_pydata([V(p) for p in pts], [], faces); me.update()
        o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o)
        mats = [mats] * len(faces) if isinstance(mats, str) else mats
        ns_ = sorted(set(mats))
        for m in ns_: me.materials.append(MAT[m])
        for p, m in zip(me.polygons, mats): p.material_index = ns_.index(m)
        bm = _sbm.new(); bm.from_mesh(me); _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
        return o

    def box(x, y, z, w, d, h, m, turn=0.0, slim=1.0):
        """x, y its middle, z its foot; slim: how much narrower its top is."""
        p = []
        for k, f in ((0, 1.0), (1, slim)):
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                u, v = sx * w / 2 * f, sy * d / 2 * f
                p.append((x + u * cos(turn) - v * sin(turn), y + u * sin(turn) + v * cos(turn), z + h * k))
        return solid(p, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m)

    def curve(pts, k=4):
        """Points run smoothly (Catmull-Rom), k to a stretch."""
        P = [V(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; o = []
        for i in range(1, len(P) - 2):
            for j in range(k):
                t = j / k; a, b, c, d = P[i - 1:i + 3]
                o.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2)
        return o + [P[-2].copy()]

    TB = [(-6.8, .5, .7, .7), (-6.3, .5, 1.7, 1.6), (-5.2, .5, 2.4, 2.25), (-3.0, .4, 2.75, 2.5), (-.6, .3, 2.8, 2.6), (.5, .3, 3.0, 2.85), (1.3, .25, 3.5, 3.3), (2.3, .3, 3.95, 3.6), (3.5, .6, 4.02, 3.7), (4.7, 1.0, 3.72, 3.55),
          (5.8, 1.5, 3.2, 3.25), (6.8, 1.95, 2.5, 2.65), (7.6, 2.25, 1.7, 1.85), (8.1, 2.4, 1.12, 1.2), (8.35, 2.45, 1.08, 1.12), (8.75, 2.5, 1.45, 1.45), (9.2, 2.52, 1.55, 1.52), (9.65, 2.5, 1.2, 1.2), (9.95, 2.48, .55, .55)]

    def surf(x, z, out=0.0, back=False):
        """The place on her skin at x and height z, on her front."""
        cy, rx, ry = lerpt(TB, z)
        u = max(-.98, min(.98, x / rx)); y = (1 - u * u) ** .5
        n = V((u / rx, (y if back else -y) / ry, 0)).normalized()
        return V((x, cy + (ry * y if back else -ry * y), z)) + n * out

    if "doreen" in want:
        zs = [-6.8, -5.2, -3.0, -.6, .5, 1.0, 1.6, 2.3, 3.0, 3.7, 4.4, 5.1, 5.8, 6.4, 7.0, 7.6, 8.1, 8.35, 8.75, 9.2, 9.65, 9.95]
        n = 22; rows = []
        for z in zs:
            cy, rx, ry = lerpt(TB, z)
            soft = .035 * bump(z, 6.4, 2.0) + .05 * bump(z, 9.1, .8)
            rows.append([V((sin(2 * pi * j / n) * rx * (1 + soft * cos(2 * pi * j / n * 5.5)), cy - cos(2 * pi * j / n) * ry * (1 + soft * cos(2 * pi * j / n * 5.5)), z)) for j in range(n)])
        o = [loft(rows, lambda r, c: DARK if r >= 17 else SKIN)]
        # Her hair, as she calls it: the end of the mantle tied up in a bun with red cord, and two oars through it.
        o.append(limb([(sin(2 * pi * i / 16) * 1.14, 2.43 - cos(2 * pi * i / 16) * 1.2, 8.22 + .05 * sin(4 * pi * i / 16)) for i in range(17)], [.15] * 17, RED, 6))
        for s in (1, -1):
            a, b = V((s * -2.5, 1.75, 8.35)), V((s * 2.05, 2.15 + .35 * s, 9.75)); d = (b - a).normalized()
            o.append(limb([a, b], [.10, .11], WOOD2, 6))
            o.append(paddle([b - d * .1, b + d * .25, b + d * .85, b + d * 1.15], [.11, .30, .34, .24], [.10, .08, .07, .05], V((0, 0, 1)), WOOD2, 8))
            o.append(limb([a + d * .02, a + d * .28], [.15, .15], RED, 6))
        # Two fins that hang like a shy dog's ears.
        for s in (1, -1):
            o.append(paddle(curve([(s * 2.3, 1.7, 6.6), (s * 3.3, 1.45, 6.75), (s * 4.1, 1.2, 6.25), (s * 4.5, 1.05, 5.4), (s * 4.55, 1.0, 4.65)], 2), [.75, 1.0, 1.15, 1.22, 1.2, 1.1, .92, .66, .22], [.42, .38, .33, .28, .24, .20, .16, .12, .06], V((0, 1, 0)), SKIN, 8))
            for u in (-.45, .1, .6):
                o.append(limb(curve([(s * 3.35, 1.45 + u * 1.0, 6.98), (s * 4.22, 1.2 + u * 1.15, 6.4), (s * 4.68, 1.05 + u * .95, 5.5)], 2), [.05, .09, .10, .08, .03], DARK, 4))
            # The eye, its lid and what is round it.
            e = V((s * 1.72, -2.05, 3.32)); r = 1.28
            o.append(ball(e + V((s * .05, .25, -.02)), 1.52, LIT, 11, 7, (1.0, .82, 1.0)))
            o.append(ball(e, r, PALE, 14, 8))
            g = V((-s * .16, -1, -.10)).normalized()
            o.append(ball(e + g * 1.07, .60, INK, 12, 6, (.86, .42, 1.12)))
            o.append(ball(e + g * 1.29 + V((.17, 0, .26)), .17, WHITE, 8, 5, (1, .5, 1.1)))
            o.append(ball(e + g * 1.30 + V((-.19, .02, -.24)), .085, WHITE, 6, 4, (1, .5, 1)))
            lid, edge = [], []
            for i in range(9):
                az = -88 + 22 * i     # from her right to her left
                lo = 33 + s * -az * .16 - 20 * (abs(az) / 88) ** 2
                col = [e + V((sin(R(az)) * cos(R(t)), -cos(R(az)) * cos(R(t)), sin(R(t)))) * (r + .10) for t in (lo, (lo + 90) / 2 - 4, 88)]
                lid.append(col); edge.append(col[0])
            o.append(sg_grid(nm(), lid, LIT))
            o.append(limb(edge, [.03, .06, .08, .085, .085, .085, .08, .06, .03], DARK, 4))
            o.append(limb([surf(s * x, z, .10) for x, z in ((.62, 5.72), (1.15, 5.70), (1.75, 5.48), (2.3, 5.12))], [.08, .17, .15, .06], DARK, 6))   # brows, up in the middle
            # Glasses: two hoops of brass off some drowned lantern room.
            c = V((s * 1.72, -3.58, 3.30))
            o.append(limb([c + V((1.5 * cos(2 * pi * i / 18), s * .16 * cos(2 * pi * i / 18), 1.5 * sin(2 * pi * i / 18))) for i in range(19)], [.115] * 19, BRASS, 5))
            o.append(limb([(s * 3.2, -3.42, 3.5), (s * 3.75, -2.4, 3.65), (s * 4.12, -.6, 3.85), (s * 4.05, .3, 3.6)], [.09, .09, .09, .07], BRASS, 5))
            o.append(ball((s * 3.2, -3.42, 3.5), .17, BRASS, 6, 5))
            p = surf(s * 2.62, 1.75); q = (p - V((0, .3, p.z))).normalized()
            o.append(ball(p - q * .05, .52, BLUSH, 12, 6, (1.05, .55, .62)))
            for x, z, k, b in ((1.05, 7.0, .30, 0), (1.75, 6.45, .42, 0), (.55, 7.45, .20, 0), (2.75, 5.35, .24, 0), (1.5, 6.3, .5, 1), (2.6, 4.6, .62, 1), (.6, 5.2, .4, 1), (2.9, 3.0, .42, 1), (1.3, 3.6, .55, 1)):
                if s < 0 and not b and k > .4: continue
                p = surf(s * x, z, 0, bool(b)); cy = lerpt(TB, z)[0]; q = (p - V((0, cy, z))).normalized()
                o.append(ball(p - q * k * .55, k, LIT, 7, 4, (1.0, .9, 1.12)))
        o.append(limb([(-.28, -3.60, 3.42), (0, -3.72, 3.52), (.28, -3.60, 3.42)], [.11, .11, .11], BRASS, 6))
        o.append(limb([(-.15, -3.67, 3.47), (0, -3.72, 3.52), (.15, -3.67, 3.47)], [.17, .19, .17], PALE, 7))   # mended with wool
        o.append(limb([surf(x, z, .03) for x, z in ((-.92, 1.42), (-.80, 1.20), (-.42, 1.00), (0, .93), (.42, 1.00), (.80, 1.20), (.92, 1.42))], [.04, .085, .10, .105, .10, .085, .04], INK, 5))
        # A patch where a harpoon was: she did it herself.
        cen = (-1.55, 6.35)
        pt = lambda u, v, k: surf(cen[0] + u * .62 + v * .10, cen[1] + v * .62 - u * .10, k)
        o.append(loft([[pt(u, v, .11 if max(abs(u), abs(v)) < 1 else .02) for u, v in ((-1, w), (-.5, w), (0, w), (.5, w), (1, w))] + [pt(u, w, -.15) for u in (1, .5, 0, -.5, -1)] for w in (-1, -.6, 0, .6, 1)], lambda r, c: RED if (r + c) % 2 else RED2))
        for u, v, du, dv in ((-1, -.5, 1, 0), (-1, .5, 1, 0), (1, -.5, 1, 0), (1, .5, 1, 0), (-.5, 1, 0, 1), (.5, 1, 0, 1), (-.5, -1, 0, 1), (.5, -1, 0, 1)):
            o.append(limb([pt(u - du * .17, v - dv * .17, .10), pt(u, v, .14), pt(u + du * .17, v + dv * .17, .05)], [.04, .055, .04], PALE, 4))
        o += barnacles(surf(3.3, 4.6, 0), (surf(3.3, 4.6) - V((0, 1, 4.6))).normalized(), ((0, 0, .21), (.36, .10, .15)))
        o += barnacles(surf(-2.3, 6.2, 0, True), (surf(-2.3, 6.2, 0, True) - V((0, 1.6, 6.2))).normalized(), ((0, 0, .22), (.38, -.1, .16)))
        sg_plain("kraken_doreen", seen(o))

    if "jumper" in want:
        rows, look = [], []
        T = [(.42, 3.15, 0), (.62, 3.38, 0), (.55, 3.72, 1), (.15, 3.88, 1), (-.28, 3.74, 1), (-.48, 3.42, 0), (-.95, 3.98, 2), (-1.45, 4.22, 3), (-2.15, 4.38, 5), (-2.55, 4.44, 6), (-2.95, 4.49, 7), (-3.35, 4.52, 8), (-3.5, 4.66, 9), (-4.35, 4.62, 9), (-4.45, 4.3, 9)]
        n = 28
        for z, r, k in T:
            rib = .06 if k == 1 else .0
            rows.append([V((sin(2 * pi * j / n) * (r + rib * (j % 2)), .3 - cos(2 * pi * j / n) * .98 * (r + rib * (j % 2)), z)) for j in range(n)])
        def knit(r, c):
            k = T[min(max(r, 1), len(T) - 1)][2]
            c = c % n
            return {0: RED2, 1: RED if c % 2 else RED2, 2: PALE, 3: INDIGO if c % 4 in (0, 1) else PALE, 4: INDIGO, 5: BRASS if c % 7 == 0 else INDIGO, 6: INDIGO, 7: PALE if c % 4 in (0, 1) else INDIGO, 8: PALE, 9: RED if c % 2 else RED2}[k]
        sg_plain("kraken_jumper", seen([loft(rows, knit)]))

    def arm_at(t):
        return V((.35 * sin(t * 5), -1.7 * sin(pi * min(1, t * 1.12)) + 6.6 * max(0, t - .6) ** 1.3, -1.6 + 8.2 * t - 5.12 * max(0, t - .72)))
    fat = lambda t: .78 * (1 - t) ** .8 + .12

    if "arm" in want:
        # Up, away from the barge and over it again, and the end of it once round the needle.
        P, d = V((-.2, 1.0, 5.15)), V((0, -.5, .866)); e = V((0, -.866, -.5)); r = .40
        ctl = [arm_at(t) for t in (0, .1, .2, .3, .4, .5, .6, .70)] + [P + UX * .42 + e * .55]
        rad = [fat(t) for t in (0, .1, .2, .3, .4, .5, .6, .70)] + [.31]
        for i in range(8):
            a = R(-5 + 48 * i); k = r - .012 * i
            ctl.append(P + UX * (cos(a) * k) - e * (sin(a) * k) + d * (.085 * i)); rad.append(.27 - .027 * i)
        path = curve(ctl, 2); rr = [(rad[i // 2] if i % 2 == 0 else (rad[i // 2] + rad[min(i // 2 + 1, len(rad) - 1)]) / 2) for i in range(len(path))]
        rows, n, w, fr = [], 8, UX.copy(), []
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            w = (w - t * w.dot(t)).normalized(); u = w.cross(t)
            if i == 0 and u.y < 0: pass
            fr.append((t, w, u))
            rows.append([p + (u * cos(2 * pi * (j + .5) / n) * .94 + w * sin(2 * pi * (j + .5) / n)) * rr[i] for j in range(n)])
        face = 1 if fr[6][2].y > 0 else -1      # which way the barge is
        near = (0, n - 1) if face > 0 else (n // 2, n // 2 - 1)
        away = (n // 2, n // 2 - 1) if face > 0 else (0, n - 1)
        o = [loft(rows, lambda q, c: LIT if c % n in near else DARK if c % n in away else SKIN)]
        for i in range(5, len(path) - 7):
            t, w, u = fr[i]
            for s in (1, -1) if i < 17 or i % 2 else ():
                q = path[i] + (u * face * .74 + w * s * .46) * rr[i] ; nn = (u * face * .9 + w * s * .38).normalized(); k = rr[i] * .33
                o.append(limb([q, q + nn * k * .8], [k * .8, k * .95], BLUSH, 5))
        for i in range(2, len(path) - 12):   # a crest of plates down the outside, like a lacquered sleeve
            t, w, u = fr[i]; q = path[i] - u * face * rr[i] * .86
            o.append(ball(q, rr[i] * .42, DARK, 6, 3, (1.0, .8, 1.1)))
        sg_plain("kraken_arm", seen(o))

    if "sleeve" in want:
        n = 14
        T = [(.195, .16, 0), (.20, .30, 0), (.225, .34, 0), (.25, .30, 0), (.262, .15, 1), (.30, .21, 2), (.335, .17, 3), (.37, .22, 4), (.405, .17, 3), (.44, .22, 2), (.475, .18, 5), (.515, .21, 1), (.545, .14, 1), (.555, .26, 0), (.58, .30, 0), (.605, .26, 0), (.61, .12, 0)]
        rows, w = [], UX.copy()
        for t, k, m in T:
            d = (arm_at(t + .01) - arm_at(t - .01)).normalized(); w = (w - d * w.dot(d)).normalized(); u = w.cross(d); q = fat(t) + k
            rows.append([arm_at(t) + (u * cos(2 * pi * j / n) + w * sin(2 * pi * j / n)) * (q + (.05 if m == 0 and j % 2 else 0)) for j in range(n)])
        def knit(r, c):
            m = T[min(max(r - 1, 0), len(T) - 1)][2]; c = c % n
            return {0: WHITE if c % 2 else GREY2, 1: WOOL, 2: GREY if c % 2 else WOOL, 3: GREY, 4: WOOL if c % 2 else GREY, 5: WOOL}[m]
        sg_plain("kraken_sleeve", seen([loft(rows, knit)]))

    top = 1.3
    SX, SY = -5.6, 2.7
    if "barge" in want:
        o = []
        # The hull: strakes round a box with its corners taken off, a rail of red lacquer, and coir fenders.
        def ring(w, d, z, cut=.55):
            a, b = w / 2, d / 2
            return [V(p) for p in ((a - cut, -b, z), (a, -b + cut, z), (a, b - cut, z), (a - cut, b, z), (-a + cut, b, z), (-a, b - cut, z), (-a, -b + cut, z), (-a + cut, -b, z))]
        o.append(loft([ring(14.5, 10.5, -.9), ring(15.4, 11.4, -.25), ring(15.55, 11.55, -.20), ring(15.95, 11.95, .42), ring(16.0, 12.0, .46), ring(16.0, 12.0, .84), ring(16.3, 12.3, .86), ring(16.3, 12.3, 1.16), ring(16.0, 12.0, 1.18), ring(15.9, 11.9, 1.2)],
                      lambda r, c: RED if 7 <= r <= 8 else INDIGO if r in (2, 1, 0) else WOOD3 if r in (3, 6, 9) else INDIGO))
        for i in range(16):
            a, b = -8 + i + .02, -7 + i - .02; L = 5.98 if 0 < i < 15 else 5.5
            o.append(solid([(a, -L, top), (b, -L, top), (b, L, top), (a, L, top), (a, -L, top - .1), (b, -L, top - .1), (b, L, top - .1), (a, L, top - .1)], [(3, 2, 1, 0), (0, 1, 5, 4), (2, 3, 7, 6), (0, 3, 7, 4), (1, 2, 6, 5), (4, 5, 6, 7)], [WOOD, WOOD2, WOOD, WOOD3][(i * 7 + i // 3) % 4]))
        for sx in (-1, 1):
            for x in (-4.1, 4.1):
                o.append(limb([(x, sx * 6.22, 1.25), (x, sx * 6.36, .75), (x, sx * 6.33, -.05)], [.10, .27, .22], WOOD2, 5))
            o.append(limb([(sx * 7.6, -5.6, top), (sx * 7.6, -5.6, top + .75)], [.20, .17], WOOD3, 5)); o.append(limb([(sx * 7.6, -5.6, top + .73), (sx * 7.6, -5.6, top + .92)], [.24, .16], BRASS, 5))
            o.append(limb([(sx * 7.6, -5.6, top + .14), (sx * 7.6, -5.6, top + .42)], [.27, .27], PALE, 5))
        # The shed: Wyn's crooked little house.
        x, y = SX, SY
        o.append(box(x, y, top, 3.5, 4.3, 2.55, PALE)); o.append(box(x, y, top, 3.62, 4.42, .32, WOOD3))
        for dx in (-1.75, 1.75):
            for dy in (-2.15, 2.15): o.append(box(x + dx, y + dy, top, .24, .24, 2.6, INK))
            o.append(box(x + dx * 1.01, y, top + 1.5, .10, 4.3, .13, INK))
        for dy in (-2.16, 2.16): o.append(box(x, y + dy, top + 1.5, 3.5, .10, .13, INK))
        o.append(box(x + 1.80, y - .85, top, .10, 1.15, 1.95, WOOD)); o.append(box(x + 1.83, y - .85, top + 1.93, .16, 1.45, .16, INK))
        for i in range(3): o.append(box(x + 1.98, y - .85 + (i - 1) * .40, top + 1.28 + .03 * (i % 2), .05, .37, .62, (RED, PALE, RED)[i]))   # the curtain over her door
        o.append(box(x + 2.2, y - .85, top, .8, 1.5, .14, WOOD2))
        c = (x + 1.83, y + 1.0, top + 1.32)      # the round window's frame
        o.append(limb([(c[0], c[1] + .52 * cos(2 * pi * i / 9), c[2] + .52 * sin(2 * pi * i / 9)) for i in range(10)], [.085] * 10, INK, 4))
        o.append(box(c[0] + .07, c[1], c[2] - .5, .05, .07, 1.0, INK)); o.append(box(c[0] + .07, c[1], c[2] - .035, .05, 1.0, .07, INK))
        # Its roof: tiles that sweep up at the corners, a ridge with a ball of wool at each end.
        def roof(w, d, z, up, n=3):
            out = []
            for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
                for i in range(n):
                    t = i / n; k = abs(2 * t - 1) ** 3
                    out.append(V((x + (a[0] + (b[0] - a[0]) * t) * w / 2, y + (a[1] + (b[1] - a[1]) * t) * d / 2, top + z + up * k)))
            return out
        o.append(loft([roof(4.0, 4.8, 2.38, .20), roof(5.1, 5.9, 2.40, .42), roof(5.1, 5.9, 2.58, .44), roof(3.9, 4.75, 2.92, .16), roof(2.5, 3.65, 3.42, .04), roof(.30, 2.5, 4.12, 0)], lambda r, c: INK if r <= 1 else RED if r == 2 else INDIGO if c % 2 else SLATE))
        o.append(limb([(x, y - 1.55, top + 4.22), (x, y - 1.2, top + 4.10), (x, y + 1.2, top + 4.10), (x, y + 1.55, top + 4.22)], [.10, .16, .16, .10], INK, 5))
        for s in (1, -1): o.append(ball((x, y + s * 1.62, top + 4.32), .25, RED if s > 0 else PALE, 7, 5))
        # The washing line, with one pair of tights that has eight legs.
        for px in (-3.2, 3.4):
            o.append(limb([(px, 5.3, top), (px, 5.4, top + 3.4)], [.11, .08], WOOD3, 5))
        o.append(limb([(-3.2 + 6.6 * i / 6, 5.4, top + 3.3 - .45 * sin(pi * i / 6)) for i in range(7)], [.035] * 7, PALE, 3))
        o.append(loft([[V((a, 5.4 + b, top + z)) for a, b in ((-2, .05), (-.7, .13), (.7, .13), (2, .05), (2, -.05), (.7, -.13), (-.7, -.13), (-2, -.05))] for z in (2.95, 2.45)], RED))
        for i in range(8):
            lx = -1.72 + .49 * i; b = .10 * sin(i * 2.3); z0 = top + 2.62 - .1 * (1 - abs(i - 3.5) / 3.5); ln = 1.45 + .12 * (i % 3)
            P = [V((lx, 5.4, z0)), V((lx + b * .3, 5.4 + b * .4, z0 - ln * .35)), V((lx + b * .7, 5.4 + b, z0 - ln * .7)), V((lx + b, 5.4 + b * 1.3, z0 - ln))]
            w = [.20, .18, .155, .13]; row = [[P[k] + V((cos(2 * pi * q / 4 + .8) * w[k], sin(2 * pi * q / 4 + .8) * w[k] * .6, 0)) for q in range(4)] for k in range(4)]
            o.append(loft(row, lambda r, c, i=i: (RED, PALE)[(i + r) % 2]))
            o.append(limb([P[3] + V((-.04, .02, -.04)), P[3] + V((.28, -.06, -.14))], [.15, .09], INK, 4))
        for lx in (-7.6, 7.6):   # lantern posts, each with an arm and a little roof
            s = -1 if lx > 0 else 1
            o.append(limb([(lx, 5.6, top), (lx, 5.6, top + 3.0)], [.10, .08], INK, 5)); o.append(limb([(lx, 5.6, top + 2.9), (lx + s * .55, 5.6, top + 3.0)], [.06, .05], INK, 5))
            o.append(limb([(lx + s * .5, 5.6, top + 2.70), (lx + s * .5, 5.6, top + 2.95)], [.42, .06], INDIGO, 5))
        sg_plain("kraken_barge", seen(o))

    if "glow" in want:
        o = [limb([(SX + 1.80, SY + 1.0, top + 1.32), (SX + 1.86, SY + 1.0, top + 1.32)], [.5, .5], AMBER, 10)]
        for lx in (-7.1, 7.1): o.append(limb([(lx, 5.6, top + 2.10), (lx, 5.6, top + 2.28), (lx, 5.6, top + 2.55), (lx, 5.6, top + 2.72)], [.20, .29, .29, .20], AMBER, 7))
        sg_plain("kraken_glow", o)


_oni_kraken()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
