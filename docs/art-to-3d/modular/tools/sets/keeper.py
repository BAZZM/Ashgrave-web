"""Outfit set `keeper` (docs/art-to-3d/inputs4/foe_keeper_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a tall robed archivist. A white hood over a black pointed visor (no face); a white capelet over the shoulders
and upper arms, open in front over a dark inner robe; an open book hung on the chest by two cords; white sleeves,
pale grey bracers with dark bands, black gloves; two leather belts crossing at the waist, a dark sheath hanging at the
front, a scroll case at the right hip; a long white tabard to the ankles with a dark border and a dark sigil (a line
with two rings); pale plates on the thighs and knees, dark leggings, pale pointed shoes; a torn dark cloak hanging
from the shoulders behind to the ankles. Palette: white cloth, near-black navy, dark slate cloak, pale grey plate,
dark leather, bone pages.

Pieces (all objects prefixed keeper_):
  head_keeper_hood     cloak         white hood, dark lining, black pointed visor          (hides hair)
  head_keeper_face     underclothes  slot face: a dark eye slot across the visor, two ember eye slits
  neck_keeper_mantle   cloak         white cowl + capelet over the shoulders, open in front; the torn dark cloak
                                     from both shoulders round both sides to the ankles (a 3-bone chain per side)
  torso_keeper_robe    underclothes  white robe, dark inner V, crossed belts, book on cords, scroll case
  arms_keeper_bracers  underclothes  white sleeves, pale bracers with dark bands
  legs_keeper_plates   underclothes  dark leggings, pale thigh and knee plates
  feet_keeper_shoes    underclothes  pale pointed shoes
  skirt_keeper_tabard  cloak         long white tabard (border, sigil), back robe panel, hanging sheath
  + hands_heir_gloves (black gloves)
"""


def _keeper_face6(name, items):
    """The slot-"face" piece seen in the hood's opening: one object, rigid to `head`. items are
    ("grid", [theta], [z or f(theta)], off, material, [objects][, pad]) or ("poly", [(theta, z)], off, material, [objects]);
    a point (theta deg round the head's vertical axis, 0 = straight ahead, + = the figure's left; z) is cast from
    outside onto the body and the given objects of the hood piece, then set `off` proud of the outermost."""
    import math
    from mathutils.bvhtree import BVHTree
    HEX = {"shadow": "#121317", "ember": "#FF6A1A", "eyes": "#1A1A22", "skin_bare": "#9C7A66",
           "cloth_indigo": "#2E3A55", "cloth_slate": "#5C6576"}
    cache = {}

    def trees(objs):
        k = tuple(o.name for o in objs)
        if k not in cache:
            cache[k] = [BODY_BVH] + [BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices],
                                                          [tuple(p_.vertices) for p_ in o.data.polygons]) for o in objs]
        return cache[k]

    def cast(th, z, off, objs, pad=0.0):
        t = math.radians(th)
        d = Vector((math.sin(t), -math.cos(t), 0.0))
        o = Vector((0.0, 0.0, z)) + d * 0.5
        best = 0.42
        for k, tr in enumerate(trees(objs)):
            loc, _, _, dist = tr.ray_cast(o, -d, 0.5)
            if loc is not None and dist - (pad if k == 0 else 0.0) < best:
                best = dist - (pad if k == 0 else 0.0)  # pad: count the bare skin as that much proud
        return o - d * (best - off)

    vs, fs, ms = [], [], []
    for it in items:
        i0 = len(vs)
        if it[0] == "grid":
            _, ths, zs, off, m, objs = it[:6]
            pad = it[6] if len(it) > 6 else 0.0
            for z in zs:
                vs.extend(cast(th, z(th) if callable(z) else z, off, objs, pad) for th in ths)
            n = len(ths)
            for r in range(len(zs) - 1):
                for c in range(n - 1):
                    fs.append((i0 + r * n + c, i0 + r * n + c + 1, i0 + (r + 1) * n + c + 1, i0 + (r + 1) * n + c))
                    ms.append(m)
        else:
            _, pts, off, m, objs = it
            vs.extend(cast(th, z, off, objs) for th, z in pts)
            n = len(pts)
            vs.append(cast(sum(p_[0] for p_ in pts) / n, sum(p_[1] for p_ in pts) / n, off, objs))
            for k in range(n):
                fs.append((i0 + n, i0 + k, i0 + (k + 1) % n))
                ms.append(m)
    for k, f in enumerate(fs):  # every face looks out of the hood
        cen = sum((vs[i] for i in f), Vector()) / len(f)
        nrm = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]])
        if nrm.dot(Vector((cen.x, cen.y, 0.0))) < 0:
            fs[k] = tuple(reversed(f))
    names = sorted(set(ms))
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    for n_ in names:
        m_ = bpy.data.materials.get(n_)
        if m_ is None:
            m_ = bpy.data.materials.new(n_)
            m_.diffuse_color = ns["lin"](HEX[n_])
            m_.use_nodes = True
            b_ = m_.node_tree.nodes.get("Principled BSDF")
            if b_:
                b_.inputs["Base Color"].default_value = ns["lin"](HEX[n_])
                b_.inputs["Roughness"].default_value = 0.9
        me.materials.append(m_)
    for p_, m in zip(me.polygons, ms):
        p_.material_index = names.index(m)
        p_.use_smooth = True
    me.update()
    o = ns["new_obj"](name, me)
    o.vertex_groups["head"].add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return o


