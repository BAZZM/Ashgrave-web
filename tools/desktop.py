#!/usr/bin/env python3
"""Build the desktop game (Windows, and Linux for testing): the stock Godot 4.5.2 export template plus one pack.

    python3 tools/desktop.py                 # Windows: dist/BonsaiBadmen44-windows.zip
    python3 tools/desktop.py --playtest --update-url=  # add a Windows launcher with local, isolated saves
    python3 tools/desktop.py --linux         # Linux too: dist/BonsaiBadmen44-linux.zip
    python3 tools/desktop.py --pack-only     # only dist/desktop/BonsaiBadmen44.pck (for running with a Godot binary)
    python3 tools/desktop.py --single        # and dist/BonsaiBadmen44.exe: one file, the pack inside the .exe
    python3 tools/desktop.py --installer     # and dist/BonsaiBadmen44-setup.exe (needs makensis: apt install nsis)
    python3 tools/desktop.py --build=N       # the build number in the pack (default: the commit's time, yymmddHHMM UTC)
    python3 tools/desktop.py --update-url=U  # where this pack looks for updates ("" turns the updater off: Steam)
    python3 tools/desktop.py --steam         # the Steam pack (into dist/steam/): tools/steam.py says what differs. Off unless asked for
    python3 tools/desktop.py --no-icon       # leave the .exe as Godot built it (its own icon)

Every run also writes the updater's two files (game/scripts/desk_update.gd): dist/desktop.json, the manifest, and
dist/BonsaiBadmen44.pck.zip, the pack it names. Publish both where the updater looks and every installed game fetches
the pack at its next launch.

No Godot editor is needed, the same as for the web build: the pack is written by tools/build.py's own packer, and the
template is the release build of the engine Godot publishes (Godot_v4.5.2-stable_export_templates.tpz). That archive
is 1.3 GB, so only the one template file is read out of it, by HTTP range requests, and kept in ~/.cache/bonsai-desktop/.
A Godot template runs the pack next to it that has its own name (BonsaiBadmen44.exe -> BonsaiBadmen44.pck).

The desktop pack differs from the web's (docs/DESKTOP.md):
- it holds everything: the web's core pack and its desktop add-on together, and the files the page streams from the
  site (the music and ambience beds under audio/, the painted skies and cutscene pictures under art/);
- project.godot is changed in the pack only: the Compatibility renderer (what the web build draws with, so the game
  looks the same; OpenGL 3.3, with Direct3D 11 through ANGLE where a Windows driver lacks it), a maximized window and
  the Desk autoload (game/scripts/desk.gd: full screen, the settings screen, the gamepad, the updater);
- it holds desk_build.json (the build number the updater compares) and desk_icon.png (the window's icon).
The Windows .exe is the template with its icon replaced (set_exe_icon: the resource section is rebuilt in place).
The desktop build's higher quality (High) is not set here: game/scripts/quality.gd DESK_FULL, read whenever the game is
not running in a browser.
The web build (index.html, game_<hash>.wasm) is not touched. dist/ is not committed.
"""
import hashlib
import json
import re
import shutil
import struct
import subprocess
import sys
import time
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build  # noqa: E402  (the web build's packer and its file rules)
import steam  # noqa: E402  (what --steam leaves out and changes; nothing without it)

ROOT = build.ROOT
GAME = build.GAME
NAME = "BonsaiBadmen44"
STEAM = steam.chosen(sys.argv)  # () in every build but Steam's
DIST = ROOT / "dist" / "steam" if STEAM else ROOT / "dist"  # a folder of its own: one is never taken for the other
VERSION = "%d.%d.%d" % build.GODOT_VERSION
TPZ_URL = ("https://github.com/godotengine/godot/releases/download/%s-stable/Godot_v%s-stable_export_templates.tpz"
           % (VERSION, VERSION))
