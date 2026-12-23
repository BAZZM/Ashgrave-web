#!/usr/bin/env python3
"""Rig the plain parts drawn in Blender (tools/parts/oni/*.glb: one mesh, no bones, flat colours, the body's own T-pose)
and write them as pieces, models/mod_<name>.glb, that move and grow with the body like every other piece.

ONI says for each part which existing piece lends its skeleton and how the part follows it:
  head        rigid on the head; build shapes leave it alone, so the face keeps its look
  limb        rigid on one bone a side; it grows with that limb as one solid (an affine fit to the body's own shapes)
  body        the bones and shapes of the skin nearest to it; small parts named in `solid` stay stiff on one bone
  plates      hanging hip plates: they swing on the lender's cloth chains and ride the thighs
WEAR says who wears what; tools/tailor_cast.py puts both in the manifest. Weapons are copied as they are, with a row in
models/weapons.json. Run this file when a part changes, then tailor_cast.py. Python 3 + NumPy."""
import json
import struct
from pathlib import Path
import numpy as np
import tailor_modular as tm

PARTS = Path(__file__).resolve().parent / "parts" / "oni"
FACE = ["head_top", "face_upper", "face_lower"]
# name: (follows, lender, slot, hides_regions, hides_slots, solid)
ONI = {
    "head_oni_gravemaul": ("head", "head_tg_gravehelm", "head", FACE, ["hair", "face"], {}),
    "shoulder_l_oni_sode": ("limb", "shoulder_l_tg_boneslab", "shoulder_l", [], [], {"l": "upperarm.l"}),
    "shoulder_r_oni_sode": ("limb", "shoulder_r_tg_boneslab", "shoulder_r", [], [], {"r": "upperarm.r"}),
    "torso_oni_do": ("body", "torso_tg_gravecage", "torso", ["torso", "neck"], [], {"spine": (.10, 1.03, 1.27, .155)}),
    "belt_oni_rope": ("body", "torso_tg_gravecage", "skirt", [], [], {"hips": (.09, .85, 1.03, .185)}),
    "arms_oni_kote": ("limb", "arms_tg_boneplates", "arms", [], [], {"l": "lowerarm.l", "r": "lowerarm.r"}),
    "legs_oni_suneate": ("limb", "legs_tg_gravewraps", "legs", [], [], {"l": "lowerleg.l", "r": "lowerleg.r"}),
    "skirt_oni_kusazuri": ("plates", "skirt_tg_bonetassets", "skirt", [], [], {}),
}
UNDER = ["arms_civ_sleeves_charcoal", "legs_civ_trousers_soot", "feet_civ_boots_leather", "hands_guardian5_gloves"]
WEAR = {
    "guardian3": dict(
        pieces=["head_oni_gravemaul", "torso_oni_do", "shoulder_l_oni_sode", "shoulder_r_oni_sode", "arms_oni_kote",
                "legs_oni_suneate", "belt_oni_rope", "skirt_oni_kusazuri", *UNDER],
        default_build=dict(bulk=1.2, heavy=1.0, broad=1.2, thick_arms=1.0), scale=1.2, weapon="gravemaul",
        dyes=dict(robe_charcoal="363B4B", cloth_soot="4B4A4C", leather="4A3F38")),
}
WEAPONS = {"gravemaul": dict(grip=[0, 0, 0], axis=[0, 1, 0], tip=1.22, butt=.49)}


def rows():
    return [dict(file=n+".glb", slot=r[2], hides_regions=r[3], hides_slots=r[4]) for n, r in ONI.items()]


