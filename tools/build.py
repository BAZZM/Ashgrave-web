#!/usr/bin/env python3
"""Pack game/ into the data file the web page loads.

Writes game_<hash>.wasm (a Godot 4.5 pack, despite the extension) at the repo
root, points index.html at it, and removes the previous pack. The engine itself
(e452-part0-2.wasm, engine452.js and its worklets) is the stock Godot 4.5.2 web build and is not rebuilt here.

    python3 tools/build.py                # build the release pack
    python3 tools/build.py --check        # exit 1 if the committed pack is stale
    python3 tools/build.py --keep-comments  # a pack with the scripts' comment lines left in (for measuring; never commit)
    python3 tools/build.py --looktest     # a test pack that also holds the look-test-only textures and the KayKit probe (never commit its output)

The release pack holds only the textures the real game samples (SHIPPED_TEXTURES: the ground and water grain packs,
the ripple map and the tree grains; RIG_TEXTURES: the detail grain the characters' shader tiles at Full quality). The
other imported textures under game/assets/textures/ (walls, wood, bark, leaf, armour, banner, the colour sources) are
used only by the debug look-test scene; their .import files and imported forms are left out unless --looktest is
given, and the look test then falls back to flat (tex_kit.gd).

Scripts are packed without their full-line comments (strip_comments; the source under game/ is never changed):
`python3 tools/build.py --stripcheck` proves each packed script differs from its source only by comment lines made empty.

Since Build 22 the characters ship: everything under assets/rig/, data/rig.json and the rig scripts, with the scripts of the
`rig`, `rig-cycle` checks (rig_check.gd, rig_looktest.gd, rig_cycle.gd, rig_proof.gd: 0.02 MB in gzip) so the release
pack is the pack that is tested. The KayKit probe's imports under assets/kaykit/ stay out unless --looktest is given.
`--rig` is accepted and ignored (it used to make the test pack with the rig).

2D art (tools/art_prep.py; docs/ASSET_PIPELINE.md, "2D art from Midjourney"): game/art/*.webp is packed as it is, like
every plain file under game/, and read by game/scripts/art.gd. The loading screen's splash and logo live outside the
pack in loading/; this script points index.html's splash at them when they exist (splash_html), and --check counts
that as part of being up to date.
"""
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
INDEX = ROOT / "index.html"
GODOT_VERSION = (4, 5, 2)
ALIGN = 16
TEX_DIR = "assets/textures/"
LAND_DIR = "land/"  # the drawn map pieces (tools/land_parts.py): a small pack of their own, land_<hash>.wasm, for the desktop tier
DESK_DIR = "desk/"  # desktop-only assets: all of it goes in the add-on (addon_paths)
# Files outside desk/ that only the desktop tier reads, in the add-on too, where they lie. What loads one asks Kit.dressed()
# or Quality.addon() first, and draws as the phone does when it is not there. Never preload them.
DESK_FILES = {"data/clan_pieces.bin",
              "scripts/ground_ink.gd", "scripts/overworld_dress.gd", "scripts/overworld_cel_town.gd", "scripts/overworld_spots.gd",
              # The desktop build's own (tools/desktop.py packs everything): no browser runs them.
              "scripts/desk.gd", "scripts/desk_pad.gd", "scripts/desk_test.gd", "scripts/desk_ui.gd", "scripts/desk_update.gd",
              "scripts/music_desk.gd",
              "scripts/war_ledger.gd", "scripts/war_table.gd",  # a sealed realm's goods and receipts: only the war's server reads it (war_realm.gd `seal_off`)
              "scripts/realm_session.gd", "scripts/realm_orders.gd", "scripts/realm_page.gd", "scripts/realm_pacts.gd", "scripts/realm_barter.gd", "scripts/realm_walk.gd", "scripts/realm_spots.gd"}  # looking in on a war server from the story's clan page (overworld_clan.gd `session`)
# The test robots and look tests: a pack of their own (robots_<hash>.wasm), which the page fetches only when it is given game
# arguments, as tools/check.js does; a player never downloads them. perf.gd mounts it. Not here: what the game itself plays
# with (war_bot.gd runs the raiders, dungeon_bot.gd dresses a test start).
def is_robot(rel: str) -> bool:
    name = rel[len("scripts/"):] if rel.startswith("scripts/") else ""
    return name.endswith("_bot.gd") and name not in ("war_bot.gd", "dungeon_bot.gd") or name in (
        "tex_looktest.gd", "rig_check.gd", "rig_proof.gd", "rig_looktest.gd", "rig_runtest.gd", "rig_cycle.gd", "duel_group_show.gd")


