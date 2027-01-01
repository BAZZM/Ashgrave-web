# Playtest 11, P00: what fills the phone tier's video memory

**Root cause of the Tower figure: isolated.** Every WebGL buffer and texture was counted at the stop (`BUDGET_GL=1`). Seven copies
of the engine's 2D buffer (0.55 MB each, 3.9 MB) were alive at every stop where three to five are needed. They were made in the first two
frames and never freed. How many are made depends on how the graphics chip keeps up, so Astra's 17.3 to 17.8 fits one or two more; that
part is inferred from the engine's source, not measured on that machine. Explained in `docs/PERF_BUDGET.md`, "The engine's 2D buffers".

| Tower, MB | before | after |
|---|---|---|
| The screen itself (colour and depth, 1266x585) | 5.65 | 5.65 |
| The engine's 2D buffers | 3.9 (7) | 2.8 (5) |
| Hero, foes, hall, everything in the scene | 3.6 | 3.6 |
| Sky's light map (unused in the cel look) | 0.67 | 0.67 |
| Letters (two sizes) | 0.25 | 0.25 |
| Kept, not in the scene: gear, HUD shapes, outfits, body | 1.2 | 0.4 |
| Rest (atlas, small textures and buffers; the remainder) | 1.3 | 1.3 |
| **Total** | **16.56** | **14.67** |

(Part of "kept" is in use: the HUD draws its shapes.)

## Changed

- `perf.gd`: on the web nothing is drawn for the first four frames, nor for four after the first drawn one, so the ring of 2D buffers starts at three.
- `world.gd`, `rig_visual.gd`: a phone's tower lets go of the land's unworn gear meshes (0.69 MB) and HUD shapes (0.19 MB).
- `soak_bot.gd`: the dump lists each stop's canvases. Route and readings unchanged.

No limit, stop, pin or measuring code was touched, and nothing drawn was removed.

## Phone budget (two runs before / two after; limit)

| stop | video MB | limit | malloc MB | limit | draws | limit |
|---|---|---|---|---|---|---|
| title | 17.63 17.59 / 15.65 15.56 | 27 | 44.6 44.6 / 44.6 44.9 | 77 | 122 122 / 123 123 | 230 |
| village | 20.43 19.16 / 17.57 17.67 | 23.5 | 48.6 46.3 / 46.4 46.0 | 72 | 230 227 / 227 226 | 300 |
| meadow | 19.72 19.72 / 18.13 18.12 | 24.5 | 48.7 48.5 / 48.6 48.3 | 71 | 152 158 / 159 152 | 200 |
| forest | 16.63 16.63 / 15.03 15.01 | 20 | 45.5 45.4 / 45.4 45.1 | 68 | 158 157 / 158 153 | 180 |
| marsh | 17.31 17.32 / 15.30 15.72 | 20 | 47.0 46.9 / 46.3 46.7 | 70 | 156 158 / 151 159 | 220 |
| **quarry** | **18.75 18.80 / 17.88 17.93** | 20 | 53.3 53.6 / 53.4 52.5 | 73 | 166 169 / 169 163 | 230 |
| ruins | 17.58 17.67 / 16.71 16.33 | 25.5 | 51.7 51.6 / 51.5 51.3 | 76 | 135 137 / 136 136 | 165 |
| ashlands | 16.75 16.93 / 15.82 15.68 | 25 | 49.6 49.8 / 49.6 49.3 | 74 | 136 139 / 139 139 | 155 |
| duel-solo | 19.58 19.63 / 18.61 18.52 | 25 | 59.4 59.6 / 59.4 59.0 | 78 | 161 163 / 160 163 | 320 |
| **tower** | **16.56 16.56 / 14.67 14.67** | 17 | 53.4 53.6 / 53.2 52.9 | 69 | 157 157 / 157 157 | 210 |
| duel-pack | 18.22 18.22 / 16.27 16.33 | 21 | 56.8 57.1 / 56.8 56.3 | 73 | 229 186 / 195 217 | 250 |
| howarth | 20.59 21.80 / 19.80 19.62 | 22.5 | 55.7 57.6 / 55.7 55.4 | 59 | 145 145 / 145 145 | 190 |
| hawton | 25.79 25.93 / 25.07 25.35 | 28 | 64.9 65.0 / 64.8 64.6 | 68 | 278 277 / 276 278 | 360 |
| toffley | 21.80 21.55 / 20.74 20.96 | 25.5 | 59.4 59.5 / 59.4 59.3 | 62 | 160 160 / 160 159 | 290 |
| saltcote | 23.05 23.16 / 22.93 22.71 | 26.5 | 62.9 62.9 / **63.5 63.1** | 64 | 171 171 / 171 172 | 330 |

The quarry's other large holders: letters 1.4 MB (seven sizes; 0.5 of it the region name's one size), figures about 3 MB, ground and rocks about 1 MB.

## The new north gate

Under 1 KB of video memory, and at most one draw call at the title and village stops (a build with and one without it). Nothing at the quarry or the tower.

## Checks

- Phone budget twice and desktop budget once: pass. `quality`, `rig`, `rig-cycle`, `duel-win`, `pin-figures`, smoke: pass.
- `pin-scenes` fails; its output is line for line the same with and without this change (the gate).
- Tower pictures before and after match (`tower_before_left_after_right.png`).

## Still open

- **Saltcote's malloc is thin**: 62.9 to 63.5 of 64, and 64.2 (over) in one run before this change with the WebGL counter on. Not looked into.
- The ring can still grow if a chip falls behind in play. Not seen in six runs, one of them on a loaded machine; no real phone was tried.
- The pack duel at the tower stop is fought with a wall or block filling the view and no fighter to be seen, before and after this change. Worth a look.
- Next savings, neither visible: take the travel fade's and the Lantern door's empty layers out of the tree (about 1.1 MB at land stops and the tower; files outside this lane);
  the sky's light map at 32 in the cel look (0.66 MB; the `quality` check would have to allow it).

Evidence: `/mnt/project-files/playtest-11/mem/`.
