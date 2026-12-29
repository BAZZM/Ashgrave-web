"""CIVILIAN KIT (`civ`): shared, parametric clothing for town NPCs. Exec'd inside make_modular.py's globals.

This file only DEFINES functions (and a few constants). Nothing is built until a later set calls a function, so only
the colour variants an outfit actually uses become pieces / .glb files. Call the functions from a set file that sorts
AFTER face_hair.py (the hair, beard and hat functions use face_hair's head helpers): e.g. town.py, and run e.g.
`MOD_SETS=civ,face_hair,plate,town` (include civ and face_hair always).

Every function returns the piece's FILE NAME (put it in an OUTFITS entry) and builds + registers the piece only once
per argument set (CIV_BUILT caches by file name, so two NPCs asking for the same piece share one .glb).
Objects are prefixed `civ_`, pieces are named `<slot>_civ_<part>[_<colour tag>]`.
Colour arguments are MATERIAL NAMES (see CIV_HEX). The tag in the file name is civ_tag(material):
  cloth_X -> X, robe_charcoal -> charcoal, cloak_slate -> cloakslate, leather_brown -> brown, blood_dark -> blood,
  hair -> dark, hair_grey -> grey, hair_white -> white, anything else -> the material name.
Any material in CIV_HEX may be used (new material added by this kit: hair_white #DCD8D0).

Pieces (slot.layer = equip_key; an outfit may hold one piece per equip_key):
  civ_tunic(col, belt="leather", neck=None, caps=False)
                                                    torso.underclothes  fitted tunic/shirt, belt; neck=<mat>: a V neck;
                                                                        caps=True: short cap sleeves with clean armholes
                                                                        (for bare arms; file name gets _caps)
  civ_vest(col)                                     torso.armour        open-front vest / jerkin to the hips (24 mm)
  civ_sleeves(col, rolled=False)                    arms.underclothes   long sleeves with a cuff; rolled=True: to the
                                                                        elbow with a rolled cuff, bare forearms
  civ_trousers(col)                                 legs.underclothes   plain trousers (hip to mid-shin, under boots)
  civ_boots(col="leather", wraps=None)              feet.underclothes   ankle/shin boots with a turned cuff; wraps=<mat>:
                                                                        low shoes + wrapped shins (cloth + 3 bindings)
  civ_gown(col, hem=0.14, trim=None)                skirt.cloak         long skirt/robe from the waist, 6 columns on
                                                                        cloth chains, fronts ride their own thigh;
                                                                        hem=0.55 gives a short tunic skirt; trim=<mat>
                                                                        colours the bottom band
  civ_apron(col, bib=True, hem=0.42)                skirt.armour        apron: two front columns that ride the thighs,
                                                                        waist tie, optional bib + neck strap. Sits
                                                                        outside civ_gown, so both can be worn
  civ_shawl(col)                                    neck.cloak          cowl + shawl over the shoulders, V to the chest
  civ_cape(col, hem=0.55, torn=True, mantle=False)  neck.cloak          cowl + cloak from the shoulder blades on
                                                                        cloth_* chains; torn=True ragged hem (rag cape);
                                                                        mantle=True adds a shoulder capelet (not with
                                                                        plate pauldrons). Stands 62 mm off the back so
                                                                        it clears torso_plate_cuirass
  civ_hood(col)                                     head.cloak          open hood (face visible, dark lining), its own
                                                                        neck cowl; hides the hair slot
  civ_cap(col)                                      head.cloak          soft felt cap flopping back; hair shows below
                                                                        it (does NOT hide hair; clears civ hair)
  civ_hat(col, band="leather")                      head.cloak          wide-brimmed hat; hair shows (not hidden)
  civ_headscarf(col, hair="hair_white")             head.cloak          headscarf framing the face, a fringe of `hair`
                                                                        at the forehead; hides the hair slot
  civ_hair(style, col="hair")                       hair.cloak          style: "crop" (short, neat), "long" (to the
                                                                        shoulders), "balding" (bare crown + fringe
                                                                        round the back), "bun" (combed back, low bun)
  civ_face_beard(col="hair", length=0.05)           face.underclothes   head_face_base + a beard (moustache, jaw,
                                                                        hanging `length` m below the chin; 0 =
                                                                        short/trimmed). Use instead of head_face_base
Hair colours: hair #2A2320 (dark), hair_grey #8A9098, hair_white #DCD8D0. Hats that show hair clear every civ hair
style (hair <= 20 mm off the scalp, cap/hat >= 26 mm). Long hair under civ_hood/civ_headscarf is hidden (hides_slots).
Layers stack: hood cowl 30 mm < shawl/cape cowl 44-46 mm; apron off the hips 50 mm > gown 26 mm.
"""
import math as _cm
import random as _crnd

import bmesh as _cbm

CIV_BUILT = globals().setdefault("CIV_BUILT", {})
CIV_HEX = {  # every material the kit may use (existing names keep their existing colour)
    "cloth_slate": "#5C6576", "cloth_navy": "#1E2433", "cloth_bone": "#DAD5C8", "steel": "#C2C5C9",
    "ember": "#FF6A1A", "skin": "#4A3730", "leather": "#1C1B1F", "shadow": "#121317", "skin_face": "#C69C7E",
    "eyes": "#1A1A22", "hair": "#2A2320", "hair_grey": "#8A9098", "cloth_linen": "#ECEBE6", "cloth_white": "#F3F1EB",
    "cloth_ash": "#B4B2AC", "cloth_soot": "#4A5560", "cloth_indigo": "#2E3A55", "iron_dark": "#666D7A",
    "blood_dark": "#7A1A14", "bone_ivory": "#E8E0CA", "robe_charcoal": "#3B4050", "cloak_slate": "#3A464B",
    "leather_brown": "#5A4A3C", "paper_bone": "#E9E1CC", "brass_dark": "#5E5838",
    "hair_white": "#DCD8D0",  # NEW (this kit): white hair for the very old (near-white band)
}
_CIV_TAGS = {"robe_charcoal": "charcoal", "cloak_slate": "cloakslate", "leather_brown": "brown", "blood_dark": "blood",
             "hair": "dark", "hair_grey": "grey", "hair_white": "white"}
_cD = _cm.radians
_cV = Vector
_civ_yc = float(BV["spine"].y)


def civ_tag(m):
    return _CIV_TAGS.get(m, m[6:] if m.startswith("cloth_") else m)


def civ_mat(n):
    """Get-or-create material n (colour from CIV_HEX only when it is new) and make it usable by shell/grid_obj."""
    m_ = bpy.data.materials.get(n)
    if m_ is None:
        hexc = CIV_HEX[n]
        m_ = bpy.data.materials.new(n)
        m_.diffuse_color = ns["lin"](hexc)
        m_.use_nodes = True
        b_ = m_.node_tree.nodes.get("Principled BSDF")
        if b_:
            b_.inputs["Base Color"].default_value = ns["lin"](hexc)
            b_.inputs["Roughness"].default_value = 0.9
    MAT[n] = m_
    if n not in MNAMES:
        MNAMES.append(n)
    return n


