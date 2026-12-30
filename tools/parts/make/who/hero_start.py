"""The hero's starter outfit (batch 12): a young wanderer in a washed indigo kimono, wrapped shins and one worn guard. An option: replaces nothing."""


def _oni_hero_start():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    sg_paint({"cloth_slate": "5B6684", "cloth_navy": "3B4058", "cloth_bone": "CFC6B4", "robe_charcoal": "4A4852", "leather": "6B4F3C", "iron_dark": "4C566B", "iron_grey": "8B8272", "blood_dark": "A3342B", "shadow": "121317"})
    T = "sta_"
    o = sg_kimono("d" + T, "cloth_slate", "cloth_navy", "cloth_bone", .024) + sg_sash("d" + T, "cloth_navy", 1.036, .056, .034, "blood_dark")
    # the scarf: a loose roll and one tail down the back
    ring_ = [V((sin(a) * .130, hy + .014 - cos(a) * .132 - .016 * max(cos(a), 0), 1.506 - .026 * max(cos(a), 0) ** 1.5 + .007 * sin(3 * a))) for a in [pi + 2 * pi * i / 20 for i in range(21)]]
    o.append(sg_sweep(f"d{T}scarf", ring_, [.030, .034, .029, .032] * 5 + [.030], "blood_dark", 7, up=V((0, 0, 1)), flat=.95, cap=False))
    b = V((.034, hy + .138, 1.500))
    o.append(sg_sweep(f"d{T}tail", sg_curve([b, b + V((.010, .038, -.080)), b + V((.024, .044, -.190)), b + V((.032, .056, -.280))], 6), [.022, .030, .036, .040, .042, .040, .030], "blood_dark", 6, up=V((0, 1, 0)), flat=.30))
    sg_plain("torso_start_kimono", o)
    sg_plain("sleeves_start_short", sg_short_sleeves("v" + T, "cloth_slate", "cloth_navy", "shadow"))
    sg_plain("arms_start_wraps", sg_arms("a" + T, "leather", "cloth_navy", "cloth_bone", 3, (0,), .046, cap=False))
    sg_plain("legs_start_wraps", sg_legs("l" + T, "leather", "leather", "cloth_bone", 3, (), 0))
    sg_plain("skirt_start_hakama", sg_hakama("sk" + T, "robe_charcoal", top=.988, full=.090, folds=6) + sg_seat("sk" + T, "robe_charcoal"))
    # the one guard, its strap across the chest
    s = sg_sode("s" + T, 1, "iron_dark", "leather", "blood_dark", n=3, size=.78, length=.165)[0]
    sg_plain("shoulder_l_start_sode", s)
    path = sg_over(sg_curve([sg_trunk(R(a), z, .034)[0] for a, z in ((112, 1.075), (150, 1.170), (185, 1.290))] + [V((-.085, hy + .118, 1.415)), V((-.122, hy + .066, 1.486)), V((-.128, hy + .000, 1.497)), V((-.120, hy - .062, 1.474))] + [sg_trunk(R(a), z, .034)[0] for a, z in ((-44, 1.405), (-30, 1.330), (-4, 1.225), (28, 1.130), (56, 1.070))], 26), o[0], .034)
    st = [_civ_skinw(sg_sweep(f"b{T}strap", path, .020, "leather", 6, up=lambda p: p - V((0, SG_YC, p.z)), flat=.45))]
    q = min(path, key=lambda p: abs(p.x) + 9 * (p.y > 0))
    n = (q - V((0, SG_YC, q.z))).normalized()
    st.append(sg_sweep(f"b{T}buckle", [q + n * .012 + V((sin(a) * .028, 0, cos(a) * .026)) for a in np.linspace(0, 2 * pi, 13)], .0085, "iron_grey", 6, up=n, flat=.7, cap=False))
    c = sg_trunk(R(66), 1.000, .078)[0]
    st += [sg_ball(f"b{T}pouch", c, .054, "leather", 10, 6, (.85, 1.05, 1)), sg_ball(f"b{T}flap", c + V((.006, 0, .024)), .052, "cloth_navy", 10, 6, (.95, 1.12, .62)), sg_ball(f"b{T}toggle", c + V((.048, -.010, .004)), .012, "iron_grey", 7, 5)]
    sg_plain("belt_start_pouch", st)


_oni_hero_start()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
