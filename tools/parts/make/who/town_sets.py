"""Townsfolk (batch 12): five quiet kimono, apron and hood sets. The heads are headwear only; the faces are the game's own."""


def _oni_town_sets():
    from mathutils.bvhtree import BVHTree
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "farmer,shop,smith,weaver,elder").split(",")
    SK = {"shadow": "121317"}

    def tree(objs):
        v, f = [], []
        for o in objs:
            k = len(v)
            v += [q.co[:] for q in o.data.vertices]
            f += [[i + k for i in p.vertices] for p in o.data.polygons]
        return BVHTree.FromPolygons(v, f)

    def apron(nm, objs, mat, hem, z0, z1, half, spread=0.0, n=11, m=8):
        """A thick apron laid over whatever is under it, from z0 down to z1, half-width in metres, never tucking back in."""
        t = tree(objs)
        last = [0] * n
        f_, b_ = [], []
        zs = [z0 + (z1 - z0) * i / (m - 1) for i in range(m - 1)] + [z1 + .028, z1]
        zs = sorted(set(zs), reverse=True)
        for z in zs:
            w = half + spread * (z0 - z) / (z0 - z1)
            front = []
            for c in range(n):
                x = w * (2 * c / (n - 1) - 1)
                h = t.ray_cast(V((x, -.8, z)), V((0, 1, 0)))
                front.append(-h[0].y if h[0] is not None and h[0].y < .06 else last[c] - .004)
            front = [max(front[c], (front[max(c - 1, 0)] + front[min(c + 1, n - 1)]) / 2, last[c] - .012) for c in range(n)]
            last = front
            f_.append([V((w * (2 * c / (n - 1) - 1), -front[c] - .020, z)) for c in range(n)])
            b_.append([V((w * (2 * c / (n - 1) - 1), -front[c] - .006, z)) for c in range(n)])
        k = len(f_)
        return sg_grid(nm, f_ + b_[::-1] + [f_[0]], lambda r, c: hem if r in (k - 2, k - 1) else mat, hint=lambda p: V((0, -1, 0)))

    def close(o):
        """Turn a sheet's faces outward and close its two sides."""
        b = _sbm.new(); b.from_mesh(o.data)
        _sbm.ops.remove_doubles(b, verts=b.verts[:], dist=1e-5)
        _sbm.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=0)
        _sbm.ops.recalc_face_normals(b, faces=b.faces[:])
        f = min(b.faces, key=lambda f: f.calc_center_median().y)
        if f.normal.y > 0:
            _sbm.ops.reverse_faces(b, faces=b.faces[:])
        b.to_mesh(o.data); b.free()
        return o

    def tail(h, at, mat, sg, L, w=.024):
        h.add(sg_sweep, sg_curve([at, at + V((sg * .030, .034, -.040)), at + V((sg * .052, .050, -L))], 5), [w * .5, w, w * 1.1, w * 1.1, w, w * .6], mat, 6, up=V((0, 1, 0)), flat=.34)

    def straw(h, main, rim, z, wide, high, bands=()):
        prof = [(z, .100), (z - .012, wide - .010), (z - .002, wide), (z + .012, wide - .006), (z + high * .42, wide * .62), (z + high * .78, wide * .28), (z + high * .97, wide * .08), (z + high, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else rim if r in (1, 2) or r in bands else main, 20, 1.0)

    # ================================================================ farmer: straw hat, short work jacket, loose trousers
    if "farmer" in want:
        C = {"leather": "A98F5C", "iron_grey": "84704A", "cloth_slate": "6B5A48", "cloth_navy": "3C3A3E", "cloth_bone": "BDB09A", "robe_charcoal": "4A4C52", **SK}
        h = SgHead("tfa", C)
        h.scalp("cloth_bone", .112, 1.640, 1.846, 1.765)
        straw(h, "leather", "iron_grey", 1.768, .235, .165, (4,))
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([V((sg * .104, hy - .010, 1.775)), V((sg * .102, hy - .050, 1.650)), V((sg * .056, hy - .100, 1.545)), V((0, hy - .122, 1.520))], 6), .009, "cloth_bone", 6)
        h.done("head_town_kasa")
        sg_paint(C)
        sg_plain("torso_town_farmer", sg_kimono("dtfa_", "cloth_slate", "cloth_navy", "cloth_bone", .024) + sg_sash("dtfa_", "cloth_navy", 1.030, .046, .034, "leather"))
        sg_plain("sleeves_town_farmer", sg_short_sleeves("vtfa_", "cloth_slate", "cloth_navy", "shadow", .380))
        sg_plain("skirt_town_farmer", sg_hakama("sktfa_", "robe_charcoal", top=.988, full=.090, folds=6) + sg_seat("sktfa_", "robe_charcoal"))
        sg_plain("legs_town_wraps", sg_legs("ltfa_", "cloth_bone", "leather", "cloth_navy", 2, (), 0))

    # ================================================================ shopkeeper: indigo kimono, a waist apron with a brushed ring
    if "shop" in want:
        C = {"cloth_navy": "3A4560", "cloth_slate": "56617E", "cloth_bone": "C9BEA6", "robe_charcoal": "2C303C", "leather": "7A654A", **SK}
        h = SgHead("tsh", C)
        g_ = [h.p(a, .124, 1.772 + .010 * cos(R(a)), 1.10) for a in range(0, 361, 24)]
        h.add(sg_sweep, g_, .020, "cloth_bone", 6, up=lambda p: p - V((0, hy, p.z)), flat=.5, cap=False)
        k = h.p(28, .132, 1.784, 1.10)
        h.add(sg_ball, k, .021, "cloth_bone", 8, 5)
        for dx, dz in ((.030, .034), (.044, .004)):
            h.add(sg_sweep, [k, k + V((dx * .6, -.012, dz * .7)), k + V((dx * 1.2, -.008, dz * 1.5))], [.010, .017, .011], "cloth_bone", 6, up=V((0, -1, 0)), flat=.45)
        h.done("head_town_hachimaki")
        sg_paint(C)
        sg_plain("torso_town_shop", sg_kimono("dtsh_", "cloth_navy", "cloth_slate", "cloth_bone") + sg_sash("dtsh_", "robe_charcoal", 1.035, .052, .036))
        sg_plain("sleeves_town_shop", sg_sleeves("vtsh_", "cloth_navy", "cloth_slate", "robe_charcoal", .125, end=.640, back=.030))
        rb = sg_robe("sktsh_", "cloth_navy", "cloth_slate", "robe_charcoal", 1.010, .150, .085, 8, .070)
        a_ = close(apron("sktsh_apron", rb, "cloth_bone", "leather", 1.000, .430, .150, .020))
        t = tree([a_])
        P = lambda x, z: V((x, t.ray_cast(V((x, -1, z)), V((0, 1, 0)))[0].y - .004, z))
        ring = sg_sweep("sktsh_ring", [P(sin(R(a)) * .070, .700 - cos(R(a)) * .074) for a in range(28, 333, 20)], [.005] + [.012] * 14 + [.005], "robe_charcoal", 6, up=V((0, -1, 0)), flat=.5)
        sg_plain("skirt_town_shop", rb + [a_, ring])

    # ================================================================ smith: bare arms, a long hide apron with a bib, a knotted head cloth
    if "smith" in want:
        C = {"leather": "6A4C38", "iron_grey": "8C7A58", "cloth_slate": "5A5F66", "cloth_navy": "343A44", "robe_charcoal": "3A3633", "cloth_bone": "B4A78E", **SK}
        h = SgHead("tsm", C)
        h.scalp("cloth_navy", .120, 1.640, 1.856, 1.770)
        g_ = [h.p(a, .124, 1.764 + .012 * cos(R(a)) - .010 * (1 - cos(R(a))), 1.10) for a in range(0, 361, 24)]
        h.add(sg_sweep, g_, .015, "cloth_bone", 6, up=lambda p: p - V((0, hy, p.z)), flat=.6, cap=False)
        kb = h.p(180, .134, 1.735, 1.10)
        h.add(sg_ball, kb, .023, "cloth_bone", 8, 5)
        for sg in (1, -1):
            tail(h, kb, "cloth_bone", sg, .120 + .02 * sg)
        h.done("head_town_smithcloth")
        sg_paint(C)
        k_ = sg_kimono("dtsm_", "cloth_slate", "cloth_navy", "cloth_bone", .024)
        bib = close(apron("dtsm_bib", k_, "leather", "leather", 1.345, 1.030, .092, .050, 9, 6))
        t = tree([bib])
        o = k_ + [bib] + sg_sash("dtsm_", "robe_charcoal", 1.030, .036, .046, "iron_grey")
        for sg in (1, -1):  # braces from the bib over the shoulders
            c = sg_curve([V((sg * .078, bib.data.vertices[0].co.y - .004, 1.335))] + [sg_trunk(R(sg * a), z, .042)[0] for a, z in ((24, 1.420), (60, 1.505), (120, 1.505), (155, 1.400), (190, 1.220))], 20)
            o.append(sg_sweep(f"dtsm_brace{sg}", sg_over(c, k_[0], .017 if sg > 0 else .021), .021, "leather", 6, up=lambda p: p - V((0, .045, 1.30)), flat=.5))
            o.append(sg_ball(f"dtsm_stud{sg}", V((sg * .076, t.ray_cast(V((sg * .076, -1, 1.325)), V((0, 1, 0)))[0].y - .016, 1.325)), .017, "iron_grey", 8, 5))
        sg_plain("torso_town_smith", o)
        sg_plain("sleeves_town_smith", sg_short_sleeves("vtsm_", "cloth_slate", "cloth_navy", "shadow", .300))
        hk = sg_hakama("sktsm_", "robe_charcoal", top=.988, full=.090, folds=6) + sg_seat("sktsm_", "robe_charcoal")
        sg_plain("skirt_town_smith", hk + [close(apron("sktsm_apron", hk, "leather", "iron_grey", 1.010, .420, .155, .020))])
        sg_plain("arms_town_smith", sg_arms("atsm_", "leather", "iron_grey", "cloth_navy", 2, (), .046, cap=False))

    # ================================================================ weaver: plum-brown kimono, a broad sash tied behind, a head kerchief
    if "weaver" in want:
        C = {"cloth_slate": "6E5560", "cloth_navy": "4A3943", "cloth_bone": "CFC4B0", "leather": "8A7A55", "robe_charcoal": "2E2830", **SK}
        h = SgHead("twe", C)
        h.scalp("cloth_bone", .122, 1.560, 1.858, 1.772)
        g_ = [h.p(a, .122, 1.768 - .032 * (1 - cos(R(a))), 1.10) for a in range(0, 361, 24)]
        h.add(sg_sweep, g_, .013, "cloth_slate", 6, up=lambda p: p - V((0, hy, p.z)), flat=.6, cap=False)
        kb = h.p(180, .134, 1.650, 1.05)
        h.add(sg_ball, kb, .024, "cloth_bone", 8, 5)
        for sg in (1, -1):
            tail(h, kb, "cloth_bone", sg, .105, .028)
        h.done("head_town_kerchief")
        sg_paint(C)
        o = sg_kimono("dtwe_", "cloth_slate", "cloth_navy", "cloth_bone") + sg_sash("dtwe_", "leather", 1.060, .092, .038, "robe_charcoal")
        c = sg_trunk(pi, 1.075, .070)[0]
        for sg in (1, -1):  # the bow
            o.append(sg_sweep(f"dtwe_bow{sg}", sg_curve([c, c + V((sg * .060, .026, .034)), c + V((sg * .135, .016, .006)), c + V((sg * .070, .034, -.030)), c], 8), [.020, .034, .042, .046, .044, .040, .034, .026, .018], "leather", 6, up=V((0, 0, 1)), flat=.45))
            o.append(sg_sweep(f"dtwe_end{sg}", [c, c + V((sg * .034, .030, -.080)), c + V((sg * .050, .040, -.200))], [.024, .034, .038], "leather", 6, up=V((0, 1, 0)), flat=.35))
        o.append(sg_ball("dtwe_knot", c + V((0, .014, 0)), .034, "leather", 8, 6))
        sg_plain("torso_town_weaver", o)
        sg_plain("sleeves_town_weaver", sg_sleeves("vtwe_", "cloth_slate", "cloth_navy", "cloth_bone", .150, back=.055))
        sg_plain("skirt_town_weaver", sg_robe("sktwe_", "cloth_slate", "cloth_navy", "robe_charcoal", 1.010, .120, .060, 7, .060))

    # ================================================================ elder: a soft hood, a sleeveless coat over a pale robe, beads
    if "elder" in want:
        C = {"cloth_slate": "5F6A66", "cloth_navy": "39423F", "cloth_bone": "BEB49E", "leather": "6B563F", "iron_grey": "8E8468", **SK}
        h = SgHead("tel", C)
        h.hood("cloth_slate", "cloth_navy", (.030, 1.905), .142, 60, 1.500)
        h.done("head_town_zukin")
        sg_paint(C)
        k_ = sg_kimono("dtel_", "cloth_bone", "cloth_navy", "cloth_slate")
        o = k_ + sg_sash("dtel_", "cloth_navy", 1.035, .046, .034)
        for sg in (1, -1):  # the two long fronts of the coat
            c = sg_curve([sg_trunk(R(sg * a), z, .044)[0] for a, z in ((84, 1.512), (68, 1.500), (52, 1.480), (34, 1.360), (32, 1.200), (30, 1.060))], 12)
            o.append(sg_sweep(f"dtel_front{sg}", sg_over(c, k_[0], .012), [.034, .046, .052, .052, .050, .050, .050], "cloth_slate", 6, up=lambda p: p - V((0, .045, 1.30)), flat=.36))
        sg_plain("torso_town_elder", o)
        sg_plain("sleeves_town_elder", sg_sleeves("vtel_", "cloth_bone", "cloth_slate", "cloth_navy", .140, back=.050))
        sg_plain("skirt_town_elder", sg_robe("sktel_", "cloth_bone", "cloth_slate", "cloth_navy", 1.010, .130, .085, 9, .070))


_oni_town_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
