"""Toffley, the spa village (batch 12): bath house, lantern gate, tea house, packhorse bridge, bandstand, cottage, signpost, tubs, carved stone.
Metres, true size, front to -y here (+Z in the file). Sizes are those of overworld_toff.gd."""


def _oni_village():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    want = os.environ.get("SG_SETS", "bath,tea,bridge,bandstand,cottage,small").split(",")
    sg_paint({"cloth_bone": "DDD7C8", "robe_charcoal": "343344", "cloth_slate": "46527A", "iron_black": "2C3148", "iron_grey": "8A8D98", "iron_dark": "646B80", "leather": "6E5440",
              "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "bone_ivory": "A08457", "verdigris": "43654C", "cloth_navy": "3A4568", "shadow": "17181D"})
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, RED, GLOW, BRASS, ROPE, PINE, INDIGO, INK = ("cloth_bone", "robe_charcoal", "cloth_slate", "iron_black", "iron_grey", "iron_dark", "leather", "blood_dark", "ember", "steel", "bone_ivory", "verdigris", "cloth_navy", "shadow")
    UY = V((0, 1, 0))
    k_ = [0]

    def nm():
        k_[0] += 1
        return f"vp{k_[0]}"

    def beam(path, w, h, mat, **k):
        """Small bars are plain, bigger timbers have soft long edges, and only big stones get soft ends too."""
        a, b = (max(q) if isinstance(q, (list, tuple)) else q for q in (w, h))
        if max(a, b) < .062 or min(a, b) < .03:
            k["bev"] = 0
        elif min(a, b) < .2:
            k["cut"] = False
        return sg_beam(nm(), path, w, h, mat, **k)

    turned = lambda c, prof, mat, seg=12, **k: sg_turned(nm(), c, prof, mat, seg, **k)
    ball = lambda p, r, mat, a=9, b=6, s=(1, 1, 1): sg_ball(nm(), V(p), r, mat, a, b, s)

    class House:
        """A timber-framed box w x d with walls from z0 to h; each face is drawn from the front: u to the right, z up."""

        def __init__(self, w, d, h, z0=0.0, y0=0.0, x0=0.0):
            self.w, self.d, self.h, self.z0, self.x0, self.y0, self.o = w, d, h, z0, x0, y0, []

        def at(self, f, u, z, out=0.0):
            w, d = self.w / 2 + out, self.d / 2 + out
            p = [(u, -d), (w, u), (-u, d), (-w, -u)][f]
            return V((self.x0 + p[0], self.y0 + p[1], z))

        def out(self, f):
            return V([(0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0)][f])

        def half(self, f):
            return (self.w if f % 2 == 0 else self.d) / 2

        def walls(self, mat):
            self.o.append(beam([(self.x0 - self.w / 2, self.y0, (self.z0 + self.h) / 2), (self.x0 + self.w / 2, self.y0, (self.z0 + self.h) / 2)], self.d / 2, (self.h - self.z0) / 2, mat, bev=.02))

        def rail(self, f, z, h=.09, out=.04, mat=TIM, a=None, b=None):
            q = self.half(f) + .05
            self.o.append(beam([self.at(f, -q if a is None else a, z, out), self.at(f, q if b is None else b, z, out)], .07, h, mat, bev=.018))

        def post(self, f, u, a, b, w=.10, out=.04, mat=TIM):
            self.o.append(beam([self.at(f, u, a, out), self.at(f, u, b, out)], w, .075, mat, up=self.out(f), bev=.018))

        def window(self, f, u, z, w, h, n=3, m=2, sill=TIM):
            self.o.append(beam([self.at(f, u - w / 2, z, .03), self.at(f, u + w / 2, z, .03)], .035, h / 2, GLOW, bev=.004))
            for i in range(n + 1):
                q = u - w / 2 + w * i / n
                self.o.append(beam([self.at(f, q, z - h / 2, .07), self.at(f, q, z + h / 2, .07)], .045 if i in (0, n) else .022, .035, TIM, up=self.out(f), bev=.006))
            for i in range(1, m):
                self.o.append(beam([self.at(f, u - w / 2, z - h / 2 + h * i / m, .07), self.at(f, u + w / 2, z - h / 2 + h * i / m, .07)], .03, .022, TIM, bev=.006))
            for s, k in ((1, .055), (-1, .07)):
                self.o.append(beam([self.at(f, u - w / 2 - .10, z + s * h / 2, .08), self.at(f, u + w / 2 + .10, z + s * h / 2, .08)], .07 if s > 0 else .11, k, sill if s < 0 else TIM, bev=.014))

        def door(self, f, u, w, h, z=None):
            z = self.z0 if z is None else z
            self.o.append(beam([self.at(f, u, z, .0), self.at(f, u, z + h, .0)], w / 2, .05, INK, up=self.out(f), bev=.005))
            for s in (1, -1):
                self.post(f, u + s * (w / 2 + .06), z, z + h + .06, .08, .06)
            self.o.append(beam([self.at(f, u - w / 2 - .26, z + h + .09, .07), self.at(f, u + w / 2 + .26, z + h + .09, .07)], .10, .09, TIM, bev=.02))

        def curtain(self, f, u, w, z, h, n, mats):
            for i in range(n):
                q = u - w / 2 + w * (i + .5) / n
                b = V(self.out(f)) * .02
                self.o.append(beam([self.at(f, q, z, .13), self.at(f, q, z - h * .5, .14) + b, self.at(f, q, z - h * (1 if i % 2 else .92), .13)], w / n * .46, .016, mats[i % len(mats)], up=self.out(f), bev=.006))

        def gables(self, rise, over, mat, ridge=True):
            """The two end walls up under the roof."""
            for s in (1, -1):
                x = self.x0 + s * (self.w / 2 - .10)
                ys = [self.d / 2 * q for q in (-1, -.7, -.4, -.15, 0, .15, .4, .7, 1)]
                top = [max(sg_roof_z(y, self.d, self.h, rise, over) - .10, self.h - .02) for y in ys]
                rows = [[V((x + e, self.y0 + y, self.h - .05)) for y in ys] + [V((x + e, self.y0 + y, t)) for y, t in zip(ys[::-1], top[::-1])] for e in (-.10, .10)]
                self.o.append(sg_solid(sg_grid(nm(), rows, mat, closed=True, hint=None)))
                xx = self.x0 + s * (self.w / 2 + .05)
                self.o.append(beam([(xx, self.y0, self.h), (xx, self.y0, sg_roof_z(0, self.d, self.h, rise, over) - .15)], .075, .06, TIM, up=(1, 0, 0), bev=.015))
                self.o.append(beam([(xx, self.y0 - self.d * .27, self.h + rise * .30), (xx, self.y0 + self.d * .27, self.h + rise * .30)], .06, .07, TIM, bev=.015))

        def roof(self, rise, over=.45, wall=WALL, **k):
            self.gables(rise, over, wall)
            self.o += sg_gable_roof(nm(), self.w, self.d, self.h, rise, over, TILE, TIM, TRIM, x0=self.x0, y0=self.y0, **k)

    def lantern(p, k=1.0, mat=RED, cord=.25):
        p = V(p)
        return [turned(p, [(-.26 * k, .08 * k), (-.24 * k, .13 * k), (-.12 * k, .195 * k), (.12 * k, .195 * k), (.24 * k, .13 * k), (.26 * k, .08 * k)], mat, 10),
                turned(p, [(-.30 * k, .06 * k), (-.29 * k, .10 * k), (-.24 * k, .10 * k), (-.23 * k, .06 * k)], TIM, 10), turned(p, [(.23 * k, .06 * k), (.24 * k, .10 * k), (.29 * k, .10 * k), (.30 * k, .06 * k)], TIM, 10),
                sg_sweep(nm(), [p + V((0, 0, .28 * k)), p + V((0, 0, .28 * k + cord))], .014, TIM, 5)]

    def boulders(pts, r, mat, seed=3):
        rr = __import__("random").Random(seed)
        return [ball(p, r * rr.uniform(.85, 1.15), mat, 7, 5, (rr.uniform(1.0, 1.3), rr.uniform(.8, 1.1), rr.uniform(.55, .75))) for p in pts]

    # ================================================================ Whitewell Baths, 8.4 x 5.6 m, floor at 0, its stone foot runs 3 m down into the hill
    if "bath" in want:
        h = House(8.4, 5.6, 3.5)
        h.walls(WALL)
        h.o.append(beam([(-4.45, 0, -1.44), (4.45, 0, -1.44)], 3.05, 1.56, SLATE, bev=.06))
        h.o.append(beam([(-4.52, 0, .06), (4.52, 0, .06)], 3.12, .075, GRIT, bev=.03))
        for f in range(4):
            q = h.half(f)
            for u in ((-q, -q * .34, q * .34, q) if f % 2 == 0 else (-q, 0, q)):
                h.post(f, u, .12, 3.5)
            for z in (.24, 3.34):
                h.rail(f, z)
            if f != 0:
                h.rail(f, 1.05, .06)
        for u in (-2.80, 2.80):
            h.window(0, u, 1.95, 1.75, 1.35, 4, 3)
        for f, u in ((1, 1.38), (1, -1.38), (3, 1.38), (3, -1.38), (2, -2.8), (2, 2.8)):
            h.window(f, u, 2.05, 1.25, .95, 3, 2)
        h.door(0, 0, 1.56, 2.35, .12)
        h.curtain(0, 0, 1.50, 2.42, .95, 3, (PINE,))
        h.roof(2.3)
        zr = 3.5 + 2.3  # the steam vent on the ridge: louvred sides, a small roof of its own
        v = House(2.6, 1.25, zr + .62, zr - .75)
        v.walls(INK)
        for f in range(4):
            q = v.half(f)
            for u in (-q, 0, q) if f % 2 == 0 else (-q, q):
                v.post(f, u, zr - .75, zr + .62, .07, .02)
            for z in (zr - .02, zr + .17, zr + .36):
                v.o.append(beam([v.at(f, -q, z, .05), v.at(f, q, z, .05)], .055, .028, WOOD, up=v.out(f) + V((0, 0, 1.2)), bev=.008))
            v.rail(f, zr + .56, .06, .03)
        v.gables(.62, .35, WALL)
        v.o += sg_gable_roof(nm(), 2.6, 1.25, zr + .62, .62, .35, TILE, TIM, TRIM, step=.6, lift=.10, ends=.32, thick=.11)
        o = h.o + v.o
        for i in range(3):
            o.append(beam([(-1.25, -3.18 - .34 * i, -.46 - .17 * i), (1.25, -3.18 - .34 * i, -.46 - .17 * i)], .30, .46, SLATE if i % 2 else GRIT, bev=.03))
        for sg in (1, -1):
            o += lantern((sg * 1.30, -3.08, 2.42), .95, RED, .30)
        sg_plain("toff_bathhouse", o)
        # the lantern gate before it: 3.4 m clear, its little roof over a beam of lanterns
        o = []
        for sg in (1, -1):
            o += [beam([(sg * 1.75, 0, -.40), (sg * 1.72, 0, 3.20)], .15, .15, RED, up=UY), turned((sg * 1.75, 0, 0), [(-.40, .27), (.30, .27), (.40, .20)], TRIM, 12, sq=.8),
                  beam([(sg * 1.72, -.62, 2.78), (sg * 1.72, .62, 2.78)], .07, .08, TIM)]
        o += [beam([(-2.30, 0, 2.66), (2.30, 0, 2.66)], .10, .12, RED), beam([(-2.2, 0, 3.10), (2.2, 0, 3.10)], .14, .12, TIM)]
        o += sg_gable_roof(nm(), 4.3, .9, 3.20, .62, .38, TILE, TIM, TRIM, step=.58, lift=.18, ends=.35, thick=.12)
        for x in (-1.12, -.38, .38, 1.12):
            o += lantern((x, -.02, 2.12), .85, GLOW, .20)
        sg_plain("toff_bath_gate", o)
        sg_plain("toff_steam_lid", [turned((0, 0, 0), [(-.30, .42), (.06, .42), (.12, .36), (.12, .27), (-.10, .25)], GRIT, 12)] + [beam([(-.34, y, .10), (.34, y, .10)], .045, .025, WOOD) for y in (-.15, 0, .15)])

    # ================================================================ Hetty's tea house: 10.6 x 6.6, two storeys, a tiled porch, cakes in the window
    if "tea" in want:
        h = House(10.6, 6.6, 5.4)
        h.walls(WALL)
        h.o.append(beam([(-5.38, 0, .18), (5.38, 0, .18)], 3.38, .22, GRIT, bev=.04))
        for f in range(4):
            q = h.half(f)
            for u in [-q + 2 * q * i / (4 if f % 2 == 0 else 2) for i in range(5 if f % 2 == 0 else 3)]:
                h.post(f, u, .38, 5.4, .11)
            for z, t in ((.50, .09), (2.98, .13), (5.24, .10)):
                h.rail(f, z, t)
        for f, u, w in ((0, -4.0, 1.6), (0, -1.3, 1.6), (0, 1.3, 1.6), (0, 4.0, 1.6), (1, -1.65, 1.7), (1, 1.65, 1.7), (3, -1.65, 1.7), (3, 1.65, 1.7), (2, -4.0, 1.5), (2, 4.0, 1.5), (2, 1.3, 1.5), (2, -1.3, 1.5)):
            h.window(f, u, 4.18, w, 1.15, 4, 3)
        for f, u, w in ((1, 1.65, 1.6), (3, -1.65, 1.6), (2, -4.0, 1.4), (2, 1.3, 1.4)):
            h.window(f, u, 1.95, w, 1.15, 3, 2)
        h.door(0, 2.4, 2.3, 2.35, .30)
        h.window(0, -3.2, 1.90, 3.1, 1.35, 6, 2, RED)
        h.o.append(beam([(-4.75, -3.72, 1.14), (-1.65, -3.72, 1.14)], .36, .055, RED, bev=.02))
        for x in (-4.6, -3.2, -1.8):
            h.o.append(beam([(x, -3.42, .72), (x, -3.96, 1.08)], .05, .05, TIM, bev=.01))
        for i in range(5):  # cakes on the sill
            c = (-4.45 + .62 * i, -3.78, 1.195)
            h.o.append(turned(c, [(0, .15), (.02, .20), (.10, .21), (.15, .16), (.21, .07), (.225, .01)], lambda r, _: BRASS if r < 2 else WALL, 9))
            h.o.append(ball((c[0], c[1], c[2] + .24), .038, RED, 6, 4))
        h.roof(2.8, .50)
        # the porch
        o = h.o
        for x in (.05, 4.75):
            o += [beam([(x, -5.05, 0), (x, -5.05, 2.80)], .11, .11, TIM, up=UY), turned((x, -5.05, 0), [(-.1, .22), (.14, .22), (.20, .16)], GRIT, 12, sq=.8)] + lantern((x + (.42 if x < 1 else -.42), -5.05, 2.12), 1.0, RED, .34)
            o.append(beam([(x, -5.20, 2.74), (x, -3.30, 2.86)], .07, .08, TIM))
        o.append(beam([(-.15, -5.05, 2.74), (4.95, -5.05, 2.74)], .10, .12, TIM))
        o += sg_gable_roof(nm(), 5.0, 1.5, 2.86, .62, .42, TILE, TIM, TRIM, step=.6, lift=.16, x0=2.4, y0=-4.30, thick=.12)
        p = House(5.0, 1.5, 2.8, 0, -4.30, 2.4)
        p.curtain(0, 0, 3.0, 2.58, .62, 5, (INDIGO, RED))
        o += p.o
        # the hanging sign: a kettle on a paper board
        o += [beam([(-.55, -3.32, 3.02), (-.55, -4.42, 3.02)], .05, .06, TIM), beam([(-.55, -4.02, 2.02), (-.55, -4.02, 2.78)], .36, .04, WALL, up=(1, 0, 0)), beam([(-.55, -4.42, 2.82), (-.55, -3.62, 2.82)], .06, .05, RED)]
        for sg in (1, -1):
            q = V((-.55 + sg * .055, -4.0, 2.36))
            o += [ball(q, .16, INK, 9, 6, (.25, 1.1, .85)), sg_sweep(nm(), [q + V((0, .13 * cos(a) + 0, .10 + .13 * sin(a))) for a in np.linspace(0, pi, 7)], .016, INK, 5, up=V((1, 0, 0))), sg_sweep(nm(), [q + V((0, -.14, .0)), q + V((0, -.23, .09))], [.030, .018], INK, 5)]
        for x in (-4.6, 4.2):  # chimneys, stone with a tile cap
            zc = 5.4 + 2.8
            o += [beam([(x, .6, zc - 1.7), (x, .6, zc + .55)], .34, .30, GRIT, up=UY, bev=.04), beam([(x - .44, .6, zc + .62), (x + .44, .6, zc + .62)], .40, .08, TRIM, bev=.03)]
        sg_plain("toff_teahouse", o)

    # ================================================================ the packhorse bridge: 6 x 22 m, y 0 of the file is the world's 0; the deck is Land.walk_height's
    if "bridge" in want:
        deck = lambda y: .75 + .38 * sin(pi * min(max((y + 8.0) / 15.5, 0), 1))
        # along: the game's z (south +), which is -y here
        PIER, SPAN, W0 = 1.1, 3.7, -.55
        s0 = -(3 * SPAN + 2 * PIER) / 2
        foot = W0 - 1.4
        AR = 6 if SG_LOW else 12
        st = [(-9.6, foot)]
        for a in range(3):
            s = s0 + a * (SPAN + PIER)
            st += [(s, foot)] + [(s + SPAN * (1 - cos(pi * i / AR)) / 2, W0 - .25 + (1.2 + (.22 if a == 1 else 0)) * sin(pi * i / AR)) for i in range(AR + 1)] + [(s + SPAN, foot)]
        st.append((9.8, foot))
        rows = []
        for z, u in st:
            t = deck(z) - .012
            rows.append([V((-3.05, -z, u)), V((3.05, -z, u)), V((3.05, -z, max(t - .30, u + .02))), V((3.05, -z, t)), V((-3.05, -z, t)), V((-3.05, -z, max(t - .30, u + .02)))])
        o = [sg_solid(sg_grid(nm(), rows, lambda r, c: INK if c == 0 else SLATE, closed=True, hint=None))]
        n = 12 if SG_LOW else 24
        for i in range(n):  # setts, a joint of shadow between
            za, zb = -9.58 + 19.36 * i / n, -9.58 + 19.36 * (i + 1) / n
            o.append(beam([(0, -za - .02, deck(za) - .03), (0, -zb + .02, deck(zb) - .03)], 2.66, .032, GRIT if i % 2 else SLATE, bev=.012))
        for a in range(3):
            pts = [q for q in st if s0 + a * (SPAN + PIER) - .01 <= q[0] <= s0 + a * (SPAN + PIER) + SPAN + .01 and q[1] > foot]
            for sg in (1, -1):
                o.append(beam([(sg * 3.07, -z, u + .15) for z, u in pts], .10, .17, GRIT, bev=.03))
                mid = max(pts, key=lambda q: q[1])
                o.append(beam([(sg * 3.10, -mid[0], mid[1] - .03), (sg * 3.10, -mid[0], mid[1] + .52)], .15, .12, GRIT, up=(1, 0, 0), bev=.03))
        for a in range(2):
            z = s0 + SPAN + a * (SPAN + PIER) + PIER / 2
            for sg in (1, -1):
                tri = [(3.0, -.62), (4.0, -.10), (4.0, .10), (3.0, .62)]
                o.append(sg_solid(sg_grid(nm(), [[V((sg * (3.0 + (x - 3.0) * k), -z + y * k2, h_)) for x, y in tri] for h_, k, k2 in ((foot, 1, 1), (.08, 1, 1), (.12, 1.07, 1.10), (.24, 1.07, 1.10), (.62, .12, .5))], lambda r, c: SLATE if r == 0 else GRIT, closed=True, hint=None)))
        m = 10 if SG_LOW else 22
        zs = [-9.6 + 19.4 * i / m for i in range(m + 1)]
        for sg in (1, -1):
            hh = [(.42 + .62 * sin(pi * i / m)) for i in range(m + 1)]
            o.append(beam([(sg * 2.86, -z, deck(z) - .05 + (h_ + .05) / 2) for z, h_ in zip(zs, hh)], .20, [(h_ + .05) / 2 for h_ in hh], SLATE, bev=.02))
            o.append(beam([(sg * 2.86, -z, deck(z) + h_ + .08) for z, h_ in zip(zs, hh)], .28, .085, GRIT, bev=.035))
            for z in (-9.6, 9.8):
                c = (sg * 2.86, -z, .75)
                o += [turned(c, [(-1.20, .36), (1.02, .34), (1.04, .42), (1.16, .42), (1.20, .30)], lambda r, _: GRIT if r > 0 else SLATE, 12, sq=.85), turned(c, [(1.19, .15), (1.21, .17), (1.57, .17), (1.59, .15)], GLOW, 12, sq=.85), turned(c, [(1.56, .30), (1.58, .42), (1.66, .41), (1.82, .20), (1.98, .08), (2.06, .01)], TRIM, 12, sq=.85)]
                for sx in (1, -1):
                    for sy in (1, -1):
                        o.append(beam([(c[0] + sx * .17, c[1] + sy * .17, 1.93), (c[0] + sx * .17, c[1] + sy * .17, 2.36)], .035, .035, GRIT, up=UY, bev=.01))
        sg_plain("toff_bridge", o)

    # ================================================================ bandstand: eight posts on a stone drum, 5.6 m across, floor at 0.6
    if "bandstand" in want:
        A = [2 * pi * (k + .5) / 8 for k in range(8)]
        o = [turned((0, 0, 0), [(-.40, 2.90), (.42, 2.86), (.46, 3.00), (.60, 3.00)], lambda r, _: SLATE if r == 0 else GRIT, 8), turned((0, 0, 0), [(.58, 2.70), (.615, 2.68)], WOOD, 8)]
        for i in range(3):
            o.append(beam([(-.95, -2.98 - .32 * i, .02 - .20 * i + .06), (.95, -2.98 - .32 * i, .02 - .20 * i + .06)], .24, .38, GRIT if i % 2 == 0 else SLATE, bev=.03))
        rp = 2.55
        ST = 2 if SG_LOW else 1
        P = [V((sin(a) * rp, cos(a) * rp, 0)) for a in A]
        for k, p in enumerate(P):
            o += [beam([p + V((0, 0, .60)), p + V((0, 0, 3.32))], .085, .085, RED, up=V((p.x, p.y, 0)), bev=.025), turned(p, [(.60, .17), (.76, .17), (.82, .12)], TRIM, 8)]
            q = P[(k + 1) % 8]
            d = (q - p).normalized()
            o.append(beam([p + V((0, 0, 3.24)), q + V((0, 0, 3.24))], .08, .12, TIM))
            o.append(beam([p + V((0, 0, 2.72)) + d * .02, p.lerp(q, .20) + V((0, 0, 3.12))], .045, .05, TIM))
            o.append(beam([q + V((0, 0, 2.72)) - d * .02, q.lerp(p, .20) + V((0, 0, 3.12))], .045, .05, TIM))
            mid = (p + q) / 2
            if mid.y > -2.2:  # open at the steps
                for z, r_ in ((1.42, .055), (.86, .040)):
                    o.append(beam([p + V((0, 0, z)), q + V((0, 0, z))], .045, r_, TIM))
                for t in (.25, .5, .75):
                    o.append(beam([p.lerp(q, t) + V((0, 0, .86)), p.lerp(q, t) + V((0, 0, 1.42))], .026, .026, TIM, up=d, bev=.006))
            if k % 2:
                o += lantern(p * .84 + V((0, 0, 2.66)), .9, GLOW, .30)
        rows = []
        for t in ((0, .32, .95) if SG_LOW else (0, .10, .32, .56, .80, .95)):  # the roof: eight falls, a rib on each corner, lifted at the corners
            row = []
            for j in range(0, 32, ST):
                a = 2 * pi * (j / 4 + .5) / 8
                e = j % 4
                flat = cos(pi / 8) / cos((e / 4 - .5) * pi / 4)
                r_ = 3.45 * (1 - t) ** 1.0 * flat
                corner = abs(e / 4 - .5) * 2 if e else 1.0
                row.append(V((sin(a) * r_, cos(a) * r_, 3.30 + 1.75 * t ** 1.35 + .22 * corner ** 3 * (1 - t) ** 3)))
            rows.append(row)
        o.append(sg_solid(sg_grid(nm(), rows + [[V((0, 0, 5.02))] * (32 // ST)], TILE, closed=True, hint=None)))
        o.append(sg_solid(sg_grid(nm(), [[V((p.x * .985, p.y * .985, p.z + .02)) for p in rows[0]], [V((p.x * .985, p.y * .985, p.z - .15)) for p in rows[0]], [V((p.x * .60, p.y * .60, 3.52)) for p in rows[0]], [V((0, 0, 3.60))] * (32 // ST)], TIM, closed=True, hint=None)))
        for k in range(8):
            o.append(sg_sweep(nm(), [rows[i][k * 4 // ST] + V((0, 0, .03)) for i in range(len(rows))], [.10, .085, .08, .075, .07, .06], TRIM, 6))
            o.append(ball(rows[0][k * 4 // ST] + V((0, 0, .05)), .12, TRIM, 7, 5))
        o.append(turned((0, 0, 0), [(4.86, .30), (4.98, .34), (5.06, .22), (5.14, .12), (5.30, .17), (5.44, .13), (5.62, .01)], BRASS, 10))
        sg_plain("toff_bandstand", o)

    # ================================================================ moor cottage: 5 x 5.5 m gritstone, stone roof line, a porch lantern, a chimney
    if "cottage" in want:
        h = House(5.0, 5.5, 4.5)
        h.walls(SLATE)
        h.o.append(beam([(-2.62, 0, .16), (2.62, 0, .16)], 2.87, .20, GRIT, bev=.05))
        rr = __import__("random").Random(9)
        for f in range(4):  # quoins, and a scatter of proud stones
            q = h.half(f)
            for i in range(8):
                z = .52 + .50 * i
                for s in (1, -1):
                    w = .24 if (i + (s > 0) + f) % 2 else .38
                    h.o.append(beam([h.at(f, s * (q - w), z, .03), h.at(f, s * (q + .02), z, .03)], .055, .20, GRIT, bev=.03))
            for _ in range(5):
                u, z = rr.uniform(-q * .8, q * .8), rr.choice((.95, 2.62, 2.85, 4.1))
                h.o.append(beam([h.at(f, u - .22, z, .0), h.at(f, u + .22, z, .0)], .05, .11, GRIT, bev=.03))
            h.rail(f, 4.40, .09, .04)
        h.window(0, .95, 1.75, 1.45, 1.05, 3, 2, GRIT)
        for f, u in ((0, -1.2), (0, 1.2), (1, 0), (3, 0), (2, 0)):
            h.window(f, u, 3.52, 1.15, .85, 3, 2, GRIT)
        h.window(2, 1.0, 1.75, 1.2, .95, 3, 2, GRIT)
        h.door(0, -1.10, 1.10, 2.10, .30)
        h.curtain(0, -1.10, 1.04, 2.38, .60, 3, (INDIGO,))
        h.o.append(beam([(-1.85, -3.05, .12), (-.35, -3.05, .12)], .36, .14, GRIT, bev=.04))
        h.roof(2.2, .42, SLATE)
        for sg in (1, -1):
            h.o.append(beam([(-1.10 + sg * .85, -2.80, 2.62), (-1.10 + sg * .85, -3.42, 2.72)], .05, .06, TIM))
        h.o += sg_gable_roof(nm(), 1.8, .8, 2.74, .32, .28, TILE, TIM, TRIM, step=.55, lift=.08, x0=-1.10, y0=-3.12, ends=.22, thick=.09)
        h.o += lantern((-.10, -3.36, 2.18), .8, GLOW, .28)
        zc = 4.5 + 2.2
        h.o += [beam([(1.75, .5, zc - 1.4), (1.75, .5, zc + .60)], .36, .32, GRIT, up=UY, bev=.05), beam([(1.28, .5, zc + .66), (2.22, .5, zc + .66)], .42, .08, TRIM, bev=.03), turned((1.75, .5, zc + .72), [(0, .15), (.26, .13), (.30, .16), (.36, .15)], WOOD, 9)]
        sg_plain("toff_cottage", h.o)

    # ================================================================ small things
    if "small" in want:
        o = [beam([(0, 0, -.40), (0, 0, 2.95)], [.10, .085], [.10, .085], WOOD, up=UY), turned((0, 0, 0), [(-.2, .28), (.10, .28), (.20, .18)], GRIT, 10)]
        for z, yaw, L, m in ((2.42, -18, 1.10, WALL), (2.02, 158, 1.02, WALL), (1.62, 28, .92, WALL)):
            d = V((cos(R(yaw)), sin(R(yaw)), 0))
            s = V((-d.y, d.x, 0))
            a = V((0, 0, z)) + s * -.10
            o.append(beam([a - d * .22, a + d * (L - .22), a + d * L], [.028, .028, .028], [.150, .150, .012], m, bev=.012))
            for e in (.02, L - .42):  # brush marks, no words
                q = a - s * .036 + d * (e + .18)
                o.append(sg_sweep(nm(), [q - d * .10 + V((0, 0, .05)), q + d * .02 + V((0, 0, -.01)), q + d * .12 + V((0, 0, .03))], [.010, .022, .008], INK, 5, up=s, flat=.5))
            o.append(sg_sweep(nm(), [a - s * .034 + d * -.13 + V((0, 0, -.10)), a - s * .034 + d * -.13 + V((0, 0, .10))], .020, RED, 5))
        o += sg_gable_roof(nm(), .34, .34, 2.95, .24, .16, TILE, TIM, TRIM, step=.3, lift=.04, ends=.18, thick=.06)
        o += lantern((.0, -.30, 2.62), .62, GLOW, .10) + [beam([(0, -.02, 2.84), (0, -.40, 2.84)], .028, .032, WOOD)]
        sg_plain("toff_signpost", o)
        rr = __import__("random").Random(4)
        for tag, cols in (("a", (RED, WALL)), ("b", (WALL, BRASS))):
            o = [turned((0, 0, 0), [(-.04, .30), (0, .33), (.22, .40), (.46, .42), (.47, .36), (.40, .34)], WOOD, 12)]
            o += [turned((0, 0, z), [(-.035, r_ - .03), (-.03, r_ + .018), (.03, r_ + .024), (.035, r_ - .03)], TRIM, 12) for z, r_ in ((.10, .362), (.36, .412))]
            o += [ball((x, y, .50 + .06 * (1 - abs(x) * 2)), r_, PINE, 8, 5, (1, 1, .8)) for x, y, r_ in ((-.16, .02, .22), (.16, .06, .23), (.01, -.14, .22), (.0, .10, .27))]
            for i in range(11):
                a = 2 * pi * i / 11 + rr.uniform(-.2, .2)
                e = .30 if i % 3 else .12
                o.append(ball((sin(a) * e, cos(a) * e, .60 + (.12 if e < .2 else 0) + rr.uniform(-.02, .04)), rr.uniform(.060, .080), cols[i % 2], 7, 5, (1, 1, .75)))
            sg_plain("toff_tub_" + tag, o)
        # the cup-and-ring stone: 3.6 x 2.7 m, its flat top at 0.85, jade in the rings
        rr = __import__("random").Random(11)
        ph = [rr.uniform(0, 6.28) for _ in range(4)]
        rad = lambda a: 1 / (abs(sin(a) / 1.80) ** 3.2 + abs(cos(a) / 1.35) ** 3.2) ** (1 / 3.2) * (1 + .05 * sin(3 * a + ph[0]) + .035 * sin(5 * a + ph[1]))
        rows = [[V((sin(a) * rad(a) * k, cos(a) * rad(a) * k, z + (.05 * sin(2 * a + ph[2]) if 0 < z < .7 else 0))) for a in [2 * pi * j / 26 for j in range(26)]] for z, k in ((-1.0, 1.02), (.0, 1.03), (.40, .99), (.66, .96), (.80, .90), (.85, .80), (.85, .02))]
        o = [sg_solid(sg_grid(nm(), rows, lambda r, _: SLATE if r < 3 else GRIT, closed=True, hint=None))]

        def rings(x, y, r0, n, gut):
            z = .862
            o.append(turned((x, y, z), [(-.04, r0 * .20), (.006, r0 * .20), (.012, r0 * .12)], "ember", 10))
            for i in range(n):
                r_ = r0 * (.45 + .55 * (i + 1) / n) if n > 1 else r0 * .8
                o.append(sg_sweep(nm(), [V((x + sin(gut + R(a)) * r_, y + cos(gut + R(a)) * r_, z)) for a in np.linspace(16, 344, 20)], [.012] + [.036] * 18 + [.012], "ember", 6, up=V((0, 0, 1)), flat=.35))
            o.append(sg_sweep(nm(), [V((x + sin(gut) * r0 * q, y + cos(gut) * r0 * q, z)) for q in (.25, .8, 1.28)], [.016, .030, .014], "ember", 6, up=V((0, 0, 1)), flat=.35))
        sg_paint({"ember": "3FE0B0"})
        rings(-.55, 0, .72, 3, .6); rings(.85, .42, .36, 2, 2.2); rings(.80, -.52, .32, 1, 1.2)
        sg_plain("toff_ring_stone", o)


_oni_village()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
