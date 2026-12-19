"""Outfit set `jamsheed`, the roaming boss "RPG Slayer" (docs/art-to-3d/inputs4/char_jamsheed_apose2.jpg,
inputs3/char_jamsheed_apose.jpg). Exec'd inside make_modular.py's globals. Weapon-free.

The art: a huge bald brute with pale bone-grey skin and a stern face (a blood-red scar over the left brow, after the
scratches in the second sheet); a huge black shaggy fur mantle over both shoulders down to mid-back; a bare pale chest crossed by black straps
with a round spiral disc on the left chest; stacked black belts and a sash at the waist; baggy black torn trousers, a
long ragged torn tail on his right side to the shin, a dark panel in front; grey bandage wraps on the forearms and
fingerless hands and on the shins; dark bands round the biceps; sandals. The owner's additions: a heavy torn cloak
from under the mantle to the calves, layered dark plates (tassets over the belts, a bracer on each forearm), blood-red
accents (strap linings, disc spiral, sash ends, cloak hem, the brow scar).

Pieces (all objects prefixed jamsheed_):
  head_jamsheed_skull        underclothes  pale bald skull + face (eyes, stern brows, nose, mouth, red scar)   
  neck_jamsheed_mantle       cloak         pale neck, standing fur ruff + two-layer shaggy black fur mantle over the
                                           shoulders and upper chest, heavy torn cloak (2 halves)
  torso_jamsheed_chest       underclothes  pale chest, crossed straps with red lining, spiral disc
  arms_jamsheed_wraps        underclothes  pale upper arms, bicep bands, grey forearm wraps + bindings, plate bracers
  hands_jamsheed_wraps       underclothes  pale hands, fingerless grey wraps
  legs_jamsheed_trousers     underclothes  baggy torn black trousers gathered over grey shin wraps
  feet_jamsheed_sandals      underclothes  pale feet, dark soles and straps
  skirt_jamsheed_belts       cloak         sash, three stacked belts + buckles, layered tassets, front panel (2 columns),
                                           the long torn tail on the right, red sash ends (chains)
"""


