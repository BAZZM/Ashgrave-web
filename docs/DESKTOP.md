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
| Quality tier | phone/desktop test in the page | Full unless the machine has a touch screen (`Run._handheld`) |
| Glow | off | on (world.gd, overworld_sky.gd already did this off the web) |
| Rename | browser prompt | the system's text dialog (Windows, macOS); a random name elsewhere |
| Online | MQTT over WebSocket to the public relays | the same, so desktop and web players share one world |

`project.godot` is changed only inside the desktop pack (`DESKTOP_SETTINGS` in `tools/desktop.py`): the renderer and
a maximized window. The flags the page reads from its URL (`?look=`, `?figures=`, ...) have no desktop form yet;
`?figures=mj` reads `models/` from beside the game there and is not packed.

Checked 11 Dec on the Linux build under Xvfb (Mesa llvmpipe, the Compatibility renderer): the title, a duel
(`--autoplay=x --wild=thrall`: won) and gathering (`--autoplay=gather`) run with no script errors.
11 Dec: the owner ran the Windows zip on their laptop: it runs, and "looks so much better" than the web build.

## Toward Steam (after the fee is paid, owner's yes)

1. Steamworks account, the $100 fee, tax and bank forms; the store page, capsule art (the Midjourney key art fits)
   and the AI-content disclosure. Valve reviews the build and the page (a few days each).
2. **GodotSteam** (MIT) for achievements, cloud saves and the overlay. It needs either the GodotSteam engine build in
   place of the stock template or the GDExtension plugin; the extension fits this repo's "no editor" build better.
   Steam Cloud can sync the `user://` save with no code (Auto-Cloud, configured on Steamworks).
3. Upload with SteamCMD / `steampipe` from the same zip; a branch for testers before the public one.
4. Controller support (Steam Deck): the HUDs take mouse, keyboard and touch today; a gamepad pass is its own job.

## Next steps worth doing before any store

- A desktop settings screen (fullscreen toggle, window size, the quality level) and F11 for fullscreen.
- Desktop-only quality above Full: the Forward+ renderer, shadows and higher draw distance, only once the Compatibility
  build is proven on the owner's machine.
- An icon for the .exe (rcedit) and code signing (Windows SmartScreen warns about unsigned downloads; signing costs
  money, so it waits for the owner).
