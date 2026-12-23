"""The clan keep (batch 12): iron-bound bastion wall, keep gate and the tower in its four stages. Metres, true size, outside to -y here (+Z in the
file), y 0 the piece's base, feet 0.6 below. Sizes are those of overworld_clan_keep.gd."""


def _oni_keep():
    V, sin, cos, pi = _sV, _sm.sin, _sm.cos, _sm.pi
    want = os.environ.get("SG_SETS", "wall,gate,tower").split(",")
    sg_paint({"cloth_bone": "D8CFBC", "robe_charcoal": "343344", "cloth_slate": "46527A", "iron_black": "2C3148", "iron_grey": "8A8D98", "iron_dark": "646B80", "leather": "6E5440", "cloth_soot": "57432F",
              "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "bone_ivory": "A08457", "cloth_navy": "3A4568", "shadow": "17181D"})
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, DARK, RED, GLOW, BRASS, ROPE, INK = ("cloth_bone", "robe_charcoal", "cloth_slate", "iron_black", "iron_grey", "iron_dark", "leather", "cloth_soot", "blood_dark", "ember", "steel", "bone_ivory", "shadow")
    UY = V((0, 1, 0))
    k_ = [0]

    def nm():
        k_[0] += 1
        return f"kp{k_[0]}"

    def beam(path, w, h, mat, **k):
        a, b = (max(q) if isinstance(q, (list, tuple)) else q for q in (w, h))
        if max(a, b) < .055 or min(a, b) < .025:
            k["bev"] = 0
        elif min(a, b) < .2:
            k.setdefault("cut", False)
        return sg_beam(nm(), path, w, h, mat, **k)
    turned = lambda c, prof, mat, seg=10, **k: sg_turned(nm(), c, prof, mat, seg, **k)
    side = lambda k, u, v, z: V([(u, -v, z), (v, u, z), (-u, v, z), (-v, -u, z)][k])

    def loft(prof, mat, x0=0.0):
        """A four-sided battered block: prof [(z, half width, half depth)] from the bottom up."""
        return sg_solid(sg_grid(nm(), [[V((x0 + sx * w, sy * d, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, d in prof], mat, closed=True, hint=None))

    def cord(x, y, z, r, sq=1.0):
        o = [turned((x, y, z + .085 * i), [(-.042, r - .04), (-.026, r + .022), (.026, r + .022), (.042, r - .04)], ROPE, 8, sq=sq) for i in (-1, 0, 1)]
        return o + [sg_ball(nm(), V((x, y - r - .03, z)), .062, ROPE, 7, 5, (1.1, .8, 1.2))]

    def lantern(p, k=1.0, mat=RED, drop=.25):
        p = V(p)
        return [turned(p, [(-.26 * k, .08 * k), (-.24 * k, .13 * k), (-.12 * k, .195 * k), (.12 * k, .195 * k), (.24 * k, .13 * k), (.26 * k, .08 * k)], mat, 9),
                turned(p, [(-.30 * k, .06 * k), (-.29 * k, .10 * k), (-.24 * k, .10 * k), (-.23 * k, .06 * k)], TIM, 9), turned(p, [(.23 * k, .06 * k), (.24 * k, .10 * k), (.29 * k, .10 * k), (.30 * k, .06 * k)], TIM, 9),
                sg_sweep(nm(), [p + V((0, 0, .28 * k)), p + V((0, 0, .28 * k + drop))], .042 if SG_LOW else .016, TIM, 5)]

    def eaves(hw0, z0, hw1, z1, tip=False, lift=.26):
        """Four falls of tile from the eave (half width hw0 at z0) up to a wall (hw1 at z1) or to a point, corners lifted, a rib down each."""
        nq = 4 if SG_LOW else 8
        ts = (0, .4, 1) if SG_LOW else (0, .2, .45, .72, 1)
        rows = [[side(k, (-1 + 2 * q / nq) * (hw0 + (hw1 - hw0) * t), hw0 + (hw1 - hw0) * t, z0 + (z1 - z0) * t ** 1.3 + lift * abs(-1 + 2 * q / nq) ** 4 * (1 - t) ** 3 + (0 if q % 2 or SG_LOW else .04 * (1 - t))) for k in range(4) for q in range(nq)] for t in ts]
        n = 4 * nq
        under = [[V((p.x * k_2, p.y * k_2, p.z - dz)) for p in rows[0]] for k_2, dz in ((.99, .15),)] + [[V((p.x * hw1 / hw0 * .98, p.y * hw1 / hw0 * .98, z0 + .10)) for p in rows[0]]]
        o = [sg_solid(sg_grid(nm(), [under[1], under[0]] + rows, lambda r, c: TIM if r < 2 else TILE if c % 2 else "cloth_navy", closed=True, hint=None))]
        for k in range(4):
            o += [sg_sweep(nm(), [r[k * nq] + V((0, 0, .03)) for r in rows], [.11, .095, .085, .08, .075][:len(rows)], TRIM, 6), sg_ball(nm(), rows[0][k * nq] + V((0, 0, .05)), .13, TRIM, 7, 5)]
        return o

    if "wall" in want:
        o = [loft([(-.6, 2.0, .80), (.86, 2.0, .74), (.92, 2.0, .625), (2.12, 2.0, .57), (2.20, 2.0, .54)], lambda r, c: GRIT if r == 1 else SLATE)]
        rr = __import__("random").Random(8)
        for j, (z, y0, h_) in enumerate(((.18, .762, .28), (.66, .748, .17), (1.22, .606, .25), (1.78, .580, .25))):
            x = -2.0 - (.5 if j % 2 else .1)
            while x < 1.9:
                w = rr.choice((.80, 1.0, 1.2))
                a, b = max(x + .03, -1.99), min(x + w - .03, 1.99)
                if b - a > .3 and rr.random() < .62:
                    for s in (1, -1):
                        o.append(beam([(a, s * y0, z), (b, s * y0, z)], .055, h_, GRIT if rr.random() < .45 else SLATE, bev=.045))
                x += w
        o.append(beam([(-2.0, 0, 3.5), (2.0, 0, 3.5)], .44, 1.32, WALL, bev=0))
        for s in (1, -1):
            for x in (-1.35, 0, 1.35):
                o.append(beam([(x, s * .46, 2.2), (x, s * .46, 4.78)], .12, .06, TIM, up=UY, cut=False))
                for z in (2.32, 4.62):
                    o.append(sg_ball(nm(), V((x, s * .55, z)), .06, BRASS, 7, 4, (1, .6, 1)))
            for z in (2.32, 4.62):
                o.append(beam([(-2.0, s * .48, z), (2.0, s * .48, z)], .06, .12, TRIM, cut=False))
            for x in (-.675, .675):  # loopholes, iron rimmed
                o += [beam([(x, s * .445, 3.02), (x, s * .445, 3.98)], .20, .035, TIM, up=UY), beam([(x, s * .475, 3.10), (x, s * .475, 3.90)], .12, .025, INK, up=UY)]
        o += sg_gable_roof(nm(), 4.0, .92, 4.80, .55, .40, TILE, TIM, TRIM, step=.8, lift=0, ends=0, thick=.12)[:3 if SG_LOW else 2]
        sg_plain("keep_bastion", o)
        sg_ruins("keep_bastion", o, 4.8, GRIT, [(SLATE, .30, .22, .17), (GRIT, .26, .20, .15), (WALL, .28, .24, .05), (TIM, .50, .08, .06), (TILE, .22, .20, .035)], rubble=(5, 9, 13))

    if "gate" in want:
        o = []
        for s in (1, -1):
            x = s * 1.7
            o += [loft([(-.6, .46, .76), (3.50, .375, .65), (3.58, .43, .71), (3.74, .43, .71), (3.76, .30, .50), (5.5, .28, .46)], lambda r, c: SLATE if r == 0 else GRIT if r < 3 else TIM, x)]
            for z, m in ((.35, GRIT), (1.55, SLATE), (2.75, GRIT)):
                for sy in (1, -1):
                    yy = sy * (.76 - .0268 * (z + .6) + .0)
                    o.append(beam([(x - .37, yy, z), (x + .37, yy, z)], .05, .30, m, bev=.045))
            for z in (1.0, 2.2, 3.3):
                q = .46 - .0207 * (z + .6)
                o.append(loft([(z - .09, q + .05, q + .35), (z + .09, q + .05, q + .35)], TRIM, x))
                for u in (-.22, .22):
                    o.append(sg_ball(nm(), V((x + u, -(q + .36), z)), .05, BRASS, 7, 4, (1, .6, 1)))
        for y in (-.42, .42):
            o.append(beam([(-2.35, y, 3.98), (2.35, y, 3.98)], .13, .19, TIM, bev=.05))
        o.append(beam([(-1.78, 0, 4.62), (1.78, 0, 4.62)], .36, .62, WALL, bev=0))
        for s in (1, -1):
            for x in (-1.05, 1.05):
                o.append(beam([(x, s * .38, 4.1), (x, s * .38, 5.2)], .08, .05, TIM, up=UY, cut=False))
            o.append(beam([(0, s * .385, 4.27), (0, s * .385, 4.97)], .36, .055, TRIM, up=UY, bev=.05, cut=False))  # the plate the clan's crest hangs on
        for x in (-.72, .72):
            o += lantern((x, 0, 3.12), 1.05, RED, .28)
        # the lower roof is a skirt of tile front and back, the upper a gable with raised ends
        for s in (1, -1):
            xs = [-2.62, -1.9, 0, 1.9, 2.62]
            rows = [[V((x, s * y, z + .16 * abs(x / 2.62) ** 4 * k)) for y, z, k in ((.44, 5.02, .3), (.95, 4.66, .6), (1.42, 4.44, 1), (1.40, 4.31, 1), (.44, 4.80, .3))] for x in xs]
            n = 9
            rows = [[r0.lerp(r1, (u - x0) / (x1 - x0)) for r0, r1 in zip(rows[i], rows[i + 1])] for u in [-2.62 + 5.24 * q / n + e for q in range(n + 1) for e in ((-.05, .05) if 0 < q < n else (0,))] for i, (x0, x1) in [next((i, (xs[i], xs[i + 1])) for i in range(4) if u <= xs[i + 1] + 1e-6)]]
            o.append(sg_solid(sg_grid(nm(), rows, lambda r, c: TIM if c in (2, 3) else TRIM if c == 4 else "cloth_navy" if r % 2 else TILE, closed=True, hint=None)))
            for e in (1, -1):
                o += [sg_sweep(nm(), [V((e * 2.60, s * .44, 5.10)), V((e * 2.60, s * .95, 4.77)), V((e * 2.60, s * 1.44, 4.66))], [.08, .09, .10], TRIM, 6), sg_ball(nm(), V((e * 2.60, s * 1.46, 4.68)), .13, TRIM, 7, 5)]
        o += sg_gable_roof(nm(), 4.9, 1.3, 5.52, 1.15, .62, TILE, TIM, TRIM, step=.55, lift=.30, ends=.45, thick=.14)
        for s in (1, -1):  # gold fish-tail finials
            o.append(sg_sweep(nm(), [V((s * 2.55, 0, 6.80)), V((s * 2.66, 0, 7.02)), V((s * 2.56, 0, 7.26)), V((s * 2.40, 0, 7.42))], [.11, .12, .09, .02], BRASS, 7))
        sg_plain("keep_gate", o)
        sg_ruins("keep_gate", o, 5.6, GRIT, [(GRIT, .28, .22, .17), (TILE, .22, .20, .035), (TIM, .55, .10, .08), (TILE, .20, .18, .035)], gate=True, rubble=(5, 8, 13))

    if "tower" in want:
        def storey(w, z0, h_, name, hollow=False):
            q = w / 2
            o = [loft([(z0, q - .02, q - .02), (z0 + h_, q - .02, q - .02)], WALL)] if not hollow else []
            for k in range(4 if hollow else 0):  # four thin walls in lengths, for a storey that is broken open
                for i in range(6):
                    u = -q + 2 * q * (i + .5) / 6
                    o.append(beam([side(k, u, q - .09, z0), side(k, u, q - .09, z0 + h_)], q / 6, .07, WALL, up=side(k, 0, 1, 0), bev=0))
            for k in range(4):
                for z in (z0 + .12, z0 + h_ - .14):
                    o.append(beam([side(k, -q - .10, q + .03, z), side(k, q + .10, q + .03, z)], .07, .13, TIM, cut=False))
                for e in (-.5, -.17, .17):
                    o.append(beam([side(k, e * (w - .1), q + .02, z0), side(k, e * (w - .1), q + .02, z0 + h_)], .11, .08, TIM, up=side(k, 0, 1, 0), cut=False))
                for e in (-.335, .335):
                    zz, hw, hh = z0 + h_ * .5 + .15, w * .085, h_ * .17
                    o.append(beam([side(k, e * w, q + .03, zz - hh), side(k, e * w, q + .03, zz + hh)], hw, .03, GLOW, up=side(k, 0, 1, 0)))
                    for u in (-hw / 3, hw / 3):
                        o.append(beam([side(k, e * w + u, q + .065, zz - hh), side(k, e * w + u, q + .065, zz + hh)], .020, .02, TIM, up=side(k, 0, 1, 0)))
                    o.append(beam([side(k, e * w - hw, q + .065, zz), side(k, e * w + hw, q + .065, zz)], .02, .020, TIM))
                    for z, t in ((zz - hh - .04, .06), (zz + hh + .04, .05)):
                        o.append(beam([side(k, e * w - hw - .08, q + .06, z), side(k, e * w + hw + .08, q + .06, z)], .07, t, TIM))
            return o
        # stage 1: four stone and timber legs with their cords, and the floor
        o = []
        for sx in (1, -1):
            for sy in (1, -1):
                x, y = sx * 2.35, sy * 2.35
                p = [(-.6, .52), (.80, .43), (.84, .47), (.95, .45), (.98, .30)]
                o.append(sg_solid(sg_grid(nm(), [[V((x + a * r, y + b * r, z)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, r in p], lambda r, c: SLATE if r == 0 else GRIT, closed=True, hint=None)))
                o += [beam([(x, y, .9), (x, y, 3.85)], .21, .21, WOOD, up=UY, bev=.05, cut=False)] + cord(x, y, 3.0, .250)
                for a, b in ((-sx, 0), (0, -sy)):  # curved braces under the floor
                    o.append(beam([(x + a * .16, y + b * .16, 2.75), (x + a * .42, y + b * .42, 3.38), (x + a * 1.0, y + b * 1.0, 3.80)], .10, .10, DARK, up=V((-b, a, 0))))
        for k in range(4):
            o.append(beam([side(k, -2.98, 2.74, 3.97), side(k, 2.98, 2.74, 3.97)], .13, .19, TIM, bev=.04))
            for u in (-2.0, -1.0, 0, 1.0, 2.0):
                o.append(beam([side(k, u, 2.6, 3.92), side(k, u, 3.04, 3.92)], .09, .10, DARK))
        for i in range(7):
            o.append(beam([(-2.72, -2.34 + .78 * i, 4.0), (2.72, -2.34 + .78 * i, 4.0)], .37, .085, WOOD))
        sg_plain("keep_tower_1", o)
        rnd = __import__("random").Random(12)
        bits = [(WOOD, .75, .15, .14), (TILE, .26, .24, .035), (TIM, .60, .10, .08), (GRIT, .28, .24, .18), (WALL, .34, .30, .05)]
        sg_plain("keep_tower_down", sg_break(o, lambda x: .80 + .22 * sin(3 * x), GRIT, rnd) + sg_rubble("ktd", rnd, 22, bits, x=2.7, y=(1.35, 2.9), size=1.1))
        # torn edges for a keep that is not whole: lay break_n over stages 1 to n
        lo_ = storey(5.2, 4.1, 2.7, "lb", True)
        o1 = sg_break(lo_, lambda x: 4.80 + .34 * sin(1.9 * x) + .16 * sin(7 * x), GRIT, rnd, chunk=.7, lean=.9)
        up_ = [p for p in sg_rubble("kb", rnd, 7, bits, x=1.9, y=(.2, 1.7))]
        for p in up_:
            for v_ in p.data.vertices:
                v_.co.z += 4.08
        sg_plain("keep_tower_break_1", o1 + up_)
        o2 = [beam([(-2.55, -2.2 + .88 * i, 6.84), (2.55, -2.2 + .88 * i, 6.84)], .41, .06, WOOD) for i in range(6)]
        o2 = sg_break(o2, lambda x: 9 if abs(x) < 2.0 + .4 * rnd.random() else 0, ROPE, rnd, chunk=.5)
        o2 += sg_break(storey(3.6, 6.88, 2.3, "ub", True), lambda x: 7.50 + .34 * sin(2.6 * x) + .14 * sin(8 * x), GRIT, rnd, chunk=.7, lean=.9)
        for k in range(4):  # what is left of the skirt's rafters
            for u in (-2.2, -.9, .6, 2.0):
                e = rnd.uniform(.35, .85)
                o2.append(beam([side(k, u, 2.5, 6.92), side(k, u, 2.5 + e, 6.92 - .28 * e)], .07, .07, DARK))
        sg_plain("keep_tower_break_2", o2)
        o3 = [beam([side(k, -1.86, 1.80, 9.62), side(k, 1.86, 1.80, 9.62)], .10, .10, TIM) for k in range(4)]
        for k in range(4):  # the crown's bare rafters
            for u in (-1.2, 0, 1.2):
                e = rnd.uniform(.35, .95)
                o3.append(beam([side(k, u * 1.25, 2.35, 9.48), side(k, u * (1 - .8 * e) + u * .25, 1.8 * (1 - e) + .1, 9.70 + 1.35 * e)], .07, .07, DARK))
        o3.append(beam([(0, 0, 9.0), (.05, 0, 10.75)], .13, .13, WOOD, up=UY))
        sg_plain("keep_tower_break_3", o3)
        # stage 2: the lower storey; stage 3: its skirt of tile and the upper storey; stage 4: the crown
        sg_plain("keep_tower_2", storey(5.2, 4.1, 2.7, "lo"))
        sg_plain("keep_tower_3", eaves(3.35, 6.62, 1.80, 7.72, lift=.34) + storey(3.6, 7.3, 2.3, "up"))
        o = eaves(2.62, 9.42, .10, 11.45, lift=.36)
        o.append(turned((0, 0, 11.36), [(-.06, .22), (.08, .24), (.16, .13), (.30, .20), (.46, .15), (.60, .10), (.74, .01)], BRASS, 10))
        for k in (0, 2):  # little gables front and back break the long falls
            c = side(k, 0, 1, 0)
            f = lambda u, v, z: V((side(k, u, v, z)))
            tri = [(-.78, 9.92), (.78, 9.92), (0, 10.62)]
            o.append(sg_solid(sg_grid(nm(), [[f(u, v, z) for u, z in tri] for v in (.85, 1.98)], WALL, closed=True, hint=None)))
            for s in (1, -1):
                o.append(beam([f(s * 1.02, 1.48, 9.80), f(s * .46, 1.48, 10.28), f(0, 1.48, 10.74)], .72, .07, TILE, up=V((s * .6, 0, .8)), bev=0))
                o.append(beam([f(s * 1.06, 2.16, 9.78), f(s * .46, 2.16, 10.27), f(0, 2.16, 10.76)], .07, .11, TRIM, up=V((s * .6, 0, .8))))
            o.append(beam([f(0, .7, 10.80), f(0, 2.26, 10.80)], .09, .09, TRIM))
            o.append(sg_ball(nm(), f(0, 2.06, 10.12), .15, BRASS, 10, 6, (1, 1, 1)))
        for k in range(4):
            o += lantern(side(k, 2.30, 2.30, 9.02) if k % 2 == 0 else side(k, 2.30, 2.30, 9.02), .95, RED, .16)
        sg_plain("keep_tower_4", o)
        # the clan's hanging, a part of its own: middle of the cloth's top edge at the origin
        rows = [[V((x, .03 * sin(5 * x + 2 * t) + e, -2.2 * t + (.14 * abs(x) / .65 if t == 1 else 0))) for e, xs in ((-.016, (-.65, -.33, 0, .33, .65)), (.016, (.65, .33, 0, -.33, -.65))) for x in xs] for t in (0, .04, .08, .5, .92, .96, 1)]
        sg_plain("keep_hanging", [sg_solid(sg_grid(nm(), rows, lambda r, c: BRASS if r in (1, 4) else RED, closed=True, hint=None)), beam([(-.78, 0, .02), (.78, 0, .02)], .05, .05, TIM)])


_oni_keep()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
