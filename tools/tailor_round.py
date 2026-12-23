#!/usr/bin/env python3
"""Round the figures' pieces: every coarse curve gets points of its own on a smooth surface (curved "PN" triangles).

An edge is cut in two where the surface bends across it by more than BEND and it is long enough to show; the new point is
put on the curve that the two ends' smooth normals describe, with the bones and the build shapes of the points beside it.
Edges that two parts share are cut alike, so nothing opens. A flat panel keeps its few triangles.

Part.save() (tailor_modular.py) calls `rounded` for every piece the tools make; run this file once for the source pieces.
A finished primitive carries extras {"round": 1} and is left alone afterwards. Python 3 + NumPy."""
import argparse
from collections import defaultdict
import numpy as np

BEND = 30.0  # degrees between the smooth normals at the ends of an edge
LEAST = (.034, .055)  # m: no edge shorter than this is cut, in the first pass and the second
FULL = .11  # m: an edge this long needs only half the bend
# Pieces modelled as chipped rock and cracked bone read as crumpled paper in two flat tones. They are cut finer and their
# dents ironed out, so they stand as smooth lacquered plates: name -> the furthest a point may move (m).
IRON = {"brute_": .032, "tg_grave": .026, "tg_bone": .026, "tg_hulk": .026, "guardian": .012, "plate_": .008,
        "jamsheed_": .008, "pyre_": .008}
SLOTS = ("head_", "neck_", "torso_", "arms_", "hands_", "skirt_", "legs_", "feet_", "shoulder_l_", "shoulder_r_")
IRONING = 14  # rounds
MOST = .010  # m: the furthest a new point leaves the straight edge


def _attr(part, prim, key):
    return part.array(prim["attributes"][key])


def _shift(part, prim):
    out = []
    for t in prim["targets"]:
        a = part.g["accessors"][t["POSITION"]]
        if "bufferView" in a or "sparse" in a:
            out.append(tm.deltas(part, t["POSITION"]).astype(float))
        else:
            out.append(np.zeros((a["count"], 3)))
    return np.array(out)


def _smooth(pos, tris):
    """One normal a place: what the game's light and ink line read (mj_figure.gd _smooth, ink_line.gd)."""
    _, weld = np.unique(pos.round(4), axis=0, return_inverse=True)
    weld = weld.ravel()
    n = np.zeros((weld.max()+1, 3))
    a, b, c = (pos[tris[:, i]] for i in range(3))
    face = np.cross(b-a, c-a)
    for i in range(3):
        # by the corner's angle, so a fan of slivers does not outvote its neighbours
        p, q, r = (pos[tris[:, (i+k) % 3]] for k in range(3))
        u, v = q-p, r-p
        ang = np.arccos(np.clip((u*v).sum(1)/np.maximum(np.linalg.norm(u, axis=1)*np.linalg.norm(v, axis=1), 1e-12), -1, 1))
        np.add.at(n, weld[tris[:, i]], face/np.maximum(np.linalg.norm(face, axis=1), 1e-12)[:, None]*ang[:, None])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    return weld, n[weld]


def iron(pos, tris, most):
    """The points moved toward the average of their neighbours and back (Taubin), so dents go and the size stays. Rims
    hold still, and no point goes further than `most`."""
    _, weld = np.unique(pos.round(4), axis=0, return_inverse=True)
    weld = weld.ravel()
    at = np.zeros((weld.max()+1, 3))
    at[weld] = pos
    first = at.copy()
    e = np.sort(np.concatenate([weld[tris[:, [i, (i+1) % 3]]] for i in range(3)]), axis=1)
    e, n = np.unique(e[e[:, 0] != e[:, 1]], axis=0, return_counts=True)
    held = np.zeros(len(at), bool)
    held[e[n == 1].ravel()] = True
    many = np.maximum(np.bincount(e.ravel(), minlength=len(at)), 1)[:, None]
    for _ in range(IRONING):
        for step in (.6, -.52):
            mean = np.zeros_like(at)
            np.add.at(mean, e[:, 0], at[e[:, 1]])
            np.add.at(mean, e[:, 1], at[e[:, 0]])
            move = step*(mean/many-at)
            move[held] = 0
            at += move
    off = at-first
    far = np.linalg.norm(off, axis=1)
    off *= np.minimum(1, most/np.maximum(far, 1e-9))[:, None]
    return (first+off)[weld]


