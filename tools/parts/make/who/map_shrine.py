"""Shrine gates and wind-bent pines for the map (batch 12). Metres, true size, origin on the ground in the middle, front to -Y
here (+Z in the file). Posts and trunks run 0.4 m below 0 so they can stand on a slope."""
import random as _rnd


def _oni_shrine():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    G = {"blood_dark": "8E3A2C", "iron_black": "33343F", "iron_grey": "77746C", "iron_dark": "56565A", "leather": "B09A68", "cloth_bone": "D8CFBC",
         "bone_ivory": "8A7A5E", "verdigris": "46604F", "cloth_slate": "5E7A5F", "robe_charcoal": "4E423C", "shadow": "17181D"}
    sg_paint(G)

    def beam(nm, path, w, h, mat):
        """A squared beam with soft edges, along a path in x."""
        rows = [[p + V((0, y * w, z * h)) for y, z in ((-1, -.72), (-1, .72), (-.78, 1), (.78, 1), (1, .72), (1, -.72), (.78, -1), (-.78, -1))] for p in path]
        cen = list(path)
        d0, d1 = (path[0] - path[1]).normalized(), (path[-1] - path[-2]).normalized()
        rows = [[path[0] + d0 * .001] * 8] + rows + [[path[-1] + d1 * .001] * 8]
        return sg_grid(nm, rows, mat, closed=True, hint=lambda p: (p - min(cen, key=lambda q: (q - p).length)) if cen[0].x < p.x < cen[-1].x else V((1 if p.x > 0 else -1, 0, 0)))

    def gate(name, wood, cap, old):
        T = name + "_"
        o = []
        X, H = 1.75, 3.90
        lean = lambda sg, z: sg * (X - .055 * z)
        for sg in (1, -1):
            top = H - .10 if not (old and sg < 0) else 2.35
            zs = [-.40, .10, 1.2, 2.4, top] if top > 2.5 else [-.40, .10, .9, 1.7, top]
            o.append(sg_sweep(T + f"post{sg}", [V((lean(sg, z), 0, z)) for z in zs], [.215, .215, .200, .190, .180], lambda i, j: cap if i == 0 else wood, 12, up=V((0, -1, 0))))
            o.append(sg_sweep(T + f"foot{sg}", [V((lean(sg, 0), 0, z)) for z in (-.40, .02, .20, .30, .34)], [.36, .36, .35, .30, .24], "iron_grey", 12, up=V((0, -1, 0))))
            if old and sg < 0:  # the snapped post: a sloped break, pale inside
                o.append(sg_sweep(T + "break", [V((lean(sg, top) + .02 * k, 0, top + .06 * k)) for k in range(4)], [.182, .150, .095, .0], "bone_ivory", 9, up=V((0, -1, 0)), cap=False))
        n = 12
        if not old:
            bar = lambda z0, half, up_, pw=2.4: [V((-half + 2 * half * i / n, 0, z0 + up_ * abs(2 * i / n - 1) ** pw)) for i in range(n + 1)]
            o.append(beam(T + "tie", bar(2.98, 2.10, 0), .085, .130, wood))
            o.append(beam(T + "under", bar(3.86, 2.42, .20), .150, .105, wood))
            o.append(beam(T + "cap", bar(4.055, 2.68, .30), .230, .100, cap))
            o.append(beam(T + "plaque", [V((x, -.02, 3.40)) for x in (-.23, -.21, .21, .23)], .075, .300, cap))
            o.append(sg_sweep(T + "mark", [V((sin(R(a)) * .125, -.108, 3.40 - cos(R(a)) * .160)) for a in range(30, 331, 25)], [.010] + [.026] * 11 + [.010], "leather", 6, up=V((0, -1, 0)), flat=.6))
            rp = [V((-1.52 + 3.04 * i / 20, -.205 - .02 * sin(pi * i / 20), 2.80 - .34 * sin(pi * i / 20))) for i in range(21)]
        else:  # the lintel has come down on one side and leans against the stump
            a, b = V((-2.35, -.06, 1.05)), V((2.20, 0, 4.02))
            d = (b - a).normalized()
            up_ = V((-d.z, 0, d.x))
            ln = lambda off, e0, e1, c: [a.lerp(b, e0 + (e1 - e0) * i / n) + up_ * (off + c * abs(2 * i / n - 1) ** 2.4) for i in range(n + 1)]
            o.append(beam(T + "under", ln(0, .03, .97, .10), .150, .105, wood))
            o.append(beam(T + "cap", ln(.200, 0, 1.0, .16), .230, .100, cap))
            rp = [V((1.62 - 1.0 * i / 14, -.235 - .05 * sin(pi * i / 14), 2.60 - 1.60 * (i / 14) ** 1.6)) for i in range(15)]
        rope_ = sg_rope(T + "rope", rp, .085, "leather", "bone_ivory", 7 if not old else 5, strands=2)
        o.append(rope_)
        for k in ((4, 8, 12, 16) if not old else (5, 9)):  # folded paper streamers, thick as card
            p = rp[k] + V((0, -.03, -.06))
            z_ = [p, p + V((.05, -.02, -.10)), p + V((-.05, -.03, -.20)), p + V((.05, -.02, -.31)), p + V((-.03, -.02, -.42))]
            o.append(sg_sweep(T + f"paper{k}", z_, [.045, .062, .064, .062, .040], "cloth_bone", 6, up=V((0, -1, 0)), flat=.30))
        sg_plain(name, o)

    gate("gate_torii", "blood_dark", "iron_black", False)
    gate("gate_torii_old", "bone_ivory", "iron_black", True)

    def pine(name, seed, trunk, rad, limbs, pads):
        """A trunk that bends with the wind, a few thick limbs, and flat cloud-shaped pads of needles."""
        rr = _rnd.Random(seed)
        tr = sg_curve([V(p) for p in trunk], 14)
        o = [sg_sweep(name + "_trunk", tr, rad, "robe_charcoal", 9, up=V((0, -1, 0)))]
        for k in range(5):  # roots
            a = 2 * pi * (k + rr.uniform(-.2, .2)) / 5
            d = V((sin(a), cos(a), 0))
            o.append(sg_sweep(name + f"_root{k}", [tr[1] + d * rad[0] * .3 + V((0, 0, .25)), V((tr[0].x, tr[0].y, 0)) + d * rad[0] * 1.5 + V((0, 0, .10)), V((tr[0].x, tr[0].y, 0)) + d * rad[0] * 2.6 + V((0, 0, -.16))], [rad[0] * .5, rad[0] * .42, rad[0] * .16], "robe_charcoal", 6))
        for k, (t, end, r) in enumerate(limbs):
            p = tr[int(round(t * 14))]
            e = V(end)
            o.append(sg_sweep(name + f"_limb{k}", sg_curve([p, p.lerp(e, .5) + V((0, 0, -.12)), e], 5), [r, r * .82, r * .55], "robe_charcoal", 7))
        for k, (c, w, h_) in enumerate(pads):
            c = V(c); ph = [rr.uniform(0, 6.28) for _ in range(3)]
            lob = lambda a: 1 + .13 * abs(sin(2.5 * a + ph[0])) ** .7 + .07 * sin(2 * a + ph[1])
            rows = []
            for z, q in ((-.30, .02), (-.34, .55), (-.20, .92), (.02, 1.0), (.34, .86), (.66, .58), (.90, .26), (.96, .02)):
                rows.append([c + V((sin(a) * w * q * lob(a), cos(a) * w * .80 * q * lob(a), z * h_ * (1 + .12 * sin(3 * a + ph[2]) * q) + .10 * w * q * q * (-.3))) for a in [2 * pi * j / 16 for j in range(16)]])
            o.append(sg_grid(name + f"_pad{k}", rows, lambda r, _: "cloth_slate" if r >= 4 else "verdigris", closed=True, hint=lambda p, c=c: p - c - V((0, 0, .1 * h_))))
        sg_plain(name, o)

    pine("pine_wind", 3, [(0, 0, -.4), (.05, 0, .6), (-.35, .05, 1.7), (.25, 0, 2.8), (1.15, 0, 3.7), (1.75, 0, 4.4)], [.30, .26, .23, .20, .15, .10],
         [(.50, (-1.20, -.10, 2.75), .11), (.68, (.10, .35, 3.75), .09), (.82, (2.40, -.20, 3.75), .09)],
         [((-1.35, -.10, 2.90), .95, .42), ((.05, .35, 3.92), .90, .42), ((2.55, -.20, 3.85), 1.00, .40), ((1.75, 0, 4.60), 1.20, .55)])
    pine("pine_tall", 8, [(0, 0, -.4), (0, 0, 1.0), (.22, 0, 2.6), (-.12, .05, 4.2), (.12, 0, 5.8), (.05, 0, 7.0)], [.34, .29, .25, .21, .16, .10],
         [(.45, (1.30, .10, 3.55), .12), (.58, (-1.35, -.15, 4.45), .11), (.74, (1.10, -.10, 5.45), .09)],
         [((1.45, .10, 3.70), 1.05, .44), ((-1.50, -.15, 4.60), 1.12, .46), ((1.20, -.10, 5.60), .98, .44), ((-.62, .20, 6.20), .92, .44), ((.08, 0, 7.10), 1.05, .62)])
    pine("pine_low", 12, [(0, 0, -.4), (-.05, 0, .45), (.35, 0, 1.05), (1.05, .05, 1.35), (1.75, 0, 1.75)], [.24, .21, .18, .14, .09],
         [(.52, (-.35, .10, 1.60), .09), (.78, (1.20, -.35, 1.75), .07)],
         [((-.45, .10, 1.74), .78, .36), ((1.90, 0, 1.90), .92, .38), ((.85, -.20, 2.10), .86, .42)])


_oni_shrine()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