def _civ_mats(*ns_):
    for n in ns_:
        if n:
            civ_mat(n)


# ================================================================ helpers
def _civ_cl(x, a=0.0, b=1.0):
    return float(min(max(x, a), b))


def _civ_faces(*regs, pred=None):
    return [i for i in range(nF) if REGION[i] in regs and (pred is None or pred(i))]


def _civ_skinw(o):
    for v in o.data.vertices:
        bw = ns["body_weights"](v.co)
        for j in np.nonzero(bw > 1e-3)[0]:
            o.vertex_groups[GN[j]].add([v.index], float(bw[j]), "REPLACE")
    return o


def _civ_setw(o, final):
    s_ = sum(final.values())
    for k, w in final.items():
        w = w / np.maximum(s_, 1e-9)
        g_ = o.vertex_groups.get(k) or o.vertex_groups.new(name=k)
        for vi in np.nonzero(w > 0.003)[0]:
            g_.add([int(vi)], float(w[vi]), "REPLACE")


def _civ_rigid(o, bone):
    o.vertex_groups[bone].add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o


def _civ_weld(o, d=1e-4):
    b_ = _cbm.new(); b_.from_mesh(o.data)
    _cbm.ops.remove_doubles(b_, verts=b_.verts[:], dist=d)
    b_.to_mesh(o.data); b_.free()


def _civ_reclear(o, d, iters=6):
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


def _civ_dec(o, target, clear):
    """Decimate a fitted shell to ~target tris, then put any vertex the collapse pulled in back out to `clear`."""
    if tri_count(o) > target * 1.1:
        decimate(o, target)
    _civ_reclear(o, clear)
    for p_ in o.data.polygons:
        p_.use_smooth = True
    return o


def _civ_mk(name, verts, faces, mats, ref=None, hints=None):
    """Mesh from verts / faces (index tuples) / material per face; all MNAMES slots. ref(point)->inside point: faces
    are turned to face away from it."""
    b_ = _cbm.new()
    vs = [b_.verts.new(_cV(v)) for v in verts]
    made = []
    for k, (f, mt) in enumerate(zip(faces, mats)):
        try:
            bf = b_.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        bf.material_index = MNAMES.index(mt)
        bf.smooth = True
        made.append((bf, hints[k] if hints else None))
    b_.normal_update()
    for bf, h in made:
        if h is not None and bf.normal.dot(h) < 0:
            bf.normal_flip()
    _cbm.ops.delete(b_, geom=[v for v in b_.verts if not v.link_faces], context="VERTS")
    b_.normal_update()
    if ref is not None and not hints:
        for f in b_.faces:
            c_ = f.calc_center_median()
            if f.normal.dot(c_ - ref(c_)) < 0:
                f.normal_flip()
    me = bpy.data.meshes.new(name)
    b_.to_mesh(me); b_.free()
    for mn in MNAMES:
        me.materials.append(MAT[mn])
    return ns["new_obj"](name, me)


def _civ_ribbon(name, pts, width, off, mat, closed=False):
    """A flat band lying on the body along pts (surface points), `width` wide, `off` off the skin (body weights)."""
    wrap_out = ns["wrap_out"]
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
        _civ_weld(o)
    return _civ_skinw(o)


def _civ_ring_trunk(z_of_ang, n=22):
    out = []
    for k in range(n):
        an = 2 * _cm.pi * k / n
        d = _cV((_cm.sin(an), -_cm.cos(an), 0.0))
        z = z_of_ang(an)
        hit, _, _, _ = BODY_BVH.ray_cast(_cV((0, _civ_yc, z)) + d * 0.6, -d)
        out.append(hit if hit is not None else _cV((0, _civ_yc, z)) + d * 0.15)
    return out


def _civ_ring_limb(cen, axis, n=14, r_max=0.3):
    axis = axis.normalized()
    u = axis.cross(_cV((0, 0, 1)) if abs(axis.z) < 0.9 else _cV((1, 0, 0))).normalized()
    w = axis.cross(u)
    out = []
    for k in range(n):
        an = 2 * _cm.pi * k / n
        d = u * _cm.cos(an) + w * _cm.sin(an)
        hit, _, _, _ = BODY_BVH.ray_cast(cen, d, r_max)
        out.append(hit if hit is not None else cen + d * 0.06)
    return out


def _civ_reg(fname, slot, layer, objs, hides, extra=None, fitted=None):
    names = [o.name for o in objs]
    for o in objs:
        o.data.update()
    PIECES.append((fname, slot, layer, names, hides, extra or {}))
    if fitted:
        globals().setdefault("FITTED_EXTRA", {})[fname] = [o.name for o in fitted]
    CIV_BUILT[fname] = sum(tri_count(o) for o in objs if o.name.startswith("civ_"))
    log(f"civ {fname}: {sum(tri_count(o) for o in objs)} tris")
    return fname


# ---------------------------------------------------------------- hanging cloth on chains
def _civ_legfollow(co, side, z0, fmax, back=False, z_full=0.70):
    """As make_heir_clothes.leg_follow: weight on each listed leg for cloth over (in front of / behind) that thigh."""
    out, tot = {}, np.zeros(len(co))
    if not fmax:
        return out, tot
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


def _civ_chain_w(co, ch, ztop, zb):
    nb = len(ch)
    u = np.clip((ztop - co[:, 2]) / max(ztop - zb, 1e-3), 0, 1.3) * nb
    ws, tot = {}, np.zeros(len(co))
    for j, n in enumerate(ch):
        w = np.clip(1 - np.abs(u - (j + 0.5)), 0, 1)
        if j == 0:
            w = np.where(u < 0.5, 1.0, w)
        if j == nb - 1:
            w = np.where(u > nb - 0.5, 1.0, w)
        ws[n] = w; tot += w
    return {k: w / np.maximum(tot, 1e-9) for k, w in ws.items()}


