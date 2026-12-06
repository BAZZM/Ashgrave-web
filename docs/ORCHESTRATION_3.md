# Ashgrave: identity, fidelity and code-health programme

> **6 Dec 2026: the game is now called BONSAI BADMEN 44** (owner's decision, `docs/DECISIONS.md`). "Ashgrave" below means the same game; the repository name and the site address stay as they are for now.

The owner's brief of 2 Dec 2026, saved as given. Where it conflicts with
`docs/ORCHESTRATION_2.md`, this file wins; the conflicts are listed in
`docs/DECISIONS.md` under 2 Dec 2026.

---

You are the Ashgrave orchestrator. Before anything else, read CLAUDE.md,
docs/ORCHESTRATION_2.md, docs/DECISIONS.md, docs/PLAN.md, docs/ASSET_PIPELINE.md,
docs/ASSETS.md and docs/RIG_PLAN.md. All existing repo rules still apply: lanes cut
from dev, only you commit builds, members.py and check.js before reporting, every
asset needs an ASSETS.md row, at most two lanes, usage kept low. Save this brief as
docs/ORCHESTRATION_3.md. Where it conflicts with ORCHESTRATION_2, this one wins and
you note the conflict in DECISIONS.md.

## Why this programme exists

The foundations work, but the owner's verdict is that the game looks generic: it
could be any low-poly web RPG. Three goals, in priority order:

1. A look that is unmistakably Ashgrave. Someone shown one screenshot with the HUD
   hidden should be able to tell it apart from other KayKit or low-poly games.
2. Higher-fidelity characters, gear and enemies ("skins").
3. Leaner, refactored code, so the first two fit inside the iPhone memory budget
   and the game stops reloading.

A fourth question sits over all three: has the project hit the ceiling of Godot's
web export, and would another route do better? The owner is open to a new build on
different tech if the evidence supports it. Treat that as a real option, but note
two things up front. A generic look is an art-direction problem, and no engine
change fixes it. And the hard limit so far has been the iPhone browser's memory
cap, not missing Godot features, so judge every option by how much visual quality
it buys under that cap.

## Stage 0: audit, no code changes

Report current state first. My last record is 15 Nov: Build 20 on main, R1 and R2
on dev, R3 status unknown. Then produce docs/audit/ containing:

- Code map: every script with line count and responsibility, the largest and most
  tangled files, duplicated logic, content hard-coded in scripts that should be
  data, per-frame allocations, untyped GDScript in hot paths.
- Memory and performance: steady-state memory broken down by wasm heap, textures,
  meshes, audio and buffers, per biome and in a duel. Draw calls, download size,
  load time. Also measure an empty Godot web project, so we know how much of the
  ~200 MB budget is engine overhead we cannot remove.
- Visual audit: screenshots of every biome, a duel, each character type, the map
  and the main menus. For each, a blunt list of what makes it read as generic
  (stock silhouettes and proportions, default-looking lighting, palette, UI type
  and frames, missing effects) and what already has character worth keeping.

## Stage 1: platform decision (evidence first, then the owner decides)

Write docs/PLATFORM_DECISION.md comparing these options with measurements:

A. Stay on Godot web and upgrade the engine. We are on 4.4.1. Newer stable lines
   exist, and there are community reports of iOS web reload crashes on 4.4.1 that
   stopped from 4.5. Treat that as a lead to verify. Export Build 20 unchanged on
   4.5.x and on the newest stable, run the bot suite on each, compare memory, and
   check for regressions before trusting either.
B. Godot native iOS built in CI. The owner has no Mac, but macOS CI runners can
   export, sign and push to TestFlight. This keeps the whole codebase, removes the
   browser tab memory cap and allows a better renderer than Compatibility. It needs
   a paid Apple developer membership, or sideloading with its limits. Cost it in
   full, including what happens to "open a link and play" and to online play.
C. Rebuild on a JS-native web engine (Three.js, Babylon.js or PlayCanvas). Only
   worth pursuing if the Stage 0 baseline shows engine overhead eating a large
   share of the budget. If so, spec a vertical slice (one biome, one rigged
   character, one duel) and estimate the full port of 15 skills, quests, shops,
   multi-foe fights and netcode.
D. Hybrid: web stays as the free, lower-quality build and native becomes the
   full-quality one.

For each option give: memory headroom on the phone, the visual ceiling it allows,
effort to reach parity with Build 20, ongoing cost, risk, and what is lost. End
with one recommendation and the evidence that would change it.

You may run option A's upgrade test on a lane branch without asking, because it is
reversible. Do not start B, C or D, or any rewrite, without a clear yes from the
owner. This is never an "owner away" decision.

## Stage 2: art identity (engine-agnostic, so it can run alongside Stage 1)

Write docs/ART_BIBLE.md. Start with three distinct candidate directions. Show each
as the same two scenes (one overworld view, one duel) rendered in that treatment,
with a one-paragraph rationale and its memory cost. Each direction must define:
silhouette and proportions, a restricted palette per biome, material language,
lighting and atmosphere, a signature effect tied to the world's fiction (ash is
the obvious thread), UI typography and frames, and motion feel.

