"""Outfit set `tower_sworn`: the five ELITE tower foes, the Sworn order (outfits elite1..elite5).
Exec'd inside make_modular.py's globals, after civ.py / plate.py / face_hair.py (file-name order).

The Sworn: a knightly order gone to ash. One shared base: a charcoal surcoat with the order's bone sun on the
chest, a blood-red coif/collar, a leather belt, the knee-length sworn skirt (split in front, bone hem), charcoal
sleeves and soot trousers (civ), steel vambraces, greaves and sabatons (plate), leather gloves (heir). One signature
piece each so they read apart:
  elite1 Sworn Blade      crested barbute (steel, blood-red crest, bare face in the T opening)
  elite2 Sworn Maul       heavy sun mantle (bone rays on charcoal) + big bone-rimmed pauldrons, sworn hood
  elite3 Sworn Keeper     bone mask with ember eyes in the sworn hood
  elite4 Sworn Warden     tall sworn helm (ember eye slit, bone brow band, a bone sun standing on its crown) + cloak
  elite5 Sworn Keeper II  sworn cloak (bone sun on the back) with the sworn hood, ember eyes

New pieces (objects prefixed ts_):
  torso_ts_surcoat       underclothes  surcoat + collar + belt + sun sigil            (hides torso, neck)
  skirt_ts_skirt         cloak         two front panels (one per thigh) + back panel, chains
  head_ts_hood           cloak         hood, lining, shadow veil                      (hides hair)
  head_ts_eyes           face          two ember eyes for the hood's veil
  head_ts_mask           face          bone mask, shadow sockets, ember eyes, mouth slits
  head_ts_barbute        armour        crested barbute                                (hides hair)
  head_ts_tallhelm       armour        tall helm with its sun                         (hides hair)
  neck_ts_cloak          cloak         yoke + long cloak with the bone sun (chain)
  neck_ts_sunmantle      cloak         heavy sun mantle
  shoulder_l/r_ts_pauldron  armour     big pauldrons (rigid upper arm)
"""