def _civ_panel(name, a0, a1, z0, hem, mat_of, chain, side="lr", leg=0.0, back=False, off0=0.026, bloom=0.11,
               nrow=10, tear=(0,), step=9.0, wave=0.005, seed=1, rad_clear=0.02, leg_z0=None):
    # leg_z0: z the hip band and the leg-follow are measured from (default z0); an apron over a gown uses the gown's
    """A hanging cloth panel round the trunk from angle a0 to a1 (0 = front, +90 = the figure's left), its top at z0,
    hem z = hem(u) per column fraction u. On a 3-bone cloth chain from the hips; `leg` share on the thigh(s) in `side`
    (leg_follow). mat_of(t, c, cols) -> material (t = row fraction). tear: row counts a column may lose."""
    rng = _crnd.Random(seed)
    cols = max(2, int(round((a1 - a0) / _cD(step))))
    hz = [hem(c / cols) for c in range(cols + 1)]
    tops = []
    for c in range(cols + 1):
        an = a0 + (a1 - a0) * c / cols
        d = _cV((_cm.sin(an), -_cm.cos(an), 0))
        h_, _, _, _ = BODY_BVH.ray_cast(_cV((0, _civ_yc, z0)) + d * 0.6, -d)
        tops.append((h_ if h_ is not None else _cV((0, _civ_yc, z0)) + d * 0.15, d))
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c, (h_, d) in enumerate(tops):
            z = z0 + (hz[c] - z0) * t
            drop = z0 - z
            q = _cV((h_.x, h_.y, z)) + d * (off0 + bloom * drop + wave * _cm.sin(c * 2.3 + r) * t)
            need = off0 + rad_clear * _civ_cl((0.95 - z) / 0.2)
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < need:
                q = loc + nrm * need
            row.append(q)
        rows.append(row)
    reach = {c: nrow - rng.choice(tear) for c in range(cols)}
    o = grid_obj(name, rows, lambda r, c: mat_of(r / nrow, c, cols), keep_face=lambda r, c: r < reach[c])
    mid = cols // 2
    zb = sum(hz) / len(hz)
    js = [_cV((rows[0][mid].x, rows[0][mid].y, z0 + (zb - z0) * j / 3)) for j in range(4)]
    for j in range(1, 4):
        rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - js[j].z))
        js[j] = rows[rr_][mid].copy()
    ch = add_chain(chain, js, "hips")
    co = np.array([v.co[:] for v in o.data.vertices])
    hipw = np.clip(1 - ((leg_z0 or z0) - co[:, 2]) / 0.07, 0, 1)
    ws = _civ_chain_w(co, ch, z0, zb)
    legw, lsum = _civ_legfollow(co, side, leg_z0 or z0, leg, back=back)
    rest = (1 - hipw) * (1 - lsum)
    final = {"hips": hipw}
    for k, w in ws.items():
        final[k] = w * rest
    for k, w in legw.items():
        final[k] = w * (1 - hipw)
    _civ_setw(o, final)
    return o


# ---------------------------------------------------------------- the back profile (for capes)
_CIV_BACK = {}


def _civ_back_y(x, z):
    """y of a surface that falls straight down the back from the shoulder blades (never into the small of the back)."""
    if not _CIV_BACK:
        cz = [1.47 - 0.01 * k for k in range(140)]
        cx = list(np.linspace(-0.22, 0.22, 23))
        bk = np.full((len(cx), len(cz)), -1.0)
        for i, x_ in enumerate(cx):
            for j, z_ in enumerate(cz):
                h_ = BODY_BVH.ray_cast(_cV((x_, 0.6, z_)), _cV((0, -1, 0)))[0]
                bk[i, j] = h_.y if h_ is not None else -1.0
        prof = np.maximum.accumulate(np.maximum.reduce([np.roll(bk, s_, axis=0) for s_ in (-1, 0, 1)]), axis=1)
        _CIV_BACK.update(cz=cz, cx=cx, prof=prof)
    cz, cx, prof = _CIV_BACK["cz"], _CIV_BACK["cx"], _CIV_BACK["prof"]
    col = np.array([np.interp(-z, [-q for q in cz], prof[i]) for i in range(len(cx))])
    return float(np.interp(max(-0.22, min(0.22, x)), cx, col))


# ---------------------------------------------------------------- head helpers (need face_hair.py loaded)
def _civ_head_pt(z, th, off):
    """The head/neck surface point at height z, azimuth th (deg, 0 = front, + = figure's left), `off` out."""
    t = _cm.radians(th)
    loc, nrm = _fh_hit(_cV((0.0, 0.0, z)), _cV((_cm.sin(t), -_cm.cos(t), 0.0)), 0.07)
    return _fh_clear(loc + nrm.normalized() * off, off * 0.85)


def _civ_recolor(o, col):
    civ_mat(col)
    for i in range(len(o.data.materials)):
        if o.data.materials[i] is not None and o.data.materials[i].name == "hair":
            o.data.materials[i] = MAT[col]
    return o


def _civ_dome(name, pole, ztab, rings, mat_of, ncol=24, clear=0.024, push=None):
    """A cap over the scalp (face_hair's hair_cap geometry): rings [(t, off)] from `pole` (t=0) to the line ztab
    (t=1). mat_of(ring_index, col) -> material. push(co, t, a) -> co. Rigid to head."""
    pole = pole.normalized()
    verts = [_fh_scalp(pole, rings[0][1])]
    rix = []
    for k, (t, off) in enumerate(rings):
        ring = []
        for j in range(ncol):
            a = j * 360.0 / ncol
            d = pole.slerp(_fh_bdir(a, ztab), t).normalized() if t > 0 else pole
            co = _fh_scalp(d, off)
            if push:
                co = push(co, t, a)
            ring.append(len(verts))
            verts.append(_fh_clear(co, clear))
        rix.append(ring)
    faces, mats = [], []
    for j in range(ncol):
        faces.append((0, rix[0][(j + 1) % ncol], rix[0][j])); mats.append(mat_of(0, j))
    for k in range(len(rix) - 1):
        for j in range(ncol):
            j1 = (j + 1) % ncol
            faces.append((rix[k][j], rix[k][j1], rix[k + 1][j1], rix[k + 1][j])); mats.append(mat_of(k + 1, j))
    o = _civ_mk(name, verts, faces, mats, ref=lambda c_: _HC)
    return _civ_rigid(o, "head"), verts, rix


# ================================================================ TORSO
def civ_tunic(col="cloth_ash", belt="leather", neck=None, caps=False):
    """Fitted tunic/shirt over the torso region (10 mm), a V neck in `neck` colour, a belt at the waist."""
    fn = f"torso_civ_tunic_{civ_tag(col)}" + ("" if belt == "leather" else f"_{civ_tag(belt)}") + ("_caps" if caps else "")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, belt, neck)
    nm = "civ_" + fn.split("_civ_", 1)[1]

    def mat(fi):
        x, y, z = FC[fi]
        if neck and y < _civ_yc - 0.03 and z > 1.36 and abs(x) < 0.010 + (z - 1.36) * 0.35:
            return neck
        return col

    xc = 0.240  # caps=True: short cap sleeves ending on a clean ring at |x| = xc, for bare arms (no civ_sleeves)
    fs = _civ_faces("torso") + (_civ_faces("upper_arms", pred=lambda i: abs(FC[i][0]) < xc - 0.008) if caps else [])
    # the cap stands further off over the top of the shoulder: skinned near the shoulder joint, an offset shell
    # shrinks toward the joint as the arm comes down (Idle), and thin, the body would show through there
    cap_off = lambda s_: 0.010 + _civ_cl((abs(P[s_][0]) - 0.11) / 0.08) * (0.008 + 0.014 * max(0.0, float(NRM[s_][2])))
    t = shell(nm, fs, cap_off if caps else 0.010, mat, smooth=3,
              clear=0.007)
    b_ = _cbm.new(); b_.from_mesh(t.data)
    for bv in b_.verts:
        if caps and bv.is_boundary and abs(bv.co.x) > 0.20:
            sg = 1 if bv.co.x > 0 else -1
            q = _cV((sg * xc, bv.co.y, bv.co.z))
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            bv.co = loc + nrm * 0.016
    b_.to_mesh(t.data); b_.free()
    _civ_dec(t, 1400 if caps else 760, 0.008)
    objs = [t]
    if belt:
        objs.append(_civ_ribbon(nm + "_belt", _civ_ring_trunk(lambda an: 1.025 - 0.012 * _cm.cos(an), 22), 0.036,
                                0.019, belt, closed=True))
    return _civ_reg(fn, "torso", "underclothes", objs, ["torso"], fitted=objs)