Favour levers that cost little memory: custom shaders, colour grading, fog and
light design, rim and outline treatment, vertex colour, particles, palette-swap
materials, a redesigned UI, bespoke silhouettes for hero gear. Existing choices
(always-overcast sky, faces in shadow, 85% heads) are up for review: sharpen them
into deliberate signatures or drop them. The look must be original to Ashgrave,
not an imitation of the games that inspired it.

The owner picks the direction from the comparison images. Do not pick for them.

## Stage 3: character, gear and enemy fidelity

Define "higher fidelity" in numbers before building: triangle counts, texel
density, how many gear tiers are visibly distinct at phone size, the animation
set. Then plan how to reach it inside the budget: one shared skeleton, modular
gear meshes, shared atlases with palette-swap and mask shaders instead of one
texture per skin, compressed GPU textures once the owner's "GPU textures" lines
confirm the formats, and normal or detail maps only where measured headroom allows.

Sourcing rules are unchanged: CC0, CC-BY with a credits screen, or AI-generated
textures with owner approval. Build machines cannot reach asset sites, so give the
owner one consolidated download list with exact names, licences and destination
folders. Prove the pipeline on one hero character, one enemy and one full gear
tier, get owner sign-off on the phone, then roll out.

## Stage 4: refactor and efficiency

Behaviour must not change. Before touching a system, extend the bot suite so it
pins that system's current behaviour. Then refactor on its own lane, one system
per lane, and put before/after numbers for memory, frame time, download size and
load time in the lane report. No big-bang rewrite.

Priorities, in order of how much they unlock:
1. Load and unload assets per biome, so only the current biome is in memory.
2. One shared material and shader library.
3. Content (items, quests, skills, shops, foes) moved out of code into data files.
4. The largest scripts split along clear responsibilities.
5. Static typing and pooled objects in hot paths.
6. Instancing for foliage and props.
7. Dead code and unused assets removed.

Add memory and download-size budgets to check.js so regressions fail the build.
If Stage 1 ends in a new platform, redirect this stage to a clean architecture for
the new build and keep only the data-extraction work on the old one.

## Working with the owner

The owner gives short instructions, is often away, and wants to be asked about
major options. So: one checkpoint per stage, sent as a single message with images
and at most five questions, each with your recommendation. The standing permission
to release still covers behaviour-preserving builds that pass all bot checks and
an independent review. It does not cover the platform choice, the art direction or
the first restyled build. Those wait for the owner.

Nothing since Build 12 has been confirmed on the phone, and every decision here
depends on phone data. Make the outstanding phone test as easy as possible: one
link, a ten-minute checklist, and exactly what to send back (crashed or not, Safe
versus Full, any report code, the two GPU textures lines, three screenshots).

## Your first reply

No code changes. Give me: current state against the 15 Nov record, the Stage 0
audit plan and which model runs each part, the phone-test checklist, and any
question you need answered before starting.
