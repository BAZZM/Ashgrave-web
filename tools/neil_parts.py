#!/usr/bin/env python3
"""Neil the Seal's and the Night Foreman's modelled parts for the desktop tier: tools/parts/oni/neil_*.glb and foreman_*.glb (made in
Blender by neil_pieces.py and foreman_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/neil.bin and
foreman.bin, which game/land/neil_parts.gd reads.

  python3 tools/neil_parts.py        # needs numpy; then tools/build.py

The file: a little-endian u32 length, that much JSON ({part: [{"m": material, "verts", "index", "at"}, ...]}), then for each
at byte `at` its positions and normals (float32 x, y, z) and its indices (int32), rounded so that the pack squeezes well."""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
CREASE = np.cos(np.radians(52))


def read(path):
    """Triangles (n, 3, 3) in the game's axes (he looks to -z) and the name of each one's material."""
    d = path.read_bytes()
    n = struct.unpack_from("<I", d, 12)[0]
    g, b = json.loads(d[20:20 + n]), d[28 + n:]

    def get(k):
        a = g["accessors"][k]
        v = g["bufferViews"][a["bufferView"]]
        w = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        return np.frombuffer(b, {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]], a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    tris, names = [], []
    for p in g["meshes"][0]["primitives"]:
        t = (get(p["attributes"]["POSITION"]) * (1, 1, -1))[get(p["indices"]).reshape(-1, 3)[:, ::-1]]
        tris.append(t)
        names += [g["materials"][p["material"]]["name"]] * len(t)
    return np.round(np.concatenate(tris) * 256) / 256, np.array(names)


def pack(who):
    head, out = {}, b""
    for path in sorted((ROOT / "tools/parts/oni").glob(who + "_*.glb")):
        t, names = read(path)
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        area = np.linalg.norm(n, axis=1)
        t, names, n = t[area > 1e-9], names[area > 1e-9], n[area > 1e-9]
        unit = n / np.linalg.norm(n, axis=1, keepdims=True)
        flat = t.reshape(-1, 3)
        _, spot = np.unique(np.round(flat * 256).astype(int), axis=0, return_inverse=True)
        spot, face = spot.reshape(-1), np.repeat(np.arange(len(t)), 3)
        nor = np.zeros_like(flat)
        order = np.argsort(spot, kind="stable")
        for grp in np.split(order, np.flatnonzero(np.diff(spot[order])) + 1):
            near = (unit[face[grp]] @ unit[face[grp]].T) >= CREASE
            nor[grp] = near @ n[face[grp]]
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        nor = np.round(nor * 32) / 32
        part = head[path.stem[len(who) + 1:]] = []
        for name in sorted(set(names)):
            own = np.flatnonzero(names[face] == name)
            key, first, inv = np.unique(np.concatenate([flat[own] * 256, nor[own] * 32], 1).astype(int), axis=0, return_index=True, return_inverse=True)
            idx = inv.reshape(-1, 3)[:, ::-1]   # Godot's front is the side a triangle runs clockwise on
            part.append({"m": name, "verts": len(first), "index": idx.size, "at": len(out)})
            out += flat[own][first].astype("<f4").tobytes() + nor[own][first].astype("<f4").tobytes() + idx.astype("<i4").tobytes()
        print("%-8s %5d triangles %5d corners" % (path.stem[len(who) + 1:], len(t), sum(s["verts"] for s in part)))
    text = json.dumps(head, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    (ROOT / "game/land" / (who + ".bin")).write_bytes(struct.pack("<I", len(text)) + text + out)


if __name__ == "__main__":
    pack("neil")
    pack("foreman")
