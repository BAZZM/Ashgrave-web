"""Outfit set `tower_guardians`: the two tower bosses that had no outfit. Exec'd inside make_modular.py's globals,
after civ.py (its hanging-cloth helpers are used) and guardian5.py (its black gloves are reused).

guardian3 "Gravemaul" (docs/art-to-3d/inputs/boss_gravemaul.jpg; brute boss, "The weight of the mountain"): a hulk of
black iron and bone with embers glowing between the ribs. A black bucket helm with crown tines behind a bone
tomb-stone face plate (eye slit with ember eyes, breath slits); a bone mantle of humps over the collar and a spined
back; huge striped bone slabs on the shoulders; a black chest caged in bone ribs with ember bars between them; black
arms in banded bone plates; ash-wrapped shins, bone knees and shin cuffs, huge bone feet; bone blade tassets over a charcoal kilt.

guardian4 "Keeper of the Grave Gate" (docs/art-to-3d/inputs/char_widow.jpg; sentinel boss, "None have passed"): a
gaunt widow-knight. A tall black helm with a bone crown and ember eyes, a soot veil falling from under the crown down
the back; a fitted black bodice with a high collar, bone boning and blood-red lacing; small spiked spaulders; navy
sleeves into long flared black gauntlets with bone bands; black greaves and pointed sabatons; a long navy gown in
columns (front L/R ride their thigh, blood-red lining in the front slit, blood-red hem and sash).

Pieces (objects prefixed tg_):
  head_tg_gravehelm, neck_tg_hulkmantle, torso_tg_gravecage, shoulder_l/r_tg_boneslab, arms_tg_boneplates,
  legs_tg_gravewraps, feet_tg_bonefeet, skirt_tg_bonetassets
  head_tg_widowhelm, neck_tg_widowveil, torso_tg_widowbodice, shoulder_l/r_tg_widowspaulder, arms_tg_widowgauntlets,
  legs_tg_widowgreaves, feet_tg_widowsabatons, skirt_tg_widowgown
Reused: hands_guardian5_gloves (black gloves) in both outfits.
"""


