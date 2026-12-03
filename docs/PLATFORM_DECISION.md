# Platform decision (Stage 1)

3 Dec 2026. Evidence from `docs/audit/PERF.md` (Stage 0 memory and performance), `docs/audit/ENGINE_UPGRADE.md`
(option A tested), `docs/audit/VISUAL_B1.md` and `docs/art/DIRECTIONS.md` (what the look needs). All measurements come from
headless Chromium with software WebGL on a machine with no GPU; no phone and no Safari were available (phone testing is
off, DECISIONS 3 Dec), so every phone figure below is an estimate and says so.

**The owner decides.** This file recommends; nothing beyond option A's reversible test has been started.

## What changed since the brief was written

The brief judged every option by "visual quality under the iPhone browser's memory cap". On 3 Dec the owner made
desktop the main way to play and kept the phone as a lower-quality mode that must still load and play. So the
budget that binds the look is now the desktop browser's, which is far from any limit (about 500 MB for the whole tab
at 817x645, 550-650 MB at 1920x1080, normal for a WebGL game), and the phone only has to fit Safe quality.

## The evidence in five lines

1. **The engine is most of the bill, the game is a modest share.** An empty Godot 4.4.1 web project already costs
   175-210 MB of ordinary memory above a blank tab and 9.2 of the 12.3 MB gzip download. Ashgrave adds 40-100 MB of
   ordinary memory and about 110 MB of graphics memory, most of it window-sized render targets, not art.
2. **The game runs unchanged on Godot 4.5.2 and 4.7.2.** Same pack, no editor, same bot results, same Golden Shots.
3. **A WebKit audio leak in 4.4.1 is fixed from 4.5** (one WebAudio node per sound played, never freed: 149 nodes for
   155 sounds on 4.4.1, 10 on 4.5.2). It grows during play, which matches "reloads after a while" on the iPhone. That
   it is the cause is a strong lead, not a result, until a phone runs the new build.
4. **The three art directions cost almost no memory** (+0.3 MB video for A and C, -3 MB for B) and add 25-118% draw
   calls. None of them needs anything WebGL 2 lacks. The look problem is art direction, not engine features.
5. **Biomes cost about the same**, so per-biome loading has little to unload until biome-specific art exists.

## The options

| | A. Godot web, upgraded | B. Godot native iOS (CI) | C. JS-native web engine | D. Hybrid: web free + native full |
|---|---|---|---|---|
| **Memory headroom, phone** | Same as now minus the audio leak. Steady state estimated within an iPhone tab's budget at Safe, without a large margin | Large: an app gets well over a Safari tab's budget and no browser overhead | Better: the engine's 175-210 MB fixed cost drops to a few MB of JS; the game's own share remains | Web as A, app as B |
| **Memory headroom, desktop** | Ample (500-650 MB tab, no practical cap) | n/a (iOS only) | Ample | As A |
| **Visual ceiling** | WebGL 2 (Compatibility renderer): custom shaders, fog, grading, outlines, particles, skinned characters. Enough for all three directions | Mobile/Forward+ renderer: better lighting and post effects, but only on iPhone | WebGL 2, WebGPU later (Three.js, Babylon). Same practical ceiling as A today | Two looks to maintain |
| **Effort to reach Build 20 parity** | About an hour plus the full checks and a review (engine files swap; the pack is unchanged) | 1-2 weeks: export preset, signing, CI workflow, touch and safe-area fixes, store paperwork | Months: about 17,000 lines of game code (22,000 with tooling) rewritten, plus the 24-scenario bot suite and the code-built meshes and UI. Vertical slice (one biome, one character, one duel) alone about 3-5 weeks | A + B |
| **Ongoing cost** | None (GitHub Pages, public relays) | Apple Developer Program $99/year; macOS CI is free on this public repository; every update goes through TestFlight or App Review | Hosting unchanged; two codebases during the port | $99/year, two release paths, two test passes |
| **Risk** | Low: reversible, measured. Newer engines use slightly more memory (+4-8 MB heap in use) and need Safari 16.4+ (WebAssembly SIMD) | Apple review; TestFlight builds expire after 90 days; no Mac to debug on device | High: a rewrite that stops all visible progress for months; netcode and saves must stay compatible with players on the old build | Highest total work |
| **What is lost** | Phones older than Safari 16.4 (iOS 16.4, March 2023) | "Open a link and play" on iPhone: players install via TestFlight or the App Store; desktop needs the web build anyway | Months of work on things players already have | Focus |

Online play works the same in every option (MQTT relays over WebSocket), and a native build can share the world
with web players as long as the message format in `online.gd` stays compatible.

### Option C, only if the owner wants it costed further

The brief said C is only worth pursuing if engine overhead eats a large share of the budget. It does on the phone
(most of the ordinary memory is engine), but the phone is now the secondary target and the desktop has room to
spare. If the owner wants it anyway, the vertical slice spec would be: Three.js, one land biome with the terrain
chunk streamer and the ground shader, the hero as one rigged glTF with the shared skeleton, one solo duel with the
directional parry rules from `docs/COMBAT_RULES.md`, the relay client, and the same bot-check harness. Its measured
memory would settle whether the full port is worth months.

## Recommendation

**A: upgrade to Godot 4.5.2 now, as a behaviour-preserving build, and stay on Godot web.** It is the only option
that costs an hour instead of weeks, it removes the one measured leak that could explain the iPhone reloads, and it
leaves the full budget for the art direction, which is where the real problem is. 4.5.2 rather than 4.7.2: both run
the game identically here, 4.5.2 is the smaller step and the one the iOS fix was verified against; 4.7.2 can follow
once the art work settles.

Beyond the upgrade, the cheapest memory wins are in the game's own settings (`PERF.md` section 5): render 3D at a
fixed internal resolution on large screens (10-25 MB), find the Old Ruins' extra render targets (3-12 MB), a shorter
or mono ambience loop (2-4 MB).

**What would change this recommendation:**

- The phone still reloads on 4.5.2 at Safe quality, and the owner wants the phone to stay first-class: then D (add a
  native iOS build) becomes worth its cost.
- The owner wants lighting effects the Compatibility renderer cannot draw, on desktop: then the question is Godot's
  desktop-native export or waiting for Godot's WebGPU work, not a different engine.
- A JS-engine vertical slice, if ever built, shows the whole game fitting in well under half the memory on a phone:
  only then is C worth months.
