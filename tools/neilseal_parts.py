#!/usr/bin/env python3
"""The drawn parts of the NEILSEAL ARMOUR (what Neil the Seal drops): a seal's head worn as a hood, a flipper on each
shoulder and a shield with his face, as plain meshes in tools/parts/oni/ like the parts drawn in Blender. Then, as for
those: tools/tailor_import.py, tools/tailor_cast.py, node tools/low_figures.mjs, and tools/set_icons.py neilseal_hood
neilseal_armour neilseal_shield. Metres, the body's own T-pose, +y up, +z the way the wearer faces. Python 3 + NumPy."""
import json
import struct
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent / "parts" / "oni"
INKS = {"iron_grey": "69768F", "iron_dark": "46506E", "bone_ivory": "C8C6BC", "shadow": "0D0F1A", "blood_dark": "B3342A",
        "leather": "6B5540", "cloth_bone": "EFE7D2"}


class Mesh:
    def __init__(self):
        self.by = {}

    def add(self, ink, pos, tris):
        """A smooth surface; its normals are the mean of the faces round each point (points in one place count as one)."""
        pos, tris = np.asarray(pos, float), np.asarray(tris, int)
        face = np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]])
        keep = np.linalg.norm(face, axis=1) > 1e-10
        tris, face = tris[keep], face[keep]
        _, weld = np.unique(pos.round(5), axis=0, return_inverse=True)
        weld = weld.ravel()
        n = np.zeros((weld.max() + 1, 3))
        for k in range(3):
            np.add.at(n, weld[tris[:, k]], face)
        n = n[weld]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.by.setdefault(ink, []).append((pos, n, tris))

    def grid(self, ink, p, ring=True, flip=False):
        """Rows of points (rows, columns, 3); `ring` joins the last column to the first."""
        r, c = p.shape[:2]
        i, j = np.meshgrid(np.arange(r - 1), np.arange(c if ring else c - 1), indexing="ij")
        a, b = i * c + j, i * c + (j + 1) % c
        t = np.concatenate([np.stack([a, b, a + c], -1), np.stack([b, b + c, a + c], -1)]).reshape(-1, 3)
        self.add(ink, p.reshape(-1, 3), t[:, ::-1] if flip else t)

    def tube(self, ink, pts, radii, segs=12, wide=1.0, high=1.0):
        """A round tube along pts; wide and high flatten it across and along the plane it bends in."""
        pts = np.asarray(pts, float)
        rows, side = [], None
        for i, (q, r) in enumerate(zip(pts, radii)):
            t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            t /= np.linalg.norm(t)
            u = side if side is not None else np.cross([0, 1, 0] if abs(t[1]) < .9 else [0, 0, 1], t)
            u = u - t * (u @ t)
            side = u = u / np.linalg.norm(u)
            a = np.linspace(0, 2 * np.pi, segs, endpoint=False)[:, None]
            rows.append(q + r * (np.cos(a) * u * wide + np.sin(a) * np.cross(t, u) * high))
        self.grid(ink, np.stack(rows), flip=False)

    def ball(self, ink, at, size, rows=8, segs=12):
        a, b = np.linspace(0, np.pi, rows)[:, None], np.linspace(0, 2 * np.pi, segs, endpoint=False)[None]
        p = np.stack([np.sin(a) * np.cos(b), np.cos(a) * np.ones_like(b), np.sin(a) * np.sin(b)], -1)
        self.grid(ink, p * size + at, flip=True)

    def save(self, name):
        blob, views, acc, prims, mats = b"", [], [], [], []

        def put(a, kind, comp, target):
            nonlocal blob
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target))
            row = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
            if kind == "VEC3":
                row.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            acc.append(row)
            blob += a.tobytes()
            blob += b"\0" * (-len(blob) % 4)
            return len(acc) - 1
        for ink, bits in self.by.items():
            base = np.cumsum([0] + [len(b[0]) for b in bits])
            pos, nor = (np.concatenate([b[i] for b in bits]).astype("<f4") for i in (0, 1))
            idx = np.concatenate([b[2] + o for b, o in zip(bits, base)]).reshape(-1, 1).astype("<u2")
            c = np.array([int(INKS[ink][i:i + 2], 16) / 255 for i in (0, 2, 4)])
            lin = np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
            mats.append(dict(name=ink, pbrMetallicRoughness=dict(baseColorFactor=[*lin.tolist(), 1], metallicFactor=0, roughnessFactor=.9)))
            prims.append(dict(attributes=dict(POSITION=put(pos, "VEC3", 5126, 34962), NORMAL=put(nor, "VEC3", 5126, 34962)),
                              indices=put(idx, "SCALAR", 5123, 34963), material=len(mats) - 1))
        g = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)],
                 meshes=[dict(name=name, primitives=prims)], materials=mats, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))])
        j = json.dumps(g, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        (OUT / f"{name}.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j
                                          + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
        print(name, sum(len(b[2]) for q in self.by.values() for b in q), "triangles")


def face(m, at, k, turn=1.0):
    """Eyes, muzzle, nose and whiskers of the seal, about `at`, `k` times as large."""
    at = np.array(at, float)
    for s in (-1, 1):
        m.ball("bone_ivory", at + np.array([.042 * s, -.012, .052]) * k, np.array([.05, .038, .042]) * k)
        for w in range(3):
            a = at + np.array([.07 * s, -.012 - .013 * w, .07]) * k
            m.tube("cloth_bone", [a, a + np.array([.07 * s, -.004 - .012 * w, .0]) * k, a + np.array([.13 * s, -.03 - .022 * w, -.02]) * k],
                   np.array([.0042, .0034, .001]) * k, 4)
    # The nose hangs over the muzzle.
    m.tube("iron_dark", at + np.array([[0, .055, .0], [0, .062, .05], [0, .045, .105], [0, .008, .13], [0, -.03, .125], [0, -.042, .12]]) * k,
           np.array([.03, .056, .053, .043, .03, .004]) * k, 12)


def hood():
    m = Mesh()
    # The hide over the head, open at the wearer's face: rings from the crown down to the nape.
    ang = np.linspace(0, 2 * np.pi, 28, endpoint=False)
    for ink, grow, flip in (("iron_grey", 0.0, True), ("shadow", -.012, False)):
        rows = []
        for y, rx, rz, zc, gap in ((1.893, .004, .004, -.01, 0), (1.885, .06, .066, -.012, 0), (1.86, .108, .116, -.015, 0), (1.815, .143, .15, -.02, 0),
                                   (1.765, .156, .162, -.025, .0), (1.735, .158, .163, -.027, .72), (1.68, .156, .16, -.03, .86), (1.61, .15, .155, -.035, .9),
                                   (1.55, .158, .16, -.04, .86), (1.50, .175, .172, -.045, .8)):
            a = ang.copy()
            if gap:  # the points that would cross the face gather at its edge
                front = np.angle(np.exp(1j * (a - np.pi / 2)))
                a = np.pi / 2 + np.sign(front + 1e-9) * np.maximum(np.abs(front), gap)
            rows.append(np.stack([np.cos(a) * (rx + grow), np.full_like(a, y + grow * (y > 1.8)), np.sin(a) * (rz + grow) + zc], -1))
        p = np.stack(rows)
        # No skin across the open face: the ring is cut there.
        cut = int(np.argmin(np.abs(ang - np.pi / 2)))
        p = np.roll(p, -cut - 1, axis=1)
        m.grid(ink, p[:5], flip=flip)
        m.grid(ink, p[4:], ring=False, flip=flip)
    face(m, (0, 1.785, .115), 1.0)
    for s in (-1, 1):
        m.ball("shadow", np.array([.088 * s, 1.822, .095]), np.array([.026, .03, .026]))
        m.ball("cloth_bone", np.array([.096 * s, 1.834, .117]), np.array([.008, .008, .006]), 5, 8)
    # The red band round it, knotted behind.
    a = np.linspace(0, 2 * np.pi, 25)
    ring = np.stack([np.cos(a) * .134, 1.848 + .012 * np.sin(a), np.sin(a) * .141 - .017], -1)
    m.tube("blood_dark", ring, [.013] * 25, 6)
    for s in (-1, 1):
        m.tube("blood_dark", [[0, 1.836, -.158], [.03 * s, 1.80, -.2], [.05 * s, 1.72, -.225], [.06 * s, 1.63, -.225]], [.014, .022, .024, .014], 6, 1.0, .35)
    m.save("head_neilseal")


def shoulders():
    for s, n in ((1, "l"), (-1, "r")):
        m = Mesh()
        # A flipper laid over the shoulder, its tip out past the arm.
        pts = np.array([[.15, 1.565, -.02], [.19, 1.592, -.02], [.27, 1.588, -.025], [.35, 1.545, -.04], [.42, 1.475, -.06], [.455, 1.425, -.075], [.46, 1.418, -.077]])
        m.tube("iron_dark", pts * [s, 1, 1], [.03, .1, .135, .13, .1, .05, .004], 16, 1.0, .3)
        for z in (-.055, 0.0, .055):  # the bones of it, as ridges
            q = np.array([[.22, 1.625, -.022 + z], [.30, 1.612, -.03 + z], [.375, 1.557, -.05 + z * .9], [.43, 1.488, -.068 + z * .6]])
            m.tube("iron_grey", q * [s, 1, 1], [.004, .012, .012, .004], 6)
        a = np.linspace(0, 2 * np.pi, 17)
        band = np.stack([np.full_like(a, .185) * s, 1.587 + np.sin(a) * .042, -.02 + np.cos(a) * .108], -1)
        m.tube("blood_dark", band, [.012] * 17, 6)
        m.save(f"shoulder_{n}_neilseal")


def shield():
    m = Mesh()
    a = np.linspace(0, 2 * np.pi, 28, endpoint=False)
    def dome(ink, rx, ry, deep, z, cy=0.0, rows=7, flip=True):
        r = np.linspace(0.001, 1, rows)
        m.grid(ink, np.stack([np.stack([np.cos(a) * rx * k, np.sin(a) * ry * k + cy, np.full_like(a, z + deep * (1 - k * k))], -1) for k in r]), flip=not flip)
    dome("iron_grey", .27, .37, .085, 0.0)
    dome("leather", .27, .37, .06, 0.0, flip=False)
    dome("bone_ivory", .17, .14, .03, .064, -.18, 5)
    b = np.linspace(0, 2 * np.pi, 33)
    m.tube("iron_dark", np.stack([np.cos(b) * .272, np.sin(b) * .372, np.zeros_like(b)], -1), [.02] * 33, 8)
    face(m, (0, -.02, .06), 1.7)
    for s in (-1, 1):
        m.ball("shadow", np.array([.115 * s, .1, .07]), np.array([.038, .044, .03]))
        m.ball("cloth_bone", np.array([.126 * s, .118, .095]), np.array([.011, .011, .008]), 5, 8)
    x = np.linspace(-.205, .205, 11)
    m.tube("blood_dark", np.stack([x, .225 + .02 * np.cos(x * 7), .085 * (1 - (x / .27) ** 2 - .37) + .012], -1), [.02] * 11, 6, 1.4, 1.0)
    m.save("shield_neilseal")


if __name__ == "__main__":
    hood()
    shoulders()
    shield()