def plain(path):
    """[(material, points, normals, triangles)] of a mesh with no bones."""
    b = path.read_bytes()
    n = struct.unpack_from("<I", b, 12)[0]
    g, data = json.loads(b[20:20+n]), b[28+n:]
    assert len(g["nodes"]) == 1 and not set(g["nodes"][0]) & {"translation", "rotation", "scale", "matrix"}, path.name

    def array(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        assert not v.get("byteStride")
        return np.ndarray((a["count"], tm.DIM[a["type"]]), tm.DT[a["componentType"]], data,
                          v.get("byteOffset", 0)+a.get("byteOffset", 0))
    return [(g["materials"][p["material"]], array(p["attributes"]["POSITION"]).astype(float),
             array(p["attributes"]["NORMAL"]).astype(float), array(p["indices"]).astype(int).reshape(-1, 3))
            for p in g["meshes"][0]["primitives"]]


def islands(pos, tris):
    """Which connected solid each point belongs to."""
    _, weld = np.unique(pos.round(4), axis=0, return_inverse=True)
    weld = weld.ravel()
    lab = np.arange(weld.max()+1)
    e = np.concatenate([weld[tris[:, [i, (i+1) % 3]]] for i in range(3)])
    while True:
        low = np.minimum(lab[e[:, 0]], lab[e[:, 1]])
        new = lab.copy()
        np.minimum.at(new, e[:, 0], low)
        np.minimum.at(new, e[:, 1], low)
        new = new[new]
        if (new == lab).all():
            return lab[weld]
        lab = new


class Skin:
    """The body: its points, bones by name and build shapes."""
    def __init__(self):
        p = tm.Part("body")
        self.names = [p.g["nodes"][j]["name"] for j in p.g["skins"][0]["joints"]]
        got = [[p.array(q["attributes"][k]).astype(float) for q in p.parts] for k in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
        self.pos, self.j, self.w = map(np.concatenate, got)
        self.sh = np.concatenate([np.stack([tm.deltas(p, t["POSITION"]) for t in q["targets"]], axis=1) for q in p.parts])
        self.full = np.zeros((len(self.pos), len(self.names)))
        for k in range(4):
            np.add.at(self.full, (np.arange(len(self.pos)), self.j[:, k].astype(int)), self.w[:, k])

    def near(self, pts, k=14, but=()):
        """Bones and shapes of the skin round each point, evenly blended."""
        ok = np.ones(len(self.pos), bool)
        for b in but:
            ok &= self.full[:, self.names.index(b)] < .5
        at, full, sh = self.pos[ok], self.full[ok], self.sh[ok]
        w, s = np.zeros((len(pts), len(self.names))), np.zeros((len(pts), 6, 3))
        for i, p in enumerate(pts):
            d = np.linalg.norm(at-p, axis=1)
            q = np.argpartition(d, k)[:k]
            f = np.exp(-((d[q]-d[q].min())/.025)**2)
            f /= f.sum()
            w[i], s[i] = f @ full[q], np.tensordot(f, sh[q], axes=1)
        return w, s

    def solid(self, bone, pts):
        """Each build shape as one affine move of everything on `bone`, so nothing bends or parts."""
        on = self.full[:, self.names.index(bone)] > .5
        a = np.column_stack([self.pos[on], np.ones(on.sum())])
        return np.stack([np.column_stack([pts, np.ones(len(pts))]) @ np.linalg.lstsq(a, self.sh[on][:, m], rcond=None)[0]
                         for m in range(6)], axis=1)


def rig(name, skin):
    follows, lender, _, _, _, solid = ONI[name]
    part = tm.Part(lender)
    names = [part.g["nodes"][j]["name"] for j in part.g["skins"][0]["joints"]]
    src = plain(PARTS / f"{name}.glb")
    pos = np.concatenate([s[1] for s in src])
    base = np.cumsum([0]+[len(s[1]) for s in src])
    tris = np.concatenate([s[3]+b for s, b in zip(src, base)])
    w, sh = np.zeros((len(pos), len(names))), np.zeros((len(pos), 6, 3))
    col = names.index

    def carry(rows_, weight):
        for b, n in enumerate(skin.names):
            if weight[:, b].any():
                w[rows_, col(n)] += weight[:, b]
    if follows == "head":
        w[:, col("head")] = 1
    elif follows == "limb":
        isle = islands(pos, tris)
        mid = np.bincount(isle, pos[:, 0], minlength=len(pos))[isle]  # which side the whole solid is on: shins cross the middle
        for side, bone in solid.items():
            on = mid > 0 if side == "l" else mid < 0
            w[on, col(bone)] = 1
            sh[on] = skin.solid(bone, pos[on])*(.4 if bone.startswith("upperarm") else 1)  # a shoulder guard only eases out
    else:
        body, sh[:] = skin.near(pos, but=("upperarm.l", "upperarm.r"))
        if follows == "body":
            isle = islands(pos, tris)
            carry(np.arange(len(pos)), body)
            for bone, (x, low, high, front) in solid.items():
                for i in np.unique(isle):
                    on = isle == i
                    p = pos[on]
                    # a small thing that stands wholly in this box in front of the body
                    if abs(p[:, 0]).max() < x and p[:, 1].min() > low and p[:, 1].max() < high and p[:, 2].max() > front:
                        w[on], sh[on] = 0, sh[on].mean(0)
                        w[on, col(bone)] = 1
        else:
            ibm = part.array(part.g["skins"][0]["inverseBindMatrices"])
            rest = {n: np.linalg.inv(ibm[i].reshape(4, 4).T.astype(float))[:3, 3] for i, n in enumerate(names)} \
                if ibm.shape[1] == 16 else None
            chains = sorted({n[:-2] for n in names if n.startswith("cloth_")})
            turn = {c: np.arctan2(rest[c+"_1"][0], rest[c+"_1"][2]) for c in chains}
            # Round the hips, each point hangs between the two chains it stands between, so neighbours never part.
            ring = sorted(chains, key=turn.get)
            at = np.array([turn[c] for c in ring])
            a = np.arctan2(pos[:, 0], pos[:, 2])
            hi = np.searchsorted(at, a) % len(ring)
            lo = (hi-1) % len(ring)
            wide = (at[hi]-at[lo]) % (2*np.pi)
            f = ((a-at[lo]) % (2*np.pi))/wide
            y = pos[:, 1]
            loose = np.clip((y.max()-y-.03)/.12, 0, 1)
            left = np.clip(.5+pos[:, 0]/.12, 0, 1)
            thigh = .45*loose*np.clip(.8+pos[:, 2]*3, .5, 1)
            w[:, col("hips")] = 1-loose
            w[:, col("upperleg.l")] = thigh*left
            w[:, col("upperleg.r")] = thigh*(1-left)
            for i, c in enumerate(ring):
                share = np.where(lo == i, 1-f, 0)+np.where(hi == i, f, 0)
                down = np.interp(-y, [-rest[f"{c}_{q}"][1] for q in (1, 2, 3)], (0, 1, 2))
                for q in range(3):
                    w[:, col(f"{c}_{q+1}")] = (loose-thigh)*share*np.clip(1-abs(down-q), 0, 1)
    order = np.argsort(-w, axis=1)[:, :4]
    wt = np.take_along_axis(w, order, axis=1)
    assert (wt.sum(1) > .5).all(), name
    wt /= wt.sum(1)[:, None]
    order[wt == 0] = 0
    part.parts.clear()
    part.mats.clear()
    for (mat, p, n, t), b in zip(src, base):
        s = slice(b, b+len(p))
        part.mats.append(dict(name=mat["name"], doubleSided=True, pbrMetallicRoughness=dict(
            baseColorFactor=mat["pbrMetallicRoughness"]["baseColorFactor"], metallicFactor=0, roughnessFactor=.9)))
        part.parts.append(dict(
            attributes=dict(POSITION=part.push(p, 5126, "VEC3", True), NORMAL=part.push(n, 5126, "VEC3"),
                            JOINTS_0=part.push(order[s], 5121, "VEC4"), WEIGHTS_0=part.push(wt[s], 5126, "VEC4")),
            material=len(part.mats)-1, indices=part.push(t, 5123, "SCALAR"), extras={"round": 1},  # smooth as drawn
            targets=[dict(POSITION=part.push(sh[s][:, m], 5126, "VEC3", True)) for m in range(6)]))
    part.save(name)
    return {names[i]: round(v) for i, v in enumerate(w.sum(0)) if v > 1}


def build():
    skin = Skin()
    for name in ONI:
        print(name, rig(name, skin))
    for path, data in tm.outputs.items():
        tm.publish(path, data, False)
    path = tm.ROOT / "weapons.json"
    table = json.loads(path.read_text())
    for n, r in WEAPONS.items():
        (tm.ROOT / f"wpn_{n}.glb").write_bytes((PARTS / f"wpn_{n}.glb").read_bytes())
        table[n] = r
    path.write_text(json.dumps(table, indent=1)+"\n")


if __name__ == "__main__":
    build()
