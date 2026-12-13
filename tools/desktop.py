#!/usr/bin/env python3
"""Build the desktop game (Windows, and Linux for testing): the stock Godot 4.5.2 export template plus one pack.

    python3 tools/desktop.py                 # Windows: dist/BonsaiBadmen44-windows.zip
    python3 tools/desktop.py --linux         # Linux too: dist/BonsaiBadmen44-linux.zip
    python3 tools/desktop.py --pack-only     # only dist/desktop/BonsaiBadmen44.pck (for running with a Godot binary)

No Godot editor is needed, the same as for the web build: the pack is written by tools/build.py's own packer, and the
template is the release build of the engine Godot publishes (Godot_v4.5.2-stable_export_templates.tpz). That archive
is 1.3 GB, so only the one template file is read out of it, by HTTP range requests, and kept in ~/.cache/bonsai-desktop/.
A Godot template runs the pack next to it that has its own name (BonsaiBadmen44.exe -> BonsaiBadmen44.pck).

The desktop pack differs from the web's (docs/DESKTOP.md):
- it holds everything: the web's core pack and its desktop add-on together, and the files the page streams from the
  site (the music and ambience beds under audio/, the painted skies and cutscene pictures under art/);
- project.godot is changed in the pack only: the Compatibility renderer (what the web build draws with, so the game
  looks the same; OpenGL 3.3, with Direct3D 11 through ANGLE where a Windows driver lacks it), a maximized window and
  the Desk autoload (F11 for full screen).
The desktop build's higher quality (High) is not set here: game/scripts/quality.gd DESK_FULL, read whenever the game is
not running in a browser.
The web build (index.html, game_<hash>.wasm) is not touched. dist/ is not committed.
"""
import io
import shutil
import struct
import subprocess
import sys
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build  # noqa: E402  (the web build's packer and its file rules)

ROOT = build.ROOT
GAME = build.GAME
NAME = "BonsaiBadmen44"
DIST = ROOT / "dist"
VERSION = "%d.%d.%d" % build.GODOT_VERSION
TPZ_URL = ("https://github.com/godotengine/godot/releases/download/%s-stable/Godot_v%s-stable_export_templates.tpz"
           % (VERSION, VERSION))
CACHE = Path.home() / ".cache" / "bonsai-desktop" / VERSION
TEMPLATES = {
    "windows": ("templates/windows_release_x86_64.exe", NAME + ".exe"),
    "linux": ("templates/linux_release.x86_64", NAME + ".x86_64"),
}
# Files the page streams from the site root, which the desktop pack holds at the same res:// path.
STREAMED = [("audio/music", "*.ogg"), ("audio/amb", "*.ogg"), ("art", "*.webp"), ("models", "*")]
# project.godot lines set in the desktop pack only: (section, key, value).
DESKTOP_SETTINGS = [
    ("rendering", "renderer/rendering_method", '"gl_compatibility"'),
    ("display", "window/size/mode", "2"),
    # F11 / Alt+Enter for full screen (game/scripts/desk.gd), in the desktop pack only.
    ("autoload", "Desk", '"*res://scripts/desk.gd"'),
]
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
    for folder, pattern in STREAMED:
        for p in sorted((ROOT / folder).glob(pattern)):
            rel = "%s/%s" % (folder, p.name)
            assert rel not in files, "%s is both under game/ and streamed from the site root" % rel
            files[rel] = p.read_bytes()
    files["project.godot"] = desktop_project(files["project.godot"].decode("utf-8")).encode("utf-8")
    return sorted(files.items())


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


def readme(platform: str) -> str:
    run = NAME + (".exe" if platform == "windows" else ".x86_64")
    return """BONSAI BADMEN 44 (desktop build)

Run %s. Keep %s.pck next to it: it is the game.
Saves and settings are kept in your user folder (%s), not next to the game.
Online play uses the same relays as the web game, so desktop and web players share one world.

Made with the Godot Engine (MIT licence, see THIRD_PARTY_NOTICES.md).
""" % (run, NAME, "%APPDATA%\\Godot\\app_userdata\\BONSAI BADMEN 44" if platform == "windows"
       else "~/.local/share/godot/app_userdata/BONSAI BADMEN 44")


def main() -> int:
    pack = build.pack_files(desktop_files())
    out = DIST / "desktop"
    out.mkdir(parents=True, exist_ok=True)
    (out / (NAME + ".pck")).write_bytes(pack)
    print("dist/desktop/%s.pck  %.2f MB" % (NAME, len(pack) / 1e6))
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
            zf.writestr(info, template(platform).read_bytes())
            zf.writestr("%s/%s.pck" % (NAME, NAME), pack)
            zf.writestr("%s/README.txt" % NAME, readme(platform))
            for n in NOTICES:
                if (ROOT / n).is_file():
                    zf.write(ROOT / n, "%s/%s" % (NAME, n))
        print("dist/%s  %.1f MB" % (z.name, z.stat().st_size / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())