def civ_vest(col="leather_brown"):
    """Open-front vest/jerkin over a tunic: torso armour layer (24 mm), from the hips to the shoulders."""
    fn = f"torso_civ_vest_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)

    def keep(i):
        x, y, z = FC[i]
        if z < 0.985:
            return False
        if y < _civ_yc and abs(x) < min(0.030 + max(0.0, z - 1.22) * 0.42, 0.095):
            return False  # the open front, widening into lapels toward the neck
        return True

    v = shell("civ_vest_" + civ_tag(col), _civ_faces("torso", pred=keep), 0.024, col, smooth=3, clear=0.020)
    b_ = _cbm.new(); b_.from_mesh(v.data)  # a clean straight lapel line instead of the body's face-by-face stair
    nsnap = 0
    for bv in b_.verts:
        x, y, z = bv.co
        lx = min(0.030 + max(0.0, z - 1.22) * 0.42, 0.095)  # the lapel runs straight up into the collar
        if bv.is_boundary and y < _civ_yc - 0.04 and abs(x) < (0.15 if z < 1.42 else 0.12) and 1.0 < z < 1.50:
            nx = (1 if x > 0 else -1) * (lx + 0.004)
            h_, _, _, _ = BODY_BVH.ray_cast(_cV((nx, -0.6, z)), _cV((0, 1, 0)))
            if h_ is not None:
                bv.co = ns["wrap_out"](h_, 0.024)
                bv.co.x, bv.co.z = nx, z
            nsnap += 1
        if bv.is_boundary and z < 1.02:
            bv.co.z = 0.990
    b_.to_mesh(v.data); b_.free()
    log(f"civ vest: {nsnap} lapel vertices snapped")
    _civ_dec(v, 520, 0.022)
    return _civ_reg(fn, "torso", "armour", [v], [], fitted=[v])


# ================================================================ ARMS
def civ_sleeves(col="cloth_ash", rolled=False):
    """Long sleeves (upper arm + forearm, cuff at the wrist) or rolled to just past the elbow (bare forearms)."""
    fn = f"arms_civ_{'rolled' if rolled else 'sleeves'}_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    nm = "civ_" + fn.split("_civ_", 1)[1]
    el = abs(BV["lowerarm.l"].x)
    if rolled:
        fs = _civ_faces("upper_arms", pred=lambda i: abs(FC[i][0]) < el + 0.045)
        s = shell(nm, fs, 0.011, col, smooth=2, clear=0.008)
        cuffs = []
        for sd in "lr":
            a_, b_ = BV[f"lowerarm.{sd}"], BV[f"wrist.{sd}"]
            t_ = 0.040 / (abs(b_.x) - abs(a_.x))
            cuffs.append(_civ_ribbon(f"{nm}_cuff_{sd}", _civ_ring_limb(a_.lerp(b_, t_), b_ - a_), 0.034, 0.020, col,
                                     closed=True))
        hides = []
    else:
        s = shell(nm, _civ_faces("upper_arms", "forearms"), lambda s_: 0.010 + 0.002 * (abs(P[s_][0]) > el), col,
                  smooth=2, clear=0.008)
        cuffs = []
        for sd in "lr":
            a_, b_ = BV[f"lowerarm.{sd}"], BV[f"wrist.{sd}"]
            cuffs.append(_civ_ribbon(f"{nm}_cuff_{sd}", _civ_ring_limb(a_.lerp(b_, 0.86), b_ - a_), 0.040, 0.019, col,
                                     closed=True))
        hides = ["upper_arms", "forearms"]
    _civ_dec(s, 520 if rolled else 680, 0.009)
    objs = [s] + cuffs
    return _civ_reg(fn, "arms", "underclothes", objs, hides, fitted=objs)


# ================================================================ LEGS / FEET
def civ_trousers(col="cloth_soot"):
    fn = f"legs_civ_trousers_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    t = shell("civ_trousers_" + civ_tag(col), _civ_faces("legs"), 0.010, col, smooth=2, clear=0.007)
    _civ_dec(t, 700, 0.008)
    return _civ_reg(fn, "legs", "underclothes", [t], ["legs"], fitted=[t])


def civ_boots(col="leather", wraps=None):
    """Boots over the feet region (to mid-shin) with a turned cuff; wraps=<mat>: low shoes and wrapped shins."""
    fn = f"feet_civ_{'boots' if not wraps else 'shoewraps'}_{civ_tag(col)}" + (f"_{civ_tag(wraps)}" if wraps else "")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, wraps)
    nm = "civ_" + fn.split("_civ_", 1)[1]
    toe_y = float(BV["toes.l"].y)

    def mat(fi):
        if not wraps:
            return col
        x, y, z = FC[fi]
        return col if (z < 0.105 or y < toe_y + 0.02) else wraps

    b = shell(nm, _civ_faces("feet"), lambda s_: 0.004 if NRM[s_][2] < -0.6 else 0.012, mat, smooth=1, clear=0.004)
    _civ_dec(b, 420, 0.004)
    objs = [b]
    for sd in "lr":
        a_, f_ = BV[f"lowerleg.{sd}"], BV[f"foot.{sd}"]
        rings = ((0.245, 0.034, 0.021, col),) if not wraps else \
            ((0.245, 0.022, 0.018, "leather"), (0.195, 0.016, 0.017, "leather"), (0.145, 0.016, 0.017, "leather"))
        for k, (z, wd, off, mt) in enumerate(rings):
            t_ = (a_.z - z) / (a_.z - f_.z)
            objs.append(_civ_ribbon(f"{nm}_ring{k}_{sd}", _civ_ring_limb(a_.lerp(f_, t_), f_ - a_, 14, 0.15), wd, off,
                                    mt, closed=True))
    return _civ_reg(fn, "feet", "underclothes", objs, ["feet"], fitted=objs)


