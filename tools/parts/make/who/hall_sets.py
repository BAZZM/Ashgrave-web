"""The seven dungeon halls' own armour for the hero: a head, a chest, shoulders or something on the back, and a shield each. Legs,
feet and sleeves stay the cast's own, dyed by models/mod_wear.json `item_dyes`, whose colours by name are the ones painted here.
Heads leave the hero's eyes and brows showing. Shields: grip at the origin, outer face to +Z in the file, up +Y."""


def _oni_hall_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("SG_SETS", "heron,wick,paper,cairn").split(",")
    F_ = V((0, -1, 0))
    H = lambda x, y, z: V((x, hy + y, z))  # a place by the head's middle
    out = lambda p: p - V((0, hy, p.z))

    def feather(nm, p, d, up, L, w, mat, tip=None):
        """One fat feather from p along d, its face toward up; tip: another colour for its end."""
        return sg_sweep(nm, [p, p + d * L * .35 + up * .008, p + d * L * .74 + up * .006, p + d * L], [w * .62, w, w * .9, w * .20],
                        lambda i, j: tip if tip and i == 2 else mat, 6, up=lambda q: up, flat=.34)

    def disc(nm, prof, mat, seg=24, c=(0, 0, 0), sx=1.0, sz=1.0, shape=None):
        """A round thing facing forward: prof [(radius, y)] from the middle of the front round to the back."""
        rows = [[V((c[0] + sin(2 * pi * j / seg) * r * sx * (shape(360 * j / seg) if shape else 1), c[1] + y,
                    c[2] + cos(2 * pi * j / seg) * r * sz * (shape(360 * j / seg) if shape else 1))) for j in range(seg)] for r, y in prof]
        return sg_solid(sg_grid(nm, rows, mat, closed=True))

    def grip(T, mat, y0=-.050, h=.110):
        return sg_sweep(T + "grip", [V((0, y0, h)), V((0, .000, h * .7)), V((0, .000, 0)), V((0, .000, -h * .7)), V((0, y0, -h))], .0155, mat, 7, up=V((1, 0, 0)))

    def stones(nm, surf, courses, n, mats, lift=.018, closed=True, stagger=.5, gap=.045):
        """A dry-stone wall laid on a surface: rounded stones in courses over a dark bed. surf(s, u) -> (point, outward normal)."""
        nc = n * 2
        bed = [[surf(s, c / nc)[0] for c in range(nc if closed else nc + 1)] for s in [i / (courses * 2) for i in range(courses * 2 + 1)]]
        o = [sg_grid(nm + "bed", bed, "shadow", closed=closed, hint=lambda p: p - V((bed[0][0].x * 0 + sum(q.x for q in bed[0]) / len(bed[0]), sum(q.y for q in bed[0]) / len(bed[0]), p.z)) if closed else surf(.5, .5)[1])]
        v, f, m, hh = [], [], [], []
        g = (gap, .24, .76, 1 - gap)
        for k in range(courses):
            for q in range(n):
                rnd = (sin(12.9898 * k + 78.233 * q) * 43758.5453) % 1
                b = len(v)
                for i, s in enumerate(g):
                    for j, u in enumerate(g):
                        ei, ej = i in (0, 3), j in (0, 3)
                        ss, uu = (.5 + (s - .5) * (.72 if ei and ej else 1)), (.5 + (u - .5) * (.80 if ei and ej else 1))
                        uk = (q + uu + (stagger if closed and k % 2 else 0)) / n
                        p, d = surf((k + ss) / courses, uk % 1 if closed else uk)
                        v.append(p + d * (-.002 if ei or ej else lift * (.8 + .5 * rnd)))
                for i in range(3):
                    for j in range(3):
                        f.append((b + i * 4 + j, b + i * 4 + j + 1, b + i * 4 + j + 5, b + i * 4 + j + 4))
                        m.append(mats[int(rnd * 7.99) % len(mats)])
                        hh.append(surf((k + .5) / courses, ((q + .5 + (stagger if closed and k % 2 else 0)) / n) % 1 if closed else (q + .5) / n)[1])
        o.append(sg_mesh(nm + "wall", v, f, m, hh))
        return o

    def rings(nm, at, up, sd, c, radii, t, mat, gap=26, turn=0, flat=.5, tail=0):
        """Cup and ring: a cup, open rings round it and a groove out through the gap. at(x, z) -> point on the stone."""
        o = [sg_ball(nm + "cup", at(*c), t * 1.7, mat, 8, 4, (1, .45, 1))]
        for k, r in enumerate(radii):
            o.append(sg_sweep(f"{nm}r{k}", [at(c[0] + sin(R(turn + 180 + gap + (360 - 2 * gap) * i / 14)) * r, c[1] + cos(R(turn + 180 + gap + (360 - 2 * gap) * i / 14)) * r) for i in range(15)],
                              [t * .5] + [t] * 13 + [t * .5], mat, 4, up=up, flat=flat))
        if tail:
            e = [at(c[0] + sin(R(turn + 180)) * q, c[1] + cos(R(turn + 180)) * q) for q in (t, tail * .5, tail)]
            o.append(sg_sweep(nm + "tail", e, [t * .8, t, t * .5], mat, 4, up=up, flat=flat))
        return o

    # strokes in a unit square, invented: none of these is a real character
    GLYPH = ([((.1, .85), (.9, .9)), ((.5, 1), (.48, .1)), ((.15, .45), (.5, .5), (.9, .38))], [((.2, .95), (.15, .3), (.45, .05)), ((.45, .8), (.95, .75)), ((.75, .75), (.7, .1))],
             [((.1, .7), (.9, .78)), ((.35, 1), (.3, .5), (.05, .05)), ((.55, .55), (.9, .05))], [((.15, .9), (.85, .95), (.8, .5)), ((.1, .5), (.8, .5)), ((.45, .5), (.4, .0))],
             [((.5, 1), (.5, .65)), ((.05, .62), (.95, .66)), ((.3, .4), (.2, .05)), ((.7, .42), (.85, .05))])

    def writing(nm, at, up, rows, w, h, t, mat):
        """A column of brushed marks: at(u, v) -> point, u across in metres, v down in metres."""
        o = []
        for k, g in enumerate(rows):
            for q, st in enumerate(GLYPH[g % 5]):
                o.append(sg_sweep(f"{nm}{k}{q}", [at((x - .5) * w, (k + 1 - z * .78) * h) for x, z in st], [t, t * 1.15, t * .45][:len(st)] if len(st) == 3 else [t * 1.15, t * .7], mat, 4, up=up, flat=.4))
        return o

    def chin(h, mat, x=.128, z=1.735):
        for sg in (1, -1):
            h.add(sg_sweep, sg_curve([H(sg * x, -.040, z), H(sg * .114, -.066, 1.640), H(sg * .070, -.094, 1.548), H(0, -.110, 1.518)], 7), .0095, mat, 6)
        h.add(sg_ball, H(0, -.114, 1.514), .017, mat, 8, 5)

    # ================================================================ Still Water: the heron, a wide reed hat with his crest on it
    if "heron" in want:
        C = {"bone_ivory": "CDBB8C", "leather": "8A7650", "cloth_slate": "7F93AC", "cloth_bone": "EFE7D2", "cloth_navy": "2C3557", "blood_dark": "D23A2A", "iron_grey": "D9A441"}
        h = SgHead("hsh", C)
        h.scalp("cloth_navy", .114, 1.560, 1.852, 1.762)
        n = 16
        angs = [q * 360 / n + d for q in range(n) for d in (-2.4, 2.4, 180 / n)]
        prof = ((1.944, .020, 0), (1.918, .085, .004), (1.868, .190, .008), (1.822, .290, .010), (1.806, .322, .008), (1.794, .314, 0), (1.812, .200, 0), (1.822, .112, 0))
        rows = [[h.p(a, r + (o if i % 3 == 2 else 0), z + (o if i % 3 == 2 else 0), 1.02) for i, a in enumerate(angs)] for z, r, o in prof]
        h.add(sg_grid, rows, lambda r, c: "leather" if r >= 4 or c % 3 == 0 else "bone_ivory", closed=True, hint=lambda p: V((p.x, p.y - hy, 0)) * (.5 if p.z > 1.80 else -.5) + V((0, 0, 1 if (V((p.x, p.y - hy, 0)).length < .30 and p.z > 1.945 - V((p.x, p.y - hy, 0)).length * .42) else -1)))
        for r, z, t in ((.105, 1.913, .010), (.318, 1.805, .013)):
            h.add(sg_sweep, [h.p(a, r, z, 1.02) for a in range(0, 361, 15)], t, "cloth_navy", 5, up=out, cap=False)
        h.add(sg_ball, H(0, 0, 1.946), .034, "cloth_navy", 10, 5, (1, 1, .8))
        # the crest: two long ink plumes and a pale one, swept back off the left of the crown
        b = H(.075, -.045, 1.925)
        for (dx, dy, dz), w, m, tp in (((.40, .25, .02), .030, "cloth_navy", "cloth_navy"), ((.34, .36, -.10), .027, "cloth_navy", "cloth_navy"), ((.24, .20, .10), .026, "cloth_bone", "cloth_navy")):
            h.add(sg_sweep, sg_curve([b, b + V((dx * .26, dy * .22, .115 + dz * .3)), b + V((dx * .64, dy * .60, .150 + dz * .7)), b + V((dx, dy, dz + .030))], 7), [w * .4, w * .8, w * 1.05, w * 1.1, w, w * .7, w * .06],
                  lambda i, j, m=m, tp=tp: tp if i >= 5 else m, 6, up=V((-.4, -.3, 1)), flat=.40)
        h.add(sg_ball, b + V((.002, -.006, .008)), .026, "iron_grey", 9, 6)
        chin(h, "blood_dark")
        h.done("head_hs_heron")

        T = "dhsh_"
        o = sg_kimono(T, "cloth_slate", "cloth_bone", "cloth_navy", .024) + sg_sash(T, "cloth_navy", 1.035, .056, .034, "blood_dark")
        # his ruff, and the long plumes that hang from it down the breast
        ring_ = [V((sin(a) * .128, hy + .012 - cos(a) * .124 - .020 * max(cos(a), 0), 1.512 - .042 * max(cos(a), 0) ** 1.5)) for a in [2 * pi * i / 20 for i in range(21)]]
        o.append(sg_sweep(T + "ruff", ring_, [.034, .038] * 10 + [.034], "cloth_bone", 7, up=V((0, 0, 1)), cap=False))
        for k, (a, z, L, w) in enumerate(((-38, 1.425, .200, .030), (38, 1.425, .200, .030), (-24, 1.425, .275, .032), (24, 1.425, .275, .032), (-11, 1.420, .335, .032), (11, 1.420, .335, .032), (0, 1.425, .250, .034))):
            pts = [sg_trunk(R(a * (1 - .25 * t)), z - L * t, .058 + .012 * sin(pi * t) + (.012 if k == 6 else 0))[0] for t in (0, .35, .75, 1)]
            o.append(sg_sweep(f"{T}plume{k}", pts, [w * .8, w, w * .82, w * .14], lambda i, j, k=k: "cloth_navy" if i == 2 and k in (2, 3, 6) else "cloth_bone", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.36))
        sg_plain("torso_hs_heron", o)
        for sg, sd in ((1, "l"), (-1, "r")):  # his folded wing: three rows of feathers over the joint
            o = [sg_ball(f"shsh_pad{sd}", V((sg * .195, .064, 1.452)), .092, "cloth_navy", 10, 6, (1.25, 1, .92))]
            for k, (x, m, L) in enumerate(((.270, 7, .165), (.222, 6, .125), (.165, 5, .115))):
                for q in range(m):
                    an = R(-98 + 196 * (q + .5) / m)
                    n_ = V((.18 * sg, sin(an), cos(an))).normalized()
                    rr = .092 + .012 * k
                    p = V((sg * x, .064 + sin(an) * rr * 1.08, 1.445 + cos(an) * rr))
                    o.append(feather(f"shsh_f{sd}{k}{q}", p, (V((sg, 0, 0)) + n_ * (-.02 + .08 * k)).normalized(), n_, L, .044, ("cloth_slate", "cloth_bone", "cloth_slate")[k], ("cloth_navy", None, None)[k]))
            sg_plain(f"shoulder_{sd}_hs_heron", o)

        # a lily pad as broad as his back, and the lily
        sg_paint({"verdigris": "4F7F58", "iron_dark": "2F4F3C", "iron_grey": "86AE7E", "cloth_bone": "EFE7D2", "cloth_slate": "F0C9BE", "ember": "FFC95A", "leather": "2F4F3C"})
        T, o, nt = "hhsh_", [], 148
        lob = lambda a: 1 - .10 * sg_bump(a, 0, 20) - .10 * sg_bump(a, 344, 20)
        rows = []
        for r, y in ((.004, -.078), (.120, -.076), (.240, -.066), (.330, -.054), (.366, -.070), (.380, -.092), (.386, -.070), (.366, -.036), (.300, -.036), (.004, -.054)):
            rows.append([V((sin(R(nt + 8 + a)) * r * lob(a), y, cos(R(nt + 8 + a)) * r * lob(a))) for a in [344 * c / 30 for c in range(31)]])
        o.append(sg_solid(sg_grid(T + "pad", rows, lambda r, c: "iron_grey" if r in (4, 5) else "iron_dark" if r > 5 else "verdigris")))
        for k in range(9):
            a = nt + 8 + 344 * (k + .5) / 9
            o.append(sg_sweep(f"{T}vein{k}", [V((sin(R(a)) * r, y, cos(R(a)) * r)) for r, y in ((.03, -.080), (.18, -.074), (.325, -.057))], [.010, .009, .003], "iron_grey", 4, up=F_, flat=.6))
        c0 = V((-.030, -.082, .030))
        for ring, (m, L, w, lean, mt) in enumerate(((8, .150, .050, .42, "cloth_bone"), (6, .112, .042, .95, "cloth_slate"))):
            for q in range(m):
                a = 2 * pi * (q + .5 * ring) / m
                d = V((sin(a), -lean, cos(a))).normalized()
                up = V((sin(a) * lean, 1, cos(a) * lean)).normalized() * -1
                o.append(sg_sweep(f"{T}petal{ring}{q}", [c0, c0 + d * L * .45 - F_ * .004, c0 + d * L + F_ * .020], [w * .5, w, w * .16], mt, 6, up=up, flat=.34))
        o.append(sg_ball(T + "heart", c0 + F_ * .040, .036, "ember", 10, 6, (1, .9, 1)))
        o.append(grip(T, "leather"))
        sg_plain("shield_hs_heron", o)

    # ================================================================ Lantern Vault: the wickkeeper, his lamp before his brow and his stock on his back
    if "wick" in want:
        C = {"robe_charcoal": "33242B", "cloth_slate": "A3442B", "cloth_soot": "241C24", "cloth_bone": "EFDDB4", "ember": "FFB347", "iron_grey": "D9A441", "iron_dark": "4A3A3C", "leather": "6B4430", "blood_dark": "D23A2A"}

        def candle(nm, p, d, r, L, drip=0, flame=1.0):
            d = d.normalized()
            o = [sg_sweep(nm, [p, p + d * L * .5, p + d * (L - r * .3), p + d * L], [r * 1.04, r, r, r * .78], "cloth_bone", 8, up=F_)]
            o.append(sg_sweep(nm + "f", [p + d * (L - .002), p + d * (L + r * .9 * flame), p + d * (L + r * 1.7 * flame), p + d * (L + r * 3.0 * flame)], [r * .25, r * .62 * flame, r * .52 * flame, 0], "ember", 6, cap=False))
            for q in range(drip):  # wax run down its side
                a = 2 * pi * (q * .38 + .06)
                s = V((sin(a), -cos(a), 0))
                o.append(sg_sweep(f"{nm}d{q}", [p + d * L * .98 + s * r * .75, p + d * L * .86 + s * r * 1.05, p + d * L * (.52 + .14 * (q % 2)) + s * r * 1.06], [r * .30, r * .36, r * .42], "cloth_bone", 5))
            return o
        h = SgHead("hsw", C)
        h.scalp("cloth_soot", .112, 1.560, 1.850, 1.768)
        h.hood("robe_charcoal", "cloth_slate", (.050, 1.930), .150, 62, 1.500, .004)
        h.add(sg_sweep, sg_curve([H(0, .030, 1.915), H(0, -.040, 1.985), H(0, -.150, 2.020), H(0, -.232, 1.990), H(0, -.245, 1.945)], 9), [.017, .016, .014, .013, .010], "iron_grey", 7)
        c = H(0, -.245, 1.882)
        h.add(sg_ball, c, .050, "ember", 12, 7, (1, 1, 1.12))
        for s in (1, -1):
            h.add(sg_sweep, [c + V((0, 0, s * .040)), c + V((0, 0, s * .050)), c + V((0, 0, s * .066))], [.036, .036, .016], "iron_grey", 10)
        for a in range(0, 360, 90):
            h.add(sg_sweep, [c + V((sin(R(a + 45)) * r, -cos(R(a + 45)) * r, z)) for r, z in ((.032, .046), (.054, .012), (.054, -.012), (.032, -.046))], .0055, "leather", 4)
        h.add(sg_ball, c + V((0, 0, -.076)), .013, "blood_dark", 7, 5, (1, 1, 1.5))
        h.done("head_hs_wick")

        T = "dhsw_"
        o = sg_kimono(T, "robe_charcoal", "cloth_slate", "cloth_soot", .026) + sg_sash(T, "cloth_slate", 1.035, .046, .034, "iron_grey")
        belt = sg_over(sg_curve([sg_trunk(R(a), z, .040)[0] for a, z in ((62, 1.085), (34, 1.150), (4, 1.250), (-24, 1.350), (-38, 1.420))], 14), o[0], .014)
        o.append(sg_sweep(T + "belt", belt, .034, "leather", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.36))
        for k in range(6):
            p = belt[2 + 2 * k - (k > 3)]
            n_ = (p - V((0, SG_YC, p.z))).normalized()
            o += candle(f"{T}c{k}", p + n_ * .026 + V((-.006, 0, -.050)), V((.16, 0, 1)), .0185, .094, flame=.8)
        band = [p + (p - V((0, SG_YC, p.z))).normalized() * .040 for p in belt[1:13]]
        o.append(sg_sweep(T + "strap", band, .010, "iron_grey", 5, up=lambda p: p - V((0, SG_YC, p.z)), flat=.5))
        sg_plain("torso_hs_wick", o)

        # the stock: a yoke across the shoulders, and at each end a brass dish of candles burning down
        T, o = "bhsw_", []
        o.append(sg_sweep(T + "yoke", sg_curve([V((-.250, .245, 1.500)), V((-.120, .262, 1.462)), V((0, .268, 1.450)), V((.120, .262, 1.462)), V((.250, .245, 1.500))], 8), .021, "leather", 7))
        o.append(sg_sweep(T + "pack", [V((0, .225, z)) for z in (1.440, 1.420, 1.300, 1.190, 1.165)], [.060, .100, .108, .096, .060], "leather", 12, up=V((1, 0, 0)), flat=1.0))
        for z in (1.385, 1.225):
            o.append(sg_sweep(f"{T}tie{z}", [V((sin(2 * pi * i / 14) * .110, .225 - cos(2 * pi * i / 14) * .110, z)) for i in range(15)], .011, "iron_grey", 5, cap=False))
        for sg, spec in ((1, ((0, 0, .036, .300, 2), (.052, -.020, .026, .165, 1), (-.044, .036, .026, .205, 1))), (-1, ((0, 0, .036, .215, 2), (-.050, .006, .028, .300, 2)))):
            c = V((sg * .250, .240, 1.500))
            o.append(sg_sweep(f"{T}dish{sg}", [c + V((0, 0, z)) for z in (-.022, -.012, .012, .026, .018)], [.030, .062, .088, .094, .080], "iron_grey", 12, up=F_))
            for k, (x, y, r, L, dr) in enumerate(spec):
                o += candle(f"{T}k{sg}{k}", c + V((x, y, .010)), V((0, 0, 1)), r, L, dr)
        sg_plain("back_hs_wick", o)
        for sg, sd in ((1, "l"), (-1, "r")):  # wax that has run down both shoulders and set
            o = [sg_ball(f"shsw_pad{sd}", V((sg * .195, .064, 1.448)), .098, "cloth_bone", 12, 6, (1.15, 1.05, .98))]
            for q, (a, L) in enumerate(((-86, .10), (-58, .17), (-30, .12), (-4, .20), (24, .13), (50, .18), (80, .11))):
                n_ = V((0, sin(R(a)), cos(R(a))))
                p = V((sg * .205, .064, 1.446)) + n_ * .080
                o.append(sg_sweep(f"shsw_d{sd}{q}", [p, p + V((sg * L * .45, 0, 0)) + n_ * .018, p + V((sg * L * .82, 0, 0)) + n_ * .014, p + V((sg * L, 0, 0)) + n_ * .010], [.034, .028, .025, .012], "cloth_bone", 6, up=n_, flat=.7))
            sg_plain(f"shoulder_{sd}_hs_wick", o)

        T, o = "hhsw_", []  # the brazier's lid, pierced, and the coals behind it
        dome = lambda r: -.120 + .62 * r * r
        o.append(disc(T + "lid", [(.003, dome(0))] + [(r, dome(r)) for r in (.10, .19, .27, .320)] + [(.330, -.075), (.362, -.072), (.372, -.050), (.358, -.030), (.320, -.030), (.003, -.060)],
                      lambda r, c: "iron_grey" if r in (4, 5, 6, 7) else "iron_dark", 28))
        for k in range(8):
            pts = [(r, a + 45 * k) for r, a in ((.135, 0), (.185, 5), (.235, 14), (.285, 28))]
            for m, off, w in (("shadow", .001, (.018, .036, .033, .006)), ("ember", .009, (.007, .024, .021, .002))):
                o.append(sg_sweep(f"{T}{m}{k}", [V((sin(R(a)) * r, dome(r) - off, cos(R(a)) * r)) for r, a in pts], list(w), m, 6, up=F_, flat=.26))
        o.append(disc(T + "boss", [(.003, -.176), (.030, -.170), (.046, -.150), (.040, -.132), (.075, -.124), (.088, -.112), (.080, -.090)], lambda r, c: "iron_grey", 14))
        o.append(sg_studs(T + "rivet", [(V((sin(R(45 * k + 22)) * .346, -.074, cos(R(45 * k + 22)) * .346)), F_) for k in range(8)], .013, .012, "iron_dark"))
        o.append(grip(T, "leather"))
        sg_plain("shield_hs_wick", o)

    # ================================================================ Paper Keep: a page, folded into a helmet
    if "paper" in want:
        C = {"cloth_bone": "EFE7D2", "cloth_ash": "C6BA9C", "iron_dark": "20222E", "blood_dark": "B3342A", "iron_grey": "3A3D4A"}

        def pleats(nm, a0, a1, n, tiers, at, closed_back=True):
            """Sheets in sharp even folds: at(tier, s, angle, fold) -> point; light and dark sides, an ink hem."""
            o = []
            for t in range(tiers):
                m = n * 2
                fr = [[at(t, s, a0 + (a1 - a0) * c / m, (c % 2) * 2 - 1, 0) for c in range(m + 1)] for s in (0, .55, .90, 1)]
                bk = [[at(t, s, a0 + (a1 - a0) * c / m, (c % 2) * 2 - 1, -.010) for c in range(m + 1)] for s in (1, .5, 0)]
                o.append(sg_solid(sg_grid(f"{nm}{t}", fr + bk, lambda r, c: "iron_dark" if r >= 2 else "cloth_bone" if c % 2 else "cloth_ash")))
            return o
        h = SgHead("hsp", C)
        h.scalp("iron_dark", .113, 1.600, 1.850, 1.766)
        # the crown: eight folds to a point, rounded off
        rows = [[h.p(45 * c + 22.5, r, z + dz, 1.12) for c in range(8)] for z, r, dz in ((1.768, .134, 0), (1.768, .150, 0), (1.830, .142, 0), (1.900, .096, 0), (1.945, .040, 0), (1.955, .004, 0))]
        h.add(sg_grid, rows, lambda r, c: "cloth_bone" if c % 2 else "cloth_ash", closed=True, hint=lambda p: p - H(0, 0, 1.78))
        # the turned-up peak: one sheet, highest in the middle, its edge inked
        pk = lambda a: 1.860 + .060 * cos(R(a * .95)) ** 2
        for lo, hi, off, m in ((lambda a: 1.756, pk, 0, "cloth_bone"),):
            rows = [[h.p(a, r + .016 * t, lo(a) + (hi(a) - lo(a)) * t, 1.16) for a in range(-98, 99, 14)] for r, t in ((.142, 0), (.154, 0), (.160, .5), (.160, .90), (.160, 1), (.148, 1), (.146, .5))]
            h.add(sg_grid, rows, lambda r, c: "iron_dark" if r >= 3 or r == 0 else m, hint=lambda p: (p - H(0, 0, p.z)))
        for sg in (1, -1):  # the two horns, folded out of the peak
            rows = []
            P = sg_curve([H(sg * .016, -.198, 1.800), H(sg * .110, -.200, 1.868), H(sg * .205, -.170, 1.968), H(sg * .262, -.130, 2.110)], 6)
            for i, p in enumerate(P):
                t = i / 6
                d = (P[min(i + 1, 6)] - P[max(i - 1, 0)]).normalized()
                n_ = V((0, -1, 0)); s_ = d.cross(n_).normalized() * sg
                w = .056 * (1 - t) ** .75 + .007
                rows.append([p + s_ * w, p + n_ * (.020 * (1 - t) + .008), p - s_ * w, p - n_ * .006])
            h.add(lambda nm, *a, **k: sg_solid(sg_grid(nm, *a, **k)), rows, lambda r, c: ("cloth_bone", "cloth_ash", "iron_dark", "iron_dark")[c], closed=True)
        c = H(0, -.212, 1.826)
        h.add(lambda nm: disc(nm, [(.002, -.012), (.026, -.011), (.033, -.004), (.033, .010)], "blood_dark", 14, c))
        # the neck guard, pleated
        for o_ in pleats("hsp_nape", 74, 286, 11, 1, lambda t, s, a, f, k: h.p(a, .146 + .078 * s + k + f * .012 * (.3 + s), 1.775 - .175 * s, 1.08)):
            h.o.append(_civ_rigid(o_, "head"))
        # the page itself over the lower face, creased down the middle, a red margin and three lines of a hand nobody can read
        F = SgFace(.120, .150, hy, [(0, 1.650, 9, .040, .030), (0, 1.560, 22, .040, .012)])
        top = lambda a: 1.652 + .020 * (abs(a) / 84) + .020 * sg_bump(a, 0, 14)
        for sg in (1, -1):
            h.add(lambda nm: F.sheet(nm, 0, sg * 84, lambda a: 1.500 + .060 * (abs(a) / 84) ** 1.5, top, "cloth_bone" if sg > 0 else "cloth_ash", 8, 7))
        for a, m, zz in ((13, "blood_dark", ((1.640, 1.520),)), (25, "iron_dark", ((1.640, 1.600), (1.585, 1.535))), (37, "iron_dark", ((1.638, 1.580), (1.565, 1.545))), (49, "iron_dark", ((1.638, 1.610), (1.595, 1.555)))):
            for z0, z1 in zz:
                h.add(lambda nm: F.brush(nm, [(a, z0), (a, z1)], [.0045, .0060, .0035], m, .003, 2, 4))
        h.done("head_hs_paper")

        T = "dhsp_"
        o = sg_kimono(T, "cloth_bone", "iron_dark", "iron_dark", .024) + sg_sash(T, "iron_dark", 1.035, .058, .036, "blood_dark")
        # a long page down the front from the collar to below the sash, written on
        def page(u, v, off=0):
            z = 1.375 - v
            p, d = sg_trunk(u / .150, max(z, .93), .066 + off + .010 * sg_ss(.27, .36, v))
            p.z = z
            return p
        vs = (0, .10, .20, .30, .40, .455)
        fr = [[page(u, v) for u in (-.066, -.058, 0, .058, .066)] for v in vs]
        bk = [[page(u, v, -.012) for u in (-.066, -.058, 0, .058, .066)] for v in vs[::-1]]
        o.append(sg_solid(sg_grid(T + "page", fr + bk, lambda r, c: "iron_dark" if r > 4 or c in (0, 3) else "cloth_bone")))
        o += writing(T + "w", lambda u, v: page(u, v + .020, .004), F_, (0, 1, 2, 3), .076, .096, .0085, "iron_dark")
        o.append(disc(T + "seal", [(.002, -.010), (.022, -.009), (.028, -.002), (.028, .008)], "blood_dark", 12, page(0, .430, .004)))
        sg_plain("torso_hs_paper", o)
        for sg, sd in ((1, "l"), (-1, "r")):  # two pleated fans over the joint
            def at(t, s, a, f, k, sg=sg):
                r = (.108, .124)[t] + (.062, .046)[t] * s + k + f * .013 * (.25 + s)
                return V((sg * (.140 + (.255, .150)[t] * s), .064 + sin(R(a)) * r * 1.15, 1.440 + cos(R(a)) * r))
            o = pleats(f"shsp_{sd}", -102, 102, 8, 2, at)
            o.append(sg_ball(f"shsp_pad{sd}", V((sg * .170, .064, 1.446)), .102, "iron_dark", 10, 6, (.9, 1.1, 1.05)))
            o.append(sg_ball(f"shsp_knot{sd}", V((sg * .165, .064, 1.560)), .026, "blood_dark", 8, 5, (1.2, 1.2, .7)))
            sg_plain(f"shoulder_{sd}_hs_paper", o)

        # the referee's fan, writ all over: two broad lobes on a black staff
        T, o = "hhsp_", []
        lob = lambda a: 1 - .17 * sg_bump(a % 360, 0, 15) - .17 * sg_bump(a % 360, 360, 15) - .20 * sg_bump(a, 180, 17) + .05 * abs(sin(R(a))) ** 2
        fy = lambda x, z: -.062 + .30 * x * x + .06 * z * z
        prof = ((.004, 0), (.18, 0), (.335, 0), (.345, -.010), (.375, -.010), (.382, .010), (.350, .024), (.004, .024))
        rows = [[V((sin(R(a)) * r * lob(a) * .98, 0, .03 + cos(R(a)) * r * lob(a) * 1.14)) for a in [360 * c / 36 for c in range(36)]] for r, _ in prof]
        for row, (_, y) in zip(rows, prof):
            for p in row:
                p.y = fy(p.x, p.z) + y
        o.append(sg_solid(sg_grid(T + "leaf", rows, lambda r, c: "cloth_bone" if r < 2 else "iron_dark", closed=True)))
        o.append(sg_sweep(T + "staff", [V((0, y, z)) for y, z in ((-.082, .430), (-.090, .400), (-.092, .030), (-.088, -.360), (-.070, -.480), (-.066, -.640), (-.066, -.660))], [.012, .020, .024, .026, .024, .026, .016], "iron_dark", 8, up=F_, flat=.8))
        o.append(sg_sweep(T + "cord", [V((0, -.066, -.640)), V((.020, -.070, -.700)), V((.010, -.066, -.790))], [.010, .018, .020], "blood_dark", 6))
        for x, z0, rw in ((.105, .300, (0, 1, 2, 3)), (.225, .260, (4, 2, 0)), (-.105, .300, (2, 4, 0, 1)), (-.225, .260, (3, 1))):
            o += writing(f"{T}w{x}", lambda u, v, x=x, z0=z0: V((x + u, fy(x + u, z0 - v) - .004, z0 - v)), F_, rw, .078, .128, .0095, "iron_dark")
        c = V((-.215, fy(-.215, -.115), -.090))
        o.append(disc(T + "seal", [(.002, -.012), (.036, -.011), (.045, -.004), (.045, .010)], "blood_dark", 16, c))
        o.append(disc(T + "sealin", [(.002, -.016), (.012, -.015), (.016, -.008)], "cloth_bone", 10, c))
        o.append(grip(T, "iron_grey"))
        sg_plain("shield_hs_paper", o)

    # ================================================================ The Twelve: a dry-stone wall that got up, and the stag that stood on it
    if "cairn" in want:
        C = {"iron_black": "5A6268", "iron_grey": "8B928C", "iron_dark": "6E767E", "verdigris": "4F6B45", "bone_ivory": "CFC4A8", "robe_charcoal": "2A2F38", "cloth_slate": "3E4650", "leather": "3E4650"}
        GREYS = ["iron_dark", "iron_grey", "iron_black", "iron_dark", "iron_grey", "iron_dark", "iron_black"]

        def dome(s, u):
            t = 1 - s
            k = cos(t * pi / 2) ** .80
            a = 2 * pi * u
            return H(sin(a) * .138 * k, -cos(a) * .156 * k, 1.762 + .118 * sin(t * pi / 2)), V((sin(a) * k, -cos(a) * k, .2 + t)).normalized()
        h = SgHead("hsc", C)
        h.scalp("robe_charcoal", .112, 1.600, 1.840, 1.768)
        for o_ in stones("hsc_", lambda s, u: dome(.22 + .78 * s, u), 2, 9, GREYS, .020):
            h.o.append(_civ_rigid(o_, "head"))
        h.add(sg_ball, H(0, .004, 1.882), .088, "iron_grey", 12, 5, (1, 1.12, .46))  # the capstone
        h.add(sg_ball, H(.012, .020, 1.906), .066, "verdigris", 10, 5, (1.1, 1.2, .42))
        h.add(sg_sweep, [h.p(a, .146, 1.756 + .006 * cos(R(a))) for a in range(0, 361, 20)], .017, "cloth_slate", 6, up=out, cap=False)

        def nape(s, u):
            an = R(76 + 208 * u)
            fl = .012 + .080 * s ** .85
            return H(sin(an) * (.138 + fl), -cos(an) * (.154 + fl * .8), 1.758 - .165 * s + .03 * s * abs(2 * u - 1) ** 3), V((sin(an), -cos(an), .45)).normalized()
        h.add(sg_plates, nape, 3, 11, "iron_dark", "iron_black", lift=.012, edge=.24)
        for pts, r, m in ((((.070, -.030, 1.845), (.140, -.020, 1.935), (.235, .005, 2.030), (.285, .020, 2.160), (.245, .020, 2.300)), .034, 8),
                          (((.110, -.030, 1.905), (.135, -.130, 1.960), (.130, -.190, 2.060)), .023, 5), (((.205, .000, 2.000), (.315, -.030, 2.020), (.385, -.030, 2.110)), .025, 5),
                          (((.275, .015, 2.110), (.355, .010, 2.165), (.385, .010, 2.270)), .022, 5)):
            h.horn(pts, r, "bone_ivory", n=m, sides=7)
        for sg in (1, -1):
            h.add(sg_ball, H(sg * .072, -.030, 1.850), .044, "verdigris", 8, 5, (1, 1, .7))
        chin(h, "verdigris", .132)
        h.done("head_hs_cairn")

        T = "dhsc_"
        d_ = sg_do(T, "iron_dark", "iron_grey", "robe_charcoal", lames=2, top=1.262, swell=.030)
        o = [d_[0]] + d_[2:]
        o += stones(T, lambda s, u: sg_trunk(2 * pi * u, 1.268 - .262 * s, .036 + .012 * sin(pi * s)), 3, 10, GREYS, .020)
        at = lambda x, z: sg_over([sg_trunk(x / .165, z, .050)[0]], o[1], .004)[0]
        o += rings(T + "cr", at, F_, None, (0, 1.352), (.034, .062), .0085, "shadow", tail=.092)
        moss = [V((sin(a) * .136, hy + .012 - cos(a) * .130 - .016 * max(cos(a), 0), 1.502 - .040 * max(cos(a), 0) ** 1.5 + .006 * sin(5 * a))) for a in [2 * pi * i / 20 for i in range(21)]]
        o.append(sg_sweep(T + "moss", moss, [.036, .044, .033, .042] * 5 + [.036], "verdigris", 7, up=V((0, 0, 1)), cap=False))
        o.append(_civ_skinw(sg_sweep(T + "cord", [sg_trunk(2 * pi * i / 24, 1.004, .050)[0] for i in range(25)], .018, "cloth_slate", 6, up=lambda p: p - V((0, SG_YC, p.z)), cap=False)))
        sg_plain("torso_hs_cairn", o)
        for sg, sd in ((1, "l"), (-1, "r")):
            def sh(s, u, sg=sg):
                an = R(-98 + 196 * u)
                r = .118 + .040 * sin(pi * (.2 + .6 * s))
                return V((sg * (.165 + .205 * s), .064 + sin(an) * r * 1.12, 1.440 + cos(an) * r)), V((.15 * sg, sin(an), cos(an))).normalized()
            o = stones(f"shsc_{sd}", sh, 3, 4, GREYS[:3] + ["iron_dark"], .026, closed=False)
            o.append(sg_ball(f"shsc_cap{sd}", V((sg * .165, .064, 1.470)), .108, "iron_grey", 12, 6, (.72, 1.12, .98)))
            o.append(sg_ball(f"shsc_moss{sd}", V((sg * .150, .064, 1.530)), .076, "verdigris", 10, 5, (.80, 1.25, .75)))
            sg_plain(f"shoulder_{sd}_hs_cairn", o)

        # the kerbstone: a broad river-worn boulder with rings pecked into it
        T, o = "hhsc_", []
        egg = lambda a: 1 + .055 * sin(R(2 * a + 40)) + .035 * sin(R(3 * a - 20))
        by = lambda x, z: -.120 + .62 * x * x + .30 * z * z
        rows = []
        for r, y in ((.004, 0), (.45, 0), (.80, 0), (.95, .018), (1.0, .062), (.94, .100), (.60, .110), (.004, .110)):
            row = [V((sin(R(a)) * r * egg(a) * .325, 0, -.01 + cos(R(a)) * r * egg(a) * .425)) for a in [360 * c / 28 for c in range(28)]]
            for p in row:
                p.y = min(by(p.x, p.z) + y, -.012) if r > .9 else by(p.x, p.z) + y if y < .1 else -.030
            rows.append(row)
        o.append(sg_solid(sg_grid(T + "stone", rows, lambda r, c: "verdigris" if r in (3, 4) and (c <= 4 or c >= 23) else "iron_black" if r >= 3 else "iron_dark", closed=True)))
        at = lambda x, z: V((x, by(x, z) - .003, z))
        o += rings(T + "a", at, F_, None, (.030, .110), (.052, .096, .140), .0115, "shadow", gap=22, turn=12, tail=.330)
        o += rings(T + "b", at, F_, None, (-.140, -.200), (.040, .076), .0105, "shadow", gap=26, turn=-60)
        for k, (x, z) in enumerate(((.170, -.120), (.200, -.190), (.150, -.235), (-.175, .040), (-.200, -.030))):
            o.append(sg_ball(f"{T}cup{k}", at(x, z), .017, "shadow", 8, 4, (1, .4, 1)))
        o.append(grip(T, "leather", -.040))
        sg_plain("shield_hs_cairn", o)


_oni_hall_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
