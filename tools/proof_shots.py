#!/usr/bin/env python3
"""The Stage 3 character proof: its pictures and its measures (docs/CHAR_PROOF.md, docs/FIDELITY.md section 3).

  python3 tools/build.py --rig                                   (the proof needs a pack with the rig in it)
  python3 tools/proof_shots.py jobs OUT.json [pictures|sil|perf]  the job list for tools/look_shots.js (all three kinds
                                                                  when none is named)
  node tools/look_shots.js --jobs=OUT.json --out=DIR --conc=2     (DIR outside the repo)
  python3 tools/proof_shots.py pack DIR [docs/art/proof]          DIR/*.png to WebP, and the contact sheet
  python3 tools/proof_shots.py sil DIR                            silhouette differences and on-screen heights
  python3 tools/proof_shots.py perf DIR                           draw calls, primitives, texture and video memory
  python3 tools/proof_shots.py tris [assets_src/rig]              triangles of every mesh, from the .glb files

The proof is the rig flag together with the Cinderlight look (`--rig --look=a`). `pack` and `sil` need Pillow, and
`sil` numpy.
"""
import json
import os
import struct
import sys

P = ["--rig", "--look=a"]
T = lambda name, *more: ["--looktest=proof-" + name] + list(more) + P
DUEL = ["--shot=/tmp/none.png", "--shot-when=pvp", "--at=-112,40", "--g3duel=3.14", "--g3foe=thrall", "--g3empty", "--g3hud"]
LAND = ["--golden=b1-land"]
# name, game args, console line to wait for, caption, also at 1920x1080
PICTURES = [
    ("hero", T("hero"), "PROOF ready", "The heir, starting set", True),
    ("hero-warden", T("hero", "--proof-set=warden"), "PROOF ready", "The heir, Warden set", True),
    ("sets", T("sets"), "PROOF ready", "Starting set and Warden set", True),
    ("sets-back", T("sets", "--proof-yaw=180"), "PROOF ready", "The two sets from behind", False),
    ("duel", DUEL + P, "G3SHOT full", "Heir against the Field Thrall, on the land", True),
    ("duel-arena", ["--golden=duel-hud", "--wild=thrall"] + P, "GOLDEN ready", "Heir against the Field Thrall, arena", True),
    ("cast", T("cast"), "PROOF ready", "Heir and Field Thrall", True),
    ("brand", T("brand"), "PROOF ready", "Warden's Brand at levels 0, 1, 2", True),
    ("land", LAND + P, "GOLDEN ready", "The heir on the north road", False),
    ("hero-nodetail", T("hero", "--proof-nodetail"), "PROOF ready", "Question 3: no grain", False),
    ("hero-bump", T("hero", "--proof-bump"), "PROOF ready", "Question 3: grain with relief", True),
    ("hero-warden-bump", T("hero", "--proof-set=warden", "--proof-bump"), "PROOF ready", "Question 3: Warden set with relief", False),
    ("duel-mannequin", DUEL + ["--look=a"], "G3SHOT full", "For comparison: the same duel with mannequins", False),
    ("land-mannequin", LAND + ["--look=a"], "GOLDEN ready", "For comparison: the mannequin on the north road", False),
]
SIZES = [(1920, 1080), (817, 645)]
# The silhouette measure: (figure, view, pose) drawn black on white at the phone's size and the desktop window's.
SIL_SIZES = [(844, 390), (817, 645)]
SIL = [(f, v, p) for f in ("start", "warden", "thrall") for v, p in (("land", "idle"), ("duel", "over"))]
SIL += [("brand%d" % i, "duel", "over") for i in range(3)]
SIL += [("brand%d+Brand" % i, "duel", "over") for i in range(3)]  # the blade alone
SIL += [("start", "duel", "idle"), ("mann-start", "land", "idle"), ("mann-thrall", "land", "idle"), ("mann-start", "duel", "idle")]
# Pairs that must differ, and by how much at (phone, desktop); None = recorded only.
PAIRS = [
    ("start", "warden", "land", "idle", (12, 8)), ("start", "warden", "duel", "over", (12, 8)),
    ("start", "thrall", "land", "idle", (12, 8)), ("start", "thrall", "duel", "over", (12, 8)),
    ("brand0", "brand1", "duel", "over", (None, 8)), ("brand1", "brand2", "duel", "over", (None, 8)),
    ("brand0", "brand2", "duel", "over", (None, 8)),
    ("brand0+Brand", "brand1+Brand", "duel", "over", (None, None)), ("brand1+Brand", "brand2+Brand", "duel", "over", (None, None)),
    ("brand0+Brand", "brand2+Brand", "duel", "over", (None, None)),
    ("start", "mann-start", "land", "idle", (None, None)),
]
# The frozen duel and the north road (docs/art/DIRECTIONS.md), mannequins against the proof.
PERF_VIEWS = [("817", 817, 645, 1, "full"), ("1920", 1920, 1080, 1, "full"), ("phone", 844, 390, 2, "safe")]
PERF = [("duel", DUEL, "G3SHOT full"), ("land", LAND, "GOLDEN ready")]


