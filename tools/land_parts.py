#!/usr/bin/env python3
"""Pack the map pieces drawn in Blender (tools/parts/rocks/*.glb: plain meshes, flat colours, metres, foot on the
ground) into game/assets/land_parts.json, which game/scripts/overworld_spots.gd draws like its own shapes.

A piece is {"pos": whole centimetres, "nor": hundredths, "tri": three corners each, "col": [colour name, triangles] in
order}; positions and normals are shared by the corners. Run it when a part changes, then tools/build.py.
Python 3 + NumPy."""
import json
from pathlib import Path
import numpy as np
from tailor_import import plain

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "game" / "assets" / "land_parts.json"


def pack(path):
    pos, nor, tri, col, base = [], [], [], [], 0
    for mat, p, n, t in plain(path):
        rows = np.concatenate([np.round(p*100), np.round(n*100)], 1).astype(int)
        rows, at = np.unique(rows, axis=0, return_inverse=True)
        t = at.reshape(-1)[t]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        pos += rows[:, :3].ravel().tolist()
        nor += rows[:, 3:].ravel().tolist()
        tri += (t+base).ravel().tolist()
        col.append([mat["name"], len(t)])
        base += len(rows)
    return dict(pos=pos, nor=nor, tri=tri, col=col)


if __name__ == "__main__":
    parts = {p.stem: pack(p) for p in sorted((HERE / "parts" / "rocks").glob("*.glb"))}
    OUT.write_text(json.dumps(parts, separators=(",", ":"))+"\n")
    print({k: len(v["tri"])//3 for k, v in parts.items()}, OUT.stat().st_size, "bytes")
