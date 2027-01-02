"""What makes the Steam pack differ from every other build: `python3 tools/desktop.py --steam` (OFF unless asked for).

The game itself holds no Steam condition. This file is the one place: it takes the finished list of files of the desktop
pack and leaves some out (DROP), changes a few lines in others (PATCH) and adds its own (the credits screen). So nothing
under game/ is different, and the normal desktop pack and the web build are the same bytes with or without it.

A PATCH is the exact text it replaces (as packed: full-line comments are blank lines there), in that script exactly once. If somebody changes those lines the
Steam build stops with the name of the patch, and never ships with a part of the switch missing. check() then reads the
result again: no dropped script is still preloaded, and nothing that can open a connection is left but what LOCAL names.

Each part has its own name, so that one can be taken back without the others: --steam=online,house,credits,figures.
docs/DESKTOP.md, "The Steam switch".
"""
import json
import re
from pathlib import Path

import build

ROOT = build.ROOT
ASSETS = ROOT / "tools" / "desktop"
PARTS = ("online", "house", "credits", "figures")

# The AI-made (image to 3D) figures and the two slim test bodies: only `figures=mj|slim|heir` reads them (mj_figure.gd
# FIGURES, SLIM, DRESSED, _lib_file). The default figures are models/mod_*.glb with anims_slim.glb, which stay.
FIGURES = ["models/%s.glb" % n for n in (
    "anims_mj", "base_slim", "heir_slim", "char_heir", "char_jamsheed", "boss_cinder_warden", "boss_duelist", "boss_regent",
    "foe_bandit", "foe_brute", "foe_hexer", "foe_keeper", "foe_poacher", "foe_pyre", "foe_seer", "foe_thrall", "foe_wight")]

DROP = {
    # The shared realm and war (a socket each), their host, and the page of who is online. raid.gd's own clan war stays.
    "online": ["scripts/%s.gd" % n for n in (
        "realm_session", "realm_orders", "realm_page", "realm_pacts", "realm_walk", "realm_barter", "realm_look_bot", "realm_orders_bot",
        "realm_gather_bot", "realm_hand_bot", "war_online", "war_online_bot", "war_host", "war_realm", "war_ledger", "war_band",
        "war_party", "world_hud_players", "war_vault", "realm_spots", "war_table")] + ["land/lantern_shared.gd"],
    # The ledger (lantern_book.gd) stays: run.gd reads a save with it.
    "house": [*build.LANTERN_FILES, "scripts/lantern_gate.gd", "land/lantern_shared.gd", "land/lantern_rich.gd", "land/lantern_feel.gd", "scripts/war_table.gd"],
    "credits": [],
    "figures": FIGURES,
}

