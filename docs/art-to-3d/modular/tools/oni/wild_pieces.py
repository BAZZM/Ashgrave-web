"""The wild land (batch 12): rocks, a fallen tree and stump, bamboo, reeds, a roadside shrine, a stone guardian and graves.
Metres, true size, origin on the ground, front to -y here (+Z in the file). They are scattered by the dozen: keep them light."""


def _oni_wild():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    import random as _r
    want = os.environ.get("SG_SETS", "rocks,trees,reeds,shrine,graves").split(",")
    sg_paint({"iron_grey": "85878F", "iron_dark": "62656F", "shadow": "17181D", "verdigris": "566B4A", "cloth_bone": "D8CFBC", "leather": "66503E", "cloth_soot": "4A3A2E", "bone_ivory": "B49A66",
              "cloth_slate": "46527A", "iron_black": "2C3148", "robe_charcoal": "343344", "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "cloth_navy": "3F5A46"})
    N = sg_builder("wd")
    beam, turned, ball, lantern, nm = N.beam, N.turned, N.ball, N.lantern, N.nm
    STONE, DARK, MOSS, PALE, WOOD, BARK, STRAW, TILE, TRIM, TIM, RED, GLOW, BRASS, LEAF, INK = "iron_grey", "iron_dark", "verdigris", "cloth_bone", "leather", "cloth_soot", "bone_ivory", "cloth_slate", "iron_black", "robe_charcoal", "blood_dark", "ember", "steel", "cloth_navy", "shadow"
    UY = V((0, 1, 0))

    def stone(c, size, seed, rot=0.0, moss=.72, top=MOSS, n=None):
        """One split boulder: the hull of a few points on a boxy round, flat faces, moss where it lies level."""
        rr = _r.Random(seed)
        n = n or (13 if SG_LOW else 20)
        bm = _sbm.new()
        for i in range(n):
            z = 1 - 2 * (i + .5) / n
            a = 2.39996 * i + rr.uniform(-.3, .3)
            q = V((cos(a) * (1 - z * z) ** .5, sin(a) * (1 - z * z) ** .5, z))
            q /= (abs(q.x) ** 3.4 + abs(q.y) ** 3.4 + abs(q.z) ** 3.4) ** (1 / 3.4)
            q *= rr.uniform(.90, 1.06)
            x, y = q.x * size[0], q.y * size[1]
            bm.verts.new((c[0] + x * cos(rot) - y * sin(rot), c[1] + x * sin(rot) + y * cos(rot), c[2] + q.z * size[2]))
        h = _sbm.ops.convex_hull(bm, input=bm.verts[:])
        _sbm.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        _sbm.ops.dissolve_limit(bm, angle_limit=R(14), verts=bm.verts[:], edges=bm.edges[:])
        _sbm.ops.recalc_face_normals(bm, faces=bm.faces[:])
        o = ball((0, 0, -50), .2, STONE, 4, 3)
        for m in (DARK, top):
            civ_mat(m) if m not in MAT else None
            o.data.materials.append(MAT[m])
        ix = [m.name for m in o.data.materials]
        for f in bm.faces:
            f.smooth = False
            f.material_index = ix.index(top) if f.normal.z > moss and f.calc_center_median().z > c[2] + size[2] * .3 else ix.index(DARK) if f.normal.z < -.25 else ix.index(STONE)
        bm.to_mesh(o.data); bm.free()
        return o

    def blade(p, d, L, w, mat, droop=.35, flat=.16):
        """One fat leaf from p along d, drooping."""
        d = V(d).normalized()
        q = [V(p), V(p) + d * L * .5 + V((0, 0, -.06 * droop * L)), V(p) + d * L + V((0, 0, -droop * L))]
        return sg_sweep(nm(), q, [w * .45, w, w * .08], mat, 4, up=V((0, 0, 1)), flat=flat)

    if "rocks" in want:
        sg_plain("wild_rock_1", [stone((0, .05, .42), (1.0, .88, .80), 3), stone((.72, -.52, .18), (.46, .40, .38), 8, .6)])
        sg_plain("wild_rock_2", [stone((-.10, .10, .70), (.72, .66, 1.20), 12, .4), stone((.55, -.22, .36), (.52, .50, .62), 5, 1.1), stone((-.72, -.42, .12), (.36, .34, .30), 31)])
        sg_plain("wild_rock_3", [stone((-.95, .30, .55), (.95, .80, .85), 41, .3), stone((.60, .55, .80), (.80, .75, 1.35), 17, .9), stone((.75, -.70, .28), (.72, .56, .50), 23, .2), stone((-.45, -.95, .12), (.42, .36, .30), 9, 1.4), stone((1.65, .10, .15), (.40, .38, .34), 14)])

    if "trees" in want:
        rr = _r.Random(4)
        sd = 6 if SG_LOW else 9
        path = [V((-2.5, .10, .46)), V((-1.6, .02, .42)), V((-.4, -.06, .38)), V((.9, .05, .36)), V((2.0, .22, .36)), V((2.75, .34, .44))]
        o = [sg_sweep(nm(), path, [.44, .38, .34, .30, .24, .20], BARK if SG_LOW else (lambda i, j: MOSS if j in (0, 8) and i in (1, 2, 3) else BARK), sd, up=V((0, 0, 1))),
             beam([(2.72, .335, .438), (2.80, .345, .445)], .13, .13, STRAW, bev=.04)]
        for a in range(0, 360, 45 if SG_LOW else 36):  # the torn root plate
            L = rr.uniform(.70, 1.05)
            d = V((-.35, sin(R(a)), cos(R(a))))
            if d.z < -.65:
                L *= .55
            c = path[0] + V((-.02, 0, .10))
            o.append(sg_sweep(nm(), [c, c + d * L * .6, c + d * L + V((-.14, 0, -.05))], [.20, .13, .05], BARK, 5))
        o.append(stone((-2.62, .10, .50), (.20, .62, .60), 6, top=LEAF, moss=.5))
        for t, d, L, r_ in ((2, (.35, -.7, .75), 1.15, .13), (3, (.4, .75, .6), 1.0, .11), (4, (.6, -.55, .8), .8, .09), (1, (.2, .3, 1), .55, .12)):
            p, d = path[t], V(d).normalized()
            o += [sg_sweep(nm(), [p, p + d * L * .55 + V((0, 0, .04)), p + d * L], [r_, r_ * .75, r_ * .5], BARK, 6), sg_sweep(nm(), [p + d * L * .985, p + d * (L + .025)], [r_ * .42, r_ * .36], STRAW, 6)]
        for x, y, z, s in ((-1.1, -.34, .50, .11), (-.86, -.36, .40, .085), (.35, -.30, .46, .10)):  # bracket fungus
            o.append(ball((x, y, z), s, PALE, 7, 4, (1.1, 1, .42)))
        sg_plain("wild_fallen_tree", o)
        o = [turned((0, 0, 0), [(-.25, .52), (.05, .46), (.18, .36), (.50, .32), (.52, .28)], BARK, 9), turned((0, 0, 0), [(.50, .27), (.535, .27)], STRAW, 9), turned((.03, .02, 0), [(.53, .15), (.545, .13)], WOOD, 8)]
        for a in range(0, 360, 72):
            d = V((cos(R(a + 15)), sin(R(a + 15)), 0))
            o.append(sg_sweep(nm(), [d * .22 + V((0, 0, .20)), d * .48 + V((0, 0, .06)), d * .72 + V((0, 0, -.08))], [.14, .11, .06], BARK, 5))
        sg_plain("wild_stump", o)

    if "reeds" in want:
        sg_paint({"verdigris": "5E7A4E", "cloth_navy": "486246", "bone_ivory": "8FA060"})
        for name, seed, cl in (("wild_bamboo_1", 5, 7), ("wild_bamboo_2", 9, 4)):
            rr = _r.Random(seed)
            o = []
            for i in range(cl):
                a, q = 2.4 * i + rr.uniform(-.3, .3), .16 + .20 * (i ** .5)
                p = V((cos(a) * q, sin(a) * q, -.15))
                lean = V((cos(a), sin(a), 0)) * rr.uniform(.15, .55)
                H = rr.uniform(3.6, 5.2) if i % 3 else rr.uniform(4.6, 5.6)
                n = 4
                pts = [p + V((0, 0, H * k / n)) + lean * (k / n) ** 2.2 for k in range(n + 1)]
                r0 = rr.uniform(.050, .066)
                o.append(sg_sweep(nm(), pts, [r0, r0, r0 * .92, r0 * .75, r0 * .35], MOSS if i % 3 else STRAW, 6))
                for k in range(1, 0 if SG_LOW else 6):  # the joints
                    t = k / 7
                    c = pts[0] + V((0, 0, H * t)) + lean * t ** 2.2
                    o.append(turned(c, [(-.020, r0 * .8), (-.010, r0 * 1.32), (.010, r0 * 1.32), (.020, r0 * .8)], LEAF, 6))
                for k in range(3 if SG_LOW else 4):
                    t = .52 + .48 * (k + .5) / (3 if SG_LOW else 4)
                    c = pts[0] + V((0, 0, H * t)) + lean * t ** 2.2
                    b = rr.uniform(0, 6.28)
                    for m in range(2 if SG_LOW else 3):
                        an = b + (m - 1) * .62
                        o.append(blade(c, (cos(an), sin(an), .25 - .2 * m), rr.uniform(.55, .85), .115 if SG_LOW else .105, LEAF if (k + m) % 2 else MOSS, .30))
            sg_plain(name, o)
        rr = _r.Random(7)
        o = []
        for i in range(9 if SG_LOW else 16):
            a, q = 2.4 * i, .11 + .19 * i ** .5
            p = V((cos(a) * q, sin(a) * q, -.1))
            H = rr.uniform(1.0, 1.75)
            d = V((cos(a) * .22 + rr.uniform(-.1, .1), sin(a) * .22 + rr.uniform(-.1, .1), 0))
            if i % 3 == 0:  # a mace
                o += [sg_sweep(nm(), [p, p + V((0, 0, H * .6)) + d * .3, p + V((0, 0, H)) + d * .7], [.042 if SG_LOW else .020, .018, .014], MOSS, 5), sg_sweep(nm(), [p + V((0, 0, H - .02)) + d * .7, p + V((0, 0, H + .04)) + d * .74, p + V((0, 0, H + .24)) + d * .85, p + V((0, 0, H + .30)) + d * .88], [.02, .048, .048, .012], WOOD, 6)]
            else:
                o.append(sg_sweep(nm(), [p, p + V((0, 0, H * .55)) + d * .5, p + V((0, 0, H * .95)) + d * 1.7, p + V((0, 0, H * .92)) + d * 2.6], [.045, .055, .040, .004], LEAF if i % 2 else STRAW, 4, up=lambda q, d=d: V((d.x, d.y, .2)), flat=.22))
        sg_plain("wild_reeds", o)
        sg_paint({"verdigris": "566B4A", "cloth_navy": "3F5A46", "bone_ivory": "B49A66"})

    if "shrine" in want:
        sg_paint({"cloth_navy": "3A4568"})  # the grooves between the tiles
        o = [stone((0, 0, .08), (.92, .78, .30), 19, moss=2), beam([(-.56, 0, .44), (.56, 0, .44)], .44, .10, STONE, bev=.04), beam([(-.42, .03, .62), (.42, .03, .62)], .32, .09, DARK, bev=.03)]
        # the house: posts, back and sides, an open front with a jade light
        o += [beam([(-.33, .25, 1.02), (.33, .25, 1.02)], .03, .32, WOOD, bev=0), beam([(-.33, .05, .73), (.33, .05, .73)], .24, .025, WOOD, bev=0)]
        for s in (1, -1):
            o += [beam([(s * .33, .05, .70), (s * .33, .05, 1.36)], .035, .22, WOOD, up=UY, bev=0), beam([(s * .36, -.20, .68), (s * .36, -.20, 1.40)], .045, .045, TIM, up=UY)]
        o += [beam([(-.44, -.20, 1.36), (.44, -.20, 1.36)], .05, .055, TIM)]
        o += sg_gable_roof(nm(), .92, .60, 1.40, .42, .26, TILE, TIM, TRIM, step=.24, lift=.09, ends=.16, thick=.07)
        sg_low_rope = [V((-.40, -.27, 1.30)), V((-.2, -.29, 1.22)), V((0, -.29, 1.20)), V((.2, -.29, 1.22)), V((.40, -.27, 1.30))]
        o.append(sg_sweep(nm(), sg_low_rope, [.028, .042, .048, .042, .028], STRAW, 6))
        for x in (-.22, .22):  # folded paper
            o.append(beam([(x, -.30, 1.20), (x + .03, -.305, 1.10), (x - .02, -.30, 1.00)], .045, .012, PALE, up=UY, bev=0))
        o += [turned((-.18, -.32, .54), [(0, .05), (.03, .075), (.09, .06), (.13, .025), (.17, .035)], PALE, 8), turned((.20, -.32, .54), [(0, .09), (.03, .11), (.035, .09)], TRIM, 8), ball((.20, -.32, .60), .06, RED, 7, 4)]
        sg_plain("wild_shrine", o)
        sg_paint({"ember": "3FE0B0"})
        sg_plain("wild_shrine_light", [ball((0, .04, .93), .115, GLOW, 9, 6, (1, 1, 1.1))])
        sg_paint({"ember": "FFCB7A"})
        # the guardian by the road: a small round-headed stone figure in a red bib
        o = [stone((0, .02, .04), (.42, .36, .20), 27, moss=2), turned((0, 0, 0), [(.18, .24), (.24, .25), (.27, .19), (.62, .165), (.80, .13), (.84, .07)], STONE, 10), ball((0, -.005, .985), .155, STONE, 12, 8, (1, .98, 1.08)),
             beam([(-.13, -.14, .56), (0, -.205, .60), (.13, -.14, .56)], .05, .055, DARK, bev=.02),
             beam([(0, -.09, .86), (0, -.175, .74), (0, -.185, .60)], [.10, .135, .11], .018, RED, up=UY, bev=0), turned((0, .0, .845), [(-.03, .11), (-.01, .145), (.02, .14), (.035, .10)], RED, 10)]
        for s in (1, -1):
            o.append(beam([(s * .035, -.150, .995), (s * .085, -.135, .990)], .010, .010, INK))
        sg_plain("wild_guardian", o)
        sg_paint({"cloth_navy": "3F5A46"})

    if "graves" in want:
        def plinth(x, y, w=.34):
            return [beam([(x - w, y, .05), (x + w, y, .05)], w * .82, .13, DARK, bev=.03), beam([(x - w * .72, y, .25), (x + w * .72, y, .25)], w * .58, .085, STONE, bev=.025)]
        # an upright stone, a little out of true
        o = plinth(0, 0) + [beam([(0, 0, .30), (.02, 0, 1.02), (.025, 0, 1.16)], [.165, .165, .10], [.115, .115, .07], STONE, up=UY, bev=.03)]
        for z in (.92, .78, .64):
            o.append(beam([(-.035 + .02, -.118, z), (.07, -.118, z - .03)], .018, .012, INK, up=UY, bev=0))
        o += [turned((-.27, -.30, .18), [(0, .035), (.02, .05), (.12, .042), (.14, .05)], TILE, 7), blade((-.27, -.30, .30), (-.3, .05, 1), .26, .05, MOSS, .15), blade((-.27, -.30, .30), (.25, -.1, 1), .24, .05, MOSS, .15), ball((-.30, -.30, .54), .045, RED, 6, 4)]
        sg_plain("wild_grave_1", o)
        # the five rings: cube, ball, cap, cup and jewel
        o = plinth(0, 0, .36) + [beam([(0, 0, .32), (0, 0, .62)], .20, .20, STONE, up=UY, bev=.03), turned((0, 0, 0), [(.61, .10), (.68, .19), (.78, .215), (.88, .19), (.95, .10)], STONE, 11),
                                 turned((0, 0, 0), [(.94, .16), (.965, .27), (1.0, .27), (1.10, .13), (1.14, .09)], DARK, 8, sq=.7, turn=pi / 4 * 0), turned((0, 0, 0), [(1.12, .06), (1.18, .11), (1.22, .10), (1.27, .06), (1.33, .075), (1.40, .012)], STONE, 9)]
        o.append(stone((.20, .24, .30), (.16, .14, .06), 44, moss=.4))
        sg_plain("wild_grave_2", o)
        # a warrior's grave: a mound, a sword set upright, his hat on it
        o = [stone((0, .10, -.02), (.95, .62, .30), 61, moss=.55)]
        o += [stone((cos(R(a)) * 1.0, .10 + sin(R(a)) * .68, .04), (.17, .14, .13), a, moss=2, n=9) for a in range(10, 360, 50 if not SG_LOW else 72)]
        o += [beam([(0, .1, .15), (.012, .1, .76)], .045 if SG_LOW else .034, .035 if SG_LOW else .014, STONE, up=UY, bev=0), turned((.013, .1, .74), [(0, .05), (.008, .075), (.028, .075), (.036, .05)], BRASS, 9), beam([(.013, .1, .75), (.018, .1, 1.04)], .036 if SG_LOW else .024, .036 if SG_LOW else .030, RED, up=UY, bev=0)]
        o += [turned((.02, .1, .99), [(-.06, .36), (-.045, .375), (.04, .24), (.13, .09), (.18, .02)], STRAW, 12), beam([(-.62, .32, -.1), (-.66, .36, 1.35), (-.66, .36, 1.46)], [.075, .075, .035], .02, WOOD, up=UY, bev=0), beam([(-.40, .44, -.1), (-.36, .50, 1.10), (-.36, .50, 1.20)], [.07, .07, .03], .02, WOOD, up=UY, bev=0)]
        for z in (1.18, 1.0, .82):
            o.append(beam([(-.685, .335, z), (-.625, .335, z - .03)], .014, .012, INK, up=UY, bev=0))
        sg_plain("wild_grave_3", o)


_oni_wild()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
