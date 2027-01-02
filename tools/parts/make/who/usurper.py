"""The Usurper King (after the throne ending): the last heir, in the Regent's plates, and the crown put on over the travelling hood. Round
its band hang the letters that heir wrote to the next one. Who wears it: `guardian5@at_throne`, tools/tailor_places.py."""


def _oni_usurper():
    V, sin, cos, R = _sV, _sm.sin, _sm.cos, _sR
    UP = V((0, 0, 1))
    h = SgHead("usc", {"iron_grey": "A08550", "iron_dark": "4A4038", "cloth_bone": "D8CCB0", "blood_dark": "7E2F2A", "ember": "FFB347"})
    Z = 1.800
    h.lathe([(Z - .012, .136), (Z - .018, .158), (Z + .004, .164), (Z + .030, .158), (Z + .040, .166), (Z + .048, .160), (Z + .046, .134)],
            lambda r, c: "iron_dark" if r == 2 else "iron_grey", 24)

    def point(a, L, W, lean):
        """One tine: a long leaf, hammered out of the band, with a ridge."""
        d = V((sin(R(a)), -cos(R(a)) * 1.12, 0)).normalized()
        up = (UP + d * lean).normalized()
        ax, p = UP.cross(d), h.p(a, .158, Z + .030)
        half = [(0, .5), (.18, .62), (.45, 1), (.72, .62), (1, .02)]
        pts = [(w * W, z * L) for z, w in half] + [(-w * W, z * L) for z, w in half[::-1]]
        ring = lambda k, t: [p + ax * x * k + up * (L * .42 + (z - L * .42) * k) + d * t for x, z in pts]
        h.add(sg_grid, [ring(.03, -.016), ring(.82, -.007), ring(1, 0), ring(.82, .007), ring(.03, .016)], lambda r, c: "iron_grey" if r in (1, 2) else "iron_dark", closed=True)

    for a, L in ((38, .185), (-38, .185), (76, .150), (-76, .095), (116, .130), (-116, .130), (180, .150)):  # one is snapped short
        point(a, L, .034, .22)
    # the Regent's moon, over the brow, and the one coal the first brother carried down the hill
    moon = [V((sin(R(a)) * .172, h.hy - .190, Z + .205 - cos(R(a)) * .172)) for a in range(-118, 119, 14)]
    n = len(moon) - 1
    h.add(sg_sweep, moon, [.004 + .026 * sin(3.14159 * i / n) ** .8 for i in range(n + 1)], "iron_grey", 8, flat=.45, up=V((0, 1, 0)))
    h.add(sg_ball, V((0, h.hy - .200, Z + .030)), .030, "ember", 10, 6, (1, .7, 1))
    # the letters, folded long, tied on with red thread
    for a, L, sw in ((58, .250, 5), (80, .190, 8), (-62, .220, -6), (-88, .270, -9), (140, .230, 4), (-146, .200, -4)):
        d = V((sin(R(a)), -cos(R(a)) * 1.12, 0)).normalized()
        ax = UP.cross(d)
        rows = []
        for i in range(6):
            t = i / 5
            p = h.p(a + sw * t, .168 + .050 * t ** .7 + .010 * sin(t * 9), Z - .004 - L * t)
            rows.append([p - ax * .024, p - ax * .008 + d * .003, p + ax * .008 + d * .003, p + ax * .024])
        back = [[q - d * .006 for q in r] for r in rows]
        h.add(sg_grid, rows + back[::-1], lambda r, c: "blood_dark" if c == 1 and r in (1, 2, 3) else "cloth_bone", closed=True)
        h.add(sg_ball, h.p(a, .168, Z), .014, "blood_dark", 6, 4)
    h.done("head_usurper_crown")


_oni_usurper()
