# Ashgrave

> **6 Dec 2026: the game is now called BONSAI BADMEN 44** (owner's decision, `docs/DECISIONS.md`). "Ashgrave" below means the same game; the repository name and the site address stay as they are for now.

A Godot 4.5.2 web game. This repo is both the source and the published site:
the built files sit at the repo root, so whatever is on `main` is what players
load (the `.nojekyll` file and root layout point to GitHub Pages from `main`;
the Pages settings themselves have not been checked from here).

Development is planned in `docs/PLAN.md`: `main` is the live game, `dev` is
where work is integrated, and that file says who owns which files.

## Layout

- `game/` — the game's source, laid out exactly as the engine sees `res://`.
  - `game/scripts/*.gd` — all gameplay code. Almost everything, including
    meshes and UI, is built in code here.
  - `game/scripts/mats.gd` — the one place a material or a shader is made, and
    where every shader's source is. Ask it (`Mats.std`, `Mats.shaded`) rather
    than calling `StandardMaterial3D.new()`; a material that one figure or one
    scene changes takes `Mats.fresh` or `Mats.copy`. Explained in
    `docs/PERF_BUDGET.md`, "The material library".
  - `game/data/*.json` — content (items, crafting, skills, foes, quests),
    read by `game/scripts/content.gd`; format in `docs/CONTENT_DATA.md`,
    checked offline by `python3 tools/content_lint.py`.
  - `game/project.godot` — project settings and the `Online` autoload.
  - `game/scenes/*.tscn.remap`, `game/.godot/` — scenes, sounds and the font in
    Godot's already-imported binary form. Treat these as fixed assets.
  - `game/assets/rig/`, `game/data/rig.json`, `game/scripts/rig_*.gd` — the
    characters (KayKit bodies under Ashgrave's own gear; `docs/CHAR_PROOF.md`).
    Since Build 22 they and the Cinderlight look (`docs/ART_BIBLE.md`) are the
    default. `?look=classic` on the page URL (`--look=classic` as a game
    argument) gives the look and figures before Build 22; it is kept for one
    release as a fallback. Delete it, with `placeholder_visual.gd`'s share of
    the game, in the release after Build 22 if the owner agrees.
  - `game/art/` — 2D art (Midjourney icons, rarity frames, title backdrop) as plain WebP made by `tools/art_prep.py`, read at run time by `game/scripts/art.gd`; `game/fonts/badmen_brush.ttf` is the title's brush face (`game/scripts/brush.gd`). `docs/ASSET_PIPELINE.md`.
- `audio/music/`, `audio/amb/` — music and ambience beds (.ogg and .m4a), outside the pack: the page
  streams them in `<audio>` elements, driven by the `Music` autoload (`game/scripts/music.gd`).
  Short effects are `game/audio/sfx/*.ogg` in the pack, loaded by `game/scripts/sfx.gd`. All are made by
  `tools/audio/music.py` and `tools/audio/sfx.py` (file contract in `tools/audio/CONTRACT.md`); re-run
  those rather than editing the files.
- `loading/` — the loading screen's splash (WebP), outside the pack; `tools/build.py` points `index.html` at it.
- `game_<hash>.wasm` — the built game data: a Godot pack of `game/`, named
  `.wasm` only so the host serves it. Generated; never edit by hand.
- `e452-part0.wasm`–`e452-part2.wasm`, `engine452.js`, `engine452.audio*.js` —
  the stock Godot 4.5.2 web engine (no threads), split in three. `index.html`
  stitches the parts back together and maps `engine452.pck` to the current
  `game_<hash>.wasm`. The engine's file names carry its version so a browser
  never mixes a cached old engine file with new ones; give the next engine new
  names the same way.
- `tools/build.py` — packs `game/` and updates `index.html`.
- `tools/smoke.js` — loads the build in headless Chromium, fails on script errors.
- `tools/check.js` — runs the game's built-in bots as pass/fail scenarios.
- `tools/pins/*.json` — what the `pin` scenarios compare the game against.
  Written by `PIN_UPDATE=1 node tools/check.js pin`; never edit by hand.

## Working on the game

Edit `game/scripts/`, then:

```bash
python3 tools/build.py
```

```bash
node tools/smoke.js
```

For anything beyond a small edit, also run the bot checks. They play solo
duels, a tower run, gathering, the story and two-player duels as pass/fail
scenarios (exit 1 on any failure) against a local relay, never the public ones.
Install their dependencies once:

```bash
cd tools && npm ci
```

Every PR runs the quick tier (about 5 minutes: load, the fights, the pins,
download size, two-player, the figures and the fallback look):

```bash
node tools/check.js --quick
```

Add the scenarios your change touches by name (`--quick act1 loot`), and
`budget` by name when you add art, shaders or scripts that load at the start
(the quick tier checks only download size). The whole run (39 scenarios,
about 50 minutes) is for a release to `main`, done by the integration thread:

```bash
node tools/check.js
```

`node tools/check.js load pvp` runs only the scenarios whose names start with
those words, and `--list` shows them all. `--probe "--autoplay=x --wild=thrall"`
runs one client and prints its console, for trying bot modes.

Two kinds of scenario guard a refactor (both explained at the end of
`docs/PERF_BUDGET.md`). `budget` fails when the download or the memory at
fixed stops passes a limit. `pin` (three scenarios, about a minute) compares
the game's content tables, enemies, character builder and three scenes with
the files in `tools/pins/`; a change that is meant to alter nothing must leave
those files alone.

Commit the source change together with the new `game_<hash>.wasm` and the
`index.html` change that `build.py` makes. `python3 tools/build.py --check`
tells you whether the committed pack matches `game/`.

Scripts ship as plain text and the engine compiles them on load, so no Godot
install is needed to build. `build.py` packs them without their full-line
comments (the engine keeps a loaded script's text in memory); line numbers stay
the same, and `python3 tools/build.py --stripcheck` proves nothing else changed.
The test robots (`*_bot.gd`) are in the pack but are loaded only when a game
argument asks for one: keep it so (`load()` at the point of use, never
`preload`), as `docs/PERF_BUDGET.md`, "Leaner scripts", explains. A script with a parse error only fails when the
game first loads it, so run the smoke test and exercise the feature you touched.

## Things to know

- The source in `game/scripts/` was recovered from the Build 10 pack, which
  held compiled scripts. The code is exact, but the original comments and
  blank-line layout are gone. If the original Godot project turns up, prefer it.
- Adding a new scene, sound or font needs the Godot editor to import it; none
  is installed here. New content built in code needs nothing.
- Online play (`game/scripts/online.gd`) uses public MQTT brokers as relays.
  `?relay=ws://host:port` on the page URL replaces the relay list
  (comma-separated for several), which is how to test against a local broker.
  `--autoplay=pvp_a` / `--autoplay=pvp_b` in the `args` of `GODOT_CONFIG`
  (after a `--`) make two clients challenge and duel each other unattended.
- Saves live in the browser's localStorage. Keep the save format in
  `game/scripts/run.gd` backward compatible.
- Players on an older build stay in the same shared world until they reload,
  so keep the message format in `online.gd` compatible across builds.
