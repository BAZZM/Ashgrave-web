"""The odd things the quests talk about (batch 13): made straight-faced and well, which is the joke.
Metres, true size, origin on the ground unless said, front to -y here (+Z in the file)."""


def _oni_gags():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "bell,sheep,prof,horse,drain,small,heron,signs").split(",")
    PAINT = {"iron_grey": "85878F", "iron_dark": "62656F", "shadow": "17181D", "verdigris": "566B4A", "cloth_bone": "E6DDC8", "leather": "7A5E48", "cloth_soot": "4A3A2E", "bone_ivory": "C4A868",
             "cloth_slate": "46527A", "iron_black": "2C3148", "robe_charcoal": "343344", "blood_dark": "B23A2B", "ember": "FFCB7A", "steel": "B8904A", "cloth_navy": "2C3557", "cloth_ash": "8E9AB4"}
    for new in ("skin_gag", "frog", "crust", "slate"):  # names of its own, made like the others
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
    for new, hx in (("skin_gag", "D9A88A"), ("frog", "7E9A4E"), ("crust", "D8AE6A"), ("slate", "3B4254")):
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    sg_paint(PAINT)
    N = sg_builder("gg")
    beam, turned, ball, nm = N.beam, N.turned, N.ball, N.nm
    STONE, DARK, INK, MOSS, PALE, WOOD, BARK, STRAW, BLUE, TRIM, TIM, RED, GLOW, BRASS, INDIGO, SKY = ("iron_grey", "iron_dark", "shadow", "verdigris", "cloth_bone", "leather", "cloth_soot", "bone_ivory",
        "cloth_slate", "iron_black", "robe_charcoal", "blood_dark", "ember", "steel", "cloth_navy", "cloth_ash")
    UY = V((0, 1, 0))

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

    def shell(prof, mat, seg=20, inner=None):
        """A bowl with thickness, turned round z: prof is a closed loop of (z, r)."""
        n = len(prof)
        vs = [(r * cos(2 * pi * i / seg), r * sin(2 * pi * i / seg), z) for i in range(seg) for z, r in prof]
        fs = [(i * n + j, ((i + 1) % seg) * n + j, ((i + 1) % seg) * n + (j + 1) % n, i * n + (j + 1) % n) for i in range(seg) for j in range(n)]
        o = ball((0, 0, 0), .2, mat, 4, 3)
        o.data.materials.clear()
        o.data.materials.append(MAT[mat])
        if inner:
            civ_mat(inner[0]) if inner[0] not in MAT else None
            o.data.materials.append(MAT[inner[0]])
        bm = _sbm.new()
        bv = [bm.verts.new(v) for v in vs]
        for k, f in enumerate(fs):
            q = bm.faces.new([bv[i] for i in f])
            q.smooth = True
            q.material_index = 1 if inner and k % n in inner[1] else 0
        _sbm.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
        _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(o.data); bm.free()
        return big(o)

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

    limb = lambda pts, rad, mat=PALE, n=8: big(sg_sweep(nm(), [V(p) for p in pts], rad, mat, n))
    GLYPH = {"C": [[(1, .86), (.62, 1), (.22, .92), (0, .62), (0, .36), (.22, .07), (.62, 0), (1, .13)]], "I": [[(.5, 0), (.5, 1)], [(.18, 1), (.82, 1)], [(.18, 0), (.82, 0)]], "T": [[(0, 1), (1, 1)], [(.5, 1), (.5, 0)]],
             "Y": [[(0, 1), (.5, .5)], [(1, 1), (.5, .5), (.5, 0)]], "R": [[(0, 0), (0, 1), (.7, .97), (.92, .75), (.7, .52), (0, .5)], [(.4, .5), (1, 0)]], "V": [[(0, 1), (.5, 0), (1, 1)]], "E": [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, .52), (.75, .52)]]}

    def word(s, x, y, z, h, w, gap, thick, mat=INK):
        """Brushed letters on a board facing -y, their middle at x."""
        o = []
        x0 = x - (len(s) * w + (len(s) - 1) * gap) / 2
        for i, c in enumerate(s):
            for st in GLYPH[c]:
                o.append(big(beam([(x0 + i * (w + gap) + u * w, y, z + v * h) for u, v in st], thick, .010, mat, up=UY, bev=0)))
        return o

    # ---------------------------------------------------------------- the Priory's bell
    def bell(patched):
        """A temple bell standing on its lip, z 0 to 1.32, .56 wide at the lip."""
        lo = SG_LOW
        o = [shell([(0, .56), (.10, .565), (.16, .53), (.50, .49), (.95, .45), (1.12, .37), (1.20, .20), (1.21, .02), (1.13, .02), (1.10, .16), (1.04, .31), (.92, .385), (.45, .425), (.12, .455), (.0, .47)], MOSS, 14 if lo else 24, (INK, {7, 8, 9, 10, 11, 12, 13}))]
        for z, r in ((.19, .528), (.60, .484), (.92, .457)):
            o.append(big(shell([(z - .022, r - .01), (z - .022, r + .018), (z + .022, r + .014), (z + .022, r - .02)], BRASS, 14 if lo else 24)))
        for a in range(0, 360, 30):  # the nipples of a temple bell, three rows
            for z, r in ((.69, .478), (.765, .470), (.84, .464)):
                if not lo:
                    o.append(big(ball((r * cos(R(a + 15)), r * sin(R(a + 15)), z), .026, BRASS, 6, 4)))
        for a in (0, 90, 180, 270):
            o.append(big(beam([(cos(R(a)) * r, sin(R(a)) * r, z) for r, z in ((.532, .2), (.500, .58))], .035, .012, BRASS, up=(cos(R(a)), sin(R(a)), 0), bev=0)))
        o.append(limb([(-.13, 0, 1.17), (-.15, 0, 1.30), (-.06, 0, 1.40), (.06, 0, 1.40), (.15, 0, 1.30), (.13, 0, 1.17)], [.05, .045, .05, .05, .045, .05], BRASS, 6))
        crack = [(-62, -.01), (-57, .10), (-66, .22), (-56, .36), (-63, .50), (-58, .60)]
        rr = lambda z: .575 - .13 * max(0, min(1, z / .55)) ** .6 + .02
        pts = [V((cos(R(a)) * rr(z), sin(R(a)) * rr(z), z)) for a, z in crack]
        o.append(limb(pts, [.034, .030, .026, .022, .016, .006], INK, 5))
        if patched:
            for a, z, t in ((-60, .13, 12), (-61, .40, -10)):
                d = V((cos(R(a)), sin(R(a)), 0)); s = V((-d.y, d.x, 0)); up = V((0, 0, sin(R(t))))
                c = d * (rr(z) + .012) + V((0, 0, z))
                o.append(big(beam([c - s * .16 - up * .16 - d * .02, c, c + s * .16 + up * .16 - d * .02], .050, .016, RED if z < .2 else BRASS, up=d, bev=0)))
                for k in (-1, 1):
                    o.append(big(ball(c + (s + up) * .115 * k + d * .010, .024, PALE, 7, 4)))
        return o

    if "bell" in want:
        tilt = M4.Translation((0, -.10, .555)) @ M4.Rotation(R(-97), 4, "X") @ M4.Rotation(R(8), 4, "Z")
        o = tf(bell(False), tilt)
        # the novice: shaved head on his folded arms at the bell's mouth, dead to the world
        SKIN = "skin_gag"
        o.append(soft([ball((0, -.02, .335), .30, PALE, 12, 8, (1.05, 1.5, .62)), ball((-.02, .45, .33), .29, PALE, 12, 8, (1.05, 1.5, .70))], .03, 520, lambda c, n: INDIGO))
        for s in (1, -1):
            o.append(limb([(s * .27, -.08, .34), (s * .34, -.36, .20), (s * .05, -.50 - .03 * s, .175)], [.10, .10, .085], BLUE, 8))
            o.append(limb([(s * .06, -.50 - .03 * s, .175), (-s * .08, -.52 - .03 * s, .175)], [.055, .05], SKIN, 6))
        hd = V((.02, -.43, .40))
        o.append(soft([ball(hd, .165, PALE, 14, 10, (.94, 1.0, 1.06)), ball(hd + V((0, -.05, -.07)), .115, PALE, 12, 8), ball(hd + V((0, -.165, -.02)), .030, PALE, 8, 6), ball(hd + V((.155, .02, -.02)), .042, PALE, 8, 6, (.5, 1, 1.2)), ball(hd + V((-.155, .02, -.02)), .042, PALE, 8, 6, (.5, 1, 1.2))], .012, 900, lambda c, n: SKIN, 3))
        for s in (1, -1):  # shut eyes, and eyebrows that say it is a good dream
            o.append(limb([hd + V((s * .095, -.128, .012)), hd + V((s * .062, -.156, -.006)), hd + V((s * .030, -.166, .010))], [.006, .009, .006], INK, 5))
            o.append(limb([hd + V((s * .100, -.128, .062)), hd + V((s * .062, -.150, .078)), hd + V((s * .032, -.158, .066))], [.007, .011, .007], BARK, 5))
        o.append(big(ball(hd + V((.018, -.158, -.092)), .027, INK, 8, 5, (1, .6, 1.1))))
        o.append(big(ball(hd + V((-.045, -.225, -.015)), .062, SKY, 10, 7)))  # the snore
        for x, y, k in ((-.80, .25, 1), (-.66, .75, .8), (.78, .10, .9), (.72, .72, 1.1), (.52, -.42, .6), (-.56, -.30, .7)):  # the grass it fell in
            for j in range(3 if SG_LOW else 5):
                a = j * 1.3 + x * 5
                d = V((cos(a) * .12, sin(a) * .12, 0))
                b = V((x, y, -.04)) + d * .3
                o.append(big(sg_sweep(nm(), [b, b + d * .5 * k + V((0, 0, .20 * k)), b + d * 1.6 * k + V((0, 0, .36 * k))], [.030, .024, .004], MOSS, 4)))
        sg_plain("gag_bell_novice", o)
        # hung: the origin is the top of its loop
        sg_plain("gag_bell_mended", tf(bell(True), M4.Translation((0, 0, -1.44))))

    # ---------------------------------------------------------------- the sheep
    if "sheep" in want:
        def sheep():
            rr = __import__("random").Random(6)
            w = [ball((0, .05, .60), .30, PALE, 12, 8, (.92, 1.45, .92))]
            for i in range(26):
                z = 1 - 2 * (i + .5) / 26
                a = 2.4 * i
                q = V((cos(a) * (1 - z * z) ** .5 * .27, .05 + sin(a) * (1 - z * z) ** .5 * .42, .62 + z * .25))
                w.append(ball(q, rr.uniform(.105, .14), PALE, 8, 6))
            w += [ball((0, -.46, .83), .15, PALE, 9, 7), ball((0, -.40, .74), .17, PALE, 9, 7), ball((0, .58, .66), .075, PALE, 8, 6)]
            o = [soft(w, .028, 1900, lambda c, n: SKY if n.z < -.45 else PALE, 2)]
            h = V((0, -.60, .80))
            f = [ball(h, .115, DARK, 10, 8, (.86, 1.0, 1.05)), ball(h + V((0, -.12, -.075)), .080, DARK, 10, 8, (.9, 1.2, .9))] + [limb([h + V((s * .08, .02, .03)), h + V((s * .20, .03, .0)), h + V((s * .25, .02, -.05))], [.045, .042, .018], DARK, 7) for s in (1, -1)]
            o.append(soft(f, .014, 640, lambda c, n: TIM, 3))
            for s in (1, -1):
                o += [big(ball(h + V((s * .066, -.088, .040)), .031, PALE, 8, 6)), big(ball(h + V((s * .073, -.112, .036)), .016, INK, 7, 5)), limb([h + V((s * .030, -.110, .072)), h + V((s * .108, -.072, .072))], [.011, .011], TIM, 5)]  # lids half down: he has seen parishioners before
                o.append(big(ball(h + V((s * .024, -.212, -.062)), .010, INK, 5, 4)))
                for y in (-.26, .36):
                    o += [limb([(s * .15, y, .42), (s * .155, y - .01, .22), (s * .155, y, .07)], [.055, .040, .036], TIM, 7), big(turned((s * .155, y - .008, 0), [(0, .050), (.03, .052), (.08, .040)], INK, 7))]
            return o, h
        sg_plain("gag_sheep", sheep()[0])
        o, h = sheep()
        # the mitre: two stiff leaves of paper and a red band
        p = h + V((0, .045, .135))
        for y, t in ((-.040, -.10), (.050, .12)):
            q = [p + V((x, y + abs(x) * -.2 * (1 if y > 0 else -1), z)) for x, z in ((-.100, -.03), (.100, -.03), (.122, .12), (0, .29), (-.122, .12))]
            q2 = [v + V((0, .022, 0)) for v in q]
            o.append(big(sg_solid(sg_grid(nm(), [q, q2], PALE, closed=True))))
        o.append(big(shell([(-.045, .118), (-.045, .132), (.012, .134), (.012, .118)], RED, 14)))
        tf(o[-1:], M4.Translation(p + V((0, .012, 0))) @ M4.Diagonal((.86, .72, 1, 1)))
        o.append(limb([p + V((0, -.062, .02)), p + V((0, -.060, .20))], [.012, .012], BRASS, 5))
        o.append(limb([p + V((-.05, -.060, .125)), p + V((.05, -.060, .125))], [.012, .012], BRASS, 5))
        for s in (1, -1):  # the stole, down both sides
            o.append(big(sg_sweep(nm(), [V((s * .04, -.40, 1.015)), V((s * .20, -.37, .96)), V((s * .335, -.34, .74)), V((s * .355, -.34, .44))], [.062, .062, .062, .066], RED, 4, flat=.25, up=lambda q, s=s: V((s, 0, .7)))))
            o.append(limb([(s * .372, -.375, .50), (s * .372, -.305, .50)], [.012, .012], BRASS, 5))
        o += [limb([(.44, -.62, 0), (.44, -.60, 1.10), (.44, -.62, 1.28), (.44, -.72, 1.36), (.44, -.82, 1.30), (.44, -.80, 1.20), (.44, -.73, 1.20)], [.022, .022, .024, .024, .022, .020, .016], BRASS, 6), big(turned((.44, -.62, -.02), [(0, .13), (.05, .11), (.07, .04)], STONE, 8))]  # a crook stood in a stone, since he has no hands
        sg_plain("gag_sheep_bishop", o)

    # ---------------------------------------------------------------- the Professor of Being Hit
    if "prof" in want:
        g = 8 if SG_LOW else 12
        o = [beam([(0, 0, -.30), (0, 0, 1.70)], .085, .085, BARK, up=UY, bev=.015), turned((0, 0, 0), [(.52, .05), (.56, .20), (.75, .245), (1.0, .255), (1.35, .245), (1.52, .19), (1.62, .10)], STRAW, g)]
        for z, m in ((.70, INDIGO), (1.0, RED), (1.30, INDIGO)):
            o.append(big(shell([(z - .035, .23), (z - .035, .272), (z + .035, .272), (z + .035, .23)], m, g)))
        o.append(limb([(-.68, 0, 1.40), (.68, 0, 1.40)], [.055, .055], BARK, 7))
        for s in (1, -1):  # straw hands
            o.append(big(tf([turned((0, 0, 0), [(0, .058), (.05, .085), (.15, .11), (.17, .03)], STRAW, 7)], M4.Translation((s * .60, 0, 1.40)) @ M4.Rotation(R(90 * s), 4, "Y"))[0]))
        # the gown, in ink, open at the front, in tatters of long service
        rows = []
        A = [-62 + 304 * i / (9 if SG_LOW else 16) + 0 for i in range((9 if SG_LOW else 16) + 1)]
        for r, z in ((.17, 1.60), (.27, 1.48), (.31, 1.15), (.36, .80), (.42, .50)):
            rows.append([V((cos(R(a)) * r * (1 + .05 * (i % 2)), sin(R(a)) * r * (1 + .05 * (i % 2)), z + (.05 * ((i * 7) % 3 - 1) if z < .6 else 0))) for i, a in enumerate(A)])
        inn = [[v - V((v.x, v.y, 0)).normalized() * .018 for v in r] for r in rows]
        loop = [a + b[::-1] for a, b in zip(rows, inn)]
        o.append(big(sg_solid(sg_grid(nm(), loop, TIM, closed=True))))
        o.append(turned((0, 0, 0), [(1.60, .12), (1.70, .185), (1.88, .205), (2.02, .175), (2.10, .10)], STRAW, g))
        # face: brass spectacles on two stitched crosses, a moustache of straw, and one bandage
        for s in (1, -1):
            c = V((s * .082, -.195, 1.90))
            o.append(big(tf([shell([(-.012, .054), (-.012, .072), (.012, .072), (.012, .054)], BRASS, 9 if SG_LOW else 14)], M4.Translation(c) @ M4.Rotation(R(90), 4, "X") @ M4.Rotation(0, 4, "Y"))[0]))
            for k in (1, -1):
                o.append(big(beam([c + V((-.026, .004, -.026 * k)), c + V((.026, .004, .026 * k))], .009, .012, INK, up=UY, bev=0)))
            o.append(limb([(s * .01, -.215, 1.80), (s * .09, -.205, 1.785), (s * .15, -.165, 1.82)], [.028, .024, .006], PALE, 6))
            o.append(limb([(s * .150, -.180, 1.905), (s * .205, -.02, 1.91)], [.010, .010], BRASS, 5))
        o.append(limb([(-.022, -.205, 1.905), (.022, -.205, 1.905)], [.010, .010], BRASS, 5))
        # the square cap and its tassel
        cap = [turned((0, 0, 0), [(-.05, .198), (.06, .180)], TIM, g), beam([(-.29, 0, .075), (.29, 0, .075)], .29, .018, TIM, bev=0), ball((0, 0, .098), .026, BRASS, 7, 4), limb([(0, 0, .100), (.20, -.20, .104), (.245, -.245, .06), (.25, -.25, -.12)], [.011, .011, .011, .012], BRASS, 5), limb([(.25, -.25, -.10), (.25, -.25, -.22)], [.016, .034], BRASS, 6)]
        o += tf(big(cap), M4.Translation((0, 0, 2.07)) @ M4.Rotation(R(-9), 4, "Y") @ M4.Rotation(R(6), 4, "X") @ M4.Rotation(R(14), 4, "Z"))
        o.append(limb([(.66, -.06, 1.30), (.74, -.26, 1.92)], [.018, .012], WOOD, 5))  # his pointer
        o += [big(turned((-.62, 0, 0), [(1.28, .035), (1.30, .035)], RED, 5))]
        for k, (x, z) in enumerate(((-.16, 1.18), (.15, .86))):  # where he has been taught
            a = R(-90 + x * 200)
            c = V((cos(a) * .262, sin(a) * .262, z))
            for t in (1, -1):
                o.append(big(beam([c + V((-.05, 0, -.03 * t)), c + V((.05, 0, .03 * t))], .016, .012, PALE, up=UY, bev=0)))
        sg_plain("gag_straw_professor", o)

    # ---------------------------------------------------------------- the horse, for two
    if "horse" in want:
        body = [ball((0, y, z), r, INDIGO, 12, 8, (1, 1.05, 1)) for y, z, r in ((-.62, 1.10, .31), (-.36, 1.06, .32), (-.08, 1.00, .30), (.20, 1.00, .31), (.50, 1.06, .33), (.70, 1.02, .28))]
        neck = [limb([(0, -.66, 1.18), (0, -.86, 1.48), (0, -.96, 1.70)], [.24, .19, .17], INDIGO, 10)]
        head = [ball((0, -1.02, 1.76), .185, INDIGO, 12, 9, (.95, 1.1, 1)), limb([(0, -1.06, 1.74), (0, -1.36, 1.58)], [.17, .13], INDIGO, 10), ball((0, -1.42, 1.555), .145, INDIGO, 12, 9, (1.05, .95, .95))]
        def cloth(c, n):
            if c.y < -1.34:
                return SKY
            if c.y > -.45 and (c - V((.30, .35, 1.12))).length < .17 or (c - V((-.30, .10, .98))).length < .15:
                return SKY  # patches
            return INDIGO if n.z < -.55 else BLUE
        o = [soft(body + neck + head, .034, 2300, cloth, 3)]
        for s in (1, -1):
            o.append(limb([(s * .09, -.93, 1.90), (s * .15, -.92, 2.03), (s * .13, -.95, 2.13)], [.055, .060, .012], BLUE, 7))
            c = V((s * .172, -1.10, 1.80))
            o += [big(tf([turned((0, 0, 0), [(-.02, .062), (.012, .066), (.020, .050)], PALE, 10)], M4.Translation(c) @ M4.Rotation(R(82 * s), 4, "Y") @ M4.Rotation(R(0), 4, "X"))[0])]  # button eyes
            for k in (1, -1):
                o.append(big(ball(c + V((s * .022, k * .018, 0)), .012, INK, 5, 4)))
            o.append(big(ball((s * .07, -1.545, 1.60), .024, INK, 7, 5)))
        o.append(limb([(-.105, -1.50, 1.47), (0, -1.545, 1.45), (.105, -1.50, 1.47)], [.010, .014, .010], INK, 5))
        for t in (-.06, .0, .06):  # teeth
            o.append(big(beam([(t, -1.553 + abs(t) * .4, 1.462), (t, -1.548 + abs(t) * .4, 1.425)], .024, .012, PALE, up=UY, bev=0)))
        for i in range(7 if SG_LOW else 9):  # a mane of yarn
            t = i / (6 if SG_LOW else 8)
            p = V((0, -.98 + .36 * t, 1.93 - .60 * t ** 1.1))
            s = 1 if i % 2 else -1
            o.append(limb([p + V((0, .02, -.02)), p + V((s * .12, .14, .06)), p + V((s * .20, .17, -.16))], [.070, .080, .025], RED if i % 3 == 1 else PALE, 6))
        for i in range(3):
            o.append(limb([(0, .94, 1.12), (.05 * (i - 1), 1.12, 1.10), (.09 * (i - 1), 1.18, .82), (.07 * (i - 1), 1.14, .62)], [.045, .055, .050, .012], (PALE, RED, PALE)[i], 6))
        # the join in the middle, buttoned; and the four legs, which are two people's
        o.append(big(tf([shell([(-.024, .285), (-.024, .325), (.024, .325), (.024, .285)], SKY, 12 if SG_LOW else 18)], M4.Translation((0, .06, 1.0)) @ M4.Rotation(R(90), 4, "X"))[0]))
        for a in (20, 55, 90, 125, 160):
            o.append(big(tf([turned((0, 0, 0), [(-.01, .034), (.016, .034), (.022, .02)], BRASS, 8)], M4.Translation((cos(R(a)) * .325, .06, 1.0 + sin(R(a)) * .325)) @ M4.Rotation(R(90 - a), 4, "Y"))[0]))
        for y, cols, st in ((-.52, (WOOD, TIM), .10), (.52, (TIM, BARK), -.06)):
            for s in (1, -1):
                f = st * s
                o += [limb([(s * .15, y, .98), (s * .155, y - .02 - f * .4, .55), (s * .155, y + f, .16)], [.155, .125, .098], BLUE, 9),
                      big(turned((s * .155, y + f, 0), [(.13, .108), (.19, .112)], SKY, 9)),
                      limb([(s * .155, y + f, .20), (s * .155, y + f, .07)], [.070, .066], cols[0], 7),
                      soft([ball((s * .155, y + f - .02, .055), .075, WOOD, 9, 6, (.9, 1.1, .8)), ball((s * .16, y + f - .13, .042), .068, WOOD, 9, 6, (.95, 1.3, .66))], .014, 170, lambda c, n, m=cols[1]: INK if c.z < .018 else m, 2)]
        sg_plain("gag_horse_blue", o)

    # ---------------------------------------------------------------- the drain marked RIVER
    if "drain" in want:
        o = [beam([(-.80, .22, .50), (.80, .22, .50)], .24, .54, STONE, bev=.05), beam([(-.92, .20, 1.10), (.92, .20, 1.10)], .32, .075, DARK, bev=.03), beam([(-.92, .0, -.02), (.92, .0, -.02)], .50, .07, DARK, bev=.03)]
        W = [(-.46, .36), (-.40, .20), (-.20, .13), (0, .115), (.20, .13), (.40, .20), (.46, .36)]
        lip = [V((x, -.045, z)) for x, z in W] + [V((x, -.045, z + .30)) for x, z in ((.30, .10), (0, .075), (-.30, .10))]
        mouth = [V((x * .97, -.035, z)) for x, z in W] + [V((.30, -.035, .42)), V((0, -.035, .395)), V((-.30, -.035, .42))]
        o.append(big(sg_solid(sg_grid(nm(), [mouth, [v + V((0, .06, 0)) for v in mouth]], INK, closed=True))))
        lp = [V((x, -.055, z)) for x, z in [(-.48, .37), (-.41, .19), (-.20, .11), (0, .095), (.20, .11), (.41, .19), (.48, .37), (.30, .435), (0, .410), (-.30, .435), (-.48, .37)]]
        o.append(limb(lp, [.040] * len(lp), DARK, 6))
        for i, x in enumerate((-.30, -.15, 0, .15, .30)):  # the grate: its teeth
            o.append(big(beam([(x, -.055, .425 - (.018 if x == 0 else 0)), (x, -.055, .125 + abs(x) ** 2 * .7)], .020, .020, TRIM, up=UY, bev=0)))
        for s in (1, -1):  # somebody's chalk
            c = V((s * .27, -.03, .70))
            ring = [c + V((cos(R(a)) * .105, 0, sin(R(a)) * .115)) for a in range(0, 361, 45 if SG_LOW else 30)]
            o += [limb(ring, [.016] * len(ring), PALE, 5), big(ball(c + V((-.030, -.004, -.030)), .040, PALE, 8, 5, (1, .5, 1))), big(beam([c + V((-.13, 0, .165 + .035 * s)), c + V((.13, 0, .165 - .035 * s))], .022, .014, PALE, up=UY, bev=0))]
        o.append(limb([(-.015, -.035, .66), (.05, -.035, .54), (-.03, -.035, .52)], [.013, .015, .013], PALE, 5))
        # what comes out of it
        o.append(big(sg_sweep(nm(), [V((0, -.02, .19)), V((.01, -.13, .15)), V((.0, -.20, .055)), V((-.03, -.50, .058)), V((.05, -.86, .02))], [.24, .22, .22, .25, .30], BLUE, 8, flat=.10, up=lambda q: V((0, -.4, 1)))))
        for x, y, l in ((-.12, -.22, .16), (.10, -.34, .22), (-.04, -.52, .20)):
            o.append(big(beam([(x, y, .083), (x + .02, y - l, .083)], .014, .006, SKY, bev=0)))
        # the board, nailed on by the town
        b = [beam([(-.62, -.10, 1.34), (.62, -.10, 1.34)], .024, .150, STRAW, bev=.01), *word("RIVER", 0, -.128, 1.25, .18, .135, .075, .021)]
        b += [big(ball((s * .56, -.126, 1.34), .018, TRIM, 6, 4)) for s in (1, -1)]
        o += tf(b, M4.Translation((0, 0, 1.34)) @ M4.Rotation(R(3.5), 4, "Y") @ M4.Translation((0, 0, -1.34)))
        o += [beam([(s * .50, .0 - .045, 1.0), (s * .50, -.045, 1.44)], .035, .03, WOOD, up=UY, bev=0) for s in (1, -1)]
        sg_plain("gag_drain_river", o)

    # ---------------------------------------------------------------- small things
    if "small" in want:
        # the goldfish, blue and thrilled; its middle is the origin and it faces -y
        body = [ball((0, 0, 0), .070, BLUE, 12, 9, (.80, 1.35, 1)), ball((0, -.065, .004), .050, BLUE, 10, 8, (.95, 1, .95)), ball((0, .085, .006), .030, BLUE, 8, 6, (.7, 1.6, .9))]
        o = [soft(body, .007, 620, lambda c, n: PALE if n.z < -.55 else SKY if n.z < -.1 else BLUE, 2)]
        up = V((1, 0, 0))
        for d in ((0, .17, .085), (0, .18, -.055), (0, .195, .015)):
            o.append(big(sg_sweep(nm(), [V((0, .105, .006)), V((0, .105, .006)) * .4 + V(d) * .6, V(d)], [.016, .042, .008], SKY, 6, flat=.22, up=up)))
        o.append(big(sg_sweep(nm(), [V((0, -.035, .058)), V((0, .015, .100)), V((0, .075, .078))], [.014, .034, .006], SKY, 6, flat=.22, up=up)))
        for s in (1, -1):
            o += [big(sg_sweep(nm(), [V((s * .045, -.020, -.025)), V((s * .085, .015, -.045)), V((s * .110, .050, -.050))], [.010, .026, .006], SKY, 6, flat=.25)), big(ball((s * .044, -.085, .026), .024, PALE, 9, 7)), big(ball((s * .056, -.100, .028), .013, INK, 7, 5))]
        o.append(big(ball((0, -.113, -.012), .016, INK, 8, 5, (1.3, .7, 1))))
        sg_plain("gag_goldfish", o)

        # Jenny's flask of the Foss, and her ambassador
        g = 9 if SG_LOW else 14
        o = [turned((0, 0, 0), [(0, .085), (.02, .100), (.10, .112), (.17, .095), (.215, .050), (.27, .044), (.275, .055), (.295, .055)], SKY, g), big(shell([(.045, .104), (.045, .118), (.075, .119), (.075, .106)], INDIGO, g)), big(shell([(.215, .045), (.215, .058), (.232, .058), (.232, .045)], STRAW, g))]
        o.append(limb([(.04, -.045, .222), (.075, -.085, .19), (.085, -.10, .14)], [.007, .008, .009], STRAW, 5))
        o.append(big(beam([(.085, -.115, .145), (.09, -.125, .085)], .026, .004, PALE, up=UY, bev=0)))
        f = V((0, -.005, .330))
        frog = [ball(f, .058, MOSS, 10, 8, (1.12, 1, .78)), ball(f + V((.034, -.012, .040)), .024, MOSS, 8, 6), ball(f + V((-.034, -.012, .040)), .024, MOSS, 8, 6), ball(f + V((0, .01, -.03)), .046, MOSS, 8, 6)]
        o.append(soft(frog, .0065, 560, lambda c, n: STRAW if c.z < f.z - .006 and n.y < -.2 else "frog", 2))
        for s in (1, -1):
            o += [big(ball(f + V((s * .037, -.032, .046)), .014, PALE, 8, 6)), big(ball(f + V((s * .038, -.043, .046)), .008, INK, 6, 4)), limb([f + V((s * .048, -.02, -.03)), f + V((s * .062, -.048, -.036)), f + V((s * .055, -.058, -.062))], [.012, .011, .013], "frog", 6)]
        o.append(limb([f + V((-.044, -.044, .002)), f + V((0, -.060, -.008)), f + V((.044, -.044, .002))], [.004, .0055, .004], INK, 5))
        cr = [big(shell([(0, .020), (0, .027), (.014, .028), (.014, .020)], BRASS, 9))] + [big(turned((cos(R(a)) * .0235, sin(R(a)) * .0235, 0), [(.010, .008), (.032, .004)], BRASS, 4)) for a in range(0, 360, 72)]
        o += tf(cr, M4.Translation(f + V((0, .006, .040))) @ M4.Rotation(R(8), 4, "Y"))
        sg_plain("gag_flask_frog", o)

        # the royal stamp, and what it was borrowed for
        crest = lambda z, k, m: [big(limb([(cos(R(a)) * .052 * k, sin(R(a)) * .052 * k, z) for a in range(0, 361, 45)], [.006 * k] * 9, m, 5)), big(ball((0, 0, z), .018 * k, m, 7, 4, (1, 1, .5)))] + [big(limb([(cos(R(a)) * .020 * k, sin(R(a)) * .020 * k, z), (cos(R(a)) * .043 * k, sin(R(a)) * .043 * k, z)], [.006 * k, .008 * k], m, 5)) for a in (90, 210, 330)]
        o = [turned((0, 0, 0), [(0, .20), (.012, .225), (.022, .215)], BLUE, 12 if SG_LOW else 18)]
        n = 12 if SG_LOW else 22
        def short(c, k, rot=0.0):
            rows = []
            for z, r in ((0, .92), (.012, 1), (.026, 1), (.034, .90)):
                rows.append([V((cos(2 * pi * i / n) * .084 * k * r * (1.06 if i % 2 else .97), sin(2 * pi * i / n) * .084 * k * r * (1.06 if i % 2 else .97), z)) for i in range(n)])
            return tf([big(sg_solid(sg_grid(nm(), rows, "crust", closed=True)))] + crest(.0345, k, STRAW), M4.Translation(c) @ M4.Rotation(rot, 4, "Z"))
        o += short((-.075, -.045, .022), 1.0) + short((.070, .065, .022), 1.0, 1) + tf(short((0, 0, 0), .96, 2), M4.Translation((-.045, .075, .066)) @ M4.Rotation(R(9), 4, "X"))
        st = [turned((0, 0, 0), [(0, .066), (.035, .070), (.045, .060), (.055, .030), (.10, .024), (.14, .034), (.175, .036), (.195, .018)], BRASS, 9 if SG_LOW else 14)] + tf(crest(0, 1, PALE), M4.Identity(4)) + [big(shell([(.070, .024), (.070, .034), (.085, .034), (.085, .024)], RED, 9))]
        o += tf(big(st), M4.Translation((.135, -.075, .036)) @ M4.Rotation(R(7), 4, "Y"))
        sg_plain("gag_stamp_shortbread", o)

        # the school's slate: MISS PEGG IS A OWL, drawn by a child who can draw
        o = [beam([(-.36, 0, .50), (.36, 0, .50)], .016, .44, "slate", bev=.004)]
        for x0, z0, x1, z1 in ((-.40, .05, .40, .05), (-.40, .95, .40, .95)):
            o.append(big(beam([(x0, -.004, z0), (x1, -.004, z1)], .030, .034, WOOD, bev=0)))
        for s in (1, -1):
            o.append(big(beam([(s * .375, -.004, .0), (s * .375, -.004, .98)], .034, .028, WOOD, up=UY, bev=0)))
        ch = lambda pts, r=.011: big(beam([(x, -.022, z) for x, z in pts], r, .006, PALE, up=UY, bev=0))
        arc = lambda cx, cz, rx, rz, a, b, k=9: [(cx + rx * cos(R(a + (b - a) * i / k)), cz + rz * sin(R(a + (b - a) * i / k))) for i in range(k + 1)]
        o += [ch(arc(0, .42, .20, .27, -230, 50, 12)), ch([(-.13, .63), (-.17, .76), (-.06, .70), (.06, .70), (.17, .76), (.13, .63)]), ch(arc(-.075, .60, .058, .058, 0, 360)), ch(arc(.075, .60, .058, .058, 0, 360)), ch([(-.02, .55), (0, .505), (.02, .55)]), ch(arc(0, .81, .055, .050, 0, 360, 8)), ch([(-.018, .60), (.018, .60)]),
              ch(arc(-.05, .38, .05, .045, 200, 340, 4), .008), ch(arc(.05, .38, .05, .045, 200, 340, 4), .008), ch(arc(0, .30, .05, .045, 200, 340, 4), .008), ch([(-.09, .16), (-.06, .12)]), ch([(-.05, .16), (-.05, .12)]), ch([(.05, .16), (.05, .12)]), ch([(.09, .16), (.06, .12)]), ch([(.23, .30), (.30, .62)], .009), ch([(-.30, .14), (.30, .14)], .008)]
        o += [big(ball((s * .075, -.026, .598), .015, PALE, 6, 4, (1, .4, 1))) for s in (1, -1)]
        lean = M4.Translation((0, .03, 0)) @ M4.Rotation(R(-9), 4, "X")
        o = tf([q for q in o if q], lean) + [beam([(0, .36, .015), (0, .185, .72)], .030, .016, WOOD, up=UY, bev=0), big(turned((.30, -.10, 0), [(0, .014), (.05, .014)], PALE, 6))]
        sg_plain("gag_slate_owl", o)

    # ---------------------------------------------------------------- the heron, who is on a job
    if "heron" in want:
        b = [ball((0, .06, .74), .145, SKY, 12, 9, (.85, 1.55, .95)), limb([(0, .16, .74), (0, .34, .66), (0, .44, .60)], [.10, .065, .02], SKY, 8), limb([(0, -.10, .80), (0, -.24, .92), (0, -.20, 1.06), (0, -.13, 1.16), (0, -.17, 1.27)], [.095, .060, .046, .042, .052], SKY, 9), ball((0, -.20, 1.305), .062, SKY, 10, 8, (.85, 1.25, .9))]
        o = [soft(b, .013, 1300, lambda c, n: PALE if (n.y < -.25 and c.z > .74 and c.y < -.05) or c.z > 1.24 else BLUE if c.y > .22 or (abs(n.x) > .5 and c.z < .80 and c.y > .0) else SKY, 2)]
        o += [limb([(0, -.262, 1.303), (0, -.36, 1.288), (0, -.50, 1.262)], [.026, .018, .004], BRASS, 6)]
        for s in (1, -1):
            o += [big(ball((s * .046, -.240, 1.318), .014, GLOW, 7, 5)), big(ball((s * .053, -.248, 1.318), .008, INK, 5, 4)), limb([(s * .030, -.268, 1.338), (s * .052, -.215, 1.332)], [.008, .010], INK, 5)]
            o.append(big(sg_sweep(nm(), [V((s * .105, -.06, .80)), V((s * .135, .12, .76)), V((s * .085, .36, .64))], [.07, .105, .015], BLUE, 6, flat=.24, up=lambda q, s=s: V((s, 0, .25)))))
        o += [limb([(.035, .07, .64), (.030, .09, .36), (.030, .05, .02)], [.026, .016, .014], TIM, 6), big(ball((.030, .088, .36), .020, TIM, 6, 5)), limb([(-.040, .06, .64), (-.045, -.06, .50), (-.030, .05, .46)], [.026, .017, .012], TIM, 6)]
        for a in (-90, -50, -130, 90):
            o.append(limb([(.030, .05, .015), (.030 + cos(R(a)) * .10, .05 + sin(R(a)) * .10, .010)], [.012, .006], TIM, 5))
        for i in range(3):
            o.append(limb([(.03 * (i - 1), .02, .035 + .43), (.03 * (i - 1) - .03, .035, .40)], [.007, .004], TIM, 4))
        # the hat, tied under the chin, and a red scarf: nobody at the weir suspects a thing
        hat = [turned((0, 0, 0), [(-.012, .165), (.0, .172), (.05, .105), (.095, .040), (.115, .008)], STRAW, 10 if SG_LOW else 16), big(shell([(.040, .108), (.040, .122), (.056, .100), (.056, .090)], RED, 10 if SG_LOW else 16))]
        o += tf(hat, M4.Translation((0, -.195, 1.352)) @ M4.Rotation(R(8), 4, "X"))
        for s in (1, -1):
            o.append(limb([(s * .075, -.19, 1.355), (s * .050, -.205, 1.27), (0, -.215, 1.235)], [.006, .006, .006], RED, 5))
        o += [big(tf([shell([(-.026, .040), (-.030, .062), (0, .072), (.028, .058), (.026, .040)], RED, 10)], M4.Translation((0, -.150, 1.135)) @ M4.Rotation(R(18), 4, "X"))[0]), big(sg_sweep(nm(), [V((.02, -.09, 1.13)), V((.06, .04, 1.10)), V((.05, .17, 1.13)), V((.08, .27, 1.09))], [.022, .036, .040, .030], RED, 6, flat=.25))]
        sg_plain("gag_heron", o)

    # ---------------------------------------------------------------- half a CITY each
    if "signs" in want:
        for name, s, w in (("gag_sign_cit", "CIT", 1.06), ("gag_sign_y", "Y", .52)):
            o = []
            for x in (-w * .82, w * .82):
                o += [beam([(x, 0, -.30), (x, 0, 2.62)], .080, .080, TIM, up=UY, bev=.02), beam([(x, 0, -.10), (x, 0, .14)], .16, .16, DARK, up=UY, bev=.03)]
            o += [beam([(-w - .14, 0, 1.36), (w + .14, 0, 1.36)], .06, .055, RED, bev=.015), beam([(-w - .20, 0, 2.52), (w + .20, 0, 2.52)], .07, .065, RED, bev=.015), beam([(-w, -.055, 1.94), (w, -.055, 1.94)], .030, .44, PALE, bev=.012)]
            for z in (1.49, 2.39):
                o.append(big(beam([(-w - .02, -.075, z), (w + .02, -.075, z)], .032, .030, TIM, bev=0)))
            right = s == "CIT"
            o += word(s, 0 if not right else -.02, -.092, 1.66, .56, .42, .19, .052)
            # the board was sawn through between the T and the Y
            sx = (w if right else -w)
            saw = [V((sx + (.035 if k % 2 else -.035), -.058, 1.52 + .84 * k / 8)) for k in range(9)]
            o.append(limb(saw, [.036] * 9, STRAW, 5))
            o += sg_gable_roof(nm(), 2 * w + .30, .42, 2.60, .30, .20, BLUE, TIM, TRIM, step=.28, lift=.12, ends=.16, thick=.07)
            sg_plain(name, o)


_oni_gags()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