# ================================================================ SKIRT SLOT
def civ_gown(col="robe_charcoal", hem=0.14, trim=None):
    """Long skirt/robe from the waist in 6 columns (front L/R ride their own thigh, sides, back L/R), on chains."""
    fn = f"skirt_civ_{'gown' if hem < 0.4 else 'skirt'}_{civ_tag(col)}" + (f"_{civ_tag(trim)}" if trim else "")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, trim)
    nm = "civ_" + fn.split("_civ_", 1)[1]
    z0 = 1.00
    mat = lambda t, c, n: trim if (trim and t > 0.88) else col
    nr = 12 if hem < 0.4 else 7
    # neighbouring columns overlap by 10-14 deg, the outer one a few mm further out, so a leg swinging forward
    # or back opens no gap through to the trousers
    spec = [("fl", -2, 66, "l", 0.85, False, lambda u: hem + 0.01 * u, 0.0),
            ("fr", -66, 2, "r", 0.85, False, lambda u: hem + 0.01 * (1 - u), 0.004),
            ("sl", 56, 124, "l", 0.55, False, lambda u: hem + 0.01, 0.008),
            ("sr", -124, -56, "r", 0.55, False, lambda u: hem + 0.01, 0.008),
            ("bl", 114, 186, "l", 0.6, True, lambda u: hem, 0.0), ("br", -186, -114, "r", 0.6, True, lambda u: hem, 0.004)]
    objs = []
    for k, (tg, a0, a1, side, lg, bk, hf, dz) in enumerate(spec):
        objs.append(_civ_panel(f"{nm}_{tg}", _cD(a0), _cD(a1), z0, hf, mat, f"cloth_{nm}_{tg}", side=side, leg=lg,
                               back=bk, off0=0.026 + dz, bloom=0.10 if hem < 0.4 else 0.16, nrow=nr, step=10.0,
                               seed=k))
    objs.append(_civ_ribbon(nm + "_band", _civ_ring_trunk(lambda an: z0 + 0.012, 22), 0.034, 0.028, col, closed=True))
    return _civ_reg(fn, "skirt", "cloak", objs, [])


def civ_apron(col="leather", bib=True, hem=0.42):
    """Apron: two front columns from the waist riding the thighs, a waist tie, an optional bib with a neck strap.
    skirt.armour, so it can be worn over civ_gown (it stands 50 mm off the hips, the gown 26 mm)."""
    fn = f"skirt_civ_apron_{civ_tag(col)}" + ("" if bib else "_nobib")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    nm = "civ_" + fn.split("_civ_", 1)[1]
    z0 = 1.03
    objs = []
    for k, (tg, a0, a1, side) in enumerate((("l", 0, 40, "l"), ("r", -40, 0, "r"))):
        objs.append(_civ_panel(f"{nm}_{tg}", _cD(a0), _cD(a1), z0, lambda u: hem, lambda t, c, n: col,
                               f"cloth_{nm}_{tg}", side=side, leg=0.85, off0=0.060, bloom=0.10, nrow=8, leg_z0=1.00,
                               step=10.0, seed=10 + k, wave=0.002))
    objs.append(_civ_ribbon(nm + "_tie", _civ_ring_trunk(lambda an: z0 + 0.008, 22), 0.026, 0.032, col,
                            closed=True))
    if bib:
        rows = []
        for z in (1.04, 1.12, 1.20, 1.28, 1.36):
            hw = 0.105 - 0.025 * (z - 1.04) / 0.32
            row = []
            for x in np.linspace(-hw, hw, 7):
                h_, _, _, _ = BODY_BVH.ray_cast(_cV((x, -0.6, z)), _cV((0, 1, 0)))
                row.append(ns["wrap_out"](h_, 0.034))
            rows.append(row)
        bo = grid_obj(nm + "_bib", rows, lambda r, c: col)
        _civ_reclear(bo, 0.030)
        objs.append(_civ_skinw(bo))
        for sg in (1, -1):  # the neck strap: from the bib's top corner up round the side of the neck
            p0 = rows[-1][-1 if sg > 0 else 0]
            pts = [p0.lerp(_cV((sg * 0.075, -0.035, 1.47)), k / 4) for k in range(5)]
            pts += [_cV((sg * 0.07 * (1 - k / 4) + sg * 0.01, -0.035 + 0.11 * k / 4, 1.47 + 0.02 * k / 4))
                    for k in range(1, 5)]
            pts = [ns["wrap_out"](p_, 0.0) for p_ in pts]
            objs.append(_civ_ribbon(f"{nm}_strap_{'l' if sg > 0 else 'r'}", pts, 0.020, 0.034, col))
    return _civ_reg(fn, "skirt", "armour", objs, [])


# ================================================================ NECK SLOT
def _civ_cowl(name, col, off):
    return shell(name, _civ_faces("neck"), off, col, smooth=3, clear=off - 0.008)


def civ_shawl(col="cloth_ash"):
    """A shawl: a cowl round the neck and a drape over both shoulders, in a V to the chest, fringed hem."""
    fn = f"neck_civ_shawl_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    nm = "civ_shawl_" + civ_tag(col)
    cowl = _civ_cowl(nm + "_cowl", col, 0.044)
    ncol, nrow = 28, 5
    rows = []
    for r in range(nrow + 1):
        t = r / nrow
        row = []
        for c in range(ncol + 1):
            th = 2 * _cm.pi * c / ncol
            fr, bk, sd = max(0.0, _cm.cos(th)), max(0.0, -_cm.cos(th)), _cm.sin(th) ** 2
            drop = 0.21 * fr ** 2.5 + 0.10 * sd + 0.17 * bk ** 2
            rad = 0.085 + t * (0.17 * sd + 0.10 * fr + 0.11 * bk)
            z = 1.565 - t * drop - 0.03 * t * sd
            p_ = _cV((_cm.sin(th) * rad, -_cm.cos(th) * rad * 0.95 + 0.012, z))
            off = 0.046 + 0.022 * t + 0.008 * t * _cm.sin(5 * th + 1.3)
            row.append(ns["wrap_out"](p_, off))
        rows.append(row)
    d = grid_obj(nm + "_drape", rows, lambda r, c: col, keep_face=lambda r, c: r < nrow - 1 or c % 2 == 0)
    _civ_weld(d)
    _civ_skinw(d)
    return _civ_reg(fn, "neck", "cloak", [cowl, d], ["neck"], fitted=[cowl])


