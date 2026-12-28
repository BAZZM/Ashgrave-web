#!/usr/bin/env python3
"""The one-off quest weapons (Nan's rolling pin, Hobb's prize leek, a stick of Saltcote rock) and the land's drop-only
weapons that have a shape of their own (the Moon Reaper, the Pine Splitter, the Jade Seal Staff), as turned shapes and
flat blades.

Each is a list of pieces: a profile turned about the weapon's long axis (a third value gives it that many flat sides),
or a blade ("material", "blade", spine, edge, thickness: two lines of points in x and y, a wedge from the spine's
thickness down to the edge). Written as a plain .glb
into tools/parts/oni/ (where tools/set_icons.py draws icons from) and models/ (what the game fetches), with its row in
models/weapons.json: the hand at the origin, the weapon along +Y. Needs numpy only.

  python3 tools/odd_weapons.py
"""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SIDES = 14
COLOURS = {  # material name: sRGB hex. Names the cast's dyes already know, so item_dyes can recolour them.
    "leather": "8A5A34", "cloth_bone": "EFE7D2", "bone_ivory": "F4EEDC", "verdigris": "43654C", "pine": "6E9A5A",
    "blood_dark": "E0668F", "iron_dark": "3A2A20", "ember": "D23A2A", "steel": "C9CCD6", "robe_charcoal": "2C3557",
    "iron_grey": "69768F",
}


def _arc(cx, cy, r, a0, a1, n=13):
    return [(cx + r * np.cos(np.radians(a)), cy + r * np.sin(np.radians(a))) for a in np.linspace(a0, a1, n)]


def _moon():
    """The Moon Reaper's blade: a crescent, horns up, sharp on the inside."""
    spine = _arc(0.0, 1.50, 0.34, 160, 380, 17)
    edge = [(x + (0.0 - x) * 0.42 * np.sin(np.pi * i / 16), y + (1.56 - y) * 0.45 * np.sin(np.pi * i / 16)) for i, (x, y) in enumerate(spine)]
    return spine, edge, [0.02 * np.sin(np.pi * i / 16) + 0.002 for i in range(17)]


def _axe():
    """The Pine Splitter's head: a bearded axe, the beard long as a pine bough."""
    spine = [(0.02, y) for y in np.linspace(1.04, 1.26, 9)]
    edge = [(0.26 + 0.10 * np.sin(np.pi * i / 8), 0.76 + 0.66 * i / 8) for i in range(9)]
    return spine, edge, [0.03] * 9
