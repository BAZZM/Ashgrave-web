# The thrall: a foe outfit for the same body (docs/art-to-3d/inputs4/foe_thrall_apose.jpg). Exec'd inside
# make_modular.py's globals (see BRIEF). Every object is prefixed thrall_.
#   bald grey-blue head, glowing ember eyes in dark sockets, iron pins in the crown
#   a thick soot-dark scarf round the neck and up over the mouth, hanging in a V on the chest
#   a torn bone-white short-sleeved tunic with black stains, ribs showing through a tear on the left chest,
#   two leather straps; its torn skirt hangs long on the right, short on the left; a dark sash and a torn
#   dark loincloth in front
#   ragged ash-grey knee shorts, bare grey-blue arms, hands, shins and feet; black cord at the wrists, the left
#   shin and both ankles; a pale stone shackle disc under each wrist
import math
import random

import bmesh
import numpy as np
from mathutils import Vector

_T = "thrall_"
_rng = random.Random(44)
_lin, _wrap_out, _new_obj = ns["lin"], ns["wrap_out"], ns["new_obj"]


def _mat(n, hexc):
    m = bpy.data.materials.get(n)
    if m is None:
        m = bpy.data.materials.new(n)
        m.diffuse_color = _lin(hexc)
        m.use_nodes = True
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            b.inputs["Base Color"].default_value = _lin(hexc)
            b.inputs["Roughness"].default_value = 0.9
    MAT[n] = m
    if n not in MNAMES:
        MNAMES.append(n)


_mat("skin_pale", "#A2AEBC")      # the thrall's grey-blue skin
_mat("skin_dusk", "#4F5C6C")      # the shadowed face, between the ribs
_mat("cloth_soot", "#4A5560")     # the ragged shorts (was cloth_ash, which bandit.py sets light grey)
_mat("stone", "#A39C92")
_mat("cloth_linen", "#ECEBE6")      # the tunic: a starker white than cloth_bone, as in the art          # the shackle discs

_cl = lambda x: float(np.clip(x, 0.0, 1.0))
_ALL = range(nF)


def _faces(regions, pred=lambda i: True):
    return [i for i in _ALL if REGION[i] in regions and pred(i)]


def _rigid(o, bone):
    o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    for p_ in o.data.polygons:
        p_.use_smooth = False
    return o


def _mk(name, verts, faces, mats):
    bm_ = bmesh.new()
    vs = [bm_.verts.new(Vector(v)) for v in verts]
    for f, m in zip(faces, mats):
        bf = bm_.faces.new([vs[i] for i in f])
        bf.material_index = MNAMES.index(m)
    me = bpy.data.meshes.new(name)
    bm_.to_mesh(me)
    bm_.free()
    for m in MNAMES:
        me.materials.append(MAT[m])
    return _new_obj(name, me)


def _front(x, z, back=0.0):
    loc, _, _, _ = BODY_BVH.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)))
    return loc


def _skin_weigh(o, extra=None):
    """Body skin weights at the nearest skin point (data transfer) for every vertex of o."""
    for vi, v in enumerate(o.data.vertices):
        w = ns["body_weights"](v.co)
        for j in np.nonzero(w > 2e-3)[0]:
            o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
    return o


def _reclear(o, d, iters=6):
    """Push every vertex at least d off the skin; repeated, since in a crease the nearest face changes as it moves."""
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


def _strip(name, path, width, off, mat, closed=False):
    """A flat band laid on the skin: path = [(surface point, outward normal)], width across, `off` off the skin."""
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
    o = grid_obj(name, rows, lambda r, c: mat)
    if closed:
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=1e-5)
        bm_.to_mesh(o.data); bm_.free()
    for p_ in o.data.polygons:
        p_.use_smooth = True  # one normal per vertex: the outline hull stays closed (flat faces tear it per quad)
    return _skin_weigh(o)


def _limb_pt(a, b, t, ang):
    """Skin point on the limb segment a->b at parameter t, angle ang round it (ray from the axis outward)."""
    d = (b - a).normalized()
    u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
    v = d.cross(u)
    c_ = a + (b - a) * t
    r = u * math.cos(ang) + v * math.sin(ang)
    loc, _, _, _ = BODY_BVH.ray_cast(c_ + r * 0.10, -r)  # from outside, inward: the outermost skin
    return (loc if loc is not None else c_ + r * 0.04), r