def civ_cape(col="cloth_navy", hem=0.55, torn=True, mantle=False):
    """A cloak / rag cape hanging from the shoulder blades on two 3-bone chains, with a neck cowl; torn ragged hem;
    mantle=True adds a shoulder capelet (not with pauldrons). Stands well off the back (clears a cuirass)."""
    fn = f"neck_civ_{'ragcape' if torn else 'cloak'}_{civ_tag(col)}" + ("_mantle" if mantle and torn else "")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    nm = "civ_" + fn.split("_civ_", 1)[1]
    rng = _crnd.Random(31)
    cowl = _civ_cowl(nm + "_cowl", col, 0.046)
    objs = [cowl]
    off = 0.062
    ztop = 1.44

    def half(sd, sg, cols=8, nrow=11, half_w=0.17, spread=0.70, bloom=0.10):
        hm = []
        for c in range(cols + 1):
            u = c / cols
            h = hem + 0.04 * u ** 2
            if torn:
                h += rng.uniform(-0.03, 0.03) + (0.09 if c % 2 else -0.02)
            hm.append(h)
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(cols + 1):
                u = c / cols
                x0 = sg * u * half_w
                z = ztop + (hm[c] - ztop) * t
                x = x0 * (1 + spread * t ** 1.2)
                y = _civ_back_y(x0, z) + off + bloom * t ** 1.4 + 0.012 * _cm.sin(c * 2.2 + 0.6) * t ** 0.7
                y -= (0.10 if mantle else 0.05) * u ** 2.2 * (0.35 + 0.65 * t)
                q = _cV((x, y, z))
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < off - 0.01:
                    q = loc + nrm * (off - 0.01)
                row.append(q)
            rows.append(row)
        tear = {c: nrow - (rng.choice((0, 0, 1, 1, 2)) if torn else 0) for c in range(cols)}
        o = grid_obj(f"{nm}_{sd}", rows, lambda r, c: col, keep_face=lambda r, c: r < tear[c])
        zb = sum(hm) / len(hm)
        mid = cols // 2
        js = []
        for j in range(4):
            z = ztop - 0.04 + (zb + 0.06 - ztop + 0.04) * j / 3
            rr_ = min(range(nrow + 1), key=lambda r: abs(rows[r][mid].z - z))
            js.append(_cV((rows[rr_][mid].x, rows[rr_][mid].y, z)))
        ch = add_chain(f"cloth_{nm}_{sd}", js, "chest")
        co = np.array([v.co[:] for v in o.data.vertices])
        topw = np.clip(1 - (ztop - co[:, 2]) / 0.10, 0, 1)
        hipw = 0.45 * np.clip((1.15 - co[:, 2]) / 0.55, 0, 1) * (1 - topw)  # the hem partly on the hips: no streaming
        ws = _civ_chain_w(co, ch, ztop, zb)
        final = {"chest": topw, "hips": hipw}
        for k, w in ws.items():
            final[k] = w * (1 - topw - hipw)
        _civ_setw(o, final)
        return o

    objs += [half("l", 1), half("r", -1)]
    # the top edge: a yoke from the cowl to the cape's top, across the upper back
    rows = []
    for z in (1.535, 1.49, ztop):
        row = []
        for x in np.linspace(-0.17, 0.17, 9):
            xx = x * (0.55 + 0.45 * (1.535 - z) / (1.535 - ztop))
            y = _civ_back_y(xx, max(z, 1.47)) + off * (0.75 + 0.25 * (1.535 - z) / (1.535 - ztop))
            q = _cV((xx, y, z))
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < 0.046:
                q = loc + nrm * 0.046
            row.append(q)
        rows.append(row)
    yoke = grid_obj(nm + "_yoke", rows, lambda r, c: col)
    objs.append(_civ_rigid(yoke, "chest"))
    if mantle:  # a shoulder capelet, closed in front
        ncol, nrow = 28, 3
        rows = []
        for r in range(nrow + 1):
            t = r / nrow
            row = []
            for c in range(ncol + 1):
                th = 2 * _cm.pi * c / ncol
                fr, bk, sd = max(0.0, _cm.cos(th)), max(0.0, -_cm.cos(th)), _cm.sin(th) ** 2
                drop = 0.13 * fr + 0.09 * sd + 0.13 * bk
                rad = 0.090 + t * (0.19 * sd + 0.07 * fr + 0.09 * bk)
                p_ = _cV((_cm.sin(th) * rad, -_cm.cos(th) * rad * 0.95 + 0.012, 1.56 - t * drop))
                row.append(ns["wrap_out"](p_, 0.050 + 0.030 * t + 0.006 * t * _cm.sin(6 * th)))
            rows.append(row)
        m_ = grid_obj(nm + "_mantle", rows, lambda r, c: col)
        _civ_weld(m_)
        objs.append(_civ_skinw(m_))
    return _civ_reg(fn, "neck", "cloak", objs, ["neck"], fitted=[cowl])


# ================================================================ HEAD SLOT
def civ_hood(col="cloth_soot"):
    """An open hood: the face stays visible, a dark lining frames it; its own cowl round the neck. Hides hair."""
    fn = f"head_civ_hood_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    nm = "civ_hood_" + civ_tag(col)

    def push(co, s_):
        x, y, z = co
        if z > 1.66:  # a short brim forward over the brow
            co.y -= 0.022 * _civ_cl((z - 1.66) / 0.14) * _civ_cl(1.0 - max(y + 0.02, 0) / 0.09)
        if y > -0.02 and z > 1.60:  # roomy at the back
            co.y += 0.030
        co.z += 0.050 * max(0.0, (z - 1.74) / 0.09) ** 1.5  # a soft point
        co.y += 0.020 * max(0.0, (z - 1.77) / 0.08) ** 1.5
        co.x *= 1.0 + 0.12 * max(0.0, 1.0 - abs(z - 1.66) / 0.12)
        return co

    hf = [i for i in range(nF) if cls[i] == "hood"]
    hood = shell(nm, hf, lambda s_: 0.042 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, col, push=push, smooth=3,
                 clear=0.034)
    lining = shell(nm + "_lining", hf, lambda s_: 0.028 + 0.012 * max(0.0, P[s_][2] - 1.70) / 0.1, "shadow",
                   push=push, smooth=3, clear=0.020)
    for p_ in lining.data.polygons:
        p_.flip()
    cowl = _civ_cowl(nm + "_cowl", col, 0.030)
    return _civ_reg(fn, "head", "cloak", [hood, lining, cowl], ["head_top", "neck"], {"hides_slots": ["hair"]},
                    fitted=[hood, cowl])


def civ_headscarf(col="cloth_ash", hair="hair_white"):
    """A headscarf over the head and the sides of the face, a fringe of `hair` showing at the forehead."""
    fn = f"head_civ_headscarf_{civ_tag(col)}" + ("" if hair == "hair_white" else f"_{civ_tag(hair)}")
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, hair)
    nm = "civ_" + fn.split("_civ_", 1)[1]

    def keep(i):
        x, y, z = FC[i]
        return cls[i] == "hood" and not (y < -0.03 and z < 1.795 and abs(x) < 0.070)

    def push(co, s_):
        if co.y > 0.0 and co.z > 1.62:  # a little fuller behind, gathered at the nape
            co.y += 0.012 * _civ_cl((co.z - 1.62) / 0.08)
        return co

    sc_ = shell(nm, [i for i in range(nF) if keep(i)], 0.024, col, push=push, smooth=3, clear=0.020)
    ths = list(range(-50, 51, 10))
    zs = [1.770, 1.786, 1.800]
    rows = [[_civ_head_pt(z, th, 0.011 + 0.002 * k) for th in ths] for k, z in enumerate(zs)]
    fr = grid_obj(nm + "_fringe", rows, lambda r, c: hair)
    _civ_rigid(fr, "head")
    return _civ_reg(fn, "head", "cloak", [sc_, fr], ["head_top"], {"hides_slots": ["hair"]}, fitted=[sc_])