# The dungeon halls: a pack of their own, halls_<hash>.wasm, which the page fetches on every tier the first time a hall is
# entered (game/scripts/descent.gd; docs/PERF_BUDGET.md, "The halls' pack"). Nothing in the core pack may preload these.
HALL_FILES = ("scripts/dungeon", "scripts/duel_laws.gd", "scenes/hall.tscn", "data/dungeons.json", "halls/")  # a path that begins with one of these
# The east land's far places: a pack of their own, east_<hash>.wasm, which the page fetches in the background on every tier as
# the game starts (overworld_terrain.gd `east()`; docs/PERF_BUDGET.md, "The east's pack"). A new region's builder script goes here,
# not in the core pack, which is full. Only overworld_terrain.gd may load these, and only through `_east_script`
# (the one quest file is read by quests.gd `road()`). Neil the Seal's (neil*, his armour's icons) are loaded by overworld.gd,
# once the pack is here. arms_wear.gd is loaded by run.gd `wear()`.
EAST_FILES = ("scripts/mac_look.gd", "scripts/overworld_strid.gd", "scripts/overworld_salt.gd", "scripts/overworld_brim.gd", "scripts/overworld_cove.gd",
              "scripts/overworld_edge.gd", "scripts/edge_walk.gd", "scripts/overworld_nab.gd", "scripts/nab_race.gd", "scripts/war_tales.gd", "scripts/feud.gd", "scripts/hired.gd", "data/quests_feud.json",
              "scripts/world_hud_journal.gd", "scripts/world_hud_lands.gd",  # the scroll: world_hud.gd `_scroll_here()`; its tally (world_hud_tally.gd) and words (faces.json, scroll.json) are core, where there is room
              "scripts/neil.gd", "scripts/neil_figure.gd", "scripts/foreman_figure.gd", "scripts/neil_help.gd", "data/neil.json", "data/quests_neil.json", "art/icon_neilseal_hood.webp", "art/icon_neilseal_armour.webp", "art/icon_neilseal_shield.webp",
              "scripts/arms_wear.gd",  # generated armour (docs/ARMS.md): run.gd `wear()` is null until the pack is here
              "scripts/elflamps.gd",  # the lamp trees of every road; loaded by overworld.gd
              "scripts/survey.gd", "scripts/map_notes.gd", "scripts/land_map_ink.gd",  # the mapmaker's posts and what she drew on the map (docs/NANCE.md)
              "scripts/boss_acts.gd", "data/boss_acts.json",  # what each single boss does between its blows (docs/BOSS_ACTS.md); duel.gd
              "scripts/mac.gd", "scripts/mac_fight.gd", "scripts/mac_rocket.gd", "data/mac.json", "art/icon_macs_spares.webp",  # Mac, whom nobody beats (docs/MAC.md); overworld_duels.gd
              "scripts/harry.gd", "scripts/world_hud_harry.gd", "data/harry.json", "data/quests_harry.json",  # Harry the tradesman and his cart (docs/HARRY.md); overworld.gd `tradesman()`
              # The spar's law and what the tree remembers (bonsai_law.gd, bonsai_grow.gd) load only after this page opens. They are in core for want of room here.
              "scripts/bouts.gd", "scripts/world_hud_bouts.gd", "scripts/bonsai.gd", "data/bonsai.json",  # Old Sumi's rematches and his bonsai (docs/BOUTS.md); overworld_duels.gd `_bouts`; bouts.json is core, for want of room here
              "scripts/hunts.gd", "scripts/world_hud_hunts.gd", "data/hunts.json", "scripts/finds.gd", "data/finds.json",  # the Tally Post, the marked and what turns up while gathering (docs/HUNTS.md); overworld.gd `hunting()`
              "scripts/sea_gate.gd",  # the Nowt Sea's water, and what fetches SEA_FILES
              "scripts/overworld_tcity.gd", "scripts/overworld_scity.gd", "scripts/overworld_hcity.gd", "scripts/overworld_hcity_bits.gd", "scripts/flock.gd", "scripts/paper_round.gd", "scripts/south_board.gd", "scripts/crossing.gd", "scripts/dye_rush.gd", "scripts/overworld_board.gd", "data/quests_toff.json", "data/quests_strid.json", "data/quests_salt.json", "data/quests_brim.json",
              "data/quests_cove.json", "data/quests_edge.json", "data/quests_nab.json", "data/quests_city.json", "data/quests_elf.json",  # quests.gd EAST
              "scripts/overworld_shots.gd",  # overworld.gd `shots`: bows and spells on the land (its bows' tricks, overworld_bows.gd, are core: no room here)
              "scripts/bow_models.gd",  # the bows' own models in the hand: overworld_shots.gd `_hold`
              "scripts/butts.gd", "scripts/butts_board.gd", "data/quests_butts.json",  # the archery ground: overworld_shots.gd `butts`
              "scripts/duel_bows.gd",  # the same tricks in a duel
              "scripts/duel_ranged_look.gd",  # the bow and the knife in the hand in a duel
              "scripts/roof_shots.gd",  # overworld_shots.gd in the tower and the halls: world_hud.gd `roof`
              "data/quests_road.json", "data/quests_sea.json")  # the walked-out and the sea: quests.gd `road()` reads them once the pack is here
