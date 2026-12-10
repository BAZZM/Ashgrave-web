"""Append animations from a small GLB (same skeleton, matched by node name) to an animation GLB without touching
any existing byte of its binary buffer: new accessors/bufferViews go after the old data, 4-byte aligned.
    python -I merge_gait.py BASE.glb NEW.glb OUT.glb CLIP[,CLIP] [REPORT.txt]
Then proves that every pre-existing animation's sampler input/output accessor bytes (and accessor/channel
descriptions) are unchanged, and that the old binary chunk is a byte prefix of the new one."""
import hashlib, json, struct, sys

COMP = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(p):
    b = open(p, "rb").read()
    assert b[:4] == b"glTF"
    n = struct.unpack_from("<I", b, 12)[0]
    g = json.loads(b[20:20 + n])
    o = 20 + n
    bn, bt = struct.unpack_from("<II", b, o)
    assert bt == 0x004E4942
    return g, bytearray(b[o + 8:o + 8 + bn])


def write_glb(p, g, bin_):
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    bin_ = bytes(bin_) + b"\0" * (-len(bin_) % 4)
    total = 12 + 8 + len(js) + 8 + len(bin_)
    with open(p, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack("<II", len(bin_), 0x004E4942)); f.write(bin_)


def acc_bytes(g, bin_, i):
    a = g["accessors"][i]
    bv = g["bufferViews"][a["bufferView"]]
    assert "byteStride" not in bv and "sparse" not in a
    ln = a["count"] * COMP[a["componentType"]] * NCOMP[a["type"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return bytes(bin_[o:o + ln])


def anim_fingerprint(g, bin_):
    """name -> list of (channel target node name, path, interpolation, input acc desc+sha, output acc desc+sha)."""
    out = {}
    for an in g["animations"]:
        rows = []
        for ch in an["channels"]:
            s = an["samplers"][ch["sampler"]]
            r = [g["nodes"][ch["target"]["node"]]["name"], ch["target"]["path"], s.get("interpolation")]
            for k in ("input", "output"):
                a = {kk: vv for kk, vv in g["accessors"][s[k]].items() if kk not in ("bufferView", "byteOffset")}
                r += [json.dumps(a, sort_keys=True), hashlib.sha256(acc_bytes(g, bin_, s[k])).hexdigest()]
            rows.append(r)
        out[an["name"]] = rows
    return out


base_p, new_p, out_p, clips = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(",")
rep_p = sys.argv[5] if len(sys.argv) > 5 else None
G, BIN = read_glb(base_p)
N, NBIN = read_glb(new_p)
before = anim_fingerprint(G, BIN)
old_bin = bytes(BIN)
have = {a["name"] for a in G["animations"]}
assert not have & set(clips), f"already present: {have & set(clips)} (merge from the original file)"
name2idx = {nd["name"]: i for i, nd in enumerate(G["nodes"])}
assert len(name2idx) == len(G["nodes"]), "duplicate node names in base"
# the new file's skeleton must be the base's: same rest TRS for every node it animates
for i, nd in enumerate(N["nodes"]):
    if nd["name"] in name2idx:
        bnd = G["nodes"][name2idx[nd["name"]]]
        for k in ("translation", "rotation", "scale"):
            va, vb = nd.get(k), bnd.get(k)
            if va or vb:
                da = va or ([0, 0, 0, 1] if k == "rotation" else [1, 1, 1] if k == "scale" else [0, 0, 0])
                db = vb or ([0, 0, 0, 1] if k == "rotation" else [1, 1, 1] if k == "scale" else [0, 0, 0])
                assert max(abs(x - y) for x, y in zip(da, db)) < 1e-5, (nd["name"], k, da, db)
acc_map = {}


def copy_acc(i):
    if i in acc_map:
        return acc_map[i]
    data = acc_bytes(N, NBIN, i)
    BIN.extend(b"\0" * (-len(BIN) % 4))
    G["bufferViews"].append({"buffer": 0, "byteOffset": len(BIN), "byteLength": len(data)})
    BIN.extend(data)
    a = dict(N["accessors"][i]); a["bufferView"] = len(G["bufferViews"]) - 1; a.pop("byteOffset", None)
    G["accessors"].append(a)
    acc_map[i] = len(G["accessors"]) - 1
    return acc_map[i]


ref_layout = [(r[0], r[1]) for r in before["Running_A"]]
for an in N["animations"]:
    if an["name"] not in clips:
        continue
    samplers = [{"input": copy_acc(s["input"]), "output": copy_acc(s["output"]), "interpolation": s.get("interpolation", "LINEAR")}
                for s in an["samplers"]]
    channels = []
    for ch in an["channels"]:
        nm = N["nodes"][ch["target"]["node"]]["name"]
        channels.append({"sampler": ch["sampler"], "target": {"node": name2idx[nm], "path": ch["target"]["path"]}})
    lay = [(N["nodes"][c["target"]["node"]]["name"], c["target"]["path"]) for c in an["channels"]]
    assert sorted(lay) == sorted(ref_layout), f"{an['name']}: tracks differ from Running_A"
    G["animations"].append({"name": an["name"], "channels": channels, "samplers": samplers})
missing = set(clips) - {a["name"] for a in G["animations"]}
assert not missing, missing
# appended at the end: the existing animations keep their indices
BIN.extend(b"\0" * (-len(BIN) % 4))
G["buffers"][0]["byteLength"] = len(BIN)
write_glb(out_p, G, BIN)

# ---- proof, from the file as written
G2, BIN2 = read_glb(out_p)
after = anim_fingerprint(G2, BIN2)
lines = []
ok = True
for name, rows in before.items():
    same = after.get(name) == rows
    ok &= same
    n_acc = len({(r[3], r[4]) for r in rows} | {(r[5], r[6]) for r in rows})
    lines.append(f"{name:36s} channels {len(rows):3d}  input/output accessor bytes {'IDENTICAL' if same else 'DIFFERENT'}")
prefix = bytes(BIN2[:len(old_bin)]) == old_bin
lines.append(f"old BIN chunk ({len(old_bin)} B) is a byte prefix of the new BIN chunk ({len(BIN2)} B): {prefix}")
lines.append(f"node count {len(G['nodes'])} unchanged, skins/meshes/scenes unchanged: "
             f"{json.loads(json.dumps(G2['nodes'])) == read_glb(base_p)[0]['nodes'] and G2['skins'] == read_glb(base_p)[0]['skins'] and G2['meshes'] == read_glb(base_p)[0]['meshes'] and G2['scenes'] == read_glb(base_p)[0]['scenes']}")
lines.append(f"animations: {len(before)} before, {len(after)} after; added {sorted(set(after) - set(before))}")
lines.append("RESULT: " + ("PASS" if ok and prefix else "FAIL"))
txt = "\n".join(lines)
print(txt)
if rep_p:
    open(rep_p, "w").write(txt + "\n")
sys.exit(0 if ok and prefix else 1)
