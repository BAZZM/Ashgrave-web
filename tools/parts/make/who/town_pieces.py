"""Ballusbag (batch 12): a shared kit for the older town, houses for its rows, wall, gate tower, stall, well, cross, canal bridge and lock.
Metres, front to -y here (+Z in the file). Sizes are those of overworld_places.gd; the row houses are made to be scaled."""


def _oni_town():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    want = os.environ.get("SG_SETS", "houses,walls,market,canal").split(",")
    sg_paint({"cloth_bone": "CFC8B8", "robe_charcoal": "322F3C", "cloth_slate": "46527A", "iron_black": "2C3148", "iron_grey": "8F919A", "iron_dark": "686D7E", "leather": "6E5440",
              "blood_dark": "A3392B", "ember": "FFCB7A", "steel": "A98A4C", "bone_ivory": "A08457", "verdigris": "43654C", "cloth_navy": "3A4568", "shadow": "17181D"})
    N = sg_builder("tw")
    House, beam, turned, ball, lantern, nm = N.House, N.beam, N.turned, N.ball, N.lantern, N.nm
    WALL, TIM, TILE, TRIM, GRIT, SLATE, WOOD, RED, GLOW, BRASS, ROPE, PINE, INDIGO, INK = N.WALL, N.TIM, N.TILE, N.TRIM, N.GRIT, N.SLATE, N.WOOD, N.RED, N.GLOW, N.BRASS, N.ROPE, N.PINE, N.INDIGO, N.INK
    UY = V((0, 1, 0))

    def quoins(h, faces, z0, z1):
        for f, ss in faces:
            q = h.half(f)
            for i in range(int((z1 - z0) / .46)):
                z = z0 + .23 + .46 * i
                for s in ss:
                    w = .22 if (i + f) % 2 else .36
                    h.o.append(beam([h.at(f, s * (q - w), z, .025), h.at(f, s * q, z, .025)], .05, .19, GRIT, bev=.03))

    def proud(h, faces, seed, n=5):
        rr = __import__("random").Random(seed)
        for f in faces:
            for _ in range(n):
                u, z = rr.uniform(-.75, .75) * h.half(f), rr.choice((.80, 2.55, 2.85))
                h.o.append(beam([h.at(f, u - .22, z), h.at(f, u + .22, z)], .05, .11, GRIT, bev=.03))

    def leaf(h, u, w, z0, z1, mat, f=0):
        """A plank door in its frame, two iron straps."""
        h.o.append(beam([h.at(f, u, z0, .06), h.at(f, u, z1, .06)], w / 2 - .06, .03, mat, up=h.out(f)))
        for z in (z0 + .45, z1 - .40):
            h.o.append(beam([h.at(f, u - w / 2 + .10, z, .10), h.at(f, u + w / 2 - .22, z, .10)], .02, .05, TRIM))

    def stack(x, y, z, mat=SLATE, up_=.75):
        return [beam([(x, y, z - 1.3), (x, y, z + up_)], .32, .30, mat, up=UY, bev=.04), beam([(x - .40, y, z + up_ + .06), (x + .40, y, z + up_ + .06)], .38, .07, TRIM, bev=.03),
                turned((x, y, z + up_ + .12), [(0, .14), (.24, .12), (.28, .15), (.34, .14)], WOOD, 8)]

    if "houses" in want:
        # ---------------- the free-standing cottage: 7 x 6, walls 3.2, rise 2.6
        for name, stone in (("town_house", False), ("town_house_stone", True)):
            h = House(7.0, 6.0, 3.2, -.6)
            h.walls(SLATE if stone else WALL)
            h.o.append(beam([(-3.58, 0, -.12), (3.58, 0, -.12)], 3.08, .52, GRIT if stone else SLATE, bev=.04))
            if stone:
                quoins(h, ((0, (1, -1)), (1, (1, -1)), (2, (1, -1)), (3, (1, -1))), .40, 3.05)
                proud(h, range(4), 4, 4)
            else:
                for f in range(4):
                    q = h.half(f)
                    for u in ((-q, -1.15, 1.15, q) if f == 0 else (-q, 0, q)):
                        h.post(f, u, .38, 3.2)
                    h.rail(f, 3.08)
                    if f:
                        h.rail(f, 1.14, .06)
                for s in (1, -1):
                    h.o.append(beam([h.at(0, s * 3.35, .45, .03), h.at(0, s * 2.95, 1.10, .03)], .05, .06, TIM))
            h.door(0, 0, 1.15, 2.10, .36)
            leaf(h, 0, 1.15, .38, 2.40, WOOD if stone else RED)
            for u in (-2.15, 2.15):
                h.window(0, u, 1.80, 1.20, 1.0, 3, 2, GRIT if stone else TIM)
            for f, u in ((1, 1.3), (3, 1.3), (2, 1.5), (2, -1.5)):
                h.window(f, u, 1.95, .95, .85, 3, 2, GRIT if stone else TIM)
            h.roof(2.6, .42, SLATE if stone else WALL)
            h.o.append(beam([(-.85, -3.38, .10), (.85, -3.38, .10)], .38, .12, GRIT, bev=.03))
            h.o += stack(-2.5, .5, 5.2)
            h.o += lantern((1.02, -3.30, 2.12), .80, GLOW, .20) + [beam([(1.02, -3.0, 2.56), (1.02, -3.42, 2.56)], .045, .045, TIM)]
            sg_plain(name, h.o)

        # ---------------- row houses: 4.0 wide, walls 5.4, 6.0 deep, rise 2.4; roofs meet edge to edge
        def cap(o, d, y0, h_, rise, over=.34, w=4.0):
            o += sg_gable_roof(nm(), w, d, h_, rise, over, TILE, TIM, TRIM, y0=y0, step=.57, lift=0, ends=0, thick=.13)[:3 if SG_LOW else 2]

        def upper(h, pat):
            """The jettied upper storey's timber."""
            q = 2.0
            for f in (0, 2):
                for u in (-q + .06, q - .06):
                    h.post(f, u, 2.7, 5.4)
                h.rail(f, 2.82, .13, .06)
                h.rail(f, 5.28, .09)
            for u in ((-.62, .62) if pat == "stud" else (0,)):
                h.post(0, u, 2.9, 5.3, .06)
            if pat == "brace":
                for s in (1, -1):
                    h.o.append(beam([h.at(0, s * 1.86, 2.98, .03), h.at(0, s * 1.42, 3.62, .03)], .05, .065, TIM))
            for f in (1, 3):
                for u in (-h.half(f) + .06, 0, h.half(f) - .06):
                    h.post(f, u, 2.9, 5.3)
                h.rail(f, 2.82, .13); h.rail(f, 5.28, .09)
        for name, kind in (("town_row_timber", "timber"), ("town_row_shop", "shop"), ("town_row_stone", "stone")):
            st = kind == "stone"
            j = 0 if st else .35
            g = House(3.97, 6.0, 5.4 if st else 2.75, -.4)
            g.walls(SLATE if st else WALL)
            g.o.append(beam([(-2.0, 0, .02), (2.0, 0, .02)], 3.06, .42, GRIT if st else SLATE, bev=.03))
            up_ = g if st else House(3.97, 6.0 + j, 5.4, 2.7, -j / 2)
            if st:
                quoins(g, ((0, (1, -1)), (2, (1, -1))), .50, 5.2)
                proud(g, (0, 1, 2, 3), 6, 5)
                g.rail(0, 2.72, .09, .04, GRIT, -2.0, 2.0)
            else:
                up_.walls(WALL)
                upper(up_, "stud" if kind == "timber" else "brace")
                for u in (-1.94, 1.94):
                    for f in (0, 2):
                        g.post(f, u, .44, 2.75)
                for u in (-1.8, -.6, .6, 1.8):  # the jetty's joist ends
                    g.o.append(beam([(u, -2.9, 2.62), (u, -3.32, 2.62)], .07, .08, WOOD))
            sill = GRIT if st else TIM
            if kind == "shop":
                g.window(0, .62, 1.62, 2.10, 1.15, 5, 2, RED)
                g.o.append(beam([(-.50, -3.30, .98), (1.74, -3.30, .98)], .30, .05, RED, bev=.02))
                for x in (-.35, 1.6):
                    g.o.append(beam([(x, -3.04, .62), (x, -3.50, .93)], .045, .045, TIM))
                rr = __import__("random").Random(2)
                for i, m in enumerate((BRASS, RED, PINE, BRASS)):  # baskets of goods
                    g.o += [turned((-.18 + .55 * i, -3.32, 1.03), [(0, .14), (.13, .20), (.15, .17)], ROPE, 8), ball((-.18 + .55 * i, -3.32, 1.17), .15, m, 7, 4, (1, 1, .6))]
                g.door(0, -1.28, .95, 2.0, .44)
                g.curtain(0, -1.28, .92, 2.42, .72, 3, (RED,))
                # an awning of striped cloth under the jetty, and a hanging sign
                for i in range(6):
                    x = -.62 + .46 * i
                    g.o.append(beam([(x, -3.08, 2.50), (x, -3.62, 2.36), (x, -4.02, 2.16)], .228, .022, RED if i % 2 == 0 else WALL, up=V((0, -.3, 1)), bev=0))
                for x in (-.80, 1.90):
                    g.o.append(beam([(x, -3.05, 1.98), (x, -3.98, 2.12)], .045, .045, TIM))
                g.o += [beam([(-1.86, -3.35, 3.55), (-1.86, -4.25, 3.55)], .045, .05, TIM), beam([(-1.86, -3.84, 2.74), (-1.86, -3.84, 3.36)], .32, .04, WALL, up=(1, 0, 0)), ball((-1.92, -3.84, 3.05), .15, RED, 9, 5, (.3, 1, 1)), ball((-1.80, -3.84, 3.05), .15, RED, 9, 5, (.3, 1, 1)), beam([(-1.86, -4.18, 3.40), (-1.86, -3.50, 3.40)], .06, .05, RED)]
            else:
                g.door(0, -.88, 1.05, 2.02, .44)
                leaf(g, -.88, 1.05, .46, 2.44, RED if st else WOOD)
                g.window(0, .90, 1.72, 1.10, .95, 3, 2, sill)
                g.o += lantern((-.08, -3.30, 2.02), .75, GLOW, .16) + [beam([(-.08, -3.0, 2.42), (-.08, -3.40, 2.42)], .045, .045, TIM)]
            g.o.append(beam([((-1.28 if kind == "shop" else -.88) - .62, -3.30, .16), ((-1.28 if kind == "shop" else -.88) + .62, -3.30, .16)], .30, .16, GRIT, bev=.03))
            for u in (-.98, .98):
                up_.window(0, u if kind != "timber" else u * 1.28, 4.15, .92 if kind != "timber" else .80, 1.10, 3, 3, sill)
            for u in (-.95, .95):
                up_.window(2, u, 4.10, .85, .95, 3, 2, sill)
            g.window(2, 0, 1.75, 1.2, .95, 3, 2, sill)
            o = g.o + (up_.o if not st else [])
            top = House(3.96, 6.0 + j, 5.4, 0, -j / 2)
            top.gables(2.4, .34, SLATE if st else WALL)
            o += top.o
            cap(o, 6.0 + j, -j / 2, 5.4, 2.4)
            o += stack(1.35, .7, 7.35, SLATE if st else GRIT, .65)
            sg_plain(name, o)

    if "walls" in want:
        # ---------------- the town wall: 4.0 m of it, 3.6 to the walk, 1.2 thick, two merlons under small tiled caps
        o = []
        rows = [[V((x, sy * y, z)) for z, y in ((0, .80), (.62, .76), (.70, .66), (2.86, .60), (2.92, .70), (3.10, .70), (3.12, .60), (3.6, .60))] + [V((x, -sy * y, z)) for z, y in ((3.6, .60), (3.12, .60), (3.10, .70), (2.92, .70), (2.86, .60), (.70, .66), (.62, .76), (0, .80))] for x in (-2.0, 2.0) for sy in (-1,)]
        o.append(sg_solid(sg_grid(nm(), rows, lambda r, c: GRIT if c in (4, 5, 6, 8, 9, 10, 1, 13) else SLATE, closed=True, hint=None)))
        rr = __import__("random").Random(21)
        for j, z in enumerate((1.02, 1.56, 2.10, 2.56)):
            x = -2.0 - (.45 if j % 2 else .0)
            while x < 1.9:
                w = rr.choice((.75, .95, 1.15))
                a, b = max(x + .03, -1.99), min(x + w - .03, 1.99)
                if b - a > .3 and rr.random() < .45:
                    for s in (1, -1):
                        yy = s * (.66 - .06 * (z - .7) / 2.16)
                        o.append(beam([(a, yy, z), (b, yy, z)], .05, .23 if j < 3 else .19, GRIT if rr.random() < .6 else SLATE, bev=.04))
                x += w
        for x in (-1.0, 1.0):
            o.append(beam([(x - .5, 0, 3.86), (x + .5, 0, 3.86)], .56, .30, SLATE, bev=.03))
            o += sg_gable_roof(nm(), 1.0, 1.05, 4.14, .28, .16, TILE, TIM, TRIM, x0=x, step=.4, lift=0, ends=.12, thick=.08)[:3 if SG_LOW else 2]
            for s in (1, -1):
                o.append(beam([(x, s * .575, 3.72), (x, s * .575, 4.02)], .07, .012, INK, up=UY))
        sg_plain("town_wall", o)
        # ---------------- the gate tower: 3 x 3, 6.5 to its cap, tiled hip roof to 9.4
        side = lambda k, u, v, z: V([(u, -v, z), (v, u, z), (-u, v, z), (-v, -u, z)][k])
        loft = lambda prof, mat: sg_solid(sg_grid(nm(), [[V((sx * w, sy * w, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, w in prof], mat, closed=True, hint=None))
        o = [loft([(0, 1.74), (.82, 1.70), (.90, 1.58), (4.55, 1.48), (4.62, 1.60), (4.82, 1.60), (4.84, 1.44)], lambda r, c: GRIT if r in (1, 3, 4, 5) else SLATE), loft([(4.8, 1.46), (7.0, 1.46)], WALL)]
        rr = __import__("random").Random(5)
        for k in range(4):
            for i in range(8):
                z = 1.12 + .44 * i
                w = 1.58 - .10 * (z - .9) / 3.65
                for s in (1, -1):
                    L = .26 if (i + k) % 2 else .42
                    o.append(beam([side(k, s * (w - L), w + .02, z), side(k, s * w, w + .02, z)], .05, .18, GRIT, bev=.03))
            o += [beam([side(k, 0, 1.52, 2.2), side(k, 0, 1.52, 3.5)], .20, .05, GRIT, up=side(k, 0, 1, 0)), beam([side(k, 0, 1.58, 2.35), side(k, 0, 1.56, 3.35)], .09, .03, INK, up=side(k, 0, 1, 0))]
            for z in (4.95, 6.88):
                o.append(beam([side(k, -1.56, 1.48, z), side(k, 1.56, 1.48, z)], .07, .12, TIM, cut=False))
            for u in (-1.42, -.48, .48):
                o.append(beam([side(k, u, 1.49, 4.9), side(k, u, 1.49, 6.9)], .09, .07, TIM, up=side(k, 0, 1, 0), cut=False))
            o += [beam([side(k, 0, 1.49, 5.55), side(k, 0, 1.49, 6.45)], .34, .03, GLOW, up=side(k, 0, 1, 0)), beam([side(k, 0, 1.53, 5.55), side(k, 0, 1.53, 6.45)], .022, .02, TIM, up=side(k, 0, 1, 0)), beam([side(k, -.34, 1.53, 6.0), side(k, .34, 1.53, 6.0)], .02, .022, TIM)]
            for z, t in ((5.50, .06), (6.50, .05)):
                o.append(beam([side(k, -.46, 1.54, z), side(k, .46, 1.54, z)], .07, t, TIM))
        nq = 4 if SG_LOW else 8
        ts = (0, .4, .95) if SG_LOW else (0, .2, .45, .72, .95)
        rows = [[side(k, (-1 + 2 * q / nq) * 2.25 * (1 - t), 2.25 * (1 - t), 6.92 + 2.35 * t ** 1.3 + .30 * abs(-1 + 2 * q / nq) ** 4 * (1 - t) ** 3 + (0 if q % 2 or SG_LOW else .04 * (1 - t))) for k in range(4) for q in range(nq)] for t in ts]
        under = [[V((p.x * .55, p.y * .55, 7.02)) for p in rows[0]], [V((p.x * .985, p.y * .985, p.z - .14)) for p in rows[0]]]
        o.append(sg_solid(sg_grid(nm(), under + rows, lambda r, c: TIM if r < 2 else TILE if c % 2 else INDIGO, closed=True, hint=None)))
        for k in range(4):
            o += [sg_sweep(nm(), [r[k * nq] + V((0, 0, .03)) for r in rows], [.10, .09, .08, .075, .07][:len(rows)], TRIM, 6), ball(rows[0][k * nq] + V((0, 0, .05)), .12, TRIM, 7, 5)]
        o.append(turned((0, 0, 9.12), [(-.06, .18), (.06, .20), (.14, .10), (.26, .16), (.40, .11), (.54, .01)], BRASS, 9))
        for k in (0, 2):  # the red hangings, on the two faces along the ring
            o += [beam([side(k, 0, 1.68, 4.42), side(k, 0, 1.74, 3.2), side(k, 0, 1.70, 1.75)], .52, .02, RED, up=side(k, 0, 1, 0)), beam([side(k, -.64, 1.68, 4.45), side(k, .64, 1.68, 4.45)], .05, .05, TIM), beam([side(k, 0, 1.76, 3.95), side(k, 0, 1.78, 3.25)], .30, .015, WALL, up=side(k, 0, 1, 0))]
        sg_plain("town_gate_tower", o)

    if "market" in want:
        # ---------------- market stall: 1.9 x 3.0, its counter to +x here (the street side), a striped awning at 2.4
        o = []
        for y in (-1.32, 1.32):
            o += [beam([(.66, y, -.3), (.66, y, 2.30)], .07, .07, WOOD, up=UY), beam([(-.80, y, -.3), (-.80, y, 2.72)], .07, .07, WOOD, up=UY), beam([(-.86, y, 2.66), (.98, y, 2.22)], .045, .06, WOOD)]
        o += [beam([(0, -1.30, .46), (0, 1.30, .46)], .56, .42, TIM, bev=.03), beam([(.06, -1.44, .92), (.06, 1.44, .92)], .68, .05, WOOD, bev=.02)]
        for i in range(8):
            y = -1.40 + .40 * i
            o.append(beam([(-.98, y, 2.80), (.10, y, 2.60), (1.02, y, 2.30), (1.06, y, 2.08)], .20, .022, RED if i % 2 == 0 else WALL, up=V((.3, 0, 1)), bev=0))
        for i, (y, m) in enumerate(((-1.05, BRASS), (-.45, RED), (.15, PINE), (.75, BRASS))):
            o += [turned((.28, y, .97), [(0, .17), (.14, .24), (.17, .21)], ROPE, 8), ball((.28, y, 1.13), .19, m, 7, 4, (1, 1, .6))]
        o += [beam([(-.34, -.9, 1.06), (-.34, .3, 1.06)], .16, .09, WOOD), turned((-.34, .85, .97), [(0, .15), (.18, .20), (.34, .14), (.40, .10), (.44, .13)], INDIGO, 9)]
        o += lantern((.92, -1.32, 1.86), .72, GLOW, .10) + lantern((.92, 1.32, 1.86), .72, GLOW, .10)
        sg_plain("town_stall", o)
        # ---------------- well: a stone ring of radius 0.8 under a little roof
        o = [turned((0, 0, 0), [(-.3, .84), (.62, .80), (.66, .90), (.82, .90), (.82, .62), (.30, .60), (.28, .01)], lambda r, _: SLATE if r == 0 else GRIT if r < 4 else INK, 12)]
        for s in (1, -1):
            o.append(beam([(s * .92, 0, -.3), (s * .92, 0, 2.20)], .08, .08, WOOD, up=UY))
        o += [beam([(-1.08, 0, 1.62), (1.08, 0, 1.62)], .07, .07, WOOD), turned((0, 0, 0), [(1.0, .13), (1.24, .16), (1.25, .13)], WOOD, 9), sg_sweep(nm(), [V((0, 0, 1.24)), V((0, 0, 1.62))], .022, ROPE, 5)]
        o += sg_gable_roof(nm(), 2.1, .5, 2.14, .52, .42, TILE, TIM, TRIM, step=.42, lift=.10, ends=.18, thick=.09)
        sg_plain("town_well", o)
        # ---------------- the market cross: three steps, a tapering shaft, a lantern head; 5.6 m
        o = [turned((0, 0, 0), [(-.4, 1.98), (.18, 1.95), (.20, 1.52), (.58, 1.50), (.60, 1.02), (.98, 1.0), (1.0, .52), (1.32, .46), (1.40, .34)], lambda r, _: GRIT if r % 2 else SLATE, 8, turn=0), turned((0, 0, 0), [(1.3, .30), (1.42, .25), (4.10, .17), (4.2, .30), (4.42, .34), (4.44, .20)], GRIT, 8),
             turned((0, 0, 0), [(4.40, .25), (4.42, .28), (4.96, .28), (4.98, .25)], GLOW, 8), turned((0, 0, 0), [(4.94, .40), (4.98, .56), (5.08, .54), (5.26, .26), (5.44, .10), (5.62, .01)], TRIM, 8)]
        for a in range(4):
            d = V((cos(pi / 4 + a * pi / 2), sin(pi / 4 + a * pi / 2), 0)) * .30
            o.append(beam([d + V((0, 0, 4.40)), d + V((0, 0, 4.98))], .05, .05, GRIT, up=UY))
        for i in range(3):
            o.append(turned((0, 0, 2.62 + .09 * i), [(-.045, .20), (-.025, .255), (.025, .255), (.045, .20)], ROPE, 8))
        sg_plain("town_cross", o)

    if "canal" in want:
        # ---------------- canal bridge: 6 x 16 along y, level deck at 0.75, one wide arch; y 0 is the world's 0
        W0, foot, HL = -.55, -1.95, 8.15
        AR = 8 if SG_LOW else 14
        arc = [(-3.3 * cos(pi * i / AR), W0 - .15 + 1.02 * sin(pi * i / AR)) for i in range(AR + 1)]
        st = [(-HL, foot), (-3.3, foot)] + arc + [(3.3, foot), (HL, foot)]
        o = [sg_solid(sg_grid(nm(), [[V((-3.05, z, u)), V((3.05, z, u)), V((3.05, z, .72)), V((-3.05, z, .72))] for z, u in st], lambda r, c: INK if c == 0 else SLATE, closed=True, hint=None))]
        n = 8 if SG_LOW else 16
        for i in range(n):
            a, b = -HL + 2 * HL * i / n + .02, -HL + 2 * HL * (i + 1) / n - .02
            o.append(beam([(0, a, .72), (0, b, .72)], 2.66, .032, GRIT if i % 2 else SLATE, bev=.012))
        for sg in (1, -1):
            o.append(beam([(sg * 3.07, z, u + .13) for z, u in arc], .10, .15, GRIT, bev=.03))
            o.append(beam([(sg * 3.11, 0, .34), (sg * 3.11, 0, .80)], .17, .11, GRIT, up=(1, 0, 0), bev=.03))
            o += [beam([(sg * 2.86, -HL, 1.0), (sg * 2.86, HL, 1.0)], .20, .32, SLATE, bev=.02), beam([(sg * 2.86, -HL, 1.38), (sg * 2.86, HL, 1.38)], .28, .08, GRIT, bev=.035), beam([(sg * 3.06, -HL, .66), (sg * 3.06, HL, .66)], .06, .07, GRIT, bev=.02)]
            for z in (-HL + .1, HL - .1):
                c = (sg * 2.86, z, 0)
                o += [turned(c, [(-1.0, .40), (1.62, .36), (1.64, .45), (1.78, .45), (1.82, .30)], lambda r, _: SLATE if r == 0 else GRIT, 12, sq=.85), turned(c, [(1.80, .17), (1.82, .19), (2.22, .19), (2.24, .17)], GLOW, 10, sq=.85), turned(c, [(2.20, .32), (2.22, .46), (2.31, .45), (2.50, .20), (2.72, .01)], TRIM, 10, sq=.85)]
        sg_plain("town_canal_bridge", o)
        # ---------------- a pair of lock gates across 9 m of water, mitred, with their balance beams; y 0 is the world's 0
        o = []
        for s in (1, -1):
            hinge, mid = V((0, s * 4.45, 0)), V((.85, s * .06, 0))
            d = (mid - hinge).normalized()
            nrm = V((-d.y, d.x, 0))
            for i in range(7):
                p = hinge.lerp(mid, (i + .5) / 7)
                o.append(beam([p + V((0, 0, -1.9)), p + V((0, 0, .52))], (mid - hinge).length / 14 - .015, .09, WOOD, up=nrm))
            for z in (-1.0, -.25, .42):
                o.append(beam([hinge + V((0, 0, z)), mid + V((0, 0, z))], .16, .10, TIM))
            o += [beam([hinge + V((0, 0, -1.9)), hinge + V((0, 0, 1.25))], .20, .20, TIM, up=UY), beam([mid + V((0, 0, -1.9)), mid + V((0, 0, .80))], .12, .15, TIM, up=UY)]
            t = hinge - d * 4.4
            o += [beam([mid.lerp(hinge, .55) + V((0, 0, 1.16)), hinge + V((0, 0, 1.18)), t + V((0, 0, 1.24))], [.12, .17, .20], [.12, .17, .20], WOOD), beam([t + V((0, 0, 1.24)), t - d * .32 + V((0, 0, 1.25))], .22, .22, WALL)]
            q = hinge.lerp(mid, .35)
            o += [beam([q + V((0, 0, .4)), q + V((0, 0, 1.75))], .06, .06, TRIM, up=UY), turned(q, [(1.62, .06), (1.66, .17), (1.74, .17), (1.78, .06)], TRIM, 8)]
        o.append(beam([(.0, -4.3, .60), (.62, 0, .60), (.0, 4.3, .60)], .24, .035, WOOD))
        sg_plain("town_lock_gate", o)
        # ---------------- the lock's side: 12 m of dressed wall, 0.8 thick, coping at 1.0
        o = [beam([(-6, 0, -.32), (6, 0, -.32)], .40, 1.28, SLATE, bev=.02)]
        for i in range(8):
            o.append(beam([(-6 + 1.5 * i + .015, 0, .93), (-6 + 1.5 * (i + 1) - .015, 0, .93)], .50, .10, GRIT, bev=.04))
        rr = __import__("random").Random(9)
        for j, z in enumerate((-.70, -.18, .34)):
            for i in range(10):
                if rr.random() < .55:
                    a = -5.98 + 1.2 * i + (.5 if j % 2 else 0)
                    for s in (1, -1):
                        o.append(beam([(a, s * .40, z), (min(a + 1.12, 5.98), s * .40, z)], .045, .23, GRIT if rr.random() < .4 else SLATE, bev=.04))
        for x in (-4.2, 4.2):
            o.append(turned((x, 0, 1.0), [(-.1, .20), (.28, .14), (.34, .22), (.44, .22), (.50, .10)], TRIM, 9))
        sg_plain("town_lock_wall", o)


_oni_town()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