# What else goes in the land's pack, which only the desktop tier fetches: who lives at the top of each climb
# with their quests (overworld_high.gd draws them on that tier alone), the lines the scroll says in play (overworld.gd `slips`),
LAND_FILES = ("data/quests_high.json", "scripts/overworld_high.gd", "scripts/scroll_slips.gd", "scripts/homecoming.gd", "data/homecoming.json", "scripts/raid_scar.gd", "scripts/raid_scar_page.gd", "scripts/world_hud_famous.gd", "data/famous.json",
              "art/icon_meal_broth.webp", "art/icon_meal_pie.webp", "art/icon_meal_parkin.webp", "art/icon_meal_sunday.webp", "art/icon_gritstone.webp", "art/icon_whetstone.webp",  # what is made (docs/MAKING.md): a pouch and a name without them
              *("art/icon_charm_%s.webp" % c for c in ("magpie", "purse", "wolf", "rosary", "fork", "bellows", "cat", "daruma", "kiln")),
              *("art/icon_%s_ring.webp" % r for r in ("clog", "tight", "teetotal", "eel", "lark")))  # the scroll's page of famous things, and who comes to live in Ballusbag, with their banners (scroll_slips.gd)
# The ninja cruiser Midnight and all that happens aboard: a pack of its own, sea_<hash>.wasm, which the page fetches on every tier
# the first time a hero comes near that coast (scripts/sea_gate.gd; docs/PERF_BUDGET.md, "The sea's pack").
SEA_DIR = "sea/"
# The Lantern House: a pack of its own, lantern_<hash>.wasm, which the page fetches on every tier the first time its door is opened
# (scripts/lantern_gate.gd; docs/PERF_BUDGET.md, "The Lantern House's pack"). The core keeps the door (lantern_gate.gd) and the ledger
# (lantern_book.gd: run.gd reads it as the save loads); neither may preload any of these.
LANTERN_FILES = ("scripts/lantern_house.gd", "scripts/lantern_page.gd", "scripts/lantern_room.gd", "scripts/lantern_play.gd", "scripts/lantern_ink.gd", "scripts/lantern_net.gd",
                 "scripts/lantern_fair.gd", "scripts/seated.gd", "scripts/holdem.gd", "scripts/roulette.gd", "scripts/false_bell.gd", "scripts/lantern_table.gd", "scripts/lantern_local.gd", "data/waystone.json")
HALL_GATES = "data/hall_gates.json"  # made here from dungeons.json (hall_gates): all that the land reads
HALL_FOLK = "data/hall_folk.json"  # made here from dungeons.json too (hall_folk), into the land's pack
SHIPPED_TEXTURES = {"packed/terrain_a", "packed/terrain_b", "packed/ripple", "packed/trees"}
RIG_DIRS = ("assets/rig/", "assets/kaykit/")  # the rig, and the KayKit probe's imports (lane p1, --looktest=wide|close|...)
RIG_SCRIPTS = {"scripts/rig_visual.gd", "scripts/rig_clips.gd", "scripts/rig_looks.gd", "scripts/rig_check.gd", "scripts/rig_looktest.gd", "scripts/rig_cycle.gd",
               "scripts/rig_proof.gd",
               "data/rig.json"}  # who wears what on the rig (docs/CONTENT_DATA.md): read only with both flags
RIG_TEXTURES = {"packed/detail"}  # the tiling grain the Cinderlight rig shader reads at Full quality (docs/CHAR_PROOF.md)


def pad(n: int, to: int) -> int:
    return -n % to


