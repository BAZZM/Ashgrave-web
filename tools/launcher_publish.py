#!/usr/bin/env python3
"""Put desktop packs into the library that the test launcher downloads from (docs/LAUNCHER.md).

    python3 tools/launcher_publish.py LIBRARY --channel playtest --id playtest-17 --title "Playtest 17" \\
        --card tools/launcher/cards/playtest-17.json --commit 4a69fd61 dist/desktop/BonsaiBadmen44.pck
    python3 tools/launcher_publish.py LIBRARY --check            # every pack can be put together from its pieces
    python3 tools/launcher_publish.py LIBRARY --drop playtest-15 # take a version out, and the pieces only it used

The source is a .pck or a desktop.py zip (the pack is read out of it). The pack itself is never changed.

LIBRARY is a folder of plain files that any web host (or a folder beside the launcher) can serve:

    index.json            what the launcher reads first: every version, newest first, with its test card
    packs/<sha>.json      a pack as a list of pieces, in order: [sha256, bytes, bytes as stored]
    pieces/<xx>/<sha>     one piece, zlib-deflated

Two builds share nearly all of their art and sound, so a pack is cut where its files begin and a piece that two packs
share is stored, and downloaded, once. No piece nears GitHub's limit of 100 MB a file.
"""
import argparse
import hashlib
import json
import re
import struct
import sys
import time
import zipfile
import zlib
from pathlib import Path

TARGET = 1 << 20   # a piece ends at about one file start in TARGET bytes, chosen by the next file's name
LARGEST = 8 << 20  # and always once it holds this much
CHANNELS = ("live", "dev", "playtest")
SHA = re.compile(r"^[0-9a-f]{64}$")


def sha(data) -> str:
    return hashlib.sha256(data).hexdigest()


def read_pack(path: Path) -> bytes:
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as z:
            names = [n for n in z.namelist() if n.endswith(".pck")]
            if len(names) != 1:
                raise SystemExit("%s holds %d packs, not one" % (path, len(names)))
            return z.read(names[0])
    return path.read_bytes()


def directory(pack: bytes) -> list:
    """[(name, offset, size)] of a pack as tools/build.py writes it (format 2, not embedded), in file order."""
    if pack[:4] != b"GDPC" or struct.unpack_from("<I", pack, 4)[0] != 2:
        raise SystemExit("not a Godot pack of format 2")
    flags, base = struct.unpack_from("<IQ", pack, 20)
    if flags:
        raise SystemExit("an encrypted or embedded pack")
    at = 32 + 64
    (count,) = struct.unpack_from("<I", pack, at)
    at += 4
    out = []
    for _ in range(count):
        (n,) = struct.unpack_from("<I", pack, at)
        name = pack[at + 4:at + 4 + n].rstrip(b"\0").decode()
        off, size = struct.unpack_from("<QQ", pack, at + 4 + n)
        out.append((name, base + off, size))
        at += 4 + n + 8 + 8 + 16 + 4
    return sorted(out, key=lambda f: f[1])


def cut(pack: bytes) -> list:
    """The pack as [(start, end)]. A cut falls only where a file begins, and where depends on that file's name and size
    alone, so a change in one file leaves the other pieces as they were."""
    files = directory(pack)
    cuts, start, prev = [0], files[0][1], files[0][2]
    cuts.append(start)  # the header and the directory, which differ in every build
    for name, off, size in files[1:]:
        if off == start:
            continue
        roll = int(sha(name.encode())[:8], 16) / 2 ** 32
        if off - start >= LARGEST or roll < (size + prev) / TARGET:
            cuts.append(off)
            start = off
        prev = size
    return [(a, b) for a, b in zip(cuts, cuts[1:] + [len(pack)]) if b > a]


def check_card(card: dict) -> dict:
    """A test card (tools/launcher/cards/): {"summary", "minutes", "changed": [..], "try": [{"id", "text"}], "ignore": [..]}."""
    ids = [t["id"] for t in card["try"]]
    assert len(set(ids)) == len(ids) and all(re.match(r"^[a-z0-9-]+$", i) for i in ids), "every thing to try needs an id of its own"
    lines = [card["summary"]] + card["changed"] + card["ignore"] + [t["text"] for t in card["try"]]
    assert all(isinstance(s, str) and 0 < len(s) <= 400 for s in lines), "a line of the card is empty or too long (400)"
    assert len(ids) <= 12, "more than twelve things to try is not a card"
    return card


def read_index(library: Path) -> dict:
    path = library / "index.json"
    return json.loads(path.read_text()) if path.is_file() else {"format": 1, "versions": []}


def write_index(library: Path, index: dict) -> None:
    """Last, and in one move: a launcher never reads of a pack that is not there yet."""
    index["versions"].sort(key=lambda v: -v["build"])
    tmp = library / "index.json.new"
    tmp.write_text(json.dumps(index, indent=1, ensure_ascii=False) + "\n")
    tmp.replace(library / "index.json")


