"""heir2 (batch 9): the heir after his painting (docs/art-to-3d/char_heir_front.png), for the two-tone ink look.

Exec'd inside make_modular.py's globals; needs face_hair.py and civ.py in the same run (MOD_SETS=civ,face_hair,zz_heir2).
Named zz_ so it runs last: new materials then leave every other set's files byte for byte as they were.

How the game draws it (MJCEL): a colour darker than 0.05 linear luminance becomes solid ink, anything else gets a lit and
a cool dark tone. So cloth_navy and leather are the drawing's spot blacks here, and cloth that should show folds uses a
colour just above the line (cloak_slate, cloth_dusk, skin_char, hair_dusk). Folds are real pleats: they, not texture,
make the dark shapes. Open cloth edges get no ink from the game's hull (their normals face out of the sheet), so each
torn hem carries its own ink border, and inner lines are thin strips of `shadow` joined into the part they lie on.
"""
import math as _hm
import random as _hr

import bmesh as _hb

_HV = Vector
CIV_HEX.update({"cloth_storm": "#474E59",   # cloak, hood, shawl, skirt: the painting's grey slate
                "cloth_storm_b": "#3E444E", # the other side of each pleat: its own material, so the fold's edge stays hard
                "cloth_dusk": "#41454F",    # his trousers: bluer and darker, just above the ink line
                "skin_char": "#45434D",     # burnt skin, arms and throat (a "skin*" name, so the game may warm it)
                "hair_dusk": "#4A4E5C",     # his hair: black with a slate light in it
                "skin_heir": "#CDB59E",     # his face: the shared face in a paler skin (skin_face goes orange in this shader)
                "steel_dark": "#6E7683"})