def civ_cap(col="blood_dark"):
    """A soft felt cap flopping back over the crown with a rolled band; hair shows below it (not hidden)."""
    fn = f"head_civ_cap_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col)
    zt = [(0, 1.786), (50, 1.770), (90, 1.745), (140, 1.700), (180, 1.685)]
    rings = [(0.18, 0.038), (0.36, 0.034), (0.54, 0.030), (0.72, 0.028), (0.86, 0.028), (1.0, 0.034), (1.0, 0.027)]

    def push(co, t, a):
        k = _civ_cl(1 - t / 0.5)
        return co + _cV((0, 0.045 * k, 0.012 * k))  # the crown flops back

    o, _, _ = _civ_dome("civ_cap_" + civ_tag(col), _cV((0, 0.25, 1)), zt, rings, lambda k, j: col, push=push,
                        clear=0.026)
    return _civ_reg(fn, "head", "cloak", [o], [])


def civ_hat(col="leather_brown", band="leather"):
    """A wide-brimmed hat: a round crown with a band and a drooping brim. Hair shows below it (not hidden)."""
    fn = f"head_civ_hat_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, band)
    zt = [(0, 1.792), (90, 1.775), (180, 1.755)]
    n = 24
    base = [_fh_clear(_fh_scalp(_fh_bdir(j * 360.0 / n, zt), 0.030), 0.028) for j in range(n)]
    zb = sum(p_.z for p_ in base) / n
    ys = [p_.y for p_ in base]
    cy, rx, ry = (max(ys) + min(ys)) / 2, max(abs(p_.x) for p_ in base), (max(ys) - min(ys)) / 2
    sc0 = max(_cm.sqrt((p_.x / rx) ** 2 + ((p_.y - cy) / ry) ** 2) for p_ in base)

    def ring(s_, d, z):
        out = []
        for j in range(n):
            a = _cm.radians(j * 360.0 / n)
            out.append(_cV(((rx * s_ + d) * _cm.sin(a), cy - (ry * s_ + d) * _cm.cos(a), z)))
        return out

    def clear_ok(s_):
        for z, f in ((zb, 1.0), (zb + 0.030, 0.985), (zb + 0.075, 0.95)):
            for q in ring(s_ * f, 0.0, z):
                loc, nrm, _, _ = BODY_BVH.find_nearest(q)
                if (q - loc).dot(nrm) < 0.028:
                    return False
        return True

    s_ = sc0
    while not clear_ok(s_) and s_ < sc0 * 1.6:
        s_ += 0.02
    rings = [
        [q - _cV((0, 0, 0.026)) for q in ring(s_, 0.112, zb)],   # brim edge, drooping
        [q - _cV((0, 0, 0.008)) for q in ring(s_, 0.056, zb)],   # brim middle
        ring(s_, 0.0, zb),                                       # band bottom
        ring(s_ * 0.985, 0.0, zb + 0.030),                       # band top
        ring(s_ * 0.95, 0.0, zb + 0.075),                        # crown wall top
        ring(s_ * 0.78, 0.0, zb + 0.093),                        # crown top edge
    ]
    verts = [p_ for r in rings for p_ in r] + [_cV((0.0, cy, zb + 0.098))]
    faces, mats = [], []
    for k in range(len(rings) - 1):
        for j in range(n):
            j1 = (j + 1) % n
            faces.append((k * n + j, k * n + j1, (k + 1) * n + j1, (k + 1) * n + j))
            mats.append(band if k == 2 else col)
    c_i = len(verts) - 1
    L = (len(rings) - 1) * n
    for j in range(n):
        faces.append((L + (j + 1) % n, L + j, c_i)); mats.append(col)
    o = _civ_mk("civ_hat_" + civ_tag(col), verts, faces, mats)
    if o.data.polygons[-1].normal.z < 0:  # one consistent winding: flip all so the crown top faces up
        for p_ in o.data.polygons:
            p_.flip()
    for k, p_ in enumerate(o.data.polygons):
        p_.use_smooth = k >= 2 * n  # a crisp brim, a soft crown
    _civ_rigid(o, "head")
    return _civ_reg(fn, "head", "cloak", [o], [])


# ================================================================ HAIR SLOT
_CIV_CROP_Z = [(0, 1.776), (30, 1.770), (55, 1.754), (75, 1.722), (92, 1.662), (110, 1.630), (150, 1.612),
               (180, 1.606)]


def _civ_crop_off(t, ridge, j, rr):
    return 0.009 + 0.006 * (1.0 - t) ** 1.5 + (0.004 * rr if ridge else 0.0)


def _civ_long_off(t, ridge, j, rr):
    """Long hair's cap: combed clumps from the crown, a parting down the front (column 0)."""
    if j in (0, 23):
        return 0.008 + 0.004 * (1.0 - t)
    return 0.010 + 0.007 * (1.0 - t) ** 1.5 + (0.008 * rr if ridge else 0.0)