def jobs(out, kinds):
    js = []
    if "pictures" in kinds:
        for w, h in SIZES:
            for name, args, wait, _cap, big in PICTURES:
                if w > 1000 and not big:
                    continue
                js.append({"name": "%s-%d" % (name, w), "w": w, "h": h, "args": args, "query": "quality=full", "wait": wait, "after": 1.0})
    if "sil" in kinds:
        for w, h in SIL_SIZES:
            for f, v, p in SIL:
                a = T("sil", "--proof-sil", "--proof-fig=" + f.split("+")[0], "--proof-view=" + v, "--proof-pose=" + p)
                if "+" in f:
                    a.insert(1, "--proof-part=" + f.split("+")[1])
                js.append({"name": "sil-%s-%s-%s-%d" % (f, v, p, w), "w": w, "h": h, "args": a, "query": "quality=full",
                           "wait": "PROOF ready", "after": 0.6, "echo": "PROOF figure"})
    if "perf" in kinds:
        for tag, w, h, dpr, q in PERF_VIEWS:
            for name, args, wait in PERF:
                for who, extra in (("mannequin", ["--look=a"]), ("proof", P)):
                    js.append({"name": "perf-%s-%s-%s" % (name, tag, who), "w": w, "h": h, "dpr": dpr, "args": args + extra,
                               "query": "quality=" + q, "wait": wait, "after": 2.0, "perf": True})
    with open(out, "w") as f:
        json.dump(js, f, indent=1)
    print("%d jobs -> %s" % (len(js), out))