CACHE = Path.home() / ".cache" / "bonsai-desktop" / VERSION
TEMPLATES = {
    "windows": ("templates/windows_release_x86_64.exe", NAME + ".exe"),
    "linux": ("templates/linux_release.x86_64", NAME + ".x86_64"),
}
# Files the page streams from the site root, which the desktop pack holds at the same res:// path.
STREAMED = [("audio/music", "*.ogg"), ("audio/amb", "*.ogg"), ("audio/fx", "*.ogg"), ("art", "*.webp"), ("models", "*")]
# project.godot lines set in the desktop pack only: (section, key, value).
DESKTOP_SETTINGS = [
    ("rendering", "renderer/rendering_method", '"gl_compatibility"'),
    ("display", "window/size/mode", "2"),
    # F11 / Alt+Enter for full screen (game/scripts/desk.gd), in the desktop pack only.
    ("autoload", "Desk", '"*res://scripts/desk.gd"'),
    # F8 keeps a note with a picture, and a run that did not close is noted at the next start (docs/LAUNCHER.md, "F8").
    # (Not "Note": dungeon_log.gd has a class of that name, and then no hall would load.)
    ("autoload", "DeskNote", '"*res://scripts/desk_note.gd"'),
]
ASSETS = ROOT / "tools" / "desktop"  # icon.png, icon.ico (make_icon), installer.nsi
NOTICES = ["LICENSE", "CREDITS.md", "THIRD_PARTY_NOTICES.md"]


def desktop_project(text: str) -> str:
    """project.godot with DESKTOP_SETTINGS set (replacing a line with the same key in its section, or added to it)."""
    lines = text.split("\n")
    for section, key, value in DESKTOP_SETTINGS:
        head = "[%s]" % section
        if head not in lines:
            lines += ["", head]
        start = lines.index(head) + 1
        end = next((i for i in range(start, len(lines)) if lines[i].startswith("[")), len(lines))
        hit = next((i for i in range(start, end) if lines[i].split("=", 1)[0] == key), None)
        if hit is not None:
            lines[hit] = "%s=%s" % (key, value)
        else:
            while end > start and lines[end - 1].strip() == "":
                end -= 1
            lines.insert(end, "%s=%s" % (key, value))
    return "\n".join(lines)


def desktop_files() -> list:
    """(pack path, bytes) of the desktop pack: the web's core and add-on files, the streamed files, the changed settings."""
    skip = build.look_test_only(True) | build.rig_paths(probe_only=True)
    files = {}
    for p in GAME.rglob("*"):
        rel = p.relative_to(GAME).as_posix()
        if p.is_file() and rel not in skip:
            files[rel] = build.packed_bytes(p)
    files[build.HALL_GATES] = build.hall_gates()
    files[build.HALL_FOLK] = build.hall_folk()
    for folder, pattern in STREAMED:
        for p in sorted((ROOT / folder).glob(pattern)):
            if not p.is_file():
                continue  # models/low/: the phone tier's lighter clothes, which the desktop never reads
            rel = "%s/%s" % (folder, p.name)
            assert rel not in files, "%s is both under game/ and streamed from the site root" % rel
            files[rel] = p.read_bytes()
    files["project.godot"] = desktop_project(files["project.godot"].decode("utf-8")).encode("utf-8")
    files["desk_build.json"] = json.dumps(build_info(), indent=1).encode("utf-8")
    files["scripts/desk_note.gd"] = (ASSETS / "desk_note.gd").read_bytes()
    files["scripts/note_ink.gd"] = (ROOT / "tools" / "launcher" / "project" / "ink.gd").read_bytes()
    files["desk_icon.png"] = (ASSETS / "icon.png").read_bytes()
    if STEAM:
        for part, n in steam.apply(files, STEAM).items():
            print("--steam, %s: %.2f MB of files left out" % (part, n / 1e6))
    return sorted(files.items())


def _arg(name: str):
    """The value of --name=value on the command line, or None."""
    return next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--%s=" % name)), None)


_INFO = {}


def build_info() -> dict:
    """What the pack knows about itself (res://desk_build.json, read by desk.gd): the build number the updater compares,
    a name for the settings screen, the engine the pack needs and, when --update-url is given, where it looks for updates.
    The number is --build=N, or the time of the commit being built as yymmddHHMM (UTC), which only ever rises; with
    uncommitted changes under game/, the time now."""
    if _INFO:
        return _INFO
    web = int(re.search(r"^const BUILD := (\d+)", (GAME / "scripts" / "run.gd").read_text(), re.M).group(1))
    when = time.time()
    try:
        git = lambda *a: subprocess.run(("git", "-C", str(ROOT)) + a, check=True, stdout=subprocess.PIPE, text=True).stdout.strip()
        if not git("status", "--porcelain", "--untracked-files=no", "--", "game", "audio", "art", "models"):
            when = int(git("log", "-1", "--format=%ct"))
    except (OSError, subprocess.CalledProcessError, ValueError):
        pass
    number = int(_arg("build") or time.strftime("%y%m%d%H%M", time.gmtime(when)))
    _INFO.update({"build": number, "web_build": web, "engine": VERSION,
                  "name": "Build %d, desktop %d" % (web, number)})
    if _arg("update-url") is not None:
        _INFO["update_url"] = _arg("update-url")
    if STEAM:
        _INFO.update({"steam": list(STEAM), "update_url": "", "name": "Build %d" % web})
    return _INFO