# name: [(material, [(y, radius), ...]), ...], bottom to top. Metres.
SHAPES = {
    "rolling_pin": [
        ("iron_dark", [(-0.10, 0.0), (-0.10, 0.026), (-0.085, 0.030), (-0.07, 0.022)]),
        ("leather", [(-0.07, 0.022), (0.10, 0.022), (0.115, 0.034)]),
        ("cloth_bone", [(0.115, 0.034), (0.125, 0.074), (0.15, 0.082), (0.62, 0.082), (0.645, 0.074), (0.655, 0.034)]),
        ("leather", [(0.655, 0.034), (0.67, 0.022), (0.80, 0.022)]),
        ("iron_dark", [(0.80, 0.022), (0.815, 0.030), (0.83, 0.026), (0.83, 0.0)]),
    ],
    "prize_leek": [
        ("leather", [(-0.24, 0.0), (-0.24, 0.02), (-0.20, 0.035)]),
        ("bone_ivory", [(-0.20, 0.035), (-0.16, 0.07), (-0.08, 0.075), (0.0, 0.058), (0.42, 0.052)]),
        ("pine", [(0.42, 0.052), (0.66, 0.056), (0.74, 0.07)]),
        ("verdigris", [(0.74, 0.07), (0.95, 0.12), (1.12, 0.15), (1.22, 0.10), (1.30, 0.0)]),
    ],
    "saltcote_rock": [
        ("bone_ivory", [(-0.50, 0.0), (-0.50, 0.05), (-0.42, 0.05)]),
        ("blood_dark", [(-0.42, 0.05), (-0.12, 0.05)]),
        ("cloth_bone", [(-0.12, 0.055), (0.14, 0.055)]),   # the paper wrapper, where it is held
        ("ember", [(0.14, 0.058), (0.17, 0.058)]),          # the twist of red string
        ("blood_dark", [(0.17, 0.05), (0.50, 0.05)]),
        ("bone_ivory", [(0.50, 0.05), (0.58, 0.05)]),
        ("blood_dark", [(0.58, 0.05), (0.90, 0.05)]),
        ("bone_ivory", [(0.90, 0.05), (0.98, 0.05)]),
        ("blood_dark", [(0.98, 0.05), (1.16, 0.05), (1.16, 0.0)]),
    ],
    "moon_reaper": [
        ("iron_grey", [(-0.72, 0.0), (-0.72, 0.03), (-0.66, 0.034), (-0.62, 0.026)]),
        ("robe_charcoal", [(-0.62, 0.026), (-0.12, 0.026)]),
        ("cloth_bone", [(-0.12, 0.031), (0.16, 0.031)]),
        ("robe_charcoal", [(0.16, 0.026), (1.04, 0.026)]),
        ("blood_dark", [(1.04, 0.026), (1.05, 0.045), (1.10, 0.045), (1.12, 0.03), (1.19, 0.03)]),
        ("steel", "blade", *_moon()),
    ],
    "pine_splitter": [
        ("iron_grey", [(-0.72, 0.0), (-0.72, 0.036), (-0.64, 0.028)]),
        ("robe_charcoal", [(-0.64, 0.028), (-0.10, 0.028)]),
        ("cloth_bone", [(-0.10, 0.033), (0.14, 0.033)]),
        ("robe_charcoal", [(0.14, 0.028), (1.00, 0.028)]),
        ("iron_grey", [(1.00, 0.028), (1.01, 0.04), (1.29, 0.04), (1.30, 0.028)]),
        ("steel", [(1.30, 0.028), (1.50, 0.0)], 4),
        ("steel", "blade", *_axe()),
        ("steel", "blade", [(-0.02, 1.10), (-0.02, 1.15), (-0.02, 1.20)], [(-0.10, 1.12), (-0.17, 1.15), (-0.10, 1.18)], [0.02] * 3),
        ("blood_dark", [(0.94, 0.028), (0.95, 0.038), (0.99, 0.038), (1.00, 0.028)]),
    ],
    "jade_seal_staff": [
        ("iron_grey", [(-0.66, 0.0), (-0.66, 0.03), (-0.60, 0.026)]),
        ("robe_charcoal", [(-0.60, 0.026), (-0.10, 0.026)]),
        ("bone_ivory", [(-0.10, 0.031), (0.12, 0.031)]),
        ("robe_charcoal", [(0.12, 0.026), (0.92, 0.026)]),
        ("iron_grey", [(0.92, 0.026), (0.93, 0.06), (0.96, 0.06), (0.97, 0.04)]),
        ("ember", [(0.97, 0.0), (0.97, 0.11), (1.17, 0.11), (1.17, 0.0)], 4),   # the seal's block
        ("bone_ivory", [(1.17, 0.0), (1.17, 0.075), (1.20, 0.075), (1.20, 0.0)], 4),
        ("ember", [(1.20, 0.0), (1.20, 0.05), (1.25, 0.065), (1.30, 0.05), (1.33, 0.0)]),  # its knob
        ("bone_ivory", "blade", [(0.03, 0.95), (0.03, 0.80), (0.03, 0.66)], [(0.12, 0.95), (0.12, 0.80), (0.105, 0.62)], [0.004] * 3),  # paper charms
        ("bone_ivory", "blade", [(-0.03, 0.95), (-0.03, 0.84), (-0.03, 0.74)], [(-0.12, 0.95), (-0.12, 0.84), (-0.105, 0.70)], [0.004] * 3),
    ],
    # The land's two rare chains, drawn at the size the chain-sickle is shown (mj_figure.gd DRAWN_BIG): a short grip, the
    # blade above the hand and the line hanging below it.
    "kingfisher_leash": [   # a gaff with a kingfisher's bill, a cord and a float
        ("leather", [(-0.28, 0.0), (-0.28, 0.04), (-0.24, 0.034), (0.55, 0.034)]),
        ("cloth_bone", [(-0.02, 0.04), (0.06, 0.04)]),
        ("cloth_bone", [(0.16, 0.04), (0.24, 0.04)]),
        ("iron_grey", [(0.55, 0.034), (0.56, 0.05), (0.62, 0.05), (0.64, 0.03)]),
        ("steel", "blade", [(0.0, 0.64), (0.0, 0.80), (0.0, 1.00), (0.0, 1.26)], [(0.12, 0.64), (0.11, 0.80), (0.07, 1.00), (0.0, 1.26)], [0.02, 0.018, 0.012, 0.002]),
        ("steel", "blade", [(0.0, 0.64), (0.0, 0.80), (0.0, 1.00), (0.0, 1.26)], [(-0.07, 0.64), (-0.065, 0.80), (-0.04, 1.00), (0.0, 1.26)], [0.02, 0.018, 0.012, 0.002]),
        ("steel", "blade", _arc(0.24, 0.66, 0.18, 180, 330, 7), _arc(0.24, 0.66, 0.12, 180, 345, 7), [0.016, 0.016, 0.014, 0.012, 0.01, 0.006, 0.002]),  # the gaff's hook
        ("iron_grey", [(-0.98, 0.009), (-0.28, 0.009)]),
        ("blood_dark", [(-1.20, 0.0), (-1.17, 0.07), (-1.09, 0.11), (-1.01, 0.07), (-0.98, 0.0)]),
        ("cloth_bone", [(-1.11, 0.114), (-1.07, 0.114)]),
        ("steel", [(-1.30, 0.0), (-1.20, 0.016)]),
    ],
    "shadow_tether": [   # a rope dart: a leaf blade, a red tassel, a knotted rope and a weight
        ("leather", [(-0.20, 0.0), (-0.20, 0.036), (0.30, 0.03)]),
        ("iron_grey", [(0.30, 0.03), (0.31, 0.06), (0.34, 0.06), (0.35, 0.03)]),
        ("steel", "blade", [(0.0, 0.35), (0.0, 0.52), (0.0, 0.80), (0.0, 1.08)], [(0.05, 0.35), (0.13, 0.52), (0.09, 0.80), (0.0, 1.08)], [0.022, 0.022, 0.014, 0.002]),
        ("steel", "blade", [(0.0, 0.35), (0.0, 0.52), (0.0, 0.80), (0.0, 1.08)], [(-0.05, 0.35), (-0.13, 0.52), (-0.09, 0.80), (0.0, 1.08)], [0.022, 0.022, 0.014, 0.002]),
        ("blood_dark", "blade", [(0.035, 0.30), (0.05, 0.14), (0.06, -0.02)], [(0.10, 0.30), (0.13, 0.12), (0.10, -0.06)], [0.006] * 3),
        ("blood_dark", "blade", [(-0.035, 0.30), (-0.05, 0.16), (-0.06, 0.04)], [(-0.10, 0.30), (-0.13, 0.14), (-0.10, 0.0)], [0.006] * 3),
        ("cloth_bone", [(-0.92, 0.012), (-0.74, 0.012), (-0.72, 0.026), (-0.70, 0.012), (-0.50, 0.012), (-0.48, 0.026), (-0.46, 0.012), (-0.20, 0.012)]),
        ("iron_dark", [(-1.16, 0.0), (-1.04, 0.07), (-0.92, 0.0)], 6),
    ],
}


