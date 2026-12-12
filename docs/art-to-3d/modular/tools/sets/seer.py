"""Outfit set `seer` (docs/art-to-3d/inputs4/foe_seer_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a lean blind oracle. A deep cream hood with a black lining, the face wrapped in dark bandages, two dark
braids hanging beside it; a cream mantle over the shoulders and cream facings running from the shoulders in a V to the
waist and on down the open overcoat's front edges; a long ragged slate-grey overcloak behind, full of torn holes; a
dark charcoal gown to the floor with a dark corset belt, a brass clasp and a hanging tassel; slate sleeves flaring to
brass-trimmed cuffs, dark gloves; bare dark feet.

Pieces (all objects prefixed seer_):
  head_seer_hood      cloak         cream hood + black lining, bandage-wrapped face, two braids        (hides hair)
  neck_seer_mantle    cloak         cream cowl + shoulder mantle, the ragged slate overcloak behind (chain)
  torso_seer_bodice   underclothes  charcoal bodice, cream V facings, corset belt, brass clasp, tassel
  arms_seer_sleeves   underclothes  slate sleeves flaring to the wrist, brass cuffs
  hands_seer_gloves   underclothes  dark gloves
  skirt_seer_gown     cloak         floor-length charcoal gown: front split at the middle (hidden overlap), each
                                    half and side on its own leg, back; the cream overcoat facings (chains)
  legs_seer_hose      underclothes  charcoal hose under the gown
  feet_seer_bare      underclothes  bare dark feet
"""


def _seer_face6(name, items):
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


