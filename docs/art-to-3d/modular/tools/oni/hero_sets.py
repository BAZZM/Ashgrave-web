"""Four armour sets for the hero (batch 12): Ronin and its richer Shogun, Fox and its feathered Raven. Slim, no ox horns.
Heads leave the hero's own eyes showing. Shields: grip at the origin, outer face to +Z in the file, up +Y."""


def _oni_hero_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "ronin,shogun,fox,raven").split(",")
    TAS = [("fc", -21, 21, "lr", False), ("fl", 26, 70, "l", False), ("fr", -70, -26, "r", False), ("sl", 75, 118, "l", False),
           ("sr", -118, -75, "r", False), ("bl", 123, 177, "l", True), ("br", -177, -123, "r", True)]

    def feather(nm, p, d, up, L, w, mat):
        """One fat feather from p along d, its face toward up."""
        side = [p, p + d * L * .35 + up * .008, p + d * L * .72 + up * .006, p + d * L]
        return sg_sweep(nm, side, [w * .62, w, w * .86, w * .16], mat, 6, up=lambda q: up, flat=.34)

    # ================================================================ Ronin, Shogun
    for who, C in (("ronin", {"iron_dark": "4C566B", "iron_grey": "8B8272", "robe_charcoal": "33343F", "leather": "6B4F3C", "cloth_bone": "B8AE98", "blood_dark": "A3342B", "shadow": "121317"}),
                   ("shogun", {"iron_dark": "3A3F5C", "iron_grey": "B08F4E", "robe_charcoal": "2B2C3A", "leather": "4A3440", "cloth_bone": "D8CCAE", "blood_dark": "A3342B", "ember": "E3AE45", "shadow": "121317"})):
        if who not in want:
            continue
        rich = who == "shogun"
        T = who[:3] + "_"
        h = SgHead(who[:3], C)
        h.kabuto("iron_dark", "iron_grey", .132, .150, 1.738, 1.898, 8, .036, .066, .150, 4)
        for sg in (1, -1):  # chin cord, and small turned-back flaps
            h.add(sg_sweep, sg_curve([V((sg * .128, hy - .040, 1.735)), V((sg * .112, hy - .062, 1.640)), V((sg * .070, hy - .092, 1.548)), V((0, hy - .108, 1.520))], 7), .0095, "blood_dark", 6)
            h.add(sg_sweep, [h.p(sg * 70, .150, 1.712), h.p(sg * 58, .178, 1.722), h.p(sg * 50, .200, 1.742)], [.022, .030, .022], "iron_dark", 6, up=V((sg * .4, -1, 0)), flat=.4)
        h.add(sg_ball, V((0, hy - .112, 1.516)), .017, "blood_dark", 8, 5)
        c = V((0, hy - .166, 1.800))
        if rich:  # two tall flat blades and a sun between them
            for sg in (1, -1):
                h.add(sg_sweep, sg_curve([c + V((sg * .012, 0, -.020)), c + V((sg * .062, -.010, .030)), c + V((sg * .098, .000, .120)), c + V((sg * .088, .018, .225)), c + V((sg * .062, .030, .300))], 8),
                      [.016, .024, .027, .028, .029, .029, .026, .018, .004], "iron_grey", 6, up=V((0, -1, 0)), flat=.34)
            h.add(sg_ball, c + V((0, -.012, .030)), .036, "ember", 12, 6, (1, .45, 1))
        else:  # a plain worn half moon
            h.add(sg_sweep, [c + V((sin(R(a)) * .070, -.006 + .3 * abs(sin(R(a)) * .07), .060 - cos(R(a)) * .070)) for a in range(-108, 109, 18)], [.003, .010, .015, .018, .020, .021, .022, .021, .020, .018, .015, .010, .003], "iron_grey", 6, up=V((0, -1, 0)), flat=.45)
        h.done(f"head_{who}")

        o = sg_do("d" + T, "iron_dark", "iron_grey", "robe_charcoal", lames=4, top=1.258, swell=.014)
        for k, z in enumerate((1.210, 1.150, 1.090)):  # lacing: pairs of fat stitches down the rows
            o.append(sg_studs(f"d{T}lace{k}", [(p + d * .010, d) for p, d in (sg_trunk(R(a + q), z, .052) for a in (-44, -15, 15, 44) for q in (-3.6, 3.6))], .0095, .010, "blood_dark", 5))
        for sg in (1, -1):  # the shoulder straps
            o.append(_civ_skinw(sg_sweep(f"d{T}strap{sg}", sg_over(sg_curve([sg_trunk(R(sg * 27), 1.395, .046)[0], V((sg * .108, hy - .070, 1.482)), V((sg * .116, hy + .010, 1.512)), V((sg * .108, hy + .078, 1.486)), sg_trunk(R(180 - sg * 27), 1.400, .044)[0]], 12), o[0], .010),
                                                .028, "iron_dark" if rich else "leather", 6, up=lambda p: p - V((p.x * .4, .04, 1.36)), flat=.42)))
        sash = [sg_trunk(2 * pi * i / 24, 1.005, .044)[0] for i in range(25)]
        o.append(_civ_skinw(sg_sweep(f"d{T}cord", sash, .017, "blood_dark", 6, up=lambda p: p - V((0, SG_YC, p.z)), cap=False)))
        o.append(sg_ball(f"d{T}knot", sash[0] + V((0, -.014, 0)), .030, "blood_dark", 8, 5, (1.4, 1, 1)))
        if rich:
            c0 = sg_trunk(0, 1.345, .060)[0]
            o.append(sg_ball(f"d{T}sun", c0, .034, "ember", 12, 6, (1, .4, 1)))
        sg_plain(f"torso_{who}", o)
        for sg, sd in ((1, "l"), (-1, "r")):
            sg_plain(f"shoulder_{sd}_{who}", sg_sode(f"s{T}", sg, "iron_dark", "iron_grey", "blood_dark", n=5 if rich else 4, size=.84, length=.205)[0])
        sg_plain(f"arms_{who}", sg_arms("a" + T, "iron_dark", "iron_grey", "robe_charcoal", 3, (-44, 0, 44), .050))
        sg_plain(f"legs_{who}", sg_legs("l" + T, "iron_dark", "iron_grey", "robe_charcoal", 3, (-40, 0, 40), .060))
        sg_plain(f"skirt_{who}", sg_tassets("k" + T, TAS, 1.000, .310, 4, "iron_dark", "iron_grey", off=.048, bloom=.16))

        # a tall wooden war shield: seven rounded boards bent to a shallow curve, two iron bands
        o = []
        cy = lambda x: -.060 + 1.0 * x * x
        for k in range(7):
            x = -.216 + .072 * k
            top = .520 - 1.1 * x * x
            o.append(sg_sweep(f"h{T}board{k}", [V((x, cy(x), z)) for z in (-.500 + .5 * x * x, -.485 + .5 * x * x, 0, top - .018, top)], [w_ * _sm.hypot(1, 2 * x) for w_ in (.032, .041, .041, .041, .030)], "leather", 8, up=V((-2 * x, -1, 0)).normalized(), flat=.42))
        for z in (.330, -.310):
            o.append(sg_sweep(f"h{T}band{z}", [V((x, cy(x) - .020, z)) for x in np.linspace(-.262, .262, 9)], [.020, .024, .024, .024, .024, .024, .024, .024, .020], "iron_grey", 6, up=V((0, -1, 0)), flat=.42))
            o.append(sg_studs(f"h{T}nail{z}", [(V((x, cy(x) - .030, z)), V((-2 * x, -1, 0)).normalized()) for x in (-.216, -.108, 0, .108, .216)], .012, .010, "iron_dark"))
        if rich:
            g_ = [[V((sin(2 * pi * j / 18) * q, y + .9 * (sin(2 * pi * j / 18) * q) ** 2, .010 + cos(2 * pi * j / 18) * q)) for j in range(18)] for y, q in ((-.098, .002), (-.096, .080), (-.092, .092), (-.100, .100), (-.096, .122), (-.070, .126))]
            o.append(sg_grid(f"h{T}sun", g_, lambda r, c: "ember" if r < 2 else "iron_grey", closed=True, hint=lambda p: p - V((0, .05, .01))))
        else:
            o.append(sg_sweep(f"h{T}mark", [V((sin(R(a)) * .108, cy(sin(R(a)) * .108) - .020, .010 - cos(R(a)) * .108)) for a in range(25, 336, 20)], [.008] + [.017] * 14 + [.008], "cloth_bone", 6, up=V((0, -1, 0)), flat=.45))
        o.append(sg_sweep(f"h{T}grip", [V((0, -.052, .110)), V((0, .000, .078)), V((0, .000, 0)), V((0, .000, -.078)), V((0, -.052, -.110))], .0155, "robe_charcoal", 7, up=V((1, 0, 0))))
        sg_plain(f"shield_{who}", o)

    # ================================================================ Fox, Raven
    for who, C in (("fox", {"cloth_slate": "59637C", "cloth_navy": "343A4C", "cloth_bone": "D8CFBC", "iron_grey": "8D8778", "blood_dark": "B8382B", "leather": "4C3F3A", "shadow": "121317", "iron_dark": "59606E"}),
                   ("raven", {"cloth_slate": "3E4258", "cloth_navy": "2A2C3C", "cloth_bone": "4A4E63", "iron_grey": "8A7C62", "blood_dark": "7E2A35", "leather": "3A3238", "shadow": "121317", "iron_dark": "4A4F62", "iron_black": "525A75"})):
        if who not in want:
            continue
        fe = who == "raven"
        T = who[:3] + "_"
        h = SgHead(who[:3] + "h", C)
        h.scalp("cloth_slate", .126, 1.545, 1.862, 1.752)
        F = SgFace(.118, .145, hy, [(0, 1.628, 11, .028, .046 if not fe else .030), (0, 1.545, 26, .020, .018), (-36, 1.622, 16, .020, .010), (36, 1.622, 16, .020, .010)])
        h.add(lambda nm: F.sheet(nm, -90, 90, lambda a: 1.512 + .050 * (abs(a) / 90) ** 2, lambda a: 1.652 + .012 * (abs(a) / 90) + .016 * sg_bump(a, 0, 13), "cloth_bone", 18, 8))
        # a rolled brow band, tied behind with two tails
        band = [h.p(a, .129, 1.752 + .014 * cos(R(a)), 1.12) for a in range(0, 361, 20)]
        h.add(sg_sweep, band, .016, "blood_dark", 6, up=lambda p: p - V((0, hy, p.z)), flat=.6, cap=False)
        kb = h.p(180, .142, 1.736, 1.12)
        h.add(sg_ball, kb, .024, "blood_dark", 8, 5)
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([kb, kb + V((sg * .034, .040, -.050)), kb + V((sg * .056, .062, -.150)), kb + V((sg * .070, .066, -.240 - .02 * sg))], 6), [.012, .022, .026, .027, .028, .026, .018], "blood_dark", 6, up=V((0, 1, 0)), flat=.34)
            if not fe:  # folded cloth ears, and the fox's painted whiskers
                b = h.p(sg * 42, .092, 1.822, 1.08)
                h.add(sg_sweep, sg_curve([b, b + V((sg * .016, -.004, .050)), b + V((sg * .030, .004, .112))], 5), [.036, .036, .030, .021, .010, 0], "cloth_slate", 6, up=V((0, -1, 0)), flat=.55, cap=False)
                h.add(sg_sweep, [b + V((sg * .006, -.020, .014)), b + V((sg * .015, -.021, .048)), b + V((sg * .024, -.010, .084))], [.017, .015, .004], "blood_dark", 5, up=V((0, -1, 0)), flat=.4)
                for z0 in (1.612, 1.590):
                    h.add(lambda nm: F.brush(nm, [(sg * 22, z0 - .004), (sg * 38, z0 + .002), (sg * 54, z0 + .014)], [.003, .008, .003], "blood_dark", .002, 5, 4))
            else:  # feathers swept back over the ears
                for k, (a, z, L) in enumerate(((64, 1.800, .150), (84, 1.770, .165), (104, 1.735, .150))):
                    p = h.p(sg * a, .118, z, 1.10)
                    up = (p - V((0, hy, z - .02))).normalized()
                    h.add(lambda nm: feather(nm, p, V((sg * .34, .90, .34 - .22 * k)).normalized(), up, L, .036, "iron_black" if k % 2 else "cloth_navy"))
        if fe:  # a short thick beak on the mask
            rows = []
            for t in (0, .35, .7, .95):
                w = .040 * (1 - t) ** .7 + .004
                c = V((0, hy - .122 - .105 * t, 1.640 - .010 * t - .040 * t ** 2.4))
                rows.append([c + V((sin(R(a)) * w, 0, cos(R(a)) * w * 1.05)) for a in range(0, 360, 40)])
            rows.append([sum(rows[-1], V()) / 9 + V((0, -.004, -.004))] * 9)
            h.add(sg_grid, rows, "iron_grey", closed=True, hint=lambda p: p - V((0, max(p.y, hy - .20), 1.640 - .040 * max(0, (hy - .122 - p.y) / .105) ** 2.4)))
        else:
            h.add(sg_ball, F.at(0, 1.640, .004), .014, "shadow", 8, 5, (1.3, 1, .9))
        h.done(f"head_{who}")

        o = sg_kimono("d" + T, "cloth_slate", "cloth_navy", "cloth_navy", .022) + sg_sash("d" + T, "cloth_navy", 1.040, .062, .034, "blood_dark")
        # the scarf: one fat loose roll, its two ends down the back
        ring_ = [V((sin(a) * .134, hy + .014 - cos(a) * .132 - .014 * max(cos(a), 0), 1.516 - .030 * max(cos(a), 0) ** 1.5 + .008 * sin(3 * a))) for a in [2 * pi * i / 20 for i in range(21)]]
        o.append(sg_sweep(f"d{T}scarf", ring_, [.036, .040, .034, .038] * 5 + [.036], "blood_dark", 7, up=V((0, 0, 1)), flat=.95, cap=False))
        for sg, L in ((1, .34), (-1, .26)):
            b = V((sg * .034, hy + .144, 1.508))
            o.append(sg_sweep(f"d{T}tail{sg}", sg_curve([b, b + V((sg * .010, .040, -.090)), b + V((sg * .024, .046, -L * .7)), b + V((sg * .030, .058, -L))], 6), [.024, .032, .038, .042, .044, .044, .034], "blood_dark", 6, up=V((0, 1, 0)), flat=.30))
        o.append(_civ_skinw(sg_sweep(f"d{T}belt", sg_over(sg_curve([sg_trunk(R(a), z, .030)[0] for a, z in ((40, 1.120), (18, 1.200), (-8, 1.290), (-32, 1.375))], 9), o[0], .010), .020, "leather", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.45)))
        o.append(sg_ball(f"d{T}pouch", sg_trunk(R(62), 1.010, .072)[0], .044, "leather", 10, 6, (1, .7, 1)))
        sg_plain(f"torso_{who}", o)
        for sg, sd in ((1, "l"), (-1, "r")):
            if fe:  # three rows of feathers lying outward over the joint
                o = [sg_ball(f"s{T}pad{sd}", V((sg * .200, .064, 1.452)), .092, "cloth_navy", 10, 6, (1.2, 1, .92))]
                for k, (x, m) in enumerate(((.285, 7), (.232, 6), (.178, 5))):
                    for q in range(m):
                        an = R(-96 + 192 * (q + .5) / m)
                        n_ = V((.18 * sg, sin(an), cos(an))).normalized()
                        rr = .094 + .010 * k
                        p = V((sg * x, .064 + sin(an) * rr * 1.08, 1.445 + cos(an) * rr))
                        o.append(feather(f"s{T}f{sd}{k}{q}", p, (V((sg, 0, 0)) + n_ * (-.05 + .08 * k)).normalized(), n_, .125, .040, "iron_black" if (q + k) % 2 else "cloth_slate"))
            else:  # a small quilted pad of two rows
                o = sg_sode(f"s{T}", sg, "cloth_slate", "cloth_navy", "iron_grey", n=2, size=.72, length=.130, knots=True)[0]
            sg_plain(f"shoulder_{sd}_{who}", o)
        sg_plain(f"sleeves_{who}_short", sg_short_sleeves("v" + T, "cloth_slate", "cloth_navy", "cloth_navy"))
        sg_plain(f"arms_{who}", sg_arms("a" + T, "iron_dark", "cloth_bone", "cloth_navy", 4, (0,), .046, cap=False))
        sg_plain(f"legs_{who}", sg_legs("l" + T, "iron_dark", "cloth_bone", "cloth_navy", 4, (0,), 0))
        o = sg_tassets("k" + T, [("fl", 8, 74, "l", False), ("fr", -74, -8, "r", False), ("bl", 100, 176, "l", True), ("br", -176, -100, "r", True)], 1.000, .340, 1 if not fe else 2, "cloth_slate", "cloth_navy", off=.040, bloom=.18, cols=5)
        if fe:  # tail feathers behind
            for k, (z, m, L) in enumerate(((.940, 6, .300), (.985, 5, .230))):
                for q in range(m):
                    a = 180 + (-62 + 124 * q / (m - 1))
                    p, d = sg_trunk(R(a), z, .064 + .012 * k)
                    o.append(feather(f"k{T}t{k}{q}", p, (V((0, 0, -1)) + d * .34).normalized(), (d + V((0, 0, .34))).normalized(), L, .048, "iron_black" if (q + k) % 2 else "cloth_navy"))
        sg_plain(f"skirt_{who}", o)

        # the iron war fan, open: eleven folds between two thick guards
        o = []
        n, a0 = 10, 72
        P = lambda a, q, y: V((sin(R(a)) * q, y, .040 + cos(R(a)) * q))
        fr, bk = [], []
        for q in (.130, .200, .300, .390, .440):
            rf, rb = [], []
            for i in range(n * 2 + 1):
                a = -a0 + a0 * i / n
                y = -.028 - (.014 if i % 2 else 0) * (q / .44)
                e = q + ((.030 if i % 2 else -.012) if fe and q > .43 else 0)
                rf.append(P(a, e, y - .005)); rb.append(P(a, e, y + .005))
            fr.append(rf); bk.append(rb)
        o.append(sg_grid(f"h{T}leaf", fr + bk[::-1] + [fr[0]], lambda r, c: "iron_grey" if r in (3, 4, 5) else "blood_dark" if r in (1, 7) and 5 <= c <= 14 else "cloth_slate" if fe else "cloth_bone",
                         hint=lambda p: V((0, -1, 0)) if p.y < -.028 - .007 * _sm.hypot(p.x, p.z - .04) / .44 else V((0, 1, 0))))
        for i in range(0, n * 2 + 1, 2 if not fe else 4):
            a = -a0 + a0 * i / n
            edge = i in (0, n * 2)
            o.append(sg_sweep(f"h{T}rib{i}", [P(a, q, -.028) for q in (.0, .14, .30, .440 if edge else .400)], [.012, .014, .015, .013] if edge else [.009, .010, .010, .007], "iron_dark", 6, up=V((0, -1, 0)), flat=.8))
        o.append(sg_sweep(f"h{T}pivot", [V((0, y, .040)) for y in (-.048, -.044, -.006, .000)], [.016, .024, .024, .016], "iron_grey", 10, up=V((0, 0, 1))))
        o.append(sg_sweep(f"h{T}grip", [V((0, -.020, .050)), V((0, -.006, .010)), V((0, 0, -.050)), V((0, 0, -.120))], [.018, .019, .018, .021], "leather", 8, up=V((0, 1, 0))))
        o.append(sg_sweep(f"h{T}cord", [V((0, 0, -.118)), V((.006, .004, -.160)), V((-.004, .006, -.225))], [.010, .016, .019], "blood_dark", 6))
        sg_plain(f"shield_{who}", o)


_oni_hero_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
