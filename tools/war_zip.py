#!/usr/bin/env python3
"""The clan war test for Windows: the game, its server (game/scripts/war_host.gd) and the web page friends open, in one zip.

    python3 tools/build.py && python3 tools/desktop.py --update-url= && python3 tools/war_zip.py [OUT.zip]

START-WAR.cmd runs the server on the owner's PC and makes the friends' link with Cloudflare's own tunnel program, which it
downloads once, after asking. PLAY.cmd is the game on the same PC. Everything is kept in the Playtest folder beside them.
"""
import gzip
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "BonsaiBadmen44"
WHEN = (2026, 1, 1, 0, 0, 0)
SITE = ["index.html", "index.png", "engine452*.js", "e452-part*.wasm", "game_*.wasm", "desk_*.wasm", "land_*.wasm", "halls_*.wasm", "east_*.wasm", "lantern_*.wasm", "loading/*", "audio/**/*", "models/*", "models/low/*", "art/*.webp"]
PACKED = {".js", ".wasm", ".html", ".glb", ".json"}  # sent squeezed: the page's own files, which are not squeezed yet
CLOUDFLARED = "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe"

HEAD = r"""@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
set "APPDATA=%~dp0Playtest"
set "LOCALAPPDATA=%~dp0Playtest"
if not exist "%APPDATA%\" mkdir "%APPDATA%"
if not exist "%APPDATA%\" goto unavailable
type nul >> "%APPDATA%\.write-check" || goto unavailable
"""
FOOT = r"""exit /b %ERRORLEVEL%
:unavailable
echo Extract the whole ZIP to a writable folder and try again.
pause
exit /b 1
"""
START = HEAD + r"""if exist "cloudflared.exe" goto run
echo.
echo  Friends reach this PC through a free Cloudflare link. That needs Cloudflare's own program, cloudflared.exe:
echo  about 50 MB, one time, from Cloudflare's page on GitHub, saved in this folder. No account and no payment.
echo.
choice /c YN /m " Download it now? N starts the war for this PC only"
if errorlevel 2 goto run
curl.exe -L --fail -o "cloudflared.part" "%URL%"
if errorlevel 1 (
  echo  The download did not work. The war starts for this PC only.
  pause
  goto run
)
move /y "cloudflared.part" "cloudflared.exe" >nul
:run
if exist "cloudflared.exe" (
  start "" "%~dp0BonsaiBadmen44.exe" -s res://scripts/war_host.gd -- --offline "--tunnel=%~dp0cloudflared.exe"
) else (
  start "" "%~dp0BonsaiBadmen44.exe" -s res://scripts/war_host.gd -- --offline
)
""".replace("%URL%", CLOUDFLARED) + FOOT
PLAY = HEAD + r""""%~dp0BonsaiBadmen44.exe" -- --offline --figures=mod --start=war
""" + FOOT

README = """CLAN WAR WITH FRIENDS (online test)

YOU, ON THIS PC
1. Extract the whole ZIP into a new folder.
2. Open START-WAR.cmd. The first time it asks to download Cloudflare's free link program. Say Y.
3. A window shows the friends' link after up to half a minute. Press COPY THE FRIENDS' LINK and send it to them.
   Leave that window open: it is the war. Closing it saves the war and stops it. The link is new each time.
4. Open PLAY.cmd to play.

FRIENDS
Open the link in Chrome or Edge on a computer. Nothing to install. The first load is about 15 MB.

HOW TO PLAY
WASD move       SHIFT dodge       SPACE jump
J light swing   K heavy swing     F hold to guard (tap late to parry)
R shoot         Q deflect arrows  E use       X take a cannon's rope
C clan page     M map             NAME (top) changes what people call you

- Clan page (C): choose land and plant a banner, or join a friend with the code on their clan page.
- Gather wood and ore, put it in the vault, raise the walls.
- Build (hold B): floors, walls, doorways, stone, roofs, anywhere on your clan's land. They belong to the clan. Everyone in it
  may build; taking down, plans and mending from the vault are for those the leader trusts. What you put up yourself you can
  take down again for five minutes.
- More land (clan page) gives room for a second ring of walls. A cannon always hits the nearest one.
- Every clan starts with a cannon outside its gate. E takes its rope, E lets go. Within 28 m of somebody's wall, E loads and fires.
- Once a wall is down, hold still by their vault to take goods. Goods count only when you get them home. If you go down, you
  drop them for anyone.
- When a vault is empty its banner can be pulled down, and that clan loses its land.
- Going down costs power. A clan with more land than power can have its outer squares taken.
- The game's own two clans raid too: each about every 25 minutes, only a clan with somebody playing and something in its vault, and
  more often the richer it is. A horn tells you. They bring a cannon, break a wall, empty the vault, then go for the banner.
  Cut them down, or hold still by their cannon with E to spike it. What they take is in their own vault: go and take it back.
  Cut all of them down with the cannon still whole and it is yours to drag home.
- A keep (every stretch of wall at the last stage) shuts the vault: nobody robs it until a cannon has brought the keep down.
- Watchtowers (on the build wheel, four a clan) shoot at strangers near them, whether you are playing or not. Each shot takes
  an arrow from the vault. A cannon hits a tower when it is nearer than the walls.
- Raiders and guards all attack at once, but their blows come one after another. The numbers show the order: guard, dodge or
  deflect each as it reaches the line, and strike in the breath after five.
- War names: goods got home, walls shot down, cannons spiked and banners pulled down earn you a name that everybody sees over
  your head (Footpad, Night Walker, Red Sleeve, and on). Lose your banner and you fall back a name. A name is only a name.
- A price on your head: down three players in a row without going down yourself and there is garlic on your head, more with
  each one. Everybody sees where you are on the map. Whoever downs you is paid it.
- Leave during a fight and your fighter stands there another 15 seconds. Camps can be raided while their owners are away.

What you gather is trusted from each player's own game, so play with people you trust.

Your normal game and its save are not touched.
"""


def main() -> int:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "dist" / "BonsaiBadmen44-clan-war.zip"
    with zipfile.ZipFile(ROOT / "dist" / (NAME + "-windows.zip")) as src, zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        def put(name: str, data: bytes, how: int = zipfile.ZIP_DEFLATED) -> None:
            info = zipfile.ZipInfo("%s/%s" % (NAME, name), date_time=WHEN)
            info.compress_type = how
            zf.writestr(info, data)
        for n in src.namelist():
            short = n.split("/", 1)[1]
            if short not in ("README.txt", "Playtest.cmd"):
                put(short, src.read(n))
        for name, text in {"START-WAR.cmd": START, "PLAY.cmd": PLAY, "README.txt": README}.items():
            put(name, text.replace("\n", "\r\n").encode("ascii"))
        for pattern in SITE:
            for f in sorted(p for p in ROOT.glob(pattern) if p.is_file()):
                data = f.read_bytes()
                rel = "site/" + f.relative_to(ROOT).as_posix()
                put(rel, data)
                if f.suffix in PACKED:
                    put(rel + ".gz", gzip.compress(data, 9, mtime=0), zipfile.ZIP_STORED)
    print("%s  %.1f MB" % (out, out.stat().st_size / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())