def _helix(name, a, b, t0, t1, turns, width, off, mat, n=None):
    n = n or max(12, int(abs(turns) * 12))
    path = [_limb_pt(a, b, t0 + (t1 - t0) * k / n, 2 * math.pi * turns * k / n) for k in range(n + 1)]
    return _strip(name, path, width, off, mat)


def _ring(name, a, b, t, width, off, mat, n=12):
    return _strip(name, [_limb_pt(a, b, t, 2 * math.pi * k / n) for k in range(n)], width, off, mat, closed=True)


# ---------------------------------------------------------------- head: bald skin, dark face, ember eyes, crown pins
# The skull is its own finer grid wrapped round the head (as face_hair's head_face_base; the body has only ~32 face
# triangles there): horizontal rings of rays in from outside the head's vertical axis up to the brow, then rings of
# rays from the head's centre over the crown, closed by a pole. The face's planes are offsets off the skin (a heavy
# brow ridge, sunken sockets and cheeks, a sunk nose cavity) and the ember eyes, sockets and nose cavity are faces of
# the grid. Rigid to the head.
_HV = np.array([P[i] for i in range(len(P)) if P[i][2] > 1.66 and abs(P[i][0]) < 0.12])
_HY, _HZ = float((_HV[:, 1].min() + _HV[:, 1].max()) / 2), 1.700
_STH = [0, 6, 12, 20, 28, 36, 46, 58, 72, 90, 110, 135, 160, 180, -160, -135, -110, -90, -72, -58, -46, -36, -28, -20,
        -12, -6]
_SZ = [1.585, 1.605, 1.625, 1.642, 1.657, 1.671, 1.685, 1.698, 1.709, 1.720, 1.731, 1.742, 1.753]
_SEL = [48, 62, 76]  # crown rings: elevation (deg) of rays from (0, _HY, _HZ)
_EMB_Z = {(8, 12): 1.707, (8, 20): 1.709, (8, 28): 1.712, (7, 12): 1.699, (7, 20): 1.698, (7, 28): 1.702}


def _orient(vs, f, hint):
    n = Vector()  # Newell normal
    for k in range(len(f)):
        p_, q = vs[f[k]], vs[f[(k + 1) % len(f)]]
        n += Vector(((p_.y - q.y) * (p_.z + q.z), (p_.z - q.z) * (p_.x + q.x), (p_.x - q.x) * (p_.y + q.y)))
    return tuple(f) if n.dot(hint) >= 0 else tuple(reversed(f))


def _in_hit(o_, d):
    """Outermost skin point along the ray o_ + d*t (cast in from outside)."""
    loc, nrm, _, _ = BODY_BVH.ray_cast(o_ + d * 0.35, -d, 0.5)
    if loc is None:
        loc, _, _, _ = BODY_BVH.find_nearest(o_ + d * 0.08)
        nrm = d
    return loc, nrm.normalized()


def _skull_off(r, a):
    """Offset off the skin (m) for ring r (index into _SZ, or len(_SZ)+k for crown rings) at |theta| a."""
    o = 0.006
    if r >= len(_SZ):
        return o
    z = _SZ[r]
    if z == 1.731 and a <= 58:
        o += 0.005 if a <= 46 else 0.002                 # the brow ridge (soft: a round skull, not a helmet rim)
    elif z == 1.742 and a <= 58:
        o += 0.002
    elif z in (1.698, 1.709, 1.720) and 6 <= a <= 36:
        o -= 0.005                                        # sunken eye sockets
    if z in (1.709, 1.720) and a == 0:
        o += 0.003                                        # the nose bridge between them
    if z in (1.657, 1.671) and a == 0:
        o -= 0.005                                        # the nose cavity
    if z <= 1.671 and a >= 36:
        o -= 0.003 * min(1.0, (a - 36) / 30)              # a narrower jaw (under the scarf)
    if z in (1.709, 1.720, 1.731) and 72 <= a <= 90:
        o -= 0.002                                        # hollow temples
    return max(o, 0.001)