def rounded(part):
    todo = [p for p in part.parts if not p.get("extras", {}).get("round")]
    if not todo:
        return False
    data = []
    for p in todo:
        w = _attr(part, p, "WEIGHTS_0").astype(float)
        j = _attr(part, p, "JOINTS_0").astype(int)
        data.append(dict(pos=_attr(part, p, "POSITION").astype(float), nor=_attr(part, p, "NORMAL").astype(float), j=j, w=w,
                         sh=_shift(part, p), tri=part.array(p["indices"]).reshape(-1, 3).astype(int), grew=False))
    most = next((v for k, v in IRON.items() if any(part.name.startswith(q+k) for q in SLOTS)), 0)
    bend_at = BEND*(.6 if most > .02 else 1)
    for least in LEAST:
        base = np.cumsum([0]+[len(d["pos"]) for d in data])
        pos = np.concatenate([d["pos"] for d in data])
        tris = np.concatenate([d["tri"]+b for d, b in zip(data, base)])
        weld, nor = _smooth(pos, tris)
        share = defaultdict(int)
        for t in weld[tris]:
            for i in range(3):
                share[tuple(sorted((t[i], t[(i+1) % 3])))] += 1
        for d, b in zip(data, base):
            tri = d["tri"]
            new, made = {}, dict(pos=[], nor=[], j=[], w=[], sh=[])

            def middle(i, k):
                """The point between two of this primitive's points, or None where the edge stays straight."""
                key = (min(i, k), max(i, k))
                if key in new:
                    return new[key]
                i, k = key
                # The same answer from both sides of an edge that two primitives share: go by the place, not the index.
                if tuple(d["pos"][i].round(4)) > tuple(d["pos"][k].round(4)):
                    i, k = k, i
                a, c, na, nc = d["pos"][i], d["pos"][k], nor[b+i], nor[b+k]
                e = c-a
                size = np.linalg.norm(e)
                bend = np.degrees(np.arccos(np.clip(na@nc, -1, 1)))
                if size < least or bend < bend_at*(1-.5*min(size/FULL, 1)) or bend > 150:
                    new[key] = None
                    return None
                push = ((-(e@na))*na+(e@nc)*nc)/8  # the middle of the cubic whose ends lie flat on both normals
                far = np.linalg.norm(push)
                if far > min(MOST, size*.16):
                    push *= min(MOST, size*.16)/far
                if share[tuple(sorted((weld[b+i], weld[b+k])))] == 1:
                    push *= 0  # an open rim stays where it was drawn
                made["pos"].append((a+c)/2+push)
                m = d["nor"][i]+d["nor"][k]
                made["nor"].append(m/max(np.linalg.norm(m), 1e-9))
                mix = defaultdict(float)
                for q in (i, k):
                    for jj, ww in zip(d["j"][q], d["w"][q]):
                        mix[int(jj)] += ww/2
                best = sorted(mix.items(), key=lambda r: -r[1])[:4]
                best += [(0, 0.0)]*(4-len(best))
                total = sum(r[1] for r in best)
                made["j"].append([r[0] for r in best])
                made["w"].append([r[1]/total for r in best])
                made["sh"].append((d["sh"][:, i]+d["sh"][:, k])/2)
                new[key] = len(d["pos"])+len(made["pos"])-1
                return new[key]

            out = []
            for t in tri:
                m = [middle(t[i], t[(i+1) % 3]) for i in range(3)]
                cut = [i for i in range(3) if m[i] is not None]
                if len(cut) == 3:
                    out += [(t[0], m[0], m[2]), (m[0], t[1], m[1]), (m[2], m[1], t[2]), (m[0], m[1], m[2])]
                elif len(cut) == 2:
                    k = ({0, 1, 2}-set(cut)).pop()  # the straight edge
                    a, c, e = t[k], t[(k+1) % 3], t[(k+2) % 3]
                    p, q = m[(k+1) % 3], m[(k+2) % 3]
                    out += [(a, c, p), (a, p, q), (q, p, e)]
                elif len(cut) == 1:
                    k = cut[0]
                    a, c, e = t[k], t[(k+1) % 3], t[(k+2) % 3]
                    out += [(a, m[k], e), (m[k], c, e)]
                else:
                    out.append(tuple(t))
            if made["pos"]:
                d["grew"] = True
                d["pos"] = np.concatenate([d["pos"], made["pos"]])
                d["nor"] = np.concatenate([d["nor"], made["nor"]])
                d["j"] = np.concatenate([d["j"], made["j"]])
                d["w"] = np.concatenate([d["w"], made["w"]])
                d["sh"] = np.concatenate([d["sh"], np.swapaxes(np.array(made["sh"]), 0, 1)], axis=1)
                d["tri"] = np.array(out)
    if most:
        base = np.cumsum([0]+[len(d["pos"]) for d in data])
        flat = iron(np.concatenate([d["pos"] for d in data]), np.concatenate([d["tri"]+b for d, b in zip(data, base)]), most)
        for d, b in zip(data, base):
            d["pos"], d["grew"] = flat[b:b+len(d["pos"])], True
    for p, d in zip(todo, data):
        p["extras"] = dict(p.get("extras", {}), round=1)
        if not d["grew"]:
            continue
        p["attributes"] = dict(POSITION=part.push(d["pos"], 5126, "VEC3", True), NORMAL=part.push(d["nor"], 5126, "VEC3"),
                               JOINTS_0=part.push(d["j"], 5121, "VEC4"), WEIGHTS_0=part.push(d["w"], 5126, "VEC4"))
        p["targets"] = [dict(POSITION=part.push(s, 5126, "VEC3", True)) for s in d["sh"]]
        p["indices"] = part.push(d["tri"], 5123, "SCALAR")
    return True


import tailor_modular as tm  # noqa: E402  (it calls back into this file from Part.save)


def build(check=False):
    done = 0
    for f in sorted(tm.ROOT.glob("mod_*.glb")):
        name = f.stem[4:]
        if name == "body":
            continue  # fine enough, and every piece is fitted over it
        try:
            part = tm.Part(name)
        except (ValueError, KeyError, AssertionError):
            continue  # not a piece with bones and build shapes
        if len(part.parts) and any(not p.get("extras", {}).get("round") for p in part.parts):
            part.save(name)
            done += 1
    for path, data in tm.outputs.items():
        tm.publish(path, data, check)
    print(f"{done} pieces rounded")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if a piece has not been rounded")
    build(parser.parse_args().check)
