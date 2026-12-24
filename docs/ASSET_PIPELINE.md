# Asset pipeline (.glb to web build)

Proven with Godot 4.4.1 headless, on a generated test model (rig, animation, texture).

## Commands
```bash
tools/get_godot.sh /home/claude/godot          # once; or set GODOT=path
python3 tools/test_assets/make_test_glb.py      # writes assets_src/test/assettest.glb
python3 tools/import_assets.py                  # assets_src/** -> game/assets/*.import + game/.godot/imported/*
python3 tools/build.py
node tools/test_assets/shot.js out.png "--assettest=0.25"   # 0.75 for the other pose; no value = animates
```
Sources go in `assets_src/<path>` (git-ignored) and load as `res://assets/<path>`. Desktop-only ones go in `assets_src/desk/<path>` and load as `Run.desk("res://desk/<path>")` (in the add-on; first used by `game/desk/toff_models.gd`).

## What is committed / packed
- Commit: `game/assets/**/*.import`, `game/.godot/imported/<name>-<hash>.scn|.ctex`, the merged `game/.godot/uid_cache.bin`.
- Never in the pack or repo: the raw .glb/.png, `.md5`, `.godot/editor`, `*.gd.uid`.
- The runtime needs the `.import` of the glb AND of the texture the glb extracts (the scene references the texture by its source path; without that `.import` load fails with "No loader found"). Both `.import` files, the `.scn` and the `.ctex` total 8 KB.
- The test asset (`game/assets/test/`, `game/.godot/imported/assettest*`) is committed. To remove: delete those and `git checkout game/.godot/uid_cache.bin` (while no real assets exist).

## Why import runs in a copy
`import_assets.py` copies `game/` to a temp dir, imports there and copies back only the files above. A direct in-place import adds `.uid` files, `.godot/editor`, and rewrites `uid_cache.bin` with new script uids (different from the ones baked into the shipped scenes). The staged run avoids that; `project.godot` and `global_script_class_cache.cfg` came out unchanged. The existing sounds/font were not deleted even in place, but that is not guaranteed. The tool prints and aborts on Godot errors, except the harmless headless `texture_2d_get` one.
An untouched `game/` still packs to `game_d39387b973.wasm`.

## Texture settings
Godot imported the PNG lossless (`compress/mode=0`, `vram_texture=false`, mipmaps on), RGB8 in the running web build. No S3TC/ETC2/ASTC was produced, so it works anywhere WebGL2 does. Larger textures will want VRAM compression or Basis; that is unproven.
Animation `sway-loop` imports as `sway`, loop on (suffix sets looping).

## Renderer evidence (Chromium, 844x390 CSS, DPR 3)
- Console: `OpenGL ES 3.0 (WebGL 2.0 ...) - Compatibility`; `get_current_rendering_method()=gl_compatibility`, driver `opengl3`, while the project setting says `mobile`. The shipped web build runs Compatibility/WebGL2.
- `window_get_size()=(2532, 1170)` (device pixels), visible rect 1558x720, so `scaling_3d_scale=0.547` (640/1170).
- This is software WebGL, not Safari.

## Pitfalls
- `.glb` embedded images are extracted by the importer; ship their `.import`.

## Unproven
iPhone Safari behaviour, VRAM-compressed textures on web, big models, `.import` tweaks per asset, memory use.

## 2D art from Midjourney

Flat pictures (item icons, rarity frames, the title logo, the loading splash) need no Godot import: they ship as
plain WebP files and the game decodes them at run time. Nothing here needs the editor.

**The pieces.**