def pack(src, dst):
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(dst, exist_ok=True)
    total = 0
    cells = []
    for name, _a, _w, cap, _big in PICTURES:
        for w in (1920, 817):
            p = os.path.join(src, "%s-%d.png" % (name, w))
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGB")
            o = os.path.join(dst, "%s-%d.webp" % (name, w))
            im.save(o, "WEBP", quality=72 if w > 1000 else 80, method=6)
            total += os.path.getsize(o)
            if w == 817:
                cells.append((im, cap))
    cols, cw = 4, 560
    ch = int(cw * 645 / 817)
    rows = (len(cells) + cols - 1) // cols
    pad, lab = 6, 26
    sheet = Image.new("RGB", (cols * (cw + pad) + pad, rows * (ch + lab + pad) + pad), (12, 11, 13))
    d = ImageDraw.Draw(sheet)
    fp = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    font = ImageFont.truetype(fp, 15) if os.path.exists(fp) else ImageFont.load_default()
    for i, (im, cap) in enumerate(cells):
        x = pad + (i % cols) * (cw + pad)
        y = pad + (i // cols) * (ch + lab + pad)
        sheet.paste(im.resize((cw, ch), Image.LANCZOS), (x, y))
        d.text((x + 4, y + ch + 4), cap, fill=(207, 198, 180), font=font)
    o = os.path.join(dst, "contact-sheet.webp")
    sheet.save(o, "WEBP", quality=78, method=6)
    total += os.path.getsize(o)
    # The silhouettes that were measured, as one small sheet.
    sil = [(f, v, p) for f, v, p in SIL if os.path.exists(os.path.join(src, "sil-%s-%s-%s-844.png" % (f, v, p)))]
    if sil:
        sw, sh = 422, 195
        cols = 4
        rows = (len(sil) + cols - 1) // cols
        s2 = Image.new("RGB", (cols * (sw + pad) + pad, rows * (sh + lab + pad) + pad), (12, 11, 13))
        d2 = ImageDraw.Draw(s2)
        for i, (f, v, p) in enumerate(sil):
            im = Image.open(os.path.join(src, "sil-%s-%s-%s-844.png" % (f, v, p))).convert("RGB")
            x = pad + (i % cols) * (sw + pad)
            y = pad + (i // cols) * (sh + lab + pad)
            s2.paste(im.resize((sw, sh), Image.LANCZOS), (x, y))
            d2.text((x + 4, y + sh + 4), "%s, %s camera, %s" % (f, v, p), fill=(207, 198, 180), font=font)
        o = os.path.join(dst, "silhouettes-844.webp")
        s2.save(o, "WEBP", quality=70, method=6)
        total += os.path.getsize(o)
    print("%d pictures in the sheet; %.2f MB in %s" % (len(cells), total / 1048576.0, dst))


def _mask(path):
    import numpy as np
    from PIL import Image
    a = np.asarray(Image.open(path).convert("RGB"), dtype=np.int32)
    m = a.max(axis=2) < 40  # the figure is drawn pure black; the land's own things in view are not
    # Keep the patch that holds the thickest black (the figure, or a blade alone); a far hut's dark side is dropped.
    def grow(x):
        y = x.copy()
        y[1:] |= x[:-1]; y[:-1] |= x[1:]; y[:, 1:] |= x[:, :-1]; y[:, :-1] |= x[:, 1:]
        return y
    def shrink(x):
        y = x.copy()
        y[1:] &= x[:-1]; y[:-1] &= x[1:]; y[:, 1:] &= x[:, :-1]; y[:, :-1] &= x[:, 1:]
        return y
    seed = m
    while True:
        nxt = shrink(seed)
        if not nxt.any():
            break
        seed = nxt
    if seed.any():
        ys, xs = np.nonzero(seed)
        got = np.zeros_like(m)
        got[ys[0], xs[0]] = True
        while True:
            nxt = grow(got) & m
            if (nxt == got).all():
                break
            got = nxt
        m = got
    return m


def sil(src):
    import numpy as np
    ok = True
    print("silhouette difference = pixels in one outline and not the other / pixels in either")
    for a, b, v, p, gates in PAIRS:
        for (w, _h), gate in zip(SIL_SIZES, gates):
            pa = os.path.join(src, "sil-%s-%s-%s-%d.png" % (a, v, p, w))
            pb = os.path.join(src, "sil-%s-%s-%s-%d.png" % (b, v, p, w))
            if not (os.path.exists(pa) and os.path.exists(pb)):
                print("  missing  %s / %s %s %s at %d" % (a, b, v, p, w))
                ok = False
                continue
            if "+" in a:
                gate = None
            ma, mb = _mask(pa), _mask(pb)
            union = int(np.logical_or(ma, mb).sum())
            diff = 100.0 * int(np.logical_xor(ma, mb).sum()) / max(1, union)
            good = gate is None or diff >= gate
            ok = ok and good
            print("  %s %-12s against %-12s %s camera, %-5s at %4d wide: %5.1f%%%s" % (
                "ok " if good else "BAD", a, b, v, p, w, diff, "" if gate is None else "  (at least %d%%)" % gate))
    print("on-screen size of the figure (pixels, CSS): height x width")
    for f, v, p in SIL:
        cells = []
        for w, _h in SIL_SIZES:
            pa = os.path.join(src, "sil-%s-%s-%s-%d.png" % (f, v, p, w))
            if not os.path.exists(pa):
                continue
            m = _mask(pa)
            ys = np.where(m.any(axis=1))[0]
            xs = np.where(m.any(axis=0))[0]
            if len(ys):
                cut = " (cut by the frame)" if ys[-1] >= m.shape[0] - 1 or xs[0] == 0 else ""
                cells.append("%d wide: %d x %d%s" % (w, ys[-1] - ys[0] + 1, xs[-1] - xs[0] + 1, cut))
        print("  %-12s %s camera, %-5s  %s" % (f, v, p, ";  ".join(cells)))
    rf = os.path.join(src, "results.json")
    if os.path.exists(rf):
        seen = {}
        for name, r in json.load(open(rf)).items():
            for l in r.get("lines", []):
                if l.startswith("PROOF figure"):
                    seen[l.split()[2]] = l
        print("triangles drawn, a figure with everything it wears:")
        for k in sorted(seen):
            print("  " + seen[k])
    sys.exit(0 if ok else 1)


def perf(src):
    res = json.load(open(os.path.join(src, "results.json")))
    M = 1048576.0
    print("%-28s %6s %8s %8s %8s %8s %8s" % ("scene", "draws", "prims", "tex MB", "video MB", "buf MB", "wasm MB"))
    rows = {}
    for name in sorted(res):
        if not name.startswith("perf-"):
            continue
        kv = dict(x.split("=", 1) for x in res[name].get("perf", "").split() if "=" in x)
        if not kv:
            print("%-28s no reading" % name)
            continue
        row = [int(kv["draw"]), int(kv["prim"]), int(kv["tex"]) / M, int(kv["vid"]) / M, int(kv["buf"]) / M, int(kv["heap"]) / M]
        rows[name] = row
        print("%-28s %6d %8d %8.2f %8.2f %8.2f %8.0f" % tuple([name[5:]] + row))
    print("the proof less the mannequins:")
    for name, row in sorted(rows.items()):
        if name.endswith("-proof") and name[:-6] + "-mannequin" in rows:
            o = rows[name[:-6] + "-mannequin"]
            print("%-28s %+6d %+8d %+8.2f %+8.2f %+8.2f" % (name[5:-6], row[0] - o[0], row[1] - o[1], row[2] - o[2], row[3] - o[3], row[4] - o[4]))


def tris(folder):
    total = 0
    for fn in sorted(os.listdir(folder)):
        if not fn.endswith(".glb"):
            continue
        with open(os.path.join(folder, fn), "rb") as f:
            f.read(12)
            n, _kind = struct.unpack("<II", f.read(8))
            g = json.loads(f.read(n))
        for m in g.get("meshes", []):
            t = sum(g["accessors"][p["indices"]]["count"] // 3 for p in m["primitives"] if "indices" in p)
            total += t
            print("  %-22s %-24s %6d" % (fn, m.get("name", "?"), t))
    print("  %d triangles in all the files" % total)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == "jobs":
        jobs(a[1], a[2:] or ["pictures", "sil", "perf"])
    elif len(a) >= 2 and a[0] == "pack":
        pack(a[1], a[2] if len(a) > 2 else os.path.join(here, "..", "docs", "art", "proof"))
    elif len(a) >= 2 and a[0] == "sil":
        sil(a[1])
    elif len(a) >= 2 and a[0] == "perf":
        perf(a[1])
    elif a and a[0] == "tris":
        tris(a[1] if len(a) > 1 else os.path.join(here, "..", "assets_src", "rig"))
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