def _skull():
    nc = len(_STH)
    verts, rid = [], []
    for r, z in enumerate(_SZ):
        for th in _STH:
            t = math.radians(th)
            zz = _EMB_Z.get((r, abs(th)), z)
            loc, nrm = _in_hit(Vector((0.0, _HY, zz)), Vector((math.sin(t), -math.cos(t), 0.0)))
            verts.append(loc + nrm * _skull_off(r, abs(th)))
    for k, el in enumerate(_SEL):
        e = math.radians(el)
        for th in _STH:
            t = math.radians(th)
            d = Vector((math.cos(e) * math.sin(t), -math.cos(e) * math.cos(t), math.sin(e)))
            loc, nrm = _in_hit(Vector((0.0, _HY, _HZ)), d)
            verts.append(loc + nrm * _skull_off(len(_SZ) + k, abs(th)))
    loc, nrm = _in_hit(Vector((0.0, _HY, _HZ)), Vector((0, 0, 1)))
    verts.append(loc + nrm * 0.006)
    pole = len(verts) - 1
    for i, v in enumerate(verts):  # never inside the skin
        lc, nr, _, _ = BODY_BVH.find_nearest(v)
        if (v - lc).dot(nr) < 0.001:
            verts[i] = lc + nr * 0.001
    ctr = Vector((0.0, _HY, 1.66))
    nr_ = len(_SZ) + len(_SEL)
    faces, mats = [], []
    for r in range(nr_ - 1):
        for c in range(nc):
            c1 = (c + 1) % nc
            f = (r * nc + c, r * nc + c1, (r + 1) * nc + c1, (r + 1) * nc + c)
            cen = sum((verts[i] for i in f), Vector()) / 4
            faces.append(_orient(verts, f, cen - ctr))
            a0, a1 = abs(_STH[c]), abs(_STH[c1])
            same = _STH[c] * _STH[c1] > 0
            lo, hi = max(a0, a1), min(a0, a1)
            if r == 7 and same and hi >= 12 and lo <= 28:
                m = "ember"                                          # the eyes: slanted ember slits
            elif (2 <= r <= 8 and lo <= 58) or (r == 9 and lo <= 46):
                m = "shadow"                                         # the face below the brow: all dark shadow
            else:
                m = "skin_pale"
            mats.append(m)
    top = (nr_ - 1) * nc
    for c in range(nc):
        f = (top + c, top + (c + 1) % nc, pole)
        faces.append(_orient(verts, f, verts[pole] - ctr))
        mats.append("skin_pale")
    o = _rigid(_mk(_T + "head", verts, faces, mats), "head")
    for p_ in o.data.polygons:
        p_.use_smooth = True
    return o


th_head = _skull()
th_eyes, th_sockets = [], []
pin_v, pin_f = [], []
for (x, y) in ((0.0, -0.02), (0.035, 0.0), (-0.03, 0.02), (0.015, 0.045), (-0.045, -0.035), (0.05, -0.04),
               (-0.01, 0.075)):
    loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, y, 2.2)), Vector((0, 0, -1)))
    if loc is None:
        continue
    t1 = nrm.orthogonal().normalized()
    t2 = nrm.cross(t1)
    k = len(pin_v)
    base = loc + nrm * 0.002
    for a_ in range(3):
        an = 2 * math.pi * a_ / 3
        pin_v.append(base + (t1 * math.cos(an) + t2 * math.sin(an)) * 0.005)
    pin_v.append(loc + nrm * (0.030 + 0.012 * _rng.random()) + t1 * 0.006)
    pin_f += [(k, k + 1, k + 3), (k + 1, k + 2, k + 3), (k + 2, k, k + 3)]
th_pins = _rigid(_mk(_T + "pins", pin_v, pin_f, ["leather"] * len(pin_f)), "head")

# ---------------------------------------------------------------- scarf: cowl, mouth wrap, V drape
# the mouth wrap: a loose scarf ring round jaw and neck (open at the back, under the cowl), pulled up over mouth and
# nose to just below the eyes, its top a soft rolled edge sagging and uneven toward the cheeks, looser toward the
# neck, with fold tucks; head at the top, neck below
_MN = 9


def _wrap_top(a, th):
    z = 1.689 - 0.004 * _cl(1 - abs(a - 22) / 10)               # a soft sag beside the nose
    z -= 0.030 * _cl((a - 40) / 45) + 0.040 * _cl((a - 90) / 40)  # down over the cheeks, low under the cowl behind
    return z + 0.003 * math.sin(th * 0.13 + 0.5)                   # an uneven edge