_BOARDS = "%s come in when you are online."
_ONLY_MOD = '\t\tif want in ["", "mj", "slim", "heir"]:\n'
# part -> [(script, the text that is there, the text in its place)]
PATCH = {
    "online": [
        # Nothing is ever dialled: the list of relays is empty, start() makes no link, and no button or old save turns it on.
        ("scripts/online.gd", "\nvar enabled := true\n", "\nvar enabled := false\n"),
        ("scripts/online.gd", '\tenabled = enabled and Run.data.get("online", true)\n', "\tenabled = false\n\treturn\n"),
        ("scripts/online.gd", "func set_enabled(on: bool) -> void:\n", "func set_enabled(on: bool) -> void:\n\ton = false\n"),
        ("scripts/online.gd", "\tlink.ws = WebSocketPeer.new()\n", "\treturn\n"),
        # The Online seal: not drawn, not pressed, no gap where it stood, and the gamepad passes it by.
        ("scripts/world_hud_explore.gd", '\tif world.is_land and war == null:\n\t\tvar net := "OFFLINE"', '\tif false and world.is_land and war == null:\n\t\tvar net := "OFFLINE"'),
        ("scripts/world_hud_explore.gd", '\telif world.is_land and world.get("war") == null and h._tap(b.online)', '\telif false and world.is_land and world.get("war") == null and h._tap(b.online)'),
        ("scripts/world_hud.gd", '"quests", "online", "build"]', '"quests", "build", "online"]'),
        ("scripts/desk_spots.gd", '["build", "online", "quests"', '["build", "quests"'),
        # `--start=war` is the shared war.
        ("scripts/run.gd", '\tif v == "" or not test_script()', '\tif v in ["", "war"] or not test_script()'),
        # What the page of a clan and the boards say about other players.
        ("scripts/world_hud_clan.gd", '\tvar link := "Story save only"', '\tvar link := "Kept in your save"'),
        ("scripts/world_hud_clan.gd", 'else "LOCAL REALM"', 'else "YOUR CLAN"'),
        ("scripts/nab_race.gd", _BOARDS % "Other runners' times", "The board is yours to beat."),
        ("scripts/butts_board.gd", _BOARDS % "Other archers' scores", "The board is yours to beat."),
        ("scripts/south_board.gd", _BOARDS % "Other players' times", "The board is yours to beat."),
        ("sea/sea_board.gd", _BOARDS % "Other fliers' times", "The board is yours to beat."),
        # Steam updates the game. An update another copy of the game downloaded is not started either.
        ("scripts/desk_update.gd", "static func off() -> bool:\n", "static func off() -> bool:\n\treturn true\n"),
        ("scripts/desk_ui.gd", '\t\tline += "  (updates are off)"', "\t\tpass"),
    ],
    "house": [
        ("scripts/overworld.gd", "\tif lantern == null and started and", "\tif false and lantern == null and started and"),
    ],
    "credits": [
        ("scripts/desk_ui.gd", '_button("CHECK FOR UPDATES", 18)', '_button("CREDITS AND LICENCES", 18)'),
        ("scripts/desk_ui.gd", "\tdesk.update.check(true)\n\trefresh()\n", '\tadd_child((load("res://scripts/steam_credits.gd") as GDScript).new())\n'),
        ("scripts/desk_ui.gd", '\t_check.disabled = up.state in ["off", "checking", "downloading"]\n', ""),
    ],
    "figures": [
        # A `--figures=mj` typed by hand, or left in the settings by another build, gives the default figures.
        ("scripts/mj_figure.gd", '\t\tif want == "":\n', _ONLY_MOD),
        ("scripts/rig_visual.gd", '\t\tif want == "":\n', _ONLY_MOD),
        ("scripts/desk.gd", '["", "kaykit", "heir", "slim", "mj"]', '["", "kaykit"]'),
    ],
}

# Scripts that may still name a network class: they fetch the web page's own files, in a browser only.
LOCAL = {"scripts/look.gd", "scripts/mj_figure.gd", "scripts/map_notes.gd", "scripts/cutscene.gd", "scripts/sfx.gd",
         "scripts/world_hud_bouts.gd", "scripts/world_hud_journal.gd",
         "scripts/desk_update.gd",  # off() is true
         "scripts/online.gd"}       # its one WebSocketPeer.new() is patched away
NETWORK = re.compile(r"\b(WebSocketPeer|HTTPRequest|HTTPClient|TCPServer|StreamPeerTCP|PacketPeerUDP|UDPServer|ENetMultiplayerPeer|WebRTC\w+)\b")


def chosen(argv: list) -> tuple:
    """The parts asked for: () without --steam, all of them for --steam, or the ones --steam=a,b names."""
    for a in argv:
        if a == "--steam":
            return PARTS
        if a.startswith("--steam="):
            want = tuple(p for p in a[8:].split(",") if p)
            bad = [p for p in want if p not in PARTS]
            if bad or not want:
                raise SystemExit("--steam=%s: the parts are %s" % (a[8:], ", ".join(PARTS)))
            return want
    return ()


