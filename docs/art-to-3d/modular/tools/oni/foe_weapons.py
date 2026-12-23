"""Weapons for the common foes (batch 12). Grip at the origin, head along +Y in the file, edge toward +Z; shields face +Z."""


def _oni_foe_weapons():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    ax = lambda z: V((0, 0, z))
    UP = V((0, 1, 0))
    BASE = {"steel": "8E99AB", "cloth_bone": "D8DAD8", "iron_dark": "4A5163", "iron_grey": "93815C", "leather": "5A4636", "blood_dark": "A3342B", "robe_charcoal": "3B4052",
            "bone_ivory": "CDBD9C", "verdigris": "5E8C7A", "shadow": "121317", "ember": "3FE0B0"}

    def edged(nm, spine, widths, side=1, thick=.009, main="steel", edge="cloth_bone", back="steel"):
        """A thick blade along a curve in the y-z plane; the cutting side is to the left (side 1) or right (-1) of travel."""
        n = len(spine)
        rows = []
        for i, p in enumerate(spine):
            t = (spine[min(i + 1, n - 1)] - spine[max(i - 1, 0)]).normalized()
            d = V((0, -t.z, t.y)) * side
            w = widths[i]
            th = thick * min(1, .35 + w / max(widths))
            rows.append([p + V((x * th, 0, 0)) + d * w * q for x, q in ((.75, 0), (1, .30), (.62, .68), (0, 1), (-.62, .68), (-1, .30), (-.75, 0))])
        rows = [[sum(rows[0], V()) / 7] * 7] + rows + [[sum(rows[-1], V()) / 7] * 7]
        g = sg_grid(nm, rows, lambda r, c: back if c == 6 else edge if c in (2, 3) else main, closed=True, hint=None)
        b_ = _sbm.new(); b_.from_mesh(g.data); _sbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=1e-5); _sbm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        f = max(b_.faces, key=lambda f: f.calc_center_median().x)
        if f.normal.x < 0:
            _sbm.ops.reverse_faces(b_, faces=b_.faces[:])
        b_.to_mesh(g.data); b_.free()
        return g

    def shaft(T, za, zb, r, mat, wrap=None, oval=1.15):
        o = [sg_sweep(T + "shaft", [ax(za + (zb - za) * t) for t in (0, .33, .66, 1)], [r * .96, r, r, r * .96], mat, 8, up=UP, flat=oval)]
        if wrap:
            z0, z1, col = wrap
            o.append(sg_sweep(T + "wrap", [V((sin(2 * pi * 5 * i / 40) * (r + .002), cos(2 * pi * 5 * i / 40) * (r * oval + .002), z0 + (z1 - z0) * i / 40)) for i in range(41)], .0068, col, 4, up=lambda p: V((p.x, p.y, 0)), cap=False))
        return o
    arc = lambda c, r, a0, a1, n: [V((0, c[0] + r * sin(R(a)), c[1] + r * cos(R(a)))) for a in np.linspace(a0, a1, n)]
    sg_paint(BASE)

    # brute: a heavy sickle with a chain and a stone weight
    T = "wkg_"
    sp = arc((-.035, .270), .230, 20, -118, 9)
    o = shaft(T, -.17, .455, .021, "leather", (-.11, .07, "blood_dark")) + [edged(T + "b", [p + V((0, -.02, -.02)) for p in sp], [.050, .070, .080, .082, .078, .068, .052, .032, .008], 1, .011),
         sg_band(T + "b1", .440, .036, .042, "iron_grey"), sg_band(T + "b2", -.170, .032, .020, "iron_grey")]
    p = V((0, 0, -.200))
    for k in range(7):
        c = p + V((0, .006 * k * k * .35, -.050 * k))
        a_ = V((1, 0, 0)) if k % 2 else UP
        o.append(sg_sweep(T + f"l{k}", [c + a_ * .020 * sin(q) + V((0, 0, .034 * cos(q))) for q in np.linspace(0, 2 * pi, 9)], .0085, "iron_dark", 5, up=V((1, 1, 0)), cap=False))
    o.append(sg_ball(T + "w", c + V((0, .004, -.086)), .062, lambda t, a: "iron_grey" if .42 < t < .60 else "iron_dark", 10, 7, (1, 1, 1.1)))
    sg_plain("wpn_kusarigama", o)

    # seer: a tall crook with a paper lantern hung in its curl
    T = "wlc_"
    path = [ax(-.86), ax(-.2), ax(.45), ax(.92), V((0, .010, 1.12)), V((0, -.030, 1.27)), V((0, -.140, 1.330)), V((0, -.235, 1.260)), V((0, -.240, 1.190))]
    c = V((0, -.240, 1.010))
    o = [sg_sweep(T + "staff", sg_curve(path, 20), [.020, .021, .021, .021, .020, .019, .017, .013], "robe_charcoal", 8, up=V((1, 0, 0))), sg_band(T + "b1", .80, .030, .030, "iron_grey"), sg_band(T + "b3", -.86, .030, .022, "iron_grey"),
         sg_sweep(T + "hook", [V((0, -.240, 1.195)), V((0, -.240, 1.105))], .009, "iron_grey", 6)]
    prof = [(.108, .004), (.108, .046), (.092, .050), (.090, .058), (.060, .084), (.030, .076), (.004, .094), (-.026, .080), (-.056, .084), (-.088, .056), (-.092, .050), (-.108, .046), (-.108, .004)]
    o.append(sg_grid(T + "lamp", [[c + V((sin(2 * pi * j / 14) * r, cos(2 * pi * j / 14) * r, z)) for j in range(14)] for z, r in prof], lambda r, _: "iron_grey" if r < 3 or r > 8 else "ember" if r in (4, 5, 6, 7) else "bone_ivory", closed=True, hint=lambda p: p - c))
    o.append(sg_sweep(T + "tassel", [c + V((0, 0, z)) for z in (-.100, -.130, -.150, -.215)], [.007, .016, .012, .020], "blood_dark", 6))
    sg_plain("wpn_lantern_crook", o)

    # keeper: a pole axe, and a tall lacquered shield
    T = "wpa_"
    o = shaft(T, -.90, 1.28, .0205, "robe_charcoal", (.62, .80, "blood_dark"))
    o.append(edged(T + "axe", sg_curve([V((0, -.012, .880)), V((0, -.040, .960)), V((0, -.048, 1.060)), V((0, -.040, 1.160)), V((0, -.012, 1.240))], 8), [.060, .128, .160, .170, .172, .170, .160, .128, .060], 1, .013))
    o.append(edged(T + "beak", sg_curve([V((0, .010, 1.105)), V((0, .080, 1.110)), V((0, .165, 1.050))], 5), [.075, .066, .054, .040, .024, .006], -1, .011))
    o += [sg_sweep(T + "point", [ax(1.27), ax(1.33), ax(1.40), ax(1.50)], [.024, .031, .024, 0], "steel", 6, up=UP, flat=.7, cap=False), sg_band(T + "b1", .880, .032, .030, "iron_grey"), sg_band(T + "b2", 1.235, .034, .030, "iron_grey"), sg_band(T + "b3", -.90, .031, .022, "iron_grey")]
    sg_plain("wpn_pole_axe", o)
    T = "htk_"
    W_ = lambda x: -.050 - .055 * (1 - (x / .27) ** 2)
    rows = []
    xs = np.linspace(-1, 1, 11)
    zs = (-.56, -.52, -.30, .0, .30, .46, .555)
    hw = (.150, .195, .250, .265, .258, .225, .120)
    F_ = lambda x, z, o: V((x, W_(x) - o, z + (.060 * (1 - abs(x) / .27) if z > .5 else 0)))
    f_ = [[F_(x * w, z, .009) for x in xs] for z, w in zip(zs, hw)]
    b_ = [[F_(x * w, z, -.009) for x in xs] for z, w in zip(zs, hw)]
    o = [sg_grid(T + "face", f_ + b_[::-1] + [f_[0]], lambda r, c: "robe_charcoal" if r in (0, 1, 2, 3, 4, 5) else "leather", hint=lambda p: V((0, -1, 0)) if p.y < W_(p.x) else V((0, 1, 0)))]
    rim = [r[0] for r in f_] + f_[-1][1:-1] + [r[-1] for r in f_[::-1]] + f_[0][::-1][1:-1]
    rim = [p + V((0, .009, 0)) for p in rim]
    o.append(sg_sweep(T + "rim", rim + [rim[0]], .020, "iron_grey", 6, up=V((0, -1, 0)), cap=False))
    o.append(sg_sweep(T + "mark", [F_(sin(R(a)) * .115, .060 - cos(R(a)) * .125, .014) for a in range(28, 333, 20)], [.008] + [.019] * 13 + [.008], "iron_grey", 6, up=V((0, -1, 0)), flat=.45))
    o.append(sg_studs(T + "nails", [(F_(x, z, .010), V((0, -1, 0))) for x, z in ((-.17, .36), (.17, .36), (-.19, -.24), (.19, -.24), (0, -.44))], .020, .016, "iron_grey"))
    o.append(sg_sweep(T + "grip", [V((0, -.085, .11)), V((0, 0, .08)), ax(0), V((0, 0, -.08)), V((0, -.085, -.11))], .0155, "leather", 7, up=V((1, 0, 0))))
    sg_plain("shield_keeper_tall", o)

    # raider: a broad cleaver and a short dagger
    T = "wcl_"
    sg_plain("wpn_cleaver", [edged(T + "b", sg_curve([V((0, .026, .140)), V((0, .030, .300)), V((0, .044, .480)), V((0, .074, .640)), V((0, .050, .745))], 9), [.056, .070, .088, .106, .124, .140, .150, .148, .110, .030], 1, .010)]
             + sg_grip(T, -.125, .125, .0175, "leather", "blood_dark", "iron_grey", 6, .036) + [sg_sweep(T + "ring", [V((0, .030 * sin(q), -.176 + .030 * cos(q))) for q in np.linspace(0, 2 * pi, 11)], .0085, "iron_grey", 6, up=V((1, 0, 0)), cap=False)])
    T = "wta_"
    sg_plain("wpn_tanto", [sg_blade(T + "b", .085, .290, .036, .012, tip=.09, n=6)] + sg_grip(T, -.070, .062, .0150, "leather", "blood_dark", "iron_grey", 4, .028))

    # wight: a drowned miner's pickaxe
    T = "wpk_"
    o = shaft(T, -.30, .76, .022, "leather")
    head = sg_curve([V((0, -.330, .640)), V((0, -.200, .725)), V((0, 0, .752)), V((0, .170, .725)), V((0, .270, .655))], 10)
    o.append(sg_sweep(T + "head", head, [0, .018, .028, .035, .042, .046, .042, .036, .032, .034, .030], "iron_dark", 7, up=V((1, 0, 0)), flat=.8))
    o += [sg_band(T + "b1", .745, .046, .046, "iron_grey"), sg_band(T + "b2", -.30, .032, .020, "iron_grey")]
    o.append(sg_rope(T + "weed", [V((sin(2 * pi * 2.4 * i / 20) * .034, cos(2 * pi * 2.4 * i / 20) * .036, .56 + .13 * i / 20)) for i in range(21)], .013, "verdigris", "robe_charcoal", 4, strands=2))
    sg_plain("wpn_pickaxe", o)

    # poacher: a long bow, longer above the hand than below; the string is on the archer's side (-Z in the file)
    T = "wyu_"
    limb = sg_curve([V((0, .185, 1.080)), V((0, .115, .960)), V((0, -.030, .620)), V((0, -.035, .280)), V((0, 0, 0)), V((0, -.020, -.230)), V((0, .020, -.480)), V((0, .130, -.650)), V((0, .185, -.720))], 20)
    o = [sg_sweep(T + "bow", limb, [.008, .012, .016, .018, .020, .021, .021, .020, .018, .015, .011, .008], "blood_dark", 7, up=V((1, 0, 0)), flat=.85)]
    for i in (3, 6, 9, 14, 17):
        d = (limb[i + 1] - limb[i]).normalized()
        o.append(sg_sweep(T + f"bind{i}", [limb[i] - d * .020, limb[i] - d * .015, limb[i] + d * .015, limb[i] + d * .020], [.016, .024, .024, .016], "robe_charcoal", 7, up=V((1, 0, 0))))
    o.append(sg_sweep(T + "grip", [ax(-.080), V((0, .002, 0)), ax(.080)], [.025, .027, .025], "leather", 8, up=V((1, 0, 0))))
    o.append(sg_sweep(T + "string", [limb[0] + V((0, .004, -.010)), V((0, .186, .2)), limb[-1] + V((0, .004, .010))], .0045, "bone_ivory", 4))
    sg_plain("wpn_yumi", o)

    # hexer: a charm staff, folded paper either side of a split top
    T = "wch_"
    o = shaft(T, -.80, 1.05, .0185, "robe_charcoal", (.55, .70, "blood_dark"))
    o += [sg_band(T + "b1", .800, .028, .020, "iron_grey"), sg_band(T + "b2", -.80, .028, .020, "iron_grey"), sg_ball(T + "gem", ax(1.085), .040, "ember", 10, 6, (1, 1, 1.25)), sg_band(T + "b3", 1.040, .032, .018, "iron_grey")]
    for sg in (1, -1):
        p = V((0, sg * .012, 1.010))
        z_ = [p, p + V((0, sg * .085, .010)), p + V((.012, sg * .150, -.080)), p + V((-.012, sg * .085, -.150)), p + V((.012, sg * .165, -.245)), p + V((-.010, sg * .105, -.330)), p + V((0, sg * .170, -.420))]
        o.append(sg_sweep(T + f"paper{sg}", z_, [.016, .034, .044, .046, .046, .044, .026], "bone_ivory", 6, up=V((1, 0, 0)), flat=.26))
        o.append(sg_sweep(T + f"cord{sg}", [p + V((0, sg * .010, -.150)), p + V((0, sg * .035, -.200)), p + V((0, sg * .040, -.310))], [.009, .013, .016], "blood_dark", 6))
    sg_plain("wpn_charm_staff", o)

    # thrall: a farm sickle, plain wood and a thin old crescent
    T = "wfk_"
    sg_paint({**BASE, "steel": "7E7F80", "cloth_bone": "B5B2A8", "leather": "7A6040"})
    sp = arc((-.150, .235), .150, 102, -150, 11)
    o = shaft(T, -.13, .235, .0185, "leather") + [edged(T + "b", sp, [.022, .036, .046, .052, .056, .056, .052, .046, .036, .024, .006], 1, .009), sg_band(T + "b1", .215, .030, .030, "iron_dark"), sg_band(T + "b2", -.128, .025, .014, "leather")]
    sg_plain("wpn_farm_sickle", o)

    # bandit: a short sword and a small round shield
    sg_paint(BASE)
    T = "wwa_"
    sg_plain("wpn_wakizashi", [sg_blade(T + "b", .115, .500, .040, .034, tip=.085, n=7)] + sg_grip(T, -.095, .092, .0160, "robe_charcoal", "blood_dark", "iron_grey", 5, .038))
    T = "hbr_"
    c = ax(0)
    prof = [(-.030, .002, 0), (-.034, .185, 0), (-.046, .200, 1), (-.066, .200, 1), (-.074, .184, 0), (-.090, .110, 0), (-.096, .072, 1), (-.112, .066, 1), (-.128, .042, 1), (-.134, .002, 1)]
    g = sg_grid(T + "disc", [[V((sin(2 * pi * j / 20) * r, y, cos(2 * pi * j / 20) * r)) for j in range(20)] for y, r, _ in prof], lambda r, _: "leather" if r == 0 else "iron_grey" if r in (1, 2, 3, 6, 7, 8) else "robe_charcoal", closed=True, hint=lambda p: p - V((p.x * .7, -.062, p.z * .7)))
    o = [g, sg_studs(T + "nails", [(V((sin(a) * .148, -.083, cos(a) * .148)), V((0, -1, 0))) for a in [2 * pi * k / 8 for k in range(8)]], .014, .012, "blood_dark"),
         sg_sweep(T + "grip", [V((0, -.036, .095)), V((0, 0, .070)), ax(0), V((0, 0, -.070)), V((0, -.036, -.095))], .0145, "leather", 7, up=V((1, 0, 0)))]
    sg_plain("shield_bandit_round", o)


_oni_foe_weapons()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