def civ_hair(style="crop", col="hair"):
    """Hair styles (rigid to head unless long): crop, long, balding, bun. Colours: hair, hair_grey, hair_white."""
    fn = f"hair_civ_{style}_{civ_tag(col)}"
    if fn in CIV_BUILT:
        return fn
    _civ_mats(col, "skin_face")
    nm = "civ_" + fn.split("_civ_", 1)[1]
    objs, hides = [], ["head_top"]
    if style in ("crop", "long"):
        long_ = style == "long"
        cap = hair_cap(nm + "_cap", _cV((0.0, 0.12, 1.0)), _CIV_CROP_Z, [0.16, 0.33, 0.50, 0.66, 0.80, 0.91, 1.0],
                       _civ_long_off if long_ else _civ_crop_off, swirl=0.0 if long_ else 10.0,
                       jitter=0.0 if long_ else 3.0, seed=5)
        objs.append(_civ_recolor(cap, col))
    if style == "long":  # clumped strands from the hairline round the sides and back, a staggered ragged hem
        rng = _crnd.Random(8)
        sv, sf = [], []
        az = list(range(62, 299, 11))
        for k, a in enumerate(az):
            a_ = a + rng.uniform(-2.5, 2.5)
            s_a = abs(((a_ + 180) % 360) - 180)                  # 0 front .. 180 back
            hem = 1.49 - 0.06 * _civ_cl((s_a - 70) / 90) - rng.choice((0.0, 0.035, 0.07)) + rng.uniform(-0.01, 0.01)
            d = _cV((0.0, 0.12, 1.0)).normalized().slerp(_fh_bdir(a_, _CIV_CROP_Z), 0.80).normalized()
            top = _fh_scalp(d, 0.016)
            out = _cV((top.x, top.y - 0.01, 0.0)).normalized()
            side = _cV((0, 0, 1)).cross(out).normalized()
            lift = 0.006 if k % 2 else 0.0                       # alternate strands sit over their neighbours
            nr = 5
            i0 = len(sv)
            for r in range(nr + 1):
                t = r / nr
                z = top.z + (hem - top.z) * t
                p_ = _cV((top.x, top.y, z)) + out * (0.004 + lift + 0.030 * t ** 0.8)
                w = 0.044 * (1 - 0.7 * t)
                for q in (p_ - side * w / 2, p_ + out * (0.009 * (1 - 0.4 * t)), p_ + side * w / 2):
                    sv.append(_fh_clear(q, 0.016 + 0.010 * t + lift))
            for r in range(nr):
                b0, b1 = i0 + 3 * r, i0 + 3 * (r + 1)
                sf += [(b0, b0 + 1, b1 + 1, b1), (b0 + 1, b0 + 2, b1 + 2, b1 + 1)]
            tip = sv[i0 + 3 * nr + 1] + _cV((0, 0, -0.025))
            sv.append(tip)
            b1 = i0 + 3 * nr
            sf += [(b1, b1 + 1, len(sv) - 1), (b1 + 1, b1 + 2, len(sv) - 1)]
        st = _civ_mk(nm + "_strands", sv, sf, [col] * len(sf), ref=lambda c_: _cV((0.0, 0.01, c_.z)))
        _civ_reclear(st, 0.014, iters=10)
        co = np.array([v.co[:] for v in st.data.vertices])
        wc = 0.55 * np.clip((1.64 - co[:, 2]) / 0.16, 0, 1)
        _civ_setw(st, {"head": 1 - wc, "chest": wc})
        objs.append(st)
    if style == "balding":  # a bare crown (skin cap) and a fringe round the back and sides
        sk, _, _ = _civ_dome(nm + "_scalp", _cV((0, 0.05, 1)), [(0, 1.776), (60, 1.758), (100, 1.735), (180, 1.700)],
                             [(0.2, 0.009), (0.45, 0.009), (0.7, 0.009), (0.88, 0.009), (1.0, 0.009)],
                             lambda k, j: "skin_face", clear=0.008)
        objs.append(sk)
        az = list(range(64, 297, 12))
        rows = []
        for r, (zt_, zl_) in enumerate(((0.0, 0.0), (0.33, 0.33), (0.66, 0.66), (1.0, 1.0))):
            row = []
            for k, a in enumerate(az):
                s_ = abs(((a + 180) % 360) - 180)  # 0 front .. 180 back
                ztop = 1.738 + 0.012 * (s_ - 64) / 116
                zbot = _fh_interp(_CIV_CROP_Z, a) - 0.006
                z = ztop + (zbot - ztop) * zt_
                off = 0.012 + 0.008 * _cm.sin(_cm.pi * zt_) + (0.005 if k % 2 else 0.0)
                row.append(_civ_head_pt(z, a if a <= 180 else a - 360, off))
            rows.append(row)
        fr = grid_obj(nm + "_fringe", rows, lambda r, c: col)
        objs.append(_civ_rigid(fr, "head"))
    if style == "bun":  # combed back to a low bun at the nape (face_hair's topknot pieces, moved down)
        pole = _cV((0.0, 0.93, 0.36)).normalized()
        cap = hair_cap(nm + "_cap", pole, _KNOT_Z, [0.14, 0.30, 0.47, 0.63, 0.78, 0.90, 1.0], _knot_off, seed=3,
                       clear=0.012)
        g = globals()
        keep_pole = g["_KNOT_POLE"]
        g["_KNOT_POLE"] = pole
        try:
            bun = build_bun(nm + "_bun")
        finally:
            g["_KNOT_POLE"] = keep_pole
        objs += [_civ_recolor(cap, col), _civ_recolor(bun, col)]
    return _civ_reg(fn, "hair", "cloak", objs, hides, fitted=objs[:1] if style != "balding" else [])


# ================================================================ FACE SLOT
def civ_beard_obj(name, col, length=0.05):
    """A beard on the jaw: sideburns, cheeks, moustache, chin (mouth left clear), hanging `length` below the chin."""
    civ_mat(col)
    ths = [-96, -84, -72, -60, -48, -36, -26, -16, -8, 0, 8, 16, 26, 36, 48, 60, 72, 84, 96]
    zs = [1.668, 1.645, 1.624, 1.609, 1.596, 1.578, 1.558]
    nh = 3 if length > 0.01 else 0
    rows = []
    for r, z in enumerate(zs):
        row = []
        for th in ths:
            off = 0.010 + 0.008 * _civ_cl((1.640 - z) / 0.06) + (0.004 if (abs(th) < 30 and z < 1.60) else 0.0)
            row.append(_civ_head_pt(z, th, off))
        rows.append(row)
    for k in range(1, nh + 1):
        t = k / nh
        row = []
        for c, th in enumerate(ths):
            p0 = rows[len(zs) - 1][c]
            q = _cV((p0.x * (1 - 0.55 * t), p0.y - 0.050 * t ** 0.7, p0.z - length * t))
            loc, nrm, _, _ = BODY_BVH.find_nearest(q)
            if (q - loc).dot(nrm) < 0.095:  # lies over a cowl/shawl (44-50 mm off the throat, bulging at the chin)
                q = loc + nrm * 0.095
            row.append(q)
        rows.append(row)

    def keep(r, c):
        tm = abs((ths[c] + ths[c + 1]) / 2)
        if r == 0:
            return tm > 62
        if r == 1:
            return tm > 46
        if r == 3:
            return tm > 20
        if r >= len(zs) - 1:
            return tm < 44
        return True

    o = grid_obj(name, rows, lambda r, c: col, keep_face=keep)
    return _civ_rigid(o, "head")


def civ_face_beard(col="hair", length=0.05):
    """face_hair's face (head_face_base objects) + a beard: a FACE-slot piece, so it shows under hoods and hats."""
    fn = f"head_civ_face_beard_{civ_tag(col)}" + ("" if length > 0.01 else "_short")
    if fn in CIV_BUILT:
        return fn
    b = civ_beard_obj("civ_" + fn.split("_civ_", 1)[1], col, length)
    return _civ_reg(fn, "face", "underclothes", [bpy.data.objects["face_hair_face"],
                                                 bpy.data.objects["face_hair_features"], b],
                    ["face_upper", "face_lower"], fitted=[bpy.data.objects["face_hair_face"]])


log("civ kit loaded: " + ", ".join(k for k in sorted(globals()) if k.startswith("civ_")))