def _tg_build():
    import math as _m
    import random as _r

    import bmesh as _bm
    from mathutils.bvhtree import BVHTree as _BVH

    T = "tg_"
    lin, new_obj = ns["lin"], ns["new_obj"]
    body_weights = ns["body_weights"]
    V, Dg = Vector, _m.radians
    yc = float(BV["spine"].y)
    G = globals()
    legfollow, chain_w, ribbon, ring_limb, ring_trunk, mk = (G["_civ_legfollow"], G["_civ_chain_w"], G["_civ_ribbon"],
                                                             G["_civ_ring_limb"], G["_civ_ring_trunk"], G["_civ_mk"])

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

    # existing names, existing colours (no new material in this set)
    getmat("iron_black", "#1D1E23")
    getmat("bone_ivory", "#E8E0CA")
    getmat("blood_dark", "#7A1A14")
    getmat("robe_charcoal", "#3B4050")
    getmat("cloth_soot", "#4A5560")
    getmat("cloth_ash", "#B4B2AC")
    BLK, BONE, RED = "iron_black", "bone_ivory", "blood_dark"

    def cl(x, a=0.0, b=1.0):
        return float(min(max(x, a), b))

    def faces_in(*regs, pred=lambda i: True):
        return [i for i in range(nF) if REGION[i] in regs and pred(i)]

    def set_weights(o, final):
        s_ = sum(final.values())
        for k, w in final.items():
            w = w / np.maximum(s_, 1e-9)
            g_ = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
            for vi in np.nonzero(w > 0.003)[0]:
                g_.add([int(vi)], float(w[vi]), "REPLACE")

    def rigid(o, bone):
        o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        return o

    def skinw(o):
        for v in o.data.vertices:
            bw = body_weights(v.co)
            for j in np.nonzero(bw > 1e-3)[0]:
                o.vertex_groups[GN[j]].add([v.index], float(bw[j]), "REPLACE")
        return o

    def shade(o, sm):
        for p_ in o.data.polygons:
            p_.use_smooth = sm
        return o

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

    def planar(o, ang):
        b_ = _bm.new(); b_.from_mesh(o.data)
        _bm.ops.dissolve_limit(b_, angle_limit=Dg(ang), verts=b_.verts[:], edges=b_.edges[:], delimit={"MATERIAL"})
        b_.to_mesh(o.data); b_.free()
        return o

    def fit(o, target, clear, sm=True, pl=12):
        """Planar-dissolve + decimate a fitted shell to ~target tris, then put it back out to `clear`."""
        planar(o, pl)
        if tri_count(o) > target * 1.1:
            decimate(o, target)
        reclear(o, clear)
        return shade(o, sm)

    def mesh(name, verts, faces, mats, recalc=True):
        b_ = _bm.new()
        vs = [b_.verts.new(V(v)) for v in verts]
        for f, mt in zip(faces, mats):
            bf = b_.faces.new([vs[i] for i in f])
            bf.material_index = MNAMES.index(mt)
            bf.smooth = False
        if recalc:
            _bm.ops.recalc_face_normals(b_, faces=b_.faces[:])
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        return new_obj(name, me)

    def rock(name, cen, radii, mat, sub=1, jit=0.12, keep=None, seed=0, cuts=()):
        rr = _r.Random(seed)
        b_ = _bm.new()
        _bm.ops.create_icosphere(b_, subdivisions=sub, radius=1.0)
        for v in b_.verts:
            d = v.co.normalized()
            s_ = 1.0 + rr.uniform(-jit, jit)
            v.co = cen + V((d.x * radii[0], d.y * radii[1], d.z * radii[2])) * s_
        if keep:
            kill = [f for f in b_.faces if not keep((f.calc_center_median() - cen).normalized())]
            _bm.ops.delete(b_, geom=kill, context="FACES")
            _bm.ops.delete(b_, geom=[v for v in b_.verts if not v.link_faces], context="VERTS")
        for pc, pn in cuts:  # clean straight material borders (stripes)
            _bm.ops.bisect_plane(b_, geom=b_.verts[:] + b_.edges[:] + b_.faces[:], dist=1e-5, plane_co=pc,
                                 plane_no=pn)
        for f in b_.faces:
            f.material_index = MNAMES.index(mat(f.calc_center_median()) if callable(mat) else mat)
            f.smooth = False
        me = bpy.data.meshes.new(name)
        b_.to_mesh(me); b_.free()
        for mn in MNAMES:
            me.materials.append(MAT[mn])
        return new_obj(name, me)

    def axis_rock(name, a, b, t0, t1, r0, r1, mats, bone, seed, sides=7, flat_in=0.0, jit=0.10, clear=0.030):
        """A faceted sleeve round the limb segment a->b from t0 to t1 in len(mats) bands (bevelled ends), rigid."""
        rr = _r.Random(seed)
        d = (b - a).normalized()
        u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((0, -1, 0))).normalized()
        w = d.cross(u)
        nb = len(mats)
        fr = [0.0] + [0.08 + 0.84 * k / (nb - 2) for k in range(nb - 1)] + [1.0]
        ph = rr.uniform(0, 1)
        jj = [rr.uniform(1 - jit, 1 + jit) for _ in range(sides)]
        verts = []
        for i, f in enumerate(fr):
            t = t0 + (t1 - t0) * f
            c_ = a.lerp(b, t)
            rad = (r0 + (r1 - r0) * f) * (0.74 if i in (0, len(fr) - 1) else 1.0)
            for j in range(sides):
                an = 2 * _m.pi * (j + ph) / sides
                rd = u * _m.cos(an) + w * _m.sin(an)
                if flat_in and rd.x * (1 if a.x > 0 else -1) < -0.3:
                    rd = rd * (1 - flat_in)
                verts.append(c_ + rd * rad * jj[j] * rr.uniform(0.96, 1.04))
        faces, fm = [], []
        nr = len(fr)
        for i in range(nr - 1):
            for j in range(sides):
                j1 = (j + 1) % sides
                faces.append((i * sides + j, i * sides + j1, (i + 1) * sides + j1, (i + 1) * sides + j))
                fm.append(mats[i])
        faces.append(tuple(range(sides))[::-1]); fm.append(mats[0])
        faces.append(tuple((nr - 1) * sides + j for j in range(sides))); fm.append(mats[-1])
        o = mesh(name, verts, faces, fm)
        reclear(o, clear)
        return rigid(o, bone)

    def ring_path(z_of_ang, off_of_ang, n=28, a0=0.0, a1=2 * _m.pi, closed=True):
        out = []
        for k in range(n if closed else n + 1):
            an = a0 + (a1 - a0) * k / n
            d = V((_m.sin(an), -_m.cos(an), 0.0))
            z = z_of_ang(an)
            hit, nrm, _, _ = BODY_BVH.ray_cast(V((0, yc, z)) + d * 0.6, -d)
            if hit is None:
                hit, nrm = V((0, yc, z)) + d * 0.15, d
            nrm = (nrm + d).normalized()
            out.append((hit + nrm * off_of_ang(an), nrm))
        return out

    def front_path(zs, off, xs=None):
        out = []
        for k, z in enumerate(zs):
            x = xs[k] if xs else 0.0
            hit, _, _, _ = BODY_BVH.ray_cast(V((x, -0.6, z)), V((0, 1, 0)))
            out.append(((hit or V((x, yc - 0.1, z))) + V((0, -off, 0)), V((0, -1, 0))))
        return out

    def back_path(zs, off):
        out = []
        for z in zs:
            hit, _, _, _ = BODY_BVH.ray_cast(V((0, 0.6, z)), V((0, -1, 0)))
            out.append(((hit or V((0, yc + 0.1, z))) + V((0, off, 0)), V((0, 1, 0))))
        return out

    def bar(name, path, w, t, mat, bone=None, taper=0.5):
        """A raised bar along path [(point at its crest, outward normal)]: flat crest, sloped flanks, capped ends."""
        n = len(path)
        verts, faces, hints = [], [], []
        for i, (p_, nr) in enumerate(path):
            tg = (path[min(i + 1, n - 1)][0] - path[max(i - 1, 0)][0]).normalized()
            sd = tg.cross(nr).normalized()
            k = 1 - taper * abs(2 * i / (n - 1) - 1) ** 2
            verts += [p_ - sd * (w / 2 * k) - nr * t, p_ - sd * (w * 0.27 * k), p_ + sd * (w * 0.27 * k),
                      p_ + sd * (w / 2 * k) - nr * t]
        for i in range(n - 1):
            ax = (path[i][0] + path[i + 1][0]) / 2 - path[i][1] * (t * 1.6)
            for j in range(3):
                f = (i * 4 + j, i * 4 + j + 1, (i + 1) * 4 + j + 1, (i + 1) * 4 + j)
                faces.append(f)
                hints.append(sum((verts[q] for q in f), V()) / 4 - ax)
        faces.append((0, 1, 2, 3)); hints.append(path[0][0] - path[1][0])
        faces.append(tuple((n - 1) * 4 + j for j in range(4))); hints.append(path[-1][0] - path[-2][0])
        o = mk(name, verts, faces, [mat] * len(faces), hints=hints)
        shade(o, True)  # rounded bone; smooth normals also keep the file small (no split vertices)
        return rigid(o, bone) if bone else skinw(o)

    def spikes(name, spec, bone):
        """spec: [(base centre, direction, base radius, length, material)] -> 4-sided pyramids, rigid on bone."""
        verts, faces, mats, hints = [], [], [], []
        for c_, d, r, L, mt in spec:
            d = d.normalized()
            u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))).normalized()
            w = d.cross(u)
            k = len(verts)
            verts += [c_ + u * r, c_ + w * r, c_ - u * r, c_ - w * r, c_ + d * L]
            for j in range(4):
                f = (k + j, k + (j + 1) % 4, k + 4)
                faces.append(f); mats.append(mt)
                hints.append(sum((verts[q] for q in f), V()) / 3 - (c_ + d * (L * 0.2)))
        o = mk(name, verts, faces, mats, hints=hints)
        shade(o, False)
        return rigid(o, bone)

    def helm_eyes(name, helm, z, dx, sw, sh, ew, eh):
        """Dark sockets with ember eyes on the front of a helm shell (rigid head)."""
        hb = _BVH.FromPolygons([v.co.copy() for v in helm.data.vertices],
                               [tuple(p_.vertices) for p_ in helm.data.polygons])
        ev, ef, em = [], [], []
        for sg in (1, -1):
            hit, _, _, _ = hb.ray_cast(V((sg * dx, -0.6, z)), V((0, 1, 0)))
            c_ = (hit or V((sg * dx, -0.14, z))) + V((0, -0.004, 0))
            for (w, h, dy, mt) in ((sw, sh, 0.0, "shadow"), (ew, eh, -0.003, "ember")):
                k = len(ev)
                ev += [c_ + V((-w / 2, dy, h / 2 - sg * 0.003)), c_ + V((w / 2, dy, h / 2 + sg * 0.003)),
                       c_ + V((w / 2, dy, -h / 2 + sg * 0.003)), c_ + V((-w / 2, dy, -h / 2 - sg * 0.003))]
                ef.append((k + 3, k + 2, k + 1, k))
                em.append(mt)
        return rigid(mesh(name, ev, ef, em, recalc=False), "head"), hb

    def panel(name, a0, a1, z0, hem, mat_of, side, leg, back, off0, bloom, nrow, step=10.0, chain=None, ch=None,
              cw=None, tear=(0,), seed=1, wave=0.005, rad_clear=0.02):
        """As civ's _civ_panel (a hanging panel round the trunk from angle a0 to a1, leg-follow on `side`), but it can
        hang on an existing chain `ch` (weights measured over cw = (top z, bottom z)) so plates ride their cloth."""
        rg = _r.Random(seed)
        cols = max(2, int(round((a1 - a0) / Dg(step))))
        hz = [hem(c / cols) for c in range(cols + 1)]
        tops = []
        for c in range(cols + 1):
            an = a0 + (a1 - a0) * c / cols
            d = V((_m.sin(an), -_m.cos(an), 0))
            h_, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z0)) + d * 0.6, -d)
            tops.append((h_ if h_ is not None else V((0, yc, z0)) + d * 0.15, d))
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c, (h_, d) in enumerate(tops):
                z = z0 + (hz[c] - z0) * t
                q = V((h_.x, h_.y, z)) + d * (off0 + bloom * (z0 - z) + wave * _m.sin(c * 2.3 + r) * t)
                need = off0 + rad_clear * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        reach = {c: nrow - rg.choice(tear) for c in range(cols)}
        o = grid_obj(name, rows, lambda r, c: mat_of(r / nrow, c, cols), keep_face=lambda r, c: r < reach[c])
        if ch is None:
            mid = cols // 2
            zb = sum(hz) / len(hz)
            js = []
            for j in range(4):
                z = z0 + (zb - z0) * j / 3
                rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
                js.append(rows[rr_][mid].copy() if j else V((rows[0][mid].x, rows[0][mid].y, z0)))
            ch = add_chain(chain, js, "hips")
            cw = (z0, zb)
        co = np.array([v.co[:] for v in o.data.vertices])
        hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
        ws = chain_w(co, ch, cw[0], cw[1])
        legw, lsum = legfollow(co, side, z0, leg, back=back)
        rest = (1 - hipw) * (1 - lsum)
        final = {"hips": hipw}
        for k, w in ws.items():
            final[k] = w * rest
        for k, w in legw.items():
            final[k] = w * (1 - hipw)
        set_weights(o, final)
        return o, ch, cw

    el_x, wr_x = abs(float(BV["lowerarm.l"].x)), abs(float(BV["wrist.l"].x))
    kz = float(BV["lowerleg.l"].z)
    hf = faces_in("head_top", "face_upper", "face_lower")
    yface = min(float(P[v][1]) for i in hf for v in BODY_POLYS[i]) if hf else -0.12

    # =================================================================== guardian3: Gravemaul
    g3 = {}

    # ---- head: black bucket helm, crown tines, bone tomb-stone face plate with an ember-eyed slit
    def g3_helm_push(co, s_):
        co.x *= 1.0 + 0.10 * cl(1.0 - abs(co.z - 1.64) / 0.14)
        return co

    helm3 = shell(T + "gravehelm", hf, 0.030, BLK, rigid="head", push=g3_helm_push, smooth=6, clear=0.026)
    planar(helm3, 16)
    shade(helm3, False)
    y0 = yface - 0.034
    W, zb_, zs_, arch = 0.100, 1.535, 1.790, 0.052
    ncol, CV = 10, 5.2
    pv, pf, pm = [], [], []
    for c in range(ncol + 1):
        u = -1 + 2 * c / ncol
        x = u * W
        y = y0 + CV * x * x
        zt = zs_ + arch * _m.sqrt(max(0.0, 1 - u * u))
        pv += [V((x, y, zb_)), V((x, y, zt)), V((x, y + 0.060, zb_)), V((x, y + 0.060, zt))]
    for c in range(ncol):
        a_, b_ = c * 4, (c + 1) * 4
        pf += [(a_, b_, b_ + 1, a_ + 1), (a_ + 1, b_ + 1, b_ + 3, a_ + 3), (a_ + 2, a_ + 3, b_ + 3, b_ + 2),
               (a_, a_ + 2, b_ + 2, b_)]
        pm += [BONE] * 4
    pf += [(0, 1, 3, 2), (ncol * 4, ncol * 4 + 2, ncol * 4 + 3, ncol * 4 + 1)]
    pm += [BONE] * 2
    plate3 = rigid(mesh(T + "graveplate", pv, pf, pm), "head")
    sv, sf, sm_ = [], [], []

    def quad_on_plate(x0, x1, z0_, z1_, dy, mt, seg=1):
        for s in range(seg):
            xa, xb = x0 + (x1 - x0) * s / seg, x0 + (x1 - x0) * (s + 1) / seg
            k = len(sv)
            sv.extend([V((xa, y0 + CV * xa * xa - dy, z1_)), V((xb, y0 + CV * xb * xb - dy, z1_)),
                       V((xb, y0 + CV * xb * xb - dy, z0_)), V((xa, y0 + CV * xa * xa - dy, z0_))])
            sf.append((k + 3, k + 2, k + 1, k)); sm_.append(mt)

    quad_on_plate(-0.080, 0.080, 1.680, 1.728, 0.004, "shadow", seg=8)
    for sg in (1, -1):
        quad_on_plate(sg * 0.036 - 0.020, sg * 0.036 + 0.020, 1.693, 1.715, 0.009, "ember", seg=2)
    for k in range(5):
        xk = -0.044 + 0.022 * k
        quad_on_plate(xk - 0.005, xk + 0.005, 1.560, 1.650, 0.004, "shadow")
    slit3 = rigid(mesh(T + "graveslit", sv, sf, sm_, recalc=False), "head")
    hb3 = _BVH.FromPolygons([v.co.copy() for v in helm3.data.vertices], [tuple(p_.vertices) for p_ in helm3.data.polygons])
    hcx = V((0.0, float(np.mean([FC[i][1] for i in faces_in("head_top")])), 0.0))
    tin = []
    for k in range(7):
        an = Dg(-78 + 26 * k)  # an arc over the back and sides (0 = back)
        d = V((_m.sin(an), _m.cos(an), 0))
        hit, _, _, _ = hb3.ray_cast(hcx + d * 0.062 + V((0, 0, 2.2)), V((0, 0, -1)))
        base = (hit or hcx + d * 0.062 + V((0, 0, 1.80))) - V((0, 0, 0.012))
        tin.append((base, V((d.x * 0.25, d.y * 0.25, 1.0)), 0.017, 0.085 if k % 2 == 0 else 0.062, BLK))
    tines3 = spikes(T + "gravetines", tin, "head")
    g3["head"] = [helm3, plate3, slit3, tines3]

    # ---- neck: bone hulk mantle (black collar, bone humps over the collar bones, spined hump on the back)
    collar3 = shell(T + "hulkcollar", faces_in("neck"),
                    lambda s_: 0.034 + 0.03 * cl((1.60 - P[s_][2]) / 0.08), BLK, smooth=2, clear=0.030)
    fit(collar3, 90, 0.030)
    man3 = [collar3]
    for s_, sg in (("l", 1), ("r", -1)):
        h_ = rock(T + f"hulkhump_{s_}", V((sg * 0.108, yc + 0.012, 1.492)), (0.098, 0.118, 0.066), BONE, sub=2,
                  jit=0.13, keep=lambda d: d.z > -0.45, seed=61 if sg > 0 else 67)
        reclear(h_, 0.032)
        planar(h_, 12)
        man3.append(rigid(shade(h_, False), "chest"))
    hb_ = rock(T + "hulkback", V((0, yc + 0.105, 1.445)), (0.150, 0.070, 0.100), BONE, sub=2, jit=0.12,
               keep=lambda d: d.y > -0.35, seed=71)
    reclear(hb_, 0.032)
    planar(hb_, 12)
    man3.append(rigid(shade(hb_, False), "chest"))
    sp = []
    for k, (x, z, L) in enumerate(((0, 1.50, 0.11), (-0.085, 1.47, 0.08), (0.085, 1.47, 0.08), (0, 1.40, 0.085))):
        sp.append((V((x, yc + 0.178, z)), V((x * 1.5, 0.75, 0.65)), 0.026, L, BONE))
    man3.append(spikes(T + "hulkspines", sp, "chest"))
    g3["neck"] = man3

    # ---- torso: black chest caged in bone ribs, ember bars glowing between them, sternum and spine
    cage = shell(T + "gravecage", faces_in("torso"), 0.030, BLK, smooth=12, clear=0.026)
    fit(cage, 360, 0.026, pl=14)
    tor3 = [cage]
    rib_z = (1.335, 1.262, 1.190, 1.118)
    for k, z0 in enumerate(rib_z):
        for s_, sg in (("l", 1), ("r", -1)):
            zf = lambda an, z0=z0: z0 + 0.034 * _m.sin(abs(an) / 2) ** 2 - 0.02 * _m.cos(an) ** 8
            tor3.append(bar(T + f"rib{k}_{s_}", ring_path(zf, lambda an: 0.056, n=9, a0=sg * Dg(15), a1=sg * Dg(158),
                                                         closed=False), 0.040, 0.022, BONE, taper=0.45))
            if k < 3:
                ze = lambda an, z0=z0: z0 - 0.036 + 0.034 * _m.sin(abs(an) / 2) ** 2
                tor3.append(bar(T + f"emb{k}_{s_}", ring_path(ze, lambda an: 0.036, n=4, a0=sg * Dg(13),
                                                             a1=sg * Dg(74), closed=False), 0.026, 0.008, "ember",
                                taper=0.6))
    tor3.append(bar(T + "sternum", front_path([1.40, 1.33, 1.26, 1.19, 1.12, 1.07], 0.060), 0.056, 0.026, BONE,
                    taper=0.35))
    tor3.append(bar(T + "spine", back_path([1.36, 1.28, 1.20, 1.12, 1.05], 0.056), 0.050, 0.024, BONE, taper=0.3))
    g3["torso"] = tor3

    # ---- shoulders: huge striped bone slabs (rigid upper arm)
    for s_, sg in (("l", 1), ("r", -1)):
        J = BV[f"upperarm.{s_}"]
        cen = J + V((sg * 0.045, 0.0, 0.075))

        def keep(d, sg=sg):
            return sg * d.x > -0.5 and not (d.z < -0.3 and sg * d.x < 0.6)

        def smat(c_, cen=cen, sg=sg):
            q = sg * (c_.x - cen.x)
            return BLK if (0.055 < q < 0.090 or -0.035 < q < -0.005) else BONE

        b_ = rock(T + f"boneslab_{s_}", cen, (0.200, 0.180, 0.178), smat, sub=2, jit=0.10, keep=keep,
                  seed=83 if sg > 0 else 89,
                  cuts=[(cen + V((sg * q, 0, 0)), V((1, 0, 0))) for q in (0.055, 0.090, -0.035, -0.005)])
        reclear(b_, 0.034)
        planar(b_, 13)
        shade(b_, False)
        g3[f"shoulder_{s_}"] = [rigid(b_, f"upperarm.{s_}")]

    # ---- arms: black sleeves, banded bone plates on the upper arm and forearm
    arms3 = shell(T + "bonearms", faces_in("upper_arms", "forearms"), 0.024, BLK, smooth=4, clear=0.022)
    fit(arms3, 420, 0.022, pl=14)
    ar3 = [arms3]
    for s_, sg in (("l", 1), ("r", -1)):
        ua, a, b = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        ar3.append(axis_rock(T + f"biceplate_{s_}", ua, a, 0.50, 0.90, 0.098, 0.090, [BONE, BONE, BLK, BONE, BONE],
                             f"upperarm.{s_}", 31 if sg > 0 else 37))
        ar3.append(axis_rock(T + f"foreplate_{s_}", a, b, 0.10, 0.80, 0.098, 0.116,
                             [BONE, BONE, BLK, BONE, BLK, BONE], f"lowerarm.{s_}", 41 if sg > 0 else 43))
    g3["arms"] = ar3

    # ---- legs: black legs, ash grave wraps under the knee, bone knees, banded bone shin cuffs
    def leg_off(s_):
        x, y, z = P[s_]
        inner = max(0.0, -NRM[s_][0] * (1 if x > 0 else -1))
        return 0.026 + 0.012 * (1 - inner) * cl((z - 0.20) / 0.2)

    legs3 = shell(T + "gravelegs", faces_in("legs"), leg_off, BLK, smooth=5, clear=0.024)
    b_ = _bm.new(); b_.from_mesh(legs3.data)  # a level bottom edge, inside the shin cuffs
    zl = max(v.co.z for v in b_.verts if v.is_boundary and v.co.z < 0.40)
    _bm.ops.bisect_plane(b_, geom=b_.verts[:] + b_.edges[:] + b_.faces[:], dist=1e-5, plane_co=V((0, 0, zl)),
                         plane_no=V((0, 0, 1)), clear_inner=True)
    b_.to_mesh(legs3.data); b_.free()
    log(f"tg gravelegs bottom cut at z {zl:.3f}")
    fit(legs3, 460, 0.024, pl=14)
    lg3 = [legs3]
    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        ax = (b - a).normalized()
        for k, t in enumerate((0.22, 0.36)):
            tilt = V((0.0, 0.42 if k % 2 == 0 else -0.42, 0.0))
            pts = ring_limb(a.lerp(b, t), ax + tilt, n=10, r_max=0.2)
            lg3.append(ribbon(T + f"wrap{k}_{s_}", pts, 0.050, 0.040, "cloth_ash", closed=True))
        kx = float(a.x)
        hit, _, _, _ = BODY_BVH.ray_cast(V((kx, -0.6, kz - 0.01)), V((0, 1, 0)))
        k_ = rock(T + f"boneknee_{s_}", hit + V((0, -0.018, 0.0)), (0.088, 0.058, 0.090), BONE, sub=1, jit=0.14,
                  keep=lambda d: d.y < 0.4, seed=5 if sg > 0 else 9)
        reclear(k_, 0.036)
        lg3.append(rigid(shade(k_, False), f"lowerleg.{s_}"))
        # a banded bone cuff round the lower shin, over the top edge of the foot
        lg3.append(axis_rock(T + f"shincuff_{s_}", a, b, 0.46, 0.955, 0.102, 0.110, [BONE, BONE, BLK, BONE],
                             f"lowerleg.{s_}", 51 if sg > 0 else 53, sides=8, flat_in=0.25, clear=0.040))
    g3["legs"] = lg3

    # ---- feet: huge bone feet
    def bigfoot(co, s_):
        f = BV["foot.l" if co.x > 0 else "foot.r"]
        co.x = f.x + (co.x - f.x) * 1.22
        co.y = f.y + (co.y - f.y) * 1.14
        return co

    feet3 = shell(T + "bonefeet", faces_in("feet"), lambda s_: 0.004 if NRM[s_][2] < -0.6 else 0.030, BONE,
                  push=bigfoot, smooth=1, clear=0.004)
    b_ = _bm.new(); b_.from_mesh(feet3.data)  # a clean level top edge (the body's region border is ragged)
    zc = min(v.co.z for v in b_.verts if v.is_boundary and v.co.z > 0.10)
    _bm.ops.bisect_plane(b_, geom=b_.verts[:] + b_.edges[:] + b_.faces[:], dist=1e-5, plane_co=V((0, 0, zc)),
                         plane_no=V((0, 0, 1)), clear_outer=True)
    b_.to_mesh(feet3.data); b_.free()
    log(f"tg bonefeet top cut at z {zc:.3f}")
    fit(feet3, 300, 0.004, pl=10)
    g3["feet"] = [feet3]

    # ---- skirt: charcoal kilt in 6 columns, bone blade tassets riding the same chains, a black belt
    Z0 = 1.00
    kspec = [("fl", -2, 66, "l", 0.85, False, 0.0, [(5, 33, 0.56), (36, 63, 0.60)]),
             ("fr", -66, 2, "r", 0.85, False, 0.004, [(-33, -5, 0.57), (-63, -36, 0.61)]),
             ("sl", 56, 124, "l", 0.55, False, 0.008, [(70, 110, 0.63)]),
             ("sr", -124, -56, "r", 0.55, False, 0.008, [(-110, -70, 0.62)]),
             ("bl", 114, 186, "l", 0.6, True, 0.0, [(124, 152, 0.60), (156, 181, 0.57)]),
             ("br", -186, -114, "r", 0.6, True, 0.004, [(-152, -124, 0.61), (-178, -155, 0.58)])]
    sk3 = []
    for k, (tg, a0, a1, side, lgs, bk, dz, tass) in enumerate(kspec):
        o, ch, cw = panel(T + f"kilt_{tg}", Dg(a0), Dg(a1), Z0, lambda u, k=k: 0.66 + 0.02 * ((k * 3) % 2),
                          lambda t, c, n: "robe_charcoal", side, lgs, bk, 0.026 + dz, 0.13, 5, step=13.0,
                          chain=f"cloth_tg_kilt_{tg}", tear=(0, 0, 1), seed=k)
        sk3.append(shade(o, True))
        for j, (b0, b1, hz) in enumerate(tass):
            o2, _, _ = panel(T + f"tasset_{tg}{j}", Dg(b0), Dg(b1), Z0 - 0.005,
                             lambda u, hz=hz: hz + 0.13 * abs(u - 0.5) * 2, lambda t, c, n: BONE, side, lgs, bk,
                             0.050 + dz, 0.13, 3, step=14.0, ch=ch, cw=cw, seed=k * 7 + j, wave=0.0)
            sk3.append(shade(o2, False))
    sk3.append(ribbon(T + "kiltbelt", ring_trunk(lambda an: Z0 + 0.006, 20), 0.060, 0.060, BLK, closed=True))
    g3["skirt"] = sk3

    # =================================================================== guardian4: Keeper of the Grave Gate
    g4 = {}

    # ---- head: tall black widow helm, bone crown, ember eyes
    def g4_helm_push(co, s_):
        up = cl((co.z - 1.68) / 0.13)
        co.z += 0.085 * up ** 1.4
        co.x *= 1.0 - 0.22 * up
        co.y = hcx.y + (co.y - hcx.y) * (1.0 - 0.18 * up)
        return co

    helm4 = shell(T + "widowhelm", hf, 0.024, BLK, rigid="head", push=g4_helm_push, smooth=6, clear=0.022)
    planar(helm4, 13)
    shade(helm4, False)
    eyes4, hb4 = helm_eyes(T + "widoweyes", helm4, 1.698, 0.031, 0.036, 0.020, 0.022, 0.008)
    cr = []
    for k in range(8):
        an = Dg(22.5 + 45 * k)
        d = V((_m.sin(an), _m.cos(an), 0))
        hit, _, _, _ = hb4.ray_cast(hcx + d * 0.5 + V((0, 0, 1.815)), -d)
        base = (hit or hcx + d * 0.08 + V((0, 0, 1.815))) - d * 0.006
        cr.append((base, V((d.x * 0.35, d.y * 0.35, 1.0)), 0.014, 0.085 if k % 2 == 0 else 0.060, BONE))
    crown4 = spikes(T + "widowcrown", cr, "head")
    g4["head"] = [helm4, eyes4, crown4]

    # ---- neck: the veil, from under the crown down the back (head -> chest chain)
    ncv, zrows = 10, [1.805, 1.745, 1.685, 1.625, 1.56, 1.48, 1.38, 1.24, 1.08, 0.92, 0.76, 0.60, 0.46, 0.36]
    rgv = _r.Random(44)
    hemj = [rgv.uniform(-0.05, 0.05) + (0.05 if c % 2 else -0.03) for c in range(ncv + 1)]

    def half_w(z):
        return float(np.interp(z, [0.36, 1.0, 1.46, 1.56], [0.235, 0.185, 0.165, 0.125]))

    ymax = [-9.0] * (ncv + 1)
    vrows = []
    for r, z in enumerate(zrows):
        row = []
        for c in range(ncv + 1):
            u = -1 + 2 * c / ncv
            if z > 1.60:
                an = u * Dg(104)
                d = V((_m.sin(an), _m.cos(an), 0))
                hit, _, _, _ = hb4.ray_cast(hcx + d * 0.5 + V((0, 0, z)), -d)
                q = (hit or hcx + d * 0.10 + V((0, 0, z))) + d * (0.014 + 0.012 * (1.805 - z) / 0.18)
            else:
                t = (1.56 - z) / 1.2
                zz = z + (hemj[c] * t if z < 1.0 else 0.0)
                x = u * half_w(z)
                hit, _, _, _ = BODY_BVH.ray_cast(V((x * 0.85, 0.6, z)), V((0, -1, 0)))
                yb = (hit.y if hit is not None else yc + 0.02) + 0.040
                ymax[c] = max(ymax[c] - 0.012, yb)
                q = V((x, ymax[c] + 0.05 * t ** 1.3 - 0.035 * u * u + 0.008 * _m.sin(c * 1.9 + r), zz))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < 0.040:
                    q = loc + nrm * 0.040
            row.append(q)
        vrows.append(row)
    nrv = len(zrows) - 1
    vtear = {c: nrv - rgv.choice((0, 0, 1)) for c in range(ncv)}
    veil = grid_obj(T + "widowveil", vrows, lambda r, c: "cloth_soot", keep_face=lambda r, c: r < vtear[c])
    shade(veil, True)
    mid = ncv // 2
    vj = [vrows[r][mid].copy() for r in (4, 7, 9, 11, 13)]
    vch = add_chain("cloth_tg_veil", vj, "chest")
    co = np.array([v.co[:] for v in veil.data.vertices])
    headw = np.clip((co[:, 2] - 1.57) / 0.06, 0, 1)
    chestw = (1 - headw) * np.clip((co[:, 2] - 1.30) / 0.26, 0.0, 1) * 0.75
    hipw = (1 - headw) * 0.30 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1)
    rest = 1 - headw - chestw - hipw
    final = {"head": headw, "chest": chestw, "hips": hipw}
    for k, w in chain_w(co, vch, 1.56, 0.40).items():
        final[k] = w * rest
    set_weights(veil, final)
    g4["neck"] = [veil]

    # ---- torso: fitted black bodice with a high collar, bone boning, blood-red lacing
    bod = shell(T + "widowbodice", faces_in("torso", "neck"),
                lambda s_: 0.022 + 0.010 * cl((P[s_][2] - 1.50) / 0.06), BLK, smooth=6, clear=0.020)
    fit(bod, 440, 0.020, pl=12)
    tor4 = [bod]
    for k, z0 in enumerate((1.345, 1.285, 1.225, 1.165, 1.105)):
        for s_, sg in (("l", 1), ("r", -1)):
            zf = lambda an, z0=z0: z0 + 0.050 * _m.sin(abs(an)) ** 1.5
            tor4.append(bar(T + f"bone{k}_{s_}", ring_path(zf, lambda an: 0.031, n=5, a0=sg * Dg(9), a1=sg * Dg(80),
                                                          closed=False), 0.020, 0.009, BONE, taper=0.6))
    lz = [1.375 - 0.034 * k for k in range(10)]
    tor4.append(bar(T + "lacing", front_path(lz, 0.032, xs=[0.013 if k % 2 else -0.013 for k in range(10)]),
                    0.011, 0.006, RED, taper=0.0))
    tor4.append(bar(T + "lacing2", front_path(lz, 0.032, xs=[-0.013 if k % 2 else 0.013 for k in range(10)]),
                    0.011, 0.006, RED, taper=0.0))
    g4["torso"] = tor4

    # ---- shoulders: small black spaulders with a bone spike
    for s_, sg in (("l", 1), ("r", -1)):
        J = BV[f"upperarm.{s_}"]
        cen = J + V((sg * 0.022, 0.0, 0.020))
        sp_ = rock(T + f"widowspaulder_{s_}", cen, (0.092, 0.082, 0.072), BLK, sub=2, jit=0.05,
                   keep=lambda d, sg=sg: d.z > -0.25 and sg * d.x > -0.75, seed=101)
        reclear(sp_, 0.026)
        planar(sp_, 14)
        shade(sp_, False)
        rigid(sp_, f"upperarm.{s_}")
        spk = spikes(T + f"widowspike_{s_}", [(cen + V((-sg * 0.01, 0, 0.055)), V((-sg * 0.45, 0, 1.0)), 0.022, 0.10,
                                               BONE)], f"upperarm.{s_}")
        g4[f"shoulder_{s_}"] = [sp_, spk]

    # ---- arms: navy sleeves into long flared black gauntlets, bone bands
    cuff = el_x - 0.075

    def arm4_off(s_):
        ax_ = abs(P[s_][0])
        return 0.022 + (0.016 * cl(1 - (ax_ - cuff) / 0.05) if ax_ > cuff else 0.0)

    arms4 = shell(T + "widowarms", faces_in("upper_arms", "forearms"), arm4_off,
                  lambda fi: BLK if abs(FC[fi][0]) > cuff else "cloth_navy", smooth=2, clear=0.020)
    planar(arms4, 10)
    reclear(arms4, 0.020)
    shade(arms4, True)
    if tri_count(arms4) > 700:
        decimate(arms4, 640)
        reclear(arms4, 0.020)
    ar4 = [arms4]
    for s_, sg in (("l", 1), ("r", -1)):
        a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        for k, t in enumerate((0.30, 0.88)):
            pts = ring_limb(a.lerp(b, t), b - a, n=8, r_max=0.15)
            ar4.append(ribbon(T + f"armband{k}_{s_}", pts, 0.024, 0.030, BONE, closed=True))
    g4["arms"] = ar4

    # ---- legs: black greaves (mostly under the gown)
    legs4 = shell(T + "widowgreaves", faces_in("legs"), 0.022, BLK, smooth=3, clear=0.020)
    fit(legs4, 420, 0.020, pl=12)
    g4["legs"] = [legs4]

    # ---- feet: pointed black sabatons
    def pointed(co, s_):
        f = BV["foot.l" if co.x > 0 else "foot.r"]
        t = cl((-0.045 - co.y) / 0.07)
        co.y -= 0.060 * t * t
        co.x = f.x + (co.x - f.x) * (1 - 0.55 * t * t)
        return co

    feet4 = shell(T + "widowsabatons", faces_in("feet"), lambda s_: 0.004 if NRM[s_][2] < -0.6 else 0.018, BLK,
                  push=pointed, smooth=1, clear=0.004)
    fit(feet4, 300, 0.004, pl=10)
    g4["feet"] = [feet4]

    # ---- skirt: long navy gown in 6 columns + a blood-red lining strip in the front slit, red hem and sash
    hem4 = 0.075
    gmat = lambda t, c, n: RED if t > 0.9 else "cloth_navy"
    gspec = [("fl", 5, 66, "l", 0.85, False, 0.0), ("fr", -66, -5, "r", 0.85, False, 0.004),
             ("sl", 56, 124, "l", 0.55, False, 0.008), ("sr", -124, -56, "r", 0.55, False, 0.008),
             ("bl", 114, 186, "l", 0.6, True, 0.0), ("br", -186, -114, "r", 0.6, True, 0.004)]
    sk4 = []
    for k, (tg, a0, a1, side, lgs, bk, dz) in enumerate(gspec):
        o, _, _ = panel(T + f"gown_{tg}", Dg(a0), Dg(a1), Z0, lambda u, k=k: hem4 + 0.012 * (k % 2),
                        gmat, side, lgs, bk, 0.026 + dz, 0.075, 10, step=12.0, chain=f"cloth_tg_gown_{tg}", seed=k)
        sk4.append(shade(o, True))
    o, _, _ = panel(T + "gown_slit", Dg(-11), Dg(11), Z0 - 0.03, lambda u: hem4 + 0.03, lambda t, c, n: RED, "lr",
                    0.85, False, 0.016, 0.060, 8, step=11.0, chain="cloth_tg_gown_slit", seed=9, wave=0.0)
    sk4.append(shade(o, True))
    sk4.append(ribbon(T + "gownsash", ring_trunk(lambda an: Z0 + 0.010 - 0.02 * _m.cos(an) ** 4, 20), 0.040, 0.036,
                      RED, closed=True))
    g4["skirt"] = sk4

    # =================================================================== register
    def reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
        for o in objs:
            o.data.update()
        PIECES.append((fname, slot, layer, [o.name for o in objs], hides, extra or {}))
        if fitted:
            globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
        n_ = sum(tri_count(o) for o in objs)
        log(f"tg {fname}: {n_} tris")
        return n_

    HEAD = ["head_top", "face_upper", "face_lower"]
    t3 = 0
    t3 += reg("head_tg_gravehelm", "head", "armour", g3["head"], HEAD, {"hides_slots": ["hair", "face"]}, [helm3])
    t3 += reg("neck_tg_hulkmantle", "neck", "armour", g3["neck"], ["neck"], None, [collar3])
    t3 += reg("torso_tg_gravecage", "torso", "armour", g3["torso"], ["torso"], None, [cage])
    t3 += reg("shoulder_l_tg_boneslab", "shoulder_l", "armour", g3["shoulder_l"], [])
    t3 += reg("shoulder_r_tg_boneslab", "shoulder_r", "armour", g3["shoulder_r"], [])
    t3 += reg("arms_tg_boneplates", "arms", "armour", g3["arms"], ["upper_arms", "forearms"], None, [arms3])
    t3 += reg("legs_tg_gravewraps", "legs", "armour", g3["legs"], ["legs"], None, [legs3])
    t3 += reg("feet_tg_bonefeet", "feet", "armour", g3["feet"], ["feet"], None, [feet3])
    t3 += reg("skirt_tg_bonetassets", "skirt", "armour", g3["skirt"], [])
    t4 = 0
    t4 += reg("head_tg_widowhelm", "head", "armour", g4["head"], HEAD, {"hides_slots": ["hair", "face"]}, [helm4])
    t4 += reg("neck_tg_widowveil", "neck", "cloak", g4["neck"], [])
    t4 += reg("torso_tg_widowbodice", "torso", "armour", g4["torso"], ["torso", "neck"], None, [bod])
    t4 += reg("shoulder_l_tg_widowspaulder", "shoulder_l", "armour", g4["shoulder_l"], [])
    t4 += reg("shoulder_r_tg_widowspaulder", "shoulder_r", "armour", g4["shoulder_r"], [])
    t4 += reg("arms_tg_widowgauntlets", "arms", "armour", g4["arms"], ["upper_arms", "forearms"], None, [arms4])
    t4 += reg("legs_tg_widowgreaves", "legs", "armour", g4["legs"], ["legs"], None, [legs4])
    t4 += reg("feet_tg_widowsabatons", "feet", "armour", g4["feet"], ["feet"], None, [feet4])
    t4 += reg("skirt_tg_widowgown", "skirt", "cloak", g4["skirt"], [])
    log(f"tg totals (new pieces only): guardian3 {t3} tris, guardian4 {t4} tris")

    OUTFITS["guardian3"] = {
        "pieces": ["head_tg_gravehelm", "neck_tg_hulkmantle", "torso_tg_gravecage", "shoulder_l_tg_boneslab",
                   "shoulder_r_tg_boneslab", "arms_tg_boneplates", "hands_guardian5_gloves", "legs_tg_gravewraps",
                   "feet_tg_bonefeet", "skirt_tg_bonetassets"],
        "default_build": {"bulk": 1.4, "heavy": 1.2, "broad": 1.4, "thick_arms": 1.3},
        "scale": 1.2}
    OUTFITS["guardian4"] = {
        "pieces": ["head_tg_widowhelm", "neck_tg_widowveil", "torso_tg_widowbodice", "shoulder_l_tg_widowspaulder",
                   "shoulder_r_tg_widowspaulder", "arms_tg_widowgauntlets", "hands_guardian5_gloves",
                   "legs_tg_widowgreaves", "feet_tg_widowsabatons", "skirt_tg_widowgown"],
        "default_build": {"lean": 0.9, "narrow_waist": 0.8},
        "scale": 1.18}


_tg_build()