def _mouth_wrap():
    ths = sorted(t for t in _STH if abs(t) <= 135)
    verts, wts = [], []
    for r in range(_MN):
        f_ = r / (_MN - 1)
        for th in ths:
            a = abs(th)
            t = math.radians(th)
            zt = 1.530 + (_wrap_top(a, th) - 1.530) * f_
            loc, nrm = _in_hit(Vector((0.0, _HY, zt)), Vector((math.sin(t), -math.cos(t), 0.0)))
            drop = 1 - f_
            off = 0.015 + 0.010 * drop                                   # looser toward the neck
            off += 0.006 * (1 if r % 2 else -0.5) * (1 - 0.4 * drop) * (0.6 + 0.4 * math.cos(t * 2 + r))  # tucks
            off += 0.003 * math.sin(th * 0.09 + r * 1.7)
            if r == _MN - 1:
                off += 0.003                                             # the rolled top edge
            q = loc + nrm * off
            lc, nr, _, _ = BODY_BVH.find_nearest(q)
            if (q - lc).dot(nr) < 0.014:
                q = lc + nr * 0.014
            verts.append(q)
            s_ = _cl((q.z - 1.56) / 0.05)
            wts.append((s_, ns["body_weights"](q)))
    nc = len(ths)
    faces = []
    ctr = Vector((0.0, _HY, 1.58))
    for r in range(_MN - 1):
        for c in range(nc - 1):
            f = (r * nc + c, r * nc + c + 1, (r + 1) * nc + c + 1, (r + 1) * nc + c)
            cen = sum((verts[i] for i in f), Vector()) / 4
            faces.append(_orient(verts, f, Vector((cen.x, cen.y - ctr.y, 0.0))))
    o = _mk(_T + "mask", verts, faces, ["cloth_navy"] * len(faces))
    for vi, (s_, w) in enumerate(wts):
        w = w / max(float(w.sum()), 1e-6) * (1 - s_)
        w[gi["head"]] += s_
        for j in np.nonzero(w > 2e-3)[0]:
            o.vertex_groups[GN[j]].add([vi], float(w[j]), "REPLACE")
    for p_ in o.data.polygons:
        p_.use_smooth = True
    return o


th_mask = _mouth_wrap()
th_cowl = shell(_T + "cowl", _faces(("neck",)), 0.030, "cloth_navy", smooth=4, clear=0.024)


def _drape():
    ncol, nrow = 28, 5
    reach = [nrow - _rng.choice((0, 0, 1, 1, 2)) for _ in range(ncol)]
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(ncol + 1):
            th = 2 * math.pi * c / ncol
            fr, bk, sd = max(0.0, math.cos(th)), max(0.0, -math.cos(th)), math.sin(th) ** 2
            drop = 0.21 * fr ** 3 + 0.035 * sd + 0.07 * bk ** 2
            rad = 0.080 + t * (0.06 * sd + 0.07 * fr + 0.06 * bk)
            z = 1.57 - t * drop - 0.02 * t * sd
            p_ = Vector((math.sin(th) * rad, -math.cos(th) * rad * 0.95 + 0.012, z))
            off = 0.032 + 0.014 * t + 0.010 * t * math.sin(5 * th + 0.7)
            row.append(_wrap_out(p_, off))
        rows.append(row)
    o = grid_obj(_T + "drape", rows, lambda r, c: "cloth_navy", keep_face=lambda r, c: r < reach[c])
    bm_ = bmesh.new(); bm_.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm_, verts=bm_.verts[:], dist=1e-4)
    bm_.to_mesh(o.data); bm_.free()
    ch = add_chain("cloth_thrall_scarf", [Vector((0, -0.19, 1.45)), Vector((0, -0.205, 1.39)),
                                          Vector((0, -0.21, 1.32))], "chest")
    co = np.array([v.co[:] for v in o.data.vertices])
    bw = np.array([ns["body_weights"](Vector(c_)) for c_ in co])
    ang = np.arctan2(co[:, 0], -co[:, 1])
    f = np.clip(np.cos(ang), 0, 1) ** 3 * np.clip((1.47 - co[:, 2]) / 0.10, 0, 1) * 0.8
    u = np.clip((1.44 - co[:, 2]) / 0.12, 0, 1)
    for k in range(len(GN)):
        if bw[:, k].max() > 1e-4:
            g = o.vertex_groups[GN[k]]
            for vi in range(len(co)):
                w = bw[vi, k] * (1 - f[vi])
                if w > 0.003:
                    g.add([vi], float(w), "REPLACE")
    for n_, w in ((ch[0], f * (1 - u)), (ch[1], f * u)):
        g = o.vertex_groups.get(n_) or o.vertex_groups.new(name=n_)
        for vi in np.nonzero(w > 0.003)[0]:
            g.add([int(vi)], float(w[vi]), "REPLACE")
    return o