def manifest(pack: bytes, zipped: bytes) -> dict:
    """dist/desktop.json: what the updater fetches (desk_update.gd). The download is the zipped pack (half the size);
    pck_url is beside the manifest unless --pck-url names a full URL."""
    info = build_info()
    return {"build": info["build"], "name": info["name"], "engine": VERSION, "pck_url": _arg("pck-url") or NAME + ".pck.zip",
            "size": len(zipped), "sha256": hashlib.sha256(zipped).hexdigest(),
            "pck_size": len(pack), "pck_sha256": hashlib.sha256(pack).hexdigest()}


def make_icon() -> None:
    """tools/desktop/icon.png and icon.ico from the loading splash's corner (the 44 and the bonsai). Needs Pillow; run
    once by hand (--make-icon) and commit the two files, so a build needs no image library. Kept small enough that
    set_exe_icon can write the icons where the template's own were."""
    from PIL import Image
    im = Image.open(ROOT / "loading" / "ui_splash.webp").convert("RGBA").crop((1076, 40, 1346, 310))
    ASSETS.mkdir(parents=True, exist_ok=True)
    im.resize((256, 256), Image.LANCZOS).save(ASSETS / "icon.png", optimize=True)
    # The small sizes as plain bitmaps and 256 as PNG, the way Windows' own icons are made (Pillow writes one kind per file).
    import io
    parts = []
    for fmt, sizes in (("bmp", [16, 24, 32, 48, 64]), ("png", [256])):
        buf = io.BytesIO()
        im.save(buf, "ICO", sizes=[(s, s) for s in sizes], bitmap_format=fmt)
        ico = buf.getvalue()
        for i in range(struct.unpack_from("<H", ico, 4)[0]):
            size, off = struct.unpack_from("<II", ico, 6 + 16 * i + 8)
            parts.append((ico[6 + 16 * i:6 + 16 * i + 12], ico[off:off + size]))
    out, at = struct.pack("<HHH", 0, 1, len(parts)), 6 + 16 * len(parts)
    for head, data in parts:
        out += head + struct.pack("<I", at)
        at += len(data)
    (ASSETS / "icon.ico").write_bytes(out + b"".join(d for _, d in parts))


# --- The .exe's icon -------------------------------------------------------------------------------------------------
# rcedit does this on Windows. Here the resource section (.rsrc) of the template is read into a tree, its icons are
# replaced by icon.ico's, and the tree is written back: into the same section when it fits (nothing else in the file
# moves), else into a new last section. Everything else in the tree (the version block, the manifest) is kept as it is.
RT_ICON, RT_GROUP_ICON = 3, 14


def _rsrc_read(sec: bytes, va: int, at: int = 0, depth: int = 0):
    """The resource directory at `at`, as [(id or name, subtree or (data, codepage))]."""
    named, ids = struct.unpack_from("<HH", sec, at + 12)
    out = []
    for i in range(named + ids):
        name, off = struct.unpack_from("<II", sec, at + 16 + 8 * i)
        if name & 0x80000000:
            s = name & 0x7FFFFFFF
            (n,) = struct.unpack_from("<H", sec, s)
            name = sec[s + 2:s + 2 + 2 * n].decode("utf-16-le")
        if off & 0x80000000:
            out.append((name, _rsrc_read(sec, va, off & 0x7FFFFFFF, depth + 1)))
        else:
            rva, size, cp, _ = struct.unpack_from("<IIII", sec, off)
            out.append((name, (sec[rva - va:rva - va + size], cp)))
    return out


