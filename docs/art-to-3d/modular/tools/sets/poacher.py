"""Outfit set `poacher` (docs/art-to-3d/inputs4/foe_poacher_apose.jpg). Exec'd inside make_modular.py's globals.

The art: a lean antlered hunter. A bone-white hood pulled low, the face lost in shadow, a pair of big dark antlers rising
from it; a ragged white fur mantle over the shoulders and upper arms, clasped by two round bone discs; a long torn
slate cape behind, longest on the left; a pale tunic with a dark pendant; two leather belts (one slung), a pouch on the
right hip, a coiled rope on the left; a white loincloth over a torn slate rag in front; a quiver of arrows and a bow on
the back. Pale sleeves, dark forearm wraps, bare hands; dark tight leggings; white foot wraps with dark ankle bindings.

Pieces (all objects prefixed poacher_):
  head_poacher_hood     cloak         white hood, dark lining, face in shadow, antlers          (hides hair)
  neck_poacher_mantle   cloak         dark throat wrap, ragged white fur mantle, bone clasps, back cape (chains)
  torso_poacher_tunic   underclothes  pale tunic, pendant, belts, pouch, rope coil, quiver + arrows, bow
  arms_poacher_wraps    underclothes  pale sleeves, dark forearm wraps with slate bindings
  legs_poacher_leggings underclothes  dark tight leggings
  feet_poacher_wraps    underclothes  white foot wraps, dark ankle bindings
  skirt_poacher_loin    cloak         white loincloth (3 columns) over a torn slate rag (2 columns), leg-follow
"""


def _poacher_face6(name, items):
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