th_drape = _drape()

# ---------------------------------------------------------------- tunic: torso shell with stains and a rib tear
_stain = set(_rng.sample(_faces(("torso", "upper_arms")), 45))


def _shirt_mat(fi):
    x, y, z = FC[fi]
    if y < -0.04 and 0.030 < x < 0.135 and 1.15 < z < 1.37 + 0.03 * math.sin(x * 60):  # the tear over the ribs
        return "skin_dusk"
    return "shadow" if fi in _stain else "cloth_linen"


th_shirt = _reclear(shell(_T + "shirt", _faces(("torso",)), 0.010, _shirt_mat, smooth=3, clear=0.007), 0.007)
_ex = abs(BV["lowerarm.l"].x)
_sjag = {}


def _sleeve_edge(i):
    x, y, z = FC[i]
    a_ = int((math.atan2(y - BV["upperarm.l"].y, z - BV["upperarm.l"].z) + math.pi) / (2 * math.pi) * 9) + (x > 0) * 9
    if a_ not in _sjag:
        _sjag[a_] = _rng.uniform(-0.05, 0.02)
    return abs(x) < _ex - 0.075 + _sjag[a_]


th_sleeves = shell(_T + "sleeves", _faces(("upper_arms",), _sleeve_edge),
                   lambda s_: 0.014 + 0.014 * _cl((abs(P[s_][0]) - 0.24) / 0.12), _shirt_mat, smooth=2, clear=0.010)
_reclear(th_sleeves, 0.010)


def _strap_path(x):
    """Front from the waist up over the shoulder and down the back to the waist, on the skin."""
    pts = []
    for k in range(9):
        z = 1.00 + 0.45 * k / 8
        loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0)))
        pts.append((loc, nrm))
    for k in range(1, 6):
        y = -0.07 + 0.14 * k / 6
        loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x * 1.15, y, 2.0)), Vector((0, 0, -1)))
        if loc is not None and loc.z < 1.55:
            pts.append((loc, nrm))
    for k in range(8, -1, -1):
        z = 1.00 + 0.45 * k / 8
        loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, 0.5, z)), Vector((0, -1, 0)))
        pts.append((loc, nrm))
    return pts


th_straps = [_strip(_T + f"strap{k}", _strap_path(x), 0.026, 0.017, "leather") for k, x in enumerate((-0.092, 0.118))]
# ribs showing through the tear on the left chest
th_ribs = []
for k in range(4):
    zc = 1.322 - 0.038 * k
    path = []
    for j in range(6):
        x = 0.045 + 0.085 * j / 5
        loc, nrm, _, _ = BODY_BVH.ray_cast(Vector((x, -0.5, zc - 0.030 * (j / 5) ** 1.5)), Vector((0, 1, 0)))
        path.append((loc, nrm))
    th_ribs.append(_strip(_T + f"rib{k}", path, 0.016, 0.014, "skin_pale"))

# ---------------------------------------------------------------- skirt: torn tunic flaps, loincloth, sash
_HC = Vector((0.0, float(BV["hips"].y), 0.0))


def _leg_follow(co, side, z0, fmax, back=False, z_full=0.70):
    """Leg-follow weights (as make_heir_clothes.leg_follow): weight on the upperleg of each leg in `side` for vertices
    over that thigh and in front of it (behind it if back), growing down the panel to `fmax` at mid-thigh, shared
    with the lowerleg below the knee. Returns ({bone: w}, sum)."""
    out, tot = {}, np.zeros(len(co))
    for s_ in side:
        a_, b_ = BV[f"upperleg.{s_}"], BV[f"lowerleg.{s_}"]
        tz = np.clip((a_.z - co[:, 2]) / (a_.z - b_.z), 0, 1.4)
        xt, yt = a_.x + (b_.x - a_.x) * tz, a_.y + (b_.y - a_.y) * tz
        over = np.clip(1 - (np.abs(co[:, 0] - xt) - 0.05) / 0.10, 0, 1)
        gate = np.clip(((co[:, 1] - yt) if back else (yt - co[:, 1])) / 0.06 + 0.5, 0, 1)
        down = np.clip((z0 - co[:, 2]) / (z0 - z_full), 0, 1) ** 0.55
        w = fmax * over * gate * down
        low = w * 0.45 * np.clip((0.58 - co[:, 2]) / 0.25, 0, 1)
        out[f"upperleg.{s_}"] = w - low
        out[f"lowerleg.{s_}"] = low
        tot += w
    sc_ = np.where(tot > 0.95, 0.95 / np.maximum(tot, 1e-9), 1.0)
    for k in out:
        out[k] = out[k] * sc_
    return out, tot * sc_


