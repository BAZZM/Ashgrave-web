"""Dungeon pieces (batch 12): the halls' doors, levers, logs, lanterns and statues. Sizes and pivots are those of the boxes they replace
(dungeon_build.gd and dungeon_piece_*.gd). Here x is right, -y is the front (+Z in the file), z is up."""


def _oni_hall():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    sg_paint({"leather": "6E5440", "robe_charcoal": "34303A", "iron_grey": "77746C", "iron_dark": "5B5D66", "leather": "6E5440", "bone_ivory": "A08457", "cloth_bone": "D8CFBC",
              "blood_dark": "8E3A2C", "verdigris": "4F7A6B", "ember": "FFD48A", "iron_black": "33343F", "steel": "9A8250", "shadow": "17181D"})
    WOOD, DARK, STONE, STONE2, ROPE, PAPER, RED, GLOW, BRASS = "leather", "robe_charcoal", "iron_grey", "iron_dark", "bone_ivory", "cloth_bone", "blood_dark", "ember", "steel"
    UPY = V((0, 1, 0))
    n_ = [0]

    def nm():
        n_[0] += 1
        return f"hp{n_[0]}"
    beam = lambda path, w, h, mat, **k: sg_beam(nm(), path, w, h, mat, **k)
    turned = lambda c, prof, mat, seg=12, **k: sg_turned(nm(), c, prof, mat, seg, **k)

    def lash(c, half, r, turns=3, axis="z", mat=ROPE):
        """Rope wound round a timber: `half` its half sizes across (a, b)."""
        a, b = half
        pts = []
        for i in range(turns * 8 + 1):
            q = 2 * pi * i / 8 + pi / 8
            m = max(abs(sin(q)), abs(cos(q)))
            u, v, w = sin(q) / m * a * .97, cos(q) / m * b * .97, (i / 8 - turns / 2) * r * 1.9
            pts.append(V(c) + (V((u, v, w)) if axis == "z" else V((w, u, v)) if axis == "x" else V((u, w, v))))
        return sg_sweep(nm(), pts, r, mat, 5, up=lambda p: (p - V(c)), cap=True)

    # ================================================================ sliding door: a pair of leaves, each from the middle of the door outward
    H, HW = 3.2, 1.2
    for side, sg in (("l", -1), ("r", 1)):
        x = lambda u: sg * (.012 + (HW - .024) * u)
        o = [beam([(x(.045), 0, .01), (x(.045), 0, H - .01)], .052, .052, DARK, up=UPY), beam([(x(.955), 0, .01), (x(.955), 0, H - .01)], .052, .052, DARK, up=UPY)]
        for z, h in ((.07, .062), (.80, .050), (H - .07, .062)):
            o.append(beam([(x(.02), 0, z), (x(.98), 0, z)], .046, h, DARK))
        o.append(beam([(x(.06), 0, .435), (x(.94), 0, .435)], .024, .330, WOOD))
        for u in (.35, .65):
            o.append(beam([(x(u), 0, .12), (x(u), 0, .76)], .040, .022, DARK, up=UPY))
        o.append(beam([(x(.06), 0, 1.97), (x(.94), 0, 1.97)], .010, 1.14, PAPER, bev=.004))
        for u in (.30, .52, .74):
            o.append(beam([(x(u), 0, .82), (x(u), 0, H - .10)], .030, .015, DARK, up=UPY, bev=.005))
        for z in (1.28, 1.74, 2.20, 2.66):
            o.append(beam([(x(.06), 0, z), (x(.94), 0, z)], .030, .015, DARK, bev=.005))
        for f in (1, -1):
            c = V((x(.13), f * .050, 1.18))
            o.append(sg_sweep(nm(), [c + V((sin(a) * .050, 0, cos(a) * .075)) for a in np.linspace(0, 2 * pi, 15)], .012, BRASS, 5, up=UPY, cap=False))
        sg_plain("hall_door_" + side, o)
    # the paper seal across the leaves; origin in its middle, one slip a side of the door
    o = []
    for f in (-1, 1):
        o.append(beam([(0, f * .090, -.575), (0, f * .092, 0), (0, f * .090, .575)], [.215, .222, .215], .010, PAPER, up=UPY, bev=.004))
        o.append(sg_sweep(nm(), [V((sin(R(a)) * .135, f * .106, .16 - cos(R(a)) * .145)) for a in range(28, 333, 20)], [.006] + [.020] * 14 + [.006], "verdigris", 6, up=UPY, flat=.5))
        o.append(sg_sweep(nm(), [V((-.02, f * .106, -.10)), V((.005, f * .106, -.25)), V((-.01, f * .106, -.42))], [.022, .026, .006], "verdigris", 6, up=UPY, flat=.5))
        for z in (.535, -.535):
            o.append(beam([(-.235, f * .092, z), (.235, f * .092, z)], .020, .024, RED, bev=.006))
    sg_plain("hall_door_seal", o)

    # ================================================================ the hung gate (origin at its top) and the counterweight that lifts it
    o = []
    for i in range(6):
        x = -1.1 + 2.2 * i / 5
        o.append(beam([(x, 0, -.02), (x, 0, -2.98), (x, 0, -3.18)], [.068, .068, .018], [.068, .068, .018], WOOD, up=UPY))
    for z in (-.20, -1.05, -1.90, -2.72):
        o.append(beam([(-1.2, 0, z), (1.2, 0, z)], .092, .078, DARK))
        o.append(sg_studs(nm(), [(V((-1.1 + 2.2 * i / 5, -.090, z)), V((0, -1, 0))) for i in range(6)] + [(V((-1.1 + 2.2 * i / 5, .090, z)), V((0, 1, 0))) for i in range(6)], .034, .022, BRASS, 6))
    sg_plain("hall_gate", o)
    o = []
    for sg in (1, -1):
        o += [beam([(sg * .62, 0, 0), (sg * .60, 0, 3.12)], .105, .105, WOOD, up=UPY), turned((sg * .62, 0, 0), [(0, .19), (.16, .19), (.22, .15)], STONE, 12, sq=.8), lash((sg * .60, 0, 2.86), (.112, .112), .018)]
    o += [beam([(-.92, 0, 3.24), (.92, 0, 3.24)], .15, .10, DARK), beam([(-.60, 0, 2.62), (.60, 0, 2.62)], .055, .055, WOOD)]
    o.append(sg_solid(sg_grid(nm(), [[V((x, sin(a) * r, 3.02 + cos(a) * r)) for a in [2 * pi * j / 14 for j in range(14)]] for x, r in ((-.12, .02), (-.12, .15), (-.07, .15), (-.03, .11), (.03, .11), (.07, .15), (.12, .15), (.12, .02))], BRASS, closed=True, hint=None)))
    sg_plain("hall_counterweight_frame", o)
    o = [turned((0, 0, 0), [(-.36, .24), (-.35, .30), (-.24, .345), (.20, .335), (.33, .27), (.35, .18)], STONE, 12, sq=.35),
         sg_sweep(nm(), [V((0, 0, z)) for z in (.40, 1.4, 2.4, 3.35)], .026, ROPE, 6)]
    o += [sg_rope(nm(), [V((sin(2 * pi * i / 20) * .352, cos(2 * pi * i / 20) * .352, z)) for i in range(21)], .032, ROPE, WOOD, 5, strands=2, closed=True) for z in (.10,)]
    for k in range(4):
        a = pi / 4 + pi / 2 * k
        o.append(sg_sweep(nm(), [V((sin(a) * .352, cos(a) * .352, .10)), V((sin(a) * .300, cos(a) * .300, .335)), V((0, 0, .47))], .024, ROPE, 6))
    o.append(sg_ball(nm(), V((0, 0, .47)), .055, ROPE, 8, 5))
    sg_plain("hall_counterweight", o)

    # ================================================================ lever: a stone foot, and an arm that turns about its own origin
    o = [turned((0, 0, 0), [(0, .31), (.10, .31), (.13, .27), (.36, .24), (.42, .20)], STONE, 12, sq=.85)]
    for sg in (1, -1):
        o.append(beam([(0, sg * .125, .28), (0, sg * .125, .60)], .080, .035, DARK, up=UPY))
    o.append(sg_sweep(nm(), [V((0, y, .50)) for y in (-.20, -.19, .19, .20)], [.030, .045, .045, .030], BRASS, 8))
    sg_plain("hall_lever_base", o)
    o = [sg_sweep(nm(), [V((0, 0, z)) for z in (-.06, -.04, .35, .74, .80)], [.050, .066, .054, .044, .040], WOOD, 8, up=UPY), lash((0, 0, .58), (.050, .050), .014, 5, mat=RED),
         sg_ball(nm(), V((0, 0, .92)), .100, "verdigris", 10, 7), sg_band(nm(), .80, .062, .030, BRASS)]
    sg_plain("hall_lever_arm", o)

    # ================================================================ balance log: a 2 m middle that repeats, and an end. 0.9 m wide; it runs along Z in the file, walked on at y 0
    prof = [(-.36, 0), (-.44, -.05), (-.45, -.18), (-.38, -.36), (-.22, -.48), (0, -.52), (.22, -.48), (.38, -.36), (.45, -.18), (.44, -.05), (.36, 0), (.13, .000), (-.13, .000)]
    bark = lambda r, c: ROPE if c in (10, 11, 12) else WOOD if c % 3 else DARK
    wob = lambda j, y: 1 + .035 * sin(j * 2.1 + 3 * pi * y) * (0 < j < 10)
    rows = [[V((x * wob(j, y), y, z * wob(j, y))) for j, (x, z) in enumerate(prof)] for y in (-1, -.5, 0, .5, 1)]
    for r_ in (rows[0], rows[-1]):
        r_[:] = [V((x, r_[0].y, z)) for x, z in prof]
    sg_plain("hall_log_mid", [sg_solid(sg_grid(nm(), rows, bark, closed=True, hint=None))])
    ctr = V((0, .5, -.24))
    e_ = [[V((x, -.05, z)) for x, z in prof], [V((x, .44, z)) for x, z in prof]] + [[V((x * k, y, -.24 + (z + .24) * k)) for x, z in prof] for k, y in ((.93, .50), (.62, .505), (.56, .495), (.30, .505), (.24, .495), (.01, .50))]
    sg_plain("hall_log_end", [sg_solid(sg_grid(nm(), e_, lambda r, c: bark(r, c) if r < 2 else WOOD if r in (3, 5) else ROPE, closed=True, hint=None)),
                              sg_solid(sg_grid(nm(), [[V((x * k, y, -.25 + (z + .25) * k)) for x, z in prof] for y, k in ((-.09, 1.0), (-.08, 1.05), (-.03, 1.07), (.0, 1.03), (.03, 1.07), (.08, 1.07), (.11, 1.03), (.14, 1.07), (.19, 1.05), (.20, 1.0))], ROPE, closed=True, hint=None))])
    o = [sg_sweep(nm(), [V((0, 0, z)) for z in (-1.2, 0, 1.0, 1.18)], [.075, .070, .062, .050], WOOD, 8, up=UPY), lash((0, 0, .55), (.066, .066), .018, 4, mat=RED), sg_turned(nm(), (0, 0, 1.17), [(0, .10), (.05, .10), (.10, .03)], DARK, 8, sq=.7)]
    sg_plain("hall_log_post", o)
    # the swinging weight: origin where it hangs, the bob 3.3 m below
    o = [sg_sweep(nm(), sg_curve([V((0, 0, .10)), V((0, 0, -1.5)), V((0, 0, -2.98))], 5), .036, ROPE, 6), beam([(-.80, 0, .10), (.80, 0, .10)], .11, .11, WOOD, end=ROPE), lash((0, 0, .10), (.115, .115), .022, 4, axis="x"),
         turned((0, 0, -3.30), [(-.36, .15), (-.35, .22), (-.18, .325), (.12, .325), (.28, .22), (.34, .10)], "iron_black", 14), turned((0, 0, -3.30), [(-.10, .30), (-.10, .352), (.02, .352), (.02, .30)], BRASS, 14),
         sg_sweep(nm(), [V((sin(a) * .075, 0, -2.93 + cos(a) * .075)) for a in np.linspace(0, 2 * pi, 11)], .020, "iron_black", 6, up=UPY, cap=False)]
    sg_plain("hall_log_weight", o)

    # ================================================================ lanterns
    def roof(c, r, h, mat, sq=1.0):
        return turned(c, [(0, r * .86), (.015, r), (.055, r * .98), (.055 + h * .35, r * .52), (.055 + h * .72, r * .22), (.055 + h * .80, r * .24), (.055 + h, .01)], mat, 16, sq=sq)
    for tag, foot in (("", .20), ("_lit", .34)):  # the post for a puzzle lantern: its paper light is a part of its own
        o = [turned((0, 0, 0), [(0, foot), (.10, foot), (.15, foot * .72)], STONE, 12, sq=.8), beam([(0, 0, .12), (0, 0, 1.50)], .058, .058, WOOD, up=UPY), beam([(-.23, 0, 1.49), (.23, 0, 1.49)], .23, .030, DARK), roof((0, 0, 2.00), .31, .22, DARK)]
        for sx in (1, -1):
            o.append(beam([(sx * .19, 0, 1.30), (sx * .035, 0, 1.12)], .026, .026, WOOD, up=UPY))
            for sy in (1, -1):
                o.append(beam([(sx * .195, sy * .195, 1.50), (sx * .195, sy * .195, 2.03)], .020, .020, DARK, up=UPY, bev=.006))
        sg_plain("hall_lantern_post" + tag, o)
    sg_plain("hall_lantern_light", [turned((0, 0, 0), [(-.22, .10), (-.215, .145), (-.10, .178), (0, .185), (.10, .178), (.215, .145), (.22, .10)], GLOW, 12, sq=.45)]
             + [turned((0, 0, 0), [(z - .010, .15), (z - .008, .193), (z + .008, .193), (z + .010, .15)], WOOD, 12, sq=.45) for z in (-.10, .10)])
    o = [turned((0, 0, 0), [(0, .25), (.12, .25), (.17, .20), (.20, .13)], STONE, 12, sq=.8), turned((0, 0, 0), [(.18, .105), (.30, .085), (.60, .075), (.95, .085), (1.10, .13)], STONE, 12), turned((0, 0, 0), [(1.09, .15), (1.15, .27), (1.23, .27), (1.24, .20)], STONE, 12, sq=.8),
         turned((0, 0, 0), [(1.22, .13), (1.24, .150), (1.57, .150), (1.59, .13)], GLOW, 12, sq=.9), roof((0, 0, 1.56), .37, .36, STONE2, .9)]
    for sx in (1, -1):
        for sy in (1, -1):
            o.append(beam([(sx * .155, sy * .155, 1.22), (sx * .155, sy * .155, 1.60)], .034, .034, STONE, up=UPY))
    sg_plain("hall_lantern_stand", o)

    # ================================================================ pressure plate (1.6 m), bell, gong, lock charms
    o = [beam([(-.80, 0, .08), (.80, 0, .08)], .80, .080, STONE, bev=.035), sg_sweep(nm(), [V((x * .64, y * .64, .160)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .028, BRASS, 4, flat=.5),
         sg_sweep(nm(), [V((sin(R(a)) * .36, -cos(R(a)) * .36, .160)) for a in range(28, 333, 16)], [.012] + [.044] * 18 + [.012], "verdigris", 6, up=V((0, 0, 1)), flat=.45)]
    sg_plain("hall_plate", o)
    sg_plain("hall_bell", [turned((0, 0, 0), [(-.13, .16), (-.17, .225), (-.17, .250), (-.12, .245), (-.05, .205), (.06, .175), (.13, .13), (.165, .05)], BRASS, 14), turned((0, 0, 0), [(-.09, .20), (-.09, .238), (-.06, .228), (-.06, .19)], DARK, 14),
                           sg_sweep(nm(), [V((sin(a) * .045, 0, .195 + cos(a) * .045)) for a in np.linspace(0, 2 * pi, 11)], .015, BRASS, 6, up=UPY, cap=False), sg_sweep(nm(), [V((0, 0, .05)), V((0, 0, -.19))], .014, DARK, 6), sg_ball(nm(), V((0, 0, -.20)), .045, RED, 8, 5)])
    disc = lambda prof, mat, seg=20: sg_solid(sg_grid(nm(), [[V((sin(2 * pi * j / seg) * r, y, cos(2 * pi * j / seg) * r)) for j in range(seg)] for y, r in prof], mat, closed=True, hint=None))
    sg_plain("hall_gong", [disc([(.045, .01), (.045, .42), (.050, .47), (.020, .485), (-.030, .475), (-.046, .44), (-.030, .40), (-.034, .17), (-.075, .12), (-.085, .01)], lambda r, c: BRASS if r in (3, 4, 5, 7, 8) else WOOD if r < 3 else "bone_ivory")]
             + [sg_sweep(nm(), [V((sg * .27, 0, .37)), V((sg * .30, 0, .68))], .018, RED, 6) for sg in (1, -1)])
    o = []
    for sg in (1, -1):
        o += [beam([(sg * .64, 0, -.95), (sg * .62, 0, .72)], .055, .055, WOOD, up=UPY), beam([(sg * .64, -.20, -.93), (sg * .64, .20, -.93)], .060, .040, DARK), lash((sg * .62, 0, .55), (.060, .060), .015)]
    o.append(beam([(-.86, 0, .80), (-.45, 0, .74), (.45, 0, .74), (.86, 0, .80)], .070, .060, DARK))
    sg_plain("hall_gong_frame", o)

    # ================================================================ stone guards: a crossbowman and a swordsman, one figure with two sets of arms
    def guard():
        o = [turned((0, 0, 0), [(0, .50), (.12, .50), (.16, .45), (.30, .43), (.33, .36)], STONE2, 12, sq=.85)]
        o.append(turned((0, 0, 0), [(.30, .33), (.34, .35), (.62, .30), (.95, .235), (1.06, .22)], STONE, 14))  # the robe
        o.append(turned((0, 0, 0), [(1.00, .25), (1.03, .262), (1.13, .262), (1.16, .25)], STONE2, 14))
        o.append(turned((0, 0, 0), [(1.10, .22), (1.22, .27), (1.42, .30), (1.56, .25), (1.64, .13), (1.70, .10)], STONE, 14))
        o.append(turned((0, -.01, 0), [(1.64, .09), (1.70, .135), (1.80, .155), (1.92, .145), (2.02, .08), (2.04, .01)], STONE, 12))
        o.append(turned((0, -.005, 0), [(1.90, .12), (1.875, .265), (1.89, .275), (1.97, .16), (2.08, .06), (2.12, .01)], STONE2, 14))  # hat
        for sg in (1, -1):
            o.append(sg_solid(sg_grid(nm(), [[V((sg * (.25 + .17 * t + (.03 if e else 0) * 1), -.17 + .34 * u, 1.60 - .30 * t + .05 * sin(pi * u) - .0 * e)) + V((sg * .045 * e, 0, .03 * e)) for u in (0, .25, .5, .75, 1)] + [V((sg * (.25 + .17 * t), -.17 + .34 * u, 1.565 - .30 * t + .05 * sin(pi * u))) for u in (1, .75, .5, .25, 0)] for t, e in ((0, 0), (.33, 1), (.36, 0), (.66, 1), (.70, 0), (1, 1))], STONE2, closed=True, hint=None)))
        return o
    arm = lambda pts, r0=.075: sg_sweep(nm(), sg_curve([V(p) for p in pts], 5), [r0, r0 * 1.05, r0, r0 * .85, r0 * .72, r0 * .8], STONE, 8)
    o = guard()
    for sg in (1, -1):
        o.append(arm([(sg * .28, 0, 1.46), (sg * .33, -.12, 1.32), (sg * .07, -.36, 1.46)]))
    o += [beam([(0, -.16, 1.50), (0, -.90, 1.50)], .048, .048, WOOD), sg_sweep(nm(), sg_curve([V((-.64, -.42, 1.50)), V((-.36, -.56, 1.51)), V((0, -.62, 1.51)), V((.36, -.56, 1.51)), V((.64, -.42, 1.50))], 10), [.020, .036, .044, .036, .020], WOOD, 6, up=V((0, 0, 1))),
          sg_sweep(nm(), [V((-.63, -.42, 1.50)), V((0, -.27, 1.555)), V((.63, -.42, 1.50))], .009, ROPE, 4)]
    sg_plain("hall_statue_archer", o)
    sg_plain("hall_statue_eye", [sg_ball(nm(), V((sg * .060, -.150, 1.815)), .026, GLOW, 8, 5, (1.3, .8, .7)) for sg in (1, -1)])
    o = guard()
    for sg in (1, -1):
        o.append(arm([(sg * .28, 0, 1.46), (sg * .31, -.14, 1.32), (sg * .03, -.30, 1.40)]))
    sg_plain("hall_statue_guard", o)
    sg_plain("hall_statue_sword", [sg_blade(nm(), .06, 1.15, .085, .06, main=BRASS, edge=BRASS, spine=BRASS, thick=.016, tip=.16, n=7), sg_band(nm(), .035, .085, .022, BRASS, 10), sg_sweep(nm(), [V((0, 0, -.22)), V((0, 0, .03))], [.026, .030], DARK, 8), sg_band(nm(), -.225, .036, .022, BRASS)])

    # ================================================================ chest: a body and a lid on its own hinge line
    o = [beam([(-.55, 0, .34), (.55, 0, .34)], .345, .235, WOOD, bev=.03)] + [beam([(sg * .44, 0, .05), (sg * .44, 0, .585)], .365, .055, DARK, up=(1, 0, 0), bev=.012) for sg in (1, -1)] + [beam([(-.57, 0, .09), (.57, 0, .09)], .362, .035, DARK)]
    o += [sg_studs(nm(), [(V((sg * .44, -.364, z)), V((0, -1, 0))) for sg in (1, -1) for z in (.20, .34, .48)], .026, .018, BRASS, 6)]
    sg_plain("hall_chest", o)
    lid = [[V((x, .37 * -cos(a) - .37, .62 * 0 + .20 * sin(a) ** .8 if 0 < a < pi else 0)) for a in np.linspace(0, pi, 9)] + [V((x, .37 * c - .37, -.03)) for c in (1, .3, -.3, -1)] for x in (-.58, -.565, .565, .58)]
    o = [sg_solid(sg_grid(nm(), lid, WOOD, closed=True, hint=None))]
    for sg in (1, -1):
        o.append(sg_solid(sg_grid(nm(), [[V((x, -.39 * cos(a) - .37, .222 * sin(a) ** .8 if 0 < a < pi else -.02)) for a in np.linspace(0, pi, 9)] + [V((x, .1 * c - .37, .05)) for c in (1, -1)] for x in (sg * .44 - .055, sg * .44 + .055)], DARK, closed=True, hint=None)))
    o += [beam([(0, -.765, -.10), (0, -.765, .08)], .085, .020, BRASS, up=UPY), sg_ball(nm(), V((0, -.790, -.03)), .034, RED, 8, 5)]
    sg_plain("hall_chest_lid", o)


_oni_hall()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
