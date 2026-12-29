#!/usr/bin/env python3
"""Who lives at the top of the climbs, modelled for the desktop tier: tools/parts/oni/high_<who>_<piece>.glb (made in Blender by
high_pieces.py in docs/art-to-3d/modular/tools/oni on the art branch) into game/land/high.bin, which game/land/high_parts.gd reads.

  python3 tools/high_parts.py        # needs numpy; then tools/build.py

The file: a little-endian u32 length, that much JSON ({"hues": [colour, ...], "parts": {"<who>_<piece>": [corners, indices, at]}}), then
each piece at byte `at`, laid out so that the pack squeezes to 6 bytes a triangle. Its corners are in the order the triangles first
use them. Of all corners: x's low bytes, x's high bytes, y's, z's (each the step from the corner before, in 1/1024 m), the
normals' x, y and z bytes (in 1/8), the colours (u8 into `hues`); signed numbers zigzag (0, -1, 1, -2, ...). Then the indices' low
bytes and high bytes, each as how far it is below the next corner not yet used."""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
CREASE = np.cos(np.radians(48))
STEP = 1024


def planes(x, wide):
    """Whole numbers as all their low bytes, then all their high ones."""
    return b"".join(((x >> (8 * k)) & 255).astype("u1").tobytes() for k in range(wide))


def zig(x):
    return np.where(x >= 0, 2 * x, -2 * x - 1)


def read(path):
    """Triangles (n, 3, 3), wound as Godot wants them, and each one's colour. The file looks to +z, as overworld_high.gd's nodes do."""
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
    for path in sorted((ROOT / "tools/parts/oni").glob("high_*.glb")):
        t, col = read(path)
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        area = np.linalg.norm(n, axis=1)
        keep = area > 1e-9
        t, n = t[keep], n[keep]
        for c in col:
            if c not in hues:
                hues.append(c)
        ink = np.array([hues.index(c) for c in col])[keep]
        unit = n / np.linalg.norm(n, axis=1, keepdims=True)
        flat = t.reshape(-1, 3)
        _, spot = np.unique(np.round(flat * STEP).astype(int), axis=0, return_inverse=True)
        spot, face = spot.reshape(-1), np.repeat(np.arange(len(t)), 3)
        nor = np.zeros_like(flat)
        order = np.argsort(spot, kind="stable")
        for grp in np.split(order, np.flatnonzero(np.diff(spot[order])) + 1):
            near = (unit[face[grp]] @ unit[face[grp]].T) >= CREASE
            nor[grp] = near @ n[face[grp]]
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        rows = np.concatenate([np.round(flat * STEP), np.round(nor * 8), ink[face][:, None]], 1).astype(int)
        key, inv = np.unique(rows, axis=0, return_inverse=True)
        tri = inv.reshape(-1, 3)[:, ::-1]   # Godot's front is the side a triangle runs clockwise on
        used, first = np.unique(tri, return_index=True)
        used = used[np.argsort(first)]
        new = np.zeros(len(key), int)
        new[used] = np.arange(len(used))
        key, idx = key[used], new[tri].reshape(-1)
        most = np.maximum.accumulate(np.concatenate([[0], idx[:-1] + 1]))
        step = zig(np.diff(key[:, :3], axis=0, prepend=0))
        assert len(key) < 65536 and step.max() < 65536, path
        head[path.stem[5:]] = [len(key), int(idx.size), len(out)]
        out += b"".join(planes(step[:, k], 2) for k in range(3)) + b"".join(planes(zig(key[:, k]), 1) for k in (3, 4, 5)) + planes(key[:, 6], 1) + planes(most - idx, 2)
        total += len(t)
        print("%-16s %5d triangles %5d corners" % (path.stem[5:], len(t), len(key)))
    text = json.dumps({"hues": hues, "parts": head}, separators=(",", ":")).encode()
    (ROOT / "game/land/high.bin").write_bytes(struct.pack("<I", len(text)) + text + out)
    print(total, "triangles,", len(out) + len(text), "bytes")


if __name__ == "__main__":
    main()
