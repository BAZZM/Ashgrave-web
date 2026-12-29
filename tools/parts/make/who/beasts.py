"""The folklore creatures' own heads, tails and fur: hounds, bear, doe, rat, falcon, bog thing and the rest (two-legged, on the
one skeleton). BEASTS=gytrash,... builds only some. Fur is two materials of its own, `fur` and `fur_light`, dyed per outfit."""


def _beasts():
    V, sin, cos, pi, R = _sV, _sm.sin, _sm.cos, _sm.pi, _sR
    hy = SG_HC.y
    want = os.environ.get("BEASTS", "").split(",") if os.environ.get("BEASTS") else None
    on = lambda n: want is None or n in want
    arc = lambda u, k=1.0: max(sin(pi * u), 0) ** k
    CIV_HEX.update({"fur": "#2B2C38", "fur_light": "#4A4C5C"})
    from mathutils.bvhtree import BVHTree
    up_y, front = V((0, 1, 0)), V((0, -1, 0))

    class Beast(SgHead):
        """A head with a muzzle: one smooth loft from the back of the skull to the nose; everything else is laid on its skin."""

        def loft(self, st, mat, seg=16, n=14, pw=1.0, name="skin"):
            """st: [(y from the head's centre, z, half width, height above, height below)]; the ends close by themselves."""
            q = [[float(x[0] if hasattr(x, "__len__") else x) for x in sg_curve([V((s[k], 0, 0)) for s in st], n)] for k in range(5)]
            rows = []
            for i in range(n + 1):
                y, z, w, u, d = (q[k][i] for k in range(5))
                w, u, d = max(w, .002), max(u, .002), max(d, .002)
                row = []
                for j in range(seg):
                    a = 2 * pi * j / seg
                    s, c = sin(a), cos(a)
                    row.append(V((abs(s) ** pw * (1 if s > 0 else -1) * w, hy + y, z + abs(c) ** pw * (u if c > 0 else -d))))
                rows.append(row)
            rows = [[sum(rows[0], V()) / seg] * seg] + rows + [[sum(rows[-1], V()) / seg] * seg]
            cen = [sum(r, V()) / seg for r in rows]
            o = self.add(sg_grid, rows, mat, closed=True, hint=lambda p: p - min(cen[3:-3], key=lambda c: (c - p).length))
            self.skin_(o)
            return o

        def skin_(self, *obs):
            v, f = getattr(self, "_v", []), getattr(self, "_f", [])
            for o in obs:
                k = len(v)
                v += [w.co[:] for w in o.data.vertices]
                f += [[i + k for i in p.vertices] for p in o.data.polygons]
            self._v, self._f = v, f
            self.tree = BVHTree.FromPolygons(v, f)

        def hit(self, o, d, off=0.0):
            p, n = self.tree.ray_cast(V(o), V(d).normalized())[:2]
            if p is None:
                p, n = self.tree.find_nearest(V(o))[:2]
            if n.dot(V(d)) > 0:
                n = -n
            return p + n * off

        def fr(self, x, z, off=0.0):
            """The skin straight behind (x, z), seen from the front."""
            return self.hit((x, hy - 1, z), (0, 1, 0), off)

        def si(self, sg, y, z, off=0.0):
            """The skin at (y, z) seen from the side."""
            return self.hit((sg * 1, hy + y, z), (-sg, 0, 0), off)

        def lens(self, pts_lo, pts_hi, mat, off=.004, n=6, side=None):
            """A painted shape between two rows of points: (x, z) from the front, or (y, z) from a side."""
            f_ = (lambda q, o: self.si(side, q.x, q.y, o)) if side else (lambda q, o: self.fr(q.x, q.y, o))
            lo, hi = (sg_curve([V((*p, 0)) for p in e], n) for e in (pts_lo, pts_hi))
            g_ = [[f_(a.lerp(b, t), off) for a, b in zip(hi, lo)] for t in (0, .5, 1)]
            c = V((0, hy + .05, 1.70))
            self.add(sg_grid, g_, mat, hint=lambda p: p - c)

        def eyes(self, x0, z0, x1, z1, tall=.016, rim=.008, glow="ember", brow=None, pupil=False):
            """Two slanted glowing eyes in dark sockets, inner corner (x0, z0), outer (x1, z1)."""
            for s in (1, -1):
                m = V(((x0 + x1) / 2, (z0 + z1) / 2, 0))
                e0, e1 = V((x0, z0, 0)), V((x1, z1, 0))
                dx = (e1 - e0).normalized()
                for r_, mt, o_ in ((rim, "shadow", .003), (0, glow, .008)):
                    a, b = e0 - dx * r_, e1 + dx * r_
                    self.lens([(s * a.x, a.y), (s * m.x, m.y - tall * .45 - r_), (s * b.x, b.y)],
                              [(s * a.x, a.y), (s * m.x, m.y + tall * .75 + r_), (s * b.x, b.y)], mt, o_, 6)
                if pupil:
                    self.add(sg_ball, self.fr(s * m.x, m.y + tall * .15, .008), tall * .36, "shadow", 7, 4)
                if brow:
                    self.line([self.fr(s * x, z, .003) for x, z in ((x0 - .012, z0 + tall * .6), (m.x, m.y + tall * 1.35 + rim), (x1 + .018, z1 + tall * .9))], [.008, .015, .005], brow)

        def line(self, pts, rad, mat, n=6, sides=5, flat=.7):
            c = V((0, hy, 1.69))
            self.add(sg_sweep, sg_curve(pts, n), rad, mat, sides, flat=flat, up=lambda p: p - c, cap=False)

        def ear(self, base, tip, w, mat, inner=None, bow=(0, 0, 0), flat=.42, n=6, prof=(.75, 1.0, .92, .62, 0), face=(0, -1, 0)):
            """A flattened soft ear from base to tip, (x, y from the head's centre, z), and its mirror; `inner` is its lining."""
            for s in (1, -1):
                mir = lambda p: V((s * p[0], hy + p[1], p[2]))
                a, b, k = mir(base), mir(tip), V((s * bow[0], bow[1], bow[2]))
                path = sg_curve([a, a.lerp(b, .5) + k, b], n)
                fc = V((s * face[0], face[1], face[2])).normalized()
                self.add(sg_sweep, path, [w * p for p in prof], mat, 8, flat=flat, up=fc, cap=False)
                if inner:
                    q = [p + fc * w * flat * .62 * k_ for p, k_ in zip(path, np.interp(np.linspace(0, 1, n + 1), (0, .5, 1), (1, .95, .3)))]
                    self.add(sg_sweep, q[1:-1] + [q[-2].lerp(q[-1], .45)], [w * p * .62 for p in (.8, 1, .85, .5, 0)], inner, 6, flat=flat * .75, up=fc, cap=False)

        def tooth(self, p, d, r, mat="bone_ivory"):
            d = V(d)
            self.add(sg_sweep, [p, p + d * .55, p + d], [r, r * .8, 0], mat, 6, cap=False)

        def ruff(self, z0, r0, z1, r1, n, mat, tip, k=1.10, dy=0.0, turn=0.0, tilt=0.0):
            """A collar of whole soft clumps of fur; its lower edge is round tongues, long in the middle of each."""
            seg, rows = n * 4, []
            for t, ins in ((0, 0), (.30, 0), (.62, 0), (.86, 0), (1, 0), (.93, .030), (.4, .040)):
                row = []
                for j in range(seg):
                    an = 360 * j / seg + turn
                    b = 1 - abs(2 * ((j / 4 + .5) % 1) - 1) ** 1.5
                    r = r0 + (r1 - r0) * t ** .8 + .016 * t * (b - .5) - ins - .014 * (t == 1)
                    p = self.p(an, r, z0 + (z1 - z0) * t * (.76 + .24 * b) + tilt * cos(R(an)) * t, k)
                    p.y += dy * t
                    row.append(p)
                rows.append(row)
            self.add(sg_grid, rows, lambda r, c: "shadow" if r > 3 else tip if r == 3 else mat, closed=True,
                     hint=lambda p: p - V((0, hy, p.z - .02)))

        def nose(self, p, r, mat="shadow", sq=(1.25, .8, .85)):
            self.add(sg_ball, p, r, mat, 10, 6, sq)

    # ---------------------------------------------------------------- pieces shared by whatever has fur
    def tail(name, pts, rad, mat, tip, n=11, sides=9, bushy=True):
        """A whole tail from the seat, (x, y, z); tailor_import hangs it from the hips on the skirt's back chains."""
        path = sg_curve([V(p) for p in pts], n)
        o = [sg_sweep(name, path, rad, lambda i, j: tip if i >= n - 3 else mat, sides, up=V((1, 0, 0)), cap=False)]
        if bushy:  # clumps that lie along it, underneath and at the sides
            rr = [float(x) for x in np.interp(np.linspace(0, 1, n + 1), np.linspace(0, 1, len(rad)), rad)]
            for k, i in enumerate((3, 5, 7)):
                d = (path[i + 1] - path[i - 1]).normalized()
                for s in (1, -1):
                    a = path[i] + V((s * rr[i] * .55, .0, 0))
                    o.append(sg_sweep(f"{name}{k}{s}", [a - d * .03, a + d * .03 + V((s * rr[i] * .42, 0, 0)), a + d * .085 + V((s * rr[i] * .78, 0, -.012))],
                                      [rr[i] * .4, rr[i] * .5, 0], mat if k < 2 else tip, 6, up=V((0, 1, 0)), cap=False))
        sg_plain(name, o)

    def cuffs(name, mat, tip, bones, t0, t1, prof, tiers=2, n=7):
        """Shaggy forearms or shins: tiers of round tongues of fur round the limb."""
        o = []
        for s_, sg in (("l", 1), ("r", -1)):
            a, b = BV[f"{bones[0]}.{s_}"], BV[f"{bones[1]}.{s_}"]
            ax = (b - a).normalized()
            f0 = V((0, -1, 0)) if abs(ax.z) > .7 else V((0, 0, 1))
            f0 = (f0 - ax * f0.dot(ax)).normalized(); g0 = ax.cross(f0)
            part = []
            for k in range(tiers):
                u0, u1 = t0 + (t1 - t0) * k / tiers - (.05 if k else 0), t0 + (t1 - t0) * (k + 1) / tiers
                rows = []
                for t, of in ((0, -.022), (.14, -.006), (.5, .010), (.85, .024), (1, .018), (.92, -.004), (.5, -.010)):
                    row = []
                    for j in range(n * 4):
                        an = 2 * pi * (j / 4 + .5 * k) / n
                        bb = 1 - abs(2 * ((j / 4 + .5) % 1) - 1) ** 1.5
                        s = u0 + (u1 - u0) * t * (.72 + .28 * bb)
                        d = f0 * cos(an) + g0 * sin(an)
                        c = a + (b - a) * s
                        r = prof(s) + of + .008 * t * (bb - .5)
                        if of >= 0:
                            h_ = BODY_BVH.ray_cast(c + d * .125, -d)[0]
                            r = max(r, (h_ - c).length + .010 + of) if h_ is not None and (h_ - c).length < .12 else r
                        row.append(c + d * r)
                    rows.append(row)
                part.append(sg_grid(f"{name}{s_}{k}", rows, lambda r, c, k=k: "shadow" if r > 3 else tip if r == 3 else mat, closed=True,
                                    hint=lambda p, a=a, ax=ax: p - (a + ax * (p - a).dot(ax)) - ax * .02))
            o.append(sg_join(f"{name}{s_}", part))
        sg_plain(name, o)

    if on("fur"):
        sg_paint({"shadow": "121317", "fur": "2B2C38", "fur_light": "4A4C5C"})
        cuffs("arms_beast_fur", "fur", "fur_light", ("lowerarm", "wrist"), -.04, .92, lambda s: .060 - .008 * s, 2, 6)
        cuffs("legs_beast_fur", "fur", "fur_light", ("lowerleg", "foot"), .10, .98, lambda s: .074 + .004 * s, 2, 7)

        o = [_civ_dec(shell("tbf_shirt", sg_trunk_faces("neck"), .014, "fur", smooth=8, clear=.012), 420, .010)]
        sg_cover(o[0], sg_trunk_faces("neck"), .008)
        for k, (z0, z1, n) in enumerate(((1.16, .985, 11), (1.31, 1.115, 11), (1.405, 1.255, 10))):
            rows = []
            for t, of in ((0, .004), (.25, .022), (.6, .036), (.86, .046), (1, .038), (.9, .020), (.4, .014)):
                row = []
                for j in range(n * 4):
                    an = 2 * pi * (j / 4 + .5 * (k % 2)) / n
                    bb = 1 - abs(2 * ((j / 4 + .5) % 1) - 1) ** 1.5
                    row.append(sg_trunk(an, z0 + (z1 - z0) * t * (.72 + .28 * bb), of - (.035 * (1 - t) if k == 2 else 0) + .008 * t * (bb - .5))[0])
                rows.append(row)
            o.append(sg_grid(f"tbf_{k}", rows, lambda r, c: "shadow" if r > 3 else "fur_light" if r == 3 else "fur", closed=True, hint=lambda p: p - V((0, SG_YC, p.z - .02))))
        sg_plain("torso_beast_fur", o)

    # ================================================================ gytrash: the black hound of the moor road
    if on("gytrash"):
        h = Beast("gyt", {"fur": "2B2C38", "fur_light": "4A4C5C", "ember": "FFB347", "bone_ivory": "CFC4A8"})
        h.loft([(.135, 1.715, .040, .040, .050), (.100, 1.725, .094, .080, .100), (.010, 1.735, .112, .092, .120), (-.070, 1.722, .094, .078, .085),
                (-.120, 1.690, .062, .058, .050), (-.190, 1.668, .044, .038, .036), (-.250, 1.655, .036, .032, .030), (-.276, 1.652, .022, .020, .020)], "fur", 16, 15, .9)
        h.nose(V((0, hy - .272, 1.676)), .021)
        for s in (1, -1):
            h.line([h.si(s, y, z, .002) for y, z in ((-.262, 1.640), (-.200, 1.643), (-.130, 1.650), (-.075, 1.672))], [.004, .006, .007, .003], "shadow")
            h.tooth(h.si(s, -.232, 1.646, -.004), (s * .004, -.004, -.036), .0085)
            h.tooth(h.si(s, -.150, 1.650, -.004), (s * .004, 0, -.022), .0070)
        h.eyes(.034, 1.728, .082, 1.752, .015, .008, brow="fur_light")
        h.ear((.066, .010, 1.790), (.128, .040, 1.985), .046, "fur", "fur_light", (.014, -.012, .010))
        h.ruff(1.640, .100, 1.475, .205, 9, "fur_light", "fur", 1.05, .01)
        h.ruff(1.760, .098, 1.590, .168, 8, "fur", "fur_light", 1.0, .035, 22)
        h.done("head_gytrash")
        sg_paint({"fur": "2B2C38", "fur_light": "4A4C5C"})
        tail("back_gytrash_tail", [(0, .120, .985), (.004, .215, .930), (.030, .290, .780), (.090, .340, .640), (.190, .410, .590)], [.030, .036, .050, .064, .060, .040, 0], "fur", "fur_light")

    # ================================================================ barguest: the big one, horned, chained and maned
    if on("barguest"):
        C = {"fur": "23232C", "fur_light": "474857", "ember": "FFB347", "bone_ivory": "CFC4A8", "iron_dark": "3A3840", "iron_grey": "85868F", "blood_dark": "7A2A28", "leather": "4A3A34"}
        h = Beast("bar", C)
        h.loft([(.145, 1.715, .050, .045, .055), (.105, 1.725, .112, .090, .100), (.010, 1.735, .138, .102, .110), (-.070, 1.728, .118, .086, .066),
                (-.120, 1.704, .084, .066, .036), (-.180, 1.690, .066, .050, .030), (-.232, 1.684, .058, .044, .030), (-.262, 1.682, .036, .028, .020)], "fur", 14, 12, .85)
        h.nose(V((0, hy - .256, 1.712)), .027)
        # the jaw hangs open: dark throat, a tongue, fangs above and below
        sk = (h._v, h._f)
        h._v, h._f = [], []
        h.loft([(.060, 1.640, .060, .050, .050), (-.020, 1.618, .096, .040, .050), (-.090, 1.596, .074, .024, .036), (-.160, 1.578, .056, .016, .028), (-.212, 1.574, .034, .012, .020)], "fur", 12, 7, .85)
        jaw = h.tree
        h._v, h._f = sk
        h.skin_()
        h.add(sg_ball, V((0, hy - .062, 1.642)), .066, "shadow", 10, 6, (1.02, 1.5, .62))
        h.add(sg_sweep, [V((0, hy - .080, 1.622)), V((0, hy - .150, 1.606)), V((0, hy - .222, 1.584)), V((0, hy - .240, 1.556))], [.034, .036, .032, .016], "blood_dark", 8, flat=.3)
        for s in (1, -1):
            for y, L, r in ((-.218, .056, .0135), (-.170, .028, .009), (-.128, .024, .009)):
                h.tooth(h.si(s, y, 1.672, -.006), (s * .003, -.004, -L), r)
            for y, L, r in ((-.196, .040, .011), (-.140, .022, .008)):
                h.tooth(V((s * (.036 if y < -.18 else .052), hy + y, 1.584)), (s * .004, -.004, L), r)
        h.eyes(.040, 1.738, .098, 1.768, .018, .010, brow="fur_light")
        h.ear((.104, .040, 1.765), (.205, .075, 1.800), .036, "fur", "fur_light", (.0, 0, .016))
        h.horn([(.070, -.030, 1.800), (.120, -.035, 1.870), (.190, .015, 1.925), (.215, .070, 2.010)], .036, "bone_ivory", "iron_dark", 9, 8)
        # the collar with round-ended spikes, and three links of a snapped chain
        h.ruff(1.715, .118, 1.590, .182, 9, "fur_light", "fur", 1.0, .03, 0)
        h.add(sg_sweep, [h.p(a, .184, 1.556 - .022 * cos(R(a)), 1.06) for a in range(0, 361, 24)], .024, "leather", 6, up=V((0, 0, 1)), cap=False)
        for a in range(-144, 181, 36):
            d = h.p(a, 1, 0, 1) - V((0, hy, 0))
            b = h.p(a, .196, 1.556 - .022 * cos(R(a)), 1.06)
            if a:
                h.add(sg_sweep, [b, b + d * .026, b + d * .056], [.020, .014, 0], "iron_grey", 5, cap=False)
        c = h.p(0, .232, 1.500, 1.06)
        for k in range(4):  # links, turned about by quarters
            m = c + V((0, -.004 * k, -.052 * k))
            wd = V((1, 0, 0)) if k % 2 == 0 else V((0, 1, 0))
            q = [m + wd * (.021 * cos(2 * pi * j / 8)) + V((0, 0, .036 * sin(2 * pi * j / 8))) for j in range(9 if k < 3 else 7)]
            h.add(sg_sweep, q, .0090, "iron_grey", 4, up=wd.cross(V((0, 0, 1))), cap=k == 3)
        h.done("head_barguest")
        sg_paint(C)
        # the mane down the back: three overlapping rows of tongues
        o = []
        for k, (z, w, L) in enumerate(((1.10, .085, .24), (1.26, .115, .25), (1.42, .130, .26))):
            for i in range(-1, 2) if k == 0 else range(-2, 3):
                a = sg_trunk(pi - i * w / .16 * .5, z, .060)[0]
                d = V((i * .018, .085 + .02 * (k == 2), -L * (1 - .10 * abs(i))))
                o.append(sg_sweep(f"bmane{k}{i}", sg_curve([a + V((0, -.03, .05)), a + V((0, .030, -.02)), a + d * .6, a + d], 6), [.034, .050, .054, .046, .030, 0],
                                  "fur" if (i + k) % 2 else "fur_light", 6, up=V((0, 1, .3)), flat=.62, cap=False))
        sg_plain("back_barguest_mane", o)
        tail("back_barguest_tail", [(0, .130, 1.000), (.0, .250, .960), (-.03, .345, .820), (-.10, .390, .660), (-.22, .450, .590)], [.036, .044, .064, .080, .072, .046, 0], "fur", "fur_light")

    # ================================================================ boggart: a toad of peat and moss with sedge for hair
    if on("boggart"):
        C = {"fur": "4C5A3A", "fur_light": "7C8A4A", "leather": "3E3228", "ember": "9FD8A0", "bone_ivory": "C9C4A0", "iron_grey": "8C8A5A", "verdigris": "43654C"}
        h = Beast("bog", C)
        # wide and low: a mouth from ear to ear, eyes standing up out of the crown
        h.loft([(.140, 1.660, .060, .050, .070), (.100, 1.668, .150, .100, .110), (.010, 1.668, .196, .122, .120), (-.080, 1.655, .192, .100, .110),
                (-.140, 1.640, .150, .066, .086), (-.176, 1.632, .080, .034, .048)], "leather", 18, 11, .92)


        rows = []
        N = 40
        for t, lift in ((0, .004), (.02, .022), (.30, .026), (.62, .026), (.88, .024), (1, .022)):
            row = []
            for j in range(N):
                an = R(360 * j / N)
                b = 1 - abs(2 * ((j / 4 + .5) % 1) - 1) ** 1.6
                rim = V((sin(an) * .215, 0, 0)) + V((0, hy - .012 - cos(an) * .180, 1.690 + .020 * cos(an) - .024 * b))
                top = V((0, hy + .010, 1.80))
                q = rim.lerp(top, 0) if t == 0 else V((rim.x * cos(t * pi / 2), (rim.y - top.y) * cos(t * pi / 2) + top.y, rim.z + (1.818 - rim.z) * sin(t * pi / 2)))
                row.append(q if t else q * 1 + V((-rim.x * .10, (top.y - rim.y) * .10, 0)))
            rows.append(row)
        o_ = h.add(sg_grid, rows, lambda r, c: "shadow" if r == 0 else "fur_light" if r == 1 and c % 4 in (1, 2) else "fur", closed=True, hint=lambda p: p - V((0, hy, 1.66)))
        h.skin_(o_)
        for s in (1, -1):  # the eyes: two domes with heavy lids
            c = V((s * .104, hy - .108, 1.772))
            h.add(sg_ball, c, .052, "leather", 10, 6)
            h.add(sg_ball, c + V((s * .003, -.014, -.002)), .046, "ember", 10, 6)
            h.add(sg_ball, c + V((s * .002, -.052, -.004)), .013, "shadow", 8, 5, (1.9, .7, .8))
            h.add(sg_ball, c + V((s * .002, .004, .022)), .0535, "fur", 10, 6, (1, 1, .66))
        lip = [(-.178, -.020, 1.640), (-.160, 0, 1.622), (-.090, 0, 1.604), (0, 0, 1.612), (.090, 0, 1.604), (.160, 0, 1.622), (.178, -.02, 1.640)]
        h.line([h.fr(x * .95, z, .003) for x, y, z in lip], [.006, .012, .013, .012, .013, .012, .006], "shadow", 14, 6)
        for x, L in ((-.105, .040), (.062, .030), (.118, .034)):  # a few stump teeth, up from below
            h.tooth(h.fr(x, 1.596, -.004), (0, -.006, L), .013)
        for s in (1, -1):
            h.add(sg_ball, h.fr(s * .020, 1.652, .000), .007, "shadow", 6, 4)
        # sedge: broad blades in a tuft on the crown and one behind each eye, with two bulrushes
        for x, y, a, L, r in ((0, .02, 0, .23, .020), (.03, .03, 26, .20, .018), (-.03, .03, -24, .21, .018), (.06, .05, 52, .19, .018), (-.06, .05, -50, .18, .018), (.10, .06, 78, .17, .017), (-.10, .06, -80, .17, .017)):
            b = V((x, hy + y, 1.800 - abs(x) * .4))
            d = V((sin(R(a)), .20, cos(R(a)) + .25)).normalized()
            h.add(sg_sweep, sg_curve([b, b + d * L * .55, b + d * L + V((sin(R(a)) * .05, .02, -.05 * abs(sin(R(a)))))], 4), [r * .8, r, r * .95, r * .7, 0], "fur_light" if int(abs(a)) % 4 else "iron_grey", 5, up=V((0, 1, 0)), flat=.35, cap=False)
        h.ruff(1.600, .150, 1.455, .225, 9, "fur", "fur_light", .95, .0)
        h.done("head_boggart")
        sg_paint(C)
        # the turf hump: a piece of the bog he carries, with its own reeds
        c = V((0, SG_YC + .190, 1.310))
        o = []
        rows = []
        for i in range(9):
            t = i / 8
            q = max(sin(pi * t), 0) ** .7
            rows.append([c + V((sin(a) * .215 * q * (1 + .07 * cos(5 * a)), .02 - cos(a) * .150 * q, cos(pi * t) * .185 + (.02 * cos(5 * a) if 2 < i < 6 else 0))) for a in [2 * pi * j / 20 for j in range(20)]])
        o.append(sg_grid("hbog", rows, lambda r, c_: "fur_light" if r == 3 else "fur" if r < 5 else "leather", closed=True, hint=lambda p: p - c))
        for x, a, L, bul in ((-.10, -20, .40, 1), (.02, 4, .50, 1), (.12, 24, .36, 1), (-.03, -8, .34, 0), (.07, 14, .36, 0), (-.15, -36, .28, 0), (.16, 40, .26, 0)):
            b = c + V((x, .02, .12))
            d = V((sin(R(a)), .16, cos(R(a)))).normalized()
            tip = b + d * L
            if bul:
                o.append(sg_sweep(f"hreed{x}", [b, b + d * L * .5, tip], [.009, .008, .007], "fur_light", 5))
                o.append(sg_sweep(f"hrush{x}", [tip - d * .10, tip - d * .085, tip - d * .01, tip + d * .004, tip + d * .045], [.010, .023, .023, .010, .004], "leather", 8))
            else:
                o.append(sg_sweep(f"hsedge{x}", sg_curve([b, b + d * L * .6, tip + V((sin(R(a)) * .06, .02, -.04))], 5), [.014, .019, .017, .012, 0], "iron_grey", 6, up=V((0, 1, 0)), flat=.35, cap=False))
        sg_plain("back_boggart_turf", o)

    # ================================================================ cragrat: whiskers, big ears, goggled by nothing but nerve
    if on("cragrat"):
        C = {"fur": "6B5D54", "fur_light": "9A8878", "skin": "C08E80", "ember": "FFB347", "bone_ivory": "E6DCC0", "leather": "B79A62", "iron_grey": "85868F", "cloth_bone": "D8CDB4"}
        h = Beast("rat", C)
        h.loft([(.130, 1.715, .040, .040, .050), (.095, 1.725, .092, .080, .100), (.010, 1.730, .108, .088, .116), (-.070, 1.708, .090, .078, .078),
                (-.140, 1.672, .060, .058, .046), (-.210, 1.644, .038, .036, .030), (-.258, 1.632, .022, .022, .018)], "fur", 16, 14, 1.0)
        h.nose(V((0, hy - .262, 1.638)), .021, "skin", (1.1, .9, .9))
        for s in (1, -1):
            c = V((s * .148, hy + .015, 1.835))  # round ears, open to the front
            fc = V((s * .25, -1, .05)).normalized()
            sd = V((0, 0, 1)).cross(fc).normalized(); up = fc.cross(sd)
            ring = lambda r, o: [c + (sd * cos(2 * pi * j / 16) * .92 + up * sin(2 * pi * j / 16)) * r + fc * o for j in range(16)]
            h.add(sg_grid, [ring(.002, -.022), ring(.060, -.018), ring(.082, .0), ring(.076, .012), ring(.058, .000), ring(.002, -.008)], lambda r, c_: "skin" if r > 2 else "fur", closed=True, hint=lambda p, c=c, fc=fc: (p - c) - fc * .004)
            h.add(sg_sweep, [h.p(s * 68, .070, 1.775), h.p(s * 76, .110, 1.800), c - up * .03], [.030, .032, .024], "fur", 7)
            for k, (z, dz) in enumerate(((1.668, .040), (1.655, .004), (1.642, -.034))):  # fat whiskers
                b = h.si(s, -.205, z - .008, -.004)
                h.add(sg_sweep, sg_curve([b, b + V((s * .080, -.012, dz * .5 + .008)), b + V((s * .165, .018, dz))], 5), [.0055, .0055, .005, .004, .003], "cloth_bone", 4, cap=False)
            h.tooth(V((s * .0105, hy - .240, 1.624)), (0, -.002, -.052), .0115)
            h.line([h.si(s, y, z, .002) for y, z in ((-.235, 1.622), (-.17, 1.638), (-.10, 1.662))], [.004, .006, .003], "shadow")
        h.eyes(.034, 1.722, .072, 1.738, .020, .008, brow="fur_light")
        h.ruff(1.640, .096, 1.500, .168, 8, "fur_light", "fur", 1.05, .01)
        h.done("head_cragrat")
        sg_paint(C)
        # a coil of climbing rope worn across the body, an iron hook hung from it behind
        path = []
        for i in range(29):
            a = 2 * pi * i / 28
            z = 1.245 + .200 * cos(a - R(38))
            path.append((a, z))
        o = []
        for k, dz in enumerate((-.034, 0, .034)):
            pts = [sg_trunk(a, z + dz, .062 + .006 * (k == 1))[0] for a, z in path]
            o.append(_civ_skinw(sg_rope(f"brat_r{k}", pts, .0185, "leather", "shadow", 8, strands=2, closed=False)))
        sg_plain("belt_cragrat_rope", o)
        b = sg_trunk(R(200), 1.10, .075)[0]
        sg_plain("back_cragrat_hook", [sg_sweep("brat_hook", sg_curve([b + V((0, 0, .06)), b + V((0, .02, -.06)), b + V((-.02, .03, -.16)), b + V((-.075, .03, -.185)), b + V((-.105, .03, -.12))], 8), [.012, .013, .015, .015, .012, 0], "iron_grey", 7, cap=False),
                                      sg_ball("brat_eye", b + V((0, 0, .06)), .026, "iron_grey", 8, 5)])
        tail("back_cragrat_tail", [(0, .130, .985), (-.01, .230, .900), (-.04, .270, .700), (-.12, .300, .480), (-.26, .340, .400), (-.34, .360, .480)], [.026, .024, .021, .018, .013, .007], "skin", "skin", 12, 7, False)

    # ================================================================ rustler: a thief under a stolen fleece, the ewe's face for a cowl
    if on("rustler"):
        C = {"cloth_bone": "EFE7D2", "fur_light": "CFC4AC", "fur": "2B2830", "skin": "9A7A66", "ember": "E8E2D0", "cloth_navy": "3E4A30", "leather": "6B5540"}
        h = Beast("rus", C)
        h.lining(.092)
        B = SgFace(.104, .122, hy, [(0, 1.655, 8, .022, .024), (-22, 1.700, 18, .012, .010), (22, 1.700, 18, .012, .010)])
        h.add(lambda nm: B.sheet(nm, -80, 80, lambda a: 1.630, lambda a: 1.770, "skin", 12, 6))
        M = SgFace(.112, .132, hy, [(0, 1.640, 11, .020, .020)])
        h.add(lambda nm: M.sheet(nm, -84, 84, lambda a: 1.510 + .03 * (abs(a) / 84) ** 2, lambda a: 1.655 + .012 * sg_bump(a, 0, 14), "cloth_navy", 14, 6))
        for s in (1, -1):
            h.add(lambda nm: B.lens(nm, s * 9, s * 36, lambda u: 1.676 + .004 * u - .005 * arc(u), lambda u: 1.680 + .006 * u + .012 * arc(u, .8), "shadow", .004, 6))
            h.add(lambda nm: B.lens(nm, s * 14, s * 31, lambda u: 1.679 + .004 * u, lambda u: 1.679 + .005 * u + .009 * arc(u), "ember", .009, 4))
        # the ewe: her black face lies over his brow, sleepy-eyed
        sk = [(.060, 1.850, .050, .040, .050), (.010, 1.862, .086, .062, .062), (-.070, 1.846, .078, .058, .056), (-.140, 1.806, .056, .044, .040), (-.196, 1.774, .044, .034, .032), (-.222, 1.764, .024, .020, .018)]
        h.loft(sk, "fur", 14, 11, .95)
        for s in (1, -1):
            c = h.si(s, -.095, 1.842, -.004)
            h.add(sg_ball, c, .021, "cloth_bone", 9, 6, (.7, 1, 1))
            h.add(sg_ball, c + V((s * .004, -.004, .008)), .0225, "fur", 9, 5, (.75, 1, .62))
            h.add(sg_ball, c + V((s * .013, -.006, -.007)), .008, "shadow", 6, 4)
            h.add(sg_ball, h.fr(s * .016, 1.782, .000), .0065, "shadow", 6, 4)
        h.ear((.078, .010, 1.858), (.235, .000, 1.822), .038, "fur", None, (0, 0, .018), .45, face=(0, -.7, .7))
        # the fleece: round curls packed over the hood and down the neck
        rr = __import__("random").Random(4)
        def curl(T, c, q):
            q *= rr.uniform(.90, 1.12)
            return sg_ball(T, c + V((0, 0, rr.uniform(-.010, .010))), q, lambda t, an: "fur_light" if t > .80 else "cloth_bone", 8, 5)
        for a, r, z, q in [(180, .040, 1.900, .066), (95, .086, 1.870, .062), (-95, .086, 1.870, .062)] + [(a, .118, 1.800, .072) for a in (76, -76, 128, -128, 180)] + \
                [(a, .140, 1.690, .074) for a in (68, -68, 112, -112, 156, -156)] + [(a, .150, 1.580, .074) for a in (52, -52, 94, -94, 137, -137, 180)]:
            h.n += 1
            h.o.append(_civ_rigid(curl(f"rus_c{h.n}", h.p(a, r, z, 1.05), q), "head"))
        h.done("head_rustler")
        sg_paint(C)
        # the rest of the fleece, over the shoulders and down the back as one lumpy hide, its two black forefeet tied on the breast
        o = []
        for z, q, off, angs in ((1.440, .078, .030, (44, -44, 82, -82, 122, -122, 162, -162)), (1.335, .078, .052, (112, -112, 146, -146, 180)),
                                (1.230, .078, .058, (118, -118, 160, -160)), (1.130, .074, .062, (138, -138, 180)), (1.045, .062, .064, (160, -160))):
            for a in angs:
                o.append(curl(f"rfle{z}{a}", sg_trunk(R(a), z, off)[0], q))
        for s in (1, -1):
            pts = [sg_trunk(R(s * 40), 1.440, .080)[0], sg_trunk(R(s * 16), 1.375, .082)[0], sg_trunk(R(-s * 6), 1.325, .080 + .014 * s)[0], sg_trunk(R(-s * 14), 1.250, .072 + .014 * s)[0]]
            o.append(sg_sweep(f"rleg{s}", sg_curve(pts, 7), [.036, .032, .027, .025, .026, .030, .022], lambda i, j: "cloth_bone" if i < 2 else "fur", 7, up=lambda p: p - V((0, .045, 1.40)), flat=.7))
        sg_plain("back_rustler_fleece", o)


_beasts()
if os.environ.get("SG_ONLY"):
    sys.stdout.flush()
    os._exit(0)