def _poacher_build():
    import math
    import random

    import bmesh
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    T = "poacher_"
    rng = random.Random(4481)
    lin, wrap_out, new_obj, body_weights = ns["lin"], ns["wrap_out"], ns["new_obj"], ns["body_weights"]
    D = math.radians
    V = Vector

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

    mat("cloth_white", "#F3F1EB")    # hood, mantle, loincloth, foot wraps (the art's clear white)
    mat("stone_grey", "#868991")     # grey fur shading on the mantle (mid grey band)
    mat("bone_ivory", "#E8E0CA")     # the clasps
    mat("antler_dark", "#24262B")    # antlers, bow, pendant (very dark band)
    mat("leather_brown", "#5A4A3C")  # arrow shafts, rope bands (as the wight)

    cl = lambda x: float(np.clip(x, 0.0, 1.0))
    yc = float(BV["spine"].y)
    hy = float(BV["head"].y)

    def faces(regions, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regions and pred(i)]

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = False
        return o

    def mk(name, verts, fs, mats):
        bm_ = bmesh.new()
        vs = [bm_.verts.new(V(v)) for v in verts]
        for f, m in zip(fs, mats):
            bf = bm_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(m)
        me = bpy.data.meshes.new(name)
        bm_.to_mesh(me)
        bm_.free()
        for m in MNAMES:
            me.materials.append(MAT[m])
        return new_obj(name, me)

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

    def bvh_of(*objs):
        vs, fs = [], []
        for o in objs:
            k = len(vs)
            vs += [v.co.copy() for v in o.data.vertices]
            fs += [[k + i for i in p_.vertices] for p_ in o.data.polygons]
        return BVHTree.FromPolygons(vs, fs)

    def ribbon(name, pts, width, off, m, closed=False):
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
        o = grid_obj(name, rows, lambda r, c: m)
        if closed:
            weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return skin_weigh(o)

    def ring_at(z_of_ang, n=22):
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = V((math.sin(an), -math.cos(an), 0.0))
            hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append(hit if hit is not None else V((0, yc, z_of_ang(an))) + d * 0.15)
        return out

    def ring_out(cen, axis, n=14, r_max=0.3):
        axis = axis.normalized()
        u = axis.cross(V((0, 0, 1)) if abs(axis.z) < 0.9 else V((1, 0, 0))).normalized()
        w = axis.cross(u)
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = u * math.cos(an) + w * math.sin(an)
            hit, _, _, _ = BODY_BVH.ray_cast(cen, d, r_max)
            out.append(hit if hit is not None else cen + d * 0.07)
        return out

    def tube(name, pts, radii, m, bone, n=5):
        """A tapered tube along pts (a radius 0 end is a point); rigid on bone."""
        pts = [V(p_) for p_ in pts]
        vs, fs = [], []
        u = None
        rings = []
        for i, p_ in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if u is None:
                u = t.cross(V((0, 0, 1)) if abs(t.z) < 0.9 else V((1, 0, 0))).normalized()
            u = (u - t * u.dot(t)).normalized()
            w = t.cross(u)
            r = radii[i]
            if r <= 1e-6:
                rings.append([len(vs)])
                vs.append(p_)
                continue
            k0 = len(vs)
            for k in range(n):
                a = 2 * math.pi * k / n
                vs.append(p_ + (u * math.cos(a) + w * math.sin(a)) * r)
            rings.append(list(range(k0, k0 + n)))
        for a_, b_ in zip(rings[:-1], rings[1:]):
            if len(b_) == 1:
                fs += [(a_[k], a_[(k + 1) % n], b_[0]) for k in range(n)]
            elif len(a_) == 1:
                fs += [(a_[0], b_[(k + 1) % n], b_[k]) for k in range(n)]
            else:
                fs += [(a_[k], a_[(k + 1) % n], b_[(k + 1) % n], b_[k]) for k in range(n)]
        if len(rings[0]) > 1:
            fs.append(tuple(reversed(rings[0])))
        if len(rings[-1]) > 1:
            fs.append(tuple(rings[-1]))
        o = mk(name, vs, fs, [m] * len(fs))
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(o.data); bm_.free()
        return rigid(o, bone)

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

    def box(name, c_, hx, hy_, hz, m, bone):
        vs = [c_ + V((sx * hx, sy * hy_, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return rigid(mk(name, vs, fs, [m] * 6), bone)

    def chain_w(co, ch, z0, zb):
        nb = len(ch)
        u = np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1.3) * nb
        ws, tot = {}, np.zeros(len(co))
        for j, n_ in enumerate(ch):
            w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
            if j == 0:
                w = np.where(u < 0.5, 1.0, w)
            if j == nb - 1:
                w = np.where(u > nb - 0.5, 1.0, w)
            ws[n_] = w
            tot += w
        return {k: w / np.maximum(tot, 1e-9) for k, w in ws.items()}

    def leg_share(co, shares, z0, fmax=0.85, z_full=0.72):
        """Leg-follow for front panels: weight on each thigh in `shares` ({side: share}) growing from the belt to
        `fmax` at mid-thigh, shared with the lowerleg below the knee (as bandit.py's leg_follow)."""
        out, tot = {}, np.zeros(len(co))
        down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
        for s_, sh in shares.items():
            w = fmax * sh * down
            low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            out[f"upperleg.{s_}"] = w - low
            out[f"lowerleg.{s_}"] = low
            tot += w
        return out, tot

    def leg_back(co, z0, fmax, z_full=0.70):
        """Leg-follow behind (as bandit.py's leg_follow with back=True)."""
        out, tot = {}, np.zeros(len(co))
        for s_ in "lr":
            a_, b_ = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"]
            tz = np.clip((a_.z - co[:, 2]) / (a_.z - b_.z), 0, 1.4)
            xt, yt = a_.x + (b_.x - a_.x) * tz, a_.y + (b_.y - a_.y) * tz
            over = np.clip(1 - (np.abs(co[:, 0] - xt) - 0.05) / 0.10, 0, 1)
            gate = np.clip((co[:, 1] - yt) / 0.06 + 0.5, 0, 1)
            down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
            w = fmax * over * gate * down
            low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
            out[f"upperleg.{s_}"] = w - low
            out[f"lowerleg.{s_}"] = low
            tot += w
        sc_ = np.where(tot > 0.95, 0.95 / np.maximum(tot, 1e-9), 1.0)
        return {k: w * sc_ for k, w in out.items()}, tot * sc_

    # ------------------------------------------------------------ head: hood, lining, shadowed face, antlers
    def hood_push(co, s_):
        x, y, z = co
        if z > 1.62:  # the rim reaches forward over the face
            co.y -= 0.060 * max(0.0, (z - 1.62) / 0.18) * max(0.0, 1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.60:  # roomy at the back
            co.y += 0.020
        co.x *= 1.0 + 0.10 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hood_f = [i for i in range(nF) if cls[i] in ("hood", "cowl")]
    hood = shell(T + "hood", hood_f, lambda s_: 0.040 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1, "cloth_white",
                 push=hood_push, smooth=3, clear=0.032)
    lining = shell(T + "hood_lining", hood_f, lambda s_: 0.028 + 0.010 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=hood_push, smooth=3, clear=0.020)
    for p_ in lining.data.polygons:
        p_.flip()
    face = shell(T + "face", faces(("face_upper", "face_lower"), lambda i: cls[i] in ("face", "mask")), 0.008,
                 "shadow", smooth=2, clear=0.005)
    for o in (hood, lining, face):
        rigid(o, "head")
        for p_ in o.data.polygons:
            p_.use_smooth = True
    # the face piece (slot face): a slate wrap over the nose and jaw, a band of skin round the eyes, two dark eyes
    _fi = [("grid", [-60, -48, -36, -24, -12, 0, 12, 24, 36, 48, 60], [1.662, 1.690, 1.720, 1.745, 1.768], 0.005, "skin_bare", [face]),
           ("grid", [-60, -48, -36, -24, -12, 0, 12, 24, 36, 48, 60], [1.548, 1.576, 1.606, 1.640, 1.672], 0.012, "cloth_slate", [face])]
    _eye = [(7, 1.711), (15, 1.724), (26, 1.730), (35, 1.727), (27, 1.715), (15, 1.707)]  # an almond slit, the outer corner lifted
    for sg in (1, -1):
        _fi.append(("poly", [(sg * a_, z_) for a_, z_ in _eye], 0.009, "eyes", [face]))
    face6 = _poacher_face6(T + "face6", _fi)
    hb = bvh_of(hood)
    antlers = []
    for sg in (1, -1):
        loc, _, _, _ = hb.ray_cast(V((sg * 0.060, hy + 0.005, 2.4)), V((0, 0, -1)))
        B = loc + V((0, 0, -0.012))
        beam = [B + V((sg * dx, dy, dz)) for dx, dy, dz in
                ((0, 0, 0), (0.040, 0.0, 0.045), (0.100, 0.010, 0.100), (0.165, 0.020, 0.165),
                 (0.215, 0.005, 0.235), (0.225, -0.010, 0.300))]
        s = "l" if sg > 0 else "r"
        antlers.append(tube(T + f"antler.{s}", beam, [0.017, 0.015, 0.012, 0.010, 0.007, 0.0], "antler_dark", "head"))
        for k, (i0, d) in enumerate(((1, (0.000, -0.025, 0.065)), (2, (0.005, -0.040, 0.100)),
                                     (3, (0.085, 0.010, 0.045)), (3, (-0.020, -0.010, 0.110)))):
            a_ = beam[i0]
            tip = a_ + V((sg * d[0], d[1], d[2]))
            mid = a_.lerp(tip, 0.5) + V((0, 0, 0.012))
            antlers.append(tube(T + f"tine{k}.{s}", [a_, mid, tip], [0.009, 0.006, 0.0], "antler_dark", "head",
                                n=4))

    # ------------------------------------------------------------ neck: throat wrap, ragged fur mantle, clasps
    throat = shell(T + "throat", faces(("neck",)), 0.026, "cloth_navy", smooth=3, clear=0.020)

    def mantle(name, ncol, nrow, span, off_add, phase, grey_rows):
        """A shaggy fur cape round the neck: past the shoulder points to the elbows at the sides, to mid-chest in
        front, lower behind; a saw-tooth hem of pointed tufts. `span` scales how far down it reaches (layers)."""
        reach = [nrow - rng.choice((0, 0, 0, 0, 1)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow * span
            row = []
            for c in range(ncol + 1):
                th = 2 * math.pi * c / ncol
                fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
                drop = 0.27 * fr ** 1.5 + 0.09 * sd + 0.32 * bk ** 2
                rad = 0.080 + t * (0.36 * sd + 0.12 * fr + 0.14 * bk)
                z = 1.575 - t * drop
                if r == nrow:  # pointed tufts: every other column hangs lower
                    z -= (0.085 if (c + phase) % 2 else 0.0) * (0.6 + 0.4 * (1 - sd))
                p_ = V((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
                off = (0.048 + off_add + 0.050 * t + 0.020 * t * ((c + phase) % 2) +
                       0.012 * t * math.sin(5 * th + 1.3 + phase) + 0.006 * math.sin(11 * th))
                row.append(wrap_out(p_, off))
            rows.append(row)

        def fm(r, c):
            th = 2 * math.pi * (c + 0.5) / ncol
            v = math.sin(th * 7 + r * 1.7 + phase) + 0.6 * math.sin(th * 3 - r)
            return "stone_grey" if (r >= grey_rows and v > 0.95) else "cloth_white"
        o = grid_obj(name, rows, fm, keep_face=lambda r, c: r < reach[c])
        weld(o)
        return skin_weigh(o)

    mant = [mantle(T + "mantle", 40, 6, 1.0, 0.0, 0, 3), mantle(T + "mantle_top", 40, 4, 0.62, 0.030, 1, 2)]
    mb = bvh_of(*mant)
    clasps = []
    for sg in (1, -1):
        loc, nrm, _, _ = mb.ray_cast(V((sg * 0.075, -0.6, 1.445)), V((0, 1, 0)))
        if loc is None:
            loc = wrap_out(V((sg * 0.075, -0.2, 1.445)), 0.09)
        s = "l" if sg > 0 else "r"
        clasps.append(disc(T + f"clasp.{s}", loc + V((0, -0.010, 0)), V((0, -1, 0.15)), 0.036, 0.018, "bone_ivory",
                           "bone_ivory", "chest", n=10))
        clasps.append(disc(T + f"clasp_eye.{s}", loc + V((0, -0.021, 0.0)), V((0, -1, 0.15)), 0.016, 0.006,
                           "shadow", "shadow", "chest", n=8))

    # the long torn slate cape behind, from the shoulder blades, longest on the left
    HC = V((0.0, float(BV["hips"].y), 0.0))

    def cape():
        a0, a1, z0 = D(98), D(262), 1.38
        cols, nrow = 20, 12
        hem = []
        for c in range(cols + 1):
            f = c / cols  # 0 = left side (+X), 1 = right
            hem.append(0.30 + 0.22 * f + rng.uniform(-0.05, 0.05) + (0.07 if c % 3 == 1 else 0.0))
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                p0 = V((math.sin(ang) * 0.15, -math.cos(ang) * 0.12 + yc, z0))
                top = wrap_out(p0, 0.050)
                z = z0 + (hem[c] - z0) * t
                drop = z0 - z
                rd = V((top.x, top.y - HC.y, 0)).normalized()
                q = V((top.x, top.y, z)) + rd * (0.07 * drop + 0.006 * math.sin(c * 2.3 + r))
                need = 0.050 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice((0, 0, 1, 2, 3, 4)) for c in range(cols)}
        o = grid_obj(T + "cape", rows, lambda r, c: "cloth_slate", keep_face=lambda r, c: r < tear[c])
        mid = cols // 2
        zb = sum(hem) / len(hem)
        js = []
        for j in range(5):
            z = z0 + (zb - z0) * j / 4
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(V((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain("cloth_poacher_cape", js, "chest")
        co = np.array([v.co[:] for v in o.data.vertices])
        topw = np.clip(1 - (z0 - co[:, 2]) / 0.10, 0, 1)
        cw = chain_w(co, ch, z0, zb)
        legw, lsum = leg_back(co, 0.95, 0.45)
        rest = (1 - topw) * (1 - lsum)
        final = {"chest": topw}
        for k, w in cw.items():
            final[k] = w * rest
        for k, w in legw.items():
            final[k] = w * (1 - topw)
        set_weights(o, final)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    cp = cape()

    # ------------------------------------------------------------ torso: tunic, pendant, belts, pouch, rope, quiver, bow
    tunic = reclear(shell(T + "tunic", faces(("torso",)), 0.010, "cloth_white", smooth=3, clear=0.007), 0.007)
    tb = bvh_of(tunic)
    pl, _, _, _ = tb.ray_cast(V((0, -0.6, 1.30)), V((0, 1, 0)))
    pl = pl + V((0, -0.006, 0))
    pendant = rigid(mk(T + "pendant", [pl + V((0, 0, 0.040)), pl + V((0.016, 0, 0.0)), pl + V((0, 0, -0.040)),
                                      pl + V((-0.016, 0, 0.0))], [(3, 2, 1, 0)], ["antler_dark"]), "chest")
    belt1 = ribbon(T + "belt1", ring_at(lambda an: 1.000), 0.038, 0.026, "leather", closed=True)
    belt2 = ribbon(T + "belt2", ring_at(lambda an: 0.955 - 0.035 * math.sin(an)), 0.032, 0.034, "leather",
                   closed=True)  # slung: low on the left hip, high on the right
    reclear(belt1, 0.020)
    reclear(belt2, 0.022)

    an = D(-70)
    dd = V((math.sin(an), -math.cos(an), 0))
    hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, 0.93)) + dd * 0.6, -dd)
    pouch = box(T + "pouch", hit + dd * 0.060 + V((0, 0, -0.01)), 0.030, 0.034, 0.050, "leather", "hips")
    flap = box(T + "pouch_flap", hit + dd * 0.062 + V((0, 0, 0.030)), 0.033, 0.037, 0.014, "antler_dark", "hips")

    # the coiled rope on the left hip: a torus round the X axis, outside the thigh
    rc = V((0.235, yc - 0.085, 0.860))
    AX = V((0.93, -0.37, 0.0)).normalized()
    E1 = AX.cross(V((0, 0, 1))).normalized()
    rv, rf = [], []
    NM, NS, R0, R1 = 12, 5, 0.062, 0.017
    for i in range(NM):
        a = 2 * math.pi * i / NM
        dr = E1 * math.cos(a) + V((0, 0, 1)) * math.sin(a)
        cen = rc + dr * R0
        for j in range(NS):
            b = 2 * math.pi * j / NS
            rv.append(cen + (dr * math.cos(b) + AX * math.sin(b)) * R1)
    for i in range(NM):
        for j in range(NS):
            a_, b_ = i * NS + j, i * NS + (j + 1) % NS
            c_, d_ = ((i + 1) % NM) * NS + (j + 1) % NS, ((i + 1) % NM) * NS + j
            rf.append((a_, b_, c_, d_))
    rope = mk(T + "rope", rv, rf, ["leather_brown" if (i // NS) % 2 else "leather" for i in range(len(rf))])
    bm_ = bmesh.new(); bm_.from_mesh(rope.data)
    bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
    bm_.to_mesh(rope.data); bm_.free()
    # the coil rides the hip but follows the left thigh a little
    rco = np.array([v.co[:] for v in rope.data.vertices])
    set_weights(rope, {"hips": np.full(len(rco), 0.6), "upperleg.l": np.full(len(rco), 0.4)})
    for p_ in rope.data.polygons:
        p_.use_smooth = False

    # on the back: a quiver (right shoulder to left of the spine) with arrows, and a bow across it
    backs = bvh_of(*mant, cp)

    def back_y(x, z):
        ys = []
        for t_ in (BODY_BVH, backs):
            h_, _, _, _ = t_.ray_cast(V((x, 0.8, z)), V((0, -1, 0)))
            if h_ is not None:
                ys.append(h_.y)
        return max(ys) if ys else 0.12

    def on_back(x, z, off):
        return V((x, back_y(x, z) + off, z))

    q0, q1 = on_back(0.05, 1.14, 0.062), on_back(-0.10, 1.50, 0.062)
    for _ in range(2):
        q0.y = max(q0.y, back_y(q0.x, q0.z) + 0.062)
        q1.y = max(q1.y, back_y(q1.x, q1.z) + 0.062)
    quiver = tube(T + "quiver", [q0, q0.lerp(q1, 0.5), q1], [0.034, 0.040, 0.042], "leather", "chest", n=8)
    qa = (q1 - q0).normalized()
    arrows = []
    for k, (dx, dz) in enumerate(((-0.014, 0.0), (0.012, 0.006), (0.0, -0.014), (0.018, -0.010))):
        side = qa.cross(V((0, 1, 0))).normalized()
        b0 = q1 - qa * 0.02 + side * dx + V((0, dz, 0))
        b1 = b0 + qa * (0.13 + 0.02 * (k % 2)) + side * dx * 0.8
        arrows.append(tube(T + f"arrow{k}", [b0, b1], [0.005, 0.005], "leather_brown", "chest", n=4))
        f0, f1 = b0.lerp(b1, 0.55), b1
        arrows.append(rigid(mk(T + f"fletch{k}", [f0 + side * 0.002, f1 + side * 0.002, f1 + side * 0.020,
                                                   f0.lerp(f1, 0.3) + side * 0.020], [(0, 1, 2, 3)],
                               ["antler_dark"]), "chest"))
    bow_pts = []
    for k in range(9):
        t = k / 8
        x = -0.25 + 0.43 * t
        z = 1.72 - 0.76 * t
        bulge = 0.07 * math.sin(math.pi * t)
        x += bulge * 0.88
        z += bulge * 0.48
        bow_pts.append(on_back(x, z, 0.030))
    for k in range(9):  # keep the bow clear of the mantle and cape where it crosses them
        p_ = bow_pts[k]
        p_.y = max(p_.y, back_y(p_.x, p_.z) + 0.022)
    bow = tube(T + "bow", bow_pts, [0.006, 0.009, 0.011, 0.012, 0.013, 0.012, 0.011, 0.009, 0.006], "antler_dark",
               "chest", n=5)
    string = tube(T + "bowstring", [bow_pts[0], bow_pts[-1]], [0.0025, 0.0025], "stone_grey", "chest", n=3)

    # ------------------------------------------------------------ arms: pale sleeves, dark forearm wraps
    ex = abs(BV["lowerarm.l"].x)
    sleeves = reclear(shell(T + "sleeves", faces(("upper_arms",)), 0.009, "cloth_white", smooth=2, clear=0.007), 0.007)
    wraps = reclear(shell(T + "fwraps", faces(("forearms",)), 0.013, "leather", smooth=1, clear=0.010), 0.010)
    binds = []
    for s_ in "lr":
        a_, b_ = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        for k, t_ in enumerate((0.15, 0.45, 0.80)):
            binds.append(ribbon(T + f"bind{k}.{s_}", ring_out(a_.lerp(b_, t_), b_ - a_), 0.016, 0.019,
                                "cloth_slate", closed=True))

    # ------------------------------------------------------------ legs: dark tight leggings
    leggings = reclear(shell(T + "leggings", faces(("legs",)), 0.008, "cloth_navy", smooth=2, clear=0.006), 0.006)

    # ------------------------------------------------------------ feet: white wraps, dark ankle bindings
    fw = reclear(shell(T + "footwraps", faces(("feet",)), 0.012, "cloth_white", smooth=1, clear=0.009), 0.009)
    shin = reclear(shell(T + "shinwraps", faces(("legs",), lambda i: FC[i][2] < 0.24), 0.017, "cloth_white",
                         smooth=1, clear=0.014), 0.014)
    fb = []
    for s_ in "lr":
        a_, b_ = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        for k, (z, wd, off) in enumerate(((0.232, 0.030, 0.024), (0.185, 0.026, 0.023), (0.140, 0.024, 0.020))):
            t_ = (a_.z - z) / (a_.z - b_.z)
            fb.append(ribbon(T + f"fbind{k}.{s_}", ring_out(a_.lerp(b_, t_), b_ - a_), wd, off, "leather",
                             closed=True))

    # ------------------------------------------------------------ skirt: white loincloth over a torn slate rag
    _fz = [1.005 - 0.01 * k for k in range(60)]
    _fx = list(np.linspace(-0.20, 0.20, 41))
    _hit = np.zeros((len(_fx), len(_fz)))
    for i, x in enumerate(_fx):
        for j, z in enumerate(_fz):
            h = BODY_BVH.ray_cast(V((x, -0.6, z)), V((0, 1, 0)))[0]
            _hit[i, j] = h.y if h is not None else 0.05
    _prof = np.array([np.minimum.accumulate(np.min(_hit[max(0, i - 4):i + 5], axis=0)) for i in range(len(_fx))])

    def plane_y(z, x=0.0):
        col = np.array([np.interp(-z, [-q for q in _fz], _prof[i]) for i in range(len(_fx))])
        return float(np.interp(x, _fx, col))

    def front_cols(prefix, edges, z0, hem_fn, mat_fn, off, chain, sub=3, nrow=10, notch=(0,), jit=0.0):
        """A flat front panel hanging straight down, split into columns at `edges` (x). The outer columns follow
        their own thigh, a centre column (spanning x = 0) is split 50/50; leg-follow grows to 0.85 at mid-thigh."""
        zc = hem_fn(0.0)
        js = [V((0.0, plane_y(z0 + (zc - z0) * j / 3) - off, z0 + (zc - z0) * j / 3)) for j in range(4)]
        ch = add_chain(chain, js, "hips")
        objs = []
        for k in range(len(edges) - 1):
            xa, xb = edges[k], edges[k + 1]
            xs = [xa + (xb - xa) * c / sub for c in range(sub + 1)]
            hem = [hem_fn(x) + rng.uniform(-jit, jit) for x in xs]
            rows = []
            for r in range(nrow + 1):
                t = r / nrow
                row = []
                for c, x in enumerate(xs):
                    z = z0 + (hem[c] - z0) * t
                    q = V((x, plane_y(z, x) - off, z))
                    loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                    if (q - loc).dot(nrm) < off * 0.8:
                        q = loc + nrm * off * 0.8
                    row.append(q)
                rows.append(row)
            tear = {c: nrow - rng.choice(notch) for c in range(sub)}
            o = grid_obj(f"{prefix}{k}", rows, lambda r, c: mat_fn((r + 0.5) / nrow, (xs[c] + xs[c + 1]) / 2),
                         keep_face=lambda r, c: r < tear[c])
            xm = (xa + xb) / 2
            if xa < -1e-4 and xb > 1e-4:
                shares = {"l": 0.5, "r": 0.5}
            else:
                shares = {"l": 1.0} if xm > 0 else {"r": 1.0}
            co = np.array([v.co[:] for v in o.data.vertices])
            hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
            cw = chain_w(co, ch, z0, sum(hem) / len(hem))
            legw, lsum = leg_share(co, shares, z0)
            rest = (1 - hipw) * (1 - lsum)
            final = {"hips": hipw}
            for kk, w in cw.items():
                final[kk] = w * rest
            for kk, w in legw.items():
                final[kk] = w * (1 - hipw)
            set_weights(o, final)
            objs.append(o)
        return objs

    loin = front_cols(T + "loin", [-0.105, -0.035, 0.035, 0.105], 0.985,
                      lambda x: 0.64 + 0.55 * abs(x) ** 1.3 * 2.2, lambda t, x: "cloth_white", 0.050,
                      "cloth_poacher_loin", sub=3, nrow=10, notch=(0, 0, 1))
    rag = front_cols(T + "rag", [-0.150, 0.0, 0.150], 0.960,
                     lambda x: 0.47 + 0.10 * abs(x) / 0.15 + (0.06 if x > 0.04 else 0.0),
                     lambda t, x: "cloth_slate", 0.038, "cloth_poacher_rag", sub=5, nrow=12, notch=(0, 1, 2, 3),
                     jit=0.05)

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_poacher_hood", "head", "cloak", nm(hood, lining, face, antlers), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("head_poacher_face", "face", "underclothes", nm(face6), ["face_upper", "face_lower"]),
        ("neck_poacher_mantle", "neck", "cloak", nm(throat, mant, clasps, cp), ["neck"]),
        ("torso_poacher_tunic", "torso", "underclothes",
         nm(tunic, pendant, belt1, belt2, pouch, flap, rope, quiver, arrows, bow, string), ["torso"]),
        ("arms_poacher_wraps", "arms", "underclothes", nm(sleeves, wraps, binds), ["upper_arms", "forearms"]),
        ("legs_poacher_leggings", "legs", "underclothes", nm(leggings), ["legs"]),
        ("feet_poacher_wraps", "feet", "underclothes", nm(fw, shin, fb), ["feet"]),
        ("skirt_poacher_loin", "skirt", "cloak", nm(loin, rag), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["poacher"] = {"pieces": [p[0] for p in pieces], "default_build": {"lean": 0.5, "broad": 0.2}}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_poacher_hood": nm(hood, face), "head_poacher_face": nm(face6), "neck_poacher_mantle": nm(throat, mant),
        "torso_poacher_tunic": nm(tunic, belt1, belt2), "arms_poacher_wraps": nm(sleeves, wraps, binds),
        "legs_poacher_leggings": nm(leggings), "feet_poacher_wraps": nm(fw, shin, fb)})
    log("poacher tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_poacher_build()
