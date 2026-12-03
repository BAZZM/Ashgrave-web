# Stage 0 audit (2–3 Dec 2026)

The audit asked for by `docs/ORCHESTRATION_3.md`. It measured Build 20 plus the
sword-trail fix (`dev`, pack `game_23d1a2c7cf.wasm`). No game code was changed by
any of it.

| File | What it is |
|---|---|
| `CODE.md` | Code map: every script, the largest and most tangled, duplication, content in code, per-frame work, typing. Counted from the source, nothing run. |
| `MEMORY.md` | Memory by category at every region and in duels, drawing cost, download and load, the empty-engine baseline, and the "terrain frame" stutter diagnosis. |
| `SHOTS.md`, `shots/` | 91 screenshots: regions, tower, duels, hero gear, foes, menus, Safe against Full, and the two desktop sizes. How each was taken and what could not be. |
| `VISUAL.md` | The critique of those pictures: what reads as generic, what is worth keeping, what is broken. |
| `owner/` | The owner's own desktop screenshots and readouts (real GPU). |
| `*.csv` | The data behind `CODE.md` and `MEMORY.md`. |

Tools that made it are in `tools/audit/` (`code_metrics.py`, `audit.js` for
pictures, `memory_matrix.js`, `floor.js`, `load_split.js`, `stutter.js`,
`pack_report.js`).

## The findings in one screen

**Look.** With the HUD hidden no picture says "Ashgrave". Causes in order: every
character is the same recoloured mannequin knight; the sky and light are a
default (one flat grey, colourless light, empty air); the world is first-draft
shapes; the menus are the stock dark-fantasy kit. Worth keeping: the Ashlands,
the tower as a ghost in the fog, the floor-5 boss silhouette, warm firelight on
the ground. The planned KayKit rig reads as KayKit.

**Memory.** About 100 MB at full screen on Full quality (heap 58 MB in use and
80 MB held, textures 30 MB, meshes 3 MB, music 8 MB), nearly the same in every
region. The phone profile is about the same. The empty engine is 16 MB of the
heap and, at 1080p, about 20 MB of the textures: the rest is the game's. Artwork
is a small part: most texture memory is screen-sized drawing surfaces.

**Drawing.** 370 to 620 draw calls on land. Shadows are a third to a half of all
drawing. Safe quality halves draw calls but saves only about 3 MB.

**Download.** 45.7 MB raw, 9 to 12 MB compressed, of which the engine is 41.7 MB
and cached between builds. An update costs players about 3 MB.

**Stutter.** The 143–276 ms hitches are a "build all 25 terrain chunks in one
frame" call at land load, fast-travel arrival and respawn, plus first-time costs
(first map open about 150 ms, first shop and crafting about 100–130 ms). Running
across chunk borders is smooth. The on-screen readout never ages its marks, so
one hitch looks like a recurring one.

**Code.** 54 scripts, about 22,000 lines. A quarter is test tooling shipped to
players. Each figure is about 50 mesh pieces and 20 unshared materials. Almost
nothing is unloaded, and there is little per-region to unload. Typing is already
done.

## What this changes in the brief's assumptions

- The brief judged every option by the iPhone memory cap. The owner now plays on
  desktop, where that cap does not apply. Measured memory is about 100 MB of
  data plus the 44 MB engine program, against the ~200 MB the brief used for the
  phone (what the browser adds on top was not measurable here). On desktop,
  memory is not the limit on the look.
- The engine is not the limit either: its floor is small next to what the game
  itself allocates, and the stutter is the game's own code.
- Stage 4's first priority (load and unload per biome) has almost nothing to
  unload. The larger wins are the build-all call, first-use costs, figures and
  shadows.

## Not settled here

Real GPU frame times and memory, shader-compile stalls on a real driver, whether
the host compresses the download, night and dusk pictures, hit and stun effect
frames, and anything on a phone.
