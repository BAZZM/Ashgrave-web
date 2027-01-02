"""Shapes that tell places and common foes apart from far off (phase 4, F2.4b). One strong shape each:
foes: gytrash mane, kappa dome (wight), antlers (poacher), muffler (Baht'at Ronin), creel and sling (Moor Slinger), crow's head (Crow Lad);
places: mist cape and lantern (Howarth), dyer's yoke and hank (Saltcote), towel (Toffley), sedge hat and fleece (Hawton).
SG_SETS=mane,... builds only some. What wears them: tools/tailor_import.py WEAR and tools/tailor_places.py."""


def _region_pieces():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy, yc = SG_HC.y, SG_YC
    CIV_HEX.update({"fur": "#2B2C38", "fur_light": "#4A4C5C"})
    want = os.environ.get("SG_SETS", "mane,dome,antlers,muffler,creel,sling,crow,mist,lantern,yoke,hank,towel,sedge,fleece").split(",")

    def oval(a, rx, ry, z, dy=0.0):
        """A point of a level ring round the spine, `a` degrees from the front."""
        return V((sin(R(a)) * rx, yc + dy - cos(R(a)) * ry, z))

    def shroud(name, prof, mat, hem, inner="shadow", seg=32, n=0, wave=0.0, drop=0.0, a0=0, thick=.016):
        """Cloth or fur laid over both shoulders, closed all round and turned in at its edge. prof: [(z, rx, ry, dy)] from the neck down.
        n round tongues (or folds) at the hem, `drop` deep and `wave` out."""
        rows, last = [], len(prof) - 1
        for i, (z, rx, ry, dy) in enumerate(prof):
            t, row = i / last, []
            for j in range(seg):
                b = .5 + .5 * cos(2 * pi * n * j / seg) if n else 0
                row.append(oval(360 * j / seg + a0, rx + wave * t * (b - .5), ry + wave * t * (b - .5), z - drop * b * t ** 2, dy))
            rows.append(row)
        out = len(rows)
        cen = lambda p: V((0, yc, p.z - .05))
        rows.append([p + (cen(p) - p).normalized() * thick + V((0, 0, -.004)) for p in rows[-1]])
        for i in range(last - 1, 0, -1):
            rows.append([p + (cen(p) - p).normalized() * thick * 1.6 for p in rows[i]])
        k = len(rows)
        return sg_grid(name, rows, lambda r, c: hem if r in (out - 2, out - 1) else mat if r < out else inner, closed=True,
                       hint=lambda p: p - V((0, yc, p.z - .06)))

    def flat(name, pts, rad, mat, up, n=10, sides=8, f=.22):
        return sg_sweep(name, sg_curve([V(p) for p in pts], n), rad, mat, sides, flat=f, up=V(up))

    # ================================================================ gytrash: hackles as wide as the lane
    if "mane" in want:
        sg_paint({"shadow": "121317", "fur": "2B2C38", "fur_light": "4A4C5C"})
        o = [shroud("gma_low", [(1.450, .190, .140, .03), (1.400, .330, .225, .035), (1.290, .405, .275, .05), (1.130, .400, .290, .07)], "fur", "fur_light", n=7, seg=42, wave=.060, drop=.120),
             shroud("gma_top", [(1.610, .110, .105, .03), (1.560, .240, .180, .04), (1.470, .355, .250, .055), (1.345, .395, .285, .075)], "fur", "fur_light", n=7, seg=42, wave=.060, drop=.110, a0=25.7)]
        for k, (z, y, x, a) in enumerate(((1.62, .14, 0, 0), (1.60, .15, .13, 24), (1.60, .15, -.13, -24), (1.55, .16, .25, 46), (1.55, .16, -.25, -46), (1.44, .26, 0, 0), (1.27, .31, 0, 0))):
            b = V((x, yc + y - .03, z - .04))  # the hackles: a fan of them stands up behind his head, and two more go down the back
            d = V((sin(R(a)), .62 if k < 5 else 1.1, cos(R(a)) * (1.0 if k < 5 else .55)))
            L = .26 if k < 3 else .215
            o.append(sg_sweep(f"gma_h{k}", sg_curve([b, b + d * L * .45 + V((0, -.02, .03)), b + d * L], 5), [.056, .072, .062, .040, .018, 0], "fur_light" if k in (0, 3, 4, 6) else "fur", 7, flat=.62, up=V((cos(R(a)), 0, -sin(R(a)))), cap=False))
        sg_plain("back_gytrash_mane", o)

    # ================================================================ wight: a turtle's whole house on his back, to be seen past both shoulders
    if "dome" in want:
        sg_paint({"verdigris": "5C7F74", "bone_ivory": "C4B07C", "iron_dark": "3E5350", "leather": "7A7448", "shadow": "121317"})
        zc, yb, RX, RZ = 1.225, yc + .085, .375, .430
        S = lambda x, z, e=0: V((x, yb + .030 + (.215 + e) * max(0, 1 - (x / RX) ** 2 - ((z - zc) / RZ) ** 2) ** .55, z))
        rows = []
        for q, dy in ((.60, -.012), (.97, -.020), (1.05, -.004), (1.05, .022), (.97, .036), (.90, None), (.70, None), (.40, None), (.02, None)):
            row = []
            for j in range(22):
                a = 2 * pi * j / 22
                x, z = sin(a) * RX * q, zc + cos(a) * RZ * q
                row.append(S(x, z) if dy is None else V((x, yb + dy, z)))
            rows.append(row)
        o = [sg_grid("kdo_shell", rows, lambda r, c: "leather" if r == 0 else "bone_ivory" if r < 5 else "iron_dark", closed=True, hint=lambda p: p - V((p.x * .6, yb - .02, zc + (p.z - zc) * .6)))]
        for k, (x, z, w, h_) in enumerate([(0, zc, .105, .100), (0, zc + .225, .088, .080), (0, zc - .225, .088, .080)] + [(s * .185, zc + d, .072, .088) for s in (1, -1) for d in (.115, -.115)]):
            p = S(x, z)
            d = V((x * 2.2, .22, (z - zc) * 1.5)).normalized()
            up = (V((0, 0, 1)) - d * d.z).normalized()
            sd = d.cross(up)
            rr = [[p + (sd * sin(2 * pi * j / 10) * w + up * cos(2 * pi * j / 10) * h_) * q + d * e for j in range(10)] for q, e in ((1.0, -.040), (.96, .010), (.70, .026), (.02, .032))]
            o.append(sg_grid(f"kdo_p{k}", rr, "verdigris", closed=True, hint=lambda v, p=p, d=d: v - (p - d * .08)))
        sg_plain("back_kappa_dome", o)

    # ================================================================ poacher: he goes as the deer
    if "antlers" in want:
        C = {"leather": "A98F55", "iron_grey": "7F6A42", "bone_ivory": "E2D6B8", "blood_dark": "A3342B", "shadow": "121317"}
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "oni", "head_poacher_kasa.glb"))
        hat = [q for q in bpy.data.objects if q not in before and q.type == "MESH"]
        for q in hat:  # the hat's own colours by their own names again, which a hall's dyes go by
            for sl in q.material_slots:
                n_ = sl.material.name.split(".")[0]
                C.setdefault(n_, "%02X%02X%02X" % tuple(round(255 * (v * 12.92 if v <= .0031308 else 1.055 * v ** (1 / 2.4) - .055)) for v in sl.material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value[:3]))
        sg_paint(C)
        for q in hat:
            for sl in q.material_slots:
                sl.material = bpy.data.materials[civ_mat(sl.material.name.split(".")[0])]
        o = []
        for s in (1, -1):
            P = lambda x, y, z: V((s * x, hy + y, z))
            beam = sg_curve([P(.075, .000, 1.800), P(.140, .020, 1.905), P(.235, .060, 1.990), P(.290, .045, 2.110), P(.265, -.005, 2.225)], 9)
            o.append(sg_sweep(f"pan_b{s}", beam, [.026, .025, .023, .021, .018, .013, .005], "bone_ivory", 7))
            for k, (i, d, L) in enumerate(((1, (.05, -1, .55), .130), (4, (-.10, -.55, 1), .130), (6, (.95, .10, .75), .120))):
                d = V((s * d[0], d[1], d[2])).normalized()
                b = beam[i]
                o.append(sg_sweep(f"pan_t{s}{k}", sg_curve([b, b + d * L * .55, b + d * L + V((0, 0, .025))], 4), [.018, .017, .013, .004], "bone_ivory", 6))
            o.append(sg_sweep(f"pan_l{s}", [P(.082, .003, 1.812), P(.100, .008, 1.846)], .036, "blood_dark", 8))  # lashed on through the straw
        sg_plain("head_poacher_antlers", hat + o)

    # ================================================================ Baht'at Ronin: no hat, but his mother knitted him a muffler. It froze in the wind.
    if "muffler" in want:
        sg_paint({"blood_dark": "A3342B", "cloth_bone": "E2D9C4", "shadow": "121317"})
        ring = [oval(a, .128, .118, 1.500 + .018 * cos(R(a * 1)) * -1, .010) for a in range(0, 360, 20)]
        o = [sg_sweep("muf_ring", ring + [ring[0], ring[1]], .050, "blood_dark", 8, up=V((0, 0, 1)), cap=False, flat=.95)]
        for k, (p, n_) in enumerate(((((.085, .085, 1.515), (.190, .215, 1.545), (.330, .300, 1.500), (.480, .350, 1.560), (.640, .410, 1.535)), 11),
                                     (((.070, .100, 1.485), (.160, .225, 1.440), (.270, .320, 1.370), (.390, .370, 1.400), (.500, .440, 1.340)), 9))):
            path = sg_curve([V((x, yc + y, z)) for x, y, z in p], n_)
            o.append(sg_sweep(f"muf_t{k}", path, [.040, .058, .066, .070, .074, .078, .078], lambda i, j, n_=n_: "cloth_bone" if i in (n_ - 2, n_ - 4) else "blood_dark", 8, flat=.26, up=V((.45, -.9, 0))))
        sg_plain("back_bahtat_muffler", o)

    # ================================================================ Moor Slinger: a creel of the moor's own stones, and a sling that is plainly a sling
    if "creel" in want:
        sg_paint({"leather": "6B5442", "cloth_linen": "B79A62", "cloth_ash": "8A7044", "iron_dark": "8E8C86", "shadow": "121317"})
        c = V((0, yc + .325, 0))
        pr = [(1.040, .06), (1.036, .135), (1.060, .165), (1.160, .190), (1.260, .208), (1.360, .222), (1.460, .234), (1.472, .252), (1.504, .254), (1.510, .232), (1.470, .216), (1.465, .02)]
        o = [sg_grid("cre_b", [[c + V((sin(2 * pi * j / 16) * r, -cos(2 * pi * j / 16) * r * .84, z)) for j in range(16)] for z, r in pr],
                     lambda r, k: "shadow" if r > 8 else "leather" if r in (6, 7, 8) else "cloth_linen" if (r + k) % 2 else "cloth_ash", closed=True,
                     hint=lambda p: (p - V((c.x, c.y, p.z + .01))) if p.z < 1.511 and (p - V((0, c.y, p.z))).length > .19 or p.z < 1.45 else V((0, 0, 1)))]
        for k, (x, y, z, r) in enumerate(((-.130, -.010, 1.545, .118), (.130, .000, 1.540, .112), (.000, .080, 1.550, .115), (.010, -.040, 1.665, .112))):
            o.append(sg_ball(f"cre_s{k}", c + V((x, y, z)), r, "iron_dark", 8, 6, (1.08, 1, .88)))
        for s in (1, -1):
            o.append(sg_sweep(f"cre_t{s}", sg_curve([V((s * .115, c.y - .15, 1.440)), V((s * .120, yc + .060, 1.540)), sg_trunk(R(s * 42), 1.440, .066)[0], sg_trunk(R(s * 48), 1.280, .056)[0], sg_trunk(R(s * 82), 1.130, .060)[0], V((s * .110, c.y - .13, 1.090))], 12),
                              .020, "leather", 6, up=lambda p: p - V((0, yc, p.z)), flat=.5))
        sg_plain("back_stone_creel", o)
    if "sling" in want:
        sg_paint({"leather": "6B5442", "cloth_linen": "D8C08A", "iron_dark": "8E8C86", "blood_dark": "A3342B", "shadow": "121317"})
        top = V((0, 0, .640))
        o = [sg_sweep("wsl_grip", [V((0, 0, z)) for z in (-.085, -.070, 0, .075, .095)], [.014, .021, .022, .021, .014], "leather", 8),
             sg_sweep("wsl_tie", [V((0, 0, .088)), V((0, 0, .120))], .026, "blood_dark", 8)]
        for s in (1, -1):  # two fat cords, bowed well apart, so that there is daylight between them
            o.append(sg_sweep(f"wsl_c{s}", sg_curve([V((0, 0, .100)), V((s * .070, 0, .230)), V((s * .112, 0, .400)), V((s * .098, 0, .560)), V((s * .060, 0, .655))], 9), .0155, "cloth_linen", 6))
        o.append(sg_ball("wsl_cradle", top + V((0, 0, .020)), .100, lambda t, a: "leather", 10, 6, (1.0, .78, .62)))
        o.append(sg_ball("wsl_stone", top + V((0, 0, .050)), .098, "iron_dark", 10, 7, (.90, .92, .98)))
        sg_plain("wpn_sling", o)

    # ================================================================ Crow Lad: the crow
    if "crow" in want:
        C = {"iron_black": "2C2E3A", "cloth_slate": "3A3D4A", "bone_ivory": "D9CDAE", "cloth_bone": "CFC4A8", "ember": "FFB347", "blood_dark": "B3342A", "shadow": "121317"}
        h = SgHead("cro", C)
        h.lathe([(1.500, .070), (1.515, .100), (1.580, .112), (1.660, .124), (1.740, .128), (1.810, .104), (1.850, .060), (1.860, .004)], "iron_black", 16, 1.14)
        up = V((1, 0, 0))
        beak = [V((0, hy - .085, 1.725)), V((0, hy - .170, 1.722)), V((0, hy - .260, 1.700)), V((0, hy - .345, 1.650)), V((0, hy - .385, 1.590))]  # a beak to open tins with
        h.add(sg_sweep, sg_curve(beak, 9), [.074, .066, .056, .042, .024, .004], "bone_ivory", 10, flat=.72, up=up, cap=False)
        h.add(sg_sweep, sg_curve([V((0, hy - .085, 1.672)), V((0, hy - .180, 1.652)), V((0, hy - .270, 1.622))], 5), [.050, .040, .028, .008], "cloth_bone", 8, flat=.85, up=up, cap=False)
        for s in (1, -1):
            e = V((s * .094, hy - .082, 1.752))
            d = V((s * .8, -.6, .05)).normalized()
            h.add(sg_ball, e, .036, "shadow", 10, 6)
            h.add(sg_ball, e + d * .012, .028, "ember", 10, 6)
            h.add(sg_ball, e + d * .034, .010, "shadow", 6, 4)
            h.add(sg_sweep, sg_curve([V((s * .050, hy - .150, 1.772)), V((s * .104, hy - .098, 1.794)), V((s * .134, hy - .020, 1.800))], 5), [.010, .020, .018, .004], "cloth_slate", 6, flat=.7, up=V((0, 0, 1)), cap=False)
        for k, (a, L, z) in enumerate(((0, .255, 1.835), (-24, .215, 1.805), (24, .215, 1.805))):  # a crest thrown back like a cockerel's in a gale
            b = V((sin(R(a)) * .05, hy + .010, z))
            q = V((sin(R(a)), .86, .0))
            h.add(sg_sweep, sg_curve([b, b + q * L * .42 + V((0, 0, .075)), b + q * L + V((0, 0, .105))], 6), [.034, .046, .046, .036, .022, .004], "iron_black" if k else "cloth_slate", 7, flat=.5, up=V((0, 0, 1)), cap=False)
        h.ruff_ = None
        h.add(sg_sweep, [h.p(a, .131, 1.800 - .006 * cos(R(a)), 1.12) for a in range(0, 361, 24)], .017, "blood_dark", 6, up=lambda p: p - V((0, hy, p.z)), flat=.6, cap=False)
        k = h.p(180, .138, 1.800, 1.12)
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([k, k + V((s * .035, .060, -.060)), k + V((s * .055, .085, -.190))], 5), [.016, .030, .034, .030], "blood_dark", 6, flat=.34, up=V((0, 1, 0)))
        h.done("head_crowlad")

    # ================================================================ Howarth: a cape against the mist, and a lamp to be found by
    if "mist" in want:
        sg_paint({"cloak_slate": "8E93A6", "cloth_ash": "D8DCE4", "shadow": "20222E", "blood_dark": "7A3038"})
        o = [shroud("mis_c", [(1.600, .100, .104, .008), (1.592, .175, .172, .016), (1.545, .292, .250, .024), (1.400, .400, .315, .034), (1.190, .452, .345, .042), (1.010, .470, .355, .046)], "cloak_slate", "cloth_ash", n=7, seg=28, wave=.030, drop=0, a0=0),
             sg_sweep("mis_roll", [oval(a, .106, .110, 1.594, .008) for a in range(0, 361, 24)], .026, "cloth_ash", 7, up=V((0, 0, 1)), cap=False),
             sg_ball("mis_pin", oval(0, .1, .222, 1.555, .008), .026, "blood_dark", 9, 6)]
        sg_plain("back_mist_cape", o)
    if "lantern" in want:
        sg_paint({"ember": "FFB347", "iron_black": "20222E", "leather": "5A4636", "shadow": "121317"})
        c = V((.165, yc - .235, .800))
        pr = [(-.100, .030), (-.098, .050), (-.080, .052), (-.078, .066), (-.040, .084), (.000, .088), (.040, .084), (.078, .066), (.080, .052), (.098, .050), (.100, .030)]
        o = [sg_grid("mln", [[c] * 12] + [[c + V((sin(2 * pi * j / 12) * r, -cos(2 * pi * j / 12) * r, z)) for j in range(12)] for z, r in pr] + [[c] * 12],
                     lambda r, k: "iron_black" if r < 4 or r > 8 else "ember", closed=True, hint=lambda p: p - c)]
        for p in o[0].data.vertices:
            if (p.co - c).length < 1e-5:
                p.co = c + V((0, 0, .1 if p.index > 100 else -.1))
        o.append(sg_sweep("mln_h", sg_curve([c + V((0, 0, .095)), c + V((.0, .030, .140)), c + V((-.01, .075, .190))], 4), .011, "leather", 6))
        sg_plain("belt_mist_lantern", o)

    # ================================================================ Saltcote: the day's dyeing, carried home
    if "yoke" in want:
        sg_paint({"leather_brown": "7A5A3C", "cloth_indigo": "2E3B6E", "blood_dark": "A3342B", "cloth_linen": "8FA3C8", "shadow": "121317"})
        z, y = 1.545, yc + .135
        o = [sg_sweep("yok_p", sg_curve([V((-.60, y, z - .035)), V((-.3, y, z + .010)), V((0, y, z + .020)), V((.3, y, z + .010)), V((.60, y, z - .035))], 8), .021, "leather_brown", 7)]
        for s in (1, -1):
            for k, (x, L, m) in enumerate(((.43, .46, "cloth_indigo"), (.535, .38, "blood_dark" if s > 0 else "cloth_indigo"))):
                zt = z - .018
                o.append(sg_sweep(f"yok_h{s}{k}", sg_curve([V((s * x, y - .045, zt - L)), V((s * x, y - .048, zt - L * .4)), V((s * x, y - .030, zt + .020)), V((s * x, y, zt + .045)), V((s * x, y + .030, zt + .020)), V((s * x, y + .048, zt - L * .4)), V((s * x, y + .045, zt - L))], 12),
                                  [.050, .052, .046, .040, .046, .052, .050], lambda i, j, m=m: "cloth_linen" if i in (0, 11) else m, 8, flat=.34, up=V((0, 1, 0))))
        sg_plain("back_dye_yoke", o)
    if "hank" in want:
        sg_paint({"cloth_indigo": "2E3B6E", "cloth_linen": "8FA3C8", "blood_dark": "A3342B", "shadow": "121317"})
        o = []
        for k, (x, m, zf, zb) in enumerate(((.105, "cloth_indigo", .99, .96), (.185, "blood_dark", 1.09, 1.05))):
            f0, b0 = sg_trunk(R(34 if k else 20), 1.18, .065)[0], sg_trunk(R(146 if k else 160), 1.18, .065)[0]
            o.append(sg_sweep(f"han{k}", sg_curve([V((x, f0.y - .015, zf)), V((x, f0.y - .010, 1.25)), V((x, yc - .095, 1.440)), V((x * 1.02, yc + .010, 1.528 - .10 * k * .5)), V((x, yc + .120, 1.440)), V((x, b0.y + .015, 1.25)), V((x, b0.y + .020, zb))], 14),
                              .052, lambda i, j, m=m: "cloth_linen" if i in (0, 13) else m, 8, flat=.36, up=lambda p: V((0, p.y - yc, (p.z - 1.38) * 1.2 if p.z > 1.38 else 0)) + V((0, 1e-4, 1e-4))))
        sg_plain("back_dye_hank", o)

    # ================================================================ Toffley: straight from the baths
    if "towel" in want:
        C = {"cloth_linen": "EFE7D2", "blood_dark": "C23A2C", "shadow": "121317", "cloth_bone": "EFE7D2"}
        h = SgHead("tow", C)
        for k, (z, w, d) in enumerate(((1.884, .092, .066),)):  # folded, and set on top of the hair, as is proper
            pr = [(-.024, .80), (-.021, .97), (0, 1.03), (.021, .97), (.024, .80), (.024, .02)]
            pr = [(-.024, .02)] + pr
            sq = lambda a: (abs(cos(a)) ** 5 + abs(sin(a)) ** 5) ** -.2
            h.add(sg_grid, [[V((sin(2 * pi * j / 20) * w * q * sq(2 * pi * j / 20), hy - .005 - cos(2 * pi * j / 20) * d * q * sq(2 * pi * j / 20), z + e)) for j in range(20)] for e, q in pr],
                  lambda r, c, k=k: "blood_dark" if c in (3, 4, 5, 6) else "cloth_linen", closed=True, hint=lambda p, z=z: p - V((0, hy, z)))
        h.done("head_town_towel")

    # ================================================================ Hawton: a hat as flat as the fell is not, and the fleece
    if "sedge" in want:
        C = {"cloth_linen": "B9A067", "leather_brown": "6E5A3A", "blood_dark": "A3342B", "shadow": "1A1A1E", "cloth_bone": "CFC4A8"}
        h = SgHead("sed", C)
        h.scalp("cloth_bone", .112, 1.650, 1.840, 1.775)
        h.lathe([(1.818, .100), (1.772, .325), (1.780, .340), (1.794, .332), (1.840, .200), (1.866, .110), (1.888, .086), (1.894, .004)],
                lambda r, c: "leather_brown" if r < 3 else "blood_dark" if r == 5 else "cloth_linen", 24, 1.0)
        for s in (1, -1):
            h.add(sg_sweep, sg_curve([V((s * .108, hy - .010, 1.790)), V((s * .104, hy - .050, 1.650)), V((s * .056, hy - .104, 1.545)), V((0, hy - .124, 1.520))], 6), .010, "blood_dark", 6)
        h.done("head_town_sedge")
    if "fleece" in want:
        sg_paint({"cloth_white": "E8DFC8", "fur_light": "BFB397", "shadow": "20222E"})
        rr = __import__("random").Random(7)
        o = [shroud("fle_b", [(1.530, .110, .105, .012), (1.480, .200, .150, .016), (1.380, .262, .185, .02), (1.300, .255, .185, .02)], "fur_light", "fur_light", seg=20)]
        for z, rx, ry, n, r, a0 in ((1.515, .150, .130, 8, .066, 0), (1.440, .235, .170, 11, .074, 14), (1.335, .262, .195, 12, .076, 0)):
            for k in range(n):
                q = r * rr.uniform(.92, 1.08)
                o.append(sg_ball(f"fle{z}{k}", oval(a0 + 360 * k / n, rx, ry, z + rr.uniform(-.008, .008), .016), q, lambda t, a: "fur_light" if t > .78 else "cloth_white", 8, 5))
        sg_plain("back_fell_fleece", o)


_region_pieces()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
