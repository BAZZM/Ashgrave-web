# The desktop build (Windows, Linux) and the road to Steam

11 Dec 2026. The owner asked whether the game would run better as a Steam game and whether that can be done for free.

## What it costs

- **Steam** (Steam Direct): **$100 per game**, no free path and no waiver. It is paid back from Steam revenue once the
  game has made $1,000 there ([Steamworks: app fee](https://partner.steamgames.com/doc/gettingstarted/appfee)).
  Steam Playtest and demos hang off a game whose fee is paid. Steam also asks for a tax and bank form and a
  content survey, which includes a disclosure of AI-made content (the Midjourney art, the TRELLIS weapons).
- **Free**: **itch.io** (free to upload, price can be 0 or pay-what-you-want, the seller sets itch's cut;
  [itch FAQ](https://itch.io/developers/faq)) and **GitHub Releases** on this repository (a zip anyone can download).

The plan: ship a free desktop build first (GitHub Releases and/or itch), learn from it, and pay for Steam only when the
owner says yes.

## Building it

```bash
python3 tools/desktop.py            # dist/BonsaiBadmen44-windows.zip
python3 tools/desktop.py --linux    # and dist/BonsaiBadmen44-linux.zip
python3 tools/desktop.py --pack-only
python3 tools/desktop.py --installer  # and dist/BonsaiBadmen44-setup.exe (needs makensis: apt install nsis)
```

Every run also writes the updater's two files, `dist/desktop.json` and `dist/BonsaiBadmen44.pck.zip` (below).

No Godot editor is used. The zip is the stock Godot 4.5.2 **release export template** for the platform (Godot's own
build of the engine, read out of the official templates archive by range requests and cached in
`~/.cache/bonsai-desktop/`) renamed `BonsaiBadmen44.exe`, next to `BonsaiBadmen44.pck`, which `build.py`'s packer
writes. A Godot template runs the pack that shares its name. Windows zip about 45 MB; pack about 12 MB.

The GitHub workflow `.github/workflows/desktop.yml` does the same on demand (Actions, "Desktop build", Run
workflow) and keeps the zips and the installer as a download on the run. Pushing a tag `desktop-v*` also makes a
GitHub Release with them and marks it "latest", which is what updates every installed game (below). Nothing in it
touches the web build or `main`'s site.

After changing what `tools/desktop.py` adds to the pack (an autoload above all), run `tools/load_all.gd` (its head says how,
seconds): on 2 January 2027 an autoload named `Note` hid a class of `dungeon_log.gd`, and no dungeon hall loaded.

## How the desktop build differs from the web

| | Web | Desktop |
|---|---|---|
| Pack | core pack, desktop add-on fetched on Full outside the cel look | one pack with both |
| Music, ambience | `<audio>` in the page (music.gd's JS) | AudioStreamPlayers (`music_desk.gd`), beds packed at `res://audio/` |
| Painted skies, cutscene pictures | fetched from `art/` at the site root | packed at `res://art/` (look.gd and cutscene.gd already read the pack off the web) |
| Renderer | Compatibility (WebGL 2) | Compatibility (OpenGL 3.3, or Direct3D 11 through ANGLE on Windows) |
| Saves | localStorage | `user://` file (`Run.SAVE_PATH`; already in run.gd) |
| Audio settings | localStorage `ashgrave_audio` | `user://audio.json` |
| Quality tier | phone/desktop test in the page | High to start with (Full with `DESK_FULL`, below); the settings screen changes it |
| Anti-aliasing, 3D scale | none; the 3D scale follows the screen | MSAA 4x at full scale |
| Sun shadows on the land | 1024 map, 32 m | 4096 map, softer edge, 56 m |
| Land built around the hero | 5 x 5 chunks (200 m across) | 7 x 7 (280 m) |
| Full screen | the browser's | F11 or Alt+Enter (`desk.gd`), or the settings screen; remembered in `user://settings.json` |
| Settings | QUALITY on the map: Full, Smooth or Safe | a settings screen (F10; SETTINGS on the title and on the map) |
| Gamepad | none | sticks, buttons and a pointer for the menus (`desk_pad.gd`) |
| Updates | reload the page | the game fetches a newer pack itself (`desk_update.gd`) |
| Glow | off | on (world.gd, overworld_sky.gd already did this off the web) |
| Rename | browser prompt | the system's text dialog (Windows, macOS); a random name elsewhere |
| Online | MQTT over WebSocket to the public relays | the same, so desktop and web players share one world |

`project.godot` is changed only inside the desktop pack (`DESKTOP_SETTINGS` in `tools/desktop.py`): the renderer,
a maximized window and the `Desk` autoload (`game/scripts/desk.gd`, which loads `desk_update.gd`, `desk_ui.gd` and
`desk_pad.gd`). Those scripts are in the web pack too but nothing there loads them. The flags the page reads from its URL (`?look=`, `?figures=`, ...) have no desktop form yet;
`?figures=mj` and its models are in the desktop pack (FIGURES on the settings screen).

Checked 11 Dec on the Linux build under Xvfb (Mesa llvmpipe, the Compatibility renderer): the title, a duel
(`--autoplay=x --wild=thrall`: won) and gathering (`--autoplay=gather`) run with no script errors; the same again with High,
and F11 and Alt+Enter with synthetic key presses.
11 Dec: the owner ran the Windows zip on their laptop: it runs, and "looks so much better" than the web build.

## The updater (13 Dec)

The owner asked that testers never download the game twice. They download it once (the zip or the installer); after
that the game updates itself. `game/scripts/desk_update.gd`.

**What can be updated: the pack, not the engine.** The pack (`BonsaiBadmen44.pck`) is the whole game: scripts, data,
art, sound, project settings. The `.exe` is the Godot engine and cannot replace itself. So an update that moves to a
new Godot version (or adds a native library such as GodotSteam) needs a fresh download; the manifest's `engine` field
makes an old `.exe` say so ("A newer build needs a fresh download of the game") and not try the pack.

**How it works.**

1. At launch the game reads a manifest from `URL` (one constant at the top of `desk_update.gd`; today
   `https://github.com/BAZZM/Ashgrave-web/releases/latest/download/desktop.json`):
   `{"build": N, "engine": "4.5.2", "pck_url": "BonsaiBadmen44.pck.zip", "size", "sha256", "pck_size", "pck_sha256"}`.
   `pck_url` is beside the manifest unless it is a full URL. `desktop.py` writes the manifest and the zipped pack
   (25 MB; the pack itself is 49 MB).
2. If `N` is above the running build (`res://desk_build.json`, written into each pack by `desktop.py`: the commit's
   time as `yymmddHHMM` UTC, or `--build=N`), a banner at the top shows the download with a SKIP button. The download
   goes to `user://update/`, its size and SHA-256 are checked, the pack is unzipped and checked again, and it becomes
   `user://update/game_<N>.pck`. `user://update/state.json` names it (`cur`) and the one before it (`prev`).
3. If the player is still on the title the game starts again at once; otherwise the banner offers RESTART NOW or
   LATER, and the next launch plays it either way.
4. Every launch starts on the pack beside the `.exe`. The first thing it does (`Update.boot`) is look for a newer
   downloaded pack and start the engine again on it (`--main-pack <file>`), so the whole game, with its settings,
   autoloads and class list, comes from the new pack. This costs under a second (0.6 s measured here). Loading a pack
   over the running game was not used: scripts that are already loaded, the project settings and the list of
   `class_name`s would stay the old ones.

**How it fails safe.** No network, a missing or malformed manifest, a failed or cut download, a wrong size or hash:
the game plays what it has and asks again at the next launch (each tested below). A downloaded pack that does not
start: the launching run waits for the new one to draw a frame; if it ends before that, the pack is marked bad
(`state.json` `bad`), never tried again, and the same run carries on as the game, so the player sees one slow start
and nothing else. A pack that hangs before its first frame is given two launches. The pack before the newest is kept
and is what a bad newest falls back to; the pack beside the `.exe` is never written to, so deleting `user://update/`
always gives back the game as downloaded. `--no-update` as a game argument turns the updater off;
`--update-url=URL` reads another manifest (how it was tested). The test robots do not look for updates.

**Releasing an update** (what the owner or the integration thread does):

- Simplest: push a tag `desktop-vN` on the commit to ship. The workflow builds everything and makes the release,
  marked latest, with `desktop.json` and `BonsaiBadmen44.pck.zip` on it. Installed games take it at their next launch.
- By hand: `python3 tools/desktop.py --linux --installer`, then upload `dist/desktop.json` and
  `dist/BonsaiBadmen44.pck.zip` (and the zips and the installer for new testers) to a GitHub Release that is the
  repository's latest, or to any web host, with `URL` or `--update-url=` pointing at the manifest.

Two things to know about GitHub's "latest": it is the newest release of the whole repository that is not a
pre-release, so a release made for anything else must be marked pre-release or carry the two files too; and the
repository must be public (or the files hosted elsewhere), since the game downloads without signing in. On 13 Dec the
URL answered 404: no release carries a `desktop.json` yet.

**Steam.** Steam updates the game itself and expects the installed files to be the ones it shipped. A Steam build is
made with `python3 tools/desktop.py --update-url=`, which turns the updater off in that pack.

Checked 13 Dec on the Linux build under Xvfb, against a local web server: build 100 took build 200 (banner, download,
hash, restart, playing 200, "newest build" at the launch after); SKIP stopped a download, deleted the half-written
file and did not click the game under it (`--skiptest`); a manifest with a wrong hash, a server that is not there, a
manifest that is not JSON and one for another engine each left the game playing; a pack of random bytes with a
matching hash was marked bad at its first launch and the same launch played on; three quits within seconds of
starting left a good pack trusted. Not checked: Windows (the same code path; `OS.create_process` and the file names
were chosen so that no file in use is ever renamed or overwritten, which Windows refuses).

## The settings screen (13 Dec)

`game/scripts/desk_ui.gd`, opened by F10, by SETTINGS on the title (beside WAR) or by MAP then SETTINGS (the map's
QUALITY button, which on the web switches Full, Smooth and Safe). Kept in `user://settings.json`; each change is in
force at once and saved.

| Setting | Values | Notes |
|---|---|---|
| Quality | High, Full, Safe | High is Full with `DESK_FULL`; Full is the web's Full (what `--high=0` gave); Safe the web's Safe. Picking one also sets the two below to its usual values. Leaving Safe takes full effect at the next launch, as on the web. |
| Full screen | off, on | also F11 and Alt+Enter |
| VSync | on, off | |
| Anti-aliasing | off, 2x, 4x | MSAA; the first thing to lower on a laptop chip |
| View distance | normal, far | 5 x 5 or 7 x 7 chunks of land; read when the land is next loaded |
| 3D detail | 100%, 80%, 60% | The land's size against the window's; menus stay sharp. For a slower graphics chip |
| Frame rate cap | none, 30, 60, 120, 144 | |

The screen is real buttons, so the mouse, the keyboard (arrows, Enter; left and right step a value) and a gamepad work
it. While it is open the scene under it is switched off (its HUD reads every tap wherever it lands); online and music
keep running. It also shows the build and has CHECK FOR UPDATES. `Quality.desk_set` and `Quality.set_high` (quality.gd)
are how the choices reach the game; both do nothing on the web.

## Keyboard alone (23 Dec)

On any page the arrows move a jade ring between what can be pressed, Enter, Space or E press it, Page Up and Page Down turn
pages, Escape closes (`world_hud_keys.gd`, on the web too). A new page needs its line in `desk_spots.gd`, which the gamepad
reads as well. In a conversation E, Space or Enter go on. In a duel the arrows are swipes, as in
the halls' puzzles (a cut, a parry, the finishing blow), A and D dodge, Space blocks and TAB faces the next foe (`hud.gd`).

## Gamepad (13 Dec, menus 23 Dec)

`game/scripts/desk_pad.gd`. The HUDs read keys and taps, so the pad is turned into those.

| | Walking (the land, the tower) | A raider or guard near | In a duel | On an open screen |
|---|---|---|---|---|
| Left stick | walk | walk | flick left or right: dodge | jump to the next thing that way |
| Right stick | turn the camera | turn the camera | flick: attack that way | move the pointer freely |
| A | jump (land), act (tower) | jump | block while held; begin, leave the result | press |
| B | dash | dash | ranged attack | close |
| X | act (talk, gather, plant, place) | act | attack | |
| Y | bag | arrow | super | |
| LB, RB | map, skills (RB casts the spell with a foe near or the bow drawn) | guard (held), heavy | dodge left, right | page back, on; the mouse wheel elsewhere |
| LT, RT | flask when hurt, or take a built piece down (LT); draw the bow (RT) | deflect, strike | potion, spell | |
| Stick clicks | journal (left), build (right; held with the right stick: the build wheel) | slam (left) | | |
| Start | the row of seals along the top; stops building or planting | same | pause | close |
| Select | settings | settings | settings | settings |
| D-pad | up clan, left moves, right the job, down puts a hint away | same | dodge left, right | jump to the next thing that way |

**Menus.** `desk_spots.gd` lists what can be pressed on the open screen, asked of the screen's own rectangles, and the
pointer (the mouse cursor, with a jade ring) jumps between those. It starts on the first when a screen is opened with the
pad. A new screen needs a line there, or a `spots()` of its own as the map has. Where there is nothing listed (the duel's
pause and result) the d-pad moves the pointer freely.

**Prompts.** `Look.key("E")` gives the name of the pad's button while the pad was the last thing used, and the key's
otherwise; `Look.keyed("Press {C}")` does it inside a line of text. The table is `PAD_KEYS` in `look.gd`. The names are an
Xbox pad's: a PlayStation pad works but reads A, B, X, Y.

**Checks.** No pad can be plugged into the build machine, so `desk_test.gd` sends pad events through the engine's input:
`--padtest` plays the opening, the settings and a duel; `--keytest` with `--start=act2 --start-fresh`
wins a group duel by the keys alone; `--menutest` with `--start=act2 --start-fresh --at=72,30,0` opens
every menu, asks that every point can be reached with the d-pad, founds a clan and uses its vault (`--shots=<folder>` saves
pictures with the points marked); `--menutest --start=raid --raid-in=3` checks the fight's buttons; `--lanterntest` the Lantern House (`docs/LANTERN_HOUSE.md`). Not checked: a real pad in a real
hand (stick dead zones, how fast the camera and the pointer go: `DEAD`, `TURN`, `FREE`, `AGAIN` at the top of the script).

## The icon and the installer (13 Dec)

- **Icon.** `tools/desktop/icon.png` and `icon.ico` are a corner of the loading splash (the 44 and the bonsai), made
  once by `python3 tools/desktop.py --make-icon` (needs Pillow; the build does not). The window's icon (task bar,
  Alt+Tab) is set at run time from `res://desk_icon.png`. The `.exe` file's icon is put in the file by `desktop.py`
  (`set_exe_icon`): the template's resource section is read, its icons replaced and the section written back in
  place; nothing else in the file moves, and the version block and the manifest are kept byte for byte (asserted on
  every build, and read back with `pefile` once). `--no-icon` leaves the template untouched. **Not seen on Windows
  yet**: there is no Windows machine or Wine here. If the `.exe` misbehaves on the owner's laptop, build with
  `--no-icon` and tell the thread. The file's properties still say "Godot Engine" (the version block is not edited).
- **Installer.** `tools/desktop/installer.nsi`, built by `--installer` with NSIS (`makensis`, which runs on Linux):
  `dist/BonsaiBadmen44-setup.exe`, 44 MB. Per user, so no administrator prompt: it installs into
  `%LOCALAPPDATA%\Programs\BonsaiBadmen44`, adds a Start-menu folder and a desktop shortcut, registers an uninstaller
  (Settings, Apps). Saves, settings and downloaded updates are in `%APPDATA%\Godot\app_userdata\BONSAI BADMEN 44` and
  are left alone by install and uninstall. It compiles here with no warnings; **it has not been run on Windows**.
  Neither the installer nor the `.exe` is signed, so SmartScreen will warn ("More info", "Run anyway") until the owner
  buys a certificate.

## High: the desktop build's own Full (11 Dec)

`game/scripts/quality.gd`, `DESK_FULL`: the values the "full" row takes when the game is not running in a browser.
It is not a third level. The QUALITY screen, the save and the web build still know only Full and Safe; `Quality.value()`
and `Quality.allows()` lay `DESK_FULL` over the row, and the desktop half of `Quality.apply()` sets what lives on the
viewport and the engine. Safe on the desktop is the web's Safe. The game argument `--high=0`
(`BonsaiBadmen44.exe -- --high=0`) gives the plain Full row, for a graphics chip that struggles and for comparing.

| Key | Full (web) | High | Why this value |
|---|---|---|---|
| `msaa` | off | 4x | The ink lines and thin trees are where the stair-steps show. The Compatibility renderer has MSAA but no FXAA or SMAA in 4.5, so MSAA is the only choice. |
| `atlas` | 1024 | 4096 | The engine's own desktop default; with the longer reach each shadow texel is still about half the web's size. |
| `shadow_soft` | Soft Low | Soft Medium | Takes the stair-steps off a shadow's edge. The cel look keeps the edge hard, so more blur buys nothing. |
| `shadow_far` | 32 m | 56 m | Trees across a clearing cast shadows. Still two splits: four would draw every caster four times. |
| `load_r` | 2 | 3 | The edge of the built land moves from 100 m to 140 m, where the fog already hides most of it. |

The camera's far plane (260 m, 520 m in the Cinderlight looks) and the fog were left alone: the built land now ends at
140 to 200 m from the hero, well inside the far plane and deeper in the same fog, so the edge shows less than before
with no change to the look. The sky's radiance map stays 256: in the cel look nothing reflects the sky, and a larger
one is re-baked every time the sky's colours move.

Cost, measured in four fixed views (the `--golden=` shots road-wide, terrain-graze, g3-greywood, g3-water; `--perflog`):
draw calls 119-200 on plain Full become 231-315 on High, triangles 57-139 thousand become 110-201 thousand. The
measurements were made on a software renderer, which says nothing about frame rate; on an integrated laptop chip the
likely cost is MSAA 4x at a large window; the settings screen's Anti-aliasing and Quality rows are the way out
(`--high=0` still works).

### The cel world on High (12 Dec)

On the web the figures carry the look's ink line and flat tones, and so does every prop a metre or more across (a hull
each, `Look._ink`); the land itself is a soft gradient with no line. On High, in the cel look only (`Look.high()`), two
things are added, both made in `mats.gd`:

- **The ink pass** (`INKSCREEN`, `Look._ink_pass`): one quad over the screen, drawn first among the see-through things,
  reads the depth buffer and inks each pixel where the depth breaks by more than 4.5% of the distance: ridges against
  the sky, shores, a hut against its hill, wall corners, things too small for a hull. It works on 1/z, which is straight
  across any flat surface on screen, so flat ground seen at a grazing angle draws nothing. The line is about two pixels
  at 720 lines (it widens with the window) and thins out between 60 and 200 m, where the fog has the land. It is in the
  land, the tower and the arenas. Cost: **one draw call** and a copy of the depth buffer. The props keep their hulls.
- **The banded ground** (`CELGROUND`, `Look.ground_high`): the ground's vertex colours snapped to flat bands 0.06 of
  brightness apart, with the band edges bent by a slow wave over the land so they do not follow the triangles. Roads,
  shores and the ash's mottling become shapes with an edge. Same mesh, same toon light, no extra draw.

Measured in the same four views: 244, 327, 241, 313 draws before; 245, 328, 242, 314 after. `--high=0`, Safe and the
other looks draw as before, and the web build is untouched (the pins did not move). The depth texture is the one
thing here the Compatibility renderer could have refused; it reads it, with MSAA 4x, on Mesa's software renderer.
Not yet seen on a real graphics chip: the owner's laptop is the test, and `--high=0` the way out.

Found on the way: the desktop build had been starting in **Safe** (no shadows, no ink line, bare ground). The engine
reports a touch screen on every desktop whose project turns mouse clicks into touches, as this one does, so
`Run._handheld()` and `Look.handheld()` answered "phone". Off the web they now ask `OS.has_feature("mobile")`. A player
who had picked a level on the QUALITY screen keeps it.

## The Steam switch (2 Jan 2027; off)

`python3 tools/desktop.py --steam` makes another pack, into `dist/steam/`. **Nobody has decided to use it**: it is there so that
the owner can look at the choices before making them. Without the flag nothing is different: the desktop pack was compared and
is the same bytes as before the switch existed, and no file under `game/` knows of it, so the web build cannot change.

`tools/steam.py` is the one place. It leaves files out of the finished list and changes single lines in others; if such a line
is no longer there the build stops and says which. One part can be had alone (`--steam=online,credits`).

| Part | What it does |
|---|---|
| `online` | No relay, no shared war or realm, no updater: nothing in the pack opens a connection. The Online seal is gone and the others close up; the boards say they are yours to beat. The clan, its raids and the title's War (bots) stay |
| `house` | No Lantern House: no button, L does nothing, its files are not there. The ledger stays, because a save is read with it. A hand left open by another desktop build on the same PC keeps its stake on hold until that build is opened again |
| `credits` | CREDITS AND LICENCES on the settings screen: who (names in `tools/desktop/steam_credits.json`, all empty, and an empty one is not shown), with what, every licence text, and the engine's own list of its parts |
| `figures` | The AI-made test figures and the slim test bodies are not in the pack; `--figures=mj` gives the usual figures |

Measured (bytes, and in gzip): figures 19,385,424 (6.13 MB), online 235,056 (77 KB), house 183,265 (63 KB). The pack goes from
142.5 to 122.7 MB, the download from 65.8 to 59.5 MB. The `figures` part can leave every build: only a `figures=mj|slim|heir`
asked for by hand reads those 17 files. In the web build they are not in any pack and no player fetches them, so there it would
free room in the repository and on the site, not in anybody's download.

`python3 tools/desktop_check.py --steam` plays that pack as it ships, in the release template, and fails on any connection.
Without `--steam` it does the same for the normal pack: **run it before a Windows build is handed out**, for the web checks cannot
see a clash with the desktop's own autoloads (on 2 Jan 2027 one had kept every dungeon hall from loading).

Still to decide besides the parts: whether War ("an early test") and the rows DEBUG, TEST START and JAMSHEED belong in a shop's version.

## Toward Steam (after the fee is paid, owner's yes)

1. Steamworks account, the $100 fee, tax and bank forms; the store page, capsule art (the Midjourney key art fits)
   and the AI-content disclosure. Valve reviews the build and the page (a few days each).
2. **GodotSteam** (MIT) for achievements, cloud saves and the overlay. It needs either the GodotSteam engine build in
   place of the stock template or the GDExtension plugin; the extension fits this repo's "no editor" build better.
   Steam Cloud can sync the `user://` save with no code (Auto-Cloud, configured on Steamworks).
3. Upload with SteamCMD / `steampipe` from the same zip; a branch for testers before the public one.
4. Controller support: a first pass is in (Gamepad, above). Steam Deck "verified" still wants button-to-button
   stepping in the game's own screens and button pictures.
5. The updater is turned off in the Steam pack (`--update-url=`): Steam does the updating.

## Next steps worth doing before any store

- Done 13 Dec: the settings screen, the gamepad's first pass, the updater, the icon and the installer (above). Each
  wants one look on the owner's Windows laptop.
- High is done on the Compatibility renderer (above). Still open: the owner's laptop should confirm the frame rate, and
  the Forward+ renderer (real soft shadows, SSAO, FXAA) is a separate, larger step that would change how the game looks.
- Code signing (Windows SmartScreen warns about unsigned downloads; signing costs money, so it waits for the owner).