def _hang(name, a0, a1, z0, hem_fn, mat_fn, chain, leg_share, off0=0.024, bloom=0.12, nrow=7, notch=(0, 0, 1, 2),
          leg_side=None, back=False):
    cols = max(3, int(round((a1 - a0) / math.radians(7.5))))
    hem = [hem_fn(c / cols) + _rng.uniform(-0.04, 0.04) + (0.05 if c % 3 == 1 else 0.0) for c in range(cols + 1)]
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(cols + 1):
            ang = a0 + (a1 - a0) * c / cols
            p0 = Vector((math.sin(ang) * 0.17, -math.cos(ang) * 0.13 + _HC.y, z0))
            top = _wrap_out(p0, off0)
            z = z0 + (hem[c] - z0) * t
            drop = z0 - z
            rd = Vector((top.x - _HC.x, top.y - _HC.y, 0)).normalized()
            q = Vector((top.x, top.y, z)) + rd * (bloom * drop + 0.006 * math.sin(c * 2.3 + r))
            need = off0 + 0.03 * _cl((0.95 - z) / 0.2)
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < need:
                q = loc + nrm * need
            row.append(q)
        rows.append(row)
    tear = {c: nrow - _rng.choice(notch) for c in range(cols)}
    o = grid_obj(name, rows, lambda r, c: mat_fn(r / nrow), keep_face=lambda r, c: r < tear[c])
    mid = cols // 2
    zb = sum(hem) / len(hem)
    nb = 3
    js = []
    for j in range(nb + 1):
        z = z0 + (zb - z0) * j / nb
        rr = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
        js.append(Vector((rows[rr][mid].x, rows[rr][mid].y, z)))
    ch = add_chain(chain, js, "hips")
    co = np.array([v.co[:] for v in o.data.vertices])
    u = np.clip((z0 - co[:, 2]) / max(z0 - zb, 1e-3), 0, 1.3) * nb
    hipw = np.clip(1 - (z0 - co[:, 2]) / 0.07, 0, 1)
    ws, tot = {}, np.zeros(len(co))
    for j in range(nb):
        w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
        if j == 0:
            w = np.where(u < 0.5, 1.0, w)
        if j == nb - 1:
            w = np.where(u > nb - 0.5, 1.0, w)
        ws[ch[j]] = w
        tot += w
    legw, lsum = _leg_follow(co, leg_side or "lr", z0, leg_share, back=back)
    rest = (1 - hipw) * (1 - lsum)
    final = {"hips": hipw}
    for k, w in ws.items():
        final[k] = w / np.maximum(tot, 1e-9) * rest
    for k, w in legw.items():
        final[k] = w * (1 - hipw)
    s_ = sum(final.values())
    for k, w in final.items():
        w = w / np.maximum(s_, 1e-9)
        g = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
        for vi in np.nonzero(w > 0.003)[0]:
            g.add([int(vi)], float(w[vi]), "REPLACE")
    return o


D = math.radians
_tun = lambda t: "shadow" if (t > 0.3 and _rng.random() < 0.05) else "cloth_linen"
# leg-follow (_leg_follow): each front/side flap follows only its own thigh, the back flap both trailing legs, softer
th_flap_r = _hang(_T + "flap_r", D(-112), D(-24), 1.00, lambda c: 0.52 + 0.10 * c, _tun, "cloth_thrall_r", 0.85,
                  leg_side="r")
th_flap_l = _hang(_T + "flap_l", D(24), D(104), 1.00, lambda c: 0.84 - 0.06 * c, _tun, "cloth_thrall_l", 0.85, nrow=4,
                  notch=(0, 0, 1), leg_side="l")
