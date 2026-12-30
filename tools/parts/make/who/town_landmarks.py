"""Ballusbag's one-off buildings (batch 12): the church, the two canal warehouses and the town keep.
Metres, front to -y here (+Z in the file). Footprints and heights are those of TOWN_BLOCKS, TOWN_ROOFS and _add_town."""


def _oni_landmarks():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    import random as _r
    want = os.environ.get("SG_SETS", "church,ware,keep").split(",")
    sg_paint({"cloth_bone": "CFC8B8", "robe_charcoal": "322F3C", "cloth_slate": "46527A", "iron_black": "2C3148", "iron_grey": "8F919A", "iron_dark": "686D7E", "leather": "6E5440",
              "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "bone_ivory": "A08457", "verdigris": "43654C", "cloth_navy": "3A4568", "shadow": "17181D"})
    N = sg_builder("lm")
    House, beam, turned, ball, lantern, nm = N.House, N.beam, N.turned, N.ball, N.lantern, N.nm
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, RED, GLOW, BRASS, ROPE, PINE, INDIGO, INK = N.WALL, N.TIM, N.TILE, N.TRIM, N.GRIT, N.SLATE, N.WOOD, N.RED, N.GLOW, N.BRASS, N.ROPE, N.PINE, N.INDIGO, N.INK
    UY = V((0, 1, 0))

    def quoins(h, faces, z0, z1, step=.50):
        step *= 1.6 if SG_LOW else 1
        for f in faces:
            q = h.half(f)
            for i in range(int((z1 - z0) / step)):
                z = z0 + step * (i + .5)
                for s in (1, -1):
                    w = .26 if (i + f) % 2 else .42
                    h.o.append(beam([h.at(f, s * (q - w), z, .025), h.at(f, s * q, z, .025)], .05, step * .42, GRIT, bev=.03))

    def proud(h, faces, zs, n, seed):
        rr = _r.Random(seed)
        n = n // 2 if SG_LOW else n
        for f in faces:
            for _ in range(n):
                u, z, w = rr.uniform(-.8, .8) * (h.half(f) - .5), rr.choice(zs), rr.choice((.26, .36, .44))
                h.o.append(beam([h.at(f, u - w, z), h.at(f, u + w, z)], .05, .17, GRIT, bev=.03))

    def course(h, z, t=.09, out=.05, mat=GRIT, faces=range(4)):
        for f in faces:
            h.o.append(beam([h.at(f, -h.half(f) - out, z, out - .06), h.at(f, h.half(f) + out, z, out - .06)], .08, t, mat, bev=.025))

    def foot(h, z, t, mat=GRIT, out=.16):
        """A stone foot from the box's bottom to z."""
        h.o.append(beam([(h.x0 - h.w / 2 - out, h.y0, (h.z0 + z) / 2), (h.x0 + h.w / 2 + out, h.y0, (h.z0 + z) / 2)], h.d / 2 + out, (z - h.z0) / 2, mat, bev=.05))

    def hip(x, y, w, z0, rise, r1=.10, lift=.32, nq=6):
        """A tiled roof of four sides: eaves w wide with their underside about z0, closing to r1 (half width) at z0 + rise."""
        side = lambda k, u, v, z: V((x, y, 0)) + V([(u, -v, z), (v, u, z), (-u, v, z), (-v, -u, z)][k])
        nq = 4 if SG_LOW else nq
        ts = (0, .45, 1) if SG_LOW else (0, .22, .48, .75, 1)
        W = w / 2
        rows = []
        for t in ts:
            r = W + (r1 - W) * t
            rows.append([side(k, (-1 + 2 * q / nq) * r, r, z0 + .10 + (rise - .10) * t ** 1.25 + lift * abs(-1 + 2 * q / nq) ** 4 * (1 - t) ** 3 + (0 if q % 2 or SG_LOW else .035 * (1 - t))) for k in range(4) for q in range(nq)])
        c = V((x, y, 0))
        under = [[V((x + (p.x - x) * .5, y + (p.y - y) * .5, z0 + .12)) for p in rows[0]], [V((x + (p.x - x) * .985, y + (p.y - y) * .985, p.z - .16)) for p in rows[0]]]
        o = [sg_solid(sg_grid(nm(), under + rows, lambda r, c_: TIM if r < 2 else TILE if c_ % 2 else INDIGO, closed=True, hint=None))]
        for k in range(4):
            o += [sg_sweep(nm(), [r[k * nq] + V((0, 0, .03)) for r in rows], [.12, .11, .10, .095, .09][:len(rows)], TRIM, 6), ball(rows[0][k * nq] + V((0, 0, .05)), .14, TRIM, 7, 5)]
        return o

    def finial(x, y, z, k=1.0):
        return turned((x, y, z), [(-.10 * k, .22 * k), (.06 * k, .24 * k), (.14 * k, .11 * k), (.28 * k, .18 * k), (.44 * k, .12 * k), (.62 * k, .01)], BRASS, 9)

    def frame(h, a, b, bays, rails):
        """Dark timber on a plaster storey: corner and bay posts, rails."""
        for f in range(4):
            q = h.half(f)
            for i in range(bays):
                h.post(f, -q + .08 + (2 * q - .16) * i / bays, a, b)
            for z, t in rails:
                h.rail(f, z, t)

    def lancet(h, f, u, z, w, t):
        """A tall lit window with a pointed stone head."""
        h.window(f, u, z, w, t, 2, 3, GRIT)
        top = z + t / 2
        h.o.append(beam([h.at(f, u - w / 2 - .12, top + .02, .04), h.at(f, u, top + .40, .04), h.at(f, u + w / 2 + .12, top + .02, .04)], .10, .10, GRIT, bev=.02))
        for s in (1, -1):
            h.o.append(beam([h.at(f, u + s * (w / 2 + .14), z - t / 2, .02), h.at(f, u + s * (w / 2 + .14), top + .06, .02)], .08, .07, GRIT, up=h.out(f), bev=.02))

    def leaves(h, f, u, w, z0, z1, mat):
        """A pair of plank doors with straps and rings."""
        for s in (1, -1):
            h.o.append(beam([h.at(f, u + s * w / 4, z0, .07), h.at(f, u + s * w / 4, z1, .07)], w / 4 - .02, .035, mat, up=h.out(f), bev=.01))
            for z in (z0 + .16 * (z1 - z0), z0 + .84 * (z1 - z0)):
                h.o.append(beam([h.at(f, u + s * .06, z, .115), h.at(f, u + s * (w / 2 - .04), z, .115)], .02, .07, TRIM))
            h.o.append(ball(h.at(f, u + s * .16, z0 + .48 * (z1 - z0), .13), .075, BRASS, 8, 5))

    def hanging(h, f, u, w, z1, L, mat, out=.10):
        """A long cloth on a bar, with a pale crest."""
        p = lambda z, o_: h.at(f, u, z, out + o_)
        h.o += [beam([p(z1, 0), p(z1 - L * .5, .07), p(z1 - L, .02)], w / 2, .022, mat, up=h.out(f), bev=0), beam([h.at(f, u - w / 2 - .14, z1 + .02, out), h.at(f, u + w / 2 + .14, z1 + .02, out)], .06, .06, TIM)]
        q = h.at(f, u, z1 - L * .30, out + .075)
        d = h.out(f)
        h.o.append(beam([q - d * .03, q + d * .02], w * .24, w * .24, WALL, up=(0, 0, 1), bev=w * .10))

    if "church" in want:
        # origin: the middle of the nave on the ground; the tower stands on -x, the chancel on +x
        t = House(4.4, 4.4, 8.7, -.6, 0, -6.2)
        t.walls(SLATE); foot(t, .55, 0)
        quoins(t, range(4), .7, 8.4, .55); proud(t, (0, 2, 3), (1.6, 2.7, 4.4, 5.5, 7.1), 5, 3)
        course(t, 4.95); course(t, 8.62, .13, .10)
        t.door(3, 0, 1.4, 2.5, .0); leaves(t, 3, 0, 1.4, .02, 2.48, RED)
        t.o.append(beam([t.at(3, -.9, -.02, .30), t.at(3, .9, -.02, .30)], .34, .12, GRIT, bev=.03))
        for s in (1, -1):
            t.o += lantern(t.at(3, s * 1.32, 2.25, .32), .9, GLOW, .12) + [beam([t.at(3, s * 1.32, 2.62, -.02), t.at(3, s * 1.32, 2.62, .42)], .05, .05, TIM)]
        rope = [t.at(3, u, 3.02 - .20 * (1 - (u / 1.15) ** 2), .16) for u in (-1.15, -.6, 0, .6, 1.15)]
        t.o.append(sg_sweep(nm(), rope, [.06, .10, .12, .10, .06], ROPE, 7))
        for f in (0, 2, 3):
            t.window(f, 0, 6.55, .62, 1.5, 2, 3, GRIT)
        # the open bell loft
        b = House(4.1, 4.1, 12.45, 8.7, 0, -6.2)
        b.o.append(beam([(-8.25, 0, 8.80), (-4.15, 0, 8.80)], 2.05, .10, WOOD, bev=.02))
        for sx in (1, -1):
            for sy in (1, -1):
                b.o.append(beam([(-6.2 + sx * 1.86, sy * 1.86, 8.75), (-6.2 + sx * 1.86, sy * 1.86, 12.6)], .16, .16, TIM, up=UY, bev=.03))
        for f in range(4):
            for z, k in ((9.72, .07), (9.28, .05), (12.30, .15)):
                b.rail(f, z, k, -.19)
            for u in (-1.2, -.6, 0, .6, 1.2):
                b.o.append(beam([b.at(f, u, 8.85, -.19), b.at(f, u, 9.70, -.19)], .05, .04, RED, up=b.out(f)))
            for s in (1, -1):
                b.o.append(beam([b.at(f, s * 1.80, 11.45, -.19), b.at(f, s * 1.05, 12.22, -.19)], .06, .08, TIM))
        c = (-6.2, 0, 0)
        b.o += [beam([(-8.0, 0, 12.32), (-4.4, 0, 12.32)], .12, .13, WOOD), turned(c, [(10.05, .72), (10.18, .74), (10.34, .66), (11.30, .54), (11.62, .36), (11.72, .10)], BRASS, 12), turned(c, [(10.62, .60), (10.66, .665), (10.76, .655), (10.80, .60)], TRIM, 12), sg_sweep(nm(), [V((-6.2, 0, 11.68)), V((-6.2, 0, 12.3))], .06, TRIM, 6), turned(c, [(9.86, .10), (9.94, .13), (10.12, .06)], TRIM, 8)]
        b.o += hip(-6.2, 0, 6.0, 12.45, 3.1) + [finial(-6.2, 0, 15.5, 1.3)]
        n = House(8.0, 6.5, 5.7, -.6)
        n.walls(SLATE); foot(n, .55, 0)
        course(n, 1.45, .08, .05, GRIT, (0, 2)); proud(n, (0, 2), (.95, 4.9, 5.2), 6, 8)
        for f in (0, 2):
            for u in (-2.5, 0, 2.5):
                lancet(n, f, u, 2.95, .95, 2.2)
            for u in (-3.78, -1.25, 1.25, 3.78):  # stepped buttresses
                n.o += [beam([n.at(f, u, -.6, .20), n.at(f, u, 3.1, .20)], .24, .26, SLATE, up=n.out(f), bev=.03), beam([n.at(f, u, 2.95, .27), n.at(f, u, 3.35, .02)], .29, .09, GRIT, up=n.out(f), bev=.02), beam([n.at(f, u, 3.1, .06), n.at(f, u, 5.0, .06)], .19, .15, SLATE, up=n.out(f), bev=.03)]
        n.roof(3.0, .55, SLATE, ends=.12, lift=.10)
        e = House(3.4, 5.0, 4.7, -.6, 0, 5.7)
        e.walls(SLATE); foot(e, .55, 0)
        quoins(e, (1,), .7, 4.5, .50); proud(e, (0, 1, 2), (1.1, 3.9), 3, 5)
        lancet(e, 1, 0, 2.70, 1.35, 2.2)
        for f in (0, 2):
            lancet(e, f, .15 if f == 0 else -.15, 2.55, .75, 1.7)
        e.roof(2.3, .48, SLATE, ends=.30, lift=.10)
        sg_plain("town_church", t.o + b.o + n.o + e.o)

    if "ware" in want:
        # origin: the middle on the wharf's ground (world height 0.9), the quay side to the front: turn it half round in the game
        for name, w, eave, du, seed in (("town_warehouse_1", 9.0, 6.1, 2.0, 2), ("town_warehouse_2", 7.0, 6.9, 0.0, 6)):
            h = House(w, 7.0, eave, -.6)
            h.walls(WALL); foot(h, .42, 0, SLATE, .14)
            lowz = 3.35
            for f in range(4):  # dark boards below, plaster above
                q = h.half(f)
                h.o.append(beam([h.at(f, -q, (lowz + .3) / 2, .02), h.at(f, q, (lowz + .3) / 2, .02)], .05, (lowz - .3) / 2, TIM, bev=0))
                m = int(2 * q / .75)
                for i in range(m + 1):
                    u = -q + 2 * q * i / m
                    if not (f == 0 and abs(u - du) < 1.1):
                        h.o.append(beam([h.at(f, u, .40, .09), h.at(f, u, lowz, .09)], .055, .035, TRIM, up=h.out(f)))
                h.rail(f, lowz + .02, .10, .07, WOOD); h.rail(f, eave - .10, .12)
                for u in (-q + .1, q - .1):
                    h.post(f, u, lowz, eave, .12)
            h.door(0, du, 2.0, 2.95, .02); leaves(h, 0, du, 2.0, .04, 2.95, WOOD)
            h.o.append(beam([h.at(0, du - 1.3, 3.30, .30), h.at(0, du + 1.3, 3.30, .30)], .42, .07, TIM, up=(0, -.35, 1), bev=.02))
            lz = eave - 1.6  # the loft's loading door and its hoist
            h.door(0, du, 1.6, 1.7, lz - .85); leaves(h, 0, du, 1.6, lz - .83, lz + .84, RED)
            tip = h.at(0, du, eave - .30, 1.35)
            h.o += [beam([h.at(0, du, eave - .30, -.6), tip], .11, .13, WOOD), beam([h.at(0, du, eave - 1.05, .06), h.at(0, du, eave - .40, .85)], .07, .07, TIM), sg_sweep(nm(), [tip + V((0, .18, -.1)), tip + V((0, .18, -1.05))], .028, ROPE, 5),
                    turned(tip + V((0, .18, -.24)), [(-.14, .05), (-.10, .14), (.10, .14), (.14, .05)], TRIM, 9)]
            b0 = tip + V((0, .18, -1.32))
            h.o += [beam([b0 - V((.36, 0, 0)), b0 + V((.36, 0, 0))], .28, .28, ROPE, bev=.10)] + [beam([b0 + V((s * .18 - .03, 0, 0)), b0 + V((s * .18 + .03, 0, 0))], .295, .295, WOOD, bev=.10) for s in (1, -1)]
            for u in ([-2.6] if w > 8 else [-2.35, 2.35]):
                h.window(0, u, eave - 1.5, 1.1, .85, 4, 1)
            if w > 8:  # the house's mark on the plaster
                q = h.at(0, -.35, eave - 1.45, .0)
                h.o += [turned((0, 0, 0), [(0, .01)] * 2, INK, 4)][:0] + [beam([q, q + V((0, -.05, 0))], .46, .46, INK, up=(0, 0, 1), bev=.19), beam([q, q + V((0, -.075, 0))], .33, .33, WALL, up=(0, 0, 1), bev=.14), beam([q + V((-.26, -.08, 0)), q + V((.26, -.08, 0))], .03, .06, INK)]
            for f in (1, 3):
                for u in (-1.6, 1.6):
                    h.window(f, u, eave - 1.45, 1.0, .85, 4, 1)
            for u in (-w * .25, w * .25):
                h.window(2, u, eave - 1.5, 1.0, .85, 4, 1)
            h.o += lantern(h.at(0, du - 1.42, 2.20, .34), .95, GLOW, .20) + [beam([h.at(0, du - 1.42, 2.68, 0), h.at(0, du - 1.42, 2.68, .44)], .05, .05, TIM)]
            h.roof(2.6, .50, WALL, ends=.30, lift=.10)
            sg_plain(name, h.o)

    if "keep" in want:
        # origin: the middle, y 0 at `ky` (half a metre under the ground)
        k = House(11.0, 11.0, 8.0, 0)
        k.walls(SLATE); foot(k, 1.0, 0, GRIT, .20)
        for f in range(4):  # between the corner towers only
            for z, t in ((7.15, .15), (4.55, .08)):
                k.o.append(beam([k.at(f, -4.1, z, .01), k.at(f, 4.1, z, .01)], .10, t, GRIT, bev=.03))
            k.o.append(beam([k.at(f, -4.1, 8.40, -.30), k.at(f, 4.1, 8.40, -.30)], .26, .46, WALL, bev=0))
            k.o.append(beam([k.at(f, -4.1, 8.12, -.02), k.at(f, 4.1, 8.12, -.02)], .05, .08, TIM))
            for sl in (1, -1):  # the parapet's little roof
                k.o.append(beam([k.at(f, -4.1, 8.98, -.30 + sl * .24), k.at(f, 4.1, 8.98, -.30 + sl * .24)], .34, .05, TILE, up=k.out(f) * sl * .5 + V((0, 0, 1)), bev=0))
            k.o.append(beam([k.at(f, -4.1, 9.15, -.30), k.at(f, 4.1, 9.15, -.30)], .11, .09, TRIM, bev=.03))
            for u in (-3.2, -1.6, 0, 1.6, 3.2):
                k.o.append(beam([k.at(f, u, 8.26, -.03), k.at(f, u, 8.62, -.03)], .10, .02, INK, up=k.out(f)))
        proud(k, range(4), (1.5, 2.3, 3.1, 3.9, 5.3, 6.1), 9, 12)
        k.door(0, 0, 2.2, 3.15, .5); leaves(k, 0, 0, 2.2, .52, 3.64, WOOD)
        for s in (1, -1):
            k.o += [beam([k.at(0, s * 1.45, .5, .10), k.at(0, s * 1.45, 4.0, .10)], .24, .22, GRIT, up=k.out(0), bev=.04)] + lantern(k.at(0, s * 1.95, 2.75, .42), 1.1, GLOW, .16) + [beam([k.at(0, s * 1.95, 3.24, 0), k.at(0, s * 1.95, 3.24, .54)], .06, .06, TIM)]
        k.o.append(beam([k.at(0, -1.9, 4.08, .16), k.at(0, 1.9, 4.08, .16)], .30, .17, GRIT, bev=.04))
        hanging(k, 0, 0, 1.6, 7.35, 2.75, RED, .22)
        for f in range(4):
            for u in ((-2.7, 2.7) if f == 0 else (-2.2, 0, 2.2)):
                k.o += [beam([k.at(f, u, 5.2, .02), k.at(f, u, 6.6, .02)], .24, .05, GRIT, up=k.out(f), bev=.02), beam([k.at(f, u, 5.35, .05), k.at(f, u, 6.45, .05)], .10, .04, INK, up=k.out(f))]
        o = k.o
        for sx in (1, -1):
            for sy in (1, -1):
                x, y = sx * 5.5, sy * 5.5
                outer = [f for f, d in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))) if d[0] * sx + d[1] * sy > 0]
                t = House(3.2, 3.2, 7.7, 0, y, x)
                t.walls(SLATE); foot(t, 1.2, 0)
                quoins(t, outer, 1.35, 7.4, .60); course(t, 7.66, .13, .10)
                proud(t, outer, (2.2, 3.4, 5.2, 6.4), 2, 7 + sx + 3 * sy)
                b = House(3.2, 3.2, 11.0, 7.8, y, x)
                b.walls(WALL); frame(b, 7.9, 10.95, 1 if SG_LOW else 3, ((7.95, .12), (10.86, .12)))
                for f in range(4):
                    if f in outer:
                        b.window(f, 0, 9.45, .72, 1.05, 2, 2)
                for f in outer:
                    t.o += [beam([t.at(f, 0, 4.6, .03), t.at(f, 0, 5.8, .03)], .09, .03, INK, up=t.out(f))] if f or sy > 0 else []
                if sy < 0:
                    hanging(t, 0, 0, 1.45, 7.05, 4.0, INDIGO)
                o += t.o + b.o + hip(x, y, 4.7, 11.0, 2.6, nq=4) + [finial(x, y, 13.55)]
        for w, a, b_, bays, wins, zc in ((6.8, 8.0, 13.2, 4, (-2.45, -.82, .82, 2.45), 11.2), (4.3, 13.6, 16.8, 3, (-1.36, 0, 1.36), 15.75)):
            s = House(w, w, b_, a)
            s.walls(WALL); frame(s, a, b_, bays, ((b_ - .16, .14), (zc - .95, .10), (zc + .85, .08)))
            for f in range(4):
                for u in wins:
                    s.window(f, u, zc, w * .145, 1.25, 2, 2)
            o += s.o
        o += hip(0, 0, 8.7, 13.0, 2.0, 2.05, .40, 8) + hip(0, 0, 6.2, 16.75, 3.25, .14, .42, 8) + [finial(0, 0, 20.0, 1.7)]
        for f in (0, 2):  # a small gable over the first roof, front and back
            s = -1 if f == 0 else 1
            for q in (1, -1):
                o.append(beam([(0, s * 3.55, 15.10), (q * .72, s * 3.62, 14.42), (q * 1.35, s * 3.68, 14.02)], .50, .06, TILE, up=(q * .7, 0, 1), bev=0))
            o += [beam([(0, s * 2.6, 15.16), (0, s * 4.12, 15.16)], .10, .10, TRIM, bev=.03), beam([(-.62, s * 3.72, 14.22), (.62, s * 3.72, 14.22)], .05, .22, WALL, bev=0), beam([(0, s * 3.76, 14.0), (0, s * 3.76, 15.0)], .07, .05, TIM, up=UY), ball((0, s * 4.12, 15.18), .17, BRASS, 8, 5)]
        sg_plain("town_keep", o)


_oni_landmarks()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
