"""The Midnight Noodle House (batch 15): what stands about in that hall, and Auntie Dashi's ladle.
Metres, true size, origin on the ground, front to -y here (+Z in the file). The ladle's grip is at the origin, its pole along z (y in the file)."""


def _oni_noodle():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    from mathutils import Matrix as M4
    want = os.environ.get("SG_SETS", "cat,pot,bowl,rack,ladle").split(",")
    PAINT = {"iron_grey": "85878F", "iron_dark": "62656F", "shadow": "17181D", "verdigris": "566B4A", "cloth_bone": "E6DDC8", "leather": "7A5E48", "cloth_soot": "4A3A2E", "bone_ivory": "C4A868",
             "cloth_slate": "46527A", "iron_black": "2C3148", "robe_charcoal": "343344", "blood_dark": "B23A2B", "ember": "FFCB7A", "steel": "B8904A", "cloth_navy": "2C3557", "cloth_ash": "8E9AB4"}
    for new in ("rust", "brick", "brick2", "broth", "noodle", "leek"):  # names of its own, made like the others
        if new not in MAT:
            civ_mat("leather")
            MAT[new] = MAT["leather"].copy()
            MAT[new].name = new
    for new, hx in (("rust", "B8683A"), ("brick", "8A4B3C"), ("brick2", "74433A"), ("broth", "C98A3E"), ("noodle", "E2C98C"), ("leek", "7E9A4E")):
        c_ = ns["lin"]("#" + hx)
        MAT[new].diffuse_color = c_
        MAT[new].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c_
    sg_paint(PAINT)
    N = sg_builder("nh")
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

    lim = lambda hi, lo: lo if SG_LOW else hi

    def noodle(p, w, m):
        """A hank over a rail: a flat band .02 thick with a wavy face."""
        rows = []
        for i, c in enumerate(p):
            d = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
            n = V((1, 0, 0)).cross(d).normalized() * .010
            u = [-1, 1] if SG_LOW else [-1, -.35, .35, 1]
            rows.append([c + V((w * k, 0, 0)) + n * (1.5 if abs(k) < 1 and k < 0 else 1) for k in u] + [c + V((w * k, 0, 0)) - n * (1.5 if abs(k) < 1 and k > 0 else 1) for k in u[::-1]])
        return big(sg_solid(sg_grid(nm(), rows, m, closed=True)))

    if "cat" in want:  # the house cat, a lucky cat off duty: white, rust and black, asleep on its own tail
        ring = [(cos(R(a)) * .165, sin(R(a)) * .125, .098 + .012 * sin(R(a))) for a in range(-150, 131, 20)]
        body = [ball(p, .100 + .014 * sin(pi * i / 14), PALE, 10, 8, (1, 1, .92)) for i, p in enumerate(ring)]
        body += [ball((0, .01, .075), .115, PALE, 10, 8, (1.1, .9, .62))]
        hd = V((-.085, -.165, .105))
        body += [ball(hd, .082, PALE, 12, 9, (1.12, 1, .90)), ball(hd + V((-.012, -.066, -.022)), .034, PALE, 8, 6, (1.35, .8, .8)), ball(hd + V((.085, .045, -.02)), .070, PALE, 8, 6)]
        body += [ball((-.03, -.225, .032), .036, PALE, 8, 6, (1.7, 1, .8))]

        def coat(c, n):
            if c.z < .035: return PALE
            if (c - V((.13, .10, .19))).length < .125 or (c - (hd + V((.055, .02, .06)))).length < .062: return "rust"
            if (c - V((-.14, .09, .18))).length < .100 or (c - (hd + V((-.070, .03, .05)))).length < .052: return INK
            return PALE
        o = [soft(body, .013, 900, coat, 5)]
        for s, m in ((1, "rust"), (-1, INK)):
            e = hd + V((s * .052, .010, .060))
            o.append(big(sg_sweep(nm(), [e, e + V((s * .010, .004, .030)), e + V((s * .020, .006, .062))], [.034, .024, 0], m, 6, flat=.5, up=UY, cap=False)))
            o.append(limb([hd + V((s * (.022 + x), -.090 + x * .42, .012 - d)) for x, d in ((0, 0), (.016, .010), (.034, .002))], [.0055, .0075, .0055], INK, 5))
        o.append(big(ball(hd + V((-.012, -.094, -.012)), .011, "rust", 7, 5, (1.2, .7, .8))))
        t = sg_curve([V((.215, .02, .07)), V((.250, -.10, .050)), V((.150, -.230, .045)), V((.02, -.275, .045)), V((-.120, -.270, .048))], 9)
        o.append(big(sg_sweep(nm(), t, [.040, .042, .042, .041, .040, .039, .038, .036, .030, .014], lambda i, j: INK if i >= 7 else "rust" if i in (3, 4) else PALE, lim(9, 6))))
        o.append(limb([hd + V((cos(R(a)) * .070, .060 + .012 * sin(R(a)), -.022 + sin(R(a)) * .070)) for a in range(200, 341, 28)], .0095, RED, 5))
        o.append(big(ball(hd + V((.030, -.050, -.078)), .018, BRASS, 8, 6)))
        sg_plain("hall_cat_asleep", tf(o, M4.Translation((0, 0, .010))))

    if "pot" in want:  # the great stockpot: it has not been empty since the house opened
        o = [turned((0, 0, 0), [(0, .50), (.40, .50)], INK, lim(14, 10))]
        n, rows = lim(14, 9), lim(4, 3)
        hh = .44 / rows
        for k in range(rows):
            for i in range(n):
                a = 360 * (i + .5 * (k % 2)) / n - 90
                d = abs((a + 90 + 180) % 360 - 180)
                if d < 27 and k < rows - 1:
                    continue  # the fire's mouth
                c = V((cos(R(a)) * .535, sin(R(a)) * .535, hh * (k + .5)))
                t = V((-sin(R(a)), cos(R(a)), 0)) * (pi * .535 / n * .94)
                o.append(big(beam([c - t, c + t], .068, hh * .46, ("brick", "brick", "brick2")[(i * 2 + k) % 3], bev=0)))
        for s in (1, -1):
            o.append(big(beam([(s * .285, -.52, 0), (s * .285, -.52, .44 - hh)], .045, .085, STONE, up=UY, bev=0)))
        o.append(big(beam([(-.36, -.535, .44 - hh * .5), (.36, -.535, .44 - hh * .5)], .085, hh * .5, STONE, bev=0)))
        o.append(big(ball((0, -.44, .125), .20, GLOW, 9, 5, (1.1, .5, .62))))
        for x, y, r, m in ((-.10, -.60, 14, BARK), (.09, -.58, -10, WOOD), (.0, -.63, 3, BARK)):
            t = V((sin(R(r)), cos(R(r)), .12 if m == WOOD else .05)) * .19
            o.append(limb([V((x, y, .055)) - t * .8, V((x, y, .055)) + t], .040, m, 6))
        for x, z, h in ((-.10, .12, .13), (.02, .14, .19), (.12, .10, .12)):
            o.append(big(sg_sweep(nm(), [V((x, -.50, z)), V((x + .01, -.50, z + h * .45)), V((x - .012, -.50, z + h))], [.045, .040, 0], GLOW, 6, cap=False)))
        g = lim(20, 12)
        o.append(shell([(.42, 0), (.42, .36), (.44, .47), (.56, .535), (.80, .555), (.98, .530), (1.005, .575), (1.045, .580), (1.05, .520), (1.01, .500), (.93, .50), (.925, 0)], DARK, g, inner=("broth", (10, 11))))
        o.append(big(shell([(.70, .550), (.70, .572), (.735, .572), (.735, .550)], BRASS, g)))
        for s in (1, -1):
            o.append(limb([(s * .545, -.10, .90), (s * .640, -.10, .885), (s * .655, 0, .850), (s * .640, .10, .885), (s * .545, .10, .90)], .021, BRASS, 6))
        for x, y, k in ((-.18, -.20, 1), (.22, .10, .8), (-.05, .24, .9)):  # what floats: eggs, leek, a knuckle bone
            o.append(big(ball((x, y, .935), .060 * k, PALE, 8, 5, (1.2, .9, .7))))
            if k != .8:
                o.append(big(ball((x, y - .012, .966 - .010 / k), .030 * k, GLOW, 7, 4, (1, 1, .55))))
        for x, y, r in ((.12, -.22, 20), (-.28, .06, 75), (.06, .02, 130), (.32, -.12, 60)):
            t = V((cos(R(r)), sin(R(r)), .05)) * .065
            o.append(limb([V((x, y, .938)) - t, V((x, y, .938)) + t], .026, "leek", 6))
        o.append(limb([(-.25, .12, .92), (-.36, .22, 1.13), (-.50, .34, 1.40)], [.024, .021, .024], WOOD, 6))  # the paddle left in it
        sg_plain("hall_stockpot", o)

    if "bowl" in want:  # under 150 triangles, chopsticks and all
        g = lim(9, 7)
        o = [shell([(0, .052), (.105, .125), (.105, .112), (.082, .100)], RED, g)]
        o.append(big(turned((0, 0, 0), [(.084, .093), (.100, .058)], "noodle", g)))
        o.append(big(sg_sweep(nm(), [V((.030, -.052, .092)), V((.036, -.058, .108))], .032, PALE, 6)))
        for s in (1, -1):
            o.append(big(sg_sweep(nm(), [V((.115 + .006 * s, .060 + .016 * s, .112)), V((-.150 + .004 * s, .010 + .020 * s, .118))], .0055, INK, 4)))
        sg_plain("hall_noodle_bowl", o)

    if "rack" in want:  # noodles hung to dry on two rails, some longer than others
        o = []
        for s in (1, -1):
            for t in (1, -1):
                o.append(big(beam([(s * .93, t * .27, 0), (s * .93, t * .015, 1.78)], .034, .034, WOOD, up=V((1, 0, 0)))))
            o.append(big(beam([(s * .93, -.215, .42), (s * .93, .215, .42)], .024, .030, BARK)))
            o.append(big(sg_sweep(nm(), [V((s * .93, 0, 1.55)), V((s * .93, 0, 1.68))], .062, STRAW, 7)))
        o.append(big(limb([(-1.0, 0, 1.63), (1.0, 0, 1.63)], .026, BARK, 7)))
        o.append(big(limb([(-1.0, -.155, .98), (1.0, -.155, .98)], .024, BARK, 7)))
        o.append(big(beam([(-.93, .20, .42), (.93, .20, .42)], .020, .032, BARK, bev=0)))
        for z, y0, n, base, r in ((1.63, 0, lim(11, 8), .56, .034), (.98, -.155, lim(9, 7), .66, .032)):
            for i in range(n):
                x = -.80 + 1.60 * i / (n - 1)
                w = 1.60 / (n - 1) * .40
                L = base + .05 * sin(i * 2.4) + (.07 if i % 4 == 1 else 0)
                m = "noodle" if i % 2 else PALE
                f = .016 * sin(i * 1.7)
                p = [V((x + f, y0 - r - .030, z - L)), V((x, y0 - r - .012, z - L * .45)), V((x, y0 - r, z - .02)), V((x, y0, z + r)), V((x, y0 + r, z - .02)), V((x, y0 + r + .012, z - L * .42)), V((x - f, y0 + r + .024, z - L * .90))]
                o.append(noodle(p, w, m))
        sg_plain("hall_noodle_rack", o)

    if "ladle" in want:  # Auntie Dashi's: a stockpot that got a longer handle, and a career
        o = [limb([(0, 0, -.92), (0, 0, .2), (0, 0, .90)], [.0205, .0195, .0205], WOOD, 8)]
        o.append(big(turned((0, 0, 0), [(-.975, .012), (-.955, .031), (-.90, .031), (-.885, .022)], BRASS, 8)))
        for a, b in ((-.16, .16), (.42, .60)):
            o.append(big(limb([(0, 0, a), (0, 0, b)], .0255, RED, 8)))
            for z in (a, b):
                o.append(big(limb([(0, 0, z - .012), (0, 0, z + .012)], .030, BRASS, 8)))
        o.append(big(limb([(0, 0, .80), (0, 0, .835), (0, 0, .90)], [.028, .036, .040], DARK, 8)))
        g = lim(16, 10)
        pot = [shell([(0, 0), (0, .110), (.030, .138), (.150, .146), (.205, .136), (.215, .154), (.236, .154), (.238, .130), (.160, .126), (.155, 0)], DARK, g, inner=("broth", (8, 9)))]
        pot.append(big(shell([(.085, .142), (.085, .154), (.105, .154), (.105, .142)], BRASS, g)))
        for s in (1, -1):
            pot.append(limb([(s * .142, -.040, .165), (s * .185, -.036, .165), (s * .185, .036, .165), (s * .142, .040, .165)], .011, BRASS, 6))
        pot += [big(ball((.030, .040, .160), .040, PALE, 8, 5, (1.2, .9, .6))), big(ball((.030, .040, .182), .020, GLOW, 7, 4, (1, 1, .6)))]
        for x, y, r in ((-.055, .02, 30), (-.01, -.065, 110)):
            t = V((cos(R(r)), sin(R(r)), 0)) * .030
            pot.append(limb([V((x, y, .164)) - t, V((x, y, .164)) + t], .014, "leek", 6))
        # its mouth to the striking side, its middle on the pole's end
        o += tf(pot, M4.Translation((0, -.115, 1.035)) @ M4.Rotation(R(-90), 4, "X"))
        for i, (x, L) in enumerate(((-.05, .15), (.045, .21))):  # noodles that would not come off
            o.append(limb([(x, .110, .905), (x, .128, .895), (x * 1.1, .130, .895 - L * .6), (x * .8, .128, .895 - L)], [.009, .010, .010, .007], "noodle", 5))
        sg_plain("wpn_dashi_ladle", o)


_oni_noodle()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