| Piece | What it does |
|---|---|
| `tools/art_prep.py` | A Midjourney PNG to a game-ready WebP (lossy, quality 85, alpha kept). Removes the flat white or grey ground, softens the edge over 1-2 px, trims, and fits the brief's size for the kind of id. Prints the bytes of each file |
| `game/art/<id>.webp` | Icons, frames and the logo. Packed by `tools/build.py` like every plain file under `game/` (nothing filters them) |
| `loading/<id>.webp` | The loading screen's splash and logo. Never packed: the page shows them before the pack loads. `tools/build.py` points `index.html` at them when they are there and at `index.png` when not, so a rebuild never loses the change and the page never asks for a missing file |
| `game/scripts/art.gd` (`const Art := preload(...)`) | `Art.tex(id, px)` reads `res://art/<id>.webp` with `FileAccess`, `Image.load_webp_from_buffer`, an `ImageTexture`, cached; null when the file is missing. `Art.icon(item)`, `Art.frame(item)`, `Art.draw_item(canvas, item, rect)` for item art; `Art.release(prefix)` forgets cached textures |
| `game/data/art.json` | Which icon and which rarity frame each item, material and the flask shows (`docs/CONTENT_DATA.md`) |

**Commands, one line per kind** (the id is the file name; `-I` because the picture is downloaded data):

```bash
python3 -I tools/art_prep.py /mnt/project-files/midjourney/picks/icon_iron_longsword.png      # icon: 256x256, subject in 224, 16 px margin -> game/art/
python3 -I tools/art_prep.py /mnt/project-files/midjourney/picks/frame_rare.png               # rarity frame: 256x256, centre cleared too -> game/art/
python3 -I tools/art_prep.py /mnt/project-files/midjourney/picks/ui_logo.png                  # logo: in proportion, at most 1024 wide -> game/art/ and loading/
python3 -I tools/art_prep.py /mnt/project-files/midjourney/picks/ui_splash.png                # splash: 1920x1080 opaque, cropped to 16:9, ground kept -> loading/
python3 -I tools/art_prep.py sheet /mnt/project-files/midjourney/picks/sheet_ores.png --grid 4x2 --ids copper_ore,iron_ore,ember_ore,oak_log,pine_log,ash_log,cinder,bone   # a sheet cut into icons ("-" skips a cell)
```

Then `python3 tools/content_lint.py` (it fails on a file in `game/art/` that no row names: a typo in an id),
`python3 tools/build.py`, `node tools/smoke.js`, and look at the screen. Commit the `.webp` files with the pack, and
add the asset's row to `docs/ASSETS.md` first (the Midjourney convention there). `--out DIR` writes somewhere else
instead, for trying a pick without touching the game.