def _flat(quads):
    """Faces with their own corners, so each is lit flat."""
    pos, nor, tri = [], [], []
    for q in quads:
        q = [np.array(v, float) for v in q]
        n = np.cross(q[1] - q[0], q[2] - q[0])
        if np.linalg.norm(n) < 1e-12 and len(q) > 3:
            n = np.cross(q[2] - q[0], q[3] - q[0])
        n /= max(np.linalg.norm(n), 1e-12)
        k = len(pos)
        pos += q
        nor += [n] * len(q)
        tri += [(k, k + 1, k + 2)] + ([(k, k + 2, k + 3)] if len(q) > 3 else [])
    return np.array(pos, "<f4"), np.array(nor, "<f4"), np.array(tri, "<u2")


def blade(spine, edge, thick):
    quads = []
    for i in range(len(spine) - 1):
        (ax, ay), (bx, by), (cx, cy), (dx, dy) = spine[i], spine[i + 1], edge[i + 1], edge[i]
        ta, tb = thick[i], thick[i + 1]
        quads.append([(ax, ay, ta), (dx, dy, 0), (cx, cy, 0), (bx, by, tb)])
        quads.append([(ax, ay, -ta), (bx, by, -tb), (cx, cy, 0), (dx, dy, 0)])
        quads.append([(ax, ay, ta), (bx, by, tb), (bx, by, -tb), (ax, ay, -ta)])
    for (sx, sy), (ex, ey), t in ((spine[0], edge[0], thick[0]), (spine[-1], edge[-1], thick[-1])):
        quads.append([(sx, sy, t), (sx, sy, -t), (ex, ey, 0)])
    pos, nor, tri = _flat(quads)
    pos, nor = pos[:, [2, 1, 0]].copy(), nor[:, [2, 1, 0]].copy()  # the flat of a blade faces the side, as the cast's own do
    # Both ways round: a blade is seen from every side and its faces' winding follows the lines' direction.
    return np.concatenate([pos, pos]), np.concatenate([nor, -nor]), np.concatenate([tri, tri[:, ::-1] + len(pos)]).astype("<u2")


