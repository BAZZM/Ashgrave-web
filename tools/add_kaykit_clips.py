"""Append KayKit weapon clips to the slim figures' clip library (models/anims_slim.glb).

The slim body keeps KayKit's 41 bones with KayKit's rest orientations (docs/art-to-3d basebody REPORT.md), so a KayKit
clip's bone rotations play on it unchanged. Only rotations and the hips' movement are copied (the game drops every
other position and scale track when it reads the file, mj_figure.gd); the hips' movement is scaled from KayKit's
units to the slim body's by the two hips' rest heights.

    python3 -I tools/add_kaykit_clips.py Skeleton_Warrior.glb models/anims_slim.glb [--measure]

Skeleton_Warrior.glb: KayKit Character Pack: Skeletons 1.0 (CC0), addons/kaykit_character_pack_skeletons/Characters/gltf/
of github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0. Clips already in the target are
left alone, so a second run changes nothing. --measure prints, per clip, the time of the weapon hand's fastest
movement (the blow's contact), for the tables in game/scripts/rig_clips.gd.
"""
import json
import struct
import sys

import numpy as np

CLIPS = ["1H_Melee_Attack_Slice_Diagonal", "2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab",
         "2H_Melee_Attack_Spin", "Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Slice",
         "Dualwield_Melee_Attack_Stab", "2H_Melee_Attack_Spinning", "2H_Melee_Idle"]
CT = {5126: np.float32}
NC = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def load(p):
    b = open(p, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    off = 20 + n
    bl = struct.unpack("<I", b[off:off + 4])[0]
    return j, bytearray(b[off + 8:off + 8 + bl])


def save(p, j, bin_):
    while len(bin_) % 4:
        bin_.append(0)
    j["buffers"][0]["byteLength"] = len(bin_)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    open(p, "wb").write(out)


def acc(j, bin_, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    k = NC[a["type"]]
    off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(bytes(bin_[off:off + a["count"] * k * 4]), dtype=np.float32).reshape(a["count"], k)


def put(j, bin_, arr, kind):
    while len(bin_) % 4:
        bin_.append(0)
    data = np.ascontiguousarray(arr, dtype=np.float32).tobytes()
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data)})
    bin_ += data
    a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126, "count": int(arr.shape[0]), "type": kind}
    if kind == "SCALAR":
        a["min"] = [float(arr.min())]
        a["max"] = [float(arr.max())]
    j["accessors"].append(a)
    return len(j["accessors"]) - 1


def node_named(j, name):
    for i, n in enumerate(j["nodes"]):
        if n.get("name") == name:
            return i
    return -1


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def sample(times, vals, t):
    if t <= times[0]:
        return vals[0]
    if t >= times[-1]:
        return vals[-1]
    k = int(np.searchsorted(times, t)) - 1
    f = (t - times[k]) / max(times[k + 1] - times[k], 1e-6)
    v = vals[k] * (1 - f) + vals[k + 1] * f
    return v / np.linalg.norm(v) if len(v) == 4 else v


def measure(j, bin_, anim):
    parent = {}
    for i, n in enumerate(j["nodes"]):
        for c in n.get("children", []):
            parent[c] = i
    tracks = {}
    end = 0.0
    for c in anim["channels"]:
        s = anim["samplers"][c["sampler"]]
        t = acc(j, bin_, s["input"])[:, 0]
        end = max(end, float(t[-1]))
        tracks[(c["target"]["node"], c["target"]["path"])] = (t, acc(j, bin_, s["output"]))

    def world(i, t):
        n = j["nodes"][i]
        r = tracks.get((i, "rotation"))
        q = sample(*r, t) if r else np.array(n.get("rotation", [0, 0, 0, 1]))
        p = tracks.get((i, "translation"))
        tr = sample(*p, t) if p else np.array(n.get("translation", [0, 0, 0]))
        m = np.eye(4)
        m[:3, :3] = quat_mat(q)
        m[:3, 3] = tr
        return world(parent[i], t) @ m if i in parent else m

    hands = [node_named(j, "handslot.r"), node_named(j, "handslot.l")]
    hands = [h for h in hands if h >= 0] or [node_named(j, "hand.r")]
    ts = np.arange(0.0, end + 1e-4, 1.0 / 60.0)
    best = (0.0, 0.0)
    for h in hands:
        # the blade's tip, about one KayKit unit out along the hand slot's own up axis
        pts = np.array([(world(h, t) @ np.array([0, 1.0, 0, 1]))[:3] for t in ts])
        sp = np.linalg.norm(np.diff(pts, axis=0), axis=1) * 60.0
        k = int(np.argmax(sp))
        if sp[k] > best[1]:
            best = (float(ts[k + 1]), float(sp[k]))
    return end, best[0]


def main():
    src, dst = sys.argv[1], sys.argv[2]
    sj, sb = load(src)
    by_name = {a["name"]: a for a in sj["animations"]}
    if "--measure" in sys.argv:
        for name in CLIPS:
            end, hit = measure(sj, sb, by_name[name])
            print("%-34s length %.3f  fastest at %.3f" % (name, end, hit))
        return
    dj, db = load(dst)
    have = {a["name"] for a in dj["animations"]}
    s_hips = np.array(sj["nodes"][node_named(sj, "hips")]["translation"])
    d_hips = np.array(dj["nodes"][node_named(dj, "hips")]["translation"])
    ratio = d_hips[1] / s_hips[1]
    added = []
    for name in CLIPS:
        if name in have:
            continue
        a = by_name[name]
        out = {"name": name, "channels": [], "samplers": []}
        for c in a["channels"]:
            path = c["target"]["path"]
            bone = sj["nodes"][c["target"]["node"]]["name"]
            if path == "scale" or (path == "translation" and bone != "hips"):
                continue
            di = node_named(dj, bone)
            if di < 0:
                continue
            s = a["samplers"][c["sampler"]]
            t = acc(sj, sb, s["input"])
            v = acc(sj, sb, s["output"]).copy()
            if path == "translation":
                v = d_hips + (v - s_hips) * ratio
            out["samplers"].append({"input": put(dj, db, t, "SCALAR"), "output": put(dj, db, v, "VEC4" if path == "rotation" else "VEC3"),
                                    "interpolation": s.get("interpolation", "LINEAR")})
            out["channels"].append({"sampler": len(out["samplers"]) - 1, "target": {"node": di, "path": path}})
        dj["animations"].append(out)
        added.append(name)
    save(dst, dj, db)
    print("added %d clips: %s" % (len(added), ", ".join(added)))


if __name__ == "__main__":
    main()
