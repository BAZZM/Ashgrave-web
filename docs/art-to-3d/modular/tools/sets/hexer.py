"""Outfit set `hexer` (docs/art-to-3d/inputs4/foe_hexer_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a lean bone-witch. A deep dark-navy hood, the face hidden behind a hanging pale cloth veil split by a dark
slit; a ragged dark mantle over the shoulders and a huge torn dark cape behind, flaring wide to the shins. Under it a
bone-white tunic with loose sleeves to the elbow, dark wrapped forearms, bare pale hands. A long torn white robe to the
shins, a torn dark apron over the right thigh, two dark leather belts crossing at the hips, a cord over the left
shoulder to a herb bundle on the left hip and a bundle of bones strapped on the right hip. Dark trousers, dark wrapped
boots.

Pieces (all objects prefixed hexer_):
  head_hexer_hood    cloak         peaked hood + dark lining, face in shadow, the pale veil with its dark slit (hides hair)
  neck_hexer_cape    cloak         cowl, ragged shoulder mantle, the long torn cape behind (chain)
  torso_hexer_tunic  underclothes  white tunic, two belts, shoulder cord, bone bundle, herb bundle
  arms_hexer_sleeves underclothes  loose white sleeves to the elbow with torn ends, dark forearm wraps + bands
  hands_hexer_bare   underclothes  pale bare hands
  skirt_hexer_robe   cloak         torn white robe: front split at the middle (overlap), halves + sides on own leg,
                                   back; the dark apron over the right thigh (chains)
  legs_hexer_wraps   underclothes  dark trousers + leg wrap bands
  feet_hexer_boots   underclothes  dark wrapped boots, grey soles
"""


def _hexer_face6(name, items):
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