def _rsrc_write(tree: list, va: int) -> bytes:
    """The resource section for `tree` at address `va`: the directories, then the names, the data entries and the data."""
    dirs, strings, leaves = [], {}, []

    def walk(node):
        me = len(dirs)
        dirs.append(None)
        rows = []
        for name, child in sorted(node, key=lambda e: (not isinstance(e[0], str), e[0].upper() if isinstance(e[0], str) else e[0])):
            if isinstance(name, str):
                strings.setdefault(name, None)
            if isinstance(child, list):
                rows.append((name, "dir", walk(child)))
            else:
                leaves.append(child)
                rows.append((name, "leaf", len(leaves) - 1))
        dirs[me] = rows
        return me

    walk(tree)
    dir_at, at = [], 0
    for rows in dirs:
        dir_at.append(at)
        at += 16 + 8 * len(rows)
    for s in strings:
        strings[s] = at
        at += 2 + 2 * len(s)
    at = (at + 3) & ~3
    entry_at = at
    at += 16 * len(leaves)
    data_at = []
    for data, _ in leaves:
        data_at.append(at)
        at = (at + len(data) + 3) & ~3
    out = bytearray(at)
    for rows, d in zip(dirs, dir_at):
        named = sum(1 for r in rows if isinstance(r[0], str))
        struct.pack_into("<IIHHHH", out, d, 0, 0, 0, 0, named, len(rows) - named)
        for i, (name, kind, ref) in enumerate(rows):
            nid = (0x80000000 | strings[name]) if isinstance(name, str) else name
            off = (0x80000000 | dir_at[ref]) if kind == "dir" else entry_at + 16 * ref
            struct.pack_into("<II", out, d + 16 + 8 * i, nid, off)
    for s, a in strings.items():
        struct.pack_into("<H", out, a, len(s))
        out[a + 2:a + 2 + 2 * len(s)] = s.encode("utf-16-le")
    for i, (data, cp) in enumerate(leaves):
        struct.pack_into("<IIII", out, entry_at + 16 * i, va + data_at[i], len(data), cp, 0)
        out[data_at[i]:data_at[i] + len(data)] = data
    return bytes(out)


def _pe(exe: bytes):
    """(offset of the optional header, offset of the section table, [section rows]) of a 64-bit Windows program."""
    (pe,) = struct.unpack_from("<I", exe, 0x3C)
    assert exe[pe:pe + 4] == b"PE\0\0" and struct.unpack_from("<H", exe, pe + 24)[0] == 0x20B, "not a 64-bit Windows program"
    count, = struct.unpack_from("<H", exe, pe + 6)
    opt_size, = struct.unpack_from("<H", exe, pe + 20)
    table = pe + 24 + opt_size
    rows = []
    for i in range(count):
        o = table + 40 * i
        vsize, va, rsize, raw = struct.unpack_from("<IIII", exe, o + 8)
        rows.append({"at": o, "name": exe[o:o + 8].rstrip(b"\0"), "vsize": vsize, "va": va, "rsize": rsize, "raw": raw})
    return pe + 24, table, rows


def exe_resources(exe: bytes) -> list:
    """The resource tree of a Windows program (see _rsrc_read)."""
    opt, _, rows = _pe(exe)
    va, _ = struct.unpack_from("<II", exe, opt + 112 + 8 * 2)
    sec = next(r for r in rows if r["va"] <= va < r["va"] + max(r["vsize"], r["rsize"]))
    assert sec["va"] == va, "the resources do not start their section"
    return _rsrc_read(exe[sec["raw"]:sec["raw"] + sec["rsize"]], va)


