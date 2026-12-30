# Ashgrave

> **6 Dec 2026: the game is now called BONSAI BADMEN 44** (owner's decision, `docs/DECISIONS.md`). "Ashgrave" below means the same game; the repository name and the site address stay as they are for now.

A Godot 4.5.2 web game. This repo is both the source and the published site:
the built files sit at the repo root, so whatever is on `main` is what players
load (the `.nojekyll` file and root layout point to GitHub Pages from `main`;
the Pages settings themselves have not been checked from here).

Development is planned in `docs/PLAN.md`: `main` is the live game, `dev` is
where work is integrated, and that file says who owns which files.

## Read by task

Read only the relevant section. The full [source and pack reference](docs/PROJECT_LAYOUT.md) retains the file-by-file rules.

| If touching | Start with |
|---|---|
| Branches, ownership or release | docs/HANDOVER_ASTRA.md sections 1–2, docs/PLAN.md. Only the owner authorises a live release |
| Engine, pack layout, streamed assets or imports | docs/PROJECT_LAYOUT.md, tools/build.py, docs/PERF_BUDGET.md |
| Desktop packaging or updates | tools/desktop.py, docs/PROJECT_LAYOUT.md (desktop) |
| Save data, online play or menus | game/scripts/run.gd, online.gd or world_hud.gd, and the rules below |
| Models, skins, lights or colour | docs/ART_BIBLE_CEL.md sections 10–11, tools/parts/make/PARTS.md, game/scripts/mats.gd |
| Combat, bosses, groups or bows | docs/COMBAT_RULES.md, docs/GROUP_FIGHTS.md, docs/RANGED.md |
| Equipment, drops or crafting | docs/GEAR_EFFECTS.md, docs/MAKING.md |
| Story, tracking, NPCs or halls | docs/story/, game/scripts/quests.gd, relevant section of docs/DUNGEONS.md |
| Land, movement or building | docs/PLAYTHINGS.md, docs/CITIES.md, docs/CLAN_WAR_STORY.md |
| Checks and pinned outputs | tools/check.js for the runner and quick list, tools/check/ for each group, docs/PERF_BUDGET.md |
| Earlier performance decisions | docs/PERF_HISTORY.md by heading, including older references to sections in PERF_BUDGET.md |

## Build constraints

- Work in source, without the Godot editor. No new `class_name`. Keep desktop-only scripts and robots behind `load()`, and create materials via `mats.gd`.
- Never suspend on a node that can be freed while holding meshes. Keep terrain `STEP_` values unique. Run `python3 tools/region_plan.py` after adding a place. Include every changing value of the cached HUD layer in its invalidation key.
- Keep the engine filenames versioned. See the engine section of the layout for `getNewId`. Preserve the pack writer’s 4096-byte boundary handling and save defaults. Do not change the cost ceilings to make a run pass.
- Work on topic branches into dev. Rebuild from joined sources, remove obsolete tracked packs, and commit all changed packs together with source and index.html. Do not rebuild in the same checkout while checks serve its files.
- Use `?relay=ws://127.0.0.1:1` on independent local pages or a local test relay. Keep public repositories free of secrets, personal photos and player saves.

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
(the quick tier checks only download size). The whole run (use `--list` for the current set) is for a release to `main`, done by the integration thread:

```bash
node tools/check.js
```

`node tools/check.js load pvp` runs only the scenarios whose names start with
those words, and `--list` shows them all. `--probe "--autoplay=x --wild=thrall"`
runs one client and prints its console, for trying bot modes.

Two kinds of scenario guard a refactor (both explained in
`docs/PERF_BUDGET.md`). `budget` fails when the download or the memory at
fixed stops passes a limit. `pin` (four scenarios, about two minutes) compares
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
`preload`), as `docs/PERF_HISTORY.md`, "Leaner scripts", explains. A script with a parse error only fails when the
game first loads it, so run the smoke test and exercise the feature you touched.

## Things to know

- The source in `game/scripts/` was recovered from the Build 10 pack, which
  held compiled scripts. The code is exact, but the original comments and
  blank-line layout are gone. If the original Godot project turns up, prefer it.
- Never let two scripts name each other (`duel.gd` and its helpers): the engine then keeps both scripts' parsed text for good. The helper
  names the owner, the owner holds it as a `Node` (`docs/PERF_HISTORY.md`, "Scripts that name each other").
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