def _hexer_build():
    import math
    import random

    import bmesh
    from mathutils import Vector

    T = "hexer_"
    rng = random.Random(4481)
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

    mat("cloth_indigo", "#2E3A55")   # hood, mantle, cape, apron (the bandit's dark blue navy)
    mat("cloth_white", "#F3F1EB")    # tunic, sleeves, robe, veil (as the bandit's tunic)
    mat("skin_pale", "#A2AEBC")      # the bare hands (as the thrall)
    mat("bone_ivory", "#E8E0CA")     # the bundle of bones (near-white band, warmer than the cloth)
    mat("iron_dark", "#666D7A")      # boot soles (as the bandit's knee pads)
    mat("leather_brown", "#5A4A3C")  # the herb bundle (as the wight's belt)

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

    # ------------------------------------------------------------ head: hood, lining, face shadow, the veil
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.62:  # the rim reaches forward over the face
            co.y -= 0.080 * max(0.0, (z - 1.62) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.58:  # roomy, sagging at the back
            co.y += 0.030
        co.z += 0.040 * max(0.0, (z - 1.74) / 0.09) ** 1.6  # a soft point on top
        co.y += 0.020 * max(0.0, (z - 1.76) / 0.08) ** 1.5
        co.x *= 1.0 + 0.14 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hood_f = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell(T + "hood", hood_f, lambda s_: 0.046 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "cloth_indigo",
                 push=hood_push, smooth=3, clear=0.036)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.032 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.023)
    for p_ in lining.data.polygons:
        p_.flip()
    face = shell(T + "face", faces(("face_upper", "face_lower")), 0.008, "shadow", smooth=2, clear=0.005)

    def veil():
        nc, nr = 7, 8
        zs = [1.765 - (1.765 - 1.505) * k / nr for k in range(nr + 1)]
        cols_y = {}
        rows = []
        for r, z in enumerate(zs):
            t = r / nr
            row = []
            for c in range(nc + 1):
                x = (-0.060 + 0.120 * c / nc) * (0.85 + 0.35 * t)
                h = front(x, z)
                y = (h.y if h is not None else -0.08) - 0.012
                y = min(y, cols_y.get(c, 1.0)) if z < 1.60 else y
                cols_y[c] = y
                row.append(Vector((x, y - 0.004 * t, z)))
            rows.append(row)
        teeth = {c: nr - (c % 2) - rng.choice((0, 0, 1)) for c in range(nc)}
        o = rigid(grid_obj(T + "veil", rows, lambda r, c: "shadow" if (c == 3 and 1 <= r <= 5) else "cloth_white",
                           keep_face=lambda r, c: r < teeth[c]), "head")
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    vl = veil()
    # the face piece (slot face): two dark eye holes torn in the veil, an ember slit glowing in each
    _fi = []
    _hole = [(5, 1.708), (14, 1.724), (25, 1.729), (35, 1.721), (27, 1.703), (15, 1.697)]
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _hole], 0.004, "shadow", [face, vl]))
    _eye = [(9, 1.708), (16, 1.718), (24, 1.722), (31, 1.719), (24, 1.709), (16, 1.704)]  # an almond slit, the outer corner lifted
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _eye], 0.008, "ember", [face, vl]))
    face6 = _hexer_face6(T + "face6", _fi)

    # ------------------------------------------------------------ neck: cowl, ragged mantle, the long cape
    cowl = shell(T + "cowl", faces(("neck",)), 0.034, "cloth_indigo", smooth=3, clear=0.026)

    def mantle():
        ncol, nrow = 28, 6
        reach = [nrow - rng.choice((0, 0, 1, 2, 2)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = 2 * math.pi * c / ncol
                fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
                drop = 0.24 * fr ** 2.0 + 0.10 * sd + 0.20 * bk ** 2
                rad = 0.085 + t * (0.17 * sd + 0.11 * fr + 0.12 * bk)
                z = 1.565 - t * drop - 0.03 * t * sd
                p_ = Vector((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
                off = 0.040 + 0.030 * t + 0.012 * t * math.sin(5 * th + 0.7) + 0.006 * math.sin(11 * th)
                row.append(wrap_out(p_, off))
            rows.append(row)
        o = grid_obj(T + "mantle", rows, lambda r, c: "cloth_indigo", keep_face=lambda r, c: r < reach[c])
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

    cp = cape(T + "cape", 0.19, 1.43, lambda c: 0.16 + 0.10 * abs(2 * c - 1) ** 2, lambda t: "cloth_indigo",
              "cloth_hexer_cape", holes=0.015, spread=1.7)

    # ------------------------------------------------------------ torso: tunic, belts, cord, bundles
    tunic = reclear(shell(T + "tunic", faces(("torso",)), 0.012, "cloth_white", smooth=3, clear=0.009), 0.009)
    belt1 = strip(T + "belt1", trunk_ring(lambda an: 1.010), 0.040, 0.036, "leather", closed=True)
    belt2 = strip(T + "belt2", trunk_ring(lambda an: 0.975 - 0.040 * math.sin(an)), 0.034, 0.046, "leather",
                  closed=True)

    def strap_path(x0, z0, x1, z1, n=16):
        side = []
        for fr in (True, False):
            pts = []
            for k in range(n + 1):
                t = k / n
                x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
                a_ = (math.pi / 2) * min(1.0, t / 0.2)
                d = Vector((0.0, (-1 if fr else 1) * math.sin(a_), math.cos(a_)))
                tgt = Vector((x, yc, z))
                hit, nrm, _, _ = BODY_BVH.ray_cast(tgt + d * 0.6, -d)
                pts.append((hit, nrm))
            side.append(pts)
        return list(reversed(side[1]))[:-1] + side[0]

    cord = strip(T + "cord", strap_path(0.105, 1.47, 0.15, 1.02), 0.014, 0.030, "leather")
    hp = BV["upperleg.l"]
    herbs = [disc(T + "herb_bag", Vector((hp.x + 0.105, hp.y - 0.050, 0.925)), Vector((0, 0, 1)), 0.030, 0.060,
                  "leather_brown", "leather_brown", "hips", n=8),
             box(T + "herb_tie", Vector((hp.x + 0.105, hp.y - 0.050, 0.965)), 0.012, 0.012, 0.020, "leather", "hips")]
    # the bones: six long bones fanned out and down from the right hip, a leather tie round them
    rp = Vector((BV["upperleg.r"].x - 0.150, BV["upperleg.r"].y - 0.050, 0.935))
    bones = []
    for k in range(6):
        a_ = D(-8 + 11 * k)
        ln = 0.20 + 0.06 * rng.random()
        ax = Vector((-math.sin(a_), -0.30 + 0.12 * (k % 3), -math.cos(a_))).normalized()
        c_ = rp + ax * (ln * 0.30) + Vector((0, 0.012 * (k % 2), 0))
        bones.append(disc(T + f"bone{k}", c_, ax, 0.015, ln, "bone_ivory", "bone_ivory", "hips", n=6))
        bones.append(box(T + f"bone{k}_knob", c_ + ax * ln / 2, 0.022, 0.018, 0.018, "bone_ivory", "hips"))
    bones.append(box(T + "bone_tie", rp + Vector((0, 0, -0.03)), 0.045, 0.034, 0.018, "leather", "hips"))

    # ------------------------------------------------------------ arms: loose sleeves to the elbow, dark wraps
    ex = abs(BV["lowerarm.l"].x)
    sjag = {}

    def sleeve_keep(i):
        x, y, z = FC[i]
        a_ = int((math.atan2(y - BV["upperarm.l"].y, z - BV["upperarm.l"].z) + math.pi) / (2 * math.pi) * 9) + (x > 0) * 9
        if a_ not in sjag:
            sjag[a_] = rng.uniform(-0.02, 0.05)
        return abs(x) < ex + 0.04 + sjag[a_]

    sleeves = reclear(shell(T + "sleeves", faces(("upper_arms", "forearms"), sleeve_keep),
                            lambda s_: 0.016 + 0.022 * cl((abs(P[s_][0]) - 0.22) / 0.14), "cloth_white", smooth=2,
                            clear=0.012), 0.012)
    wraps = reclear(shell(T + "wraps", faces(("forearms",)), 0.009, "cloth_navy", smooth=1, clear=0.007), 0.007)
    bands = []
    for s_ in "lr":
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        for k, t in enumerate((0.45, 0.62, 0.79, 0.94)):
            bands.append(ring(T + f"band{k}.{s_}", a, b, t, 0.018, 0.013, "leather", n=12))
    hands = shell(T + "hands", faces(("hands",)), 0.004, "skin_pale", clear=0.003)
    decimate(hands, 400)
    reclear(hands, 0.003)

    # ------------------------------------------------------------ robe: torn white panels, the dark apron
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

    robe_m = lambda t: "cloth_white"
    # the front split down the middle (a slit hidden by a 1.5 cm overlap, the left half on top): fc (right-centre)
    # and fl (left-centre + left) each ride their own leg, as fr does; the lower leg carries the part below the knee
    r_fc = hang(T + "robe_fc", D(-13), D(2.5), 0.995, lambda c: 0.26 - 0.05 * c, robe_m,
                "cloth_hexer_fc", 0.9, leg_side="r", cols=3, nrow=12, flat=True, jit=0.03, notch=(0, 1))
    r_fl = hang(T + "robe_fl", D(-2.5), D(52), 0.995, lambda c: 0.21 + 0.05 * min(1.0, c * 4) - 0.02 * c, robe_m,
                "cloth_hexer_fl", 0.9, leg_side="l", cols=8, nrow=12, flat=True, jit=0.04, notch=(0, 0, 1), off0=0.034)
    r_fr = hang(T + "robe_fr", D(-52), D(-11), 0.995, lambda c: 0.22 + 0.04 * c, robe_m, "cloth_hexer_fr", 0.9,
                leg_side="r", cols=6, nrow=12, flat=True, jit=0.04, notch=(0, 0, 1))
    r_l = hang(T + "robe_l", D(48), D(128), 0.995, lambda c: 0.25, robe_m, "cloth_hexer_l", 0.8, nrow=11,
               leg_side="l", jit=0.04, notch=(0, 0, 1))
    r_r = hang(T + "robe_r", D(-128), D(-48), 0.995, lambda c: 0.25, robe_m, "cloth_hexer_r", 0.8, nrow=11,
               leg_side="r", jit=0.04, notch=(0, 0, 1))
    r_b = hang(T + "robe_b", D(124), D(236), 0.995, lambda c: 0.22, robe_m, "cloth_hexer_b", 0.5, nrow=11, sharp=0.06,
               jit=0.04, notch=(0, 0, 1))
    apron = hang(T + "apron", D(-60), D(-14), 0.975, lambda c: 0.42 - 0.08 * c, lambda t: "cloth_indigo",
                 "cloth_hexer_ap", 0.9, off0=0.052, leg_side="r", cols=6, nrow=8, flat=True, jit=0.05,
                 notch=(0, 0, 1), holes=0.04)

    # ------------------------------------------------------------ legs + feet: dark trousers, wrapped boots
    legs = shell(T + "trousers", faces(("legs",)), 0.010, "cloth_navy", smooth=2, clear=0.008)
    decimate(legs, 560)
    reclear(legs, 0.008)
    lbands = []
    for s_ in "lr":
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        for k, t in enumerate((0.45, 0.68, 0.90)):
            lbands.append(ring(T + f"legband{k}.{s_}", a, b, t, 0.022, 0.016, "leather", n=12))
    boots = reclear(shell(T + "boots", faces(("feet",)), 0.014, "cloth_navy", smooth=1, clear=0.011), 0.011)
    soles = shell(T + "soles", faces(("feet",), lambda i: FC[i][2] < 0.035), 0.018, "iron_dark", clear=0.015)

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_hexer_hood", "head", "cloak", nm(hood, lining, face, vl), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("head_hexer_face", "face", "underclothes", nm(face6), ["face_upper", "face_lower"]),
        ("neck_hexer_cape", "neck", "cloak", nm(cowl, mnt, cp), ["neck"]),
        ("torso_hexer_tunic", "torso", "underclothes", nm(tunic, belt1, belt2, cord, herbs, bones), ["torso"]),
        ("arms_hexer_sleeves", "arms", "underclothes", nm(sleeves, wraps, bands), ["upper_arms", "forearms"]),
        ("hands_hexer_bare", "hands", "underclothes", nm(hands), ["hands"]),
        ("skirt_hexer_robe", "skirt", "cloak", nm(r_fc, r_fl, r_fr, r_l, r_r, r_b, apron), []),
        ("legs_hexer_wraps", "legs", "underclothes", nm(legs, lbands), ["legs"]),
        ("feet_hexer_boots", "feet", "underclothes", nm(boots, soles), ["feet"]),
    ]
    PIECES.extend(pieces)
    OUTFITS["hexer"] = {"pieces": [p[0] for p in pieces], "default_build": {"lean": 0.8}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_hexer_hood": nm(hood, face), "head_hexer_face": nm(face6), "neck_hexer_cape": nm(cowl, mnt),
        "torso_hexer_tunic": nm(tunic, belt1, belt2, cord), "arms_hexer_sleeves": nm(sleeves, wraps, bands),
        "hands_hexer_bare": nm(hands), "legs_hexer_wraps": nm(legs, lbands), "feet_hexer_boots": nm(boots, soles)})
    log("hexer tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_hexer_build()
