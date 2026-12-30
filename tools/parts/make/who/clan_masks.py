"""The four masks a clan can pick (clan.gd MASKS), to hang on a fort gate, and the iron plate they hang on.
Metres, true size, front to -y here (+Z in the file). Origin: the middle of the back, which lies on the plate."""


def _oni_masks():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    sg_paint({"cloth_bone": "DCD3BE", "iron_grey": "A9A08E", "shadow": "17181D", "cloth_soot": "A3392B", "blood_dark": "A3392B", "steel": "B08D48", "robe_charcoal": "2E2C36", "iron_black": "2C3148",
              "cloth_slate": "46527A", "bone_ivory": "A88B57", "leather": "6E5440", "iron_dark": "4A4A58"})
    N = sg_builder("cm")
    beam, turned, ball, nm = N.beam, N.turned, N.ball, N.nm
    PALE, SHADE, INK, MARK, CORD, BRASS, DARK, TRIM, NAVY, STRAW, WOOD, FEATHER = "cloth_bone", "iron_grey", "shadow", "cloth_soot", "blood_dark", "steel", "robe_charcoal", "iron_black", "cloth_slate", "bone_ivory", "leather", "iron_dark"
    UY = V((0, 1, 0))

    def put(name, o):
        """On a mask the small marks are the face, so a light version keeps them; what it leaves out is chosen below."""
        for q in o:
            if "trifle" in q:
                del q["trifle"]
        sg_plain(name, o)

    def lerp(tab, z):
        for (z0, a), (z1, b) in zip(tab, tab[1:]):
            if z <= z1:
                t = min(max((z - z0) / (z1 - z0), 0), 1)
                return a + (b - a) * t
        return tab[-1][1]

    def shell(prof, mat, p=2.2, nz=None, nu=None):
        """A bulging face: prof [(z, half width, depth)] from the chin up. Returns the skin and its surface point S(u, z, lift), u from -1 to 1."""
        nu = nu or (6 if SG_LOW else 12)
        W, D = [(z, w) for z, w, d in prof], [(z, d) for z, w, d in prof]
        S = lambda u, z, up=0.0: V((u * lerp(W, z), -(lerp(D, z) * (1 - abs(u) ** p) ** .5 + .012 + up), z))
        rows = []
        for z, w, d in prof:
            us = [-1 + 2 * i / nu for i in range(nu + 1)]
            rows.append([S(sin(u * pi / 2), z) for u in us] + [V((w, 0, z)), V((-w, 0, z))])
        return sg_solid(sg_grid(nm(), rows, mat, closed=True, hint=None)), S

    def stroke(S, pts, r, mat, up=.004):
        """A brushed mark lying on the face through (u, z) points."""
        r = r if isinstance(r, (list, tuple)) else [r * .35] + [r] * (len(pts) - 2) + [r * .35]
        return sg_sweep(nm(), [S(u, z, up) for u, z in pts], r, mat, 5)

    def cords(x, z, drop=.30):
        """The clan's cord: a knot at each side and two tails. All in one named colour, for the game to tint."""
        o = []
        for s in (1, -1):
            c = V((s * x, -.045, z))
            o += [ball(c, .042, CORD, 8, 5), sg_sweep(nm(), [c, c + V((s * .045, -.012, -drop * .45)), c + V((s * .035, -.005, -drop))], [.016, .015, .015], CORD, 5),
                  turned(c + V((s * .035, -.005, -drop)), [(-.105, .030), (-.085, .034), (-.01, .020), (.015, .024), (.03, .010)], CORD, 7)]
        return o

    # ---------------- the fox
    f, S = shell([(-.335, .035, .115), (-.31, .062, .165), (-.25, .085, .195), (-.17, .115, .190), (-.09, .185, .150), (0, .245, .125), (.09, .262, .115), (.17, .240, .095), (.235, .185, .060), (.262, .10, .03)], PALE)
    o = [f]
    for s in (1, -1):
        for k, (w, m, dy) in enumerate(((1, PALE, 0), (.56, MARK, -.032))):  # the ears
            b, t = V((s * .165, -.045 + dy, .16)), V((s * .235, -.035 + dy * .8, .345))
            c = b.lerp(t, .5) + V((s * .012, -.012, 0))
            o.append(sg_sweep(nm(), [b, c, t - V((0, 0, .02 if k else 0))], [.088 * w, .058 * w, .010], m, 6, up=UY, flat=.45))
        o += [stroke(S, [(s * .24, -.035), (s * .48, .010), (s * .80, .075)], [.010, .021, .006], INK), stroke(S, [(s * .18, -.010), (s * .46, .048), (s * .84, .118)], [.006, .013, .004], MARK),
              stroke(S, [(s * .20, .115), (s * .34, .150), (s * .50, .155)], .017, INK)]
        for z, a in ((-.115, .86), (-.150, .84))[:1 if SG_LOW else 2]:  # whisker marks
            o.append(stroke(S, [(s * .42, z + .004), (s * .64, z + .016), (s * a, z + .040)], .009, MARK))
        o.append(stroke(S, [(s * .02, -.292), (s * .42, -.272), (s * .78, -.225)], .008, INK))
    o += [ball(S(0, -.262, .004), .030, INK, 8, 5, (1.25, .8, .8)), stroke(S, [(0, .075), (0, .135), (0, .205)], [.008, .024, .006], MARK)] + [stroke(S, [(s * .06, .085), (s * .15, .130), (s * .17, .180)], [.006, .014, .004], MARK) for s in (1, -1)]
    put("clan_mask_fox", o + cords(.262, .06))

    # ---------------- the helm: a pale face plate with a slit, under a dark helmet with a brass crescent
    f, S = shell([(-.330, .075, .085), (-.30, .125, .130), (-.21, .180, .155), (-.10, .212, .160), (.02, .225, .160), (.12, .222, .150)], PALE, 2.6)
    o = [f, beam([S(-.80, .035, -.004), S(-.42, .028, .004), S(0, .022, .004), S(.42, .028, .004), S(.80, .035, -.004)], .012, .026, INK, up=(0, 0, 1), bev=0),
         stroke(S, [(0, .02), (0, -.12), (0, -.26)], [.020, .017, .012], INK)]
    for s in (1, -1):
        for z in ((-.14, -.20) if SG_LOW else (-.115, -.165, -.215)):  # breathing slots
            o.append(stroke(S, [(s * .26, z), (s * .42, z + .004), (s * .58, z + .010)], .010, INK))
        o.append(stroke(S, [(s * .16, .085), (s * .42, .100), (s * .74, .085)], [.010, .020, .010], SHADE))
    dome, T = shell([(.075, .262, .185), (.12, .262, .190), (.18, .248, .180), (.245, .205, .145), (.295, .135, .095), (.322, .050, .04)], NAVY, 2.3)
    o.append(dome)
    for u in ((-.5, 0, .5) if SG_LOW else (-.72, -.38, 0, .38, .72)):
        o.append(stroke(T, [(u, .10), (u, .20), (u * .8, .30)], [.011, .011, .009], TRIM))
    o.append(sg_sweep(nm(), [T(u, .085, .012) for u in (-1, -.8, -.4, 0, .4, .8, 1)], [.022, .026, .030, .032, .030, .026, .022], TRIM, 6))
    for s in (1, -1):  # turned-back wings and the neck guard
        o.append(beam([(s * .245, -.075, .055), (s * .315, -.125, .085), (s * .340, -.115, .165)], [.060, .060, .045], .012, NAVY, up=(-s, -.6, .4), bev=0))
        for k in range(3):
            z = .03 - .072 * k
            o.append(beam([(s * (.225 + .022 * k), -.115, z), (s * (.268 + .022 * k), -.010, z)], .012, .032, NAVY if k % 2 else TRIM, up=(0, 0, 1), bev=0))
    h = T(0, .135, .02)
    hr = [(a, h + V((sin(R(a)) * .185, -.004, .150 - cos(R(a)) * .150))) for a in (-112, -80, -45, 0, 45, 80, 112)]
    o += [sg_sweep(nm(), [p for _, p in hr], [.006, .018, .028, .036, .028, .018, .006], BRASS, 6, up=UY, flat=.45), ball(h + V((0, -.012, .0)), .034, BRASS, 8, 5, (1, .6, 1))]
    put("clan_mask_helm", o + cords(.232, -.02, .25))

    # ---------------- the reed: a wanderer's basket hat, upright reeds bound with rope, a window to look through
    n = 9 if SG_LOW else 13
    f, S = shell([(-.300, .232, .150), (-.12, .222, .150), (.06, .208, .142), (.16, .180, .122), (.225, .125, .085), (.250, .05, .04)], WOOD, 2.2)
    o = [f]
    for i in range(n):
        u = sin((-1 + 2 * i / (n - 1)) * pi / 2 * .94)
        k = 1 - .25 * abs(u)
        o.append(sg_sweep(nm(), [S(u, z, .004) for z in (-.325, -.12, .06, .16)] + [S(u * .92, .222, .006)], [.021 * k * 13 / n] * 4 + [.013 * k * 13 / n], STRAW if i % 2 else PALE, 5))
    for z, r in ((-.235, .021), (.125, .019)):
        for d in ((.017,) if SG_LOW else (0, .034)):
            o.append(sg_sweep(nm(), [S(u, z + d, .020) for u in (-1, -.82, -.45, 0, .45, .82, 1)], r * .8, DARK, 6))
    o.append(beam([S(-.62, .015, .010), S(-.32, .015, .020), S(0, .015, .022), S(.32, .015, .020), S(.62, .015, .010)], .012, .046, INK, up=(0, 0, 1), bev=0))
    for u in ((-.3, 0, .3) if SG_LOW else (-.42, -.21, 0, .21, .42)):
        o.append(sg_sweep(nm(), [S(u, -.035, .034), S(u, .065, .034)], .010, STRAW, 5))
    for s, L in ((-1, .30), (0, .345), (1, .30)):  # three reeds standing out of the crown, as on the crest
        a = V((s * .045, -.05, .20))
        b = V((s * .125, -.055, L))
        o += [sg_sweep(nm(), [a, a.lerp(b, .6), b], [.017, .016, .014], STRAW, 6), sg_sweep(nm(), [b - (b - a) * .30, b - (b - a) * .10, b + (b - a) * .10, b + (b - a) * .22], [.016, .032, .030, .008], WOOD, 6)]
    put("clan_mask_reed", o + cords(.232, .10, .27))

    # ---------------- the crow: a black tengu with a great beak, feathers swept up at both sides
    f, S = shell([(-.265, .070, .080), (-.22, .125, .115), (-.12, .180, .140), (0, .215, .145), (.09, .220, .135), (.17, .185, .105), (.225, .110, .060), (.245, .045, .03)], DARK)
    o = [f]
    q = S(0, .035, -.05)
    top = [q, q + V((0, -.085, -.010)), q + V((0, -.160, -.070)), q + V((0, -.185, -.150)), q + V((0, -.175, -.205))]
    o.append(sg_sweep(nm(), top, [.088, .076, .054, .030, .008], BRASS, 8))
    low = [q + V((0, .0, -.070)), q + V((0, -.075, -.095)), q + V((0, -.130, -.155))]
    o.append(sg_sweep(nm(), low, [.062, .046, .012], WOOD, 7))
    for s in (1, -1):
        o += [ball(S(s * .50, .055, .000), .034, BRASS, 8, 5, (1.2, .6, .9)), ball(S(s * .48, .054, .018), .015, INK, 6, 4),
              stroke(S, [(s * .20, .075), (s * .50, .118), (s * .88, .150)], [.014, .025, .010], FEATHER, .010), stroke(S, [(s * .40, -.075), (s * .62, -.045), (s * .84, .000)], .012, MARK), stroke(S, [(s * .44, -.120), (s * .64, -.095), (s * .84, -.055)], .010, MARK)]
        for k, (a, L) in enumerate(((66, .20), (38, .235), (10, .22), (-20, .175))):  # the wing feathers
            b = V((s * .165, -.030 - .008 * k, .115 - .075 * k))
            d = V((s * cos(R(a)), 0, sin(R(a))))
            o.append(sg_sweep(nm(), [b, b + d * L * .55 + V((0, -.012, 0)), b + d * L * .88, b + d * L], [.030, .046, .034, .008], (FEATHER, TRIM)[k % 2], 6, up=UY, flat=.32))
    o.append(turned(V((0, -.085, .205)), [(-.02, .060), (.0, .066), (.04, .062), (.055, .030)], TRIM, 6))  # the little cap a mountain monk wears
    put("clan_mask_crow", o + cords(.205, -.075, .20))

    # ---------------- the plate, for gates that have none of their own; its front is at 0.07
    sg_paint({"bone_ivory": "B99A66"})  # a light warm board, so that pale and black masks both stand out
    o = [beam([(0, -.033, -.33), (0, -.033, .33)], .34, .033, STRAW, up=UY, bev=0)]
    for s in (1, -1):
        o += [beam([(s * .335, -.036, -.35), (s * .335, -.036, .35)], .028, .036, TRIM, up=UY, bev=0), beam([(-.36, -.036, s * .325), (.36, -.036, s * .325)], .036, .028, TRIM, bev=0)]
    for x in (-.335, .335):
        for z in (-.325, .325):
            o.append(ball((x, -.072, z), .024, BRASS, 7, 4, (1, .6, 1)))
    put("clan_plate", o)


_oni_masks()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