th_flap_b = _hang(_T + "flap_b", D(108), D(252), 1.00, lambda c: 0.74 - 0.10 * c, _tun, "cloth_thrall_b", 0.45,
                  nrow=5, back=True)
# the loincloth in two torn tails, each following its own thigh (one panel between the legs would be crossed by both)
th_loin = [_hang(_T + f"loin_{sd}", D(a0), D(a1), 0.99, hf, lambda t: "cloth_navy", f"cloth_thrall_f{sd}", 0.85,
                 off0=0.031, bloom=0.05, nrow=9, notch=(0, 1, 2, 3), leg_side=sd)
           for sd, a0, a1, hf in (("r", -25, -1, lambda c: 0.44 + 0.05 * c), ("l", 1, 25, lambda c: 0.52 - 0.04 * c))]
th_sash = shell(_T + "sash", _faces(("torso", "legs"), lambda i: FDOM[i] in ("hips", "spine")
                                    and 0.965 < FC[i][2] < 1.06 + 0.012 * math.sin(FC[i][0] * 40)),
                0.040, "cloth_navy", smooth=2, clear=0.036)

# ---------------------------------------------------------------- arms: bare skin, wrist cords, shackle discs
th_arms = _reclear(shell(_T + "arm_skin", _faces(("upper_arms", "forearms")), 0.005, "skin_pale", clear=0.004), 0.004)
th_cords = []
for s_ in "lr":
    a, b = BV[f"lowerarm.{s_}"], BV[f"wrist.{s_}"]
    for k, t in enumerate((0.70, 0.80, 0.90)):
        th_cords.append(_ring(_T + f"cord{k}.{s_}", a, b, t, 0.016, 0.008 + 0.002 * (k % 2), "leather"))


def _disc(s_):
    w = BV[f"wrist.{s_}"]
    sg = 1 if s_ == "l" else -1
    c_ = Vector((w.x - sg * 0.01, w.y, w.z - 0.085))
    n, R, H = 10, 0.046, 0.034
    vs = [c_ + Vector((0, -H / 2, 0))]
    vs += [c_ + Vector((math.cos(2 * math.pi * k / n) * R, -H / 2, math.sin(2 * math.pi * k / n) * R)) for k in range(n)]
    vs += [c_ + Vector((math.cos(2 * math.pi * k / n) * R, H / 2, math.sin(2 * math.pi * k / n) * R)) for k in range(n)]
    vs.append(c_ + Vector((0, H / 2, 0)))
    fs = []
    for k in range(n):
        k1 = (k + 1) % n
        fs.append((0, 1 + k, 1 + k1))
        fs.append((1 + k, 1 + n + k, 1 + n + k1, 1 + k1))
        fs.append((2 * n + 1, 1 + n + k1, 1 + n + k))
    return _rigid(_mk(_T + f"disc.{s_}", vs, fs, ["stone"] * len(fs)), f"wrist.{s_}")


th_disc_l, th_disc_r = _disc("l"), _disc("r")

# ---------------------------------------------------------------- hands: bare skin
th_hands = shell(_T + "hands", _faces(("hands",)), 0.004, "skin_pale", clear=0.003)
decimate(th_hands, 480)
_reclear(th_hands, 0.003)

# ---------------------------------------------------------------- legs: ragged knee shorts over bare shins
_hj = {}


def _short_keep(i):
    x, y, z = FC[i]
    s_ = "l" if x > 0 else "r"
    if z > 0.93:
        return True
    lx, ly = BV[f"lowerleg.{s_}"].x, BV[f"lowerleg.{s_}"].y
    b = int((math.atan2(x - lx, -(y - ly)) + math.pi) / (2 * math.pi) * 10)
    if (s_, b) not in _hj:
        _hj[(s_, b)] = _rng.uniform(-0.05, 0.05)
    base = 0.47 if s_ == "l" else 0.57
    return z > base + _hj[(s_, b)] + 0.03 * math.sin(b * 2.1)


def _short_off(s_):
    x, y, z = P[s_]
    side = 1 if x > 0 else -1
    outw = 0.5 + 0.5 * max(0.0, NRM[s_][0] * side) + 0.3 * max(0.0, -NRM[s_][1])
    return 0.012 + 0.055 * min(outw, 1.0) * _cl((0.84 - z) / 0.32)


