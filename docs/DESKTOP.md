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
```

No Godot editor is used. The zip is the stock Godot 4.5.2 **release export template** for the platform (Godot's own
build of the engine, read out of the official templates archive by range requests and cached in
`~/.cache/bonsai-desktop/`) renamed `BonsaiBadmen44.exe`, next to `BonsaiBadmen44.pck`, which `build.py`'s packer
writes. A Godot template runs the pack that shares its name. Windows zip about 45 MB; pack about 12 MB.

The GitHub workflow `.github/workflows/desktop.yml` does the same on demand (Actions, "Desktop build", Run
workflow) and keeps the zips as a download on the run. Pushing a tag `desktop-v*` also makes a GitHub Release with
them. Nothing in it touches the web build or `main`'s site.

## How the desktop build differs from the web

| | Web | Desktop |
|---|---|---|
| Pack | core pack, desktop add-on fetched on Full outside the cel look | one pack with both |
| Music, ambience | `<audio>` in the page (music.gd's JS) | AudioStreamPlayers (`music_desk.gd`), beds packed at `res://audio/` |
| Painted skies, cutscene pictures | fetched from `art/` at the site root | packed at `res://art/` (look.gd and cutscene.gd already read the pack off the web) |
| Renderer | Compatibility (WebGL 2) | Compatibility (OpenGL 3.3, or Direct3D 11 through ANGLE on Windows) |
| Saves | localStorage | `user://` file (`Run.SAVE_PATH`; already in run.gd) |
| Audio settings | localStorage `ashgrave_audio` | `user://audio.json` |
| Quality tier | phone/desktop test in the page | always Full to start with, and Full there is **High** (below) |
| Anti-aliasing, 3D scale | none; the 3D scale follows the screen | MSAA 4x at full scale |
| Sun shadows on the land | 1024 map, 32 m | 4096 map, softer edge, 56 m |
| Land built around the hero | 5 x 5 chunks (200 m across) | 7 x 7 (280 m) |
| Full screen | the browser's | F11 or Alt+Enter (`desk.gd`), remembered in `user://window.json` |
| Glow | off | on (world.gd, overworld_sky.gd already did this off the web) |
| Rename | browser prompt | the system's text dialog (Windows, macOS); a random name elsewhere |
| Online | MQTT over WebSocket to the public relays | the same, so desktop and web players share one world |

`project.godot` is changed only inside the desktop pack (`DESKTOP_SETTINGS` in `tools/desktop.py`): the renderer,
a maximized window and the `Desk` autoload (`game/scripts/desk.gd`, the full-screen keys). The flags the page reads from its URL (`?look=`, `?figures=`, ...) have no desktop form yet;
`?figures=mj` reads `models/` from beside the game there and is not packed.

Checked 11 Dec on the Linux build under Xvfb (Mesa llvmpipe, the Compatibility renderer): the title, a duel
(`--autoplay=x --wild=thrall`: won) and gathering (`--autoplay=gather`) run with no script errors; the same again with High,
and F11 and Alt+Enter with synthetic key presses.
11 Dec: the owner ran the Windows zip on their laptop: it runs, and "looks so much better" than the web build.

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
likely cost is MSAA 4x at a large window, and `--high=0` is the way out until there is a settings screen.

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

## Toward Steam (after the fee is paid, owner's yes)

1. Steamworks account, the $100 fee, tax and bank forms; the store page, capsule art (the Midjourney key art fits)
   and the AI-content disclosure. Valve reviews the build and the page (a few days each).
2. **GodotSteam** (MIT) for achievements, cloud saves and the overlay. It needs either the GodotSteam engine build in
   place of the stock template or the GDExtension plugin; the extension fits this repo's "no editor" build better.
   Steam Cloud can sync the `user://` save with no code (Auto-Cloud, configured on Steamworks).
3. Upload with SteamCMD / `steampipe` from the same zip; a branch for testers before the public one.
4. Controller support (Steam Deck): the HUDs take mouse, keyboard and touch today; a gamepad pass is its own job.

## Next steps worth doing before any store

- A desktop settings screen (window size, the quality level, a switch for High in place of `--high=0`). F11 and
  Alt+Enter for full screen are done.
- High is done on the Compatibility renderer (above). Still open: the owner's laptop should confirm the frame rate, and
  the Forward+ renderer (real soft shadows, SSAO, FXAA) is a separate, larger step that would change how the game looks.
- An icon for the .exe (rcedit) and code signing (Windows SmartScreen warns about unsigned downloads; signing costs
  money, so it waits for the owner).