def faceted(profile, sides):
    ang = np.linspace(0, 2 * np.pi, sides, endpoint=False) + np.pi / sides
    quads = []
    for (y0, r0), (y1, r1) in zip(profile, profile[1:]):
        for j in range(sides):
            a, b = ang[j], ang[(j + 1) % sides]
            quads.append([(r0 * np.cos(a), y0, r0 * np.sin(a)), (r1 * np.cos(a), y1, r1 * np.sin(a)), (r1 * np.cos(b), y1, r1 * np.sin(b)), (r0 * np.cos(b), y0, r0 * np.sin(b))])
    return _flat(quads)


def piece(p):
    if p[1] == "blade":
        return blade(*p[2:])
    return faceted(p[1], p[2]) if len(p) > 2 else turned(p[1])


def turned(profile):
    """Vertices, normals and triangles of one band."""
    pts = np.array(profile, float)
    ang = np.linspace(0, 2 * np.pi, SIDES, endpoint=False)
    d = np.gradient(pts, axis=0)
    out = np.stack([d[:, 0], -d[:, 1]], 1)  # outward in (radius, y)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
    pos, nor = [], []
    for (y, r), (nr, ny) in zip(pts, out):
        for a in ang:
            pos.append((r * np.cos(a), y, r * np.sin(a)))
            nor.append((nr * np.cos(a), ny, nr * np.sin(a)))
    tri = []
    for i in range(len(pts) - 1):
        for j in range(SIDES):
            a, b = i * SIDES + j, i * SIDES + (j + 1) % SIDES
            tri += [(a, a + SIDES, b), (b, a + SIDES, b + SIDES)]
    return np.array(pos, "<f4"), np.array(nor, "<f4"), np.array(tri, "<u2")


def glb(shape):
    blob, views, accessors, prims, mats, names = b"", [], [], [], [], []

    def add(arr, target, kind, comp):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, "target": target})
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.size if kind == "SCALAR" else len(arr)), "type": kind}
        if kind == "VEC3" and target == 34962:
            acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accessors.append(acc)
        blob += arr.tobytes()
        return len(accessors) - 1

    for p in shape:
        name = p[0]
        pos, nor, tri = piece(p)
        if name not in names:
            names.append(name)
            s = np.array([int(COLOURS[name][i:i + 2], 16) / 255 for i in (0, 2, 4)])
            lin = np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)
            mats.append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*lin.round(4).tolist(), 1.0], "metallicFactor": 0.0, "roughnessFactor": 0.9}})
        prims.append({"attributes": {"POSITION": add(pos, 34962, "VEC3", 5126), "NORMAL": add(nor, 34962, "VEC3", 5126)},
                      "indices": add(tri.reshape(-1), 34963, "SCALAR", 5123), "material": names.index(name)})
    blob += b"\0" * (-len(blob) % 4)
    doc = {"asset": {"version": "2.0", "generator": "tools/odd_weapons.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"mesh": 0, "name": "weapon"}], "meshes": [{"name": "weapon", "primitives": prims}], "materials": mats,
           "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob


def main():
    table_path = ROOT / "models/weapons.json"
    table = json.loads(table_path.read_text())
    for name, shape in SHAPES.items():
        data = glb(shape)
        for folder in ("tools/parts/oni", "models"):
            (ROOT / folder / f"wpn_{name}.glb").write_bytes(data)
        ys = [v[1] if p[1] == "blade" else v[0] for p in shape for line in (p[2:4] if p[1] == "blade" else p[1:2]) for v in line]
        table[name] = dict(grip=[0, 0, 0], axis=[0, 1, 0], tip=round(max(ys), 2), butt=round(-min(ys), 2))
        print(name, len(data))
    table_path.write_text(json.dumps(table, indent=1) + "\n")


if __name__ == "__main__":
    main()
