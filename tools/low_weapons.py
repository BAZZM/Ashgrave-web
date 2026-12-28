#!/usr/bin/env python3
"""The phone tier's lighter weapons: models/low/wpn_*.glb with fewer surfaces, and their names in models/low/index.json.

Three Ruin knights in view cost the phone tier 24 surfaces for a pole axe (5) and a tall shield (3) each, and three Ruin Seers 15 for
their lantern crooks; every surface is a draw call. Here the small parts take the colour of the part they sit on (MERGE: the surface kept, then those folded
into it), so the phone draws 2 and 2. The desktop tier never reads these (mj_figure.gd `_fetch_file` asks for the light
copy on phones only). A phone hero's dyed pole axe loses the colours of the folded parts.

  python3 tools/low_weapons.py        after one of these models changes
"""
import hashlib
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent / "models"
MERGE = {
    "wpn_pole_axe.glb": [["robe_charcoal", "cloth_bone", "blood_dark"], ["steel", "iron_grey"]],
    "wpn_shield_keeper_tall.glb": [["robe_charcoal", "leather"], ["iron_grey"]],
    "wpn_lantern_crook.glb": [["robe_charcoal", "iron_grey", "blood_dark", "bone_ivory"], ["ember"]],  # the Ruin Seers': the light stays its own
}


def lighten(data, groups):
    n = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + n])
    blob = data[28 + n:]
    names = [m["name"] for m in doc["materials"]]
    assert sorted(names) == sorted(x for g in groups for x in g), names
    assert len(doc["meshes"]) == 1

    def read(i, dtype, width):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(blob, dtype, a["count"] * width, at).reshape(-1, width) if width > 1 else np.frombuffer(blob, dtype, a["count"], at)

    out, views, accessors, prims = b"", [], [], []

    def add(arr, target, kind, comp):
        nonlocal out
        out += b"\0" * (-len(out) % 4)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": arr.nbytes, "target": target})
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.size if kind == "SCALAR" else len(arr)), "type": kind}
        if kind == "VEC3" and target == 34962:
            acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accessors.append(acc)
        out += arr.tobytes()
        return len(accessors) - 1

    for g in groups:
        pos, nor, idx, base = [], [], [], 0
        for p in doc["meshes"][0]["primitives"]:
            if names[p["material"]] not in g:
                continue
            assert set(p["attributes"]) == {"POSITION", "NORMAL"}
            ia = doc["accessors"][p["indices"]]
            pos.append(read(p["attributes"]["POSITION"], "<f4", 3))
            nor.append(read(p["attributes"]["NORMAL"], "<f4", 3))
            idx.append(read(p["indices"], {5123: "<u2", 5125: "<u4"}[ia["componentType"]], 1).astype(np.int64) + base)
            base += len(pos[-1])
        assert base < 65536
        prims.append({"attributes": {"POSITION": add(np.concatenate(pos), 34962, "VEC3", 5126), "NORMAL": add(np.concatenate(nor), 34962, "VEC3", 5126)},
                      "indices": add(np.concatenate(idx).astype("<u2"), 34963, "SCALAR", 5123), "material": names.index(g[0])})
    out += b"\0" * (-len(out) % 4)
    doc["meshes"][0]["primitives"] = prims
    keep = [names.index(g[0]) for g in groups]
    doc["materials"] = [doc["materials"][i] for i in keep]
    for p in prims:
        p["material"] = keep.index(p["material"])
    doc["bufferViews"], doc["accessors"], doc["buffers"] = views, accessors, [{"byteLength": len(out)}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(out)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(out), 0x004E4942) + out


def main():
    at = ROOT / "low/index.json"
    index = json.loads(at.read_text())
    for f, groups in MERGE.items():
        data = (ROOT / f).read_bytes()
        light = lighten(data, groups)
        (ROOT / "low" / f).write_bytes(light)
        index[f] = {"of": hashlib.sha256(data).hexdigest()[:10], "low": True}
        print(f, len(data), "to", len(light), "bytes,", len(groups), "surfaces")
    at.write_text(json.dumps(index, indent=1) + "\n")


if __name__ == "__main__":
    main()