def _h2_build():
    for n in ("cloth_storm", "cloth_storm_b", "skin_heir", "hair", "cloth_dusk", "skin_char", "hair_dusk", "steel_dark", "bone_ivory", "leather_brown", "cloth_navy",
              "shadow", "ember", "leather", "steel"):
        civ_mat(n)
    D_ = _hm.radians
    out_from, wrap = ns["out_from"], ns["wrap_out"]
    CLOAK, CLOAK_B, BONE, BELT = "cloth_storm", "cloth_storm_b", "bone_ivory", "leather_brown"
    INK = os.environ.get("HEIR2_INK", "1") == "1"

    # ------------------------------------------------------------ helpers
    def body_ref(c):
        return BODY_BVH.find_nearest(c)[0]

    def grid(rows, mat, keep=None):
        n = len(rows[0])
        v = [p for row in rows for p in row]
        f, m = [], []
        for r in range(len(rows) - 1):
            for c in range(n - 1):
                if keep and not keep(r, c):
                    continue
                f.append((r * n + c, r * n + c + 1, (r + 1) * n + c + 1, (r + 1) * n + c))
                m.append(mat(r, c) if callable(mat) else mat)
        return v, f, m

    def mk(name, v, f, m, ref=body_ref, weld=True):
        o = _civ_mk("h2_" + name, v, f, m if isinstance(m, list) else [m] * len(f), ref=ref)
        if weld:
            _civ_weld(o)
        return o

    def join(a_, others):
        """Join objects into a_ (weights and materials kept)."""
        others = [o for o in others if o]
        if not others:
            return a_
        bpy.ops.object.select_all(action="DESELECT")
        for o in others + [a_]:
            o.select_set(True)
        bpy.context.view_layer.objects.active = a_
        bpy.ops.object.join()
        return a_

    def weights_like(o, src):
        """Each vertex of o takes the weights of the nearest vertex of src."""
        co = [v.co.copy() for v in src.data.vertices]
        from mathutils.kdtree import KDTree
        kd = KDTree(len(co))
        for i, c in enumerate(co):
            kd.insert(c, i)
        kd.balance()
        for v in o.data.vertices:
            near = kd.find_n(v.co, 2)
            d0, d1 = near[0][2], near[-1][2]
            k = d1 / (d0 + d1) if d0 + d1 > 1e-9 else 1.0
            acc = {}
            for (_, i, _), kk in zip(near, (k, 1 - k)):
                for e in src.data.vertices[i].groups:
                    nm = src.vertex_groups[e.group].name
                    acc[nm] = acc.get(nm, 0) + e.weight * kk
            for nm, w in acc.items():
                if w > 1e-3:
                    (o.vertex_groups.get(nm) or o.vertex_groups.new(name=nm)).add([v.index], w, "REPLACE")
        return o

    def lines(tgt, polylines, mat="shadow", lift=0.003, step=0.025, always=False):
        """Thin strips laid on tgt's surface along polylines [(points, width)], joined into tgt so they ride with it."""
        if not INK and not always:
            return tgt
        polys = [tuple(p_.vertices) for p_ in tgt.data.polygons]
        bvh = BVHTree.FromPolygons([v.co[:] for v in tgt.data.vertices], polys)
        V, F = [], []
        for pts, w in polylines:
            pts = [_HV(p) for p in pts]
            fine = [pts[0]]
            for a_, b_ in zip(pts, pts[1:]):
                k = max(1, int(round((b_ - a_).length / step)))
                fine += [a_.lerp(b_, (i + 1) / k) for i in range(k)]
            n, i0 = len(fine), len(V)
            for i, p in enumerate(fine):
                loc, nrm, _, _ = bvh.find_nearest(p)
                t = fine[min(i + 1, n - 1)] - fine[max(i - 1, 0)]
                s = t.cross(nrm)
                s = s.normalized() if s.length > 1e-9 else _HV((1, 0, 0))
                ww = w * (0.15 + 0.85 * _hm.sin(_hm.pi * min(0.5, 1.6 * min(i, n - 1 - i) / max(n - 1, 1))))
                for q in (loc + s * ww / 2, loc - s * ww / 2):
                    l2, n2, _, _ = bvh.find_nearest(q)
                    V.append(l2 + n2 * lift)
            F += [(i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2) for i in range(n - 1)]
        hints = []
        for f in F:
            c = sum((V[i] for i in f), _HV()) / len(f)
            hints.append(bvh.find_nearest(c)[1])
        o = _civ_mk("h2_lines", V, F, [mat] * len(F), hints=hints)
        weights_like(o, tgt)
        return join(tgt, [o])

    def hem_ink(o, width=0.008, zmax=9.0, mat="shadow"):
        """An ink border round o's open edges below zmax: the drawn line of a torn hem."""
        if not INK:
            return o
        b_ = _hb.new(); b_.from_mesh(o.data)
        dl = b_.verts.layers.deform.verify()
        be = [e for e in b_.edges if len(e.link_faces) == 1 and min(v.co.z for v in e.verts) < zmax]
        outw = {}
        for e in be:
            f = e.link_faces[0]
            d = (e.verts[1].co - e.verts[0].co).normalized().cross(f.normal)
            if d.dot(e.verts[0].co - f.calc_center_median()) < 0:
                d = -d
            for v in e.verts:
                outw.setdefault(v, []).append(d)
        new = {}
        for v, ds in outw.items():
            s = sum(ds, _HV())
            s = s.normalized() if s.length > 1e-6 else ds[0]
            k = min(1.0 / max(s.dot(ds[0]), 0.45), 2.2)
            nv = b_.verts.new(v.co + s * width * k)
            for gk, w in v[dl].items():
                nv[dl][gk] = w
            new[v] = nv
        mi = MNAMES.index(mat)
        for e in be:
            a_, c_ = e.verts
            f0 = e.link_faces[0]
            f = b_.faces.new((a_, c_, new[c_], new[a_]))
            f.normal_update()
            if f.normal.dot(f0.normal) < 0:
                f.normal_flip()
            f.material_index, f.smooth = mi, True
        b_.to_mesh(o.data); b_.free()
        return o

    def col_lines(o, rows, specs, ref, lift=0.004):
        """Drawn folds down grid columns: (column, first row, last row, width), tapered at both ends."""
        if not INK:
            return o
        V, F = [], []
        for c, r0, r1, w in specs:
            i0, n = len(V), r1 - r0 + 1
            for i in range(n):
                a_, b_ = rows[r0 + i][c], rows[r0 + i][c + 1]
                ww = w * _hm.sin(_hm.pi * (i + 0.15) / (n - 0.7))
                out = (a_ - ref(a_)).normalized() * lift
                V += [a_ + out, a_.lerp(b_, min(0.9, ww / max((b_ - a_).length, 1e-6))) + out]
            F += [(i0 + 2 * i, i0 + 2 * i + 1, i0 + 2 * i + 3, i0 + 2 * i + 2) for i in range(n - 1)]
        return join(o, [weights_like(_civ_mk("h2_lines", V, F, ["shadow"] * len(F), ref=ref), o)])

    def limb(cx, cy, z, phi, gap):
        """Outside a leg at height z, phi degrees round from the front."""
        d = _HV((_hm.sin(D_(phi)), -_hm.cos(D_(phi)), 0))
        hit, _, _, _ = BODY_BVH.ray_cast(_HV((cx, cy, z)), d, 0.2)
        return (hit if hit is not None else _HV((cx, cy, z)) + d * 0.06) + d * gap

    # ------------------------------------------------------------ the ragged cloak
    def cloak():
        rng = _hr.Random(44)
        off, halves = 0.066, []
        hems = {"l": (0.05, -0.08, 0.10, -0.05, 0.22, -0.10, 0.06, -0.04, 0.12), "r": (0.05, -0.06, 0.08, -0.11, 0.07, -0.02, 0.24, -0.12, 0.02)}
        for sd, sg in (("l", 1), ("r", -1)):
            cols, nrow = 8, 10
            spread = 0.85 if sd == "l" else 1.75                    # it streams to his right, as painted
            rows = []
            for r in range(nrow + 1):
                t = r / nrow
                row = []
                for c in range(cols + 1):
                    u = c / cols * 1.05 - 0.05
                    x0 = sg * u * 0.190
                    zt = 1.475 - 0.035 * max(u, 0) ** 2
                    hm = 0.30 + 0.07 * max(u, 0) + hems[sd][c]
                    z = zt + (hm - zt) * t
                    x = x0 * (1 + spread * t ** 1.1)
                    y = _civ_back_y(x0, z) + off + 0.17 * t ** 1.3
                    y += (0.027 if c % 2 else -0.027) * min(1.0, 1.6 * t)      # pleats: every other column stands out
                    y -= 0.075 * max(u, 0) ** 2.2 * (0.35 + 0.65 * t)
                    if c == cols and r > 2:                         # the side edge is torn too
                        x += sg * (0.022 if r % 2 else -0.030)
                    q = _HV((x, y, z))
                    loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                    if (q - loc).dot(nrm) < off - 0.012:
                        q = loc + nrm * (off - 0.012)
                    row.append(q)
                rows.append(row)
            holes = {(7, 6), (8, 2)} if sd == "r" else {(7, 5)}
            v, f, m = grid(rows, lambda r, c: CLOAK if c % 2 else CLOAK_B, keep=lambda r, c: (r, c) not in holes)
            cref = lambda c: _HV((c.x * 0.8, c.y - 0.3, c.z))
            o = mk(f"cloak_{sd}", v, f, m, ref=cref)
            mid = cols // 2
            js = [rows[int(round(k * nrow / 4))][mid].copy() for k in range(5)]
            ch = add_chain(f"cloth_cloak_{sd}", js, "chest")
            co = np.array([p.co[:] for p in o.data.vertices])
            topw = np.clip(1 - (1.475 - co[:, 2]) / 0.12, 0, 1)
            hipw = 0.40 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1) * (1 - topw)
            ws = _civ_chain_w(co, ch, 1.46, 0.30)
            final = {"chest": topw, "hips": hipw}
            for k_, w in ws.items():
                final[k_] = w * (1 - topw - hipw)
            _civ_setw(o, final)
            col_lines(o, rows, ((2, 2, 8, 0.013), (4, 4, 9, 0.015), (6, 1, 6, 0.012)), cref)
            hem_ink(o, 0.010, zmax=1.40)
            halves.append(o)
        return halves

    # ------------------------------------------------------------ a deep open hood, the face left to the shadow and hair
    def hood():
        ytop = (-0.152, -0.078, -0.010, 0.055, 0.105, 0.135, 0.145)
        ztop = (1.822, 1.878, 1.893, 1.866, 1.806, 1.730, 1.640)
        wid = (0.102, 0.117, 0.124, 0.121, 0.105, 0.074, 0.0)
        ybot = (-0.062, -0.030, 0.006, 0.042, 0.076, 0.098, 0.106)
        zbot = (1.500, 1.508, 1.520, 1.530, 1.535, 1.535, 1.535)
        prof = [(-1.0, 2), (-1.0, 1), (-1.0, 0), (-0.64, 0), (-0.32, 0), (0.0, 0), (0.32, 0), (0.64, 0), (1.0, 0), (1.0, 1), (1.0, 2)]

        def arches(k, dy):
            rows = []
            for j in range(7):
                row = []
                zc = min(1.690, ztop[j] - 0.02)
                for a_, down in prof:
                    th = abs(a_) * _hm.pi / 2
                    sgn = 1 if a_ >= 0 else -1
                    if not down:
                        x = sgn * wid[j] * _hm.sin(th) ** 0.9
                        z = zc + (ztop[j] - zc) * _hm.cos(th) + ((0.014 if j else -0.004) if a_ == 0 else 0.0)  # a crease along the top
                        s = (ztop[j] - z) / max(ztop[j] - zbot[j], 1e-3)
                    else:
                        z = zc + (zbot[j] - zc) * down / 2
                        x = sgn * wid[j] * (1.0 - 0.06 * down)
                        s = (ztop[j] - z) / max(ztop[j] - zbot[j], 1e-3)
                    y = ytop[j] + (ybot[j] - ytop[j]) * max(s, 0.0) ** 1.2
                    row.append(_HV((x * k, y * (k if j else 1.0) + dy, 1.69 + (z - 1.69) * (k if z > 1.69 else 1.0))))
                rows.append(row)
            return rows
        outer, inner = arches(1.0, 0.0), arches(0.90, 0.006)
        v, f, m = grid(outer, CLOAK)
        o = mk("hood", v, f, m, ref=lambda c: _HV((0, 0.0, min(c.z, 1.70))))
        v, f, m = grid(inner, "shadow")
        li = mk("hood_lining", v, f, m, ref=lambda c: c + (c - _HV((0, 0.0, min(c.z, 1.70)))))
        v, f, m = grid([outer[0], inner[0]], CLOAK)
        rim = mk("hood_rim", v, f, m, ref=lambda c: c + _HV((0, 0.5, 0)))
        for p_ in (o, li, rim):
            _civ_rigid(p_, "head")
        cr = [([outer[j][c] for j in range(j0, j1 + 1)], w) for c, j0, j1, w in ((3, 0, 3, 0.009), (7, 0, 4, 0.009), (5, 2, 5, 0.007))]
        cr += [([outer[0][9].lerp(outer[1][9], 0.3), outer[2][8], outer[3][7]], 0.008), ([outer[0][1].lerp(outer[1][1], 0.3), outer[2][2], outer[3][3]], 0.008)]
        lines(o, cr, lift=0.002)
        return [o, li, rim]

    # ------------------------------------------------------------ long dark hair out of the hood
    def hair():
        V, F, HM = [], [], []

        def lock(path, w0, seg=5):
            pts = [_HV(p) for p in path]
            fine = []
            for i in range(seg + 1):
                t = i / seg * (len(pts) - 1)
                k = min(int(t), len(pts) - 2)
                fine.append(pts[k].lerp(pts[k + 1], t - k))
            i0 = len(V)
            for i, p in enumerate(fine[:-1]):
                need = 0.017 if p.z > 1.57 else 0.017 + 0.055 * min(1.0, (1.57 - p.z) / 0.07)
                loc, nrm, _, _ = BODY_BVH.find_nearest(p)
                if (p - loc).dot(nrm) < need:
                    p = loc + nrm * need
                o_ = _HV((p.x * 0.8, p.y, 0)).normalized()
                s = _HV((0, 0, 1)).cross(o_).normalized()
                w = w0 * (1 - 0.65 * (i / seg) ** 1.5) * (0.8 if i == 0 else 1.0)
                V.extend([p - s * w / 2, p + o_ * w * 0.28, p + s * w / 2])
            V.append(fine[-1] if fine[-1].z > 1.57 else _HV((fine[-1].x, V[-2].y - 0.004, fine[-1].z)))
            for i in range(seg - 1):
                a_, b_ = i0 + 3 * i, i0 + 3 * (i + 1)
                F.extend([(a_, a_ + 1, b_ + 1, b_), (a_ + 1, a_ + 2, b_ + 2, b_ + 1)])
            e = i0 + 3 * (seg - 1)
            F.extend([(e, e + 1, len(V) - 1), (e + 1, e + 2, len(V) - 1)])
            HM.extend([("hair_dusk", "hair")[len(locks) % 2]] * (len(F) - len(HM)))
            locks.append(1)
        locks = []
        # the fringe: over the eyes to the bridge of the nose, the middle lock longest
        for x0, x1, z1, w in ((-0.052, -0.064, 1.640, 0.034), (-0.030, -0.036, 1.664, 0.034), (-0.008, -0.010, 1.638, 0.032),
                              (0.016, 0.022, 1.660, 0.034), (0.040, 0.050, 1.646, 0.034)):
            lock([(x0 * 0.7, -0.080, 1.826), (x0, -0.120, 1.765), (x1, -0.122, 1.70), (x1 * 1.05, -0.118, z1)], w * 1.1, 4)
        # the long locks: past the jaw, over the shawl, on to the chest
        for sg in (-1, 1):
            for x0, x1, x2, zt, w in ((0.066, 0.080, 0.078, 1.30, 0.058), (0.080, 0.100, 0.128, 1.36, 0.056), (0.058, 0.068, 0.042, 1.39, 0.040)):
                k = 0.02 if sg < 0 else 0.0
                lock([(sg * x0 * 0.8, -0.076, 1.815), (sg * x0, -0.098, 1.70), (sg * x1, -0.094, 1.60), (sg * (x1 + x2) / 2, -0.130, 1.50),
                      (sg * x2, -0.160, zt + k)], w, 8)
        o = mk("hair", V, F, HM, ref=lambda c: _HV((0, 0.03, c.z)), weld=False)
        co = np.array([p.co[:] for p in o.data.vertices])
        wc = 0.75 * np.clip((1.59 - co[:, 2]) / 0.16, 0, 1)
        _civ_setw(o, {"head": 1 - wc, "chest": wc})
        return [o]

    # ------------------------------------------------------------ the shawl: long over his right arm, open at the throat
    def shawl():
        rng = _hr.Random(9)
        ncol, nrow = 30, 8
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol):
                th = 2 * _hm.pi * c / ncol                           # 0 front, +90 his left
                fr, bk, sn = max(0.0, _hm.cos(th)), max(0.0, -_hm.cos(th)), _hm.sin(th)
                rt, lf = max(0.0, -sn), max(0.0, sn)
                drop = 0.17 + 0.07 * fr ** 2 + 0.12 * rt + 0.06 * bk - 0.07 * lf
                jag = (0.055 if c % 2 else -0.035) * (0.7 + 0.6 * ((c * 7) % 5) / 4)
                if c in (25, 19):
                    jag += 0.06
                z0 = 1.575 - 0.165 * fr ** 1.8
                rad0 = 0.082 + 0.052 * fr
                d_ = drop + jag * t ** 4
                rad = rad0 + t * (0.17 * abs(sn) + 0.075 * fr + 0.10 * bk)
                p_ = _HV((sn * rad, -_hm.cos(th) * rad * 0.95 + 0.010, z0 - t * d_ - 0.02 * t * abs(sn)))
                # thick folds swung round the neck on the slant
                fold = _hm.sin(2 * _hm.pi * 1.9 * t + 1.1 * _hm.sin(th + 0.6) + 0.5 * _hm.sin(3 * th))
                row.append(wrap(p_, 0.036 + 0.022 * t + 0.017 * fold))
            rows.append(row + [row[0].copy()])
        v, f, m = grid(rows, CLOAK)
        o = mk("shawl", v, f, m)
        _civ_skinw(o)
        at_ = lambda t, c: rows[int(t)][c].lerp(rows[min(int(t) + 1, nrow)][c], t - int(t))
        ln = []
        for c0, c1, t0, t1, w in ((24, 31, 4, 3, 0.012), (27, 33, 6, 5, 0.011), (17, 24, 4, 5, 0.011), (1, 6, 4, 3, 0.010), (10, 16, 4, 5, 0.010)):
            n_ = c1 - c0
            ln.append(([at_(t0 + (t1 - t0) * k / n_, (c0 + k) % ncol) for k in range(n_ + 1)], w))
        lines(o, ln, step=0.03, lift=0.006)
        hem_ink(o, 0.009, zmax=1.38)
        # burnt skin from the jaw to the breastbone in the shawl's opening, with the cracks running up it
        nf = [i for i in range(nF) if REGION[i] == "neck" or (REGION[i] == "torso" and FC[i][2] > 1.36 and abs(FC[i][0]) < 0.13 and FC[i][1] < 0.0)]
        throat = _civ_dec(shell("h2_throat", nf, 0.016, "skin_char", smooth=3, clear=0.014), 200, 0.014)
        for v in throat.data.vertices:                                # no shelf under the chin: its ink made a ragged seam at the jaw
            if v.co.z > 1.518:
                k = min(1.0, 0.058 / max(_hm.hypot(v.co.x, v.co.y), 1e-6))
                v.co.x, v.co.y = v.co.x * k, v.co.y * k
        throat.data.update()
        # spread over the throat, to meet the cracks on the jaw (zz_heir3.py)
        fy = lambda x, z: _HV((x, -0.125 if z < 1.47 else -0.125 + 1.7 * (z - 1.47), z))
        lines(throat, [([fy(-0.006, 1.420), fy(0.006, 1.438), fy(0.000, 1.456), fy(0.014, 1.474), fy(0.010, 1.488), fy(0.015, 1.506)], 0.008),
                       ([fy(0.006, 1.438), fy(0.026, 1.450), fy(0.030, 1.466), fy(0.046, 1.484)], 0.0055),
                       ([fy(0.000, 1.456), fy(-0.018, 1.466), fy(-0.022, 1.480), fy(-0.036, 1.494)], 0.005)], mat="ember", step=0.012, always=True)
        return [o, throat]

    # ------------------------------------------------------------ torso: black shirt, crossed brown belts, half a breastplate
    def torso():
        tf = [i for i in range(nF) if REGION[i] == "torso"]
        shirt = _civ_dec(shell("h2_shirt", tf, 0.010, "cloth_navy", smooth=3, clear=0.007), 420, 0.007)
        o2 = ns["baldric"](); o2.name = "h2_baldric"
        for i, m_ in enumerate(o2.data.materials):
            if m_.name == "leather":
                o2.data.materials[i] = MAT[BELT]

        def belt(name, zc, slant, hw, off, phase=0.0):
            rows = []
            for k, (dz, o_) in enumerate(((-hw, off - 0.004), (-hw * 0.7, off), (hw * 0.7, off), (hw, off - 0.004))):
                row = []
                for c in range(21):
                    an = 2 * _hm.pi * (c % 20) / 20
                    z = zc + slant * _hm.sin(an + phase) + dz
                    ax, d = _HV((0, 0.01, z)), _HV((_hm.sin(an), -_hm.cos(an), 0))
                    co = out_from(ax, d, o_)
                    drop = max(0.0, 1.0 - z)                          # outside the skirt's top edge
                    xs, ys = _hm.sin(an) * (0.174 + 0.30 * drop), -_hm.cos(an) * ((0.132 if _hm.cos(an) > 0 else 0.122) + 0.20 * drop)
                    rs = _hm.hypot(xs, ys) + 0.010 + (o_ - off)
                    if (co - ax).length < rs:
                        co = ax + d * rs
                    row.append(co)
                rows.append(row)
            v, f, m = grid(rows, BELT)
            o = _civ_skinw(mk(name, v, f, m, ref=lambda c: _HV((0, 0.01, c.z))))
            edge = [([(p + _HV((p.x, p.y, 0)).normalized() * 0.004) for p in rows[k][a_:b_]], 0.006) for k, a_, b_ in ((1, 1, 20),)]
            return lines(o, edge, lift=0.002, step=0.05), rows
        b1, r1 = belt("belt_a", 1.005, 0.030, 0.024, 0.030)
        b2, r2 = belt("belt_b", 0.985, -0.042, 0.021, 0.038)
        bk = []
        for rows, c, s in ((r1, 1, 0.030), (r2, 19, 0.027)):           # square buckles, steel round a dark hole
            p = (rows[1][c] + rows[2][c]) / 2
            n_ = _HV((p.x, p.y, 0)).normalized(); t_ = _HV((0, 0, 1)).cross(n_).normalized(); u_ = _HV((0, 0, 1))
            q = [p + n_ * h + t_ * a_ * s * k_ + u_ * b_ * s * k_ for h, k_ in ((0.003, 1.0), (0.011, 0.92), (0.011, 0.48), (0.005, 0.40))
                 for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            fs = [(4 * k + i, 4 * k + (i + 1) % 4, 4 * k + 4 + (i + 1) % 4, 4 * k + 4 + i) for k in range(3) for i in range(4)] + [(12, 13, 14, 15)]
            bk.append(_civ_skinw(mk("buckle", q, fs, ["steel"] * 8 + ["shadow"] * 5, ref=lambda c, n_=n_: c - n_)))
        # the breastplate: his left side only, cut off ragged under the ribs, a hard ridge across it
        an = (-14, 4, 24, 46, 70, 96)
        zs = ((1.418, 1.428, 1.432, 1.430, 1.420, 1.400), (1.360, 1.362, 1.364, 1.364, 1.356, 1.342), (1.290, 1.284, 1.282, 1.286, 1.290, 1.288),
              (1.226, 1.212, 1.190, 1.204, 1.222, 1.236))
        rows = [[out_from(_HV((0, 0.01, z)), _HV((_hm.sin(D_(a_)), -_hm.cos(D_(a_)), 0)), o_) for a_, z in zip(an, zr)]
                for zr, o_ in zip(zs, (0.026, 0.040, 0.046, 0.034))]
        rim = [[p.copy() for p in rows[-1]], [p - _HV((p.x, p.y, 0)).normalized() * 0.022 + _HV((0, 0, 0.004)) for p in rows[-1]]]
        v, f, m = grid(rows, BONE)
        bp = mk("breast", v, f, m)
        v, f, m = grid(rim, "shadow")
        bp = join(bp, [mk("breast_rim", v, f, m)])
        _civ_rigid(bp, "chest")
        ff = _HV((0, -0.01, 0))
        lines(bp, [([p + ff for p in rows[2]], 0.009), ([rows[0][2] + ff, rows[1][2] + ff, rows[2][2] + ff], 0.007),
                   ([rows[2][1] + ff, rows[3][2] + ff], 0.007), ([rows[1][4] + ff, rows[2][3] + ff], 0.006)])
        hem_ink(bp, 0.007)
        return [shirt, o2, b1, b2] + bk + [bp]

    # ------------------------------------------------------------ arms: black cloth above the elbow, burnt skin with cracks below
    def arms():
        af = [i for i in range(nF) if REGION[i] == "upper_arms"]
        ff = [i for i in range(nF) if REGION[i] == "forearms"]
        up = _civ_dec(shell("h2_sleeves", af, 0.010, "cloth_navy", smooth=3, clear=0.007), 260, 0.007)
        fo = shell("h2_forearms", ff, 0.007, "skin_char", smooth=2, clear=0.005)
        ln = []
        rng = _hr.Random(3)
        for sd, sg in (("l", 1), ("r", -1)):
            a_, b_ = BV[f"lowerarm.{sd}"], BV[f"hand.{sd}"]
            x0, x1 = min(abs(P[v][0]) for i in ff for v in BODY_POLYS[i]), abs(b_.x)

            def at(t, ang):
                x = x0 + (x1 - x0) * t
                k = (x - abs(a_.x)) / max(abs(b_.x) - abs(a_.x), 1e-6)
                cy, cz = a_.y + (b_.y - a_.y) * k, a_.z + (b_.z - a_.z) * k
                return _HV((sg * x, cy - _hm.cos(D_(ang)) * 0.09, cz + _hm.sin(D_(ang)) * 0.09))
            # four cracks run down to the wrist (0 = front, 90 = the outside once the arm hangs), thickening as they go
            for base, w in ((10, 0.011), (75, 0.012), (150, 0.011), (255, 0.010)):
                pts, t, ang = [], 0.05 + 0.1 * rng.random(), base
                while t < 1.0:
                    pts.append((t, ang))
                    t += 0.13; ang += rng.choice((-24, -15, 15, 24))
                ln.append(([at(*p) for p in pts], w))
                for j in (2, 4):                                     # a branch to each side
                    if j < len(pts):
                        t_, g_ = pts[j]
                        s_ = 1 if j == 2 else -1
                        ln.append(([at(t_, g_), at(t_ + 0.08, g_ + s_ * 26), at(t_ + 0.20, g_ + s_ * 34)], w * 0.75))
        lines(fo, ln, mat="ember", step=0.035, always=True, lift=0.0025)
        return [up, fo]

    # ------------------------------------------------------------ bone plates
    def facet(name, ringo, ringi, bone, mat=BONE, back=0.016, ink=0.0):
        """A plate from an outer and a raised inner outline (same count, in order), with a turned-in dark edge."""
        n = len(ringo)
        c = sum(ringi, _HV()) / n
        rb = [p + (body_ref(p) - p).normalized() * back for p in ringo]
        v = ringo + ringi + rb
        f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))]
        m = [mat] * (n + 1)
        f += [(i, (i + 1) % n, 2 * n + (i + 1) % n, 2 * n + i) for i in range(n)]; m += [mat] * n
        ax = body_ref(c)
        o = mk(name, v, f, m, ref=lambda q: ax)
        _civ_rigid(o, bone)
        if ink:
            out = (c - ax).normalized() * 0.004
            lines(o, [([p + out for p in ringi + ringi[:1]], ink)], lift=0.002, step=0.05)
        return o

    def legs():
        lf = [i for i in range(nF) if REGION[i] == "legs"]
        tr = _civ_dec(shell("h2_trousers", lf, 0.011, "cloth_dusk", smooth=3, clear=0.008), 480, 0.008)
        objs, ln = [tr], []
        for sd, sg in (("l", 1), ("r", -1)):
            K, H, A_ = BV[f"lowerleg.{sd}"], BV[f"upperleg.{sd}"], BV[f"foot.{sd}"]

            def pt(z, phi, gap):
                k = (H.z - z) / (H.z - K.z) if z > K.z else 1 + (K.z - z) / (K.z - A_.z)
                cx, cy = (H.x + (K.x - H.x) * k, H.y + (K.y - H.y) * k) if k < 1 else (K.x + (A_.x - K.x) * (k - 1), K.y + (A_.y - K.y) * (k - 1))
                return limb(cx, cy, z, sg * phi, gap)
            kz = K.z
            # the knee: a hexagon standing proud, a spur on its outer side
            o_ = [(0.085, 0, .030), (0.062, 48, .026), (0.030, 92, .046), (-0.030, 62, .026), (-0.088, 14, .026), (-0.088, -14, .026),
                  (-0.034, -56, .026), (0.050, -50, .026)]
            i_ = [(0.054, 2, .054), (0.040, 28, .050), (0.010, 44, .048), (-0.022, 34, .050), (-0.052, 9, .050), (-0.052, -9, .050),
                  (-0.022, -32, .050), (0.032, -28, .050)]
            objs.append(facet(f"knee.{sd}", [pt(kz + dz, ph, g) for dz, ph, g in o_], [pt(kz + dz, ph, g) for dz, ph, g in i_], f"lowerleg.{sd}", ink=0.008))
            # above it, a lame on the thigh with torn upper points
            o_ = [(0.168, 6, .024), (0.142, 34, .024), (0.176, 66, .030), (0.094, 70, .024), (0.066, 36, .022), (0.074, 0, .022), (0.070, -40, .022),
                  (0.100, -62, .024), (0.150, -34, .024)]
            i_ = [(0.136, 4, .036), (0.124, 28, .036), (0.128, 48, .036), (0.104, 50, .036), (0.092, 28, .036), (0.096, 0, .036), (0.094, -28, .036),
                  (0.106, -44, .036), (0.126, -26, .036)]
            objs.append(facet(f"kneetop.{sd}", [pt(kz + dz, ph, g) for dz, ph, g in o_], [pt(kz + dz, ph, g) for dz, ph, g in i_], f"upperleg.{sd}", ink=0.006))
            # below it, a tongue down the shin
            o_ = [(-0.070, 40, .020), (-0.128, 30, .020), (-0.178, 0, .018), (-0.128, -30, .020), (-0.070, -40, .020)]
            i_ = [(-0.080, 24, .034), (-0.120, 17, .032), (-0.148, 0, .030), (-0.120, -17, .032), (-0.080, -24, .034)]
            objs.append(facet(f"kneelow.{sd}", [pt(kz + dz, ph, g) for dz, ph, g in o_], [pt(kz + dz, ph, g) for dz, ph, g in i_], f"lowerleg.{sd}", ink=0.006))
            # black bindings crossed on the thigh, and a torn cuff over the boot's top
            for j, (zc, amp) in enumerate(((0.745, 0.036), (0.745, -0.036), (0.690, 0.014))):
                rows = [[pt(zc + amp * _hm.cos(D_(a_)) + dz, a_, 0.017 + 0.002 * j) for a_ in range(0, 361, 30)] for dz in (0.011, -0.011)]
                v, f, m = grid(rows, "leather")
                objs.append(_civ_skinw(mk(f"bind{j}.{sd}", v, f, m)))
            rows = [[pt(z + (jag if k % 2 else -jag), a_, g_) for k, a_ in enumerate(range(0, 361, 30))]
                    for z, g_, jag in ((0.350, 0.013, 0.0), (0.318, 0.030, 0.0), (0.262, 0.026, 0.014))]
            for row in rows:
                row[-1] = row[0].copy()
            v, f, m = grid(rows, "cloth_dusk")
            objs.append(hem_ink(_civ_skinw(mk(f"cuff.{sd}", v, f, m)), 0.006, zmax=0.29))
            for z, p0, p1, w in ((0.400, 100, 190, .010), (0.425, -60, 20, .009), (0.655, 110, 200, .011)):
                ln.append(([pt(z - 0.02 * k / 4 * (1 if k % 2 else 0.4), p0 + (p1 - p0) * k / 4, 0.03) for k in range(5)], w))
        lines(tr, ln, step=0.04, always=False)
        return objs

    def feet():
        src = obj("boots")
        bt = src.copy(); bt.data = src.data.copy(); bt.name = "h2_boots"; sc.collection.objects.link(bt)
        out = [bt]
        bm_ = bt.data
        tris = [tuple(p_.vertices) for p_ in bm_.polygons]
        for sd, sg in (("l", 1), ("r", -1)):                        # bone over the boot's front, cut from the boot itself
            keep = [t for t in tris if all(bm_.vertices[i].co.x * sg > 0 and bm_.vertices[i].co.y < 0.0 and bm_.vertices[i].co.z < 0.135 for i in t)
                    and max(bm_.vertices[i].co.z for i in t) > 0.012]
            ids = sorted({i for t in keep for i in t}); at = {i: k for k, i in enumerate(ids)}
            xs, ys = [bm_.vertices[i].co.x for i in ids], [bm_.vertices[i].co.y for i in ids]
            xc, ymin = (min(xs) + max(xs)) / 2, min(ys)
            vn = {i: _HV() for i in ids}
            for t in keep:
                p0 = [bm_.vertices[i].co for i in t]
                fn_ = (p0[1] - p0[0]).cross(p0[2] - p0[0])
                for i in t:
                    vn[i] += fn_
            V = []
            for i in ids:
                q = bm_.vertices[i].co + vn[i].normalized() * 0.011
                k = _civ_cl((ymin + 0.045 - q.y) / 0.055)            # drawn out to a point in front
                tip_ = 1 - 0.75 * abs(q.x - xc) / 0.05
                V.append(_HV((q.x, q.y - 0.030 * k * max(tip_, 0.0), max(q.z, 0.004))))
            o = mk(f"sabaton.{sd}", V, [tuple(at[i] for i in t) for t in keep], BONE, ref=lambda q, x_=xc: _HV((x_, min(q.y + 0.03, 0.0), 0.02)))
            _civ_skinw(o)
            lines(o, [([(xc - 0.050, y + 0.030, 0.03), (xc - 0.030, y + 0.014, 0.11), (xc, y, 0.14), (xc + 0.030, y + 0.014, 0.11), (xc + 0.050, y + 0.030, 0.03)], 0.007)
                      for y in (ymin + 0.050, ymin + 0.090, ymin + 0.130)], lift=0.007, step=0.035)
            out.append(hem_ink(o, 0.005))
        return out

    # ------------------------------------------------------------ the skirt: dark slate, torn, with the painting's hip plates
    def skirt():
        objs = []

        def panel(name, a0, a1, hem, chain, side, leg, back=False, seed=1, squash=1.0):
            rng = _hr.Random(seed)
            cols = max(4, int(round((a1 - a0) / 9.0)))
            nrow = 8
            hz = [hem + (rng.uniform(0.05, 0.12) if c % 2 else -rng.uniform(0.02, 0.09)) for c in range(cols + 1)]
            rows = []
            for r in range(nrow + 1):
                t = r / nrow
                row = []
                for c in range(cols + 1):
                    an = D_(a0 + (a1 - a0) * c / cols)
                    z = 1.0 + (hz[c] - 1.0) * t
                    drop = 1.0 - z
                    rx = 0.172 + 0.21 * drop * squash + (0.016 if c % 2 else -0.012) * t ** 0.5
                    ry = (0.130 if _hm.cos(an) > 0 else 0.120) + 0.20 * drop * squash + (0.016 if c % 2 else -0.012) * t ** 0.5
                    row.append(_HV((_hm.sin(an) * rx, -_hm.cos(an) * ry + (0.012 if _hm.cos(an) < 0 else 0.0), z)))
                rows.append(row)
            v, f, m = grid(rows, lambda r, c: CLOAK if c % 2 else CLOAK_B)
            sref = lambda c: _HV((0, 0.01, c.z))
            o = mk(name, v, f, m, ref=sref)
            co = np.array([p.co[:] for p in o.data.vertices])
            hipw = np.clip(1 - (1.0 - co[:, 2]) / 0.07, 0, 1)
            ws = _civ_chain_w(co, [f"{chain}_{k}" for k in range(1, 5)], 1.0, 0.27)  # the old panels' bones, so springs run
            legw, ls = _civ_legfollow(co, side, 1.0, leg, back=back)
            final = {"hips": hipw}
            for k_, w in ws.items():
                final[k_] = w * (1 - hipw) * (1 - ls)
            for k_, w in legw.items():
                final[k_] = w * (1 - hipw)
            _civ_setw(o, final)
            col_lines(o, rows, [(1, 1, 6, 0.010), (cols - 2, 1, 5, 0.010)], sref)
            return hem_ink(o, 0.009, zmax=hem + 0.10)
        objs.append(panel("skirt_l", 60, 104, 0.64, "cloth_left", "l", 0.85, seed=2))
        objs.append(panel("skirt_r", -104, -56, 0.60, "cloth_right", "r", 0.85, seed=5))
        objs.append(panel("skirt_b", 106, 254, 0.50, "cloth_back", "lr", 0.45, back=True, seed=8, squash=0.55))
        for sd, sg in (("l", 1), ("r", -1)):
            def tp(z, a_, g_):
                drop = 1.0 - z
                return _HV((_hm.sin(D_(a_)) * sg * (0.178 + 0.21 * drop + g_), -_hm.cos(D_(a_)) * (0.136 + 0.20 * drop + g_), z))
            o_ = [(0.975, 50, .012), (0.990, 78, .012), (0.965, 104, .012), (0.890, 112, .012), (0.800, 92, .016), (0.690, 74, .014), (0.800, 56, .014), (0.890, 40, .012)]
            i_ = [(0.950, 60, .028), (0.958, 78, .030), (0.942, 95, .028), (0.890, 98, .028), (0.820, 86, .028), (0.750, 75, .024), (0.820, 64, .028), (0.890, 54, .028)]
            ro, ri = [tp(*q) for q in o_], [tp(*q) for q in i_]
            o = facet(f"hip.{sd}", ro, ri, f"upperleg.{sd}", ink=0.008)
            lines(o, [([ri[1] + (ri[1] - _HV((0, 0, ri[1].z))).normalized() * 0.01, ri[5] + (ri[5] - _HV((0, 0, ri[5].z))).normalized() * 0.01], 0.008)], lift=0.002)
            objs.append(o)
        return objs

    # ------------------------------------------------------------ the pauldron: three bone lames, a round boss, an elbow cup
    def shoulder():
        ua, el = BV["upperarm.l"], BV["lowerarm.l"]
        objs = []

        def lame(name, x, prof, a0, a1, seg, bone, cy, cz, point=0.0):
            rows = []
            for k, (dx, r) in enumerate(prof):
                row = []
                for c in range(seg + 1):
                    u = c / seg
                    an = D_(a0 + (a1 - a0) * u)
                    last = k >= len(prof) - 2
                    row.append(_HV((x + dx + (point * (1 - abs(2 * u - 1)) if last else 0.0), cy + _hm.sin(an) * r, cz + _hm.cos(an) * r)))
                rows.append(row)
            v, f, m = grid(rows, lambda r, c: BONE if r < len(prof) - 2 else "shadow")
            o = mk(name, v, f, m, ref=lambda q: _HV((q.x, cy, cz)))
            _civ_rigid(o, bone)
            out = [p + (p - _HV((p.x, cy, cz))).normalized() * 0.006 for p in rows[len(prof) - 3]]
            return lines(o, [(out, 0.007)], lift=0.002, step=0.06)
        for k, (dx, r) in enumerate(((0.094, 0.092), (0.048, 0.104), (0.000, 0.117))):
            objs.append(lame(f"lame_{k}", ua.x + dx, [(-0.012, r * 0.90), (0.016, r), (0.050, r * 1.02), (0.062, r * 1.00), (0.058, r * 0.86)],
                             -118, 116, 6, "upperarm.l", ua.y - 0.004, ua.z, point=0.022))
        rows = []
        for e in (0, 32, 62, 84):
            r = 0.120 * _hm.cos(D_(e))
            rows.append([_HV((ua.x - 0.010 - 0.112 * _hm.sin(D_(e)), ua.y - 0.004 + _hm.sin(D_(a_)) * r, ua.z + _hm.cos(D_(a_)) * r)) for a_ in range(-118, 120, 39)])
        v, f, m = grid(rows, BONE)
        cap = _civ_rigid(mk("cap", v, f, m, ref=lambda q: _HV((ua.x + 0.02, ua.y, ua.z))), "upperarm.l")
        lines(cap, [([p + (p - _HV((ua.x, ua.y, ua.z))).normalized() * 0.005 for p in rows[1]], 0.007)], lift=0.002, step=0.06)
        objs.append(cap)
        # the round boss in front of the joint, as painted
        c0 = _HV((ua.x + 0.012, ua.y - 0.130, ua.z + 0.010))
        v, f, m = [], [], []
        for r, dy in ((0.036, 0.014), (0.036, -0.006), (0.024, -0.012), (0.018, -0.006)):
            v += [c0 + _HV((_hm.sin(D_(60 * k)) * r, dy, _hm.cos(D_(60 * k)) * r)) for k in range(6)]
        for k in range(3):
            for i in range(6):
                f.append((6 * k + i, 6 * k + (i + 1) % 6, 6 * k + 6 + (i + 1) % 6, 6 * k + 6 + i)); m.append(BONE if k < 2 else "shadow")
        f.append(tuple(range(18, 24))); m.append("steel_dark")
        objs.append(_civ_rigid(mk("boss", v, f, m, ref=lambda q: c0 + _HV((0, 0.05, 0))), "upperarm.l"))
        # a standing plate by the neck, and the elbow cup
        rows = [[_HV((0.105 + 0.016 * k + 0.012 * j, -0.085 + 0.040 * k, 1.470 + h_ * j)) for k in range(5)] for j, h_ in ((0, 0), (1, 0.055), (2, 0.048))]
        v, f, m = grid(rows, BONE)
        gd = _civ_rigid(mk("guard", v, f, m, ref=lambda q: _HV((0.0, 0.0, q.z))), "chest")
        objs.append(hem_ink(gd, 0.007))
        objs.append(lame("elbow", el.x - 0.030, [(-0.020, 0.058), (0.010, 0.070), (0.050, 0.074), (0.060, 0.072), (0.056, 0.062)], -110, 110, 6,
                         "lowerarm.l", el.y, el.z, point=0.030))
        return objs

    # ------------------------------------------------------------ the sword on his back: hilt over the right shoulder
    def sword():
        top, tip = _HV((-0.215, 0.0, 1.500)), _HV((0.330, 0.0, 0.640))
        y0 = max(_civ_back_y(x, 1.40) for x in (-0.12, 0.0, 0.12)) + 0.102
        top.y, tip.y = y0, y0 + 0.095
        d = (top - tip).normalized()                                # up the sword
        s = d.cross(_HV((0, 1, 0))).normalized()
        n_ = s.cross(d).normalized()
        if n_.y < 0:
            n_ = -n_
        L = (top - tip).length

        def loft(name, secs, mats, mid):
            """Sections (along d from the tip, half width, half thickness), six-sided, flat faces out."""
            v, f, m = [], [], []
            for l_, w, h_ in secs:
                c = tip + d * l_
                v += [c + s * a_ * w + n_ * b_ * h_ for a_, b_ in ((1, 0), (0.62, 1), (-0.62, 1), (-1, 0), (-0.62, -1), (0.62, -1))]
            for k in range(len(secs) - 1):
                for i in range(6):
                    f.append((6 * k + i, 6 * k + (i + 1) % 6, 6 * k + 6 + (i + 1) % 6, 6 * k + 6 + i)); m.append(mats[k])
            f += [tuple(range(6)), tuple(range(6 * len(secs) - 6, 6 * len(secs)))]; m += [mats[0], mats[-1]]
            return _civ_rigid(mk(name, v, f, m, ref=lambda q: tip + d * min(max((q - tip).dot(d), mid[0]), mid[1])), "chest")
        sh = loft("sheath", [(0.0, 0.006, 0.006), (0.085, 0.036, 0.013), (0.090, 0.032, 0.011), (L * 0.55, 0.036, 0.012), (L * 0.56, 0.041, 0.016),
                             (L * 0.60, 0.041, 0.016), (L * 0.61, 0.037, 0.012), (L - 0.075, 0.039, 0.013), (L - 0.070, 0.045, 0.018), (L, 0.045, 0.018)],
                  ["steel_dark", "steel_dark", "leather", BELT, BELT, BELT, "leather", "steel_dark", "steel_dark"], (0.03, L - 0.02))
        hl = loft("hilt", [(L + 0.030, 0.014, 0.012), (L + 0.062, 0.015, 0.013), (L + 0.070, 0.013, 0.011), (L + 0.110, 0.015, 0.013), (L + 0.118, 0.013, 0.011),
                           (L + 0.158, 0.015, 0.013), (L + 0.166, 0.013, 0.011), (L + 0.206, 0.015, 0.013), (L + 0.214, 0.013, 0.011), (L + 0.262, 0.014, 0.012)],
                  ["leather", "steel_dark"] * 4 + ["leather"], (L + 0.04, L + 0.25))
        pm = loft("pommel", [(L + 0.258, 0.016, 0.014), (L + 0.268, 0.030, 0.022), (L + 0.288, 0.030, 0.022), (L + 0.298, 0.018, 0.014)], ["steel_dark"] * 3, (L + 0.27, L + 0.285))
        # the guard: a straight bar with a knob at each end
        v, f, m = [], [], []
        c = tip + d * (L + 0.018)
        sec = [(-0.118, 0.010), (-0.112, 0.019), (-0.094, 0.019), (-0.088, 0.010), (-0.030, 0.011), (-0.024, 0.020), (0.024, 0.020), (0.030, 0.011),
               (0.088, 0.010), (0.094, 0.019), (0.112, 0.019), (0.118, 0.010)]
        for a_, r in sec:
            v += [c + s * a_ + d * r * _hm.cos(D_(72 * k)) + n_ * r * _hm.sin(D_(72 * k)) for k in range(5)]
        for k in range(len(sec) - 1):
            for i in range(5):
                f.append((5 * k + i, 5 * k + (i + 1) % 5, 5 * k + 5 + (i + 1) % 5, 5 * k + 5 + i)); m.append("steel_dark")
        f += [tuple(range(5)), tuple(range(5 * len(sec) - 5, 5 * len(sec)))]; m += ["steel_dark"] * 2
        gd = _civ_rigid(mk("xguard", v, f, m, ref=lambda q: c + s * min(max((q - c).dot(s), -0.11), 0.11)), "chest")
        return [sh, hl, pm, gd]

    # ------------------------------------------------------------ register
    def reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
        for k, o in enumerate(objs):
            o.name = o.name if o.name.startswith("h2_") else "h2_" + o.name
        PIECES.append((fname, slot, layer, [o.name for o in objs], hides, extra or {}))
        if fitted:
            globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
        log(f"heir2 {fname}: {sum(tri_count(o) for o in objs)} tris")
        return fname

    out = []
    out.append(reg("cloak_heir_ragged", "cloak", "cloak", cloak(), []))
    out.append(reg("head_heir_hood_open", "head", "cloak", hood(), ["head_top"]))
    fb = next(p_ for p_ in PIECES if p_[0] == "head_face_base")
    fc = []
    for n_ in fb[3]:
        o = obj(n_).copy(); o.data = o.data.copy(); o.name = "h2_face_" + n_; sc.collection.objects.link(o)
        for i, m_ in enumerate(o.data.materials):
            if m_ and m_.name == "skin_face":
                o.data.materials[i] = MAT["skin_heir"]
        fc.append(o)
    out.append(reg("head_heir_face", fb[1], fb[2], fc, fb[4], fb[5] if len(fb) > 5 else {}))
    out.append(reg("hair_heir_long", "hair", "cloak", hair(), []))
    o_ = shawl(); out.append(reg("neck_heir_shawl", "neck", "cloak", o_, ["neck"], fitted=o_))
    o_ = torso(); out.append(reg("torso_heir_harness", "torso", "underclothes", o_, ["torso"], fitted=o_[:1]))
    o_ = arms(); out.append(reg("arms_heir_cracks", "arms", "underclothes", o_, ["upper_arms", "forearms"], fitted=o_))
    out.append("hands_heir_gloves")
    o_ = legs(); out.append(reg("legs_heir_kneeguards", "legs", "underclothes", o_, ["legs"], fitted=o_[:1]))
    o_ = feet(); out.append(reg("feet_heir_bonecaps", "feet", "underclothes", o_, ["feet"], fitted=o_[:1]))
    out.append(reg("shoulder_l_heir_bone", "shoulder_l", "armour", shoulder(), []))
    out.append(reg("back_heir_sheath", "back", "armour", sword(), []))
    # the tabard keeps its name, slot and bones: only what it is made of changes
    sk = skirt()
    i = next(k for k, p_ in enumerate(PIECES) if p_[0] == "skirt_heir_tabard")
    PIECES[i] = ("skirt_heir_tabard", "skirt", "cloak", [o.name for o in sk], [])
    log(f"heir2 skirt_heir_tabard: {sum(tri_count(o) for o in sk)} tris")
    out.append("skirt_heir_tabard")
    OUTFITS["heir2"] = {"pieces": out, "default_build": {"lean": 0.3, "broad": 0.2}}


_h2_build()