def notices() -> str:
    """THIRD_PARTY_NOTICES.md for a player to read: what it says of the web page's files and our own notes to ourselves are left
    out, every licence text is kept word for word."""
    text = (ROOT / "THIRD_PARTY_NOTICES.md").read_text(encoding="utf-8")
    for start, end, instead in (
            ("Shipped as `e452-part0.wasm`", "Licence: MIT.", ""),
            ("The engine binary contains", "### Godot logo", "The engine holds parts by others under licences of their own. The page ENGINE PARTS lists each, with its licence.\n\n"),
            ("### Godot logo", "---\n", ""),
            ("Shipped as the imported font", "Licence: SIL", ""),
            ("Shipped since Build 22", "Sources: KayKit", "")):
        a = text.index(start)
        text = text[:a] + instead + text[text.index(end, a):]
    text = text[text.index("## 1."):]
    text = re.sub(r"^(```|---)\n", "", text, flags=re.M)
    text = re.sub(r"^#+ (\d+\. )?", "", text, flags=re.M).replace("`", "")
    return re.sub(r"\n{3,}", "\n\n", text.replace(" (stock web export template)", ""))


def apply(files: dict, parts: tuple) -> dict:
    """Changes `files` ({pack path: bytes}) in place into the Steam pack's. Returns the bytes each part took out."""
    freed = {}
    gone = set()  # a file that two parts name goes with the first of them
    for part in parts:
        freed[part] = 0
        for rel in DROP[part]:
            if rel in gone:
                continue
            gone.add(rel)
            if rel not in files:
                raise SystemExit("--steam, %s: %s is not in the desktop pack any more (tools/steam.py DROP)" % (part, rel))
            freed[part] += len(files.pop(rel))
    for part in parts:
        for rel, old, new in PATCH[part]:
            text = files[rel].decode("utf-8")
            if text.count(old) != 1:
                raise SystemExit("--steam, %s: %s has this text %d times, not once (tools/steam.py PATCH):\n%s" % (part, rel, text.count(old), old))
            files[rel] = text.replace(old, new).encode("utf-8")
    if "credits" in parts:
        names = json.loads((ASSETS / "steam_credits.json").read_text(encoding="utf-8"))
        files["steam_credits.json"] = json.dumps(names, ensure_ascii=False).encode("utf-8")
        files["steam_notices.txt"] = notices().encode("utf-8")
        files["scripts/steam_credits.gd"] = (ASSETS / "steam_credits.gd").read_bytes()
        empty = [p["role"] for p in names["people"] if not p["name"].strip()]
        if empty:
            print("--steam: no name yet in tools/desktop/steam_credits.json for: " + ", ".join(empty))
    check(files, parts)
    return freed


def check(files: dict, parts: tuple) -> None:
    gone = {rel for part in parts for rel in DROP[part]}
    bad = []
    for rel, data in files.items():
        if not rel.endswith(".gd"):
            continue
        code = "\n".join(l for l in data.decode("utf-8").split("\n") if not l.lstrip().startswith("#"))
        bad += ["%s preloads %s, which the Steam pack leaves out" % (rel, p) for p in re.findall(r'preload\("res://([^"]+)"\)', code) if p in gone]
        if "online" in parts and rel not in LOCAL and NETWORK.search(code):
            bad.append("%s can open a connection (%s)" % (rel, NETWORK.search(code).group(0)))
    if "online" in parts and "WebSocketPeer.new()" in files["scripts/online.gd"].decode("utf-8"):
        bad.append("scripts/online.gd still makes a WebSocketPeer")
    if bad:
        raise SystemExit("--steam:\n  " + "\n  ".join(bad))


README = """BONSAI BADMEN 44

Run %s. Keep %s.pck next to it: it is the game.
This is a game for one player and needs no connection. F10 opens the settings, with the credits and the licences;
F11 is full screen. A gamepad works.
Saves and settings are kept in your user folder (%s), not next to the game.

Made with the Godot Engine (MIT licence, see THIRD_PARTY_NOTICES.md).
"""
