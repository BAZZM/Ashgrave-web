#!/usr/bin/env python3
"""Darn the cut and torn hems of the cast's cloth: no notches, no teeth (docs/ART_BIBLE_CEL.md section 10, "Whole cloth").

Run it first, before tailor_modular/gear/lineage/cast: it closes the notches in the source pieces in place, with triangles
between the points that are already there, and the pieces cut from them come out whole. Running it again changes nothing.
Python 3 + NumPy."""
import argparse
import json
from collections import defaultdict
import numpy as np

import tailor_modular
from tailor_modular import Part, ROOT, outputs, publish

SLOTS = ("neck_", "legs_", "skirt_", "cloak_", "arms_", "torso_")
# Feathers, shells and slits that are drawn like this on purpose.
LEAVE = ("cloak_foil", "skirt_tg_widowgown__gate_bone_ivory",  # made whole again by the tools after this one
         "neck_tl_feathers", "skirt_guardian5_tassets", "skirt_tg_bonetassets", "skirt_heir_tabard")
DEPTH = .007  # how far above the line between its neighbours a point of the hem has to be to count as a notch
SPAN = .15  # the widest opening that is closed: a coat's slit and a sleeve's mouth are wider


def darn(part):
    """Close the notches; returns how many triangles that took."""
    pos, where, tris = [], [], []
    for k, prim in enumerate(part.parts):
        v = part.array(prim["attributes"]["POSITION"]).astype(float)
        where.append(sum(len(p) for p in pos))
        pos.append(v)
        tris.append(part.array(prim["indices"]).reshape(-1, 3).astype(int))
    allpos = np.concatenate(pos)
    _, weld = np.unique(allpos.round(4), axis=0, return_inverse=True)
    weld = weld.ravel()
    edges, side = {}, defaultdict(int)
    above = defaultdict(list)
    for k, t in enumerate(tris):
        for tri in t+where[k]:
            mid = allpos[tri, 1].mean()
            for i in range(3):
                a, b = int(tri[i]), int(tri[(i+1) % 3])
                edges[(weld[a], weld[b])] = (k, a, b)
                side[frozenset((weld[a], weld[b]))] += 1
                above[weld[a]].append(mid)
    nxt, prv = {}, {}
    for (a, b), row in edges.items():
        if a != b and side[frozenset((a, b))] == 1:
            if a in nxt or b in prv:
                nxt[a] = prv[b] = None  # two rims meet here: left alone
            else:
                nxt[a], prv[b] = row, row
    new = defaultdict(list)
    while True:
        best = None
        for i, after in nxt.items():
            before = prv.get(i)
            if after is None or before is None or after[0] != before[0] or after[1] != before[2]:
                continue
            p, c, n = before[1], after[1], after[2]
            if weld[p] == weld[n] or np.mean(above[i]) < allpos[c, 1]:
                continue
            chord = allpos[n]-allpos[p]
            wide = float(np.linalg.norm(chord))
            if wide > SPAN or wide < 1e-5:
                continue
            u = float(np.clip(np.dot(allpos[c]-allpos[p], chord)/wide**2, 0, 1))
            if allpos[c, 1]-(allpos[p]+u*chord)[1] < DEPTH:
                continue
            if best is None or wide < best[0]:
                best = (wide, i, p, c, n, after[0])
        if best is None:
            break
        _, i, p, c, n, k = best
        new[k].append([c-where[k], p-where[k], n-where[k]])
        above[weld[p]].append(allpos[c, 1])
        above[weld[n]].append(allpos[c, 1])
        del nxt[i], prv[i]
        nxt[weld[p]] = prv[weld[n]] = (k, p, n)
    for k, add in new.items():
        part.parts[k]["indices"] = part.push(np.concatenate([tris[k], add]), 5123, "SCALAR")
    return sum(map(len, new.values()))


def build(check=False):
    done = 0
    made = {f.name for f in ROOT.glob("mod_*.glb")}
    for name in sorted(made):
        name = name[4:-4]
        if not name.startswith(SLOTS) or name.startswith(LEAVE):
            continue
        part = Part(name)
        if darn(part):
            done += 1
            part.save(name)
    for path, data in outputs.items():
        publish(path, data, check)
    print(f"{done} pieces darned")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if any piece still has a notch")
    build(parser.parse_args().check)