def set_exe_icon(exe: bytes, ico: bytes) -> bytes:
    """`exe` with every icon in its resources replaced by the images of the .ico file `ico`."""
    opt, table, rows = _pe(exe)
    va, _ = struct.unpack_from("<II", exe, opt + 112 + 8 * 2)
    tree = exe_resources(exe)
    old_groups = next((child for name, child in tree if name == RT_GROUP_ICON), None)
    assert old_groups, "the template has no icon to replace"
    group_name, old_langs = sorted(old_groups, key=lambda e: (not isinstance(e[0], str), e[0]))[0]
    lang = old_langs[0][0]
    _, kind, count = struct.unpack_from("<HHH", ico, 0)
    assert kind == 1 and count > 0, "not an .ico file"
    group = struct.pack("<HHH", 0, 1, count)
    icons = []
    for i in range(count):
        head = ico[6 + 16 * i:6 + 16 * i + 12]  # width, height, colours, reserved, planes, bits, bytes: as in the group
        size, off = struct.unpack_from("<II", ico, 6 + 16 * i + 8)
        group += head + struct.pack("<H", i + 1)
        icons.append((i + 1, [(lang, (ico[off:off + size], 0))]))
    tree = [e for e in tree if e[0] not in (RT_ICON, RT_GROUP_ICON)]
    tree += [(RT_ICON, icons), (RT_GROUP_ICON, [(group_name, [(lang, (group, 0))])])]
    out = bytearray(exe)
    sec = next(r for r in rows if r["va"] == va)
    file_align, = struct.unpack_from("<I", exe, opt + 36)
    sec_align, = struct.unpack_from("<I", exe, opt + 32)
    blob = _rsrc_write(tree, va)
    if len(blob) <= sec["rsize"]:
        out[sec["raw"]:sec["raw"] + sec["rsize"]] = blob + bytes(sec["rsize"] - len(blob))
        struct.pack_into("<I", out, sec["at"] + 8, len(blob))
    else:
        # A new last section. The section table must have room for one more row, and nothing may follow the last section.
        last = max(rows, key=lambda r: r["va"])
        headers, = struct.unpack_from("<I", exe, opt + 60)
        assert table + 40 * (len(rows) + 1) <= headers, "no room for a section header"
        assert max(r["raw"] + r["rsize"] for r in rows) == len(exe), "data follows the last section"
        va = (last["va"] + max(last["vsize"], 1) + sec_align - 1) // sec_align * sec_align
        blob = _rsrc_write(tree, va)
        raw = (len(exe) + file_align - 1) // file_align * file_align
        rsize = (len(blob) + file_align - 1) // file_align * file_align
        out += bytes(raw - len(exe)) + blob + bytes(rsize - len(blob))
        at = table + 40 * len(rows)
        out[at:at + 40] = struct.pack("<8sIIIIIIHHI", b".rsrc", len(blob), va, rsize, raw, 0, 0, 0, 0, 0x40000040)
        out[sec["at"]:sec["at"] + 8] = b".rsrc0\0\0"
        struct.pack_into("<H", out, opt - 24 + 6, len(rows) + 1)
        struct.pack_into("<I", out, opt + 56, (va + len(blob) + sec_align - 1) // sec_align * sec_align)  # SizeOfImage
    struct.pack_into("<II", out, opt + 112 + 8 * 2, va, len(blob))
    struct.pack_into("<I", out, opt + 64, 0)  # the checksum: not checked for a program, and no longer true
    done = bytes(out)
    # Read it back: the icons are icon.ico's, and every other resource is byte for byte what the template had.
    before = {repr(e[0]): e for e in exe_resources(exe)}
    after = {repr(e[0]): e for e in exe_resources(done)}
    assert set(before) == set(after), "a resource type was lost"
    for k in before:
        if before[k][0] not in (RT_ICON, RT_GROUP_ICON):
            assert sorted(map(repr, before[k][1])) == sorted(map(repr, after[k][1])), "resource %s changed" % k
    assert [d for _, langs in after[repr(RT_ICON)][1] for _, (d, _) in langs] == [d for _, langs in icons for _, (d, _) in langs]
    return done


def exe_bytes(platform: str) -> bytes:
    """The program for a platform: the template, the Windows one with the game's icon unless --no-icon."""
    data = template(platform).read_bytes()
    # Off by default since 13 Dec: the patched exe would not start on the owner's Windows laptop ("This app can't run on
    # your PC") though it reads back cleanly here. `--icon` patches it, for testing; the window icon is set at run time.
    if platform == "windows" and "--icon" in sys.argv:
        data = set_exe_icon(data, (ASSETS / "icon.ico").read_bytes())
    return data


def embed(exe: bytes, files: list) -> bytes:
    """The .exe with the pack appended, as Godot's own "Embed PCK" export lays it out for the loader's end-of-file check:
    exe, pack (padded to 8), its size as a u64, then "GDPC". The engine finds it before looking for a .pck beside it, so
    the one file is the whole game; the updater still works (a downloaded pack is started with --main-pack, which wins)."""
    exe += b"\0" * build.pad(len(exe), 8)
    pack = build.pack_files(files, embedded=True)
    pack += b"\0" * build.pad(len(pack), 8)
    return exe + pack + struct.pack("<Q", len(pack)) + b"GDPC"


def single(pack: bytes) -> None:
    """dist/BonsaiBadmen44.exe (and with --linux dist/BonsaiBadmen44.x86_64): one file to send a tester, no .pck beside it.
    Antivirus may look harder at an unsigned .exe with data after it; the zip and the installer stay the usual way."""
    files = desktop_files()
    for platform in ["windows"] + (["linux"] if "--linux" in sys.argv else []):
        out = DIST / TEMPLATES[platform][1]
        out.write_bytes(embed(exe_bytes(platform), files))
        out.chmod(0o755)
        print("dist/%s  %.1f MB (the game inside)" % (out.name, out.stat().st_size / 1e6))


def installer(exe: bytes, pack: bytes) -> bool:
    """dist/BonsaiBadmen44-setup.exe with NSIS (tools/desktop/installer.nsi): a per-user install, no administrator needed."""
    if not shutil.which("makensis"):
        print("desktop.py: makensis is not installed (apt install nsis); no installer made")
        return False
    stage = DIST / "installer"
    shutil.rmtree(stage, ignore_errors=True)
    stage.mkdir(parents=True)
    (stage / (NAME + ".exe")).write_bytes(exe)
    (stage / (NAME + ".pck")).write_bytes(pack)
    (stage / "README.txt").write_text(readme("windows"))
    for n in NOTICES:
        if (ROOT / n).is_file():
            shutil.copy(ROOT / n, stage / n)
    out = DIST / (NAME + "-setup.exe")
    subprocess.run(["makensis", "-V2", "-DSTAGE=%s" % stage, "-DOUT=%s" % out, "-DICON=%s" % (ASSETS / "icon.ico"),
                    "-DVERSION=%s" % build_info()["build"], str(ASSETS / "installer.nsi")], check=True)
    shutil.rmtree(stage)
    print("dist/%s  %.1f MB" % (out.name, out.stat().st_size / 1e6))
    return True


def _get(url: str, first: int, last: int) -> bytes:
    """Bytes first..last (inclusive) of url, through curl (which follows GitHub's redirect and honours the proxy)."""
    out = subprocess.run(["curl", "-fsSL", "--retry", "4", "-r", "%d-%d" % (first, last), url],
                         check=True, stdout=subprocess.PIPE).stdout
    if len(out) != last - first + 1:
        raise SystemExit("desktop.py: the server did not answer a range request (%d bytes for %d)" % (len(out), last - first + 1))
    return out


def _size(url: str) -> int:
    head = subprocess.run(["curl", "-fsSIL", url], check=True, stdout=subprocess.PIPE, text=True).stdout
    sizes = [int(l.split(":", 1)[1]) for l in head.splitlines() if l.lower().startswith("content-length:")]
    if not sizes or sizes[-1] <= 0:
        raise SystemExit("desktop.py: no size for %s" % url)
    return sizes[-1]


def remote_member(url: str, member: str) -> bytes:
    """One file out of the zip at url, reading only its directory and that file."""
    size = _size(url)
    tail = _get(url, max(0, size - 65536), size - 1)
    at = tail.rfind(b"PK\x05\x06")
    assert at >= 0, "no end of central directory"
    cd_size, cd_off = struct.unpack("<II", tail[at + 12:at + 20])
    if cd_off == 0xFFFFFFFF or cd_size == 0xFFFFFFFF:  # zip64
        loc = tail.rfind(b"PK\x06\x07")
        (z64,) = struct.unpack("<Q", tail[loc + 8:loc + 16])
        rec = _get(url, z64, z64 + 55)
        cd_size, cd_off = struct.unpack("<QQ", rec[40:56])
    cd = _get(url, cd_off, cd_off + cd_size - 1)
    i = 0
    while i < len(cd):
        assert cd[i:i + 4] == b"PK\x01\x02", "bad central directory"
        method, = struct.unpack("<H", cd[i + 10:i + 12])
        crc, csize, usize = struct.unpack("<III", cd[i + 16:i + 28])
        nlen, xlen, clen = struct.unpack("<HHH", cd[i + 28:i + 34])
        (loff,) = struct.unpack("<I", cd[i + 42:i + 46])
        name = cd[i + 46:i + 46 + nlen].decode()
        extra = cd[i + 46 + nlen:i + 46 + nlen + xlen]
        i += 46 + nlen + xlen + clen
        if name != member:
            continue
        j = 0
        while j + 4 <= len(extra):  # zip64 extra field: the 0xFFFFFFFF values, in order
            tag, ln = struct.unpack("<HH", extra[j:j + 4])
            if tag == 1:
                vals = list(struct.unpack("<%dQ" % (ln // 8), extra[j + 4:j + 4 + ln]))
                if usize == 0xFFFFFFFF:
                    usize = vals.pop(0)
                if csize == 0xFFFFFFFF:
                    csize = vals.pop(0)
                if loff == 0xFFFFFFFF:
                    loff = vals.pop(0)
            j += 4 + ln
        local = _get(url, loff, loff + 29)
        ln, lx = struct.unpack("<HH", local[26:30])
        start = loff + 30 + ln + lx
        data = _get(url, start, start + csize - 1)
        if method == 8:
            data = zlib.decompress(data, -15)
        elif method != 0:
            raise SystemExit("desktop.py: %s is compressed with method %d" % (member, method))
        assert len(data) == usize and zlib.crc32(data) == crc, "%s: size or checksum differs" % member
        return data
    raise SystemExit("desktop.py: %s is not in %s" % (member, url))


def template(platform: str) -> Path:
    member, _ = TEMPLATES[platform]
    path = CACHE / Path(member).name
    if not path.is_file():
        print("fetching %s from the Godot %s templates..." % (member, VERSION))
        CACHE.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".part")
        tmp.write_bytes(remote_member(TPZ_URL, member))
        tmp.rename(path)
    return path


def playtest_launcher() -> bytes:
    """Scope the profile to this process and its game. Never fall back to the owner's profile."""
    script = r"""@echo off
setlocal DisableDelayedExpansion
set "APPDATA=%~dp0Playtest"
set "LOCALAPPDATA=%~dp0Playtest"
if not exist "%APPDATA%\" mkdir "%APPDATA%"
if not exist "%APPDATA%\" goto unavailable
type nul >> "%APPDATA%\.write-check" || goto unavailable
"%~dp0BonsaiBadmen44.exe" -- --offline --figures=mod
exit /b %ERRORLEVEL%
:unavailable
echo Extract the whole ZIP to a writable folder and try again.
pause
exit /b 1
"""
    return script.replace("\n", "\r\n").encode("ascii")


def readme(platform: str) -> str:
    run = NAME + (".exe" if platform == "windows" else ".x86_64")
    if platform == "windows" and "--playtest" in sys.argv:
        return r"""BONSAI BADMEN 44   /   ASHGRAVE   /   WINDOWS PLAYTEST

Extract the whole ZIP into a new writable folder.
Open Playtest.cmd to play offline with the modular cast and a separate save.
Online.cmd uses that same save and the public relay. Use one launcher at a time.
Playtest 12 - Cut the Moon
Visit Old Sumi's Bonsai page after earning one boss leaf. Choose CUT THE
MOON. Six free exchanges teach the shoulder tell. The water can lie.
Sparring leaves your equipment, garlic and training preferences alone.
Speak to Maren in Ballusbag. At the start of The First Oath, press J
and choose FIRST BLADE for a detour to a level 2 Field Thrall.
Choose TURN BACK to resume the story. The opening fight teaches defence.
Press L in Ballusbag for Lantern House. The first quest pays 30 garlic.
Play The False Bell for free. Choose a real crossing and a decoy with
1, 2 or 3. Use Enter to continue, B for the optional banner, Esc to exit.
C opens the Clan page. For a PRIVATE, SAME PC realm use RealmHost.cmd
(requires Python 3.10+ via py -3). Leave it running. In Playtest.cmd
open Clan, look in and come in. Type your requested player ID into the
host window, then retry in the game. Type stop there to close the host.
Use a second extracted copy on this PC for a second test player. Keep
the host folder. Only admit the exact ID each trusted friend asks for.
WALK THERE uses J/K for cuts, F guard, Q parry and Shift dodge. Use the
action prompt to gather or raid. Carried loot drops on death. Return it
to town or your vault. EXCHANGE lets two players agree exact quantities
of materials. Check your balance after a reconnect. Realm goods and
story goods stay separate. No public access, competitive play or stakes.
Online.cmd connects to shared presence and tables, not the War test.
War profiles remain separate. Start with a fresh or copied test save.
Hold'em costs 20 garlic to sit, with 1/2 blinds. Roulette starts at 1.
For online play use two installations with different saves. Choose Host
and send the code to a trusted friend using the same version. They join
with the code. Both press Spin for roulette. One round per invite.
Messages on the public relay are not private. The host deals. Disconnects
may cost committed bets. Use playtest saves only.

Use it again to continue. This copy keeps progress and settings under
Playtest\Godot\app_userdata\BONSAI BADMEN 44 beside the launcher.
Keep the Playtest folder if you want to keep that progress.

Launching BonsaiBadmen44.exe directly uses your normal profile and network
settings. Keep BonsaiBadmen44.pck beside the executable. Updates are off.

F10 opens settings. F11 toggles fullscreen. Use Full for the market signs.
Move with WASD. Interact with E. Open the bag with I and the map with M.

Made with the Godot Engine (MIT licence, see THIRD_PARTY_NOTICES.md).
"""
    if set(steam.PARTS) <= set(STEAM):
        return steam.README % (run, NAME, "%APPDATA%\\Godot\\app_userdata\\BONSAI BADMEN 44" if platform == "windows"
                               else "~/.local/share/godot/app_userdata/BONSAI BADMEN 44")
    return """BONSAI BADMEN 44 (desktop build)

Run %s. Keep %s.pck next to it: it is the game.
The game updates itself: at launch it looks for a newer build, downloads it and starts again on it. You do not need
to download this again. F10 (or MAP, then SETTINGS) opens the settings; F11 is full screen. A gamepad works.
Saves and settings are kept in your user folder (%s), not next to the game.
Online play uses the same relays as the web game, so desktop and web players share one world.

Made with the Godot Engine (MIT licence, see THIRD_PARTY_NOTICES.md).
""" % (run, NAME, "%APPDATA%\\Godot\\app_userdata\\BONSAI BADMEN 44" if platform == "windows"
       else "~/.local/share/godot/app_userdata/BONSAI BADMEN 44")


def main() -> int:
    if "--playtest" in sys.argv and _arg("update-url") != "":
        sys.exit("Use --playtest with --update-url= to keep the playtest build fixed.")
    if STEAM and ("--playtest" in sys.argv or _arg("update-url")):
        sys.exit("--steam goes with neither --playtest nor --update-url=: Steam updates the game.")
    if "--make-icon" in sys.argv:
        make_icon()
        return 0
    pack = build.pack_files(desktop_files())
    out = DIST / "desktop"
    out.mkdir(parents=True, exist_ok=True)
    (out / (NAME + ".pck")).write_bytes(pack)
    print("%s/desktop/%s.pck  %.2f MB  build %d" % (DIST.relative_to(ROOT).as_posix(), NAME, len(pack) / 1e6, build_info()["build"]))
    if not STEAM:
        # The updater's two files: the zipped pack and the manifest that names it.
        with zipfile.ZipFile(DIST / (NAME + ".pck.zip"), "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            zf.writestr(zipfile.ZipInfo(NAME + ".pck", date_time=(2026, 1, 1, 0, 0, 0)), pack, zipfile.ZIP_DEFLATED)
        zipped = (DIST / (NAME + ".pck.zip")).read_bytes()
        (DIST / "desktop.json").write_text(json.dumps(manifest(pack, zipped), indent=1) + "\n")
        print("dist/%s.pck.zip  %.2f MB, dist/desktop.json" % (NAME, len(zipped) / 1e6))
    if "--pack-only" in sys.argv:
        return 0
    platforms = ["windows"] + (["linux"] if "--linux" in sys.argv else [])
    for platform in platforms:
        _, exe = TEMPLATES[platform]
        z = DIST / ("%s-%s.zip" % (NAME, platform))
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            info = zipfile.ZipInfo("%s/%s" % (NAME, exe), date_time=(2026, 1, 1, 0, 0, 0))
            info.external_attr = 0o755 << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, exe_bytes(platform))
            zf.writestr("%s/%s.pck" % (NAME, NAME), pack)
            zf.writestr("%s/README.txt" % NAME, readme(platform))
            if platform == "windows" and "--playtest" in sys.argv:
                zf.writestr("%s/Playtest.cmd" % NAME, playtest_launcher())
                zf.write(ROOT / "tools" / "realm_keeper.py", "%s/realm_keeper.py" % NAME)
                zf.writestr("%s/RealmHost.cmd" % NAME, b'@echo off\r\npy -3 -I "%~dp0realm_keeper.py"\r\nif errorlevel 1 pause\r\n')
                zf.writestr("%s/Online.cmd" % NAME, playtest_launcher().replace(b"--offline ", b""))
            for n in NOTICES:
                if (ROOT / n).is_file():
                    zf.write(ROOT / n, "%s/%s" % (NAME, n))
        print("dist/%s  %.1f MB" % (z.name, z.stat().st_size / 1e6))
    if "--single" in sys.argv:
        single(pack)
    if "--installer" in sys.argv:
        installer(exe_bytes("windows"), pack)
    return 0


if __name__ == "__main__":
    sys.exit(main())
