"""The griffins of the ninja cruiser Midnight (batch 16): Derek and his flock. Metres, true size, origin on the ground, front to -y here (+Z in the file).
Five parts, so that they move: the body in its harness, the head (turns on the neck, origin there), the tail (swings from its root), and each
wing in two, an inner half from the shoulder and an outer half from the wrist. The wings are the left ones here (+x); mirror them for the right."""


def _oni_griffin():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "body,head,tail,wing").split(",")
    HUES = {"g_quill": "8A7763", "g_dark": "57494A", "g_deep": "3D353C", "g_lion": "B2936A", "g_cream": "DCCDB0", "g_pale": "EFE7D2", "g_beak": "C9963F", "g_eye": "F0B63C",
            "g_ink": "17181D", "g_plate": "39456E", "g_plate2": "2C3557", "g_cord": "B23A2B", "g_brass": "C99A45", "g_mat": "C4A868", "g_hide": "6B4F3E"}
    for new, hx in HUES.items():  # names of its own, made like the others
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    QUILL, DARK, DEEP, LION, CREAM, PALE, BEAK, EYE, INK, PLATE, PLATE2, CORD, BRASS, MAT_, HIDE = HUES
    N = sg_builder("gr")
    beam, turned, ball, nm = N.beam, N.turned, N.ball, N.nm
    UY, UZ = V((0, 1, 0)), V((0, 0, 1))

    def big(o):
        """Small, but the piece is nothing without it: kept in the light version."""
        for q in (o if isinstance(o, list) else [o]):
            if "trifle" in q:
                del q["trifle"]
        return o

    def tf(objs, m):
        for q in objs:
            q.data.transform(m)
        return objs

    def soft(objs, voxel, tris, paint, smooth=4):
        """Run shapes together into one soft skin, thin it to `tris` triangles, and colour each face by paint(middle, normal)."""
        a = objs[0]
        bm = _sbm.new()
        for q in objs:
            bm.from_mesh(q.data)
        bm.to_mesh(a.data); bm.free()
        for q in objs[1:]:
            bpy.data.objects.remove(q)
        for kind, kw in (("REMESH", dict(mode="VOXEL", voxel_size=voxel)), ("SMOOTH", dict(factor=.5, iterations=smooth)), ("DECIMATE", None)):
            m = a.modifiers.new("m", kind)
            if kw is None:
                m.ratio = min(1, (tris * (.45 if SG_LOW else 1)) / max(1, sum(len(p.vertices) - 2 for p in a.data.polygons)))
            else:
                for k, v in kw.items():
                    setattr(m, k, v)
            dg = bpy.context.evaluated_depsgraph_get()
            me = bpy.data.meshes.new_from_object(a.evaluated_get(dg))
            a.modifiers.clear()
            a.data = me
        names = []
        a.data.materials.clear()
        for p in a.data.polygons:
            c = paint(p.center, p.normal)
            if c not in names:
                names.append(c)
                civ_mat(c) if c not in MAT else None
                a.data.materials.append(MAT[c])
            p.material_index = names.index(c)
            p.use_smooth = True
        return big(a)

    limb = lambda pts, rad, mat=LION, n=8: big(sg_sweep(nm(), [V(p) for p in pts], rad, mat, n))

    lim = lambda hi, lo: lo if SG_LOW else hi

    def leaves(rows):
        """Feathers, all in one object. Each: root, way it points, its face's normal, length, half-width, colour, [tip colour, round tip, how far the tip lifts]."""
        vs, fs, ms, hs = [], [], [], []
        for r in rows:
            at, d, n, ln, w, m = r[:6]
            tip, blunt, lift = (list(r[6:]) + [None, False, 0.0][len(r) - 6:])[:3]
            d = V(d).normalized(); n = V(n); n = (n - d * n.dot(d)).normalized(); s = d.cross(n)
            at = V(at); th = min(.022, w * .22)
            P = lambda a, b, c: at + d * (ln * a) + s * (w * b) + n * (c + lift * a * a)
            k = len(vs)
            if blunt:
                ed = [P(0, -.62, 0), P(.62, -1, 0), P(.90, -.72, 0), P(1, 0, 0), P(.90, .72, 0), P(.62, 1, 0), P(0, .62, 0)]
            else:
                ed = [P(0, -.7, 0), P(.55, -1, 0), P(1, 0, 0), P(.55, 1, 0), P(0, .7, 0)]
            e = len(ed); vs += ed + [P(0, 0, th * 1.3), P(.66 if blunt else .6, 0, th)]
            a, b = k + e, k + e + 1
            half = e // 2
            top = [(k, k + 1, b, a), (k + e - 2, k + e - 1, a, b)] + [(k + i, k + i + 1, b) for i in range(1, e - 2)]
            for q in top:
                fs.append(q); hs.append(n)
                ms.append((tip or m) if len(q) == 3 else m)
            fs.append((k, a, k + e - 1)); hs.append(-d); ms.append(m)
            fs.append(tuple(range(k, k + e))); hs.append(-n); ms.append(m)
        return big(sg_mesh(nm(), vs, fs, ms, hs))

    def egg(c, r, th, az):
        """A point on an egg round c with radii r: th down from the top, az from the front (-y) towards +x, and the normal there."""
        q = V((sin(th) * sin(az), -sin(th) * cos(az), cos(th)))
        return V(c) + V((q.x * r[0], q.y * r[1], q.z * r[2])), V((q.x / r[0], q.y / r[1], q.z / r[2])).normalized()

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

    NECK, TAIL = V((0, -.86, 2.02)), V((0, 1.26, 1.36))

    if "body" in want:
        # The lion behind: one soft skin from the ribs to the paws.
        skin = [ball((0, .62, 1.24), .46, LION, 14, 10, (.94, 1.70, .98)), ball((0, 1.05, 1.22), .40, LION, 12, 9, (1.02, .95, 1.08))]
        for s in (1, -1):
            skin += [ball((s * .30, 1.02, 1.02), .30, LION, 12, 9, (.72, 1.10, 1.42)), sg_sweep(nm(), [V((s * .36, .92, .82)), V((s * .385, .98, .62)), V((s * .39, 1.20, .47)), V((s * .39, 1.17, .28)), V((s * .39, 1.10, .10))], [.19, .155, .105, .085, .095], LION, 10),
                     ball((s * .39, 1.00, .085), .115, LION, 10, 7, (1.0, 1.45, .74)), sg_sweep(nm(), [V((s * .385, .95, .62)), V((s * .39, 1.24, .50))], [.12, .09], LION, 8)]
        o = [soft(skin, .034, 620, lambda c, n: LION, 5)]
        for s in (1, -1):
            for x in (-.055, 0, .055):  # toes
                o.append(sg_sweep(nm(), [V((s * .39 + x, .90, .075)), V((s * .39 + x, .835, .028))], [.036, .020], CREAM, 6))
        # The eagle before: breast and neck, then its scaled legs.
        CH, CR = (0, -.40, 1.36), (.50, .60, .56)
        skin = [ball(CH, 1, QUILL, 16, 11, CR), sg_sweep(nm(), [V((0, -.52, 1.62)), V((0, -.76, 1.88)), V((0, -.90, 2.10))], [.42, .33, .25], QUILL, 12)]
        for s in (1, -1):
            skin += [ball((s * .36, -.52, 1.22), .24, QUILL, 10, 8, (.86, 1.05, 1.5)), sg_sweep(nm(), [V((s * .38, -.55, 1.08)), V((s * .39, -.60, .78)), V((s * .40, -.66, .60))], [.20, .145, .10], QUILL, 9)]
        o.append(soft(skin, .036, 420, lambda c, n: QUILL, 5))
        for s in (1, -1):
            a = V((s * .40, -.69, 0))
            o.append(limb([a + V((0, .03, .66)), a + V((0, 0, .36)), a + V((0, -.01, .10))], [.082, .066, .082], BEAK, lim(8, 6)))
            for t, ln in ((0, .30), (34, .25), (-34, .25), (180, .17)):
                d = V((sin(R(t)), -cos(R(t)), 0))
                o.append(limb([a + V((0, 0, .085)), a + d * ln * .62 + V((0, 0, .072)), a + d * ln + V((0, 0, .040))], [.055, .044, .036], BEAK, lim(6, 4)))
                o.append(limb([a + d * (ln - .01) + V((0, 0, .046)), a + d * (ln + .075) + V((0, 0, .034)), a + d * (ln + .125) + V((0, 0, .004))], [.034, .024, .004], INK, 5))
            o.append(leaves([(a + V((.085 * cos(R(q)), .04 + .085 * sin(R(q)), .92)), (.12 * cos(R(q)), -.10 + .12 * sin(R(q)), -1), (cos(R(q)), sin(R(q)), .1), .36, .078, DARK if i % 2 else QUILL) for i, q in enumerate(range(0, 360, lim(45, 60)))]))
        # The mantle: feathers that lie over the seam between bird and lion.
        rows = []
        for k, (y, r, ln, m) in enumerate(((.06, .50, .40, DARK), (-.10, .555, .36, QUILL), (-.27, .565, .33, DARK))):
            n = lim((11, 11, 9)[k], 7)
            for i in range(n):
                a = -2.35 + 4.7 * (i + .5 * (k % 2)) / (n - 1 + .5)
                nn = V((sin(a), 0, cos(a)))
                rows.append((V((nn.x * r * .97, y - .06, 1.33 + nn.z * r)), nn * -.10 + UY, nn, ln, .125, m, None, False, .02))
        o.append(leaves(rows))
        # The breast: three rows of pale feathers, tips down.
        rows = []
        for k, (th, m) in enumerate(((2.05, PALE), (1.72, CREAM), (1.38, PALE))):
            n = lim((5, 6, 7)[k], 4)
            for i in range(n):
                p, nn = egg(CH, [q + .004 + .014 * k for q in CR], th - .22, -.86 + 1.72 * i / (n - 1))
                rows.append((p, V((nn.x * .25, nn.y * .1, -1)), nn, .30, .118, m, None, False, .035))
        for k, (y, z, rr, m, n) in enumerate(((-.60, 1.66, .40, QUILL, lim(6, 4)), (-.70, 1.83, .355, DARK, lim(7, 5)))):   # and up the throat, darker
            for i in range(n):
                a = -1.35 + 2.7 * i / (n - 1)
                q = V((sin(a), -cos(a), 0))
                rows.append((V((q.x * rr, y + q.y * rr, z)), q * .30 + V((0, 0, -1)), q + V((0, 0, .3)), .32, .125, m, None, False, .04))
        o.append(leaves(rows))
        # Its armour: a breast collar with lamellar skirts on the shoulders, a girth, and a saddle.
        o.append(limb([(.575 * sin(R(a)), -.36 - .735 * cos(R(a)) ** .8 if abs(a) < 90 else -.36 + .6 * sin(R(abs(a) - 90)), 1.60 - .13 * cos(R(a)) ** 2) for a in range(-104, 105, lim(26, 52))], .034, CORD, lim(6, 4)))
        o.append(big(ball((0, -1.105, 1.46), .105, BRASS, 10, 5, (1, .45, 1))))
        o.append(limb([(0, -1.105, 1.38), (0, -1.105, 1.20)], [.026, .050], CORD, 6))
        for s in (1, -1):
            for k in range(3):
                z = 1.55 - .15 * k; w = .22 + .025 * k; x = .515 + .035 * k
                rr = []
                for e, dz in ((0, .085), (1, -.085)):
                    ln_ = []
                    for u in (-1, -.35, .35, 1):
                        ln_.append(V((s * (x + .028 * e - .07 * u * u), -.42 + w * u, z + dz)))
                    rr.append(ln_)
                f = [[p + V((s * .024, 0, 0)) for p in q] for q in rr]
                o.append(big(sg_solid(sg_grid(nm(), [rr[0], f[0], f[1], rr[1]], lambda i, j, k=k: BRASS if i == 2 else PLATE if k % 2 == 0 else PLATE2, hint=None))))
            for u in (-.5, .5):  # the lacing
                o.append(big(sg_sweep(nm(), [V((s * (.515 + .035 * k + .028 * e + .030 - .07 * u * u), -.42 + u * .24, 1.55 - .15 * k + dz)) for k in range(3) for e, dz in ((0, .080), (1, -.080))], .017, CORD, 4)))
        for y, r, m in ((.20, .485, CORD),):
            o.append(big(sg_sweep(nm(), [V((r * .97 * sin(R(a)), y, 1.27 + r * cos(R(a)))) for a in range(-180, 181, lim(24, 40))], .040, m, 6, flat=.6, up=UY)))
        cl = []  # the saddle cloth, with its hem
        for a in ((-76, -70, -44, -18, 18, 44, 70, 76) if not SG_LOW else (-76, -69, -25, 25, 69, 76)):
            q = V((sin(R(a)), 0, cos(R(a))))
            cl.append([V((q.x * r * .97, y, 1.30 + q.z * r)) for y, r in ((-.16, .585), (-.12, .582), (.52, .533), (.56, .530))])
        nc = len(cl)
        o.append(big(sg_solid(sg_grid(nm(), cl + [[p + V((p.x, 0, p.z - 1.30)).normalized() * .028 for p in q] for q in cl[::-1]], lambda i, j: BRASS if j in (0, 2) or i in (0, nc - 2, nc, 2 * nc - 2) else PLATE2, closed=False))))
        o.append(big(soft([ball((0, .16, 1.895), .20, HIDE, 10, 7, (1.0, 1.25, .30)), ball((0, -.08, 1.955), .10, HIDE, 8, 6, (1.35, .7, .95)), ball((0, .41, 1.955), .11, HIDE, 8, 6, (1.7, .6, .95))], .022, 150, lambda c, n: HIDE, 3)))
        o.append(limb([(-.33, .62, 1.80), (.33, .62, 1.80)], .092, MAT_, lim(10, 7)))   # his bed, rolled up behind
        for x in (-.17, .17):
            o.append(limb([(x, .62 + .098 * cos(R(a)), 1.80 + .098 * sin(R(a))) for a in range(0, 361, lim(45, 60))], .017, CORD, 5))
        sg_plain("griffin_body", seen(o))

    if "head" in want:
        H = NECK
        skull = [ball((0, -1.10, 2.34), .27, PALE, 14, 10, (1.0, 1.12, .96)), ball((0, -1.24, 2.24), .19, PALE, 10, 8, (1.15, 1, .9)), sg_sweep(nm(), [V((0, -.84, 1.98)), V((0, -.96, 2.16)), V((0, -1.06, 2.30))], [.255, .25, .22], PALE, 12)]
        o = [soft(skull, .024, 340, lambda c, n: PALE, 4)]
        # The beak: a heavy hook, its tip dark, a cere at the root and a stubborn lower half.
        o.append(big(sg_sweep(nm(), [V((0, -1.33, 2.305)), V((0, -1.45, 2.315)), V((0, -1.56, 2.265)), V((0, -1.635, 2.165)), V((0, -1.65, 2.06)), V((0, -1.63, 1.99))], [.112, .100, .080, .055, .028, .005], lambda i, j: INK if i >= 3 else BEAK, lim(8, 6), flat=1.32)))
        o.append(limb([(0, -1.33, 2.185), (0, -1.46, 2.155), (0, -1.575, 2.125)], [.082, .062, .020], BEAK, lim(8, 5)))
        o.append(limb([(0, -1.325, 2.32), (0, -1.375, 2.33)], [.146, .136], BRASS, lim(10, 6)))
        for s in (1, -1):
            o.append(ball((s * .058, -1.42, 2.40), .017, INK, 5, 4))
            e = V((s * .205, -1.265, 2.375)); f = V((s * .80, -.60, 0)).normalized()   # the eye looks forward and out
            o.append(big(ball(e, .078, INK, lim(10, 8), 6)))
            o.append(big(ball(e + f * .022, .066, EYE, lim(10, 8), 6)))
            o.append(big(ball(e + f * .062 + V((0, 0, -.004)), .034, INK, 8, 5)))
            o.append(big(ball(e + f * .088 + V((s * .010, 0, .018)), .010, PALE, 5, 4)))
            # The brow: it comes down over the eye, and goes up behind into an ear tuft.
            rows = [((s * .045, -1.395, 2.415), (s * 1.0, .42, .30), (s * .1, -.5, 1), .36, .078, DEEP), ((s * .10, -1.33, 2.475), (s * .85, .62, .52), (s * .2, -.4, 1), .42, .080, DARK),
                    ((s * .13, -1.22, 2.53), (s * .62, .70, .78), (s * .3, -.5, 1), .40, .075, QUILL)]
            # The face's edge: a fan of feathers from the brow round under the chin.
            for i, a in enumerate((62, 88, 114, 140, 164)):
                q = V((sin(R(a)), 0, cos(R(a))))
                rows.append((V((s * q.x * .215, -1.13 - .04 * (a > 120), 2.30 + q.z * .205)), (s * q.x * .8, .62, q.z * .8 - .12), (s * q.x * .6, -.9, q.z * .6), .27, .080, DARK if i % 2 else QUILL))
            o.append(leaves(rows))
        for k, (z, r, ln, m, y) in enumerate(((2.05, .245, .36, DARK, -.90), (2.19, .245, .32, QUILL, -.98), (2.31, .235, .28, CREAM, -1.03))):   # the ruff
            n = lim(10, 7); rows = []
            for i in range(n):
                a = 2 * pi * (i + .5 * (k % 2)) / n
                if k == 2 and cos(a) > .3: continue
                q = V((sin(a), -cos(a), 0))
                rows.append((V((q.x * r, y + q.y * r, z - q.y * .10)), q * .42 + V((0, .30, -1)), q + V((0, 0, .35)), ln, .092, m, None, False, .03))
            o.append(leaves(rows))
        rows = [((0, -1.28 + .16 * i, 2.565 + .012 * i - .035 * (i > 1)), (0, .8, .42 - .12 * i), (0, -.4, 1), .30, .070, (DEEP, DARK, QUILL)[i]) for i in range(3)]   # a crest
        o.append(leaves(rows))
        sg_plain("griffin_head", tf(seen(o), M4.Translation(-H)))

    if "tail" in want:
        p = sg_curve([TAIL + V((0, -.10, .02)), TAIL + V((0, .22, -.02)), TAIL + V((0, .52, -.18)), TAIL + V((0, .84, -.14)), TAIL + V((0, 1.04, .10)), TAIL + V((0, 1.10, .30))], lim(10, 6))
        o = [big(sg_sweep(nm(), p, [.125, .092, .074, .066, .062, .058], LION, lim(8, 6)))]
        e = p[-1]; d = (p[-1] - p[-2]).normalized(); a, b = V((1, 0, 0)), d.cross(V((1, 0, 0)))
        rows = []
        for k, (n, ln, op, m) in enumerate(((lim(7, 5), .44, .34, DARK), (lim(5, 4), .52, .13, DEEP))):
            for i in range(n):
                q = a * cos(2 * pi * (i + .5 * k) / n) + b * sin(2 * pi * (i + .5 * k) / n)
                rows.append((e + q * .035 - d * .03, d + q * op, q, ln, .085, m, None, False, -.05))
        o.append(leaves(rows))
        o.append(big(sg_sweep(nm(), [e - d * .05, e + d * .03], [.078, .078], CORD, lim(9, 6))))
        o.append(big(ball(e + V((0, .02, -.115)), .050, BRASS, 7, 5)))
        sg_plain("griffin_tail", tf(seen(o), M4.Translation(-TAIL)))

    if "wing" in want:
        # Held out flat along +x from the shoulder; the wrist is where the outer half hangs.
        W = V((1.15, -.28, .16))
        arm = lambda t: V((0, 0, 0)).lerp(W, t * 2) if t < .5 else W.lerp(V((2.30, 0, .10)), t * 2 - 1)

        def fan(ts, reach, z, m, tip, w, blunt, dip=.05):
            rows = []
            for t in ts:
                turn = .05 + 1.16 * t ** 1.6
                rows.append((arm(t) + V((0, .02, z)), (sin(turn), cos(turn), -dip), (0, .04, 1), reach * (.80 + .52 * t), w, m, tip, blunt, -.05))
            return rows
        half = lambda n, lo, hi: [lo + (hi - lo) * i / (n - 1) for i in range(n)]
        for name, lo, hi, n1, n2, n3 in (("in", .02, .49, 5, 5, 4), ("out", .52, 1.0, 6, 5, 3)):
            j = lim(0, 1)
            rows = fan(half(n1 - j, lo, hi), 1.38, -.030, DARK, DEEP, .165 + .03 * j, True) + fan(half(n2 - j, lo, hi * .97), .94, .014, QUILL, None, .150 + .03 * j, True) + fan(half(n3, lo, hi * .92), .54, .052, CREAM, None, .125, False)
            o = [leaves(rows)]
            if name == "in":
                o.append(limb([(-.10, 0, -.01), (.10, 0, 0), (.62, -.16, .09), W], [.12, .145, .110, .095], QUILL, lim(8, 6)))
                o.append(leaves([(V((.02 + .25 * i, -.125 - .040 * i, .040 + .030 * i)), (1, .10, .02), (0, -1, .75), .42, .125, DARK if i % 2 else QUILL, None, False, -.03) for i in range(5)]))
            else:
                o.append(limb([W, W + V((.55, .10, 0)), W + V((1.0, .23, -.05)), W + V((1.30, .36, -.08))], [.095, .070, .045, .010], QUILL, lim(8, 6)))
                o.append(leaves([(W + V((.10, -.06, .05)), (1, -.10, .02), (0, 0, 1), .42, .075, DEEP)] + [(W + V((-.02 + .27 * i, -.082 + .062 * i, .035 - .012 * i)), (1, .26, -.03), (0, -1, .75), .40, .100 - .014 * i, QUILL if i % 2 else DARK, None, False, -.03) for i in range(4)]))
                tf(o, M4.Translation(-W))
            sg_plain("griffin_wing_" + name, seen(o))


_oni_griffin()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
