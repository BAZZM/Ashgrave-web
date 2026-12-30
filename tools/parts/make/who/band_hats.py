"""Headwear for the four rival clans' raiders and for the people of the Nowt Sea (batch 14). As city_hats.py: worn over a face in
place of the hair, named head_town_* so that tools/tailor_import.py fits them, in colour names the wearers' rows do not dye."""


def _oni_band_hats():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "kite,moth,kettle,crow,maud,halyard,peg,verna").split(",")
    out = lambda p: p - V((0, hy, p.z))

    def tail(h, at, mat, sg, L, w=.024, back=.050):
        h.add(sg_sweep, sg_curve([at, at + V((sg * .030, .034, -.040)), at + V((sg * .052, back, -L))], 5), [w * .5, w, w * 1.1, w * 1.1, w, w * .6], mat, 6, up=V((0, 1, 0)), flat=.34)

    def band(h, z, r, mat, t=.013, dip=.012, k=1.10, tilt=0.0):
        h.add(sg_sweep, [h.p(a, r, z + tilt * cos(R(a)) - dip * (1 - cos(R(a))), k) for a in range(0, 361, 24)], t, mat, 6, up=out, flat=.6, cap=False)

    def move(h, n, m):
        """Turn and shift the last n parts."""
        for o in h.o[-n:]:
            o.data.transform(m)

    M4 = __import__("mathutils").Matrix
    about = lambda c, rx=0, ry=0, rz=0: M4.Translation(V(c)) @ M4.Rotation(R(rz), 4, "Z") @ M4.Rotation(R(ry), 4, "Y") @ M4.Rotation(R(rx), 4, "X") @ M4.Translation(-V(c))


    def solid(h, rows, mat, closed=True):
        return h.add(lambda n, *a, **k: sg_solid(sg_grid(n, *a, **k)), rows, mat, closed=closed)

    def lantern(h, at, r, L, mat="ember"):
        """A little paper lantern hanging from `at`."""
        x, y, z = at
        h.add(sg_sweep, [V((x, y, z)), V((x, y, z - .022))], .0045, "robe_charcoal", 5)
        h.add(sg_sweep, [V((x, y, z - q)) for q in (.018, .030)], r * .55, "robe_charcoal", 8)
        h.add(sg_sweep, [V((x, y, z - .028 - L * t)) for t in (0, .2, .5, .8, 1)], [r * .55, r * .92, r, r * .92, r * .55], mat, 8)
        h.add(sg_sweep, [V((x, y, z - .026 - L - q)) for q in (0, .012)], r * .55, "robe_charcoal", 8)

    # ================================================================ The Ashen Kite: auditors. A clerk's cap, a brush, the ledger, and the form
    if "kite" in want:
        h = SgHead("bki", {"cloth_indigo": "2F3A5C", "robe_charcoal": "24242C", "bone_ivory": "EFE7D2", "blood_dark": "B23A2B", "leather_brown": "7A5E48", "steel": "B8904A"})
        h.hood("cloth_indigo", "cloth_indigo", (.020, 1.868), .134, 56, 1.500)
        band(h, 1.792, .137, "blood_dark", .013)
        # the tall cap, folded over at the top as a court clerk's is
        ring = lambda z, rx, ry, dy: [V((cos(R(a)) * rx, hy + dy + sin(R(a)) * ry, z)) for a in range(0, 360, 30)]
        rows = [ring(1.838, .092, .098, 0), ring(1.862, .098, .104, 0), ring(1.950, .086, .078, .012), ring(2.020, .074, .046, .034), ring(2.048, .060, .022, .062), ring(2.052, .010, .004, .068)]
        solid(h, rows, lambda r, c: "steel" if r == 0 else "robe_charcoal")
        for sg in (1, -1):  # a kite's two tails, with their bows
            pts = sg_curve([h.p(180, .128, 1.800) + V((sg * .020, 0, 0)), h.p(180, .165, 1.720) + V((sg * .045, 0, 0)), h.p(180, .170, 1.600) + V((sg * .060, 0, 0)), h.p(180, .190, 1.480) + V((sg * .085, 0, 0))], 7)
            h.add(sg_sweep, pts, .017, "bone_ivory", 6, up=V((0, 1, 0)), flat=.4)
            for q in (pts[3], pts[6]):
                h.add(sg_beam, [q + V((-.036, 0, .010)), q + V((.036, .004, -.010))], .017, .009, "blood_dark", up=V((0, 1, 0)), bev=0)
        c = h.p(-78, .152, 1.815)  # the ledger, rolled, and the brush, both behind the ear
        h.add(sg_sweep, [c + V((0, -.095, .012)), c + V((0, .095, -.020))], .026, "bone_ivory", 9)
        for t in (-.050, .045):
            h.add(sg_sweep, [c + V((0, t - .010, .012 - (t + .095) * .168)), c + V((0, t + .010, .012 - (t + .115) * .168))], .029, "blood_dark", 9)
        c = h.p(80, .150, 1.815)
        h.add(sg_sweep, [c + V((0, .110, -.030)), c + V((0, -.080, .024))], .0095, "leather_brown", 6)
        h.add(sg_sweep, [c + V((0, -.078, .024)), c + V((0, -.100, .030)), c + V((0, -.135, .038))], [.013, .017, 0], "robe_charcoal", 7, cap=False)
        q = h.p(0, .150, 1.880, 1.10)  # the form, pasted to the front of the cap and stamped
        fr = [[q + V((x, .014 - .030 * t, .055 - .110 * t)) + V((0, -.0, 0)) for x in (-.040, .040)] for t in (0, .5, 1)]
        h.add(sg_beam, [q + V((0, .018, .062)), q + V((0, -.004, 0)), q + V((0, -.014, -.066))], .040, .0045, "bone_ivory", up=V((0, -1, 0)), bev=0)
        for i, w in enumerate((.026, .020, .026)):
            z = .040 - .022 * i
            h.add(sg_beam, [q + V((-w, -.0035 - (.040 - z) * .32, z)), q + V((w, -.0035 - (.040 - z) * .32, z))], .0045, .0042, "robe_charcoal", bev=0)
        h.add(sg_beam, [q + V((.002, -.018, -.040)), q + V((.030, -.018, -.040))], .0045, .014, "blood_dark", bev=0)
        h.done("head_town_kite")

    # ================================================================ The Salt Moths: a dusty hood with a moth's eyes, and the lantern they follow
    if "moth" in want:
        h = SgHead("bmo", {"cloth_linen": "C9BFA6", "cloth_ash": "8F8574", "leather_brown": "5E4B3A", "robe_charcoal": "26262C", "ember": "FFB347", "steel": "B8904A"})
        h.hood("cloth_linen", "cloth_ash", (.020, 1.872), .136, 56, 1.500)
        n = 9  # a ruff of moth's fur round the neck of the hood
        for i in range(n):
            a = 70 + 220 * i / (n - 1)
            h.lock(a, 1.640, .055, .085, .040, "cloth_ash" if i % 2 else "cloth_linen", .118, .020, 0, n=4, tip=1.1)
        for sg in (1, -1):
            e = h.p(sg * 50, .128, 1.850, 1.08)
            h.add(sg_ball, e, .046, "robe_charcoal", 10, 7, (1, 1, 1.12))
            h.add(sg_ball, e + V((sg * .012, -.034, .022)), .014, "cloth_linen", 7, 5)
            pts = sg_curve([h.p(sg * 24, .070, 1.890), V((sg * .070, hy - .110, 1.985)), V((sg * .150, hy - .120, 2.050)), V((sg * .235, hy - .070, 2.045))], 8)
            h.add(sg_sweep, pts, [.010, .016, .026, .034, .038, .036, .028, .017, 0], "leather_brown", 6, up=V((0, .25, 1)), flat=.30, cap=False)
            h.add(sg_sweep, [p + V((0, -.012, .006)) for p in pts[:-1]], .007, "cloth_linen", 5)
        # the rod, bent forward, and the light at the end of it
        rod = sg_curve([h.p(180, .040, 1.880), V((0, hy - .010, 2.020)), V((0, hy - .190, 2.110)), V((0, hy - .330, 2.050))], 8)
        h.add(sg_sweep, rod, [.013, .012, .011, .011, .010, .010, .009, .009, .008], "leather_brown", 6)
        lantern(h, rod[-1] + V((0, .004, .004)), .042, .070)
        h.done("head_town_moth")

    # ================================================================ The Quiet Kettle: it is a kettle
    if "kettle" in want:
        h = SgHead("bke", {"cloth_indigo": "3C4B40", "iron_dark": "3B3E45", "iron_grey": "5E636C", "steel": "B8904A", "bone_ivory": "EFE7D2", "leather_brown": "7A5E48"})
        h.hood("cloth_indigo", "cloth_indigo", (.020, 1.850), .130, 56, 1.500)
        prof = [(1.782, .100), (1.776, .150), (1.790, .160), (1.806, .152), (1.830, .170), (1.866, .176), (1.905, .160), (1.932, .124), (1.940, .092), (1.950, .094), (1.956, .086), (1.972, .050), (1.978, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else "steel" if r in (2, 9) else "iron_grey" if r in (10, 11) else "iron_dark", 20, 1.04)
        for i in range(12):  # the iron's cast studs
            h.add(sg_ball, h.p(15 + 30 * i, .173, 1.868, 1.04), .011, "iron_grey", 6, 4)
        h.add(sg_ball, V((0, hy, 1.990)), .021, "steel", 9, 6)
        sp = sg_curve([V((-.140, hy - .030, 1.835)), V((-.215, hy - .050, 1.850)), V((-.235, hy - .058, 1.915)), V((-.290, hy - .070, 1.945))], 7)
        h.add(sg_sweep, sp, [.040, .036, .031, .027, .024, .022, .021, .023], lambda i, j: "steel" if i >= 6 else "iron_dark", 9)
        for sg in (1, -1):
            h.add(sg_ball, V((0, hy + sg * .118, 1.930)), .020, "steel", 7, 5)
        arc = [V((0, hy + .118 * cos(R(a)), 1.935 + .150 * sin(R(a)))) for a in range(0, 181, 20)]
        h.add(sg_sweep, arc, .0095, "iron_grey", 6)
        h.add(sg_sweep, arc[3:7], .017, "leather_brown", 7)
        q = h.p(62, .150, 1.782, 1.04) + V((.012, 0, 0))  # the label on its string: do not disturb
        h.add(sg_sweep, [q, q + V((.006, -.004, -.050))], .0045, "bone_ivory", 5)
        h.add(sg_beam, [q + V((.007, -.004, -.045)), q + V((.012, -.008, -.112))], .024, .0045, "bone_ivory", up=V((.7, -.7, 0)), bev=0)
        h.add(sg_ball, q + V((.018, -.015, -.080)), .011, "cloth_indigo", 6, 4)
        h.done("head_town_kettle")

    # ================================================================ Crow's Wedding: a crow's hood, the flowers and the veil
    if "crow" in want:
        h = SgHead("bcr", {"robe_charcoal": "25262E", "cloth_ash": "3A3D4A", "steel": "B8904A", "bone_ivory": "EFE7D2", "cloth_linen": "D9D3C4", "blood_dark": "A63A3A", "cloth_indigo": "4E5F50", "iron_dark": "4A4C55"})
        h.hood("robe_charcoal", "cloth_ash", (.020, 1.870), .136, 56, 1.500)
        # the bill, out over the brow, and the eyes either side of it
        ring = lambda y, z, w, t: [V((cos(R(a)) * w, y, z + sin(R(a)) * t)) for a in range(0, 360, 45)]
        f = hy - .120
        solid(h, [ring(f + .035, 1.850, .062, .046), ring(f - .030, 1.856, .052, .040), ring(f - .100, 1.846, .036, .030), ring(f - .160, 1.820, .020, .018), ring(f - .190, 1.796, .004, .004)], "iron_dark")
        for sg in (1, -1):
            e = h.p(sg * 42, .137, 1.862, 1.10)
            h.add(sg_ball, e, .025, "steel", 8, 6)
            h.add(sg_ball, e + (out(e).normalized()) * .014, .016, "shadow", 7, 5)
        for a, z in ((150, 1.90), (180, 1.93), (210, 1.90)):  # feathers up at the crown
            b = h.p(a, .060, z - .030)
            h.add(sg_sweep, sg_curve([b, b + V((sin(R(a)) * .050, .050, .060)), b + V((sin(R(a)) * .110, .130, .080))], 5), [.020, .030, .032, .026, .015, 0], "robe_charcoal", 6, flat=.45, up=V((0, -.4, 1)), cap=False)
        for i, a in enumerate(range(48, 313, 24)):  # the wreath
            c = h.p(a, .142, 1.858 + .010 * sin(a * 3), 1.04)
            d = out(c).normalized()
            m = ("bone_ivory", "blood_dark", "bone_ivory")[i % 3]
            h.add(sg_ball, c, .029, m, 8, 5, (1, 1, .85))
            h.add(sg_ball, c + d * .022, .013, "steel", 6, 4)
        band(h, 1.842, .137, "cloth_indigo", .014, dip=0, k=1.06)
        rows = []  # the veil, eleven years old, and worn at the back
        for z, r, w in ((1.850, .142, 62), (1.790, .158, 66), (1.700, .172, 68), (1.600, .188, 68), (1.500, .206, 66)):
            rows.append([h.p(180 + w * u, r + .052 * (1 if k % 2 else -.2) * min(1, (1.86 - z) * 3), z + (.050 * abs(u) - (0 if k % 2 else -.022) if z < 1.55 else 0), 1.06) for k, u in enumerate((-1, -.8, -.6, -.4, -.2, 0, .2, .4, .6, .8, 1))])
        inner = [[p - out(p).normalized() * .010 for p in r] for r in rows]
        solid(h, [a + b[::-1] for a, b in zip(rows, inner)], "cloth_linen")
        h.done("head_town_crow")

    # ================================================================ Captain Flash Maud: a cocked hat with the lamps lit all round it
    if "maud" in want:
        h = SgHead("bma", {"blood_dark": "B23A2B", "steel": "C39A45", "ember": "FFC062", "robe_charcoal": "26262E", "cloth_indigo": "2F7468", "bone_ivory": "EFE7D2", "hair_grey": "9A4428"})
        h.scalp("hair_grey", .118, 1.640, 1.846, 1.776)
        for a, f_ in ((70, .16), (104, .22), (140, .26)):
            for sg in (1, -1):
                h.lock(sg * a, 1.770, .046, f_, .046, "hair_grey", .106, .012, sg * 14, tip=1.15)
        h.lock(180, 1.775, .048, .27, .050, "hair_grey", .106, .012, 0, tip=1.1)
        prof = [(1.800, .100), (1.794, .200), (1.806, .212), (1.818, .204), (1.822, .126), (1.850, .122), (1.905, .112), (1.945, .088), (1.950, .004)]
        o = h.lathe(prof, lambda r, c: "shadow" if r == 0 else "steel" if r in (1, 2) else "cloth_indigo" if r == 4 else "blood_dark", 24, 1.0)
        def cock(p):  # three sides turned up
            x, y = p.x, p.y - hy
            r = (x * x + y * y) ** .5
            if r < .135: return p
            a = _sm.atan2(x, y)
            t = (r - .135) / .077
            u = (.5 + .5 * cos(3 * a)) ** .8  # 1 at the back and at either side of the front
            q = 1 - .12 * u * t
            return V((x * q, hy + y * q, p.z + .105 * u * t ** 1.2))
        for v in o.data.vertices:
            v.co = cock(v.co)
        for i in range(9):  # lamps on the points, where they swing clear
            a = 360 * i / 9 + 20
            p = V((sin(R(a)) * .205, hy + cos(R(a)) * .205, 1.806))
            p = cock(p)
            h.add(sg_ball, p + V((0, 0, .012)), .019, "ember" if i % 2 == 0 else "bone_ivory", 7, 5)
        lantern(h, cock(V((.180, hy - .104, 1.806))) + V((.004, -.002, -.006)), .025, .040)
        b = h.p(118, .125, 1.860, 1.0)
        for k, (m, L) in enumerate((("steel", .30), ("cloth_indigo", .25))):
            h.add(sg_sweep, sg_curve([b, b + V((.050, .030, .120)), b + V((.090 + .03 * k, .120, L * .75)), b + V((.090 + .05 * k, .240, L * .66))], 7), [.014, .030, .042, .046, .042, .034, .022, 0], m, 6, flat=.34, up=V((1, 0, .2)), cap=False)
        h.done("head_town_maud")

    # ================================================================ Captain Halyard: a ninja's hood, and the captain's cap that goes over it
    if "halyard" in want:
        h = SgHead("bha", {"cloth_indigo": "262C48", "bone_ivory": "E6DECB", "robe_charcoal": "1E1F27", "steel": "C39A45"})
        h.hood("cloth_indigo", "cloth_indigo", (.020, 1.860), .132, 56, 1.500)
        prof = [(1.782, .100), (1.778, .137), (1.784, .143), (1.826, .143), (1.832, .150), (1.862, .184), (1.880, .186), (1.896, .160), (1.904, .080), (1.906, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else "robe_charcoal" if r in (1, 2) else "steel" if r == 3 else "bone_ivory", 20, 1.10, lambda a, i: 1 + (.05 * cos(R(a)) if i in (5, 6, 7) else 0))
        pk = [[h.p(a, r * (1 - .10 * abs(a / 56) ** 2), z - .012 * (1 - (a / 56) ** 2), 1.12) for a in range(-56, 57, 14)] for r, z in ((.136, 1.796), (.200, 1.776), (.206, 1.766), (.136, 1.780))]
        solid(h, pk, "robe_charcoal", closed=False)
        c = h.p(0, .160, 1.836, 1.10) + V((0, .002, 0))  # the badge: a throwing star that is also an anchor
        h.add(sg_ball, c, .021, "steel", 8, 5, (1, .7, 1))
        for a in (45, 135, 225, 315):
            d = V((cos(R(a)), 0, sin(R(a))))
            h.add(sg_sweep, [c, c + d * .030, c + d * .060], [.016, .016, 0], "steel", 5, flat=.6, up=V((0, 1, 0)), cap=False)
        h.add(sg_sweep, [c + V((0, 0, .010)), c + V((0, 0, .066))], .008, "steel", 5)
        kb = h.p(180, .146, 1.700, 1.05)
        for sg in (1, -1):
            tail(h, kb, "cloth_indigo", sg, .160 + .02 * sg, .026)
        move(h, len(h.o) - 3, about((0, hy, 1.80), -5, 0))
        h.done("head_town_halyard")

    # ================================================================ Peg: an oilskin hat, and the gull that has decided to live on it
    if "peg" in want:
        h = SgHead("bpe", {"steel": "B99642", "leather_brown": "8A6D31", "hair_grey": "9A9690", "bone_ivory": "ECE8DC", "iron_grey": "8A919C", "robe_charcoal": "24252C", "blood_dark": "C98A3A"})
        h.scalp("hair_grey", .114, 1.640, 1.840, 1.775)
        for sg in (1, -1):
            h.lock(sg * 66, 1.755, .024, .130, .038, "hair_grey", .108, 0, sg * 8)
        prof = [(1.788, .100), (1.784, .196), (1.794, .204), (1.804, .196), (1.822, .134), (1.832, .130), (1.880, .118), (1.915, .086), (1.928, .004)]
        o = h.lathe(prof, lambda r, c: "shadow" if r == 0 else "leather_brown" if r in (1, 2, 4) else "steel", 20, 1.0)
        for v in o.data.vertices:  # short in front, long down the back
            y = v.co.y - hy
            r = (v.co.x ** 2 + y ** 2) ** .5
            if r > .14:
                t = (r - .14) / .064
                v.co.y += (.085 if y > 0 else .020) * t * (y / r)
                v.co.z -= (.075 * max(0, y / r) - .012) * t
        move(h, 1, about((0, hy, 1.80), -7))
        c = V((0, hy + .012, 1.985))  # the gull, sitting
        h.add(sg_sweep, [c + V((0, .125, .020)), c + V((0, .085, .010)), c + V((0, .020, 0)), c + V((0, -.050, .006)), c + V((0, -.085, .030))], [.012, .040, .062, .054, .024], "bone_ivory", 9)
        for sg in (1, -1):
            h.add(sg_sweep, [c + V((sg * .038, -.050, .018)), c + V((sg * .056, .020, .020)), c + V((sg * .044, .090, .026)), c + V((sg * .016, .165, .036))], [.020, .036, .030, 0], "iron_grey", 6, flat=.45, up=V((sg, 0, .3)), cap=False)
            h.add(sg_sweep, [c + V((sg * .010, .140, .032)), c + V((sg * .012, .185, .038))], [.013, 0], "robe_charcoal", 5, cap=False)
        q = c + V((0, -.092, .078))
        h.add(sg_sweep, [c + V((0, -.066, .018)), c + V((0, -.088, .050)), q], [.036, .030, .030], "bone_ivory", 8)
        h.add(sg_ball, q, .038, "bone_ivory", 9, 7)
        h.add(sg_sweep, [q + V((0, -.028, -.004)), q + V((0, -.062, -.008)), q + V((0, -.084, -.020))], [.016, .012, 0], "blood_dark", 6, cap=False)
        for sg in (1, -1):
            h.add(sg_ball, q + V((sg * .029, -.018, .010)), .0095, "robe_charcoal", 6, 4)
        h.done("head_town_peg")

    # ================================================================ Verna, who keeps the griffins: a flier's cap, goggles, and lunch in the band
    if "verna" in want:
        h = SgHead("bve", {"leather_brown": "6E4A30", "cloth_linen": "D8CBA8", "steel": "B8904A", "iron_grey": "8FA3B0", "iron_dark": "4C565F", "blood_dark": "B23A2B", "hair": "4A3228"})
        h.scalp("leather_brown", .124, 1.610, 1.858, 1.778)
        for sg in (1, -1):  # ear flaps, fleece showing
            e = h.p(sg * 92, .122, 1.700, 1.05)
            h.add(sg_sweep, [e + V((0, 0, .050)), e + V((sg * .008, 0, .010)), e + V((sg * .012, -.004, -.050)), e + V((sg * .010, -.010, -.085))], [.034, .042, .036, .012], "leather_brown", 7, flat=.42, up=V((1, 0, 0)))
            h.add(sg_sweep, [e + V((sg * .010, -.010, -.080)), e + V((sg * .012, -.014, -.150))], .008, "cloth_linen", 5)
            h.add(sg_ball, e + V((sg * .012, -.014, -.158)), .015, "blood_dark", 7, 5)
            c = h.p(sg * 21, .134, 1.822, 1.10)  # goggles pushed up
            d = out(c).normalized()
            h.add(sg_sweep, [c - d * .010, c + d * .020], .040, "steel", 11)
            h.add(sg_sweep, [c + d * .016, c + d * .024], .031, "iron_grey", 11)
        band(h, 1.814, .129, "cloth_linen", .013, dip=0)
        c = h.p(-98, .150, 1.850)  # a herring
        t = V((.10, -.62, .78)).normalized()
        h.add(sg_sweep, [c - t * .090, c - t * .060, c, c + t * .055, c + t * .085], [.008, .017, .029, .022, .006], "iron_grey", 8, flat=.6, up=V((1, 0, 0)))
        h.add(sg_sweep, [c - t * .080, c - t * .125], [.006, .032], "iron_dark", 6, flat=.4, up=V((1, 0, 0)))
        h.add(sg_ball, c + t * .056 + V((-.014, 0, .003)), .008, "shadow", 6, 4)
        b = h.p(100, .134, 1.812)  # and a feather off one of her griffins
        h.add(sg_sweep, sg_curve([b, b + V((.028, .040, .110)), b + V((.050, .130, .200))], 5), [.010, .026, .034, .032, .020, 0], "cloth_linen", 6, flat=.32, up=V((1, 0, 0)), cap=False)
        h.add(sg_sweep, sg_curve([b, b + V((.032, .040, .110)), b + V((.056, .122, .188))], 5), .006, "leather_brown", 5)
        h.done("head_town_verna")


_oni_band_hats()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
