# Flags, fallback paths and hygiene audit (dev e72ec60, Build 29)

Read-only audit. Ran: `python3 tools/build.py --check` (up to date), `python3 tools/content_lint.py` (ok),
`node tools/check.js --list`, greps and small python analyses. Nothing was built, edited or run in a browser, so
every runtime statement below is from reading the code; confidence is marked per finding.

## How flags reach the game (answers lane item 2)

- **Web game arguments are not player-reachable.** `index.html:219` has `"args":[]` and nothing in `index.html` or
  `engine452.js` turns the query string into arguments. `?arg=` exists only in the test server in
  `tools/check.js:93-100` (it rewrites `"args":[]` in the served page). So `--autoplay=`, `--equip=`, `--floor=`,
  `--skills=`, `--pin=`, `--soak` and the rest cannot be used on the live page. Confirmed.
- **URL flags are read one by one** with `JavaScriptBridge.eval("new URLSearchParams(location.search).get('<fixed name>')")`.
  The name is always a literal; values come back as strings and are compared or parsed, never put into an eval.
  Values written into eval elsewhere go through `JSON.stringify` (save, name prompt, crumbs) or are validated
  (`Quality.valid`). No injection found. Confirmed.
- **Player-reachable URL flags on the live page:** `look`, `figures`, `outfit`, `build`, `mjlevels`, `mjscale`,
  `mjgait`, `aura`, `rig`, `quality`, `perf`, `debug`, `relay`, `combat`, `jamsheed`.
- **Desktop build:** every `--flag` is reachable from a command line (`OS.get_cmdline_user_args()`), and
  `desk.gd:20-33` offers `look`, `figures`, `combat`, `aura`, `perf`, `debug`, `jamsheed` as settings.

## Flag inventory

Verdicts: KEEP, DELETE-NOW, NEEDS-OWNER. "Tools" = a script under `tools/` passes it.

### URL flags (web page; most also have a `--name=` form)

| Flag | Parsed at | Gates | Used by | Verdict |
|---|---|---|---|---|
| `?look=` (`cel`, `a`, `b`, `c`, `classic`/`off`/`0`) | `look.gd:109-121`, `mats.gd:127-133`, `index.html:334-340` (add-on fetch) | the whole look; `classic` = primitives and pre-Build-22 look | players; desktop settings (`desk.gd:22`); check.js `classic`, `pin-figures`, `pin-hud`, `rig-cycle`, `addon` (`a`) | `cel`,`a`: KEEP. `b`,`c`: DELETE-NOW. `classic`: overdue, NEEDS-OWNER (see D1, D2) |
| `?figures=` (`mod` default, `kaykit`, `mj`, `slim`, `heir`) | `mj_figure.gd:126-160`, `rig_visual.gd:207-221`, `index.html:30` (model preload) | which figures are worn | players; desktop settings (`desk.gd:23`); check.js `duel-slam`, `pin-scenes` (`kaykit`); `foe_lineup.js` (`mj`) | `mod`,`kaykit`: KEEP. `mj`,`slim`,`heir`: DELETE-NOW (D3) |
| `?outfit=`, `?build=`, `?mjlevels=`, `?mjscale=`, `?mjgait=` | `mj_figure.gd:143-152, 206, 284-290` via `_arg()` (163-169) | test dress, body sliders, fake skill levels for pictures, scale, gait compare; local figure only | nobody in tools; `outfit`/`build`/`mjlevels` in `MODULAR_FIGURES.md` | KEEP `outfit`,`mjlevels` (picture taking); `mjgait`,`mjscale`: DELETE-NOW (debug, no user) |
| `?aura=` | `rig_visual.gd:473-487` | sorcery aura level on the hero (`mod_aura.gd`); cosmetic | desktop settings (`desk.gd:25`); no tool | KEEP |
| `?rig=0/off/false` | `fighter_visual.gd:52-61` | primitive figures in any look | `AG_RIG` env in check.js (manual measuring), `r2_shots.js`, `proof_shots.py` | DELETE with classic (D2); an untested combination a player can reach |
| `?quality=full/safe` | `run.gd:81-93`, `index.html:27` | tier for one visit | players, docs, check.js (every phone-tier scenario) | KEEP |
| `?perf=` | `perf.gd:103-106` | on-screen readout | players/owner, tools | KEEP |
| `?debug` | `world_hud_map.gd:47-54` | GPU texture readout on the map | desktop settings; no tool | KEEP |
| `?relay=` | `online.gd:63-73` | replaces the relay list | every tool (local broker) | KEEP; see M3 |
| `?combat=tick` | `combat_tick.gd:26-32` | tick combat rules | `TICK_COMBAT.md`; check.js `duel-tick`, `pvp-tick`, `pvp-mixed`; desktop settings | NEEDS-OWNER (a second rule set any player can turn on; released in Build 28 as a flag) |
| `?jamsheed=now/always/off` | `jamsheed.gd:52-82`, `overworld.gd:261` | forces or guarantees the rare boss | check.js `jamsheed` (`--jamsheed=now`); desktop settings (`desk.gd:28`) | NEEDS-OWNER (M1) |

