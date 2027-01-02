#!/usr/bin/env python3
"""Build the test launcher (docs/LAUNCHER.md): the stock Godot template the game itself runs on, plus one small pack.

    python3 tools/launcher.py                      # dist/BonsaiLauncher-windows.zip
    python3 tools/launcher.py --linux              # and dist/BonsaiLauncher-linux.zip
    python3 tools/launcher.py --with=LIBRARY       # and that library folder in the zip, to use with no web host
    python3 tools/launcher.py --library-url=URL    # another address for the online library

The launcher is the engine: it starts a version as `BonsaiLauncher.exe --main-pack <the version's pack>`, so the engine
is downloaded once, with it. Nothing under game/ is changed or read but the brush face.
"""
import json
import sys
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build  # noqa: E402
import desktop  # noqa: E402

ROOT = build.ROOT
HERE = ROOT / "tools" / "launcher"
NAME = "BonsaiLauncher"
VERSION = 2  # raise with every launcher that is handed out; launcher_publish.py --launcher tells older ones
LIBRARY_URL = "https://raw.githubusercontent.com/BAZZM/ashgrave-preview/playtest-library/"
README = """BONSAI LAUNCHER

Extract the whole ZIP into a folder of its own and open BonsaiLauncher%s.
Windows may warn because the program is not signed: choose More info, then Run anyway.

Pick Live, Dev or a Playtest on the left and press GET IT. Only what you do not have yet is downloaded.
PLAY starts that version on a save of its own. Your usual game and its save are never changed.
Mark the test card, press SAVE AND COPY THE REPORT, and paste it into the chat.

Versions, saves and reports are kept in %s
so you can replace or move this folder without losing them.

Made with the Godot Engine (MIT licence, see THIRD_PARTY_NOTICES.md).
"""


def files() -> list:
    out = {p.name: p.read_bytes() for p in sorted((HERE / "project").iterdir()) if p.is_file()}
    url = desktop._arg("library-url")
    out["config.json"] = json.dumps({"version": VERSION, "engine": desktop.VERSION, "library": LIBRARY_URL if url is None else url}).encode()
    out["brush.ttf"] = (ROOT / "game/fonts/badmen_brush.ttf").read_bytes()
    out["backdrop.webp"] = (ROOT / "loading/ui_splash.webp").read_bytes()
    out["icon.png"] = (desktop.ASSETS / "icon.png").read_bytes()
    return sorted(out.items())


def main() -> int:
    desktop.DIST.mkdir(exist_ok=True)
    pack = build.pack_files(files())
    (desktop.DIST / (NAME + ".pck")).write_bytes(pack)
    print("dist/%s.pck  %.2f MB" % (NAME, len(pack) / 1e6))
    if "--pack-only" in sys.argv:
        return 0
    library = desktop._arg("with")
    for platform in ["windows"] + (["linux"] if "--linux" in sys.argv else []):
        ext = Path(desktop.TEMPLATES[platform][1]).suffix
        out = desktop.DIST / ("%s-%s.zip" % (NAME, platform))
        where = "%APPDATA%\\BonsaiLauncher" if platform == "windows" else "~/.local/share/BonsaiLauncher"
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            exe = zipfile.ZipInfo("%s/%s%s" % (NAME, NAME, ext), date_time=(2027, 1, 1, 0, 0, 0))
            exe.external_attr = 0o755 << 16
            exe.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(exe, desktop.exe_bytes(platform))
            zf.writestr("%s/%s.pck" % (NAME, NAME), pack)
            zf.writestr("%s/README.txt" % NAME, README % (ext, where))
            for n in desktop.NOTICES:
                zf.write(ROOT / n, "%s/%s" % (NAME, n))
            if library:
                for p in sorted(Path(library).rglob("*")):
                    if p.is_file():
                        zf.write(p, "%s/library/%s" % (NAME, p.relative_to(library).as_posix()), zipfile.ZIP_STORED)
        print("dist/%s  %.1f MB" % (out.name, out.stat().st_size / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())
