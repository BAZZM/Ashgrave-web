#!/usr/bin/env python3
"""The wayside oddities, modelled for the desktop tier: tools/parts/oni/way_<piece>.glb (made in Blender by
way_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/way.bin, which game/land/way_parts.gd reads.

  python3 tools/way_parts.py        # needs numpy; then tools/build.py

The file: a little-endian u32 length, that much JSON ({"hues": [colour, ...], "parts": {"<piece>": [points, triangles, at]}}), then
each piece at byte `at`, laid out so that the pack squeezes to 3 bytes a triangle. Its points are in the order the triangles first
use them. Of all points: x's low bytes, x's high bytes, y's, z's (each the step from the point before, in 1/400 m); signed numbers
zigzag (0, -1, 1, -2, ...). Then the triangles' point numbers' low bytes and high bytes, each as how far it is below the next point
not yet used, and each triangle's colour (u8 into `hues`). There are no normals: way_parts.gd works them out, smooth across
edges under 48 degrees."""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
STEP = 400


def planes(x, wide):
    """Whole numbers as all their low bytes, then all their high ones."""
    return b"".join(((x >> (8 * k)) & 255).astype("u1").tobytes() for k in range(wide))


def zig(x):
    return np.where(x >= 0, 2 * x, -2 * x - 1)


def read(path):
    """Triangles (n, 3, 3), wound as Godot wants them, and each one's colour. The file looks to +z, as its node does."""
    d = path.read_bytes()
    n = struct.unpack_from("<I", d, 12)[0]
    g, b = json.loads(d[20:20 + n]), d[28 + n:]

    def get(k):
        a = g["accessors"][k]
        v = g["bufferViews"][a["bufferView"]]
        w = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        return np.frombuffer(b, {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]], a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    tris, hues = [], []
    for p in g["meshes"][0]["primitives"]:
        t = get(p["attributes"]["POSITION"])[get(p["indices"]).reshape(-1, 3)]
        c = np.array(g["materials"][p["material"]].get("pbrMetallicRoughness", {}).get("baseColorFactor", (1, 1, 1, 1))[:3])
        c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
        tris.append(t)
        hues += ["%02X%02X%02X" % tuple(int(round(x * 255)) for x in c)] * len(t)
    return np.round(np.concatenate(tris) * STEP) / STEP, hues


def main():
    head, out, hues, total = {}, b"", [], 0
    for path in sorted((ROOT / "tools/parts/oni").glob("way_*.glb")):
        t, col = read(path)
        for c in col:
            if c not in hues:
                hues.append(c)
        ink = np.array([hues.index(c) for c in col])
        key, inv = np.unique(np.round(t.reshape(-1, 3) * STEP).astype(int), axis=0, return_inverse=True)
        tri = inv.reshape(-1, 3)[:, ::-1]   # Godot's front is the side a triangle runs clockwise on
        p = key[tri]
        keep = np.any(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]) != 0, axis=1)
        tri, ink = tri[keep], ink[keep]
        used, first = np.unique(tri, return_index=True)
        used = used[np.argsort(first)]
        new = np.zeros(len(key), int)
        new[used] = np.arange(len(used))
        key, idx = key[used], new[tri].reshape(-1)
        most = np.maximum.accumulate(np.concatenate([[0], idx[:-1] + 1]))
        step = zig(np.diff(key, axis=0, prepend=0))
        assert len(key) < 65536 and step.max() < 65536, path
        head[path.stem[4:]] = [len(key), len(tri), len(out)]
        out += b"".join(planes(step[:, k], 2) for k in range(3)) + planes(most - idx, 2) + planes(ink, 1)
        total += len(tri)
        print("%-16s %5d triangles %5d points" % (path.stem[4:], len(tri), len(key)))
    text = json.dumps({"hues": hues, "parts": head}, separators=(",", ":")).encode()
    (ROOT / "game/land/way.bin").write_bytes(struct.pack("<I", len(text)) + text + out)
    print(total, "triangles,", len(out) + len(text), "bytes")


if __name__ == "__main__":
    main()