### Game arguments (tests and tools only on the web; command line on desktop)

| Flag(s) | Parsed at | Used by | Verdict |
|---|---|---|---|
| `--autoplay=` (`x`, `idle`, `perfect`, `tour`, `gather`, `pvp_a`, `pvp_b`, `war`) | `overworld.gd:124-139`, `duel.gd:220-228`, `world.gd:78-85`, `war.gd:46` | check.js (most scenarios), shot tools | KEEP |
| `--wild=`, `--kind=`, `--floor=`, `--loop=`, `--skills=`, `--equip=`, `--pack=`, `--hold=`, `--tickseed=` | `duel.gd:218-246, 282`; `overworld.gd:163-168`; `world.gd:86-97` | check.js duel scenarios, `cinderlight_shots.py` | KEEP (`--loop=`, `--hold=`: no tool passes them, docs only for `--hold`; harmless). See M2 for the save |
| `--shot=`, `--shot-when=`, `--golden=`, `--at=`, `--goldequip=`, `--goldhide`, `--g3duel=`, `--g3foe=`, `--g3empty`, `--g3hud`, `--fxshow=`, `--flatground`, `--flattrees`, `--cards`, `--booky=` | `overworld.gd:140-162`, `duel.gd:247-256`, `world.gd:89-101`, `overworld_bot.gd`, `duel_bot.gd`, `overworld_terrain.gd:44-49`, `overworld_booky.gd:81` | shot tools, pins (`--golden=`) | KEEP |
| `--pin=`, `--pin-dups` | `perf.gd:137`, `pin_bot.gd:61, 395` | check.js pin scenarios | KEEP |
| `--soak`, `--soak=…`, `--soak-cycles=`, `--soak-hist` | `perf.gd:132`, `soak_bot.gd` | check.js `perf-soak`, `budget`, `addon`, `quality` | KEEP |
| `--soak-churn=`, `--soak-noeval`, `--soak-variant=`, `--soak-only=`, `--soak-pin`, `--soak-quiet`, `--soak-strip=`, `--soak-idle-*`, `--soak-tower-idle=` | `soak_bot.gd` | no tool; most named in `PERF_BUDGET.md` leak hunts | KEEP (leak-hunt record); the three with no doc could go |
| `--questbot=`, `--pick=`, `--seed=`, `--reload`, `--towerbot=`, `--agility`, `--agility-real`, `--jump-test`, `--build-test`, `--cleanse-test`, `--jam-bot=`, `--jam-hold=`, `--loot-seed=`, `--loot-at=`, `--heavy`, `--slam`, `--music`, `--cutscene=`, `--rigcycle=`, `--war-seed=`, `--crumbhold` | `overworld_bot.gd`, `world.gd:102-112`, `duel_bot.gd`, `jamsheed.gd:89`, `loot.gd:22`, `music.gd:116`, `cutscene.gd:96`, `fighter_visual.gd:211`, `war.gd:48-53`, `perf.gd:211` | check.js, `loot_shots.js`, `crumb_test.js` | KEEP |
| `--looktest=` (`rig-check`, `rig`, `tex`, `wide`…), `--looktest-seek=`, `--looktest-hide=`, `--lineup*`, `--treatment=`, `--ltcam=`, `--ltstart=`, `--ltmem`, `--proof-*` | `overworld.gd:91, 149-158`, `rig_looktest.gd:286-291`, `tex_looktest.gd:53-59`, `rig_proof.gd`, `rig_visual.gd` | check.js `rig` (`rig-check`), shot tools | KEEP `rig-check`. The rest serve one-off shot tools (see L5) |
| `--perflog`, `--perf`, `--perfdump`, `--worlddump`, `--worldlive`, `--terrainbench`, `--physics-on`, `--qswitch=` | `perf.gd:100-121` | check.js (`--perflog`), shot tools; rest docs only | KEEP |
| `--openmap=`, `--openmap-tower`, `--openscreen=` | `perf.gd:121-129` | nobody (no tool, no doc) | DELETE-NOW (small) |
| `--calm`, `--qtexec`, `--jump-close`, `--jump-shot`, `--loot-weapon=`, `--loot-yaw=`, `--war-bots=`, `--war-ticks=` | bots (`duel_bot.gd:212`, `overworld_bot.gd:2136`, `jump_bot.gd`, `war.gd`) | nobody | KEEP or delete at leisure (inside bots, cost nothing in a player's session) |
| `--runtest=`, `--runview=`, `--runsweep` | `rig_runtest.gd:16-34`, `rig_visual.gd:971-978` | nobody in tools; `MODULAR_FIGURES.md` only | NEEDS-OWNER (gait tuning tool, 6.5 KB packed) |
| `--mjdebug`, `--mjback`, `--mjkaykit`, `--mjnoarm`, `--mjnomerge`, `--mjnospring`, `--mjsharp`, `--mjstage[=]`, `--mjtone`, `--mjwalk`, `--mjweapon=` | `mj_figure.gd` (about 25 sites) | nobody (no tool, no doc) | DELETE-NOW with D3 where they belong to the mj path (`--mjweapon=`, `--mjkaykit`, `--mjwalk`, `--mjback`); the rest figures-lane's call |
| `--assettest[=]` | `overworld.gd:53, 145-148, 254-255, 267-300` | nobody; kept on purpose per `PERF_BUDGET.md` "Leaner scripts" | KEEP (recorded decision) |
| `--look-rim`, `--look-onefont` | `look.gd:1065`, `look_ui.gd:37` | docs only | KEEP (comparison switches, one line each) |
| `--quality=`, `--look=`, `--figures=`, `--rig=`, `--aura=`, `--debug`, `--combat=`, `--jamsheed=`, `--relay=`, `--offline`, `--high=` | as the URL flags; `online.gd:65-67`; `quality.gd:71-77` | tools; desktop | KEEP |
| `--settings`, `--padtest`, `--skiptest`, `--desk-flags`, `--main-pack`, `--no-update`, `--on-update=`, `--update-url=`, `--update-stay` | `desk.gd`, `desk_update.gd`, `desk_test.gd`, `desk_pad.gd` | desktop lane | not judged here |

## Findings

### High

**H1. The desktop pack carries about 20.6 MB of models that only the parked figures use.**
`tools/desktop.py:62` (`STREAMED = [... ("models", "*")]`), `models/`.
Only `?figures=mj|slim|heir` read `anims_mj.glb` (1.87 MB), `char_*.glb`, `foe_*.glb`, `boss_*.glb` (13 files),
`base_slim.glb`, `heir_slim.glb`, `weapons.json` and the five `wpn_*.glb`: 23 files, 20,572,209 bytes of 37.7 MB in
`models/` (classified against `mod_manifest.json`, `mod_wear.json` and every string in `game/scripts`; the default
`mod` figures use `mod_*.glb` and `anims_slim.glb` only: `mj_figure.gd:96-97, 153-160, 795-800`). Every desktop
install and every self-update of the 49 MB pack (`docs/DESKTOP.md:86`) downloads them. `docs/DESKTOP.md:63` says they
are "not packed"; the code packs them. On the web they are only repository and site weight (never fetched by default).
Confidence: confirmed (by code and file sizes; the desktop pack was not built here).
Fix: SAFE for the size: pack `models/mod_*`, `anims_slim.glb` only, or delete the files with D3 (NEEDS-DECISION because
`desk.gd:23` offers those figures as a setting).

### Medium

**M1. `?jamsheed=now` on the live page gives the rare boss on every page load.**
`jamsheed.gd:66-82`, `overworld.gd:261`, reward `jamsheed.gd:390-419`.
His spawn is 5% per region entry, combat level 12 or more, 600 s cooldown (`foes.json` `roaming.jamsheed.spawn`); the
URL flag skips all three (`now`), or the chance and level (`always`). A win pays 500 gold plus his drop table and is
saved. The code comment says the link is on purpose ("so a player can ask for him with a link") and the desktop
settings screen lists it (`desk.gd:28`). It is a farming lever any player can use once the link is known.
Confidence: confirmed by reading (not played).
Fix: NEEDS-DECISION. Either keep it as a deliberate treat, or honour the URL form only once per cooldown / only at
`min_combat`, keeping `--jamsheed=` as it is for the tests.

**M2. On desktop, `--skills=`, `--equip=` and `--floor=` write into the real save and the shared world.**
`overworld.gd:163-168`, `world.gd:86-97`.
In the land and the tower these apply when the title has not been seen, without setting `Run.no_save` (only
`--autoplay=`, `--shot=`, `--assettest`, `--looktest` do). `game.exe -- --skills=99 --equip=<id>` therefore saves the
levels and items 5 s later (`overworld.gd:562-564`) and the player then duels others on the public relays. The web
page cannot do this (no arguments). A player can also edit the save by hand, so this is a shortcut, not a new hole.
Confidence: confirmed by reading; not run.
Fix: NEEDS-DECISION (small): set `Run.no_save = true` wherever these three are applied outside a bot run. No
check.js scenario passes them without `--autoplay=` or `--shot=`, so the tests would not change (checked by grep).

**M3. A stale `index.html` names a pack that the new release deleted.**
`tools/build.py:267-269` removes every other `game_*.wasm` and `desk_*.wasm`; `index.html:197` fetches the named
pack. A browser or CDN holding the previous `index.html` (GitHub Pages serves with a short cache lifetime; the
`<meta http-equiv="Cache-Control">` at `index.html:163` does not affect HTTP caching) asks for a file that is gone
and the player sees the engine's "Failed loading file 'engine452.pck'" notice with no way forward but a manual reload.
Confidence: likely (mechanism confirmed in code; the host's cache lifetime not measured from here).
Fix: SAFE: in `displayFailureNotice`, on a failed pack fetch reload once with a cache-busting query (guarded by a
`sessionStorage` key, as the context-loss reload at `index.html:286-296` already does). Or keep the previous pack in
the repo for one release.

**M4. `duel.gd` preloads the classic figure's scene, so every first fight compiles `placeholder_visual.gd`.**
`duel.gd:289`: `preload("res://scenes/placeholder_fighter.tscn")` inside the `--pack=` branch. A `preload` is
resolved when the script loads, wherever it is written; the scene's script is `res://scripts/placeholder_visual.gd`
(strings of `export-…-placeholder_fighter.scn`). `docs/PERF_BUDGET.md` "Phone streaming" lists that script (540
lines then, 634 now, 26.3 KB packed) as loaded "`?look=classic` only" and says to keep it so; at its own rate of
about 1 MB per 1,000 lines this is roughly 0.6 MB of malloc held from the first duel on, on both tiers.
Confidence: likely (not measured; `rig-cycle` only checks the reverse, that classic loads no rig script).
Fix: SAFE: `load(...)` at that line (it runs only for a standalone `--pack=` duel with a foe that has no rig).

**M5. `node tools/smoke.js`, run as CLAUDE.md says, joins the public relays.**
`tools/smoke.js:16, 42`: the query string defaults to empty, so the game uses `online.gd:16`'s three public brokers,
taps past the title and enters the land (`overworld.gd:187` `Online.start()`). Each run is a short-lived stranger in
the players' world with a fresh id. `check.js` and every shot tool pass a local relay; `smoke.js` only mentions it
as an example in its header.
Confidence: confirmed by reading.
Fix: SAFE: default `query` to `relay=ws://127.0.0.1:9`.

**M6. `?relay=` lets a link point a player's game at any broker.**
`online.gd:68-73`. A shared link with `?relay=wss://…` silently replaces the relay list for that visit; whoever runs
that broker sees and can inject every presence and duel message. What a hostile message can do belongs to the
online lane; the flag itself is the door. An https page can only reach `wss://` hosts or localhost.
Confidence: confirmed by reading.
Fix: NEEDS-DECISION: accept only `ws://127.0.0.1`/`localhost` from the URL (all tools use that), keep `--relay=`
for anything else.

### Low

**L1. Desktop-only scripts ship in the web pack.** `desk.gd`, `desk_update.gd`, `desk_ui.gd`, `desk_pad.gd`,
`desk_test.gd`, `music_desk.gd`: 43.7 KB packed. All six are in `game_f7b3357aa0.wasm` (strings check); on the web
nothing loads them (`Desk` autoload is desktop-only, `music.gd:122` and `world_hud.gd:288` are behind a non-web
test). Confirmed. Fix: SAFE: leave them out of the core pack in `tools/build.py` (`desktop.py` packs from `game/`
itself). Changes the pack hash only.

**L2. The page preloads 3.36 MB of hero models whenever `?figures=` is empty**, including in `?look=classic`,
where the figures are primitives (`index.html:30`; 15 files, all present and matching `mod_wear.json` "default").
Confirmed. Fix: SAFE: skip when `look` is classic; goes away with D2.

**L3. Files outside the pack have no cache-busting names** (`models/*.glb`, `mod_manifest.json`, `audio/`, `art/`,
`loading/ui_splash.webp`). A new pack can meet an older cached model or manifest for the host's cache lifetime;
`mj_figure.gd:88` already carries a workaround for one such case (an old `anims_slim.glb`). Likely.
Fix: NEEDS-DECISION: a `?v=<pack hash>` on those fetches (`__ag.pack()` already knows it).

**L4. `tools/check.js` has a SKIP result that nothing returns** (`check.js:2127, 2133-2134`); no scenario skips
or always passes (the two bare `ok: true` returns at 590 and 1882 follow real checks). Confirmed. Fix: SAFE, cosmetic.

**L5. One-off picture tools and their game-side hooks are still carried**: `g3_shots.js`, `g4a_shots.js`,
`r2_shots.js`, `proof_shots.py`, `cinderlight_shots.py`, `tex_shots.js` with `tex_looktest.gd` (22.0 KB packed),
`rig_proof.gd` (12.0 KB), the `--g3*`, `--goldequip=`, `--goldhide`, `--proof-*`, `--lt*`, `--treatment=` flags.
All test scripts together are 329 KB of source in every player's download (never compiled without an argument).
Confirmed sizes. NEEDS-DECISION: which art-direction tools are finished with.

**L6. The whole repository is the public site**: `docs/` (12.7 MB, including `docs/audit/shots` 5.9 MB,
`ORCHESTRATOR.md`, `SERVER_DESIGN.md`), `tools/`, `CLAUDE.md` and `tools/pins` are served beside the game
(`.nojekyll`, root layout). No secret, token or private address was found in tracked files (grep). Root is clean:
one `game_*.wasm`, one `desk_*.wasm`, both named by `index.html`; no stray large file; `.gitignore` covers
`node_modules`, `__pycache__`, `dist/`, `assets_src/`. Confirmed. NEEDS-DECISION only if the owner minds the
planning documents being public.

**L7. No TODO / FIXME / HACK / XXX markers** in `game/scripts`, `tools/*.js`, `tools/*.py` or `index.html`.
No script in `game/scripts` is unreferenced (`arena.gd` is held by `arena.scn`). No runtime script preloads a
`*_bot.gd` or test script (the only bot preload is `world_bot.gd:618`, bot to bot). `game/desk/` holds only its
README and `DESK_ALL=0` agrees.

### Page and build label (lane item 4), verified fine

- Title: `<title>BONSAI BADMEN 44</title>` (`index.html:6`). The build label is drawn in the game from
  `Run.BUILD := 29` (`run.gd:7`) at `world_hud_explore.gd:89, 106`; `tools/desktop.py:127` reads the same number.
- Pack named by hash and fetched with `cache: "no-cache"`; engine files carry `452`; `fileSizes` match the files
  (pack 3,428,766; engine 38,047,590 = the three parts).
- No service worker file exists and `GODOT_CONFIG` has no `serviceWorker`, so that branch never registers one.
- A failed engine part or pack rejects into `displayFailureNotice` (a readable notice); a failed add-on is
  swallowed and the game runs flat. Splash is `loading/ui_splash.webp`; the logo `<img>` is hidden because
  `loading/ui_logo.webp` does not exist (by `build.py splash_html`).

## DELETE list

**D1. Looks `b` and `c`** (DELETE-NOW: no scenario, no pin, no tool default; Cinderlight was "the picked direction").
- `look.gd:19` (`NAMES`), `31` (`LAMP`), match arms at 222-225, 437-462, 1008-1022, 1067-1082, 1091-1094,
  1115-1136, 1164-1167, 1193-1198 (97 lines, 4.5 KB), and the `"b"`/`"c"` entries or tests at 209, 352, 358, 364,
  850, 859, 863, 880, 882, 909, 924, 926, 975, 1026, 1042, 1208.
- `desk.gd:22` option list; `tools/check.js:383` comment.
- Pins and scenarios: none change. Packed bytes: about 5 KB.

**D2. `?look=classic` and `?rig=0`** (stated removal "the release after Build 22"; it is Build 29. CLAUDE.md
makes it the owner's call, so: overdue, NEEDS-OWNER.)
- `placeholder_visual.gd` (26.3 KB packed) cannot simply go: the fixed binary scene `duel.scn` instances
  `placeholder_fighter.scn`, whose script it is, and every standalone duel scenario starts from that scene
  (`overworld.gd:171`, `world.gd:117`). Either re-export `duel.tscn` without the fighters
  (`tools/get_godot.sh` and `tools/import_assets.py` show a headless editor can be fetched) or cut the script down
  to a stub.
- Code: `look.gd:21, 121` (`CLASSIC`), every `Look.on()` false branch (`hud.gd` 3, `look.gd` 8,
  `overworld_terrain.gd`, `tex_kit.gd`, `world.gd`), `fighter_visual.gd:52-61, 77-82, 91, 134-142` and the
  `is_placeholder` tests in `duel.gd`, `overworld.gd:264`, `world.gd`; `mats.gd:127-133` comment; `desk.gd:22`;
  `index.html:334-340` comment.
- check.js: scenario `classic` (1970-1990) and `pin-figures` (1555-1565) go; `pin-hud` loses its second half
  (1566-1575); `rig-cycle` loses its classic branch (1928-1960); `QUICK` (455-456) loses two names; `AG_RIG`.
- Pins: `tools/pins/figures.json` (317 KB) and `hud-classic.json` (60 KB) deleted; others untouched.
- Scenario count 46 -> 44; quick tier 15 -> 13.

**D3. `?figures=mj`, `slim`, `heir`** (DELETE-NOW: parked, no scenario or pin; only `foe_lineup.js --figures=mj`
and the desktop settings list name them).
- Files: `models/anims_mj.glb`, `char_heir.glb`, `char_jamsheed.glb`, `foe_{bandit,brute,hexer,keeper,poacher,pyre,seer,thrall,wight}.glb`,
  `boss_{cinder_warden,duelist,regent}.glb`, `base_slim.glb`, `heir_slim.glb`, `weapons.json`,
  `wpn_{ballad_breaker,ember_glass_blade,hush,pyre_greatsword,warden_bell_mace}.glb`: 23 files, 20.57 MB off the
  site and off the desktop pack (H1). Not in the web pack, so 0 bytes of web download.
- Code (figures lane to confirm exact ranges): `mj_figure.gd:17-22` (`FIGURES`, `WEAPONS`), `26-32`, `72`
  (`SLIM`, `DRESSED`), the non-`mod` returns in `wanted()` 153-160, `_lib_file` 96-97, the `anims_mj` refit near
  240-345, the weapon code 609-629 and 795-830, `--mjweapon=`, `--mjkaykit`; `rig_visual.gd:219`;
  `desk.gd:23`; `tools/foe_lineup.js:5, 25`; `docs/DESKTOP.md:63`.

**D4. Small, no user anywhere:** `--openmap=`, `--openmap-tower`, `--openscreen=` (`perf.gd:121-129` and their
helpers); `?mjgait=` (`mj_figure.gd:284, 290`); `?mjscale=` (`mj_figure.gd:206-208`). Under 1 KB.

## Docs that no longer match the code (lane item 5)

| Where | Says | Is |
|---|---|---|
| `CLAUDE.md` "The whole run (43 scenarios…)" | 43 | 46 (`check.js --list`); quick tier 15 names |
| `CLAUDE.md` "`pin` (three scenarios…)" | three | four: `pin-content`, `pin-figures`, `pin-hud`, `pin-scenes` |
| `CLAUDE.md` rig bullet | KayKit bodies and Cinderlight are the default since Build 22; classic kept for one release | cel look default since Build 26, modular figures (`models/`, `mj_figure.gd`) since Build 28; classic still present at Build 29 |
| `CLAUDE.md` Layout | no mention of root `models/` and `art/` | both are streamed outside the pack (`mj_figure.gd:16`, `cutscene.gd`, `look.gd` sky) |
| `CLAUDE.md` "`project.godot` — … the `Online` autoload" | one autoload | three: `Online`, `Perf`, `Music` |
| `CLAUDE.md` "Every PR runs the quick tier" | reads as automatic | no workflow runs it; `.github/workflows/desktop.yml` is the only one and runs `build.py --check` |
| `CLAUDE.md` "needs the Godot editor… none is installed" | cannot import | `tools/get_godot.sh` + `tools/import_assets.py` fetch and run it headless |
| `docs/PLAN.md` | "`node tools/check.js` passes (about 8 minutes)"; subagents leave `index.html` and the pack uncommitted; Wave 0/1 status tables | about 50 minutes; CLAUDE.md says commit them together; the tables stop before Build 20 |
| `docs/CODE_MAP.md` | parts are `preload`ed in the owner; `mats.gd` row cites `anim_pack_visual.gd`; `sfx.gd` "new sounds need the editor" | 45 of 97 scripts are not listed (war, desk, rig, mj_figure, loot, cutscene, quality, music…); duel and HUD screens are `load()`ed at first use; `anim_pack_visual.gd` was deleted; effects are `.ogg` made by `tools/audio/sfx.py` |
| `docs/PERF_BUDGET.md` "Phone streaming" | `placeholder_visual.gd` loads in `?look=classic` only | `duel.gd:289` preloads its scene (M4) |
| `docs/PERF_BUDGET.md` "Leaner scripts" | land's robot list: six arguments | `overworld.gd:69` has eight (`--build-test`, `--cleanse-test` added) |
| `docs/DESKTOP.md:62-63` | URL flags "have no desktop form yet"; `?figures=mj` models "not packed" | `desk.gd:20-33` offers them as settings; `desktop.py:62` packs all of `models/` |
| `docs/DECISIONS.md` 10 Dec row | "full 39-scenario run" | historical; 46 now |

## Facts worth keeping (source: this audit's reading of the repo)

- Web: `GODOT_CONFIG.args` is `[]`; only check.js's test server maps `?arg=` to arguments.
- `duel.scn` (binary) depends on `placeholder_fighter.scn` -> `placeholder_visual.gd`; this blocks a plain delete of classic.
- `tools/smoke.js` with no query uses the public relays.
