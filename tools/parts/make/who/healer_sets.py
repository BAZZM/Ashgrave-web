"""What the six healers of the group fights carry (tools/tailor_import.py HEALERS), so that each says healer from across a field:
a medicine chest, drying herbs, a censer on its arm, splints and a bone saw, a rack of sutra scrolls, a little shrine with its
flame. All six share one sign, a jade cord with a round knot on the breast."""


def _healer_sets():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    want = os.environ.get("SG_SETS", "cord,chest,herbs,censer,splints,scrolls,shrine").split(",")
    hy = SG_HC.y
    UY = V((0, 1, 0))
    PAL = {"leather": "6B4A30", "iron_dark": "4A3426", "steel": "D9A441", "cloth_bone": "EFE7D2", "blood_dark": "9A3A30", "verdigris": "5E7F52", "cloth_ash": "A99A58",
           "cloth_navy": "2C3557", "iron_grey": "B9BEC8", "ember": "3FE0B0", "shadow": "121317"}

    def straps(T, mat="leather"):
        out = []
        for sg in (1, -1):
            c = sg_curve([sg_trunk(R(sg * a), z, .058)[0] for a, z in ((62, 1.180), (44, 1.330), (52, 1.475), (100, 1.525), (150, 1.470), (165, 1.330))], 12)
            out.append(sg_sweep(T + f"strap{sg}", c, .020, mat, 6, up=lambda p: p - V((0, .045, 1.30)), flat=.45))
        return out

    if "cord" in want:
        sg_paint(PAL)
        half = [V((0, hy + .124, 1.540)), V((.090, hy + .086, 1.540)), V((.124, hy, 1.530)), V((.116, hy - .090, 1.480)), sg_trunk(R(24), 1.37, .094)[0], sg_trunk(R(12), 1.29, .092)[0], sg_trunk(0, 1.255, .088)[0]]
        path = sg_curve(half, 9)
        path = path + [V((-p.x, p.y, p.z)) for p in path[-2::-1]]
        o = [sg_rope("hc_rope", path, .0165, "ember", "shadow", 13, 2)]
        c = sg_trunk(0, 1.222, .092)[0]
        o.append(sg_sweep("hc_ring", [c + V((sin(R(a)) * .036, 0, cos(R(a)) * .036)) for a in range(0, 361, 30)], .0125, "ember", 7, up=UY, cap=False))
        for sg in (1, -1):
            o.append(sg_sweep(f"hc_tail{sg}", [c + V((sg * .010, 0, -.034)), c + V((sg * .020, -.006, -.085)), c + V((sg * .024, -.002, -.150))], [.008, .010, .019], "ember", 6))
        sg_plain("torso_healer_cord", o)

    if "chest" in want:
        sg_paint(PAL)
        y, z0, z1 = .315, 1.020, 1.800
        o = straps("hm_") + [sg_beam("hm_box", [(0, y, z0), (0, y, z1)], .175, .115, "leather", up=(0, 1, 0), bev=.030)]
        o.append(sg_beam("hm_lid", [(0, y, z1 - .010), (0, y, z1 + .045)], .205, .145, "iron_dark", up=(0, 1, 0), bev=.026))
        o.append(sg_beam("hm_foot", [(0, y, z0 - .020), (0, y, z0 + .030)], .190, .128, "iron_dark", up=(0, 1, 0), bev=.020))
        o.append(sg_sweep("hm_handle", sg_curve([V((-.085, y, z1 + .030)), V((-.070, y, z1 + .095)), V((.070, y, z1 + .095)), V((.085, y, z1 + .030))], 8), .013, "steel", 7))
        for r_ in range(4):  # drawers
            for c_ in ((-.083, .083) if r_ else (0,)):
                w = .070 if r_ else .152
                z = 1.700 - r_ * .172
                o.append(sg_beam(f"hm_dr{r_}{c_}", [(c_, y + .110, z), (c_, y + .126, z)], w, .068, "cloth_ash", bev=.014))
                o.append(sg_ball(f"hm_kn{r_}{c_}", V((c_, y + .134, z)), .0165, "steel", 8, 5))
        for sg in (1, -1):  # a round paper sign on each side, and a gourd
            o.append(sg_sweep(f"hm_sign{sg}", [V((sg * .172, y, 1.610)), V((sg * .184, y, 1.610))], .070, "cloth_bone", 14))
            o.append(sg_sweep(f"hm_mark{sg}", [V((sg * .182, y, 1.610)), V((sg * .190, y, 1.610))], .036, "ember", 12))
        g_ = V((.225, y - .010, 1.250))
        o.append(sg_turned("hm_gourd", g_, [(-.075, .004), (-.066, .040), (-.030, .058), (.005, .046), (.026, .026), (.050, .034), (.070, .026), (.084, .010), (.104, .009), (.106, .002)], "blood_dark", 11))
        o.append(sg_sweep("hm_tie", [g_ + V((0, 0, .095)), g_ + V((-.010, 0, .150)), V((.170, y, 1.420))], .007, "cloth_bone", 5))
        sg_plain("back_healer_chest", o)

    if "herbs" in want:
        sg_paint(PAL)
        o = straps("hh_")
        base = V((0, .235, 1.180))
        for sg in (1, -1):  # the frame it is tied to
            o.append(sg_sweep(f"hh_pole{sg}", [V((sg * .075, .215, .960)), V((sg * .105, .235, 1.300)), V((sg * .150, .250, 1.600))], .015, "leather", 6))
        for z in (1.060, 1.330):
            o.append(sg_sweep(f"hh_bar{z}", [V((-.125, .225, z)), V((.125, .225, z))], .014, "leather", 6))
        for i, (a, L, m) in enumerate(((-58, .62, "verdigris"), (-38, .78, "cloth_ash"), (-18, .88, "verdigris"), (0, .95, "cloth_ash"), (19, .87, "verdigris"), (38, .80, "verdigris"), (57, .63, "cloth_ash"))):
            d = V((sin(R(a)), .10 + .05 * (i % 2), cos(R(a)))).normalized()
            p0, tip = base + V((0, .02 * (i % 2), 0)), base + d * L
            o.append(sg_sweep(f"hh_st{i}", [p0, p0.lerp(tip, .6)], [.011, .009], "leather", 5))
            o.append(sg_sweep(f"hh_lf{i}", [p0.lerp(tip, q) for q in (.44, .56, .70, .86, 1)], [.012, .060, .076, .054, .003], m, 8, up=UY, flat=.62))
            side = V((cos(R(a)), 0, -sin(R(a))))
            for q, s_ in ((.52, 1), (.64, -1), (.76, 1)):  # leaves standing off it
                c = p0.lerp(tip, q)
                o.append(sg_sweep(f"hh_x{i}{q}", [c, c + (d * .05 + side * s_ * .062), c + (d * .115 + side * s_ * .088)], [.018, .026, .002], m, 6, up=UY, flat=.5))
        o.append(sg_sweep("hh_wrap", [base + V((sin(R(a)) * .070, cos(R(a)) * .052 + .010, .100)) for a in range(0, 361, 30)], .020, "blood_dark", 6, up=V((0, 0, 1)), cap=False))
        for i, (x, m) in enumerate(((-.110, "cloth_ash"), (0, "verdigris"), (.110, "cloth_ash"))):  # and some hung head down to dry
            t = V((x, .262, 1.060))
            o.append(sg_sweep(f"hh_d{i}", [t, t + V((0, .010, -.040)), t + V((0, .016, -.090)), t + V((0, .020, -.150)), t + V((0, .020, -.200)), t + V((0, .020, -.225))], [.009, .020, .040, .048, .034, .006], m, 7, up=UY, flat=.7))
        sg_plain("back_healer_herbs", o)

    if "censer" in want:
        sg_paint(PAL)
        o = straps("hc_")
        arm = sg_curve([V((.030, .215, 1.020)), V((.075, .235, 1.400)), V((.130, .235, 1.800)), V((.235, .190, 2.080)), V((.390, .120, 2.130)), V((.480, .080, 2.040)), V((.455, .080, 1.985))], 16)
        o.append(sg_sweep("hn_arm", arm, [.022, .022, .020, .018, .016, .013, .008], "leather", 7))
        for z in (1.100, 1.330):
            o.append(sg_sweep(f"hn_tie{z}", [V((-.060, .200, z)), V((.055, .262, z)), V((.150, .200, z))], .013, "blood_dark", 6))
        c = V((.462, .080, 1.700))
        for i in range(3):
            a = 2 * pi * i / 3 + .5
            o.append(sg_sweep(f"hn_ch{i}", [V((.462, .080, 1.975)), c + V((cos(a) * .078, sin(a) * .078, .040))], .0065, "iron_dark", 5))
        o.append(sg_turned("hn_pot", c, [(-.110, .004), (-.104, .046), (-.086, .034), (-.070, .074), (-.020, .104), (.022, .100), (.030, .110), (.044, .110), (.046, .084)], lambda r, q: "iron_dark" if r in (6, 7) else "steel", 14))
        o.append(sg_turned("hn_glow", c, [(.030, .086), (.052, .084), (.060, .004)], "ember", 12))
        o.append(sg_turned("hn_lid", c + V((0, 0, .062)), [(.000, .030), (.020, .078), (.050, .058), (.076, .020), (.094, .022), (.108, .004)], "steel", 12))
        for sg, L in ((1, .30), (-1, .22)):  # smoke
            p = c + V((sg * .070, .010, .060))
            o.append(sg_sweep(f"hn_smoke{sg}", sg_curve([p, p + V((sg * .060, 0, L * .30)), p + V((sg * .010, 0, L * .62)), p + V((sg * .060, 0, L)), p + V((sg * .030, 0, L * 1.18))], 10), [.004, .016, .022, .018, .001], "ember", 7, up=UY, flat=.6))
        sg_plain("back_healer_censer", o)

    if "splints" in want:
        sg_paint(PAL)
        o = straps("hb_")
        d = V((-.50, 0, .866)); s_ = V((.866, 0, .50))
        c = V((-.020, .235, 1.330))
        for i in range(4):  # splints, leaning to the right shoulder
            q = c + s_ * (-.090 + .060 * i) + V((0, .010 * (i % 2), 0))
            L = .50 + .05 * ((i * 2) % 3)
            o.append(sg_sweep(f"hb_sp{i}", [q - d * .34, q - d * .32, q + d * (L - .02), q + d * L], [.014, .027, .027, .014], "cloth_bone", 7, up=UY, flat=.42))
        for t in (-.17, .06, .29):
            q = c + d * t
            o.append(sg_sweep(f"hb_b{t}", [q + s_ * x + V((0, y_, 0)) for x, y_ in ((-.135, 0), (-.100, .036), (0, .044), (.120, .036), (.135, 0), (.110, -.026), (-.110, -.026), (-.135, 0))], .017, "blood_dark", 6, up=d, cap=False))
        d2 = V((.56, 0, .829)); n2 = V((.829, 0, -.56))
        p0 = V((-.235, .300, 1.020))  # the saw: a stout handle low at the left, a broad blade over the shoulder
        L, back, edge = .86, [], []
        for i in range(25):
            t = i / 24
            w = .056 + .030 * sin(pi * min(t * 1.05, 1)) - .030 * t ** 6
            back.append(p0 + d2 * (.10 + L * t) - n2 * .052 * (1 - .4 * t))
            edge.append(p0 + d2 * (.10 + L * t) + n2 * (w + (.019 if i % 2 else 0)))
        y1, y2 = V((0, .006, 0)), V((0, -.006, 0))
        rows = [[a + y2, a + y1, b.lerp(a, .20) + y1, b, b.lerp(a, .20) + y2] for a, b in zip(back, edge)]
        o.append(sg_solid(sg_grid("hb_saw", rows, "iron_grey", closed=True, hint=None)))
        o.append(sg_sweep("hb_spine", [q for q in back[::4]], .012, "iron_dark", 6))
        o.append(sg_sweep("hb_grip", sg_curve([p0 - d2 * .100 + n2 * .040, p0 - d2 * .060 - n2 * .020, p0 + d2 * .040 - n2 * .014, p0 + d2 * .130 + n2 * .010], 8), [.016, .027, .024, .030, .026], "leather", 8))
        o.append(sg_ball("hb_stud", p0 + d2 * .120 + V((0, .026, 0)), .016, "steel", 8, 5))
        sg_plain("back_healer_splints", o)

    if "scrolls" in want:
        sg_paint(PAL)
        o = straps("hs_")
        y = .280
        for sg in (1, -1):
            o.append(sg_beam(f"hs_post{sg}", [(sg * .185, y - .055, .990), (sg * .185, y - .055, 1.930)], .018, .018, "leather", up=(0, 1, 0), bev=.007))
        for i in range(5):  # rolled sutras, one over another
            z, w = 1.080 + i * .168, .235 + .020 * (i % 2)
            c = V((0, y, z))
            o.append(sg_sweep(f"hs_r{i}", [c + V((-w, 0, 0)), c + V((-w + .012, 0, 0)), c + V((w - .012, 0, 0)), c + V((w, 0, 0))], [.058, .068, .068, .058], "cloth_bone", 10))
            for sg in (1, -1):
                o.append(sg_sweep(f"hs_k{i}{sg}", [c + V((sg * (w - .004), 0, 0)), c + V((sg * (w + .022), 0, 0)), c + V((sg * (w + .050), 0, 0)), c + V((sg * (w + .066), 0, 0))], [.022, .020, .036, .022], "blood_dark", 9))
            o.append(sg_sweep(f"hs_t{i}", [c + V((0, sin(R(a)) * .070, cos(R(a)) * .070)) for a in range(0, 361, 40)], .013, "ember" if i == 2 else "cloth_navy", 4, up=V((1, 0, 0)), cap=False))
        top = [[V((x, y + q, 1.945 + .050 * (1 - abs(q) / .150) + .030 * abs(x / .30) ** 3 + e)) for q, e in ((-.150, 0), (0, 0), (.150, 0), (.150, -.022), (0, -.026), (-.150, -.022))] for x in (-.300, -.200, 0, .200, .300)]
        o.append(sg_solid(sg_grid("hs_roof", top, lambda r, c: "cloth_navy" if c < 2 else "leather", closed=True, hint=None)))
        strip = [V((.110 + .012 * sin(t * 6), y + .070 + .010 * sin(t * 5), 1.080 - .44 * t)) for t in [i / 7 for i in range(8)]]  # one has come undone
        rows = [[p + V((-.062, 0, 0)), p + V((.062, 0, 0)), p + V((.062, .008, 0)), p + V((-.062, .008, 0))] for p in strip]
        o.append(sg_solid(sg_grid("hs_strip", rows, "cloth_bone", closed=True, hint=None)))
        for j, x in enumerate((-.028, .012)):
            o.append(sg_sweep(f"hs_ink{j}", [p + V((x, .012, -.03)) for p in strip[1:6 - j]], .0085, "cloth_navy", 4, up=UY, flat=.4))
        sg_plain("back_healer_scrolls", o)
        # the reader's tall black cap
        h = SgHead("hsc", {"robe_charcoal": "23252F", "cloth_bone": "EFE7D2", "cloth_navy": "2C3557", "hair": "33272A"})
        h.scalp("hair", .113, 1.630, 1.835, 1.780)
        prof = [(1.786, .108), (1.780, .124), (1.800, .127), (1.822, .124), (1.826, .116), (1.930, .112), (2.030, .100), (2.052, .080), (2.056, .004)]
        h.lathe(prof, lambda r, c: "cloth_navy" if r < 4 else "robe_charcoal", 16, 1.06, lambda a, i: 1 + (.06 * cos(R(2 * a)) if i > 4 else 0))
        for sg in (1, -1):
            q = h.p(sg * 118, .122, 1.808, 1.06)
            h.add(sg_sweep, sg_curve([q, q + V((sg * .050, .030, -.010)), q + V((sg * .085, .045, -.100)), q + V((sg * .070, .050, -.230))], 8), [.012, .020, .024, .024, .010], "cloth_navy", 6, up=UY, flat=.35)
        h.done("head_town_reader")

    if "shrine" in want:
        sg_paint(PAL)
        o = straps("ht_")
        c = V((0, .285, 0))
        at = lambda x, y, z: c + V((x, y, z))
        for sg in (1, -1):
            o.append(sg_beam(f"ht_leg{sg}", [at(sg * .085, -.060, .980), at(sg * .085, -.050, 1.600)], .020, .018, "leather", up=(0, 1, 0), bev=.007))
        for z in (1.120, 1.400):
            o.append(sg_beam(f"ht_rung{z}", [at(-.120, -.050, z), at(.120, -.050, z)], .016, .016, "leather", bev=0))
        o.append(sg_turned("ht_base", at(0, 0, 1.560), [(0, .040), (.020, .110), (.060, .165), (.078, .190), (.112, .190), (.118, .150)], lambda r, q: "blood_dark" if r in (2, 3, 4) else "iron_dark", 12, sq=.8))
        for sx in (1, -1):
            for sy in (1, -1):
                o.append(sg_sweep(f"ht_p{sx}{sy}", [at(sx * .115, sy * .100, 1.660), at(sx * .115, sy * .100, 1.940)], .016, "blood_dark", 6))
        o.append(sg_turned("ht_flame", at(0, 0, 1.690), [(-.010, .030), (.020, .066), (.060, .078), (.110, .056), (.160, .030), (.215, .004)], "ember", 11))
        rows = []  # a swept roof with its corners up
        for z, r, up in ((1.915, .150, 0), (1.930, .285, .040), (1.955, .290, .042), (2.010, .170, .012), (2.080, .075, 0), (2.120, .048, 0), (2.128, .004, 0)):
            row = []
            for j in range(16):
                a = 2 * pi * j / 16
                q = max(abs(sin(a)), abs(cos(a)))
                e = (1 / q - 1) / .414
                row.append(at(sin(a) * r * (1 + .30 * e), cos(a) * r * .88 * (1 + .30 * e), z + up * e))
            rows.append(row)
        o.append(sg_solid(sg_grid("ht_roof", rows, lambda r, q: "iron_dark" if r in (0, 1) else "cloth_navy", closed=True, hint=None)))
        o.append(sg_ball("ht_top", at(0, 0, 2.140), .034, "steel", 9, 6))
        for sg in (1, -1):  # paper streamers from the eaves
            p = at(sg * .235, .060, 1.930)
            o.append(sg_beam(f"ht_pp{sg}", [p, p + V((sg * .022, .004, -.075)), p + V((-sg * .004, .004, -.095)), p + V((sg * .020, .006, -.180))], .026, .005, "cloth_bone", up=(0, 1, 0), bev=0))
        sg_plain("back_healer_shrine", o)


_healer_sets()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
