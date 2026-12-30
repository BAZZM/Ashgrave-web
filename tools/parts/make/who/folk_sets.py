"""Two more sets of town clothes: `haori`, a crested coat worn open over a long robe (merchants, officials), and `coat`, a padded
winter coat with a big fleece collar (the moor and the fells). Worn through TOWN in tools/tailor_import.py as the older five are."""


def _folk_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    want = os.environ.get("SG_SETS", "haori,coat").split(",")
    round_ = lambda p: p - V((0, .045, p.z))

    def disc(T, an, z, off, r, mats):
        """Flat rings, one on another: a crest."""
        p, d = sg_trunk(R(an), z, off)
        return [sg_studs(f"{T}{i}", [(p + d * .003 * i, d)], r * k, .004, m, 14) for i, (k, m) in enumerate(mats)]

    def smaller(objs, k):
        for o in objs:
            for v in o.data.vertices:
                v.co.x *= k; v.co.y = .012 + (v.co.y - .012) * k
        return objs

    # ================================================================ haori
    if "haori" in want:
        sg_paint({"cloth_navy": "2C3557", "cloth_slate": "8E8A7C", "cloth_bone": "EFE7D2", "leather": "6B563F", "robe_charcoal": "23252F", "shadow": "121317"})
        T = "dtha_"
        k_ = sg_kimono(T, "cloth_navy", "cloth_bone", "cloth_slate", .022)
        o = list(k_)
        # what shows between the open fronts: the robe under it and its sash
        us = [-1 + 2 * i / 10 for i in range(11)]
        rows = [[sg_trunk(R(u * w), z, .034 + (.012 if .3 < s < .9 else 0))[0] for u in us] for z, w, s in ((1.330, 6, 0), (1.250, 17, .2), (1.150, 24, .2), (1.090, 26, .2), (1.000, 27, .2))]
        o.append(sg_grid(T + "front", rows, "cloth_slate", hint=round_))
        rows = [[sg_trunk(R(u * 27), z, f)[0] for u in us] for z, f in ((1.092, .034), (1.088, .050), (1.015, .050), (1.010, .034))]
        o.append(sg_grid(T + "obi", rows, "robe_charcoal", hint=round_))
        for sg in (1, -1):  # the long straight lapels
            c = sg_curve([sg_trunk(R(sg * a), z, .050)[0] for a, z in ((84, 1.512), (66, 1.500), (48, 1.470), (30, 1.330), (28, 1.180), (28, 1.000))], 12)
            o.append(sg_sweep(T + f"lapel{sg}", sg_over(c, k_[0], .016), [.026, .034, .036, .036, .036, .036, .036], "cloth_navy", 6, up=round_, flat=.42))
            o += disc(T + f"crest{sg}", sg * 47, 1.345, .050, .034, ((1, "cloth_bone"), (.66, "cloth_navy"), (.36, "cloth_bone")))
            q = [sg_trunk(R(sg * a), z, .074)[0] for a, z in ((26, 1.225), (13, 1.196), (0, 1.190))]
            o.append(sg_sweep(T + f"cord{sg}", sg_curve(q, 5), .0085, "cloth_bone", 6))
            e = sg_trunk(R(sg * 3), 1.185, .078)[0]
            o.append(sg_sweep(T + f"end{sg}", [e, e + V((sg * .012, -.004, -.050)), e + V((sg * .016, -.002, -.105))], [.008, .010, .016], "cloth_bone", 6))
        o.append(sg_ball(T + "knot", sg_trunk(0, 1.190, .080)[0], .019, "cloth_bone", 9, 6, (1.3, .8, 1)))
        o += disc(T + "crestb", 180, 1.375, .036, .046, ((1, "cloth_bone"), (.66, "cloth_navy"), (.36, "cloth_bone")))
        sg_plain("torso_town_haori", o)
        sg_plain("sleeves_town_haori", sg_sleeves("vtha_", "cloth_navy", "cloth_slate", "robe_charcoal", .158, end=.630, back=.040, folds=2))
        inner = smaller(sg_robe("sktha_i", "cloth_slate", "robe_charcoal", "robe_charcoal", 1.005, .200, .085, 7, .055), .93)
        outer = sg_robe("sktha_o", "cloth_navy", "cloth_navy", "cloth_slate", 1.020, .520, .105, 5, .035, gap=24)
        sg_plain("skirt_town_haori", inner + outer)

    # ================================================================ winter coat
    if "coat" in want:
        sg_paint({"cloth_slate": "5C5148", "cloth_navy": "37343A", "cloth_bone": "D9CFB8", "leather": "7A5C3C", "robe_charcoal": "2A282D", "shadow": "121317"})
        T = "dtco_"
        body = sg_kimono(T, "cloth_slate", "cloth_navy", "cloth_slate", .020, .030)[:1]
        o = list(body)
        quilt = lambda z: sg_over([sg_trunk(R(a), z, .036)[0] for a in range(0, 361, 18)], body[0], .003)
        for i, z in enumerate((1.360, 1.245, 1.140)):
            o.append(sg_sweep(T + f"q{i}", quilt(z), .0075, "cloth_navy", 5, up=round_, flat=.55, cap=False))
        band = sg_over(sg_curve([sg_trunk(R(-7), z, .040)[0] for z in (1.440, 1.340, 1.200, 1.040)], 8), body[0], .008)
        o.append(sg_sweep(T + "band", band, .026, "cloth_navy", 6, up=lambda p: V((0, -1, 0)), flat=2.4 if False else .5))
        for z in (1.375, 1.275, 1.165):  # toggles
            c = sg_over([sg_trunk(R(-7), z, .055)[0]], body[0], .024)[0]
            o.append(sg_sweep(T + f"tog{z}", [c + V((-.034, .004, .004)), c + V((-.018, 0, 0)), c + V((.018, 0, 0)), c + V((.034, .004, -.004))], [.006, .012, .012, .006], "leather", 7))
        hy = SG_HC.y
        ring = [V((sin(R(a)) * (.118 + .020 * sin(R(a)) ** 2), hy + .012 - cos(R(a)) * .112 - .010, 1.538 - .042 * max(cos(R(a)), 0) ** 1.5 + .012 * max(-cos(R(a)), 0))) for a in range(14, 347, 12)]
        o.append(sg_sweep(T + "fleece", ring, [.040] + [.057 + .0065 * (i % 2) for i in range(len(ring) - 2)] + [.040], "cloth_bone", 9, up=V((0, 0, 1))))
        o += sg_sash(T, "leather", 1.035, .034, .052)
        o.append(sg_ball(T + "buckle", sg_trunk(R(0), 1.030, .076)[0], .026, "cloth_navy", 10, 6, (1.2, .5, 1)))
        sg_plain("torso_town_coat", o)
        sl = []
        for s_, sg in (("l", 1), ("r", -1)):
            def tube_(nm, spec, mat, dy=0.0):
                rows = [[V((sg * x, .065 + dy + sin(a) * r * 1.05, 1.441 + cos(a) * r)) for a in [2 * pi * k / 14 for k in range(14)]] for x, r in spec]
                sl.append(sg_solid(sg_grid(nm, rows, mat, closed=True, hint=None)))
            tube_(f"up{s_}", ((.130, .070), (.165, .094), (.215, .098), (.262, .094), (.270, .085), (.278, .092), (.340, .094), (.392, .086), (.415, .060)), lambda r, c: "cloth_navy" if r in (3, 4) else "cloth_slate")
            tube_(f"lo{s_}", ((.405, .060), (.420, .084), (.470, .090), (.518, .086), (.526, .077), (.534, .084), (.590, .084), (.612, .072)), lambda r, c: "cloth_navy" if r in (3, 4) else "cloth_slate")
            tube_(f"cuff{s_}", ((.600, .055), (.602, .084), (.618, .096), (.645, .097), (.662, .086), (.664, .058)), "cloth_bone")
        sg_plain("sleeves_town_coat", sl)
        o = sg_robe("sktco_", "cloth_slate", "cloth_bone", "robe_charcoal", 1.010, .500, .100, 5, .030, gap=9)
        for i, t in enumerate((.36, .66)):
            path = []
            for j in range(0, 37):
                a = R(11 + 338 * j / 36)
                rx = .172 + .052 * sin(pi * min(t * 1.6, 1) / 2) + .100 * t ** 1.3 + .003
                ry = .128 + .046 * sin(pi * min(t * 1.6, 1) / 2) + .100 * t ** 1.3 + .003
                f = 1 + .030 * sg_ss(.10, .9, t) * cos(5 * a)
                path.append(V((sin(a) * rx * f, .012 + .03 * t - cos(a) * ry * f, 1.010 - .510 * t)))
            o.append(sg_sweep(f"sktco_q{i}", path, .0075, "cloth_navy", 5, up=lambda p: p - V((0, .012, p.z)), flat=.55))
        sg_plain("skirt_town_coat", o)


_folk_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
