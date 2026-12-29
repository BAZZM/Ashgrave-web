"""Weapons (batch 12): katana, nodachi, kama, naginata, kanabo, bell staff. Grip at the origin, head along +Y in the file,
edge toward +Z. Every one keeps to ink lacquer, steel and old brass, with a small vermilion cord as the accent."""


def _oni_weapons():
    sg_paint({"steel": "8E99AB", "cloth_bone": "D8DAD8", "iron_dark": "4A5163", "iron_grey": "93815C", "leather": "3E3440", "blood_dark": "A3342B",
              "robe_charcoal": "3B4052", "verdigris": "5E8C7A", "shadow": "121317", "ember": "3FE0B0"})
    V, sin, cos, pi = _sV, _sm.sin, _sm.cos, _sm.pi
    ax = lambda z: V((0, 0, z))
    UP = V((0, 1, 0))
    T = "wk_"
    sg_plain("wpn_katana", [sg_blade(T + "b", .150, .76, .036, .070)] + sg_grip(T, -.125, .125, .0165, "leather", "blood_dark", "iron_grey", 6, .044))
    T = "wn_"
    sg_plain("wpn_nodachi", [sg_blade(T + "b", .210, 1.18, .050, .130, thick=.008, tip=.15, n=11)] + sg_grip(T, -.300, .185, .0190, "leather", "blood_dark", "iron_grey", 10, .056)
             + [sg_sweep(T + "ricasso", [ax(.200), V((0, .002, .300)), V((0, .006, .420))], [.027, .026, .024], "leather", 8, up=UP, flat=1.35)])

    # kama: a hooked blade across the top of a short handle, one for each hand
    T = "wm_"
    rows = []
    for i in range(9):
        t = i / 8
        a = t * 1.25
        c = V((0, -.020 - .300 * sin(a) / sin(1.25), .335 + .045 * sin(pi * t * .8) - .085 * t ** 2.0))
        w = .066 * (1 - t ** 2.6) + .004
        th = .008 * (1 - .5 * t)
        d = V((0, -sin(.35 + a * .4), -cos(.35 + a * .4))).normalized()
        rows.append([c + V((x * th, 0, 0)) + d * w * q for x, q in ((.8, 0), (1, .35), (.6, .7), (0, 1), (-.6, .7), (-1, .35), (-.8, 0))])
    rows.append([sum(rows[-1], V()) / 7 + V((0, -.004, -.004))] * 7)
    rows.insert(0, [sum(rows[0], V()) / 7] * 7)
    cen = [sum(r_, V()) / 7 for r_ in rows]
    bl = sg_grid(T + "b", rows, lambda r, c: "cloth_bone" if c in (2, 3) else "steel", closed=True,
                 hint=lambda p: (p - min(cen, key=lambda q: (q - p).length)) + V((p.x * 20, 0, 0)))
    o = [bl, sg_sweep(T + "shaft", [ax(-.16), ax(.10), ax(.372)], [.018, .016, .019], "robe_charcoal", 8, up=UP, flat=1.2),
         sg_band(T + "b1", .318, .030, .034, "iron_grey"), sg_band(T + "b2", .372, .024, .014, "iron_grey"), sg_band(T + "b3", -.160, .026, .016, "iron_grey")]
    o.append(sg_sweep(T + "tie", [V((sin(2 * pi * 5 * i / 40) * .0195, cos(2 * pi * 5 * i / 40) * .0225, -.10 + .17 * i / 40)) for i in range(41)], .0065, "blood_dark", 4,
                      up=lambda p: V((p.x, p.y, 0)), cap=False))
    sg_plain("wpn_twin_kama", o)

    T = "wg_"
    o = [sg_blade(T + "b", .860, .54, .058, .135, thick=.009, tip=.16, n=9, widen=.30),
         sg_sweep(T + "shaft", [ax(z) for z in (-.95, -.4, .2, .86)], [.019, .0205, .0205, .020], "robe_charcoal", 8, up=UP, flat=1.15),
         sg_sweep(T + "guard", [ax(.846), ax(.850), ax(.862), ax(.866)], [.034, .042, .042, .034], "iron_grey", 12, up=UP), sg_band(T + "b1", .800, .030, .030, "iron_grey"),
         sg_band(T + "b2", .52, .027, .014, "iron_grey"), sg_band(T + "b3", -.95, .030, .022, "iron_grey")]
    o.append(sg_sweep(T + "tie", [V((sin(2 * pi * 5 * i / 40) * .0235, cos(2 * pi * 5 * i / 40) * .0255, .60 + .15 * i / 40)) for i in range(41)], .0075, "blood_dark", 4, up=lambda p: V((p.x, p.y, 0)), cap=False))
    sg_plain("wpn_naginata", o)

    # kanabo: a swelling iron club with round studs
    T = "wo_"
    prof = lambda z: float(np.interp(z, [.16, .24, .95, 1.06], [.026, .036, .066, .058]))
    zs = [.15, .24, .50, .75, .95, 1.04, 1.075]
    o = [sg_sweep(T + "club", [ax(z) for z in zs], [.024, .036, .049, .060, .067, .060, .036], "iron_dark", 10, up=UP),
         sg_studs(T + "studs", [(V((sin(a) * prof(z), cos(a) * prof(z), z)) * 1, V((sin(a), cos(a), 0))) for k, z in enumerate((.36, .49, .62, .75, .88)) for a in
                                [2 * pi * (j + .5 * (k % 2)) / 5 for j in range(5)]], .021, .022, "iron_grey", 6),
         sg_band(T + "b1", .185, .040, .018, "iron_grey"), sg_band(T + "b2", .985, .076, .018, "iron_grey", 12)]
    o += sg_grip(T, -.190, .165, .0205, "leather", "blood_dark", "iron_grey", 7)
    sg_plain("wpn_kanabo", o)

    # bell staff: an open brass ring with loose-looking (but joined) rings and one round bell in the middle
    T = "ws_"
    zc = 1.075
    R_ = [V((0, .105 * sin(_sR(a)) * (1 + .10 * (a % 360 > 180) * 0), zc - .115 * cos(_sR(a)))) for a in range(0, 361, 24)]
    o = [sg_sweep(T + "shaft", [ax(z) for z in (-.86, -.3, .3, .965)], [.0195, .0205, .0205, .0195], "robe_charcoal", 8, up=UP),
         sg_sweep(T + "ring", R_, .0135, "iron_grey", 7, up=V((1, 0, 0))), sg_ball(T + "finial", V((0, 0, zc + .150)), .026, "iron_grey", 10, 6, (1, 1, 1.5)),
         sg_ball(T + "bell", V((0, 0, zc + .012)), .044, lambda t, a: "ember" if .52 < t < .68 else "iron_grey", 12, 9),
         sg_sweep(T + "stem", [ax(.940), ax(zc - .02)], [.024, .012], "iron_grey", 8, up=UP), sg_sweep(T + "stem2", [ax(zc + .045), ax(zc + .116)], [.010, .012], "iron_grey", 7, up=UP),
         sg_band(T + "b1", .930, .032, .026, "iron_grey"), sg_band(T + "b2", .60, .027, .013, "iron_grey"), sg_band(T + "b3", -.86, .030, .022, "iron_grey")]
    for sg in (1, -1):
        for k, a in enumerate((62, 96)):
            c = V((0, sg * .105 * sin(_sR(a)), zc - .115 * cos(_sR(a)) - .028))
            o.append(sg_sweep(T + f"r{sg}{k}", [c + V((.034 * sin(q), 0, .034 * cos(q))) for q in np.linspace(0, 2 * pi, 11)], .0070, "verdigris", 5, up=UP, cap=False))
    sg_plain("wpn_bell_staff", o)


_oni_weapons()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
