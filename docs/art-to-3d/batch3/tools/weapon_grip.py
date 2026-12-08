"""Add "grip" and "length_m" to weapon meta files (batch 3).

    app\\code\\venv\\Scripts\\python.exe -I weapon_grip.py out\\batch3

For each meta/ID.json whose category is "weapon": loads web/ID.glb (glTF space: Y up, metres as exported),
finds the longest axis by PCA, takes its length (extent of the vertices along it) as length_m, and picks the
hilt end as the thinner end (smaller cross-section spread over the last 15% of the length). grip is the
centroid of the vertices 5-15% in from that end: roughly the middle of the handle on a sword or mace.
Nothing is scaled. Batch pipeline note: gear/weapons were normalised so the bounding box's longest side is 1 m.
"""
import json
import os
import sys

import numpy as np
import trimesh

OUT = sys.argv[1]
for f in sorted(os.listdir(os.path.join(OUT, "meta"))):
    mp = os.path.join(OUT, "meta", f)
    meta = json.load(open(mp))
    if meta.get("category") != "weapon" or meta.get("error"):
        continue
    s = trimesh.load(os.path.join(OUT, "web", meta["id"] + ".glb"), force="scene")
    m = s.dump(concatenate=True) if len(s.geometry) > 1 else list(s.geometry.values())[0]
    v = np.asarray(m.vertices)
    c = v.mean(0)
    _, _, vt = np.linalg.svd(v - c, full_matrices=False)
    ax = vt[0]
    t = (v - c) @ ax
    t0, t1 = t.min(), t.max()
    L = t1 - t0

    def spread(lo, hi):
        sel = (t >= lo) & (t <= hi)
        p = v[sel] - c
        perp = p - np.outer(p @ ax, ax)
        return float(np.percentile(np.linalg.norm(perp, axis=1), 90)) if sel.sum() > 5 else 1e9

    s_lo, s_hi = spread(t0, t0 + 0.15 * L), spread(t1 - 0.15 * L, t1)
    if s_lo <= s_hi:
        sel = (t >= t0 + 0.05 * L) & (t <= t0 + 0.15 * L)
        end, tip = "low", v[t.argmin()]
    else:
        sel = (t >= t1 - 0.15 * L) & (t <= t1 - 0.05 * L)
        end, tip = "high", v[t.argmax()]
    grip = v[sel].mean(0)
    meta["length_m"] = round(float(L), 4)
    meta["grip"] = [round(float(x), 4) for x in grip]
    meta["grip_note"] = ("glTF space (Y up), file units. Longest axis by PCA; hilt end = the thinner end "
                         f"(cross-section {min(s_lo, s_hi):.3f} vs {max(s_lo, s_hi):.3f}); grip = centroid 5-15% in "
                         "from it. Not scaled: the batch normalised the bounding box's longest side to 1 m.")
    meta["longest_axis"] = [round(float(x), 4) for x in (ax if end == "high" else -ax)]  # points from blade/head to hilt
    json.dump(meta, open(mp, "w"), indent=1)
    print(f"{meta['id']}: length {L:.3f} m, grip {meta['grip']}, hilt end spread {min(s_lo, s_hi):.3f} vs head {max(s_lo, s_hi):.3f}")