th_shorts = _reclear(shell(_T + "shorts", _faces(("legs",), _short_keep), _short_off,
                  lambda fi: "shadow" if (FC[fi][2] < 0.62 and _rng.random() < 0.06) else "cloth_soot",
                  smooth=2, clear=0.009), 0.009)
th_legskin = _reclear(shell(_T + "leg_skin", _faces(("legs",), lambda i: FC[i][2] < 0.70), 0.005, "skin_pale",
                                  clear=0.004), 0.004)


def _spiral(i):
    x, y, z = FC[i]
    if x <= 0 or not (0.17 < z < 0.44):
        return False
    a_ = math.atan2(x - BV["lowerleg.l"].x, -(y - BV["lowerleg.l"].y))
    return ((z / 0.075) + a_ / (2 * math.pi)) % 1.0 < 0.26


th_shin_cord = _helix(_T + "shin_cord", BV["lowerleg.l"], BV["foot.l"], 0.25, 0.80, 2.6, 0.014, 0.009, "leather", n=36)

# ---------------------------------------------------------------- feet: bare, cord bands at the ankles
th_feet = _reclear(shell(_T + "feet", _faces(("feet",)), 0.005, "skin_pale", clear=0.004), 0.004)
th_ankle = [_ring(_T + f"ankle{k}.{s_}", BV[f"lowerleg.{s_}"], BV[f"foot.{s_}"], t, 0.018, 0.009, "leather", n=14)
            for s_ in "lr" for k, t in enumerate((0.86, 0.93))]

# ---------------------------------------------------------------- register
def _n(*objs):
    out = []
    for o in objs:
        out += _n(*o) if isinstance(o, list) else [o.name]
    return out

PIECES += [
    ("head_thrall_skull", "head", "underclothes", _n(th_head, th_sockets, th_eyes, th_pins), ["head_top", "face_upper"],
     {"hides_slots": ["hair"]}),
    ("neck_thrall_scarf", "neck", "cloak", _n(th_mask, th_cowl, th_drape), ["neck", "face_lower"]),
    ("torso_thrall_tunic", "torso", "underclothes", _n(th_shirt, th_sleeves, th_straps, th_ribs), ["torso"]),
    ("skirt_thrall_rags", "skirt", "cloak", _n(th_flap_r, th_flap_l, th_flap_b, th_loin, th_sash), []),
    ("arms_thrall_bare", "arms", "underclothes", _n(th_arms, th_cords, th_disc_l, th_disc_r), ["upper_arms", "forearms"]),
    ("hands_thrall_bare", "hands", "underclothes", _n(th_hands), ["hands"]),
    ("legs_thrall_shorts", "legs", "underclothes", _n(th_shorts, th_legskin, th_shin_cord), ["legs"]),
    ("feet_thrall_bare", "feet", "underclothes", _n(th_feet, th_ankle), ["feet"]),
]
OUTFITS["thrall"] = {"pieces": [p[0] for p in PIECES if "_thrall_" in p[0]], "default_build": {"lean": 0.8}}
FITTED_EXTRA = globals().get("FITTED_EXTRA", {})
FITTED_EXTRA.update({
    "head_thrall_skull": _n(th_head), "neck_thrall_scarf": _n(th_mask, th_cowl),
    "torso_thrall_tunic": _n(th_shirt, th_sleeves, th_straps), "arms_thrall_bare": _n(th_arms, th_cords),
    "hands_thrall_bare": _n(th_hands), "legs_thrall_shorts": _n(th_shorts, th_legskin, th_shin_cord),
    "feet_thrall_bare": _n(th_feet, th_ankle), "skirt_thrall_rags": _n(th_sash)})
log("thrall tris " + str({fn: sum(tri_count(bpy.data.objects[n_]) for n_ in ns_) for fn, _, _, ns_, *_ in PIECES
                            if "_thrall_" in fn}))


def _clear_report():
    out = {}
    for fn, _, _, names, *_ in PIECES:
        if "_thrall_" not in fn:
            continue
        for n_ in names:
            o = bpy.data.objects[n_]
            sd = []
            for v in o.data.vertices:
                loc, nrm, _, _ = BODY_BVH.find_nearest(v.co)
                sd.append(((v.co - loc).dot(nrm), tuple(round(x, 3) for x in v.co)))
            mn = min(sd)
            out[n_] = (round(mn[0] * 1000, 1), sum(1 for d_ in sd if d_[0] < 0), mn[1])
    log("thrall clearance " + str(out))


_clear_report()