def piece_path(library: Path, name: str) -> Path:
    return library / "pieces" / name[:2] / name


def add_pack(library: Path, pack: bytes) -> tuple:
    """Stores the pack's pieces and its list. Returns (sha256 of the pack, bytes newly stored)."""
    name, new, rows = sha(pack), 0, []
    for a, b in cut(pack):
        raw = pack[a:b]
        piece = sha(raw)
        path = piece_path(library, piece)
        if not path.is_file():
            path.parent.mkdir(parents=True, exist_ok=True)
            data = zlib.compress(raw, 9)
            path.write_bytes(data)
            new += len(data)
        rows.append([piece, len(raw), path.stat().st_size])
    (library / "packs").mkdir(exist_ok=True)
    (library / "packs" / (name + ".json")).write_text(json.dumps({"format": 1, "pieces": rows}, separators=(",", ":")))
    return name, new


def check(library: Path) -> None:
    index = read_index(library)
    assert index["format"] == 1 and len({v["id"] for v in index["versions"]}) == len(index["versions"]), "two versions share an id"
    for v in index["versions"]:
        whole = hashlib.sha256()
        size = 0
        for piece, raw, stored in json.loads((library / "packs" / (v["sha256"] + ".json")).read_text())["pieces"]:
            data = piece_path(library, piece).read_bytes()
            plain = zlib.decompress(data)
            assert len(data) == stored and len(plain) == raw and sha(plain) == piece, "piece %s is damaged" % piece
            whole.update(plain)
            size += raw
        assert whole.hexdigest() == v["sha256"] and size == v["size"], "%s does not come out whole" % v["id"]
        check_card(v["card"])
        print("%-22s build %d  %.1f MB  whole" % (v["id"], v["build"], size / 1e6))


def sweep(library: Path, index: dict) -> int:
    """Deletes lists and pieces that no version names."""
    packs = {v["sha256"] for v in index["versions"]}
    for p in (library / "packs").glob("*.json"):
        if p.stem not in packs:
            p.unlink()
    used = {r[0] for p in (library / "packs").glob("*.json") for r in json.loads(p.read_text())["pieces"]}
    gone = [p for p in (library / "pieces").glob("*/*") if p.name not in used]
    for p in gone:
        p.unlink()
    return len(gone)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("library", type=Path)
    ap.add_argument("source", type=Path, nargs="?", help="a .pck, or a desktop.py zip")
    ap.add_argument("--channel", choices=CHANNELS)
    ap.add_argument("--id", help="for Live and Dev the default is the channel and the build number")
    ap.add_argument("--title")
    ap.add_argument("--card", type=Path)
    ap.add_argument("--commit", default="")
    ap.add_argument("--args", default="", help="game arguments, separated by spaces, e.g. \"--offline --figures=mod\"")
    ap.add_argument("--launcher", type=int, help="the newest launcher's version, for the notice in older ones")
    ap.add_argument("--launcher-url", default="")
    ap.add_argument("--drop", metavar="ID")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    index = read_index(a.library)
    if a.source:
        if not (a.channel and a.title and a.card):
            ap.error("a pack needs --channel, --title and --card")
        pack = read_pack(a.source)
        info = json.loads(next(pack[o:o + n] for f, o, n in directory(pack) if f == "desk_build.json"))
        ident = a.id or "%s-%d" % (a.channel, info["build"])
        assert re.match(r"^[a-z0-9][a-z0-9-]{0,40}$", ident), "bad id"
        if any(v["id"] == ident and v["sha256"] != sha(pack) for v in index["versions"]):
            raise SystemExit("%s is already there with another pack. A published version never changes: give this one a new id." % ident)
        args = a.args.split()
        assert all(re.match(r"^--[a-z][a-z-]*(=[A-Za-z0-9_.,:-]*)?$", s) for s in args), "bad game argument"
        card = check_card(json.loads(a.card.read_text()))
        a.library.mkdir(parents=True, exist_ok=True)
        name, new = add_pack(a.library, pack)
        index["versions"] = [v for v in index["versions"] if v["id"] != ident] + [{
            "id": ident, "channel": a.channel, "title": a.title, "build": info["build"], "engine": info["engine"],
            "commit": a.commit, "sha256": name, "size": len(pack), "args": args, "card": card}]
        write_index(a.library, index)
        print("%s: build %d, %.1f MB, %.1f MB of it new to the library" % (ident, info["build"], len(pack) / 1e6, new / 1e6))
    if a.drop:
        index["versions"] = [v for v in index["versions"] if v["id"] != a.drop]
        write_index(a.library, index)
        print("dropped %s and %d pieces" % (a.drop, sweep(a.library, index)))
    if a.launcher:
        index["launcher"] = {"version": a.launcher, "url": a.launcher_url}
        write_index(a.library, index)
    if a.check:
        check(a.library)
    return 0


if __name__ == "__main__":
    sys.exit(main())
