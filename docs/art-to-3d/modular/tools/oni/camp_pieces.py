"""The clan camp (batch 12): fence, timber wall, stone wall, a gate for each, watchtower, banner and vault. Metres, true size, the edge along x,
outside to -y here (+Z in the file), feet 0.6 below the ground. Sizes are those of overworld_build.gd (CELL 4 m)."""


def _oni_camp():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    want = os.environ.get("SG_SETS", "walls,gates,props").split(",")
    sg_paint({"cloth_bone": "D8CFBC", "robe_charcoal": "343344", "cloth_slate": "46527A", "iron_black": "2C3148", "iron_grey": "8A8D98", "iron_dark": "646B80", "leather": "6E5440", "cloth_soot": "57432F",
              "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "bone_ivory": "A08457", "cloth_navy": "3A4568", "shadow": "17181D"})
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, DARK, RED, GLOW, BRASS, ROPE, INK = ("cloth_bone", "robe_charcoal", "cloth_slate", "iron_black", "iron_grey", "iron_dark", "leather", "cloth_soot", "blood_dark", "ember", "steel", "bone_ivory", "shadow")
    UY = V((0, 1, 0))
    k_ = [0]

    def nm():
        k_[0] += 1
        return f"cp{k_[0]}"

    def beam(path, w, h, mat, **k):
        a, b = (max(q) if isinstance(q, (list, tuple)) else q for q in (w, h))
        if max(a, b) < .055 or min(a, b) < .025:
            k["bev"] = 0
        elif min(a, b) < .2:
            k.setdefault("cut", False)
        return sg_beam(nm(), path, w, h, mat, **k)
    turned = lambda c, prof, mat, seg=10, **k: sg_turned(nm(), c, prof, mat, seg, **k)

    def stake(x, top, r=.215, d=.09):
        """A flat split log with a blunt cut top."""
        return beam([(x, 0, -.6), (x, 0, top - .22), (x, 0, top)], [r, r, r * .22], [d, d, d * .6], WOOD, up=UY, bev=.035, cut=False)

    def cord(x, z, r, sq=.8, n=3, y=0.0):
        """Turns of thick rope round a post, with a knot in front."""
        o = [turned((x, y, z + .072 * (i - (n - 1) / 2)), [(-.036, r - .03), (-.022, r + .022), (.022, r + .022), (.036, r - .03)], ROPE, 8, sq=sq) for i in range(n)]
        return o + [sg_ball(nm(), V((x, y - r - .03, z)), .055, ROPE, 7, 5, (1.1, .8, 1.2))]

    def cap(z, d, rise, over, w=4.0):
        """A run of tiled cap that meets the next length edge to edge."""
        return sg_gable_roof(nm(), w, d, z, rise, over, TILE, TIM, TRIM, step=.8, lift=0, ends=0, thick=.10)[:3 if SG_LOW else 2]

    def lantern(p, k=1.0, mat=GLOW, drop=.25):
        p = V(p)
        return [turned(p, [(-.26 * k, .08 * k), (-.24 * k, .13 * k), (-.12 * k, .195 * k), (.12 * k, .195 * k), (.24 * k, .13 * k), (.26 * k, .08 * k)], mat, 9),
                turned(p, [(-.30 * k, .06 * k), (-.29 * k, .10 * k), (-.24 * k, .10 * k), (-.23 * k, .06 * k)], TIM, 9), turned(p, [(.23 * k, .06 * k), (.24 * k, .10 * k), (.29 * k, .10 * k), (.30 * k, .06 * k)], TIM, 9),
                sg_sweep(nm(), [p + V((0, 0, .28 * k)), p + V((0, 0, .28 * k + drop))], .014, TIM, 5)]

    if "walls" in want:
        # camp fence: eight stakes of two heights on two rails, lashed
        o = [stake(-1.75 + .5 * i, (2.35 if i % 2 == 0 else 2.12) + (0, .03, -.03, .02)[i % 4]) for i in range(8)]
        for z in (.6, 1.7):
            for s in (1, -1):
                o.append(beam([(-2.0, s * .13, z), (2.0, s * .13, z)], .045, .075, DARK, cut=False))
            for x in (-1.25, .25, 1.75):
                for t in (45, -45):
                    d = V((sin(R(t)) * .15, 0, cos(R(t)) * .15))
                    o.append(sg_sweep(nm(), [V((x, -.165, z)) - d, V((x, -.205, z)), V((x, -.165, z)) + d], [.022, .026, .022], ROPE, 5))
        sg_plain("camp_fence", o)
        sg_ruins("camp_fence", o, 2.3, ROPE, [(WOOD, .55, .16, .09), (DARK, .45, .07, .06), (WOOD, .35, .16, .09)], rubble=(2, 4, 8))
        # timber wall: upright logs, battens both sides, a tiled cap
        o = []
        for i in range(10):
            x = -1.8 + .4 * i
            o.append(beam([(x, 0, -.6), (x, 0, 3.20)], .195, .17, WOOD, up=UY, bev=.055, cut=False))
        for x in (-1.35, 0, 1.35):
            for s in (1, -1):
                o.append(beam([(x, s * .22, -.6), (x, s * .22, 3.18)], .13, .07, TIM, up=UY, cut=False))
        for z in (.75, 2.55):
            for s in (1, -1):
                o.append(beam([(-2.0, s * .20, z), (2.0, s * .20, z)], .06, .10, DARK, cut=False))
                if s < 0:
                    o += [sg_ball(nm(), V((x, -.30, z)), .045, BRASS, 7, 4, (1, .6, 1)) for x in (-1.35, 0, 1.35)]
        o.append(beam([(-2.0, 0, 3.18), (2.0, 0, 3.18)], .30, .07, TIM, cut=False))
        o += cap(3.24, .60, .32, .22)
        sg_plain("camp_palisade", o)
        sg_ruins("camp_palisade", o, 3.2, ROPE, [(WOOD, .60, .17, .15), (TILE, .22, .20, .035), (TIM, .45, .10, .06), (WOOD, .40, .17, .15)])
        # stone wall: a battered foot of big blocks, plaster and timber above with loopholes, a tiled cap
        o = []
        prof = [(-.6, .62), (2.32, .47), (2.40, .52), (2.50, .52), (2.50, .30)]
        rows = [[V((x, -y, z)) for z, y in prof] + [V((x, y, z)) for z, y in prof[::-1]] for x in (-2.0, 2.0)]
        o.append(sg_solid(sg_grid(nm(), rows, lambda r, c: GRIT if c in (1, 2, 3, 5, 6, 7) else SLATE, closed=True, hint=None)))
        rr = __import__("random").Random(5)
        yf = lambda z: .62 - .15 * (z + .6) / 2.92
        for j, z in enumerate((.28, .92, 1.56, 2.08)):
            x = -2.0 + (.0 if j % 2 else -.45)
            while x < 1.95:
                w = rr.choice((.72, .90, 1.05))
                a, b = max(x + .03, -1.99), min(x + w - .03, 1.99)
                if b - a > .25 and rr.random() < .62:
                    for s in (1, -1):
                        o.append(beam([(a, s * yf(z), z), (b, s * yf(z), z)], .055, .20 if j == 3 else .27, GRIT if rr.random() < .45 else SLATE, bev=.045))
                x += w
        o.append(beam([(-2.0, 0, 3.24), (2.0, 0, 3.24)], .28, .76, WALL, bev=0))
        for s in (1, -1):
            for x in (-1.92, -.66, .66, 1.92):
                o.append(beam([(x, s * .29, 2.5), (x, s * .29, 3.98)], .08, .05, TIM, up=UY, cut=False))
            for z, h_ in ((2.58, .08), (3.92, .08)):
                o.append(beam([(-2.0, s * .30, z), (2.0, s * .30, z)], .05, h_, TIM, cut=False))
            for x in (-1.29, 0, 1.29):  # loopholes: tall, square, tall
                w, h_ = (.09, .22) if x else (.14, .14)
                o += [beam([(x, s * .285, 3.24 - h_ - .07), (x, s * .285, 3.24 + h_ + .07)], w + .07, .03, TIM, up=UY), beam([(x, s * .31, 3.24 - h_), (x, s * .31, 3.24 + h_)], w, .02, INK, up=UY)]
        o += cap(4.0, .70, .42, .34)
        sg_plain("camp_rampart", o)
        sg_ruins("camp_rampart", o, 4.0, GRIT, [(SLATE, .30, .22, .17), (GRIT, .26, .20, .15), (WALL, .28, .24, .05), (TIM, .50, .08, .06), (TILE, .22, .20, .035)])

    if "gates" in want:
        # camp gate, the shape of a shrine gate in raw timber
        o = []
        for s in (1, -1):
            o += [beam([(s * 1.72, 0, -.6), (s * 1.68, 0, 3.66)], [.24, .20], [.24, .20], WOOD, up=UY, bev=.06), turned((s * 1.72, 0, 0), [(-.5, .36), (.20, .36), (.32, .28)], SLATE, 10, sq=.8)] + cord(s * 1.69, 2.62, .262)
            o += lantern((s * 1.02, 0, 2.50), .85, GLOW, .26)
        o += [beam([(-2.0, 0, 3.08), (2.0, 0, 3.08)], .10, .13, WOOD), beam([(0, 0, 3.10), (0, 0, 3.66)], .13, .07, TIM, up=UY),
              beam([(-2.70, 0, 3.86), (-1.7, 0, 3.72), (0, 0, 3.68), (1.7, 0, 3.72), (2.70, 0, 3.86)], .17, .12, WOOD), beam([(-2.86, 0, 4.09), (-1.8, 0, 3.93), (0, 0, 3.88), (1.8, 0, 3.93), (2.86, 0, 4.09)], [.24, .25, .25, .25, .24], .085, TRIM)]
        sg_plain("camp_gate", o)
        sg_ruins("camp_gate", o, 3.8, ROPE, [(WOOD, .70, .13, .11), (WOOD, .45, .13, .11), (TRIM, .55, .20, .06)], gate=True, rubble=(2, 3, 6))

        def gate(name, stone):
            o = []
            h, d = (4.6, 1.0) if stone else (4.2, .7)
            for s in (1, -1):
                if stone:
                    prof = [(-.6, .43, .62), (2.6, .35, .50), (2.68, .40, .55), (2.82, .40, .55), (2.84, .30, .44)]
                    o.append(sg_solid(sg_grid(nm(), [[V((s * 1.7 + sx * w, sy * t, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w, t in prof], lambda r, c: GRIT if r else SLATE, closed=True, hint=None)))
                    for z, m in ((.35, GRIT), (1.05, SLATE), (1.75, GRIT), (2.30, SLATE)):
                        w = .43 - .025 * (z + .6)
                        o.append(beam([(s * 1.7 - w * .9, -.62 + .0375 * (z + .6), z), (s * 1.7 + w * .9, -.62 + .0375 * (z + .6), z)], .05, .26 if z < 2 else .20, m, bev=.045))
                    o.append(beam([(s * 1.7, 0, 2.8), (s * 1.7, 0, h)], .22, .30, TIM, up=UY, bev=.04, cut=False))
                else:
                    o += [beam([(s * 1.7, 0, -.6), (s * 1.7, 0, h)], .30, .30, WOOD, up=UY, bev=.07, cut=False), beam([(s * 1.7, 0, -.6), (s * 1.7, 0, .42)], .38, .38, SLATE, up=UY, bev=.06)]
                    for z in (1.35, 3.0):
                        o.append(beam([(s * 1.7, 0, z - .07), (s * 1.7, 0, z + .07)], .325, .325, TRIM, up=UY, bev=.05, cut=False))
                o += cord(s * 1.7, 2.45 if not stone else 3.25, .365 if not stone else .315, 1.0, 3)
                o.append(beam([(s * 1.7, -d * .95, h - .16), (s * 1.7, d * .95, h - .16)], .12, .12, TIM))
            o += [beam([(-2.35, 0, 3.52 if not stone else 3.76), (2.35, 0, 3.52 if not stone else 3.76)], .20, .20, TIM, bev=.05), beam([(-2.5, 0, h - .02), (2.5, 0, h - .02)], .16, .12, TIM)]
            z = (3.52 if not stone else 3.76) + .34
            for x in (-.85, .85):
                o.append(beam([(x, 0, z - .2), (x, 0, h)], .10, .10, TIM, up=UY))
            for x in (-.62, .62):
                o += lantern((x, 0, 2.86 if not stone else 3.10), .95, RED, .22)
            o += sg_gable_roof(nm(), 4.7, d + .5, h + .06, .95, .50, TILE, TIM, TRIM, step=.55, lift=.24, ends=.42, thick=.13)
            sg_plain(name, o)
            sg_ruins(name, o, h, GRIT if stone else ROPE, [(SLATE if stone else WOOD, .60, .15, .12), (TILE, .22, .20, .035), (TIM, .55, .10, .08), (TILE, .20, .18, .035)], gate=True)
        gate("camp_timbergate", False)
        gate("camp_stonegate", True)

    if "props" in want:
        # banner: pole and arm; its cloth is its own part (the clan's colour), hung clear of the pole so it can sway about its top edge
        o = [beam([(0, 0, -.5), (0, 0, 5.40)], [.095, .065], [.095, .065], WOOD, up=UY, bev=.03, cut=False), turned((0, 0, 0), [(-.4, .34), (.16, .34), (.28, .22)], SLATE, 10), beam([(-.20, 0, 5.10), (1.26, 0, 5.10)], .042, .056, TIM),
             turned((0, 0, 5.40), [(-.04, .09), (.02, .10), (.05, .07), (.13, .11), (.22, .09), (.32, .01)], BRASS, 9)] + cord(0, 5.02, .085, .3, 2)
        o += [sg_ball(nm(), V((1.28, 0, 5.10)), .07, BRASS, 8, 5)]
        sg_plain("camp_standard", o)
        rows = [[V((x, .055 * sin(4.2 * x + 2.2 * t) * (.25 + t) + e, 5.02 - 2.90 * t + (.16 * (abs(x - .56) / .5) if t == 1 else 0))) for e, xs in ((-.014, (.08, .24, .40, .56, .72, .88, 1.04)), (.014, (1.04, .88, .72, .56, .40, .24, .08))) for x in xs] for t in (0, .03, .06, .2, .4, .6, .8, .93, .96, 1)]
        cl = [sg_solid(sg_grid(nm(), rows, lambda r, c: TIM if r in (1, 7) or r > 8 else RED, closed=True, hint=None))]
        cl += [turned((x, 0, 5.08), [(-.07, .035), (-.06, .07), (.06, .07), (.07, .035)], TIM, 7) for x in (.18, .56, .94)]
        sg_plain("camp_standard_cloth", cl)
        sg_plain("camp_standard_down", sg_break(o[:2], lambda x: .75, ROPE, __import__("random").Random(2)) + [beam([(.35, -.25, .10), (4.3, -.55, .10)], .075, .075, WOOD, bev=.03), beam([(1.4, -.95, .045), (2.0, -.90, .10), (2.7, -.95, .05), (3.8, -1.0, .06)], [.46, .50, .48, .44], .02, RED), sg_ball(nm(), V((4.42, -.56, .11)), .10, BRASS, 8, 5)])

        # watchtower: four raked legs, a railed deck at 3.6, a tiled hip roof
        o = []
        for sx in (1, -1):
            for sy in (1, -1):
                o += [beam([(sx * 1.12, sy * 1.12, -.6), (sx * .95, sy * .95, 3.6), (sx * .95, sy * .95, 5.55)], .12, .12, WOOD, up=UY, bev=.035, cut=False), turned((sx * 1.10, sy * 1.10, 0), [(-.4, .27), (.18, .27), (.28, .19)], SLATE, 9)]
        side = lambda k, u, v, z: V([(u, -v, z), (v, u, z), (-u, v, z), (-v, -u, z)][k])
        for k in range(4):
            o.append(beam([side(k, -1.04, 1.03, 1.55), side(k, 1.04, 1.03, 1.55)], .07, .09, DARK))
            for s in (1, -1):
                o.append(beam([side(k, s * 1.02, 1.05 if s > 0 else 1.0, 1.60), side(k, -s * .95, 1.0 if s > 0 else .96, 3.42)], .05, .075, DARK))
            o.append(beam([side(k, -1.30, 1.16, 3.44), side(k, 1.30, 1.16, 3.44)], .09, .11, TIM))
            for z, h_ in ((4.35, .06), (4.02, .035)):
                o.append(beam([side(k, -1.22, 1.17, z), side(k, 1.22, 1.17, z)], .05, h_, TIM))
            for u in (-1.17, -.39, .39):
                o.append(beam([side(k, u, 1.17, 3.6), side(k, u, 1.17, 4.44)], .055 if u < -1 else .04, .055 if u < -1 else .04, TIM, up=UY))
            o.append(beam([side(k, -1.15, .97, 5.50), side(k, 1.15, .97, 5.50)], .08, .10, TIM))
        for i in range(5):
            o.append(beam([(-1.25, -1.0 + .5 * i, 3.58), (1.25, -1.0 + .5 * i, 3.58)], .235, .05, WOOD))
        rows = []
        for t in (0, .22, .5, .78, .94):  # the hip roof, corners lifted, tile rows by colour bands on each fall
            row = []
            for k in range(4):
                for q in range(8):
                    u = -1 + 2 * q / 8
                    r_ = 1.72 * (1 - t)
                    row.append(side(k, u * r_, r_, 5.56 + 1.32 * t ** 1.3 + .24 * abs(u) ** 4 * (1 - t) ** 3 + (.0 if q % 2 else .035 * (1 - t))))
            rows.append(row)
        o.append(sg_solid(sg_grid(nm(), rows + [[V((0, 0, 6.86))] * 32], lambda r, c: TILE if c % 2 else "cloth_navy", closed=True, hint=None)))
        o.append(sg_solid(sg_grid(nm(), [[V((p.x * .985, p.y * .985, p.z + .01)) for p in rows[0]], [V((p.x * .985, p.y * .985, p.z - .12)) for p in rows[0]], [V((p.x * .6, p.y * .6, 5.60)) for p in rows[0]], [V((0, 0, 5.70))] * 32], TIM, closed=True, hint=None)))
        for k in range(4):
            o += [sg_sweep(nm(), [rows[i][k * 8] + V((0, 0, .02)) for i in range(5)], [.085, .075, .07, .065, .06], TRIM, 6), sg_ball(nm(), rows[0][k * 8] + V((0, 0, .04)), .10, TRIM, 7, 5)]
        o.append(turned((0, 0, 6.78), [(-.04, .16), (.06, .17), (.12, .09), (.22, .13), (.34, .09), (.46, .01)], BRASS, 9))
        for s in (1, -1):  # clan cloths on the two sides, a ladder at the back
            o.append(beam([(s * 1.27, 0, 4.30), (s * 1.30, 0, 3.9), (s * 1.27, 0, 3.05)], .46, .018, RED, up=V((1, 0, 0))))
            o.append(beam([(s * .26, 1.62, -.4), (s * .26, 1.24, 4.35)], .04, .055, DARK, up=UY))
        for i in range(9):
            z = .30 + .40 * i
            o.append(beam([(-.28, 1.62 - .08 * (z + .4), z), (.28, 1.62 - .08 * (z + .4), z)], .035, .035, WOOD))
        o += lantern((0, 0, 5.02), 1.0, GLOW, .22)
        sg_plain("camp_watchtower", o)
        # hurt: its hat is gone and it has settled; broken: only the stump of the frame. The deck stands at 3.6 times what is left, as the game's does.
        rnd = __import__("random").Random(3)
        for tag, k_2, up_ in (("hurt", .84, 1.15), ("broken", .52, .05)):
            t_ = 3.62 + up_
            q = sg_break([p for p in o if min(v.co.z for v in p.data.vertices) < t_], lambda x: t_ + .28 * sin(4 * x), ROPE, rnd, chunk=9)
            drop = 3.6 * (1 - k_2)
            q = [p for p in q if max(v.co.z for v in p.data.vertices) - drop > 0]
            for p in q:
                for v_ in p.data.vertices:
                    v_.co.z -= drop
            q = sg_break(q, lambda x: 99, ROPE, rnd)
            for p in q:
                sg_slice(p, V((0, 0, -.6)), V((0, 0, -1)), WOOD)
            for sx in (1, -1):
                for sy in (1, -1):
                    q.append(turned((sx * 1.05, sy * 1.05, 0), [(-.4, .29), (.18, .29), (.28, .21)], SLATE, 9))
            sg_plain("camp_watchtower_" + tag, q + sg_rubble("wt" + tag, rnd, 6 if up_ > 1 else 9, [(WOOD, .55, .11, .10), (TILE, .22, .20, .035), (DARK, .50, .07, .06)], x=1.6, y=(1.35, 1.8)))
        q = sg_break(o, lambda x: .34 + .1 * sin(3 * x), ROPE, rnd)
        sg_plain("camp_watchtower_down", q + sg_rubble("wtd", rnd, 14, [(WOOD, .80, .11, .10), (TILE, .24, .22, .035), (DARK, .60, .07, .06), (WOOD, .50, .20, .05)], x=1.5, y=(.1, 1.5)))

        # the vault: a strongbox under a corded lid
        o = [beam([(-.82, 0, .46), (.82, 0, .46)], .47, .42, WOOD, bev=.05), beam([(-.88, 0, .06), (.88, 0, .06)], .53, .07, TIM, bev=.02), beam([(-.92, 0, .96), (.92, 0, .96)], [.56, .56], .09, TIM, bev=.035), beam([(-.84, 0, 1.08), (.84, 0, 1.08)], .44, .06, DARK, bev=.04)]
        for x in (-.55, .55):
            o.append(sg_sweep(nm(), [V((x, y, z)) for y, z in ((-.50, .04), (-.50, .82), (-.60, .88), (-.60, 1.05), (-.46, 1.16), (.46, 1.16), (.60, 1.05), (.60, .88), (.50, .82), (.50, .04))], .045, ROPE, 6, up=V((1, 0, 0)), flat=.7))
        o += [turned((0, 0, 0), [(0, .001), (.001, .15), (.03, .15), (.05, .10), (.055, .001)], BRASS, 12)]
        for v_ in o[-1].data.vertices:  # the lock plate, turned to face the front
            x, y, z = v_.co
            v_.co = V((x, -.47 - z, .56 + y))
        o.append(sg_ball(nm(), V((0, -.535, .56)), .045, RED, 8, 5, (1, .6, 1)))
        sg_plain("camp_vault", o)


_oni_camp()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
