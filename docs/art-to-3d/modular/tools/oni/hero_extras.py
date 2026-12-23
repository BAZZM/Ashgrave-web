"""Extra choices for the hero (batch 12): fat smooth hair, a lower half mask, a laced shoulder guard. They replace nothing."""


def _oni_hero_extras():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    # ---- hair_heir_locks: fifteen fat locks swept back from the brow, half of them tied up behind
    h = SgHead("hhl", {"cloth_soot": "4C5064", "blood_dark": "A3342B", "shadow": "121317"})
    h.scalp("cloth_soot", .113, 1.575, 1.852, 1.778)
    for a, z, out, fall, r, sw in ((-30, 1.812, .040, .130, .030, -16), (-12, 1.826, .046, .100, .029, -14), (8, 1.826, .044, .120, .030, 18), (30, 1.812, .038, .160, .029, 20)):
        h.lock(a, z, out, fall, r, "cloth_soot", .100, .034, sw, n=7, tip=.86)  # the fringe, parted off the middle
    for a, z, out, fall, r, sw in ((58, 1.800, .036, .235, .034, 8), (86, 1.800, .040, .260, .037, -6), (114, 1.802, .046, .285, .039, 7), (142, 1.806, .052, .300, .041, -7), (180, 1.806, .056, .315, .044, 6)):
        for sg in ((1, -1) if a != 180 else (1,)):
            h.lock(sg * a, z, out, fall, r, "cloth_soot", .104, .012, sg * sw, n=7, tip=.92)
    k = h.p(180, .062, 1.880, 1.0)
    h.add(sg_sweep, [k + V((0, -.030, -.040)), k + V((0, -.016, -.014)), k + V((0, .008, .012)), k + V((0, .020, .022))], [.040, .035, .033, .036], "blood_dark", 8)
    for dx, bx, L in ((0, 0, .270), (.034, .030, .210), (-.034, -.026, .225)):  # the tied tail
        s0 = k + V((dx * .4, .014, .016))
        h.add(sg_sweep, sg_curve([s0, s0 + V((dx, .062, .042)), s0 + V((dx + bx, .120, -.040)), s0 + V((dx + bx * 1.6, .128, -L))], 7), [.028, .038, .042, .041, .036, .028, .016, 0], "cloth_soot", 6, up=V((0, 1, .2)), flat=.75, cap=False)
    h.done("hair_heir_locks")

    # ---- head_heir_menpo: the lower half of an iron mask
    h = SgHead("hme", {"iron_dark": "4C566B", "iron_grey": "8B8272", "bone_ivory": "D3C6A6", "blood_dark": "A3342B", "shadow": "121317"})
    F = SgFace(.118, .146, hy, [(0, 1.648, 10, .024, .022), (-13, 1.634, 7, .012, .010), (13, 1.634, 7, .012, .010), (-37, 1.628, 16, .020, .016), (37, 1.628, 16, .020, .016), (0, 1.545, 24, .020, .024)])
    h.add(lambda nm: F.sheet(nm, -84, 84, lambda a: 1.514 + .066 * (abs(a) / 84) ** 2, lambda a: 1.638 + .040 * (abs(a) / 84) + .036 * sg_bump(a, 0, 11), "iron_dark", 20, 9))
    edge = [F.at(a, 1.638 + .040 * (abs(a) / 84) + .036 * sg_bump(a, 0, 11) - .004, .004) for a in np.linspace(-82, 82, 19)]
    h.add(sg_sweep, edge, .0085, "iron_grey", 6)
    h.add(lambda nm: F.lens(nm, -33, 33, lambda u: 1.592 - .026 * sin(pi * u) ** .5 + .008 * abs(2 * u - 1) ** 2, lambda u: 1.596 + .010 * abs(2 * u - 1) ** 2, "shadow", .004, 9))
    for a in (-13.5, -4.5, 4.5, 13.5):
        h.add(lambda nm: F.lens(nm, a - 3.7, a + 3.7, lambda u: 1.580, lambda u: 1.597, "bone_ivory", .009, 2))
    for sg in (1, -1):
        h.add(sg_sweep, sg_curve([F.at(sg * 24, 1.604, -.002), F.at(sg * 25, 1.584, .013), F.at(sg * 23, 1.560, .012)], 4), [.011, .011, .009, .006, 0], "bone_ivory", 6, cap=False)
        for z0 in (1.632, 1.612):  # the creases that make it snarl
            h.add(lambda nm: F.brush(nm, [(sg * 16, z0 + .004), (sg * 32, z0 + .002), (sg * 48, z0 - .012)], [.003, .0065, .003], "shadow", .002, 5, 4))
        h.add(sg_sweep, sg_curve([F.at(sg * 72, 1.640, .006), h.p(sg * 108, .124, 1.655), h.p(sg * 145, .122, 1.668), h.p(180, .122, 1.672)], 6), .0095, "blood_dark", 6)
        h.add(sg_ball, F.at(sg * 72, 1.640, .008), .015, "iron_grey", 8, 5)
    h.done("head_heir_menpo")

    # ---- shoulder_l_heir_sode: four laced rows, a bone rim, and an open ring for a crest
    sg_paint({"iron_dark": "4C566B", "iron_grey": "8B8272", "bone_ivory": "D3C6A6", "blood_dark": "A3342B", "shadow": "121317"})
    o, surf = sg_sode("hso_", 1, "iron_dark", "iron_grey", "blood_dark", n=4, size=.88, length=.205)
    p, n_ = surf(-.10, .5)
    c = p + n_ * .030
    sd = n_.cross(V((0, 1, 0))).normalized(); up = sd.cross(n_)
    o.append(sg_sweep("hso_crest", [c + (sd * cos(R(a)) + up * sin(R(a))) * .036 for a in range(30, 331, 25)], [.005] + [.011] * 11 + [.005], "bone_ivory", 6, up=n_, flat=.7))
    sg_plain("shoulder_l_heir_sode", o)


_oni_hero_extras()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