def import_paths(imp: Path) -> set:
    out = {imp.relative_to(GAME).as_posix()}
    for m in re.finditer(r'res://([^"]+)', "\n".join(l for l in imp.read_text().splitlines() if l.startswith("path=") or l.startswith("dest_files="))):
        out.add(m.group(1))
    return out


def rig_paths(probe_only: bool = False) -> set:
    """Pack paths of the rig: the imported assets (remaps and imported forms), the KayKit probe's, and the rig scripts.
    probe_only: just the KayKit probe's imports (assets/kaykit/, 1.24 MB nothing but --looktest uses)."""
    out = set()
    for imp in [i for d in (RIG_DIRS[1:] if probe_only else RIG_DIRS) for i in (GAME / d).rglob("*.import")]:
        out |= import_paths(imp)
    return out if probe_only else out | RIG_SCRIPTS


def look_test_only(with_rig: bool = False) -> set:
    """Pack paths of the imported textures the real game does not use: their .import remap and imported (.ctex) files."""
    out = set()
    for imp in (GAME / TEX_DIR).rglob("*.import"):
        rel = imp.relative_to(GAME / TEX_DIR).as_posix()[: -len(".png.import")]
        if rel in SHIPPED_TEXTURES or (with_rig and rel in RIG_TEXTURES):
            continue
        out |= import_paths(imp)
    return out


def strip_comments(text: str) -> str:
    """A script as it is packed: every full-line `#` comment made an empty line. Line numbers stay as they are, so an
    error in the game still names the source's line. A comment after code on its line is cut off too, with the blanks
    before it (28 Dec 2026: 31 KB of the packs' gzip, 57,000 characters the engine no longer holds). Nothing else changes: so
    stays every line that begins or continues inside a string (shader source in mats.gd has lines that start with `#` or
    `//`), which is why this walks the text as GDScript reads it (", ', their triple forms, backslash escapes) instead
    of matching lines. `##` doc comments go too: only the editor reads them. Why: the engine keeps a loaded script's
    source in memory, four bytes a character (docs/PERF_BUDGET.md, "Leaner scripts")."""
    out = []
    quote = ""  # the delimiter of the string the walk is inside, "" when in code
    joined = False  # the line before ended with a backslash in code: this line continues it
    for line in text.split("\n"):
        if not quote and not joined and line.lstrip(" \t").startswith("#"):
            out.append("\r" if line.endswith("\r") else "")
            continue
        i, n = 0, len(line)
        joined = False
        cut = -1  # where a comment after code begins on this line
        while i < n:
            c = line[i]
            if quote:
                if c == "\\":
                    i += 2
                    continue
                if line.startswith(quote, i):
                    i += len(quote)
                    quote = ""
                    continue
            elif c == "#":
                cut = i
                break
            elif c in "\"'":
                quote = c * 3 if line.startswith(c * 3, i) else c
                i += len(quote)
                continue
            elif c == "\\" and not line[i + 1:].strip():
                joined = True
            i += 1
        out.append(line if cut < 0 else line[:cut].rstrip(" \t") + ("\r" if line.endswith("\r") else ""))
    assert not quote, "strip_comments: a string never closes"
    return "\n".join(out)