def _keeper_build():
    import math as _m
    import random as _r

    import bmesh as _bm

    T = "keeper_"
    rng = _r.Random(12)
    lin, new_obj = ns["lin"], ns["new_obj"]
    wrap_out, body_weights = ns["wrap_out"], ns["body_weights"]
    V, Dg = Vector, _m.radians
    yc = float(BV["spine"].y)

    def getmat(n, hexc):
        m_ = bpy.data.materials.get(n) or bpy.data.materials.new(n)
        m_.diffuse_color = lin(hexc)
        m_.use_nodes = True
        b_ = m_.node_tree.nodes.get("Principled BSDF")
        if b_:
            b_.inputs["Base Color"].default_value = lin(hexc)
            b_.inputs["Roughness"].default_value = 0.9
        MAT[n] = m_
        if n not in MNAMES:
            MNAMES.append(n)

    getmat("cloth_white", "#F3F1EB")   # the robe, hood, tabard (shared with bandit)
    getmat("cloak_slate", "#3A464B")   # the torn cloak: dark slate (dark band)
    getmat("plate_pale", "#D9DCDF")    # bracers, thigh plates, shoes: pale grey plate (near white band)
    getmat("paper_bone", "#E9E1CC")    # the book's pages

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

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

    def weld(o, d=1e-4):
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.remove_doubles(b_, verts=b_.verts[:], dist=d)
        b_.to_mesh(o.data); b_.free()

    def reclear(o, d, iters=6):
        for _ in range(iters):
            moved = 0
            for v in o.data.vertices:
                loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
                if (v.co - loc).dot(nrm) < d - 1e-5:
                    v.co = loc + nrm * d
                    moved += 1
            if not moved:
                break
        o.data.update()
        return o

    def mesh(name, verts, faces, mats):
        b_ = _bm.new()
        vs = [b_.verts.new(V(v)) for v in verts]
        for f, mt in zip(faces, mats):
            bf = b_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(mt)
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        return new_obj(name, me)

    def box(name, cen, ax, ay, az, mats, bone):
        """A box at cen with half-axes ax, ay, az (Vectors). mats: one material or 6 (-x +x -y +y -z +z)."""
        vs = [cen + ax * sx + ay * sy + az * sz for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        mats = [mats] * 6 if isinstance(mats, str) else mats
        o = mesh(name, vs, fs, mats)
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        b_.to_mesh(o.data); b_.free()
        return rigid(o, bone)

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

    def hang(name, a0, a1, z0, hem, mat_of, chain, leg_share, top_bone="hips", cols=None, nrow=8, off0=0.024,
             bloom=0.12, tear=(0,), side_blend=0.12, xs=1.0, hip_share=0.0, low=0.45, ramp=0.12):
        """A hanging cloth panel round the trunk from angle a0 to a1 (0 = front, +90 = the figure's left), its top
        at z0, hem z per column fraction hem(u). On cloth chain bones, shared with the thighs. mat_of(r/nrow, c,
        cols, top point) -> material. Returns the object and its weight function (for things laid on it)."""
        cols = cols or max(2, int(round((a1 - a0) / Dg(9))))
        hz = [hem(c / cols) for c in range(cols + 1)]
        tops = []
        for c in range(cols + 1):
            an_ = a0 + (a1 - a0) * c / cols
            d = V((_m.sin(an_), -_m.cos(an_), 0))
            h_, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z0)) + d * 0.6, -d)
            tops.append((h_ if h_ is not None else V((0, yc, z0)) + d * 0.15, d, an_))
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c, (h_, d, an_) in enumerate(tops):
                z = z0 + (hz[c] - z0) * t
                drop = z0 - z
                q = V((h_.x, h_.y, z)) + d * off0 + V((d.x * xs, d.y, 0)) * (bloom * drop + 0.005 * _m.sin(c * 2.3 + r) * t)
                need = off0 + 0.02 * float(np.clip((0.95 - z) / 0.2, 0, 1))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        reach = {c: nrow - rng.choice(tear) for c in range(cols)}
        o = grid_obj(name, rows, lambda r, c: mat_of(r / nrow, c, cols), keep_face=lambda r, c: r < reach[c])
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
            # leg-follow (as bandit/heir leg_follow): builds to leg_share over `ramp` below the hip line, the part
            # below the knee shared with the lower leg (so a long panel hangs from the shin instead of swinging out
            # like a board on the raised thigh)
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
            if hip_share:  # the lower part partly on the hips: it swings, but does not stream behind
                h = hip_share * np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1) * (1 - topw)
                for k in ws:
                    final[k] = final[k] * (1 - h)
                final["hips"] = final.get("hips", 0) + h
            s_ = sum(final.values())
            return {k: w / np.maximum(s_, 1e-9) for k, w in final.items()}

        set_weights(o, weights(np.array([v.co[:] for v in o.data.vertices])))
        return o, weights

    objs = {}

    # ------------------------------------------------------------ head: hood, lining, black visor
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.60:
            co.y -= 0.060 * max(0.0, (z - 1.60) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.60:
            co.y += 0.025
        co.z += 0.045 * max(0.0, (z - 1.74) / 0.09) ** 1.5
        co.x *= 1.0 + 0.10 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hood_f = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell(T + "hood", hood_f, lambda s_: 0.044 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "cloth_white",
                 push=hood_push, smooth=3, clear=0.035)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.030 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.022)
    for p_ in lining.data.polygons:
        p_.flip()

    def visor_push(co, s_):  # a pointed visor: a ridge down the middle, the sides swept back
        x, y, z = co
        if y < yc:
            co.y -= 0.022 * max(0.0, 1.0 - abs(x) / 0.06)
        return co

    visor = shell(T + "visor", faces_in("face_upper", "face_lower"), 0.016, "cloth_navy", push=visor_push, smooth=4,
                  clear=0.012, rigid="head")
    for p_ in visor.data.polygons:
        p_.use_smooth = False
    # a grille: two rows of small dark-slate studs across the visor's brow
    objs["head"] = [hood, lining, visor]
    # the face piece (slot face): a dark eye slot across the visor, two ember slits glowing in it
    _ta = lambda a_: 1.0 - (abs(a_) / 46.0) ** 3  # the slot narrows to its ends
    _fi = [("grid", [-46, -38, -28, -18, -8, 0, 8, 18, 28, 38, 46],
            [lambda a_: 1.713 - 0.021 * _ta(a_), 1.713, lambda a_: 1.715 + 0.023 * _ta(a_)], 0.004, "shadow", [visor])]
    _eye = [(7, 1.706), (15, 1.719), (26, 1.725), (35, 1.722), (27, 1.710), (15, 1.702)]  # an almond slit, the outer corner lifted
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _eye], 0.008, "ember", [visor]))
    face6 = _keeper_face6(T + "face6", _fi)
    objs["face"] = [face6]

    # ------------------------------------------------------------ neck: cowl + capelet (open in front)
    cowl = shell(T + "cowl", faces_in("neck"), 0.034, "cloth_white", smooth=3, clear=0.026)

    def capelet():
        ncol, nrow = 30, 5
        gap = Dg(26)
        reach = [nrow - rng.choice((0, 0, 0, 1)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = gap + (2 * _m.pi - 2 * gap) * c / ncol
                fr, bk, sd = max(0.0, _m.cos(th)), max(0.0, -_m.cos(th)), _m.sin(th) ** 2
                drop = 0.20 * fr + 0.10 * sd + 0.20 * bk ** 2
                rad = 0.090 + t * (0.21 * sd + 0.07 * fr + 0.10 * bk)
                z = 1.56 - t * drop
                p_ = V((_m.sin(th) * rad, -_m.cos(th) * rad * 0.95 + 0.012, z))
                off = 0.040 + 0.030 * t + 0.008 * t * _m.sin(6 * th)
                row.append(wrap_out(p_, off))
            rows.append(row)
        o = grid_obj(T + "capelet", rows, lambda r, c: "cloth_white", keep_face=lambda r, c: r < reach[c])
        return skin_weights(o)

    cape_let = capelet()
    objs["neck"] = [cowl, cape_let]

    # ------------------------------------------------------------ cape: torn dark cloak down the back
    # the cloak drapes like a shell from the shoulder blades: a back profile that falls straight past the seat
    # (never into the small of the back), a few cm off, widening toward a ragged hem of pointed tears
    cz = [1.46 - 0.01 * k for k in range(140)]
    cx = list(np.linspace(-0.20, 0.20, 21))
    bk = np.full((len(cx), len(cz)), -1.0)
    for i, x in enumerate(cx):
        for j, z in enumerate(cz):
            h_ = BODY_BVH.ray_cast(V((x, 0.6, z)), V((0, -1, 0)))[0]
            bk[i, j] = h_.y if h_ is not None else -1.0
    bprof = np.maximum.accumulate(np.maximum.reduce([np.roll(bk, s_, axis=0) for s_ in (-1, 0, 1)]), axis=1)

    def back_y(x, z):
        col = np.array([np.interp(-z, [-q for q in cz], bprof[i]) for i in range(len(cx))])
        return float(np.interp(max(-0.20, min(0.20, x)), cx, col))

    def cloak_half(sd, sg, cols=9, nrow=12, ztop=1.42, half=0.215, spread=0.75, off=0.034, bloom=0.11):
        hem = []
        for c in range(cols + 1):
            u = c / cols  # 0 at the spine, 1 at the side edge
            hem.append(0.15 + 0.05 * u ** 2 + rng.uniform(-0.03, 0.03) + (0.09 if c % 2 else -0.02))
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                u = c / cols
                x0 = sg * u * half
                z = ztop + (hem[c] - ztop) * t
                x = x0 * (1 + spread * t ** 1.2)
                y = back_y(x0, z) + off + bloom * t ** 1.4 + 0.013 * _m.sin(c * 2.2 + 0.6) * t ** 0.7  # soft folds
                y -= 0.13 * u ** 2.2 * (0.35 + 0.65 * t)  # the side edge wraps forward round the side, behind the arm
                q = V((x, y, z))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < off:
                    q = loc + nrm * off
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice((0, 0, 1, 1, 2)) for c in range(cols)}
        o = grid_obj(T + f"cloak_{sd}", rows, lambda r, c: "cloak_slate", keep_face=lambda r, c: r < tear[c])
        for p_ in o.data.polygons:
            p_.use_smooth = True
        zb = sum(hem) / len(hem)
        mid = cols // 2
        js = []
        for j in range(4):
            z = ztop - 0.05 + (zb + 0.06 - ztop + 0.05) * j / 3
            rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(V((rows[rr_][mid].x, rows[rr_][mid].y, z)))
        ch = add_chain(f"cloth_keeper_cloak_{sd}", js, "chest")
        co = np.array([v.co[:] for v in o.data.vertices])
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
        hipw = 0.45 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1) * (1 - topw)  # the hem partly on the hips: no streaming
        final = {"chest": topw, "hips": hipw}
        for k, w in ws.items():
            final[k] = w / np.maximum(tot, 1e-9) * (1 - topw) * (1 - hipw / np.maximum(1 - topw, 1e-9))
        s_ = sum(final.values())
        set_weights(o, {k: w / np.maximum(s_, 1e-9) for k, w in final.items()})
        return o

    cloaks = [cloak_half("l", 1), cloak_half("r", -1)]
    objs["neck"] += cloaks

    # ------------------------------------------------------------ torso: robe, inner V, belts, book, scroll case
    def robe_mat(fi):
        x, y, z = FC[fi]
        if y < yc - 0.02 and z > 1.22 and abs(x) < 0.015 + (z - 1.22) * 0.55:
            return "cloth_navy"
        return "cloth_white"

    robe = shell(T + "robe", faces_in("torso"), 0.010, robe_mat, smooth=3, clear=0.007)
    belt_a = ribbon(T + "belt_a", ring_at(lambda an: 1.05 + 0.055 * _m.sin(an), 22), 0.030, 0.022, "leather", True)
    belt_b = ribbon(T + "belt_b", ring_at(lambda an: 1.05 - 0.055 * _m.sin(an), 22), 0.030, 0.026, "leather", True)
    hit, _, _, _ = BODY_BVH.ray_cast(V((0, -0.6, 1.33)), V((0, 1, 0)))
    tilt = V((0, 0.25, 1)).normalized()  # the book leans back a little at the top
    bx, by_, bz = V((0.085, 0, 0)), V((0, -1, 0.25)).normalized(), tilt
    bc = hit + V((0, -0.045, 0))
    cover = box(T + "book_cover", bc, bx, by_ * 0.010, bz * 0.064, "leather", "chest")
    pages = box(T + "book_pages", bc + by_ * 0.013, bx * 0.94, by_ * 0.006, bz * 0.058, "paper_bone", "chest")
    spine = box(T + "book_spine", bc + by_ * 0.020, V((0.004, 0, 0)), by_ * 0.002, bz * 0.058, "leather", "chest")
    cords = []
    for sg in (1, -1):  # from the book's top corners up to the cowl
        top = bc + bx * sg * 0.9 + bz * 0.064
        pts = [top.lerp(V((sg * 0.080, top.y, 1.47)), k / 5) for k in range(6)]
        pts = [wrap_out(p_, 0.0) for p_ in pts]
        cords.append(ribbon(T + f"cord_{'l' if sg > 0 else 'r'}", pts, 0.010, 0.030, "leather"))
    # the scroll case: a capped cylinder on the right hip, slung forward (rigid hips)
    c0, c1 = V((-0.150, -0.135, 0.975)), V((-0.205, -0.030, 0.895))
    d = (c1 - c0).normalized()
    u = d.cross(V((0, 0, 1))).normalized(); w = d.cross(u)
    vs, fs = [], []
    for k, c_ in enumerate((c0, c1)):
        vs += [c_ + (u * _m.cos(2 * _m.pi * j / 8) + w * _m.sin(2 * _m.pi * j / 8)) * 0.030 for j in range(8)]
    fs = [(j, (j + 1) % 8, 8 + (j + 1) % 8, 8 + j) for j in range(8)] + [tuple(range(8))[::-1], tuple(range(8, 16))]
    case = mesh(T + "scroll_case", vs, fs, ["leather"] * 8 + ["plate_pale"] * 2)
    b_ = _bm.new(); b_.from_mesh(case.data)
    _bm.ops.recalc_face_normals(b_, faces=b_.faces[:])
    b_.to_mesh(case.data); b_.free()
    reclear(case, 0.016)
    rigid(case, "hips")
    objs["torso"] = [robe, belt_a, belt_b, cover, pages, spine] + cords + [case]

    # ------------------------------------------------------------ arms: white sleeves, pale bracers, dark bands
    el_x, wr_x = abs(BV["lowerarm.l"].x), abs(BV["wrist.l"].x)

    def sleeve_mat(fi):
        ax = abs(FC[fi][0])
        if ax < el_x - 0.01:
            return "cloth_white"
        t = (ax - el_x) / (wr_x - el_x)
        if 0.05 < t < 0.16 or 0.55 < t < 0.64 or t > 0.90:
            return "cloth_navy"
        return "plate_pale"

    sleeves = shell(T + "sleeves", faces_in("upper_arms", "forearms"),
                    lambda s_: 0.011 + 0.004 * (abs(P[s_][0]) > el_x - 0.01), sleeve_mat, smooth=2, clear=0.008)
    reclear(sleeves, 0.008)
    objs["arms"] = [sleeves]

    # ------------------------------------------------------------ legs: dark leggings, pale thigh/knee plates
    kz = float(BV["lowerleg.l"].z)

    def leg_mat(fi):
        x, y, z = FC[fi]
        if z > kz - 0.06 and (y < float(BV["upperleg.l"].y) + 0.01 or z < kz + 0.08) and z < 0.86:
            return "plate_pale"
        return "cloth_navy"

    legs = shell(T + "legs", faces_in("legs"), lambda s_: 0.011 if P[s_][2] < kz - 0.06 else 0.013, leg_mat,
                 smooth=2, clear=0.008)
    reclear(legs, 0.008)
    objs["legs"] = [legs]

    # ------------------------------------------------------------ feet: pale pointed shoes
    toe_y = float(BV["toes.l"].y)

    def shoe_push(co, s_):
        if co.y < toe_y + 0.02:  # draw the toe out to a point
            k = (toe_y + 0.02 - co.y) / 0.08
            sg = 1 if co.x > 0 else -1
            cx = float(BV[f"toes.{'l' if sg > 0 else 'r'}"].x)
            co.y -= 0.035 * k
            co.x = cx + (co.x - cx) * max(0.35, 1 - 0.6 * k)
        return co

    def shoe_mat(fi):  # the feet region reaches up the shin: dark legging above the pale shoe
        return "plate_pale" if (FC[fi][2] < 0.125 or FC[fi][1] < toe_y + 0.03) else "cloth_navy"

    shoes = shell(T + "shoes", faces_in("feet"), lambda s_: 0.004 if NRM[s_][2] < -0.6 else 0.012, shoe_mat,
                  push=shoe_push, smooth=1, clear=0.004)
    objs["feet"] = [shoes]

    # ------------------------------------------------------------ skirt: tabard (border + sigil), back panel, sheath
    def tab_mat(t, c, n):
        if c == 0 or c == n - 1 or t > 0.93:
            return "cloth_navy"
        return "cloth_white"

    tabard, tab_w = hang(T + "tabard", Dg(-30), Dg(30), 1.00, lambda u: 0.17 + 0.008 * _m.sin(u * 7),
                         tab_mat, "cloth_keeper_tabard", 0.9, cols=8, nrow=14, off0=0.030, bloom=0.05,
                         side_blend=0.10, low=0.55)
    back, _ = hang(T + "robe_back", Dg(118), Dg(242), 1.00, lambda u: 0.30 + 0.02 * _m.sin(u * 9), tab_mat,
                   "cloth_keeper_back", 0.6, cols=10, nrow=8, off0=0.026, bloom=0.12)
    # the sigil: a dark line down the tabard's middle and two rings, laid just in front of it
    tb = [V(v.co) for v in tabard.data.vertices]
    from mathutils.bvhtree import BVHTree as _BVH
    tbvh = _BVH.FromObject(tabard, bpy.context.evaluated_depsgraph_get())

    def on_tab(x, z, lift=0.004):
        h_, n_, _, _ = tbvh.ray_cast(V((x, -0.8, z)), V((0, 1, 0)))
        if h_ is None:
            return None
        return h_ + V((0, -lift, 0))

    sv, sf = [], []
    zs = [0.86 - 0.62 * k / 8 for k in range(9)]
    for k, z in enumerate(zs):  # the line
        sv += [on_tab(-0.008, z), on_tab(0.008, z)]
    for k in range(len(zs) - 1):
        sf.append((2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1))
    for zc in (0.57, 0.45):  # two rings
        base = len(sv)
        n_ = 12
        for j in range(n_):
            an = 2 * _m.pi * j / n_
            for r_ in (0.030, 0.045):
                sv.append(on_tab(_m.cos(an) * r_, zc + _m.sin(an) * r_, 0.006))
        for j in range(n_):
            j1 = (j + 1) % n_
            sf.append((base + 2 * j, base + 2 * j + 1, base + 2 * j1 + 1, base + 2 * j1))
    sigil = mesh(T + "sigil", sv, sf, ["cloth_navy"] * len(sf))
    co = np.array([v.co[:] for v in sigil.data.vertices])
    set_weights(sigil, tab_w(co))
    sheath, _ = hang(T + "sheath", Dg(-5), Dg(5), 1.06, lambda u: 0.74, lambda t, c, n: "leather",
                     "cloth_keeper_sheath", 0.0, cols=1, nrow=4, off0=0.060, bloom=0.03)
    objs["skirt"] = [tabard, sigil, back, sheath]

    # ------------------------------------------------------------ register
    for os_ in objs.values():
        for o in os_:
            o.data.update()
    nm = lambda k: [o.name for o in objs[k]]
    PIECES.extend([
        ("head_keeper_hood", "head", "cloak", nm("head"), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("head_keeper_face", "face", "underclothes", nm("face"), ["face_upper", "face_lower"]),
        ("neck_keeper_mantle", "neck", "cloak", nm("neck"), ["neck"]),
        ("torso_keeper_robe", "torso", "underclothes", nm("torso"), ["torso"]),
        ("arms_keeper_bracers", "arms", "underclothes", nm("arms"), ["upper_arms", "forearms"]),
        ("legs_keeper_plates", "legs", "underclothes", nm("legs"), ["legs"]),
        ("feet_keeper_shoes", "feet", "underclothes", nm("feet"), ["feet"]),
        ("skirt_keeper_tabard", "skirt", "cloak", nm("skirt"), []),
    ])
    OUTFITS["keeper"] = {"pieces": ["head_keeper_hood", "head_keeper_face", "neck_keeper_mantle", "torso_keeper_robe",
                                    "arms_keeper_bracers", "hands_heir_gloves", "legs_keeper_plates",
                                    "feet_keeper_shoes", "skirt_keeper_tabard"],
                         "default_build": {"lean": 0.4, "broad": 0.3}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({"head_keeper_hood": [hood.name, visor.name], "head_keeper_face": [face6.name],
               "neck_keeper_mantle": [cowl.name],
               "torso_keeper_robe": [robe.name, belt_a.name, belt_b.name],
               "arms_keeper_bracers": [sleeves.name], "legs_keeper_plates": [legs.name],
               "feet_keeper_shoes": [shoes.name]})
    tot = 0
    for k, os_ in objs.items():
        n_ = sum(tri_count(o) for o in os_)
        tot += n_
        log(f"keeper {k}: {n_} tris " + str({o.name: tri_count(o) for o in os_}))
    rep = {}
    for os_ in objs.values():
        for o in os_:
            sd = [(v.co - BODY_BVH.find_nearest(v.co)[0]).dot(BODY_BVH.find_nearest(v.co)[1]) for v in o.data.vertices]
            rep[o.name] = (round(min(sd) * 1000, 1), sum(1 for d_ in sd if d_ < 0))
    log("keeper clearance " + str(rep))
    log(f"keeper total {tot} tris (+ hands_heir_gloves)")


_keeper_build()