def _jamsheed_build():
    import math
    import random

    import bmesh
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    T = "jamsheed_"
    rng = random.Random(4407)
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

    mat("skin_ash", "#D3D5D9")       # NEW: his bone-pale skin (near-white band, cooler than bone_ivory)
    mat("blood_red", "#A3201A")      # NEW: the brighter blood accent (sash ends, disc spiral, scar, linings)
    mat("blood_dark", "#7A1A14")     # the sash band, the cloak hem
    mat("eyes", "#1A1A22")           # eyes, brows, mouth (as face_hair)
    mat("iron_black", "#1D1E23")     # belts' plates rims, lame rims
    mat("iron_pyre", "#414856")      # the dark plates (tassets, bracers)
    mat("iron_grey", "#8E949E")      # buckles
    mat("robe_charcoal", "#3B4050")  # trousers, fur highlights
    mat("stone_grey", "#868991")     # bandage wraps (mid grey band); batch 8: the moustache, light streaks in the beard
    mat("iron_dark", "#666D7A")      # the beard's dark grey (existing material)
    mat("bone_ivory", "#E8E0CA")     # teeth (existing material)

    cl = lambda x: float(np.clip(x, 0.0, 1.0))
    yc = float(BV["spine"].y)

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

    def recalc(o):
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces[:])
        bm_.to_mesh(o.data); bm_.free()

    def orient(vs, f, hint):
        n = V()
        for k in range(len(f)):
            p_, q = vs[f[k]], vs[f[(k + 1) % len(f)]]
            n += V(((p_.y - q.y) * (p_.z + q.z), (p_.z - q.z) * (p_.x + q.x), (p_.x - q.x) * (p_.y + q.y)))
        return tuple(f) if n.dot(hint) >= 0 else tuple(reversed(f))

    def interp(tab, a):
        for (a0, z0), (a1, z1) in zip(tab, tab[1:]):
            if a0 <= a <= a1:
                return z0 + (z1 - z0) * (a - a0) / (a1 - a0)
        return tab[-1][1]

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
        u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))).normalized()
        v = d.cross(u)
        c_ = a + (b - a) * t
        r = u * math.cos(ang) + v * math.sin(ang)
        loc, _, _, _ = BODY_BVH.ray_cast(c_ + r * 0.12, -r)
        return (loc if loc is not None else c_ + r * 0.04), r

    def ring(name, a, b, t, width, off, m, n=12):
        return strip(name, [limb_pt(a, b, t, 2 * math.pi * k / n) for k in range(n)], width, off, m, closed=True)

    def helix(name, a, b, t0, t1, turns, width, off, m, n=None, ph=0.0):
        n = n or max(12, int(abs(turns) * 12))
        path = [limb_pt(a, b, t0 + (t1 - t0) * k / n, ph + 2 * math.pi * turns * k / n) for k in range(n + 1)]
        return strip(name, path, width, off, m)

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
        recalc(o)
        return rigid(o, bone)

    def box(name, c_, hx, hy_, hz, m, bone):
        vs = [c_ + V((sx * hx, sy * hy_, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        o = mk(name, vs, fs, [m] * 6)
        recalc(o)
        return rigid(o, bone)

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

    def leg_w(co, side, z0, fmax, z_full=0.70):
        """Leg-follow (as bandit.leg_follow): weight on one leg growing from z0 to fmax at mid-thigh, shared with the
        lowerleg below the knee."""
        w = fmax * np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
        low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
        return {f"upperleg.{side}": w - low, f"lowerleg.{side}": low}, w

    HC = V((0.0, float(BV["hips"].y), 0.0))

    # ------------------------------------------------------------ head: a pale bald skull with a stern face
    # A finer grid than the body's (as face_hair's face + thrall's skull): horizontal rings of rays out from the head's
    # vertical axis from the neck up to the brow, then rings of rays from the head's centre over the crown, closed by a
    # pole. The eyes are faces of the grid; brows, nose, mouth and the red scar are a features mesh on top.
    HV = np.array([P[i] for i in range(len(P)) if P[i][2] > 1.66 and abs(P[i][0]) < 0.12])
    HY = float((HV[:, 1].min() + HV[:, 1].max()) / 2)
    TH = [0, 7, 16, 25, 33, 46, 64, 82, 100, 125, 152, 180, -152, -125, -100, -82, -64, -46, -33, -25, -16, -7]
    ZR = [1.530, 1.552, 1.575, 1.600, 1.630, 1.660, 1.682, 1.696, 1.712, 1.726, 1.742]
    SEL = [40, 55, 70, 82]
    EYE_COLS = (7, 16, 25, 33)
    EYE_Z = {(7, 7): 1.700, (8, 7): 1.705, (9, 7): 1.709, (7, 16): 1.695, (9, 16): 1.722, (7, 25): 1.695,
             (9, 25): 1.724, (7, 33): 1.704, (8, 33): 1.710, (9, 33): 1.716}

    def head_off(r, a):
        if r >= len(ZR):
            return 0.006
        z = ZR[r]
        o = 0.006 if z < 1.58 else 0.007
        if r == 10 and a <= 46:
            o += 0.013 if a >= 7 else 0.009          # a heavy, overhanging brow ridge
        if r == 9 and a <= 33:
            o += 0.005
        if r in (7, 8) and 7 <= a <= 33:
            o -= 0.002                               # deep-set eyes
        if r in (7, 8, 9) and a == 0:
            o += 0.003                               # nose bridge
        if r in (5, 6) and a == 46:
            o += 0.002                               # cheekbones
        if r == 1 and a == 0:
            o += 0.004                               # chin
        return o

    def hit_in(o_, d):
        loc, nrm, _, _ = BODY_BVH.ray_cast(o_ + d * 0.35, -d, 0.5)
        if loc is None:
            loc, _, _, _ = BODY_BVH.find_nearest(o_ + d * 0.08)
            nrm = d
        return loc, nrm.normalized()

    # batch 9: the portrait's broad, heavy head: the body's long narrow head is widened (most at the jaw and cheekbones,
    # less over the dome) and deepened a little; unchanged at the neck ring
    WX = [(1.540, 1.0), (1.575, 1.30), (1.605, 1.40), (1.640, 1.36), (1.675, 1.34), (1.710, 1.25), (1.760, 1.22),
          (1.850, 1.20)]
    WY = [(1.540, 1.0), (1.580, 1.06), (1.700, 1.07), (1.850, 1.08)]

    def widen(v):
        return V((v.x * interp(WX, v.z), HY + (v.y - HY) * interp(WY, v.z), v.z))

    def skull():
        nc = len(TH)
        verts, wts = [], []
        for r, z in enumerate(ZR):
            for th in TH:
                t = math.radians(th)
                zz = EYE_Z.get((r, abs(th)), z)
                loc, nrm = hit_in(V((0.0, HY, zz)), V((math.sin(t), -math.cos(t), 0.0)))
                verts.append(loc + nrm * head_off(r, abs(th)))
        for k, el in enumerate(SEL):
            e = math.radians(el)
            for th in TH:
                t = math.radians(th)
                d = V((math.cos(e) * math.sin(t), -math.cos(e) * math.cos(t), math.sin(e)))
                loc, nrm = hit_in(V((0.0, HY, 1.70)), d)
                verts.append(loc + nrm * 0.006)
        loc, nrm = hit_in(V((0.0, HY, 1.70)), V((0, 0, 1)))
        verts.append(loc + nrm * 0.006)
        pole = len(verts) - 1
        for i, v in enumerate(verts):
            lc, nr, _, _ = BODY_BVH.find_nearest(v)
            if (v - lc).dot(nr) < 0.004:
                verts[i] = lc + nr * 0.004
        verts = [widen(v) for v in verts]
        ctr = V((0.0, HY, 1.66))
        nr_ = len(ZR) + len(SEL)
        fs, ms = [], []
        for r in range(nr_ - 1):
            for c in range(nc):
                c1 = (c + 1) % nc
                f = (r * nc + c, r * nc + c1, (r + 1) * nc + c1, (r + 1) * nc + c)
                cen = sum((verts[i] for i in f), V()) / 4
                fs.append(orient(verts, f, V((cen.x, cen.y - ctr.y, cen.z - ctr.z if r >= len(ZR) - 1 else 0))))
                a0, a1 = abs(TH[c]), abs(TH[c1])
                eye = r == 7 and a0 in EYE_COLS and a1 in EYE_COLS and TH[c] * TH[c1] > 0
                # batch 8: the jaw, chin and cheeks under the beard are beard-coloured skin, so no pale chin shows
                # through when the head bows (the beard is rigid to the head, the jaw rings blend to the neck)
                am = max(a0, a1)
                bd = (r <= 2 and am <= 125) or (r == 3 and 64 <= am <= 110)
                ms.append("eyes" if eye else ("iron_dark" if bd else "skin_ash"))
        top = (nr_ - 1) * nc
        for c in range(nc):
            f = (top + c, top + (c + 1) % nc, pole)
            fs.append(orient(verts, f, verts[pole] - ctr))
            ms.append("skin_ash")
        o = mk(T + "head", verts, fs, ms)
        # the neck rings follow the body's own weights, blending to rigid head at the jaw
        g_head = o.vertex_groups["head"]
        for vi, v in enumerate(o.data.vertices):
            s = cl((v.co.z - 1.552) / 0.048)
            if s >= 1.0:
                g_head.add([vi], 1.0, "REPLACE")
                continue
            w = body_weights(v.co)
            w = w / max(float(w.sum()), 1e-6) * (1 - s)
            w[gi["head"]] += s
            for j in np.nonzero(w > 2e-3)[0]:
                o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
        for p_ in o.data.polygons:
            p_.use_smooth = True
        return o

    head = skull()
    bm_ = bmesh.new(); bm_.from_mesh(head.data)
    gbvh = BVHTree.FromBMesh(bm_); bm_.free()

    def on(x, z, out=0.003):  # x in the narrow head's terms: the features widen with the head
        x *= 1.25
        loc, nrm, _, _ = gbvh.ray_cast(V((x, -0.5, z)), V((0, 1, 0)))
        if loc is None:
            loc, nrm = V((x, HY - 0.09, z)), V((0, -1, 0))
        if nrm.y > 0:
            nrm = -nrm
        return loc + nrm * out

    fv, ff, fm = [], [], []

    def fmesh(pts, polys, m, hints=None):
        i0 = len(fv)
        fv.extend(pts)
        for n_, pl in enumerate(polys):
            h = hints[n_] if hints else V((0, -1, 0))
            ff.append(orient(fv, tuple(i0 + k for k in pl), h))
            fm.append(m)

    # batch 8: the face after the portrait (art/portrait_jamsheed.webp), big and dark enough to read from ~6 m: a heavy
    # dark brow bar over each eye, a big wedge nose, a wide grin (dark lips round a band of teeth), a grey moustache,
    # three red tally slashes on the forehead, and a full grey beard (below) from the sideburns to the upper chest.
    for sx in (1, -1):
        # heavy brows: thick bars slanting down to the nose, standing proud of the brow ridge
        brow = [(0.004, 1.716), (0.028, 1.727), (0.052, 1.736), (0.055, 1.749), (0.030, 1.746), (0.004, 1.736)]
        fmesh([on(sx * x, z, 0.007) for x, z in brow], [(0, 1, 4, 5), (1, 2, 3, 4)], "eyes")
        # a dark socket under each brow so the eyes read as deep-set, not painted on
        sock = [(0.012, 1.716), (0.030, 1.722), (0.048, 1.727), (0.047, 1.706), (0.031, 1.701), (0.016, 1.704)]
        fmesh([on(sx * x, z, 0.0035) for x, z in sock], [range(6)], "eyes")
        # a pale slit of eye in each socket, squinting under the brow
        slit = [(0.018, 1.7075), (0.032, 1.7125), (0.045, 1.7150), (0.043, 1.7095), (0.031, 1.7055)]
        fmesh([on(sx * x, z, 0.0060) for x, z in slit], [range(5)], "bone_ivory")
    # the grin: dark lips curving up at the corners round a band of teeth
    GRIN = [(0, 1, 7), (1, 2, 6, 7), (2, 3, 5, 6), (3, 4, 5)]
    lips = [(-0.050, 1.620), (-0.026, 1.606), (0.0, 1.602), (0.026, 1.606), (0.050, 1.620),
            (0.030, 1.580), (0.0, 1.572), (-0.030, 1.580)]
    fmesh([on(x, z, 0.0050) for x, z in lips], GRIN, "eyes")
    teeth = [(-0.041, 1.6135), (-0.022, 1.6030), (0.0, 1.5995), (0.022, 1.6030), (0.041, 1.6135),
             (0.026, 1.5860), (0.0, 1.5785), (-0.026, 1.5860)]
    fmesh([on(x, z, 0.0075) for x, z in teeth], GRIN, "bone_ivory")
    # nose: a big wedge from the brow
    B_ = on(0.0, 1.712, -0.001)
    T_ = on(0.0, 1.636, 0.0) + V((0, -0.026, -0.004))
    L_, R_ = on(0.026, 1.628, -0.002), on(-0.026, 1.628, -0.002)
    fmesh([B_, T_, L_, R_], [(0, 2, 1), (0, 1, 3), (1, 2, 3)], "skin_ash",
          [V((1, -1, 0)), V((-1, -1, 0)), V((0, 0, -1))])
    for sx in (1, -1):  # moustache: from under the nose out over the top lip, down past the grin's corners
        mo = [(0.002, 1.632), (0.026, 1.630), (0.050, 1.624), (0.062, 1.594), (0.052, 1.611), (0.026, 1.614),
              (0.002, 1.610)]
        fmesh([on(sx * x, z, 0.0110) for x, z in mo], [(0, 1, 5, 6), (1, 2, 4, 5), (2, 3, 4)], "iron_dark")
    # three blood-red tally slashes on the forehead, over his left brow (the portrait's claw marks)
    for k in range(3):
        x0, z0 = 0.004 + 0.017 * k, 1.797 - 0.004 * k
        sc = [(x0, z0), (x0 + 0.007, z0 - 0.016), (x0 + 0.014, z0 - 0.032)]
        w_ = 0.0040
        fmesh([on(x - w_ * (1 - abs(j - 1) * 0.6), z, 0.004) for j, (x, z) in enumerate(sc)] +
              [on(x + w_ * (1 - abs(j - 1) * 0.6), z, 0.004) for j, (x, z) in enumerate(sc)][::-1],
              [range(6)], "blood_red")
    for sx in (1, -1):  # ears: a wedge each side, standing off the skull
        def side(y, z, out):
            loc = gbvh.ray_cast(V((sx * 0.5, y, z)), V((-sx, 0, 0)))[0]
            return V((loc.x + sx * out, y, z))
        y0 = HY - 0.004
        e_ = [side(y0, 1.712, -0.002), side(y0 + 0.004, 1.655, -0.002), side(y0 + 0.034, 1.724, 0.020),
              side(y0 + 0.038, 1.690, 0.018), side(y0 + 0.018, 1.652, 0.006), side(y0 + 0.040, 1.700, -0.004)]
        fmesh(e_, [(0, 1, 4, 3, 2), (2, 3, 5), (3, 4, 5), (0, 2, 5), (1, 4, 5)], "skin_ash",
              [V((sx, -1, 0)), V((sx * 0.3, 1, 0.3)), V((sx * 0.3, 1, -0.3)), V((0, 0, 1)), V((0, 0, -1))])
    feats = mk(T + "features", fv, ff, fm)
    rigid(feats, "head")

    # the beard (batch 9): one thick solid mass, rigid to the head. Its top edge lies on the cheeks from ear to ear, under
    # the grin in front; it swells past the jaw, then juts forward and down to a blunt spade end, and closes underneath
    # back to the throat. Every other column stands proud, so it reads as locks of hair with a jagged edge.
    BTH = list(range(-110, 111, 10))
    ZTOP = [(0, 1.570), (20, 1.573), (34, 1.600), (50, 1.632), (70, 1.655), (90, 1.676), (110, 1.690)]
    ZBOT = [(0, 1.478), (20, 1.486), (45, 1.515), (70, 1.552), (90, 1.585), (110, 1.625)]
    BULGE = [(0.0, 0.003), (0.15, 0.016), (0.45, 0.026), (0.75, 0.022), (1.0, 0.006)]
    JUT = 0.075  # how far forward the spade end stands

    def head_r(th, z):
        d = V((math.sin(D(th)), -math.cos(D(th)), 0.0))
        loc = gbvh.ray_cast(V((0.0, HY, z)) + d * 0.4, -d, 0.4)[0]
        return (loc - V((0.0, HY, z))).length if loc is not None else 0.09

    NB = 5
    beard_rows = []
    for r in range(NB + 1):
        t = r / NB
        row = []
        for c, th in enumerate(BTH):
            a = abs(th)
            z0, z1 = interp(ZTOP, a), interp(ZBOT, a)
            lock = 1 if c % 2 else -1
            z = z0 + (z1 - z0) * t
            if r == 0 and a >= 30:
                z += 0.005 * lock
            if r == NB:
                z -= (0.0, 0.020, 0.004, 0.030)[c % 4] * cl((100 - a) / 50)
            rad = head_r(th, max(z, 1.600)) + interp(BULGE, t) + 0.005 * lock * min(1.0, 3 * t)
            fwd = JUT * cl((1.600 - z) / 0.12) * max(0.0, math.cos(D(th))) ** 0.5
            nar = 1 - 0.30 * cl((1.585 - z) / 0.11)  # the spade narrows toward its end
            row.append(V((math.sin(D(th)) * rad * nar, HY - math.cos(D(th)) * rad - fwd, z)))
        beard_rows.append(row)
    beard_rows.append([V((math.sin(D(th)) * 0.050, HY - math.cos(D(th)) * 0.055, 1.565 + 0.05 * cl((abs(th) - 60) / 50)))
                       for th in BTH])  # the underside

    def bmat(r, c):
        return "stone_grey" if 2 <= r < NB and c in (7, 10, 13, 15) else "iron_dark"  # pale streaks down the front
    beard = grid_obj(T + "beard", beard_rows, bmat)
    for k_, p_ in enumerate(beard.data.polygons):
        out_ = V((p_.center.x, p_.center.y - HY, 0.0)) if k_ < NB * (len(BTH) - 1) else V((0, 0, -1))
        if p_.normal.dot(out_) < 0:
            p_.flip()
    beard.data.update()
    rigid(beard, "head")
    for p_ in beard.data.polygons:  # shared normals: the game's outline pushes along them and tears at split edges
        p_.use_smooth = True

    # ------------------------------------------------------------ neck: pale neck, fur mantle, heavy cloak
    def neck_mat(i):  # batch 8: the throat under the beard is beard-coloured, the sides and back of the neck skin
        a = abs(math.degrees(math.atan2(FC[i][0], -(FC[i][1] - HY))))
        return "iron_dark" if a < 75 else "skin_ash"
    neck = reclear(shell(T + "neck", faces(("neck",)), 0.005, neck_mat, smooth=1, clear=0.004), 0.004)

    # how far the fur hangs (m down from the collar) and reaches out (m) at each angle from the front (deg): open in
    # the middle, to the nipple line over each pec, over the shoulder caps to mid upper-arm, to mid-back behind
    DROP = [(0, 0.04), (22, 0.10), (34, 0.27), (60, 0.29), (78, 0.20), (90, 0.15), (108, 0.20), (140, 0.34),
            (180, 0.40)]
    RAD = [(0, 0.08), (38, 0.12), (68, 0.20), (90, 0.30), (112, 0.20), (180, 0.13)]
    TIP = (0.12, 0.03, 0.085, 0.0, 0.10, 0.05)  # staggered tuft tips

    def mantle(name, ncol, nrow, span, off_add, phase, hi_rows):
        reach = [nrow - rng.choice((0, 0, 0, 1)) for _ in range(ncol)]
        rows = []
        for r in range(nrow + 1):
            t = r / nrow * span
            row = []
            for c in range(ncol + 1):
                th = 2 * math.pi * c / ncol
                a = abs(((math.degrees(th) + 180) % 360) - 180)
                bk = max(0.0, -math.cos(th))
                z = 1.575 + 0.035 * bk * (1 - t) - t * interp(DROP, a)
                if r == nrow:  # pointed tufts, staggered
                    z -= TIP[(c + phase) % len(TIP)] * (0.4 + 0.6 * cl(a / 40))
                elif r == nrow - 1:
                    z -= 0.3 * TIP[(c + phase + 2) % len(TIP)] * t
                rad = 0.080 + t * interp(RAD, a)
                # batch 9: the lapels lie lower and flatter under the jaw, so the beard hangs over them, not through them
                fr = cl((85 - a) / 35) * (1 - cl((t - 0.35) / 0.35))
                z -= 0.045 * fr
                p_ = V((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
                off = (1 - 0.35 * fr) * (0.050 + off_add + 0.075 * t + 0.030 * t * ((c + phase) % 2) +
                       0.012 * t * math.sin(5 * th + 1.3 + phase) + 0.006 * math.sin(11 * th))
                row.append(wrap_out(p_, off))
            rows.append(row)

        def fmat(r, c):
            th = 2 * math.pi * (c + 0.5) / ncol
            v = math.sin(th * 7 + r * 1.7 + phase) + 0.6 * math.sin(th * 3 - r)
            return "robe_charcoal" if (r >= hi_rows and v > 0.9) else "shadow"
        def keep(r, c):  # open in front: the neck, straps and disc show between the two fur lapels
            a = abs(((360.0 * (c + 0.5) / ncol + 180) % 360) - 180)
            return r < reach[c] and a > (38, 36, 32, 25)[min(r, 3)]
        o = grid_obj(name, rows, fmat, keep_face=keep)
        weld(o)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        reclear(o, 0.034)
        return skin_weigh(o)

    mant = [mantle(T + "mantle", 48, 6, 1.0, 0.0, 0, 3), mantle(T + "mantle_top", 48, 4, 0.62, 0.036, 3, 2)]

    def ruff(name, ncol=30):
        """The fur standing up round the back and sides of the neck to the jaw, open in front; weighted to the neck
        and chest (not the head) and kept clear of the skull."""
        rows = []
        for r, (z, off) in enumerate(((1.530, 0.050), (1.585, 0.064), (1.640, 0.082), (1.680, 0.094))):
            row = []
            for c in range(ncol + 1):
                th = D(32) + (D(328) - D(32)) * c / ncol
                a = abs(((math.degrees(th) + 180) % 360) - 180)
                lo = cl((a - 32) / 50)          # lower toward the open front, clear of the jaw
                zz = z - (r * 0.030) * (1 - lo)
                if r == 3:  # batch 8: jagged spikes of fur standing up behind the head (the portrait's collar)
                    zz += (0.020, -0.012, 0.010, -0.020, 0.004)[c % 5] * lo - 0.040 * (1 - lo)
                elif r == 2:
                    zz += (0.020, 0.0, 0.012, -0.008)[c % 4] * lo
                p_ = V((math.sin(th) * 0.07, -math.cos(th) * 0.07 + HY, zz))
                row.append(wrap_out(p_, off + 0.012 * (c % 2) * min(r, 2) / 2))
            rows.append(row)
        o = grid_obj(name, rows, lambda r, c: "robe_charcoal" if (r >= 2 and c % 5 == 2) else "shadow")
        for p_ in o.data.polygons:
            p_.use_smooth = True
        reclear(o, 0.040)
        for vi, v in enumerate(o.data.vertices):
            w = body_weights(V((v.co.x, v.co.y, min(v.co.z, 1.50))))
            for j in np.nonzero(w > 2e-3)[0]:
                o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
        return o

    mant.append(ruff(T + "ruff"))

    # the back profile (for the cloak): max y of the back at or above each height
    _cz = [1.46 - 0.01 * k for k in range(140)]
    _cx = list(np.linspace(-0.20, 0.20, 21))
    _bk = np.full((len(_cx), len(_cz)), -1.0)
    for i, x in enumerate(_cx):
        for j, z in enumerate(_cz):
            h = BODY_BVH.ray_cast(V((x, 0.6, z)), V((0, -1, 0)))[0]
            _bk[i, j] = h.y if h is not None else -1.0
    _bprof = np.maximum.accumulate(np.maximum.reduce([np.roll(_bk, s, axis=0) for s in (-1, 0, 1)]), axis=1)

    def back_y(x, z):
        col = np.array([np.interp(-z, [-q for q in _cz], _bprof[i]) for i in range(len(_cx))])
        return float(np.interp(max(-0.20, min(0.20, x)), _cx, col))

    def cloak_half(s_, ztop=1.40, half=0.20, cols=9, nrow=13, spread=0.9, bloom=0.20, off=0.050):
        """One half of the heavy cloak (s_ 'l' = +X): from the spine out to the side, hem torn at the calves.
        Each half rides its own leg a little (0.45 at most), so a stride parts the cloak up the back."""
        sg = 1 if s_ == "l" else -1
        hem = [0.30 + 0.05 * (c / cols) ** 2 + rng.uniform(-0.04, 0.03) + (0.07 if c % 2 else -0.01)
               for c in range(cols + 1)]
        hem[0] = 0.30
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                x0 = sg * half * c / cols
                hm = sum(hem) / len(hem)
                z = ztop + (hm - ztop) * t + (hem[c] - hm) * cl((t - 0.6) / 0.4) ** 1.5
                x = x0 * (1 + spread * t ** 1.2) + sg * 0.004
                y = back_y(x0, z) + off + bloom * t ** 1.3 + 0.010 * math.sin(c * 1.9 + r * 0.7) * t
                row.append(V((x, y, z)))
            if sg < 0:
                row.reverse()
            rows.append(row)
        tear = {c: nrow - rng.choice((0, 0, 1, 1, 2)) for c in range(cols)}
        hole = {(r, c) for r in range(nrow // 2, nrow - 2) for c in range(cols) if rng.random() < 0.03}

        def cm(r, c):
            cc = c if sg > 0 else cols - 1 - c
            return "blood_dark" if r >= tear[cc] - 1 else "iron_black"
        o = grid_obj(T + f"cloak_{s_}", rows, cm,
                     keep_face=lambda r, c: r < tear[c if sg > 0 else cols - 1 - c] and
                     (r, c if sg > 0 else cols - 1 - c) not in hole)
        for p_ in o.data.polygons:
            p_.use_smooth = True
        zb = sum(hem) / len(hem)
        mc = cols // 2 if sg > 0 else cols - cols // 2
        js = []
        for j in range(5):
            z = ztop - 0.06 + (zb + 0.06 - ztop) * j / 4
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mc].z - z))
            js.append(V((rows[rr][mc].x, rows[rr][mc].y, z)))
        ch = add_chain(f"cloth_jamsheed_cloak_{s_}", js, "chest")
        co = np.array([v.co[:] for v in o.data.vertices])
        topw = np.clip(1 - (ztop - co[:, 2]) / 0.10, 0, 1)
        hipw = 0.35 * np.clip((1.15 - co[:, 2]) / 0.40, 0, 1) * (1 - topw)
        legw, lsum = leg_w(co, s_, 0.95, 0.45, z_full=0.60)
        lsum = lsum * (1 - topw)
        rest = (1 - topw) - hipw - lsum
        final = {"chest": topw, "hips": hipw}
        for k, w in chain_w(co, ch, ztop, zb).items():
            final[k] = w * np.maximum(rest, 0)
        for k, w in legw.items():
            final[k] = w * (1 - topw)
        set_weights(o, final)
        return o

    cloak = [cloak_half("l"), cloak_half("r")]

    # ------------------------------------------------------------ torso: pale chest, crossed straps, spiral disc
    chest = reclear(shell(T + "chest", faces(("torso",)), 0.005, "skin_ash", smooth=2, clear=0.004), 0.004)

    def strap_path(x_lo, x_hi, z_lo=1.00, n=10):
        """Front from the hip (x_lo) diagonally up over the shoulder (x_hi), down the back diagonally to x_lo."""
        pts = []
        for k in range(n + 1):
            t = k / n
            z = z_lo + (1.45 - z_lo) * t
            x = x_lo + (x_hi - x_lo) * t
            loc, nrm, _, _ = BODY_BVH.ray_cast(V((x, -0.5, z)), V((0, 1, 0)))
            pts.append((loc, nrm))
        for k in range(1, 6):
            y = -0.07 + 0.14 * k / 6
            loc, nrm, _, _ = BODY_BVH.ray_cast(V((x_hi * 1.1, y + yc, 2.0)), V((0, 0, -1)))
            if loc is not None and loc.z < 1.55:
                pts.append((loc, nrm))
        for k in range(n, -1, -1):
            t = k / n
            z = z_lo + (1.45 - z_lo) * t
            x = x_lo + (x_hi - x_lo) * t
            loc, nrm, _, _ = BODY_BVH.ray_cast(V((x, 0.5, z)), V((0, -1, 0)))
            pts.append((loc, nrm))
        return pts

    straps, linings = [], []
    for k, (xl, xh, off) in enumerate(((-0.13, 0.10, 0.012), (0.13, -0.10, 0.009))):
        pth = strap_path(xl, xh)
        linings.append(reclear(strip(T + f"strap_lining{k}", pth, 0.050, off - 0.003, "blood_red"), off - 0.005))
        straps.append(reclear(strip(T + f"strap{k}", pth, 0.036, off + 0.001, "leather"), off - 0.002))
    dc = wrap_out(V((0.075, yc - 0.2, 1.335)), 0.020)
    _, dn, _, _ = BODY_BVH.find_nearest(dc)
    dn = (dn + V((0, -1, 0))).normalized()
    sdisc = disc(T + "disc", dc, dn, 0.046, 0.010, "iron_black", "iron_pyre", "chest", n=14)
    # the spiral on its face: a flat ribbon in the disc's plane
    du = dn.cross(V((0, 0, 1))).normalized()
    dw = dn.cross(du)
    sv, sf = [], []
    NS = 34
    for k in range(NS + 1):
        a = 2.6 * 2 * math.pi * k / NS
        r = 0.006 + 0.032 * k / NS
        for rr in (r - 0.0035, r + 0.0035):
            sv.append(dc + dn * 0.0062 + (du * math.cos(a) + dw * math.sin(a)) * rr)
        if k:
            i = 2 * k
            sf.append((i - 2, i - 1, i + 1, i))
    spiral = mk(T + "spiral", sv, sf, ["blood_red"] * len(sf))
    for p_ in spiral.data.polygons:
        if p_.normal.dot(dn) < 0:
            p_.flip()
    rigid(spiral, "chest")

    # ------------------------------------------------------------ arms: pale upper arms, bands, wraps, bracers
    def arm_t(i):
        x = FC[i][0]
        s_ = "l" if x > 0 else "r"
        a_, b_ = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"]
        return (abs(x) - abs(a_.x)) / (abs(b_.x) - abs(a_.x)), s_

    _jag = {}

    def wrap_face(i):
        t, s_ = arm_t(i)
        x, y, z = FC[i]
        a_ = int((math.atan2(y - yc, z - BV[f"upperarm.{s_}"].z) + math.pi) / (2 * math.pi) * 8)
        if (s_, a_) not in _jag:
            _jag[(s_, a_)] = rng.uniform(-0.06, 0.06)
        return REGION[i] == "forearms" or t > 0.80 + _jag[(s_, a_)]

    arm_f = faces(("upper_arms", "forearms"))
    askin = reclear(shell(T + "arm_skin", [i for i in arm_f if not wrap_face(i)], 0.005, "skin_ash", clear=0.004),
                    0.004)
    def wrap_mat(i):  # batch 6: dark slate cloth, with a thin grey trim band every ~6 cm (it read pure white in game)
        t, s_ = arm_t(i)
        return "stone_grey" if (t * 9.0) % 1.0 < 0.16 else "cloth_slate"

    awrap = reclear(shell(T + "arm_wraps", [i for i in arm_f if wrap_face(i)], 0.011, wrap_mat, smooth=1,
                          clear=0.009), 0.009)
    bands, binds, bracers = [], [], []
    for s_ in "lr":
        a, b, w_ = BV[f"upperarm.{s_}"], BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
        bands.append(ring(T + f"band0.{s_}", a, b, 0.58, 0.030, 0.011, "leather", n=12))
        bands.append(ring(T + f"band1.{s_}", a, b, 0.67, 0.016, 0.010, "leather", n=12))
        binds.append(helix(T + f"bind.{s_}", a.lerp(b, 0.85), w_, 0.0, 1.05, 3.2, 0.010, 0.014, "leather", n=40))
        # the layered bracer: two overlapping arcs of dark plate over the top of the forearm
        for k, (t, off) in enumerate(((0.38, 0.024), (0.58, 0.030))):
            path = [limb_pt(b, w_, t, -math.pi / 2 - 1.3 + 2.6 * j / 8) for j in range(9)]
            bracers.append(strip(T + f"bracer{k}.{s_}", path, 0.046, off, "iron_pyre"))
            path = [limb_pt(b, w_, t + 0.075, -math.pi / 2 - 1.3 + 2.6 * j / 8) for j in range(9)]
            bracers.append(strip(T + f"bracer_rim{k}.{s_}", path, 0.008, off + 0.002, "iron_black"))

    # ------------------------------------------------------------ hands: pale, fingerless grey wraps
    def hand_mat(fi):
        x = FC[fi][0]
        s_ = "l" if x > 0 else "r"
        return "cloth_slate" if abs(x) < abs(BV[f"hand.{s_}"].x) + 0.040 else "skin_ash"  # batch 6: darker wraps

    hands = shell(T + "hands", faces(("hands",)), 0.006, hand_mat, clear=0.005)
    decimate(hands, 520)
    reclear(hands, 0.005)

    # ------------------------------------------------------------ legs: baggy torn trousers over grey shin wraps
    _hj = {}

    def trouser_keep(i):
        x, y, z = FC[i]
        s_ = "l" if x > 0 else "r"
        if z > 0.60:
            return True
        lx, ly = BV[f"lowerleg.{s_}"].x, BV[f"lowerleg.{s_}"].y
        b = int((math.atan2(x - lx, -(y - ly)) + math.pi) / (2 * math.pi) * 10)
        if (s_, b) not in _hj:
            _hj[(s_, b)] = rng.uniform(-0.035, 0.035)
        return z > 0.37 + _hj[(s_, b)]

    def trouser_off(si):
        x, y, z = P[si]
        side = 1 if x > 0 else -1
        outw = 0.45 + 0.5 * max(0.0, NRM[si][0] * side) + 0.35 * max(0.0, -NRM[si][1])
        bag = cl((0.88 - z) / 0.25) * (0.55 + 0.45 * cl((z - 0.36) / 0.10))
        return 0.012 + 0.050 * min(outw, 1.0) * bag + 0.010 * cl((0.45 - z) / 0.08)

    def trouser_mat(fi):
        return "shadow" if (FC[fi][2] < 0.75 and rng.random() < 0.05) else "robe_charcoal"

    trousers = reclear(shell(T + "trousers", faces(("legs",), trouser_keep), trouser_off, trouser_mat, smooth=2,
                             clear=0.010), 0.010)
    shinw = reclear(shell(T + "shin_wraps", faces(("legs",), lambda i: FC[i][2] < 0.50), 0.009,
                          lambda i: "stone_grey" if (FC[i][2] / 0.055) % 1.0 < 0.16 else "cloth_slate",  # batch 7: dark like the arm wraps
                          smooth=1, clear=0.007), 0.007)
    sbinds = []
    for s_ in "lr":
        a_, b_ = BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"]
        sbinds.append(reclear(helix(T + f"shin_bind.{s_}", a_, b_, 0.30, 0.92, 3.0, 0.010, 0.012, "leather", n=36,
                            ph=1.0 if s_ == "l" else 2.5), 0.011))

    # ------------------------------------------------------------ feet: pale bare feet in sandals
    # batch 7: the feet region runs up the shin; above the ankle it is wrapped in the dark slate like the arms
    def feet_mat(i):
        z = FC[i][2]
        if z < 0.115:
            return "skin_ash"
        return "stone_grey" if (z / 0.055) % 1.0 < 0.16 else "cloth_slate"

    feet = reclear(shell(T + "feet", faces(("feet",)), 0.005, feet_mat, clear=0.004), 0.004)
    sole = reclear(shell(T + "soles", faces(("feet",), lambda i: FC[i][2] < 0.035), 0.012, "leather", smooth=1,
                         clear=0.010), 0.010)
    fstraps = []
    for s_ in "lr":
        fstraps.append(ring(T + f"ankle.{s_}", BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"], 0.93, 0.026, 0.013,
                            "leather", n=12))
        fstraps.append(ring(T + f"instep.{s_}", BV[f"foot.{s_}"], BV[f"toes.{s_}"], 0.35, 0.026, 0.010,
                            "leather", n=12))
        fstraps.append(ring(T + f"toe.{s_}", BV[f"foot.{s_}"], BV[f"toes.{s_}"], 0.90, 0.018, 0.009,
                            "leather", n=10))

    # ------------------------------------------------------------ skirt: sash, belts, tassets, panel, tail, sash ends
    def ring_at(z_of_ang, n=22):
        out = []
        for k in range(n):
            an = 2 * math.pi * k / n
            d = V((math.sin(an), -math.cos(an), 0.0))
            hit, nrm, _, _ = BODY_BVH.ray_cast(V((0, yc, z_of_ang(an))) + d * 0.6, -d)
            out.append((hit, nrm))
        return out

    sash = shell(T + "sash", faces(("torso", "legs"), lambda i: FDOM[i] in ("hips", "spine")
                                    and 0.975 < FC[i][2] < 1.075 + 0.012 * math.sin(FC[i][0] * 40)),
                 0.026, "blood_dark", smooth=2, clear=0.022)
    belts = [reclear(strip(T + "belt0", ring_at(lambda an: 1.050), 0.040, 0.034, "leather", closed=True), 0.030),
             reclear(strip(T + "belt1", ring_at(lambda an: 1.000 - 0.022 * math.sin(an)), 0.040, 0.040, "leather",
                           closed=True), 0.034),
             reclear(strip(T + "belt2", ring_at(lambda an: 0.965 + 0.022 * math.sin(an)), 0.036, 0.046, "leather",
                           closed=True), 0.040)]
    buckles = []
    for k, (an, z, off) in enumerate(((D(-12), 1.050, 0.046), (D(20), 1.000 - 0.022 * math.sin(D(20)), 0.052),
                                      (D(-30), 0.965 + 0.022 * math.sin(D(-30)), 0.058))):
        d = V((math.sin(an), -math.cos(an), 0.0))
        hit, _, _, _ = BODY_BVH.ray_cast(V((0, yc, z)) + d * 0.6, -d)
        buckles.append(box(T + f"buckle{k}", hit + d * off, 0.024, 0.005, 0.024, "iron_grey",
                           "spine" if z > 1.02 else "hips"))

    _fz = [0.995 - 0.01 * k for k in range(90)]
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

    def hang(name, a0, a1, z0, hem_fn, mat_fn, chain, leg_share, off0=0.030, bloom=0.08, nrow=10, notch=(0,),
             leg_side=None, cols=None, jit=0.0, flat=False, teeth=0.04):
        """A hanging panel (as guardian5.hang): chain down its middle, leg-follow on its own leg."""
        cols = cols or max(3, int(round((a1 - a0) / math.radians(7.5))))
        hem = [hem_fn(c / cols) + rng.uniform(-jit, jit) + (teeth if c % 2 else 0.0) for c in range(cols + 1)]
        hm = sum(hem) / len(hem)
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                z = z0 + (hm - z0) * t + (hem[c] - hm) * cl((t - 0.6) / 0.4) ** 1.5
                if flat:
                    x = math.sin(ang) * 0.17
                    back = 1.3 * max(0.0, abs(x) - 0.07)
                    row.append(V((x, plane_y(z, x) - off0 - 0.02 * t + back, z)))
                    continue
                p0 = V((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off0)
                drop = z0 - z
                rd = V((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = V((top.x, top.y, z)) + rd * (bloom * drop + 0.006 * math.sin(c * 2.3 + r))
                need = off0 + 0.03 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        tear = {c: nrow - rng.choice(notch) for c in range(cols)}
        o = grid_obj(name, rows, lambda r, c: mat_fn((r + 0.5) / nrow, r >= tear[c] - 1),
                     keep_face=lambda r, c: r < tear[c])
        for p_ in o.data.polygons:
            p_.use_smooth = True
        mid = cols // 2
        zb = hm
        js = []
        for j in range(4):
            z = z0 + (zb - z0) * j / 3
            rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(V((rows[rr][mid].x, rows[rr][mid].y, z)))
        ch = add_chain(chain, js, "hips")
        co = np.array([v.co[:] for v in o.data.vertices])
        hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
        legw, lsum = leg_w(co, leg_side, z0, leg_share)
        rest = (1 - hipw) * (1 - lsum)
        final = {"hips": hipw}
        for k, w in chain_w(co, ch, z0, zb).items():
            final[k] = w * rest
        for k, w in legw.items():
            final[k] = w * (1 - hipw)
        set_weights(o, final)
        return o

    blk = lambda t, edge: "leather"
    panel = [hang(T + "panel_l", D(0), D(15), 0.955, lambda c: 0.50 - 0.05 * c, blk, "cloth_jamsheed_fl", 0.85,
                  leg_side="l", cols=3, nrow=12, flat=True, jit=0.03, notch=(0, 0, 1, 2), off0=0.058, teeth=0.05),
             hang(T + "panel_r", D(-15), D(0), 0.955, lambda c: 0.45 + 0.05 * c, blk, "cloth_jamsheed_fr", 0.85,
                  leg_side="r", cols=3, nrow=12, flat=True, jit=0.03, notch=(0, 0, 1, 2), off0=0.058, teeth=0.05)]
    tail = hang(T + "tail", D(-150), D(-62), 0.975, lambda c: 0.22 + 0.24 * c, lambda t, e: "leather",
                "cloth_jamsheed_tail", 0.70, leg_side="r", cols=10, nrow=13, jit=0.06, notch=(0, 0, 1, 2, 3),
                off0=0.050, bloom=0.16, teeth=0.09)
    sash_ends = hang(T + "sash_ends", D(48), D(72), 0.985, lambda c: 0.62 - 0.10 * c,
                     lambda t, e: "blood_red", "cloth_jamsheed_sash", 0.75, leg_side="l", cols=3, nrow=7,
                     notch=(0, 1), off0=0.058, bloom=0.05, teeth=0.07)

    def tasset(name, a0, a1, z0, z1, off, s_, cols=4):
        rows = []
        for r in range(3):
            z = z0 + (z1 - z0) * r / 2
            row = []
            for c in range(cols + 1):
                ang = a0 + (a1 - a0) * c / cols
                p0 = V((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + HC.y, z0))
                top = wrap_out(p0, off)
                rd = V((top.x - HC.x, top.y - HC.y, 0)).normalized()
                q = V((top.x, top.y, z)) + rd * (0.18 * (z0 - z))
                need = off + 0.025 * cl((0.95 - z) / 0.2)
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < need:
                    q = loc + nrm * need
                row.append(q)
            rows.append(row)
        o = grid_obj(name, rows, lambda r, c: "iron_black" if r == 1 else "iron_pyre")
        for p_ in o.data.polygons:
            p_.use_smooth = True
        co = np.array([v.co[:] for v in o.data.vertices])
        hipw = np.clip(1 - (z0 - co[:, 2]) / 0.03, 0, 1)
        lw = 0.80 * np.clip((z0 - co[:, 2]) / max(z0 - z1, 1e-3), 0, 1) ** 0.6 * (1 - hipw)
        set_weights(o, {"hips": 1 - lw, f"upperleg.{s_}": lw})
        return o

    tassets = []
    for s_, sg in (("l", 1), ("r", -1)):
        a0, a1 = (D(18), D(68)) if sg > 0 else (D(-68), D(-18))
        tassets.append(tasset(T + f"tasset1.{s_}", a0, a1, 0.930, 0.800, 0.066, s_))
        tassets.append(tasset(T + f"tasset0.{s_}", a0 + D(-4), a1 + D(4), 0.975, 0.865, 0.074, s_))

    # ------------------------------------------------------------ register
    def nm(*objs):
        out = []
        for o in objs:
            out += nm(*o) if isinstance(o, list) else [o.name]
        return out

    pieces = [
        ("head_jamsheed_skull", "head", "underclothes", nm(head, feats, beard), ["head_top", "face_upper", "face_lower"],
         {"hides_slots": ["hair"]}),
        ("neck_jamsheed_mantle", "neck", "cloak", nm(neck, mant, cloak), ["neck"]),
        ("torso_jamsheed_chest", "torso", "underclothes", nm(chest, linings, straps, sdisc, spiral), ["torso"]),
        ("arms_jamsheed_wraps", "arms", "underclothes", nm(askin, awrap, bands, binds, bracers),
         ["upper_arms", "forearms"]),
        ("hands_jamsheed_wraps", "hands", "underclothes", nm(hands), ["hands"]),
        ("legs_jamsheed_trousers", "legs", "underclothes", nm(trousers, shinw, sbinds), ["legs"]),
        ("feet_jamsheed_sandals", "feet", "underclothes", nm(feet, sole, fstraps), ["feet"]),
        ("skirt_jamsheed_belts", "skirt", "cloak", nm(sash, belts, buckles, tassets, panel, tail, sash_ends), []),
    ]
    PIECES.extend(pieces)
    OUTFITS["jamsheed"] = {"pieces": [p[0] for p in pieces],
                           "default_build": {"bulk": 1.2, "broad": 1.2, "thick_arms": 1.0, "heavy": 0.6},
                           "scale": 1.2}
    fx = globals().setdefault("FITTED_EXTRA", {})
    fx.update({
        "head_jamsheed_skull": nm(head), "neck_jamsheed_mantle": nm(neck, mant),
        "torso_jamsheed_chest": nm(chest, linings, straps), "arms_jamsheed_wraps": nm(askin, awrap, bands, bracers),
        "hands_jamsheed_wraps": nm(hands), "legs_jamsheed_trousers": nm(trousers, shinw, sbinds),
        "feet_jamsheed_sandals": nm(feet, sole, fstraps), "skirt_jamsheed_belts": nm(sash, belts)})
    log("jamsheed tris " + str({p[0]: sum(tri_count(bpy.data.objects[n_]) for n_ in p[3]) for p in pieces}) +
        " total " + str(sum(tri_count(bpy.data.objects[n_]) for p in pieces for n_ in p[3])))


_jamsheed_build()
