"""Headwear for the two cities' people (batch 13). Each is worn over the game's own face and takes the place of the hair, so what
hair should show is part of it. Named head_town_* so that tools/tailor_import.py fits them as it does the older town hats.
A person's dyes go by colour name (cloth_navy, cloth_slate, cloth_bone, leather...), so a hat keeps to names its wearer's row does not dye."""


def _oni_city_hats():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "flatcap,starch,threehats,alderman,preacher,owlbun,dyer,diva").split(",")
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

    # ================================================================ Sensei Ackroyd: a shinobi's hood, and over it the flat cap
    if "flatcap" in want:
        h = SgHead("cfc", {"cloth_ash": "8A8069", "cloth_indigo": "2A2C38", "leather_brown": "6B6350", "blood_dark": "B23A2B"})
        h.hood("cloth_indigo", "cloth_indigo", (.020, 1.868), .134, 56, 1.500)
        rows = [[h.p(20 * c, r * (1 + .05 * cos(R(20 * c))), z + .020 * cos(R(20 * c)) * f, 1.16) + V((0, -.020, 0)) for c in range(18)] for z, r, f in ((1.772, .128, -.5), (1.780, .150, -.6), (1.812, .176, -1.0), (1.846, .168, -1.6), (1.874, .120, -1.4), (1.886, .060, -.8), (1.888, .006, 0))]
        h.add(sg_grid, rows, lambda r, c: "leather_brown" if r < 1 else "cloth_ash", closed=True)
        pk = [[h.p(a, r * (1 - .10 * abs(a / 56) ** 2), z - .014 * (1 - (a / 56) ** 2), 1.16) + V((0, -.020, 0)) for a in range(-56, 57, 14)] for r, z in ((.128, 1.786), (.215, 1.768), (.222, 1.758), (.128, 1.768))]
        h.add(lambda n, *a, **k: sg_solid(sg_grid(n, *a, **k)), pk, "leather_brown", closed=False)
        h.add(sg_ball, h.p(0, .000, 1.890) + V((0, -.020, 0)), .017, "leather_brown", 8, 5)
        move(h, 3, about((0, hy, 1.80), -14))  # pushed back: he stoops, and the peak hid his eyes
        kb = h.p(180, .146, 1.690, 1.05)
        h.add(sg_ball, kb, .022, "blood_dark", 8, 5)
        for sg in (1, -1):
            tail(h, kb, "blood_dark", sg, .150 + .03 * sg, .026)
        h.done("head_town_flatcap")

    # ================================================================ Ada Pumphrey: a coif starched until it could fly
    if "starch" in want:
        h = SgHead("cst", {"cloth_bone": "EFE7D2", "cloth_navy": "2C3557", "cloth_slate": "C9C6BC", "steel": "B8904A"})
        h.scalp("cloth_bone", .121, 1.600, 1.856, 1.772)
        band(h, 1.776, .124, "cloth_navy", .017)
        for sg in (1, -1):
            n = 9
            top, bot = [], []
            for i in range(n):
                t = i / (n - 1)
                w = .115 * (1 - .52 * t ** 2)
                c = V((sg * (.030 + .285 * t), hy - .035 + .060 * t, 1.846 + .030 * sin(pi * t) + .135 * t ** 2.1))
                top.append([c + V((-sg * .004, d * w, .034 * (1 - abs(d) ** 1.6) * (1 - .6 * t) + .009)) for d in (-1, -.6, 0, .6, 1)])
                bot.append([c + V((sg * .004, d * w, .034 * (1 - abs(d) ** 1.6) * (1 - .6 * t) - .009)) for d in (-1, -.6, 0, .6, 1)])
            rows = [a + b[::-1] for a, b in zip(top, bot)]
            h.add(lambda nm, *a, **k: sg_solid(sg_grid(nm, *a, **k)), rows, lambda r, c: "cloth_slate" if 5 <= c <= 8 else "cloth_bone", closed=True)
        h.add(sg_ball, h.p(0, .134, 1.792, 1.10), .024, "steel", 9, 6, (1, .6, 1.25))
        kb = h.p(180, .130, 1.620, 1.05)
        for sg in (1, -1):
            tail(h, kb, "cloth_bone", sg, .120, .030)
        h.done("head_town_starch")

    # ================================================================ Winnie Tatters: three hats, all for sale
    if "threehats" in want:
        h = SgHead("cth", {"cloth_linen": "B9A067", "leather_brown": "7A5E48", "cloth_indigo": "3A4568", "blood_dark": "B23A2B", "cloth_ash": "5D5360", "iron_grey": "8C8F98", "steel": "B8904A", "bone_ivory": "EFE7D2", "hair_grey": "9A9690"})
        h.scalp("hair_grey", .113, 1.640, 1.840, 1.775)
        for sg in (1, -1):
            h.lock(sg * 62, 1.760, .022, .150, .034, "hair_grey", .108, 0, sg * 10)
        c0 = (0, hy, 1.80)
        prof = [(1.786, .100), (1.776, .222), (1.786, .232), (1.800, .226), (1.838, .140), (1.862, .128), (1.880, .118), (1.886, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else "leather_brown" if r in (1, 2) else "blood_dark" if r == 4 else "cloth_linen", 20, 1.0)
        move(h, 1, about(c0, 4, 5))
        prof = [(1.872, .080), (1.868, .156), (1.882, .162), (1.892, .120), (1.950, .112), (1.972, .092), (1.978, .004)]
        h.lathe(prof, lambda r, c: "cloth_indigo" if r != 3 else "steel", 16, 1.0)
        move(h, 1, about((0, hy, 1.87), -3, -9) @ M4.Translation((.014, 0, 0)))
        prof = [(1.965, .050), (1.962, .104), (1.974, .108), (1.984, .088), (2.022, .076), (2.050, .044), (2.058, .004)]
        h.lathe(prof, lambda r, c: "blood_dark" if r != 3 else "bone_ivory", 14, 1.0)
        move(h, 1, about((0, hy, 1.96), 3, 14) @ M4.Translation((-.006, 0, 0)))
        for (x, y, z), L, mt in (((.205, -.060, 1.772), .075, "bone_ivory"),):  # the prices
            p = V((x, hy + y, z))
            h.add(sg_sweep, [p + V((0, 0, .012)), p + V((x * .06, -.006, -.030))], .006, "leather_brown", 5)
            h.add(sg_beam, [p + V((x * .06, -.008, -.026)), p + V((x * .08, -.012, -.026 - L))], L * .42, .005, mt, up=V((0, 1, 0)), bev=0)
            h.add(sg_beam, [p + V((x * .06, -.018, -.045)), p + V((x * .08, -.020, -.010 - L))], .006, .004, "blood_dark", up=V((0, 1, 0)), bev=0)
        move(h, 6, about((0, hy, 1.80), -13))  # pushed back: she stoops too
        h.done("head_town_threehats")

    # ================================================================ Alderman Proud: a tall lacquered court hat, with the sign already on it
    if "alderman" in want:
        h = SgHead("cal", {"robe_charcoal": "2B2A33", "steel": "C39A45", "blood_dark": "8E2E2A", "bone_ivory": "EFE7D2", "hair_white": "D8D4CA"})
        h.scalp("hair_white", .112, 1.640, 1.835, 1.790)
        for sg in (1, -1):
            h.lock(sg * 82, 1.735, .034, .110, .044, "hair_white", .106, .01, sg * 6)
        prof = [(1.788, .095), (1.780, .162), (1.790, .176), (1.804, .170), (1.812, .128), (1.850, .122), (1.960, .128), (2.045, .146), (2.058, .142), (2.050, .100), (2.046, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else "steel" if r in (2, 7) else "blood_dark" if r == 4 else "robe_charcoal", 18, 1.08, lambda a, i: 1 + (.10 * abs(sin(R(a))) if i in (1, 2, 3) else 0))
        q = h.p(0, .137, 1.905, 1.08)
        h.add(sg_beam, [q + V((-.058, -.006, 0)), q + V((.058, -.006, 0))], .008, .052, "steel", bev=0)
        h.add(sg_beam, [q + V((-.050, -.012, 0)), q + V((.050, -.012, 0))], .008, .043, "bone_ivory", bev=0)
        for i, st in enumerate(([(1, .9), (.3, 1), (0, .5), (.3, 0), (1, .1)], [(.5, 0), (.5, 1)], [(0, 1), (1, 1), (.5, 1), (.5, 0)], [(0, 1), (.5, .5), (1, 1), (.5, .5), (.5, 0)])):
            if i == 2:
                st = [(.5, 0), (.5, .95)]
                h.add(sg_beam, [q + V((-.044 + .024 * i, -.022, .022)), q + V((-.026 + .024 * i, -.022, .022))], .0045, .0045, "robe_charcoal", bev=0)
            if i == 3:
                h.add(sg_beam, [q + V((-.026 + .024 * i, -.022, .024)), q + V((-.035 + .024 * i, -.022, 0))], .0045, .004, "robe_charcoal", up=V((0, 1, 0)), bev=0)
                st = [(0, 1), (.5, .5), (.5, 0)]
            h.add(sg_beam, [q + V((-.044 + .024 * i + .018 * u, -.022, -.024 + .048 * v)) for u, v in st], .0045, .004, "robe_charcoal", up=V((0, 1, 0)), bev=0)
        cord = h.p(100, .150, 1.812, 1.08)
        h.add(sg_sweep, sg_curve([cord, cord + V((.030, .010, -.030)), cord + V((.030, .016, -.120))], 5), .009, "steel", 6)
        h.add(sg_sweep, [cord + V((.030, .016, -.115)), cord + V((.030, .018, -.175))], [.013, .024], "steel", 7)
        move(h, len(h.o) - 3, about((0, hy, 1.79), 5, 0))
        h.done("head_town_alderman")

    # ================================================================ Brother Enoch: a wide black hat, a loom shuttle for a feather
    if "preacher" in want:
        h = SgHead("cpr", {"robe_charcoal": "26262E", "cloth_indigo": "46527A", "steel": "B8904A", "leather_brown": "8A6A48", "hair": "2A2320", "bone_ivory": "EFE7D2"})
        h.scalp("hair", .113, 1.630, 1.835, 1.780)
        for sg in (1, -1):
            h.lock(sg * 74, 1.740, .012, .120, .034, "hair", .107, 0, sg * 8)
        prof = [(1.796, .100), (1.790, .250), (1.800, .258), (1.808, .250), (1.812, .126), (1.836, .124), (1.905, .112), (1.922, .092), (1.926, .004)]
        h.lathe(prof, lambda r, c: "shadow" if r == 0 else "cloth_indigo" if r == 4 else "robe_charcoal", 20, 1.04, lambda a, i: 1)
        o = h.o[-1]
        for v in o.data.vertices:  # the brim rolls up at the sides
            d = abs(v.co.x)
            if d > .13:
                v.co.z += (d - .13) ** 2 * 3.2
        c = h.p(52, .148, 1.838, 1.04)
        t = V((.78, .52, .34)).normalized()
        h.add(sg_sweep, [c - t * .085, c - t * .055, c - t * .02, c + t * .02, c + t * .060, c + t * .100], [0, .015, .024, .024, .016, 0], "leather_brown", 8, cap=False)
        h.add(sg_sweep, [c - t * .030, c + t * .030], .027, "bone_ivory", 8)
        h.add(sg_sweep, sg_curve([c, c + V((.040, .020, -.050)), c + V((.035, .060, -.120)), c + V((.060, .080, -.190))], 6), .007, "bone_ivory", 5)
        h.done("head_town_preacher")

    # ================================================================ Miss Pegg: a bun held up by a ruler and a pencil, and the spectacles
    if "owlbun" in want:
        h = SgHead("cob", {"hair": "4A3228", "steel": "B8904A", "leather": "C39A5A", "blood_dark": "B23A2B", "shadow": "17181D"})
        h.scalp("hair", .118, 1.650, 1.850, 1.778)
        for sg in (1, -1):  # swept back into two points, a little like ears
            h.add(sg_sweep, sg_curve([h.p(sg * 20, .108, 1.800), h.p(sg * 52, .124, 1.836), h.p(sg * 100, .126, 1.800), h.p(sg * 160, .118, 1.780)], 7), [.012, .028, .036, .040, .038, .034, .026, .014], "hair", 7, flat=.7, up=out)
            h.add(sg_sweep, sg_curve([h.p(sg * 42, .100, 1.835), h.p(sg * 48, .122, 1.880), h.p(sg * 54, .146, 1.925)], 4), [.030, .028, .020, .011, 0], "hair", 7, flat=.7, cap=False)
        b = h.p(180, .058, 1.905)
        h.add(sg_ball, b, .070, "hair", 11, 8, (1, .95, .86))
        h.add(sg_sweep, [b + V((cos(R(a)) * .058, sin(R(a)) * .056, -.040)) for a in range(0, 361, 36)], .013, "blood_dark", 6, cap=False)
        h.add(sg_beam, [b + V((-.150, -.018, -.045)), b + V((.140, .012, .060))], .017, .0055, "leather", up=V((0, -1, .3)), bev=0)
        h.add(sg_sweep, [b + V((.120, .020, -.055)), b + V((-.110, -.010, .070))], .0085, "blood_dark", 6)
        h.add(sg_sweep, [b + V((-.108, -.010, .069)), b + V((-.140, -.013, .087))], [.0085, 0], "leather", 6, cap=False)
        for sg in (1, -1):
            c = V((sg * .043, -.132, 1.709))
            h.add(sg_sweep, [c + V((cos(R(a)) * .036, .010 * (sg * cos(R(a)) + 1) * .5, sin(R(a)) * .036)) for a in range(0, 361, 30)], .0055, "steel", 5, cap=False, up=V((0, -1, 0)))
            h.add(sg_sweep, [c + V((sg * .036, .010, .004)), V((sg * .118, -.050, 1.716)), V((sg * .122, hy + .010, 1.712))], .005, "steel", 5)
        h.add(sg_sweep, [V((-.008, -.132, 1.714)), V((0, -.136, 1.718)), V((.008, -.132, 1.714))], .005, "steel", 5)
        h.done("head_town_owlbun")

    # ================================================================ Silas Tenterhook: an indigo cloth with his hooks stuck through it
    if "dyer" in want:
        h = SgHead("cdy", {"cloth_indigo": "3A4880", "cloth_ash": "6478B4", "cloth_linen": "D9D2BE", "steel": "B8904A", "iron_dark": "7D828E"})
        h.scalp("cloth_indigo", .121, 1.630, 1.858, 1.770)
        h.add(sg_rope, [h.p(a, .128, 1.772 - .010 * (1 - cos(R(a))), 1.10) for a in range(0, 360, 15)], .019, "cloth_ash", "cloth_linen", 9, 2, closed=True)
        for a in (-64, -42, -20, 20, 42, 64):  # tenterhooks, ready to hand
            p = h.p(a, .142, 1.772 - .010 * (1 - cos(R(a))), 1.10)
            d = out(p).normalized()
            h.add(sg_sweep, [p + V((0, 0, -.022)), p + V((0, 0, .030)), p + d * .014 + V((0, 0, .046)), p + d * .030 + V((0, 0, .034)), p + d * .030 + V((0, 0, .018))], [.0065, .0065, .0065, .006, .004], "iron_dark", 5)
        kb = h.p(180, .140, 1.735, 1.08)
        h.add(sg_ball, kb, .026, "cloth_ash", 8, 6)
        for i, x in enumerate((-.045, -.015, .018, .048)):  # a skein hung to dry where he will not lose it
            h.add(sg_sweep, sg_curve([kb, kb + V((x * .7, .036, -.050)), kb + V((x, .034, -.150)), kb + V((x * 1.1, .030, -.225 - .02 * (i % 2)))], 6), [.010, .017, .019, .019, .018, .017, .013], ("cloth_indigo", "cloth_ash", "cloth_indigo", "cloth_linen")[i], 6)
        h.add(sg_sweep, [kb + V((-.060, .038, -.165)), kb + V((.062, .038, -.165))], .029, "steel", 7, flat=.8)
        h.done("head_town_dyer")

    # ================================================================ Ottoline Brass: dressed for a part, all of them
    if "diva" in want:
        h = SgHead("cdv", {"hair": "7A3A22", "steel": "C39A45", "blood_dark": "B23A2B", "bone_ivory": "EFE7D2", "cloth_navy": "2C3557"})
        h.scalp("hair", .118, 1.640, 1.846, 1.776)
        for a, z, o_, f_, r in ((62, 1.780, .040, .160, .044), (88, 1.770, .048, .210, .048), (116, 1.770, .050, .240, .050), (146, 1.770, .050, .260, .050), (180, 1.780, .050, .270, .052)):
            for sg in ((1, -1) if a != 180 else (1,)):
                h.lock(sg * a, z, o_, f_, r, "hair", .106, .012, sg * 12 if a != 180 else 0, tip=1.15)
        h.add(sg_ball, h.p(180, .030, 1.858), .072, "hair", 11, 7, (1.1, 1, .7))
        n = 14  # a paper crown, gilded, a size too large and worn like a real one
        lo, hi, li, hh = [], [], [], []
        for i in range(n * 2):
            a = 360 * i / (n * 2)
            z = 1.930 if i % 4 == 0 else 1.868 if i % 2 == 0 else 1.892
            lo.append(h.p(a, .126, 1.812, 1.08)); hi.append(h.p(a, .142, z, 1.08)); hh.append(h.p(a, .134, z, 1.08)); li.append(h.p(a, .116, 1.812, 1.08))
        h.add(lambda nm, *a, **k: sg_solid(sg_grid(nm, *a, **k)), [lo, hi, hh, li, lo], "steel", closed=True)
        for i in range(0, n * 2, 4):
            h.add(sg_ball, h.p(360 * i / (n * 2), .143, 1.938, 1.08), .013, "blood_dark", 7, 5)
        move(h, 1 + n // 2, about((0, hy, 1.82), 6, -7))
        # the two faces of the trade, pushed up on one side
        c = h.p(-66, .150, 1.800)
        d = out(c).normalized(); s = V((-d.y, d.x, 0)); u = V((0, 0, 1))
        for k, (m, o2) in enumerate((("blood_dark", V((0, 0, 0)) + s * .020 - d * .006 + u * .030), ("bone_ivory", d * .012 - u * .012))):
            q = c + o2
            rim = [(0, .068), (.040, .060), (.056, .030), (.050, -.010), (.034, -.044), (0, -.064), (-.034, -.044), (-.050, -.010), (-.056, .030), (-.040, .060)]
            fr = [q + s * x + u * z + d * (.012 - abs(x) * .22) for x, z in rim]
            bk = [p - d * .012 for p in fr]
            h.add(lambda nm, *a, **kk: sg_solid(sg_grid(nm, *a, **kk)), [bk, fr], m, closed=True)
            if k:
                for e in (1, -1):
                    h.add(sg_sweep, [q + s * e * x + u * z + d * (.016 - x * .2) for x, z in ((.012, .014), (.024, .026), (.038, .016))], .006, "shadow", 5)
                h.add(sg_sweep, [q + s * x + u * (-.012 - .020 * (1 - (x / .03) ** 2)) + d * (.016 - abs(x) * .2) for x in (-.030, -.015, 0, .015, .030)], [.005, .008, .009, .008, .005], "shadow", 5)
        h.done("head_town_diva")


_oni_city_hats()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