def _seer_build():
    import math
    import random

    import bmesh
    from mathutils import Vector

    T = "seer_"
    rng = random.Random(4482)
    lin, wrap_out, new_obj, body_weights = ns["lin"], ns["wrap_out"], ns["new_obj"], ns["body_weights"]
    D = math.radians

    def mat(n, hexc):
        m = bpy.data.materials.get(n)
        if m is None:
            m = bpy.data.materials.new(n)
            m.diffuse_color = lin(hexc)
            m.use_nodes = True
            b = m.node_tree.nodes.get("Principled BSDF")
            if b:
                b.inputs["Base Color"].default_value = lin(hexc)
                b.inputs["Roughness"].default_value = 0.9
        MAT[n] = m
        if n not in MNAMES:
            MNAMES.append(n)

    mat("paper_bone", "#E9E1CC")     # the cream hood, mantle and facings (near-white band, as the keeper's pages)
    mat("robe_charcoal", "#3B4050")  # the gown, bodice and hose (dark band)
    mat("brass_dark", "#5E5838")     # clasp and cuff trims: a dulled brass (dark band)
    mat("skin_dusk", "#4F5C6C")      # the bare dark feet (as the wight's sockets)

    cl = lambda x: float(np.clip(x, 0.0, 1.0))

    def faces(regions, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regions and pred(i)]

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

    def mk(name, verts, fs, mats):
        bm_ = bmesh.new()
        vs = [bm_.verts.new(Vector(v)) for v in verts]
        for f, m in zip(fs, mats):
            bf = bm_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(m)
        me = bpy.data.meshes.new(name)
        bm_.to_mesh(me)
        bm_.free()
        for m in MNAMES:
            me.materials.append(MAT[m])
        return new_obj(name, me)

    def front(x, z):
        loc, _, _, _ = BODY_BVH.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)))
        return loc

    def skin_weigh(o):
        for vi, v in enumerate(o.data.vertices):
            w = body_weights(v.co)
            for j in np.nonzero(w > 2e-3)[0]:
                o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
        return o

    def set_weights(o, final):
        s_ = sum(final.values())
        for k, w in final.items():
            w = w / np.maximum(s_, 1e-9)
            g = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g.add([int(vi)], float(w[vi]), "REPLACE")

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

    def weld(o, d=1e-5):
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=d)
        bm_.to_mesh(o.data); bm_.free()

    def strip(name, path, width, off, m, closed=False):
        path = [(p_, nr) for p_, nr in path if p_ is not None]
        n = len(path)
        rows = [[], []]
        for k, (p_, nr) in enumerate(path):
            a_ = path[(k + 1) % n if closed else min(k + 1, n - 1)][0]
            b_ = path[(k - 1) % n if closed else max(k - 1, 0)][0]
            side = (a_ - b_).cross(nr).normalized()
            for r, sg in enumerate((-1, 1)):
                q = p_ + nr * off + side * sg * width / 2
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < off * 0.8:
                    q = loc + nrm * off * 0.8
                rows[r].append(q)
        if closed:
            rows = [r_ + [r_[0].copy()] for r_ in rows]
        o = grid_obj(name, rows, lambda r, c: m)
        if closed:
            weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weigh(o)

    def limb_pt(a, b, t, ang):
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        v = d.cross(u)
        c_ = a + (b - a) * t
        r = u * math.cos(ang) + v * math.sin(ang)
        loc, _, _, _ = BODY_BVH.ray_cast(c_ + r * 0.10, -r)
        return (loc if loc is not None else c_ + r * 0.04), r

    def ring(name, a, b, t, width, off, m, n=12):
        return strip(name, [limb_pt(a, b, t, 2 * math.pi * k / n) for k in range(n)], width, off, m, closed=True)

    yc = float(BV["spine"].y)

    def trunk_ring(z_of_ang, n=22):
        """Points round the trunk (0 = front, +90 = left), each with its surface normal, for closed belts."""
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = Vector((math.sin(an), -math.cos(an), 0.0))
            hit, nrm, _, _ = BODY_BVH.ray_cast(Vector((0.0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append((hit, nrm))
        return out

    def disc(name, c_, axis, R, H, m_side, m_cap, bone, n=10):
        axis = axis.normalized()
        u = axis.orthogonal().normalized()
        w = axis.cross(u)
        vs = [c_ - axis * H / 2]
        vs += [c_ - axis * H / 2 + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * R
               for k in range(n)]
        vs += [c_ + axis * H / 2 + (u * math.cos(2 * math.pi * k / n) + w * math.sin(2 * math.pi * k / n)) * R
               for k in range(n)]
        vs.append(c_ + axis * H / 2)
        fs, ms = [], []
        for k in range(n):
            k1 = (k + 1) % n
            fs += [(0, 1 + k1, 1 + k), (1 + k, 1 + k1, 1 + n + k1, 1 + n + k), (2 * n + 1, 1 + n + k, 1 + n + k1)]
            ms += [m_side, m_side, m_cap]
        o = mk(name, vs, fs, ms)
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(o.data); bm_.free()
        return rigid(o, bone)

    def box(name, c_, hx, hy, hz, m, bone):
        vs = [c_ + Vector((sx * hx, sy * hy, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return rigid(mk(name, vs, fs, [m] * 6), bone)

    def chain_weights(o, ch, ztop, zbot, top_bone, top_band):
        """Top `top_band` metres on top_bone, the rest spread along the chain bones by height."""
        co = np.array([v.co[:] for v in o.data.vertices])
        nb = len(ch)
        u = np.clip((ztop - co[:, 2]) / max(ztop - zbot, 1e-3), 0, 1.3) * nb
        topw = np.clip(1 - (ztop - co[:, 2]) / top_band, 0, 1)
        ws, tot = {}, np.zeros(len(co))
        for j in range(nb):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[ch[j]] = w
            tot += w
        final = {top_bone: topw}
        for k, w in ws.items():
            final[k] = w / np.maximum(tot, 1e-9) * (1 - topw)
        return co, final

    # ------------------------------------------------------------ head: cream hood, lining, wrapped face, braids
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.60:  # the rim reaches forward over the face
            f = min(1.0, (z - 1.60) / 0.12) * (1.0 - 0.6 * min(1.0, max(0.0, (z - 1.74) / 0.06)))
            co.y -= 0.055 * f * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.58:  # roomy and round at the back
            co.y += 0.028
        co.z += 0.018 * max(0.0, (z - 1.74) / 0.09)
        co.x *= 1.0 + 0.16 * max(0.0, 1.0 - abs(z - 1.64) / 0.13)
        return co

    hood_f = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell(T + "hood", hood_f, lambda s_: 0.048 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1, "paper_bone",
                 push=hood_push, smooth=3, clear=0.038)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.034 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.025)
    for p_ in lining.data.polygons:
        p_.flip()

    def wrap_mat(fi):  # dark bandage bands round the face
        return "cloth_navy" if int((FC[fi][2] - 1.50) / 0.022) % 2 == 0 else "skin_dusk"

    face = shell(T + "face", faces(("face_upper", "face_lower")), 0.012, wrap_mat, rigid="head", smooth=3,
                 clear=0.009)
    # the face piece (slot face): a dark eye slot across the bandaged face, two ember slits glowing in it
    _ta = lambda a_: 1.0 - (abs(a_) / 46.0) ** 3  # the slot narrows to its ends
    _fi = [("grid", [-46, -38, -28, -18, -8, 0, 8, 18, 28, 38, 46],
            [lambda a_: 1.713 - 0.021 * _ta(a_), 1.713, lambda a_: 1.715 + 0.023 * _ta(a_)], 0.004, "shadow", [face])]
    _eye = [(7, 1.706), (15, 1.719), (26, 1.725), (35, 1.722), (27, 1.710), (15, 1.702)]  # an almond slit, the outer corner lifted
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _eye], 0.008, "ember", [face]))
    face6 = _seer_face6(T + "face6", _fi)
    braids = []
    for sg in (1, -1):
        rows = []
        for k in range(6):
            z = 1.63 - 0.028 * k
            hs = [front(sg * 0.062, zz) for zz in (z, max(z, 1.555), 1.555)]
            y = min(h.y for h in hs if h is not None) - 0.024 - 0.006 * k
            w = 0.013 if k % 2 == 0 else 0.008
            rows.append([Vector((sg * 0.062 - w, y, z)), Vector((sg * 0.062 + w, y, z))])
        o = grid_obj(T + f"braid{'l' if sg > 0 else 'r'}", rows, lambda r, c: "cloth_navy")
        braids.append(rigid(o, "head"))

    # ------------------------------------------------------------ neck: cream cowl + mantle, ragged slate overcloak
    cowl = shell(T + "cowl", faces(("neck",)), 0.034, "paper_bone", smooth=3, clear=0.026)

    def mantle():
        ncol, nrow = 28, 5
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = 2 * math.pi * c / ncol
                fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
                drop = 0.17 * fr ** 2.0 + 0.11 * sd + 0.16 * bk ** 2
                rad = 0.085 + t * (0.18 * sd + 0.10 * fr + 0.12 * bk)
                z = 1.565 - t * drop - 0.03 * t * sd
                p_ = Vector((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
                off = 0.042 + 0.028 * t + 0.008 * t * math.sin(6 * th)
                row.append(wrap_out(p_, off))
            rows.append(row)
        o = grid_obj(T + "mantle", rows, lambda r, c: "paper_bone")
        weld(o)
        return skin_weigh(o)

    mnt = mantle()

    # the body's back profile: for each x the most backward skin at or above z (a running max down the back), so
    # the cape falls straight past the shoulder blades and the seat instead of folding into the small of the back
    _cz = [1.46 - 0.01 * k for k in range(140)]
    _cx = list(np.linspace(-0.18, 0.18, 19))
    _bk = np.full((len(_cx), len(_cz)), -1.0)
    for i, x in enumerate(_cx):
        for j, z in enumerate(_cz):
            h = BODY_BVH.ray_cast(Vector((x, 0.6, z)), Vector((0, -1, 0)))[0]
            _bk[i, j] = h.y if h is not None else -1.0
    _bprof = np.maximum.accumulate(np.maximum.reduce([np.roll(_bk, s, axis=0) for s in (-1, 0, 1)]), axis=1)

    def back_y(x, z):
        col = np.array([np.interp(-z, [-q for q in _cz], _bprof[i]) for i in range(len(_cx))])
        return float(np.interp(max(-0.18, min(0.18, x)), _cx, col))

    def cape(name, half, ztop, hem_fn, m_fn, chain, cols=18, nrow=12, spread=1.2, bloom=0.20, off=0.045,
             holes=0.0, notch=(0, 0, 1), hip_share=0.4):
        hem = [hem_fn(c / cols) + rng.uniform(-0.04, 0.03) + (0.08 if c % 2 else -0.02) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                u = -1 + 2 * c / cols
                x0 = u * half
                z = ztop + (hem[c] - ztop) * t
                x = x0 * (1 + spread * t ** 1.2)
                y = back_y(x0, z) + off + bloom * t ** 1.3 + 0.010 * math.sin(c * 1.9 + r * 0.7) * t
                y -= 0.10 * abs(u) ** 3 * (1 - t) * 0.0
                row.append(Vector((x, y, z)))
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        hole = {(r, c) for r in range(nrow // 2, nrow) for c in range(cols) if rng.random() < holes}
        o = grid_obj(name, rows, lambda r, c: m_fn((r + 0.5) / nrow),
                     keep_face=lambda r, c: r < tear[c] and (r, c) not in hole)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        zb = sum(hem) / len(hem)
        mid = cols // 2
        js = []
        for j in range(5):
            z = ztop - 0.06 + (zb + 0.06 - ztop) * j / 4
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "chest")
        co, final = chain_weights(o, ch, ztop, zb, "chest", 0.10)
        hipw = hip_share * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1)  # the hem partly on the hips: it trails, not flies
        for k in final:
            final[k] = final[k] * (1 - hipw)
        final["hips"] = hipw
        set_weights(o, final)
        return o

    cp = cape(T + "overcloak", 0.20, 1.42, lambda c: 0.30 - 0.08 * math.sin(math.pi * c), lambda t: "cloth_slate",
              "cloth_seer_cape", holes=0.10, spread=1.1, bloom=0.16)

    # ------------------------------------------------------------ torso: bodice, cream V facings, corset belt, clasp
    yc = float(BV["spine"].y)
    bodice = reclear(shell(T + "bodice", faces(("torso",)), 0.012, "robe_charcoal", smooth=3, clear=0.009), 0.009)

    def facing(sg):
        pts = []
        for k in range(13):
            t = k / 12
            x = sg * (0.105 - 0.075 * t)
            z = 1.47 - 0.42 * t
            h = BODY_BVH.ray_cast(Vector((x, -0.6, z)) if t > 0.08 else Vector((x, yc - 0.02, 1.8)),
                                  Vector((0, 1, 0)) if t > 0.08 else Vector((0, 0, -1)))
            pts.append((h[0], h[1]))
        return strip(T + f"facing{'l' if sg > 0 else 'r'}", pts, 0.052, 0.024, "paper_bone")

    facings = [facing(1), facing(-1)]
    corset = shell(T + "corset", faces(("torso", "legs"), lambda i: FDOM[i] in ("hips", "spine") and
                                       0.985 < FC[i][2] < 1.10), 0.030, "leather", smooth=2, clear=0.026)
    cp_ = front(0.0, 1.03)
    clasp = [box(T + "clasp", cp_ + Vector((0, -0.040, 0)), 0.030, 0.008, 0.030, "brass_dark", "hips"),
             box(T + "clasp_drop", cp_ + Vector((0, -0.044, -0.060)), 0.010, 0.008, 0.032, "brass_dark", "hips"),
             box(T + "tassel", cp_ + Vector((0, -0.046, -0.150)), 0.012, 0.010, 0.060, "leather", "hips")]

    # ------------------------------------------------------------ arms: flaring slate sleeves, brass cuffs, gloves
    def sleeve_off(s_):
        ax = abs(P[s_][0])
        wx = abs(BV["wrist.l"].x)
        return 0.014 + 0.010 * cl((ax - 0.20) / 0.10) + 0.040 * cl((ax - (wx - 0.17)) / 0.17) ** 1.5

    sleeves = reclear(shell(T + "sleeves", faces(("upper_arms", "forearms")), sleeve_off, "cloth_slate", smooth=2,
                            clear=0.012), 0.012)
    cuffs = [ring(T + f"cuff.{s_}", BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"], 0.93, 0.030, 0.050, "brass_dark", n=14)
             for s_ in "lr"]
    gloves = shell(T + "gloves", faces(("hands",)), 0.008, "cloth_navy", clear=0.006)
    decimate(gloves, 480)
    reclear(gloves, 0.006)

    HC = Vector((0.0, float(BV["hips"].y), 0.0))
    _fz = [0.995 - 0.01 * k for k in range(90)]
    _fx = list(np.linspace(-0.20, 0.20, 41))
    _hit = np.zeros((len(_fx), len(_fz)))
    for i, x in enumerate(_fx):
        for j, z in enumerate(_fz):
            h = BODY_BVH.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0]
            _hit[i, j] = h.y if h is not None else 0.05
    _prof = np.array([np.minimum.accumulate(np.min(_hit[max(0, i - 4):i + 5], axis=0)) for i in range(len(_fx))])

    def plane_y(z, x=0.0):
        col = np.array([np.interp(-z, [-q for q in _fz], _prof[i]) for i in range(len(_fx))])
        return float(np.interp(x, _fx, col))

    def hang(name, a0, a1, z0, hem_fn, mat_fn, chain, leg_share, off0=0.030, bloom=0.08, nrow=10, notch=(0,),
             leg_side=None, cols=None, jit=0.0, flat=False, holes=0.0, teeth=0.05, low=0.45, sharp=0.12,
             ramp=0.12):
        cols = cols or max(3, int(round((a1 - a0) / math.radians(7.5))))
        hem = [hem_fn(c / cols) + rng.uniform(-jit, jit) + (teeth if c % 2 else 0.0) for c in range(cols + 1)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                z = z0 + (hem[c] - z0) * t
                if flat:  # falls straight down in front of the thighs (no folds round each leg)
                    x = math.sin(ang) * 0.17
                    # the outer columns turn back round the thigh to meet the side panels (no edge-on rod in side view)
                    back = 1.3 * max(0.0, abs(x) - 0.07)
                    row.append(Vector((x, plane_y(z, x) - off0 - 0.02 * t + back, z)))
                    continue
                p0 = Vector((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
                drop = z0 - z
                rd = Vector((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = Vector((top.x, top.y, z)) + rd * (bloom * drop + 0.006 * math.sin(c * 2.3 + r))
                need = off0 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        hole = {(r, c) for r in range(nrow // 3, nrow) for c in range(cols) if rng.random() < holes}
        o = grid_obj(name, rows, lambda r, c: mat_fn((r + 0.5) / nrow),
                     keep_face=lambda r, c: r < tear[c] and (r, c) not in hole)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        mid = cols // 2
        zb = sum(hem) / len(hem)
        nb = 3
        js = []
        for j in range(nb + 1):
            z = z0 + (zb - z0) * j / nb
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "hips")
        co, final = chain_weights(o, ch, z0, zb, "hips", 0.07)
        rest = 1 - final["hips"]
        legw = {}
        # leg-follow (as bandit/heir leg_follow): builds to leg_share over `ramp` below the hip line (the waist
        # band stays on the hips), the part below the knee shared with the lower leg (`low`), so a raised or
        # back-kicked leg carries its own column of cloth even with the springs off
        down = np.clip((z0 - co[:, 2]) / ramp, 0, 1)
        lowf = low * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
        for s_ in "lr":
            sidew = np.clip(0.5 + (co[:, 0] if s_ == "l" else -co[:, 0]) / sharp, 0, 1)
            if leg_side in ("l", "r"):
                sidew = np.full(len(co), 1.0 if s_ == leg_side else 0.0)
            elif leg_side == "both":
                sidew = np.full(len(co), 0.5)
            w = sidew * leg_share * down * rest
            legw[f"upperleg.{s_}"] = w * (1 - lowf)
            legw[f"lowerleg.{s_}"] = w * lowf
        lsum = sum(legw.values())
        for k in list(final):
            if k != "hips":
                final[k] = final[k] * (1 - lsum / np.maximum(rest, 1e-9))
        final.update(legw)
        set_weights(o, final)
        return o

    gown = lambda t: "robe_charcoal"
    # the gown's front split down the middle (a slit hidden by a 1.5 cm overlap, the left half on top) so each half
    # rides its own leg: the inner columns (fc = right-centre, fl = left-centre to the left thigh) and the outer
    # ones; the lower leg carries the part below the knee so a raised leg takes its half of the gown with it
    g_fc = hang(T + "gown_fc", D(-13), D(2.5), 0.995, lambda c: 0.085, gown, "cloth_seer_fc", 0.9, leg_side="r",
                cols=3, nrow=12, flat=True, teeth=0.0, low=0.6)
    g_fl = hang(T + "gown_fl", D(-2.5), D(52), 0.995, lambda c: 0.085, gown, "cloth_seer_fl", 0.9, leg_side="l",
                cols=8, nrow=12, flat=True, teeth=0.0, low=0.6, off0=0.034)
    g_fr = hang(T + "gown_fr", D(-52), D(-11), 0.995, lambda c: 0.085, gown, "cloth_seer_fr", 0.9, leg_side="r",
                cols=6, nrow=12, flat=True, teeth=0.0, low=0.6)
    # sides on their own leg, the back on both trailing legs (sharper split so a kicked heel takes its own half)
    g_l = hang(T + "gown_l", D(48), D(128), 0.995, lambda c: 0.075, gown, "cloth_seer_l", 0.8, nrow=11, teeth=0.0,
               bloom=0.10, leg_side="l", low=0.6)
    g_r = hang(T + "gown_r", D(-128), D(-48), 0.995, lambda c: 0.075, gown, "cloth_seer_r", 0.8, nrow=11, teeth=0.0,
               bloom=0.10, leg_side="r", low=0.6)
    g_b = hang(T + "gown_b", D(124), D(236), 0.995, lambda c: 0.065, gown, "cloth_seer_b", 0.6, nrow=11, teeth=0.0,
               bloom=0.10, low=0.6, sharp=0.06)
    # the open overcoat's cream front edges, from the waist down over each thigh, torn at the hem
    fc_l = hang(T + "facing_skirt_l", D(10), D(40), 1.02, lambda c: 0.40 - 0.12 * c, lambda t: "paper_bone",
                "cloth_seer_el", 0.9, off0=0.052, leg_side="l", cols=4, nrow=10, flat=True, jit=0.03, teeth=0.06,
                low=0.6)
    fc_r = hang(T + "facing_skirt_r", D(-40), D(-10), 1.02, lambda c: 0.28 + 0.12 * c, lambda t: "paper_bone",
                "cloth_seer_er", 0.9, off0=0.052, leg_side="r", cols=4, nrow=10, flat=True, jit=0.03, teeth=0.06,
                low=0.6)

    # ------------------------------------------------------------ legs + feet: hose, bare dark feet
    legs = shell(T + "hose", faces(("legs",)), 0.010, "robe_charcoal", smooth=2, clear=0.008)
    decimate(legs, 560)
    reclear(legs, 0.008)
    feet = reclear(shell(T + "feet", faces(("feet",)), 0.005, "skin_dusk", clear=0.004), 0.004)

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_seer_hood", "head", "cloak", nm(hood, lining, face, braids), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("head_seer_face", "face", "underclothes", nm(face6), ["face_upper", "face_lower"]),
        ("neck_seer_mantle", "neck", "cloak", nm(cowl, mnt, cp), ["neck"]),
        ("torso_seer_bodice", "torso", "underclothes", nm(bodice, facings, corset, clasp), ["torso"]),
        ("arms_seer_sleeves", "arms", "underclothes", nm(sleeves, cuffs), ["upper_arms", "forearms"]),
        ("hands_seer_gloves", "hands", "underclothes", nm(gloves), ["hands"]),
        ("skirt_seer_gown", "skirt", "cloak", nm(g_fc, g_fl, g_fr, g_l, g_r, g_b, fc_l, fc_r), []),
        ("legs_seer_hose", "legs", "underclothes", nm(legs), ["legs"]),
        ("feet_seer_bare", "feet", "underclothes", nm(feet), ["feet"]),
    ]
    PIECES.extend(pieces)
    OUTFITS["seer"] = {"pieces": [p[0] for p in pieces], "default_build": {"lean": 0.7}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_seer_hood": nm(hood, face), "head_seer_face": nm(face6), "neck_seer_mantle": nm(cowl, mnt),
        "torso_seer_bodice": nm(bodice, facings, corset), "arms_seer_sleeves": nm(sleeves, cuffs),
        "hands_seer_gloves": nm(gloves), "legs_seer_hose": nm(legs), "feet_seer_bare": nm(feet)})
    log("seer tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_seer_build()