**How the ground goes.** The ground colour is the median of the picture's outer two pixels. A flood fill from the
border (a frame's also from its centre) takes every pixel within `--tol` (default 38, the largest channel difference)
that connects to it; so white or bone that the ink outline encloses stays (a blade's shine, a page). Ground enclosed
by the subject (the hole of a ring) stays too, unless `--holes` is given; the logo has it on by default (the inside
of an A must clear). An outline with a gap lets the fill in: lower `--tol` or close the gap. Edge pixels fade by their
distance from the ground colour and have the ground taken out of their colour, so no white rim remains; colour is
bled into the clear pixels and kept (WebP `exact`) so filtering shows no halo. A 1024 px pick takes about a second.

**What the integration lane added (7 Dec 2026).** `--px N` (icons and frames are shipped at 128 px, the size
`Art.ICON_PX` decodes them at: a 256 px file is about 11 KB, a 128 px one about 4 KB), `--holes-min F` (enclosed
ground pieces of at least F of the picture also go: a ring's hole, not a highlight; `--holes` takes every near-white
pixel, the bone band of the Oath ring too), and the id `ui_title_backdrop` (cut like the logo, to `game/art/` only).
Sheets that are not an even grid were cut by object and frames with filled centres had their centres cleared by
the lane's own scripts (docs/ASSETS.md, the integration rows). Icons for items that are not in the game yet wait in
`tools/art_ready/` (not packed, not downloaded): move one into `game/art/` and add its art.json row when its item
arrives (the lint fails on a file in `game/art/` that no row names).

**The brush face.** `const Brush := preload("res://scripts/brush.gd")`, `Brush.font()`: "Badmen Brush" (a renamed
Latin subset of Shojumaru, OFL), read from `res://fonts/badmen_brush.ttf` at run time into a `FontFile` (no import);
never null (Cinzel, then the engine's face, without the file). For big lettering only: each size drawn is its own set
of glyph textures. `Brush.release()` lets it go (the land HUD does when play begins).

**Where the art shows, and what is there without it.** Every slot draws exactly what it drew before when its file
is missing (so the `pin` scenarios cannot see this work); art can arrive one file at a time.

| Slot | Code | With art |
|---|---|---|
| Gear and the smith's cards (`bag`, `shop`, supplies' flask) | `world_hud_gear.gd` `draw`, `_card_icon` | The rarity frame and icon, 80 px, at the card's left; the status (price, EQUIP, EQUIPPED, SELL) on a band across the icon's foot, so the name and description keep their size beside it |
| Crafting rows | `world_hud_craft.gd` `draw`, `_row_icon`, `_made_by` | What the recipe makes (item, material or flask; tools have no icon), 64 px at the left |
| The trader's sell list | same | The material's icon, 64 px |
| Loot after a won duel | `hud.gd` `_draw_result`, `_drop_icons` | The drops' icons, 52 px, after the loot line (drops are held by name, so the material is found by its name) |
| Title | `world_hud_explore.gd` `draw_title`, `look_ui.gd` `title`, `name_card` | `ui_title_backdrop` (bone paper strip, red stroke, bonsai) across the top with BONSAI BADMEN 44 drawn on it in the brush face (`brush.gd`); without the file the words stand alone in bone with an ink edge. Decoded at 1024 px, 768 at Safe; released when play begins. The cel look (the default) does not load it: the words are painted on the view. (`ui_logo` is not used: its lettering is gibberish) |
| Loading screen | `index.html`, `tools/build.py` `splash_html` | `loading/ui_splash.webp` in place of `index.png` (the name and LOADING are baked into it by `tools/make_splash.py`), `loading/ui_logo.webp` over it if one is ever made |

**Memory.** Icons and frames are decoded at 128 px (`Art.ICON_PX`: 64 KB of texture each, the HUD draws them at 52-80
px of a 1280x720 canvas) and the logo at 768 px (about 1 MB of texture for a 768x318 logo). The land HUD releases icons and
frames whenever its screen changes or closes, and the logo once play begins; the duel HUD releases them when it
leaves the tree. A screen of the smith holds at most nine icons and four frames: under 1 MB. The pack grows by the
files themselves: about 3-6 KB an icon, 2-3 KB a frame, about 50 KB a logo; the splash (about 15-200 KB, depending
on the picture) is downloaded once by the page and counts in `check.js budget`'s "every file" total.

Measured (`BUDGET_PRINT=1 node tools/check.js budget`, one run without art and one with the stand-ins: 23 files in
`game/art/`, a 1024x424 logo, a 13 KB splash): the pack 4.60 to 4.69 MB in gzip, every file 13.63 to 13.79 MB (limit
13.95: **a real painted splash of 200 KB or more will pass the total's limit**, so the limit or the splash's quality
must be decided when it arrives). At the title and in Hearthvale malloc in use fell 4.1 MB and video memory 2.8 to
4.0 MB with the logo, at Full and at Safe: the word ASHGRAVE is no longer set in Cinzel at about 110 px, whose glyphs
are rasterized into their own textures (the logo's 1 MB is inside that figure). The tower's stops did not move.

**Proven** (stand-in art drawn in Python, never committed): `FileAccess` on a non-imported file in the pack and
`Image.load_webp_from_buffer` both work in the shipped web build (Godot 4.5.2 web template, headless Chromium): the
logo, icons, frames and loot icons above were drawn from such files. Not proven: a real iPhone, and real Midjourney
picks (soft grounds, film grain, outlines with gaps may need `--tol`).

**Known limits.** The brief's logo is black ink lettering; the title screen is dark, so a black logo reads poorly on
it without a light edge in the picture itself. The hunter's bow shows as a crossbow while the rigged hero is in use
(`Craft.label`), so its icon should be drawn to match the game's name.