def packed_bytes(path: Path) -> bytes:
    """What goes into the pack for a file under game/: scripts without their comment lines, everything else as it is."""
    data = path.read_bytes()
    if path.suffix == ".gd" and "--keep-comments" not in sys.argv:
        text = strip_comments(data.decode("utf-8"))
        # The east's pack is nearly full: its scripts also go without the spaces round their operators (about 8 KB less to download).
        # So do the land's (2 Jan 2027, about 3 KB less).
        return (close_up(text) if is_close(path.relative_to(GAME).as_posix()) else text).encode("utf-8")
    if path.suffix == ".json" and path.parent == GAME / "data":
        # Content tables go in without their layout (the same values in the same order): about 5 KB less to download.
        return json.dumps(json.loads(data), separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    return data


def is_close(rel: str) -> bool:
    """Whether a script is packed without the spaces round its operators."""
    return rel in EAST_FILES or rel in LAND_FILES or rel.startswith(LAND_DIR)


GD_STRING = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')
GD_SPACED = re.compile(r" *([-+*/%<>=!&|:,(){}\[\]]+) *")


def close_up(text: str) -> str:
    """A script (its comments cut) without the spaces beside operators and brackets. Indents, strings and lines stay as they are.
    A script with a many-line string is left alone. strip_check proves that the engine still reads the same tokens."""
    if '"""' in text or "'''" in text:
        return text
    out = []
    for line in text.split("\n"):
        body = line.lstrip("\t")
        made, at = line[: len(line) - len(body)], 0
        for m in GD_STRING.finditer(body):
            made += GD_SPACED.sub(r"\1", body[at : m.start()]) + m.group(0)
            at = m.end()
        out.append(made + GD_SPACED.sub(r"\1", body[at:]))
    return "\n".join(out)


GD_TOKEN = re.compile(r"""[r&^]?"(?:\\.|[^"\\])*"|[r&^]?'(?:\\.|[^'\\])*'|\w+|\*\*=|<<=|>>=|:=|->|\*\*|<<|>>|&&|\|\||\.\.|[-+*/%<>=!&|^]=|[^\w\s]""")


def same_tokens(a: str, b: str) -> bool:
    """Line by line the same indent and the same tokens, longest first, as the engine takes them."""
    a_lines, b_lines = a.split("\n"), b.split("\n")
    indent = lambda s: s[: len(s) - len(s.lstrip("\t"))]
    return len(a_lines) == len(b_lines) and all(indent(x) == indent(y) and GD_TOKEN.findall(x) == GD_TOKEN.findall(y) for x, y in zip(a_lines, b_lines))


def addon_paths() -> set:
    """Pack paths of the desktop add-on (desk_<hash>.wasm): the textures only Full quality samples (SHIPPED_TEXTURES and
    RIG_TEXTURES), with their .import remaps. A phone in Safe never downloads them (index.html; docs/PERF_BUDGET.md, "Two tiers")."""
    out = set(DESK_FILES)
    for imp in (GAME / TEX_DIR).rglob("*.import"):
        rel = imp.relative_to(GAME / TEX_DIR).as_posix()[: -len(".png.import")]
        if rel in SHIPPED_TEXTURES or rel in RIG_TEXTURES:
            out |= import_paths(imp)
    # The desktop folder (game/desk/): every file under it, and the imported forms its .import files name, goes in the
    # add-on with no list to edit. Load from it only through Quality.desk() (docs/PERF_BUDGET.md, "Tier-aware assets").
    for f in (GAME / DESK_DIR).rglob("*") if (GAME / DESK_DIR).is_dir() else []:
        if f.is_file():
            out |= import_paths(f) if f.suffix == ".import" else {f.relative_to(GAME).as_posix()}
    return out


def hall_gates() -> bytes:
    """What the land knows of the halls before one is entered: of each, its name, level, the skills its door asks for, kit and entrance. Test entrances too."""
    halls = json.loads((GAME / "data" / "dungeons.json").read_text())["halls"]
    out = {h: dict(d["entrance"], name=d["name"], level=d.get("level", 1), needs=d.get("needs", {}), kit=d.get("theme", {}).get("kit", "plain"))
           for h, d in halls.items() if d.get("entrance")}
    return json.dumps({"halls": out}, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def hall_folk() -> bytes:
    """Who lives in the halls (dungeons.json, the pieces of type `dweller`; test halls left out), for the scroll's page of them (world_hud_famous.gd)."""
    halls = json.loads((GAME / "data" / "dungeons.json").read_text())["halls"]
    out = [{"id": p["id"], "name": p["label"], "hall": d["name"], "level": d.get("level", 1), "board": p.get("board", ""), "say": p["lines"][0], "ask": p["ask"]["say"], "after": p["after"][0]}
           for h, d in halls.items() if not h.startswith("test_") for f in d["floors"] for p in f["pieces"] if p.get("type") == "dweller"]
    return json.dumps({"folk": sorted(out, key=lambda r: r["level"])}, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def is_hall(rel: str) -> bool:
    return rel.startswith(HALL_FILES) and not rel.startswith("scripts/dungeon_gate")  # the entrances are the land's


def build_pack(with_looktest: bool = False, part: str = "core") -> bytes:
    """part "core": what every device downloads; "desk": the desktop add-on (addon_paths); "land": LAND_DIR; "robots": is_robot; "halls": HALL_FILES; "east": EAST_FILES; "sea": SEA_DIR; "lantern": LANTERN_FILES. --looktest packs everything in core."""
    # Build 22: the rig is the game's figures, so every pack holds it and the grain its shader reads (RIG_TEXTURES).
    skip = set() if with_looktest else look_test_only(True)
    if not with_looktest:
        skip |= rig_paths(probe_only=True)  # only the look test uses the KayKit probe's imports
    addon = set() if with_looktest else addon_paths()
    def part_of(rel: str) -> str:
        return "core" if with_looktest else "east" if rel in EAST_FILES else "sea" if rel.startswith(SEA_DIR) else "lantern" if rel in LANTERN_FILES else "halls" if is_hall(rel) else "land" if rel.startswith(LAND_DIR) or rel in LAND_FILES else "desk" if rel in addon else "robots" if is_robot(rel) else "core"
    files = sorted(
        (p.relative_to(GAME).as_posix(), packed_bytes(p))
        for p in GAME.rglob("*")
        if p.is_file() and p.relative_to(GAME).as_posix() not in skip
        and part_of(p.relative_to(GAME).as_posix()) == part
    )
    made = {"core": [(HALL_GATES, hall_gates())] + ([(HALL_FOLK, hall_folk())] if with_looktest else []), "land": [(HALL_FOLK, hall_folk())]}
    return pack_files(sorted(files + made.get(part, [])))


def pack_files(files: list, embedded: bool = False) -> bytes:
    """A Godot pack of files. embedded: the files' base is counted from the pack's own start (flag PACK_REL_FILEBASE),
    so the pack still reads when it is appended to the end of an .exe (tools/desktop.py --single)."""
    names = [name.encode() + b"\0" * (pad(len(name.encode()), 4) or 4) for name, _ in files]
    dir_size = 4 + sum(4 + len(n) + 8 + 8 + 16 + 4 for n in names)
    header_size = 4 + 4 * 4 + 4 + 8 + 16 * 4
    base = header_size + dir_size
    base += pad(base, ALIGN)

    # Grow the directory and payload in place. Concatenating immutable bytes
    # copied the entire desktop pack twice per entry.
    directory = bytearray(struct.pack("<I", len(files)))
    blob = bytearray()
    for (_, data), name in zip(files, names):
        blob += b"\0" * pad(len(blob), ALIGN)
        directory += struct.pack("<I", len(name)) + name
        directory += struct.pack("<QQ", len(blob), len(data))
        directory += hashlib.md5(data).digest() + struct.pack("<I", 0)
        blob += data

    header = b"GDPC" + struct.pack("<4I", 2, *GODOT_VERSION)
    header += struct.pack("<IQ", 2 if embedded else 0, base) + b"\0" * 64
    head = header + directory
    return b"".join((head, b"\0" * (base - len(head)), blob))


def tail_is_comment(line: str, at: int) -> bool:
    """A second reading for strip_check, made another way: the part of `line` before `at` holds no open string, taking the
    line alone (a line that is cut is never inside a many-line string: strip_comments leaves those whole)."""
    code = re.sub(r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'", "", line[:at])
    return '"' not in code and "'" not in code


def strip_check() -> int:
    """Prove the stripping on every script: same line count, every changed line was a comment line and is now empty, and
    no such line lies inside a string by a second, independent reading of the text."""
    bad = 0
    lines_blanked = chars = 0
    for p in sorted(GAME.rglob("*.gd")):
        src = p.read_text()
        out = strip_comments(src)
        if is_close(p.relative_to(GAME).as_posix()) and not same_tokens(out, close_up(out)):
            print("%s: reads differently without its spaces" % p.name)
            bad += 1
        a, b = src.split("\n"), out.split("\n")
        if len(a) != len(b):
            print("%s: line count changed" % p.name)
            bad += 1
            continue
        changed = [i for i, (x, y) in enumerate(zip(a, b)) if x != y]
        for i in changed:
            whole = not b[i].strip("\r") and a[i].lstrip(" \t").startswith("#")
            tail = a[i].startswith(b[i].rstrip("\r")) and a[i][len(b[i].rstrip("\r")):].lstrip(" \t").startswith("#") and tail_is_comment(a[i], len(b[i].rstrip("\r")))
            if not (whole or tail):
                print("%s:%d: changed, and not a comment line made empty or a comment cut off its end" % (p.name, i + 1))
                bad += 1
        lines_blanked += len(changed)
        chars += len(src) - len(out)
        # Second reading, made another way (one pattern over the whole text): no blanked line may hold part of a string.
        inside = set()
        starts = set()  # (line, column) of every comment, by this reading
        for m in re.finditer(r'''"""(?:\\.|[^\\])*?"""|\'\'\'(?:\\.|[^\\])*?\'\'\'|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|#[^\n]*''', src, re.S):
            first = src.count("\n", 0, m.start())
            if not m.group(0).startswith("#"):
                inside.update(range(first, first + m.group(0).count("\n") + 1))
            else:
                starts.add((first, m.start() - (src.rfind("\n", 0, m.start()) + 1)))
        for i in changed:
            cut = len(a[i]) - len(a[i][len(b[i].rstrip("\r")):].lstrip(" \t")) if b[i].strip("\r") else -1
            if (i in inside) if cut < 0 else ((i, cut) not in starts):
                print("%s:%d: a blanked line is inside a string, or a cut is not where a comment begins" % (p.name, i + 1))
                bad += 1
    print("%d comment lines made empty or comments cut off, %d characters; %s" % (lines_blanked, chars, "ok" if not bad else "%d problems" % bad))
    return 1 if bad else 0


PAGE_ART = ROOT / "loading"  # the loading screen's art (tools/art_prep.py writes it; never packed: the page shows it before the pack loads)


def splash_html(html: str) -> str:
    """The loading screen's pictures in index.html: loading/ui_splash.webp in place of index.png and loading/ui_logo.webp
    over it, each only when the file is there (so the page never asks for a file that is missing)."""
    splash = "loading/ui_splash.webp" if (PAGE_ART / "ui_splash.webp").is_file() else "index.png"
    html, n = re.subn(r'(<img id="status-splash"[^>]*?) src="[^"]*"', lambda m: '%s src="%s"' % (m.group(1), splash), html)
    assert n == 1, "index.html no longer has the splash <img id=\"status-splash\" ... src=...>"
    logo = '<img id="status-logo" alt="" src="loading/ui_logo.webp">' if (PAGE_ART / "ui_logo.webp").is_file() else '<img id="status-logo" alt="" hidden>'
    html, n = re.subn(r'<img id="status-logo"[^>]*>', lambda m: logo, html)
    assert n == 1, "index.html no longer has <img id=\"status-logo\">"
    return html


def main() -> int:
    if "--stripcheck" in sys.argv:
        return strip_check()
    looktest = "--looktest" in sys.argv
    pack = build_pack(looktest)
    desk = b"" if looktest else build_pack(False, "desk")
    land = b"" if looktest else build_pack(False, "land")
    robots = b"" if looktest else build_pack(False, "robots")
    rname = "robots_%s.wasm" % hashlib.sha1(robots).hexdigest()[:10] if robots else ""
    lname = "land_%s.wasm" % hashlib.sha1(land).hexdigest()[:10] if land else ""
    halls = b"" if looktest else build_pack(False, "halls")
    hname = "halls_%s.wasm" % hashlib.sha1(halls).hexdigest()[:10] if halls else ""
    east = b"" if looktest else build_pack(False, "east")
    ename = "east_%s.wasm" % hashlib.sha1(east).hexdigest()[:10] if east else ""
    sea = b"" if looktest else build_pack(False, "sea")
    sname = "sea_%s.wasm" % hashlib.sha1(sea).hexdigest()[:10] if sea else ""
    house = b"" if looktest else build_pack(False, "lantern")
    oname = "lantern_%s.wasm" % hashlib.sha1(house).hexdigest()[:10] if house else ""
    name = "game_%s.wasm" % hashlib.sha1(pack).hexdigest()[:10]
    dname = "desk_%s.wasm" % hashlib.sha1(desk).hexdigest()[:10] if desk else ""
    html = INDEX.read_text()
    current = re.search(r"game_[0-9a-f]{10}\.wasm", html).group(0)
    m = re.search(r'var DESK="(desk_[0-9a-f]{10}\.wasm|)",DESK_SIZE=\d+,DESK_ALL=[01];', html)
    assert m, "index.html no longer names the desktop add-on (var DESK=...)"
    dcurrent = m.group(1)
    new_html = html.replace(current, name)
    # DESK_ALL: DESK_FILES has something or game/desk/ holds an asset (anything but its README), which every look may use, so the page fetches the
    # add-on on the Full tier whatever the look; with 0 only a non-cel look fetches it (the textures alone are look-bound).
    desk_all = bool(DESK_FILES) or any(f.is_file() and f.name != "README.txt" for f in (GAME / DESK_DIR).rglob("*")) if (GAME / DESK_DIR).is_dir() else False
    new_html = new_html.replace(m.group(0), 'var DESK="%s",DESK_SIZE=%d,DESK_ALL=%d;' % (dname, len(desk), int(desk_all)))
    new_html, n = re.subn(r'var LAND="[^"]*",LAND_SIZE=\d+;', 'var LAND="%s",LAND_SIZE=%d;' % (lname, len(land)), new_html)
    assert n == 1, "index.html no longer names the drawn map pieces (var LAND=...)"
    new_html, n = re.subn(r'var ROBOTS="[^"]*",ROBOTS_SIZE=\d+;', 'var ROBOTS="%s",ROBOTS_SIZE=%d;' % (rname, len(robots)), new_html)
    assert n == 1, "index.html no longer names the test robots (var ROBOTS=...)"
    new_html, n = re.subn(r'var HALLS="[^"]*",HALLS_SIZE=\d+;', 'var HALLS="%s",HALLS_SIZE=%d;' % (hname, len(halls)), new_html)
    assert n == 1, "index.html no longer names the halls' pack (var HALLS=...)"
    new_html, n = re.subn(r'var EAST="[^"]*",EAST_SIZE=\d+;', 'var EAST="%s",EAST_SIZE=%d;' % (ename, len(east)), new_html)
    assert n == 1, "index.html no longer names the east's pack (var EAST=...)"
    new_html, n = re.subn(r'var SEA="[^"]*",SEA_SIZE=\d+;', 'var SEA="%s",SEA_SIZE=%d;' % (sname, len(sea)), new_html)
    assert n == 1, "index.html no longer names the sea's pack (var SEA=...)"
    new_html, n = re.subn(r'var LANTERN="[^"]*",LANTERN_SIZE=\d+;', 'var LANTERN="%s",LANTERN_SIZE=%d;' % (oname, len(house)), new_html)
    assert n == 1, "index.html no longer names the Lantern House's pack (var LANTERN=...)"
    new_html = splash_html(new_html)
    new_html, n = re.subn(r'"(\w+)\.pck":\d+', lambda m: '"%s.pck":%d' % (m.group(1), len(pack)), new_html)
    assert n == 1, "index.html no longer has the pack size in GODOT_CONFIG"

    if "--check" in sys.argv:
        # The page must be exactly what a build would write (pack names and sizes, the add-on's name, size and DESK_ALL),
        # and the packs present with the bytes a build makes; a missing file reads as stale.
        same = lambda f, b: (ROOT / f).is_file() and (ROOT / f).read_bytes() == b
        ok = new_html == html and same(name, pack) and (not dname or same(dname, desk)) and (not lname or same(lname, land)) and (not rname or same(rname, robots)) and (not hname or same(hname, halls)) and (not ename or same(ename, east)) and (not sname or same(sname, sea)) and (not oname or same(oname, house))
        print("up to date" if ok else "stale: run tools/build.py")
        return 0 if ok else 1

    for old in list(ROOT.glob("game_*.wasm")) + list(ROOT.glob("desk_*.wasm")) + list(ROOT.glob("land_*.wasm")) + list(ROOT.glob("robots_*.wasm")) + list(ROOT.glob("halls_*.wasm")) + list(ROOT.glob("east_*.wasm")) + list(ROOT.glob("sea_*.wasm")) + list(ROOT.glob("lantern_*.wasm")):
        if old.name not in (name, dname, lname, rname, hname, ename, sname, oname):
            old.unlink()
    (ROOT / name).write_bytes(pack)
    if dname:
        (ROOT / dname).write_bytes(desk)
    if lname:
        (ROOT / lname).write_bytes(land)
    if rname:
        (ROOT / rname).write_bytes(robots)
    if hname:
        (ROOT / hname).write_bytes(halls)
    if ename:
        (ROOT / ename).write_bytes(east)
    if sname:
        (ROOT / sname).write_bytes(sea)
    if oname:
        (ROOT / oname).write_bytes(house)
    INDEX.write_text(new_html)
    print("%s  %d bytes  (was %s)" % (name, len(pack), current))
    if dname:
        print("%s  %d bytes  (desktop add-on; was %s)" % (dname, len(desk), dcurrent or "none"))
    if lname:
        print("%s  %d bytes  (drawn map pieces, desktop tier)" % (lname, len(land)))
    if rname:
        print("%s  %d bytes  (test robots, for the checks)" % (rname, len(robots)))
    if hname:
        print("%s  %d bytes  (the dungeon halls)" % (hname, len(halls)))
    if ename:
        print("%s  %d bytes  (the east land's far places)" % (ename, len(east)))
    if sname:
        print("%s  %d bytes  (the ninja cruiser)" % (sname, len(sea)))
    if oname:
        print("%s  %d bytes  (the Lantern House)" % (oname, len(house)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