def _ts_build():
    import math as _m
    import random as _r

    import bmesh as _bm
    from mathutils.bvhtree import BVHTree as _BVH

    T = "ts_"
    rng = _r.Random(77)
    lin, new_obj = ns["lin"], ns["new_obj"]
    wrap_out, body_weights = ns["wrap_out"], ns["body_weights"]
    V, Dg = Vector, _m.radians
    yc = float(BV["spine"].y)

    def getmat(n, hexc):
        m_ = bpy.data.materials.get(n)
        if m_ is None:
            m_ = bpy.data.materials.new(n)
            m_.diffuse_color = lin(hexc)
            m_.use_nodes = True
            b_ = m_.node_tree.nodes.get("Principled BSDF")
            if b_:
                b_.inputs["Base Color"].default_value = lin(hexc)
                b_.inputs["Roughness"].default_value = 0.9
        MAT[n] = m_
        if n not in MNAMES:
            MNAMES.append(n)

    # all existing names with their existing colours (created here only if their set did not run)
    getmat("robe_charcoal", "#3B4050")
    getmat("blood_dark", "#7A1A14")
    getmat("bone_ivory", "#E8E0CA")
    CH, BL, BN = "robe_charcoal", "blood_dark", "bone_ivory"

    def faces_in(*regs, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regs and pred(i)]

    def skin_weights(o):
        for v in o.data.vertices:
            bw = body_weights(v.co)
            for j in np.nonzero(bw > 1e-3)[0]:
                o.vertex_groups[GN[j]].add([v.index], float(bw[j]), "REPLACE")
        return o

    def set_weights(o, final):
        for k, w in final.items():
            g_ = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g_.add([int(vi)], float(w[vi]), "REPLACE")

    def rigid(o, bone, flat=False):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = not flat
        return o

    def weld(o, d=1e-4):
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.remove_doubles(b_, verts=b_.verts[:], dist=d)
        b_.to_mesh(o.data); b_.free()

    def orient(o, flip=False):
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        if flip:
            _bm.ops.reverse_faces(b_, faces=b_.faces[:])
        b_.to_mesh(o.data); b_.free()
        return o

    def mesh(name, verts, faces, mats, out=None):
        """out: a direction (or f(centre) -> direction) every face must look along."""
        b_ = _bm.new()
        vs = [b_.verts.new(V(v)) for v in verts]
        for f, mt in zip(faces, mats):
            if out is not None:
                cen = sum((V(verts[i]) for i in f), V()) / len(f)
                nrm = (V(verts[f[1]]) - V(verts[f[0]])).cross(V(verts[f[2]]) - V(verts[f[0]]))
                if nrm.dot(out(cen) if callable(out) else out) < 0:
                    f = tuple(reversed(f))
            bf = b_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(mt)
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        for p_ in me.polygons:
            p_.use_smooth = True  # the game's hull outline tears on split normals
        return new_obj(name, me)

    def obj_tree(o):
        return _BVH.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(p_.vertices) for p_ in o.data.polygons])

    def ribbon(name, pts, width, off, mat, closed=False):
        n = len(pts)
        rows = []
        for i, p_ in enumerate(pts):
            a_ = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
            b_ = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
            tg = (b_ - a_).normalized()
            _, nrm, _, _ = BODY_BVH.find_nearest(p_)
            sd = tg.cross(nrm).normalized()
            rows.append([wrap_out(p_ + sd * width / 2, off), wrap_out(p_ - sd * width / 2, off)])
        if closed:
            rows.append([q.copy() for q in rows[0]])
        o = grid_obj(name, rows, lambda r, c: mat)
        if closed:
            weld(o)
        skin_weights(o)
        return o

    def ring_at(z_of_ang, n=20):
        out = []
        for k in range(n):
            an = 2 * _m.pi * k / n
            z = z_of_ang(an)
            d = V((_m.sin(an), -_m.cos(an), 0.0))
            hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z)) + d * 0.6, -d)
            out.append(hit if hit is not None else V((0, yc, z)) + d * 0.15)
        return out

    def sun(cx, cz, rd, r0, r1, put, nray=8, nd=16, half=11.0, rot=0.0):
        """The order's sun in a plane: a disc (radius rd) and nray pointed rays from r0 to r1. put(a, b) -> Vector for
        plane coords. Returns verts, faces."""
        vs, fs = [put(cx, cz)], []
        for k in range(nd):
            an = 2 * _m.pi * k / nd
            vs.append(put(cx + rd * _m.cos(an), cz + rd * _m.sin(an)))
        for k in range(nd):
            fs.append((0, 1 + k, 1 + (k + 1) % nd))
        for k in range(nray):
            an = 2 * _m.pi * k / nray + Dg(90 + rot)
            b0 = len(vs)
            for da, rr in ((-Dg(half), r0), (Dg(half), r0), (0.0, r1)):
                vs.append(put(cx + rr * _m.cos(an + da), cz + rr * _m.sin(an + da)))
            fs.append((b0, b0 + 1, b0 + 2))
        return vs, fs

    def hang(name, a0, a1, z0, hem, mat_of, chain, leg_share, top_bone="hips", cols=None, nrow=8, off0=0.024,
             bloom=0.12, side_blend=0.12, xs=1.0, hip_share=0.0, low=0.45, ramp=0.12):
        """A hanging cloth panel round the trunk from angle a0 to a1 (0 = front, +90 = the figure's left), top at z0,
        hem z per column fraction hem(u). On a cloth chain, shared with the legs (as keeper.py's hang)."""
        cols = cols or max(2, int(round((a1 - a0) / Dg(9))))
        hz = [hem(c / cols) for c in range(cols + 1)]
        tops = []
        for c in range(cols + 1):
            an_ = a0 + (a1 - a0) * c / cols
            d = V((_m.sin(an_), -_m.cos(an_), 0))
            h_, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z0)) + d * 0.6, -d)
            tops.append((h_ if h_ is not None else V((0, yc, z0)) + d * 0.15, d, an_))
        rows = []
        rad = [0.0] * (cols + 1)
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c, (h_, d, an_) in enumerate(tops):
                z = z0 + (hz[c] - z0) * t
                drop = z0 - z
                q = V((h_.x, h_.y, z)) + d * off0 + V((d.x * xs, d.y, 0)) * (bloom * drop + 0.004 * _m.sin(c * 2.3 + r) * t)
                need = off0 + 0.02 * float(np.clip((0.95 - z) / 0.2, 0, 1))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                ax_ = V((0, yc, z))
                want = (q - ax_).dot(d)
                for tr in LEG_TREES:  # outside the leg armour worn under it (cuisses, poleyns)
                    for dz in (-0.02, 0.0, 0.02):
                        loc, _, _, dist = tr.ray_cast(V((0, yc, z + dz)) + d * 0.8, -d, 0.8)
                        if loc is not None:
                            want = max(want, 0.8 - dist + 0.020)
                rad[c] = max(rad[c], want) if r else want  # it falls straight: never back in under a bulge above
                row.append(q + d * (rad[c] - (q - ax_).dot(d)))
            rows.append(row)
        o = grid_obj(name, rows, lambda r, c: mat_of(r / nrow, c, cols))
        for p_ in o.data.polygons:
            p_.use_smooth = True
        mid = cols // 2
        zb = sum(hz) / len(hz)
        nb = 3
        js = [V((rows[0][mid].x, rows[0][mid].y, z0 + (zb - z0) * j / nb)) for j in range(nb + 1)]
        for j in range(1, nb + 1):
            rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - js[j].z))
            js[j] = rows[rr_][mid].copy()
        ch = add_chain(chain, js, top_bone)

        def weights(co):
            u = np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1.3) * nb
            topw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
            ws, tot = {}, np.zeros(len(co))
            for j in range(nb):
                w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
                if j == 0:
                    w = np.where(u < 0.5, 1.0, w)
                if j == nb - 1:
                    w = np.where(u > nb - 0.5, 1.0, w)
                ws[ch[j]] = w; tot += w
            legw = {}
            down = np.clip((min(z0, 1.0) - co[:, 2]) / ramp, 0, 1)
            lowf = low * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            for s_ in "lr":
                sw = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / side_blend, 0, 1)
                w = sw * leg_share * down
                legw[f"upperleg.{s_}"] = w * (1 - lowf)
                legw[f"lowerleg.{s_}"] = w * lowf
            lsum = sum(legw.values())
            rest = (1 - topw) * (1 - lsum)
            final = {top_bone: topw}
            for k, w in ws.items():
                final[k] = w / np.maximum(tot, 1e-9) * rest
            for k, w in legw.items():
                final[k] = w * (1 - topw)
            if hip_share:
                h = hip_share * np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1) * (1 - topw)
                for k in ws:
                    final[k] = final[k] * (1 - h)
                final["hips"] = final.get("hips", 0) + h
            s_ = sum(final.values())
            return {k: w / np.maximum(s_, 1e-9) for k, w in final.items()}

        set_weights(o, weights(np.array([v.co[:] for v in o.data.vertices])))
        return o, weights

    objs = {}
    LEG_TREES = [obj_tree(bpy.data.objects[n]) for n in globals().get("PLATE", {}).get("legs_plate_greaves", [])]

    # ------------------------------------------------------------ torso: surcoat, collar, belt, the bone sun
    surcoat = shell(T + "surcoat", faces_in("torso"), 0.012, CH, smooth=3, clear=0.008)
    collar = shell(T + "collar", faces_in("neck"), 0.028, BL, smooth=3, clear=0.020)
    belt = ribbon(T + "belt", ring_at(lambda an: 1.045, 24), 0.040, 0.024, "leather", True)
    hitb, _, _, _ = BODY_BVH.ray_cast(V((0, -0.6, 1.045)), V((0, 1, 0)))
    bk_c = hitb + V((0, -0.034, 0))
    buckle = mesh(T + "buckle", [bk_c + V((sx * 0.026, 0, sz * 0.026)) for sx, sz in ((-1, 0), (0, -1), (1, 0), (0, 1))],
                  [(0, 1, 2, 3)], [BN], out=V((0, -1, 0)))
    skin_weights(buckle)

    def on_chest(x, z, lift=0.022):
        h_, _, _, _ = BODY_BVH.ray_cast(V((x, -0.6, z)), V((0, 1, 0)))
        return h_ + V((0, -lift, 0))

    sv, sf = sun(0.0, 1.300, 0.040, 0.050, 0.092, on_chest)
    sigil = mesh(T + "sigil", sv, sf, [BN] * len(sf), out=V((0, -1, 0)))
    skin_weights(sigil)
    objs["torso"] = [surcoat, collar, belt, buckle, sigil]

    # ------------------------------------------------------------ skirt: split front (one panel per thigh), back panel
    def sk_mat_l(t, c, n):
        return BN if t > 0.86 else (BL if c == 0 else CH)

    def sk_mat_r(t, c, n):
        return BN if t > 0.86 else (BL if c == n - 1 else CH)

    def sk_mat_b(t, c, n):
        return BN if t > 0.89 else CH

    fhem = lambda u: 0.635 + 0.010 * _m.sin(u * 5)
    sk_l, _ = hang(T + "skirt_fl", Dg(3), Dg(97), 1.00, fhem, sk_mat_l, "cloth_ts_skirt_l", 0.85, cols=9, nrow=10,
                   off0=0.028, bloom=0.10, side_blend=0.02, low=0.5)
    sk_r, _ = hang(T + "skirt_fr", Dg(-97), Dg(-3), 1.00, lambda u: fhem(1 - u), sk_mat_r, "cloth_ts_skirt_r", 0.85,
                   cols=9, nrow=10, off0=0.028, bloom=0.10, side_blend=0.02, low=0.5)
    sk_b, _ = hang(T + "skirt_back", Dg(95), Dg(265), 1.00, lambda u: 0.50 + 0.012 * _m.sin(u * 11), sk_mat_b,
                   "cloth_ts_skirt_b", 0.45, cols=14, nrow=12, off0=0.026, bloom=0.13)
    objs["skirt"] = [sk_l, sk_r, sk_b]

    # ------------------------------------------------------------ head geometry helpers (axis through the skull)
    hv = P[P[:, 2] > 1.64]
    yh = float((hv[:, 1].min() + hv[:, 1].max()) / 2)

    def hd(th):
        t = Dg(th)
        return V((_m.sin(t), -_m.cos(t), 0.0))

    def body_r(th, z):
        d = hd(th)
        loc, _, _, dist = BODY_BVH.ray_cast(V((0, yh, z)) + d * 0.5, -d, 0.5)
        return 0.5 - dist if loc is not None else 0.0

    def cast(th, z, off, trees):
        """A point `off` proud of the outermost of the body and the given trees, seen from outside at (theta, z)."""
        d = hd(th)
        o = V((0.0, yh, z)) + d * 0.5
        best = 0.45
        for tr in [BODY_BVH] + trees:
            loc, _, _, dist = tr.ray_cast(o, -d, 0.5)
            if loc is not None and dist < best:
                best = dist
        return o - d * (best - off)

    def polys(name, items, trees):
        """items: (pts [(theta, z)], off, material): fans about their centroid, looking out, rigid to head."""
        vs, fs, ms = [], [], []
        for pts, off, m in items:
            i0, n = len(vs), len(pts)
            vs.extend(cast(th, z, off, trees) for th, z in pts)
            vs.append(cast(sum(p_[0] for p_ in pts) / n, sum(p_[1] for p_ in pts) / n, off, trees))
            for k in range(n):
                fs.append((i0 + n, i0 + k, i0 + (k + 1) % n)); ms.append(m)
        o = mesh(name, vs, fs, ms, out=lambda c: V((c.x, c.y - yh, 0.0)))
        return rigid(o, "head", flat=False)

    def ring_R(ths, z0, z1, off):
        R = np.array([max(body_r(th, z0 + (z1 - z0) * k / 9) for k in range(10)) for th in ths]) + off
        n = len(ths) - 1  # first and last are the same direction
        for _ in range(3):
            c = R[:n]
            c = np.maximum(c, 0.5 * c + 0.25 * (np.roll(c, 1) + np.roll(c, -1)))
            R = np.concatenate([c, c[:1]])
        return R

    def dome(name, ths, zrows, R, zs, ztop, angs, mat_of, keep=None, flare=None, dr=0.0, flip=False, off=0.026):
        """A helm: vertical wall rows at zrows (radius R per theta), then an elliptical cap from zs to ztop."""
        rows = []
        for z in zrows:
            rows.append([V((0, yh, z)) + hd(th) * ((R[i] + dr) * (flare(th, z) if flare else 1.0)) for i, th in enumerate(ths)])
        for a in angs:
            z = zs + (ztop - zs) * _m.sin(Dg(a))
            row = []
            for i, th in enumerate(ths):
                r = max((R[i] + dr) * _m.cos(Dg(a)), (body_r(th, z) + off + dr) if a < 89 else 0.0)
                row.append(V((0, yh, z)) + hd(th) * r)
            rows.append(row)
        o = grid_obj(name, rows, mat_of, keep_face=keep)
        weld(o)
        orient(o, flip)
        return rigid(o, "head", flat=False)

    # ------------------------------------------------------------ head: the sworn hood (veil in shadow), eyes, mask
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.60:
            co.y -= 0.070 * max(0.0, (z - 1.60) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.60:
            co.y += 0.030
        co.z += 0.060 * max(0.0, (z - 1.72) / 0.09) ** 1.5  # a peaked crown
        co.x *= 1.0 + 0.12 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hood_f = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell(T + "hood", hood_f, lambda s_: 0.046 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, CH,
                 push=hood_push, smooth=3, clear=0.036)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.032 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.023)
    for p_ in lining.data.polygons:
        p_.flip()
    veil = shell(T + "veil", faces_in("face_upper", "face_lower"), 0.014, "shadow", smooth=4, clear=0.010, rigid="head")
    objs["hood"] = [hood, lining, veil]
    vt = [obj_tree(veil)]
    eye = [(6, 1.704), (15, 1.720), (27, 1.729), (37, 1.725), (28, 1.709), (15, 1.699)]  # almond, outer corner lifted
    eyes = polys(T + "eyes", [([(sg * a_, z_) for a_, z_ in eye], 0.006, "ember") for sg in (1, -1)], vt)
    objs["eyes"] = [eyes]

    def mask_push(co, s_):  # a keeled mask: a ridge down the middle, the cheeks swept back
        if co.y < yh:
            co.y -= 0.016 * max(0.0, 1.0 - abs(co.x) / 0.05)
        return co

    mask = shell(T + "mask", faces_in("face_upper", "face_lower"), 0.026, BN, push=mask_push, smooth=4, clear=0.020,
                 rigid="head")
    mt = [obj_tree(mask)]
    sock = [(4, 1.703), (14, 1.724), (27, 1.734), (39, 1.729), (30, 1.706), (15, 1.694)]
    slit = [(9, 1.706), (16, 1.717), (26, 1.723), (33, 1.720), (26, 1.711), (16, 1.704)]
    mi = []
    for sg in (1, -1):
        mi.append(([(sg * a_, z_) for a_, z_ in sock], 0.003, "shadow"))
        mi.append(([(sg * a_, z_) for a_, z_ in slit], 0.006, "ember"))
    for a_ in (-13, 0, 13):  # breath slits
        mi.append(([(a_ - 2.5, 1.598), (a_ + 2.5, 1.598), (a_ + 2.5, 1.640), (a_ - 2.5, 1.640)], 0.003, "shadow"))
    mask_marks = polys(T + "mask_marks", mi, mt)
    objs["mask"] = [mask, mask_marks]

    # ------------------------------------------------------------ head: crested barbute (elite1)
    half = [0, 5, 16, 27, 38, 52, 68, 84, 100, 116, 132, 148, 164, 180]
    bths = [-a for a in reversed(half[1:])] + half
    bz = [1.600, 1.635, 1.670, 1.705, 1.740, 1.768]
    bR = ring_R(bths, 1.63, 1.79, 0.028)
    bang = [20, 40, 58, 74, 90]

    def b_keep(r, c):
        mid = abs(0.5 * (bths[c] + bths[c + 1]))
        if r < 4 and 5 < mid < 38:
            return False  # the face opening
        if r < 2 and mid < 5:
            return False  # the nasal stops above the mouth
        return True

    b_flare = lambda th, z: 1.0 + 0.10 * max(0.0, (1.66 - z) / 0.06) * (1.0 if abs(th) > 45 else 0.0)
    barb = dome(T + "barbute", bths, bz, bR, 1.768, 1.842, bang, lambda r, c: "steel", keep=b_keep, flare=b_flare)
    barb_in = dome(T + "barbute_in", bths, bz, bR, 1.768, 1.842, bang, lambda r, c: "shadow", keep=b_keep,
                   flare=b_flare, dr=-0.010, flip=True)
    # the crest: a blood-red fin from the brow over the crown to the nape
    cp = []
    for z in (1.745, 1.768):
        cp.append(V((0, yh, z)) + hd(0) * bR[len(half) - 1])
    for a in bang[:-1]:
        cp.append(V((0, yh, 1.768 + 0.074 * _m.sin(Dg(a)))) + hd(0) * bR[len(half) - 1] * _m.cos(Dg(a)))
    cp.append(V((0, yh, 1.842)))
    for a in reversed(bang[:-1]):
        cp.append(V((0, yh, 1.768 + 0.074 * _m.sin(Dg(a)))) + hd(180) * bR[-1] * _m.cos(Dg(a)))
    for z in (1.768, 1.72, 1.67):
        cp.append(V((0, yh, z)) + hd(180) * bR[-1])
    n_ = len(cp)
    rows = [[], [], []]
    for k, p_ in enumerate(cp):
        s = k / (n_ - 1)
        out = (p_ - V((0, yh, 1.74))).normalized()
        h = 0.012 + 0.070 * _m.sin(_m.pi * min(1.0, s * 1.15)) ** 0.7
        base = p_ - out * 0.006
        rows[0].append(base + V((0.011, 0, 0)))
        rows[1].append(p_ + out * h)
        rows[2].append(base - V((0.011, 0, 0)))
    crest = grid_obj(T + "crest", rows, lambda r, c: BL)
    rigid(crest, "head")
    objs["barbute"] = [barb, barb_in, crest]

    # ------------------------------------------------------------ head: tall sworn helm (elite4)
    tths = [-180 + 15 * k for k in range(25)]
    tz = [1.565, 1.60, 1.64, 1.675, 1.697, 1.731, 1.752, 1.782]
    tR = ring_R(tths, 1.57, 1.79, 0.030)
    tang = [16, 32, 48, 63, 77, 90]

    def t_mat(r, c):
        mid = abs(0.5 * (tths[c] + tths[c + 1]))
        if r == 4 and mid < 55:
            return "shadow"  # the eye slit
        if r == 6:
            return BN  # the brow band
        if r < 4 and mid < 7.6:
            return BN  # a bone keel down the face
        return "steel"

    tall = dome(T + "tallhelm", tths, tz, tR, 1.782, 1.925, tang, t_mat, off=0.028)
    tt = [obj_tree(tall)]
    t_eye = [(10, 1.704), (20, 1.722), (34, 1.726), (46, 1.720), (34, 1.707), (20, 1.702)]
    t_eyes = polys(T + "tallhelm_eyes", [([(sg * a_, z_) for a_, z_ in t_eye], 0.003, "ember") for sg in (1, -1)], tt)
    # the order's sun standing on the crown (two faces, front and back)
    sy = yh
    tsun = []
    for sgn in (-1, 1):
        sv, sf = sun(0.0, 2.005, 0.044, 0.054, 0.098, lambda a, b: V((a, sy + sgn * 0.005, b)))
        tsun.append(rigid(mesh(T + f"tallhelm_sun{'f' if sgn < 0 else 'b'}", sv, sf, [BN] * len(sf), out=V((0, sgn, 0))), "head"))
    stem = mesh(T + "tallhelm_stem", [V((sx * 0.012, sy + sy_ * 0.006, z)) for z in (1.90, 1.97) for sx, sy_ in
                                      ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], ["steel"] * 4,
                out=lambda c: V((c.x, c.y - sy, 0)))
    rigid(stem, "head")
    objs["tallhelm"] = [tall, t_eyes, stem] + tsun

    # ------------------------------------------------------------ neck: the sworn cloak (yoke, long back, bone sun)
    def yoke(name, mat_of, drop_f, drop_s, drop_b, rad_s, rad_f, rad_b, ncol=32, nrow=4, gap=0.0, off0=0.042,
             off1=0.030, zig=None, ztop=1.565):
        rows = []
        for r in range(nrow + 1):
            row = []
            for c in range(ncol + 1):
                t = r / nrow * (zig(c) if zig else 1.0)
                th = gap + (2 * _m.pi - 2 * gap) * c / ncol
                fr, bk, sd = max(0.0, _m.cos(th)), max(0.0, -_m.cos(th)), _m.sin(th) ** 2
                drop = drop_f * fr + drop_s * sd + drop_b * bk ** 2
                rad = 0.090 + t * (rad_s * sd + rad_f * fr + rad_b * bk)
                p_ = V((_m.sin(th) * rad, -_m.cos(th) * rad * 0.95 + 0.012, ztop - t * drop))
                row.append(wrap_out(p_, off0 + off1 * t))
            rows.append(row)
        for row in rows:
            for q in row:
                for _ in range(4):
                    loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                    if (q - loc).dot(nrm) >= off0 * 0.7:
                        break
                    q[:] = loc + nrm * off0
        o = grid_obj(name, rows, mat_of)
        if not gap:
            weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weights(o)

    ck_yoke = yoke(T + "cloak_yoke", lambda r, c: BN if r == 3 else CH, 0.13, 0.10, 0.14, 0.14, 0.06, 0.08, gap=Dg(5))
    hy, _, _, _ = BODY_BVH.ray_cast(V((0, -0.6, 1.455)), V((0, 1, 0)))
    cl_c = hy + V((0, -0.085, 0))
    sv, sf = sun(0.0, 0.0, 0.020, 0.024, 0.040, lambda a, b: cl_c + V((a, 0, b)), nd=10)
    clasp = rigid(mesh(T + "cloak_clasp", sv, sf, [BN] * len(sf), out=V((0, -1, 0))), "chest")

    cz = [1.46 - 0.01 * k for k in range(140)]
    cx = list(np.linspace(-0.22, 0.22, 23))
    bk = np.full((len(cx), len(cz)), -1.0)
    for i, x in enumerate(cx):
        for j, z in enumerate(cz):
            h_ = BODY_BVH.ray_cast(V((x, 0.6, z)), V((0, -1, 0)))[0]
            bk[i, j] = h_.y if h_ is not None else -1.0
    bprof = np.maximum.accumulate(np.maximum.reduce([np.roll(bk, s_, axis=0) for s_ in (-1, 0, 1)]), axis=1)

    def back_y(x, z):
        col = np.array([np.interp(-z, [-q for q in cz], bprof[i]) for i in range(len(cx))])
        return float(np.interp(max(-0.22, min(0.22, x)), cx, col))

    def cloak(cols=16, nrow=13, ztop=1.43, halfw=0.205, spread=0.70, off=0.050, bloom=0.10):
        hem = [0.20 + 0.03 * abs(c / cols * 2 - 1) ** 2 + 0.012 * _m.sin(c * 1.9) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                sg = -1.0 if c < cols / 2 else 1.0
                u = abs(c / cols * 2 - 1)
                x0 = sg * u * halfw
                z = ztop + (hem[c] - ztop) * t
                x = x0 * (1 + spread * t ** 1.2)
                y = back_y(x0, z) + off + bloom * t ** 1.4 + 0.012 * _m.sin(c * 2.2 + 0.6) * t ** 0.7
                y -= 0.13 * u ** 2.2 * (0.35 + 0.65 * t)  # the edges wrap forward round the sides, behind the arms
                q = V((x, y, z))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < off:
                    q = loc + nrm * off
                row.append(q)
            rows.append(row)
        o = grid_obj(T + "cloak", rows, lambda r, c: BN if r == nrow - 1 else CH)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        zb = sum(hem) / len(hem)
        mid = cols // 2
        js = []
        for j in range(4):
            z = ztop - 0.05 + (zb + 0.06 - ztop + 0.05) * j / 3
            rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(V((rows[rr_][mid].x, rows[rr_][mid].y, z)))
        ch = add_chain("cloth_ts_cloak", js, "chest")

        def weights(co):
            u_ = np.clip((ztop - co[:, 2]) / max(ztop - zb, 1e-3), 0, 1.3) * 3
            topw = np.clip(1 - (ztop - co[:, 2]) / 0.10, 0, 1)
            ws, tot = {}, np.zeros(len(co))
            for j in range(3):
                w = np.clip(1 - np.abs(u_ - (j + 0.5)), 0, 1)
                if j == 0:
                    w = np.where(u_ < 0.5, 1.0, w)
                if j == 2:
                    w = np.where(u_ > 2.5, 1.0, w)
                ws[ch[j]] = w; tot += w
            hipw = 0.45 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1) * (1 - topw)  # the hem partly on the hips
            final = {"chest": topw, "hips": hipw}
            for k, w in ws.items():
                final[k] = w / np.maximum(tot, 1e-9) * (1 - topw) * (1 - hipw / np.maximum(1 - topw, 1e-9))
            s_ = sum(final.values())
            return {k: w / np.maximum(s_, 1e-9) for k, w in final.items()}

        set_weights(o, weights(np.array([v.co[:] for v in o.data.vertices])))
        return o, weights

    ck, ck_w = cloak()
    ckt = obj_tree(ck)

    def on_cloak(x, z):
        h_, _, _, _ = ckt.ray_cast(V((x, 0.9, z)), V((0, -1, 0)))
        return (h_ if h_ is not None else V((x, 0.2, z))) + V((0, 0.007, 0))

    sv, sf = sun(0.0, 1.08, 0.060, 0.074, 0.135, on_cloak)
    ck_sun = mesh(T + "cloak_sun", sv, sf, [BN] * len(sf), out=V((0, 1, 0)))
    set_weights(ck_sun, ck_w(np.array([v.co[:] for v in ck_sun.data.vertices])))
    objs["cloak"] = [ck_yoke, clasp, ck, ck_sun]

    # ------------------------------------------------------------ neck: heavy sun mantle (elite2) + big pauldrons
    zigf = lambda c: (1.0, 0.80, 0.62, 0.80)[(c + 1) % 4]  # a pointed ray every four columns
    mantle = yoke(T + "sunmantle", lambda r, c: BN, 0.27, 0.10, 0.25, 0.075, 0.10, 0.10,
                  ncol=40, nrow=5, off0=0.046, off1=0.034, zig=zigf)
    mantle_in = yoke(T + "sunmantle_under", lambda r, c: BL, 0.225, 0.09, 0.21, 0.066, 0.085, 0.085, ncol=40, nrow=3,
                     off0=0.038, off1=0.022)
    objs["sunmantle"] = [mantle, mantle_in]

    def pauldron(s_, sg):
        J = V(BV[f"upperarm.{s_}"])
        X = V((sg, 0, 0))

        def pt(phi, psi, R):
            perp = V((0, -_m.sin(Dg(psi)), _m.cos(Dg(psi))))
            return J + X * (R * _m.cos(Dg(phi))) + perp * (R * _m.sin(Dg(phi)))

        def clr(p_, d=0.034):
            loc, nrm, _, _ = BODY_BVH.find_nearest(p_)
            return loc + nrm * d if (p_ - loc).dot(nrm) < d else p_

        psis = list(np.linspace(-112, 112, 11))
        rows = [[clr(pt(phi, a, 0.142)) for a in psis] for phi in (128, 112, 96, 80, 64)]
        rows.append([clr(pt(58, a, 0.152)) for a in psis])  # a turned-out bone rim
        cap = grid_obj(T + f"pauldron_cap_{s_}", rows, lambda r, c: BN if r == 4 else "steel")
        orient(cap)
        rows = [[clr(pt(phi, a, R)) for a in psis] for phi, R in ((62, 0.128), (44, 0.132), (30, 0.150))]
        lame = grid_obj(T + f"pauldron_lame_{s_}", rows, lambda r, c: "steel")
        orient(lame)
        # a bone sun boss on top of the cap
        c0 = pt(96, 0, 0.146)
        ux, uy = X, V((0, -1, 0))
        sv, sf = sun(0.0, 0.0, 0.022, 0.027, 0.046, lambda a, b: c0 + ux * a + uy * b + V((0, 0, -0.9 * (a * a + b * b))),
                     nd=10)
        boss = mesh(T + f"pauldron_boss_{s_}", sv, sf, [BN] * len(sf), out=V((0, 0, 1)))
        out = []
        for o in (cap, lame, boss):
            out.append(rigid(o, f"upperarm.{s_}", flat=(o is boss)))
        return out

    objs["pauldron_l"] = pauldron("l", 1.0)
    objs["pauldron_r"] = pauldron("r", -1.0)

    # ------------------------------------------------------------ register
    for os_ in objs.values():
        for o in os_:
            o.data.update()
    nm = lambda k: [o.name for o in objs[k]]
    HEADR = ["head_top", "face_upper", "face_lower"]
    PIECES.extend([
        ("torso_ts_surcoat", "torso", "underclothes", nm("torso"), ["torso", "neck"]),
        ("skirt_ts_skirt", "skirt", "cloak", nm("skirt"), []),
        ("head_ts_hood", "head", "cloak", nm("hood"), HEADR, {"hides_slots": ["hair"]}),
        ("head_ts_eyes", "face", "underclothes", nm("eyes"), ["face_upper", "face_lower"]),
        ("head_ts_mask", "face", "underclothes", nm("mask"), ["face_upper", "face_lower"]),
        ("head_ts_barbute", "head", "armour", nm("barbute"), ["head_top"], {"hides_slots": ["hair"]}),
        ("head_ts_tallhelm", "head", "armour", nm("tallhelm"), HEADR, {"hides_slots": ["hair"]}),
        ("neck_ts_cloak", "neck", "cloak", nm("cloak"), []),
        ("neck_ts_sunmantle", "neck", "cloak", nm("sunmantle"), []),
        ("shoulder_l_ts_pauldron", "shoulder_l", "armour", nm("pauldron_l"), []),
        ("shoulder_r_ts_pauldron", "shoulder_r", "armour", nm("pauldron_r"), []),
    ])
    base = ["torso_ts_surcoat", "skirt_ts_skirt", civ_sleeves("robe_charcoal"), "arms_plate_vambraces",
            "hands_heir_gloves", civ_trousers("cloth_soot"), "legs_plate_greaves", "feet_plate_sabatons"]
    OUTFITS["elite1"] = {"pieces": base + ["head_ts_barbute", "head_face_base"],
                         "default_build": {"lean": 0.5, "narrow_waist": 0.3}}
    OUTFITS["elite2"] = {"pieces": base + ["head_ts_hood", "head_ts_eyes", "neck_ts_sunmantle",
                                           "shoulder_l_ts_pauldron", "shoulder_r_ts_pauldron"],
                         "default_build": {"bulk": 1.0, "broad": 0.8, "heavy": 0.6, "thick_arms": 0.6}}
    OUTFITS["elite3"] = {"pieces": base + ["head_ts_hood", "head_ts_mask"], "default_build": {"lean": 0.6}}
    OUTFITS["elite4"] = {"pieces": base + ["head_ts_tallhelm", "neck_ts_cloak"],
                         "default_build": {"broad": 0.4, "bulk": 0.2}}
    OUTFITS["elite5"] = {"pieces": base + ["head_ts_hood", "head_ts_eyes", "neck_ts_cloak"],
                         "default_build": {"lean": 0.3}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({"torso_ts_surcoat": [surcoat.name, collar.name, belt.name], "head_ts_hood": [hood.name, veil.name],
               "head_ts_mask": [mask.name], "head_ts_eyes": [eyes.name]})
    for k, os_ in objs.items():
        log(f"tower_sworn {k}: {sum(tri_count(o) for o in os_)} tris " + str({o.name: tri_count(o) for o in os_}))
    rep = {}
    for os_ in objs.values():
        for o in os_:
            sd = [(v.co - BODY_BVH.find_nearest(v.co)[0]).dot(BODY_BVH.find_nearest(v.co)[1]) for v in o.data.vertices]
            rep[o.name] = (round(min(sd) * 1000, 1), sum(1 for d_ in sd if d_ < 0))
    log("tower_sworn clearance " + str(rep))


_ts_build()
