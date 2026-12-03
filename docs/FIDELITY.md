# Character, gear and enemy fidelity (Stage 3 plan)

Lane C1, 3 Dec 2026. Plan only: nothing under `game/` or `tools/` changed, no browser was run, no asset was downloaded.
Sources: `docs/audit/PERF.md` (measured headroom), `docs/audit/VISUAL.md`, `docs/audit/CODE.md` (finding 1),
`docs/art/DIRECTIONS.md`, `docs/PLATFORM_DECISION.md`, `docs/RIG_PLAN.md`, `docs/RIG_R1.md`, `docs/RIG_R2.md`,
`docs/KAYKIT_PROBE.md`, `docs/ASSETS.md`, `docs/COMBAT_RULES.md`, and the code in `rig_visual.gd`,
`placeholder_visual.gd`, `enemy_def.gd`, `items.gd`, `land.gd`, `tools/pack_characters.py`.

Every figure marked **est.** is an estimate that the proof step (section 3) replaces with a measurement. Every phone
figure is an estimate: phone testing is off (DECISIONS 3 Dec), and PERF.md's "phone" rows are a desktop browser in a
phone-shaped window.

## For the owner

**What "higher fidelity" will mean.** Not more polygons for their own sake. Today every fighter is one mannequin of
about 50 balls and tubes, recoloured. The plan replaces it with real modelled characters on one shared skeleton,
with real animation, where:

- you can tell three sets of armour, three weapon families and three ranks of foe apart **by outline alone** at
  phone size, and five steps of gear at your 817x645 window;
- metal, mail, cloth and leather look different from each other up close;
- every attack direction has its own animated wind-up, and walking, running, blocking, dying and casting are
  animated instead of posed.

**What it costs.** About 2 MB of graphics memory for the textures of every character and all gear together (one
shared sheet that is recoloured by the game, instead of one picture per skin, which would cost 5 MB each), and
fewer draw calls than today. On your desktop this is far inside what the game has room for. On the phone's Safe
mode the plan allows 1 MB and no extra detail maps. No step relies on compressed textures.

**What has to be true first.** The models come from KayKit, as chosen on 12 Nov. KayKit figures are chunky, with a
head half the body's height; the earlier rig work already shrinks the head and hides the face, and each art
direction reshapes them further. They will not look like a different, more realistic kind of character. If that is
what "higher fidelity" means to you, say so now (question 1).

**The proof before the roll-out.** One hero (the heir), one enemy (the Field Thrall) and one complete gear set (the
Warden set, next to the starting set), in a real duel and on the land, behind the existing `?rig=1` switch. You get
pictures at both your window sizes, a link to try it, and a table of numbers. Nothing ships until you say yes.

**Downloads.** The three KayKit packs the proof needs can be fetched by the build machine itself from GitHub
(checked today). You need to download nothing for the proof unless you want the optional packs in section 4.

**Questions (my recommendation in bold):**

1. **Keep KayKit figures as the base for every character?** (a) **Yes: KayKit bodies, reshaped by the chosen art
   direction, with Ashgrave's own helms, mantles, shields and blades built on top.** It is the 12 Nov decision, CC0,
   already rigged and animated, and R1/R2 are built on it. (b) Look for a more realistically proportioned base: the
   only shortlisted candidate is Quaternius (avoided on 12 Nov for its new licence), about three times the
   triangles, and its animations would have to be re-fitted; weeks, not days.
2. **Should the phone's Safe mode get the new characters too?** (a) **Yes, if the proof measures them within Safe's
   budget (section 1.6): same models, no shadows, no detail maps.** Otherwise the old mannequin code can never be
   removed and the phone shows a different game. (b) No: Safe keeps the mannequins, as R2 does today.
3. **Detail and normal maps on desktop?** (a) **Decide from a picture: the proof renders the hero with and without
   them (0.7 MB together), and you pick.** (b) Skip them: flat KayKit colour plus the art direction's lighting only.
   Under direction B (Ash Ledger) the answer is "skip" by design.

---

## 1. "Higher fidelity" in numbers

### 1.1 The headroom the numbers are set against

From `docs/audit/PERF.md` section 3 (Godot 4.4.1, software WebGL, medians of 2 runs):

| | Desktop Full, 817x645 | Desktop Full, 1920x1080 | Phone-shaped Safe, 844x390 at dpr 2 (cap 1.5) |
|---|---|---|---|
| Godot video memory (textures + buffers), duel / busiest land | 25.1 / 24.8 MB | 52.8 / 52.9 MB | 19.8 / 18.9 MB |
| of which buffers (all meshes) | 2.6 MB | 2.6 MB | 2.2 MB |
| wasm memory size; in use, peak | 96 MB; 65.9 MB | 96 MB; 80.5 MB | 96 MB; 66.2 MB |
| Draw calls, duel / village | 552 / 424 | 668 / 471 | 413 / 324 |
| Primitives (monitor; includes the shadow pass at Full), duel / village | 126k / 112k | 152k / 134k | 94k / 79k |
| Whole tab (renderer + GPU process) | about 500 MB | 550-650 MB | about 450-520 MB (desktop Chromium's figure) |

What that says about room:

- **Desktop Full: memory is not the limit.** The tab is "unremarkable for a WebGL game and far from any limit"
  (PERF.md section 5). The limits that remain are self-imposed and worth keeping: stay under the next 16 MB wasm
  step where possible (15.5 MB of in-use room at 1920x1080, 30 MB at 817x645), stay under `check.js`'s gates (peak
  wasm 128 MB; soak video 30 MB against a 13.6 MB peak), and keep draw calls at or below today's, because every
  draw is CPU work on the one wasm thread. Frame time on a real GPU has never been measured; triangles are budgeted
  against today's scene totals, not against what a GPU could take.
- **Phone Safe: assume little room and prove each megabyte.** PERF.md's estimate is "probably within an iPhone's
  budget, but not with a large margin". The budget below is therefore "about what Safe draws today, plus 1 MB of
  texture", and Safe never loads detail or normal maps.
- **Characters are a small part of memory and a large part of draw calls.** All meshes in a scene are 2-3 MB of
  buffers. R1 measured 18 rigged characters at 3.3 MB of video memory in all and about 15 draw calls each with
  shadows; R2 measured the rigged hero at +0.7 MB video and 63 fewer draw calls than the mannequin.

### 1.2 Triangles

Triangles of the model, drawn once. The "primitives" monitor counts them again in the shadow pass (hero and
current foe only, RIG_PLAN section 4). These are ceilings, not targets: the KayKit Knight with every piece of its
gear attached at once is 6,952 triangles, the Skeleton Warrior 5,934 (KAYKIT_PROBE); a worn set is less. The
ceilings leave room for Ashgrave's own gear on top.

| Thing | Ceiling (same on Full and Safe: one set of models) | Notes |
|---|---|---|
| Hero, body and head | 5,000 | KayKit body merged into two skinned meshes, as R1 does |
| Hero, everything worn | 5,000 | so a dressed hero is at most 10,000 |
| Foe, grunt | 6,000 dressed | |
| Foe, elite | 8,000 dressed | |
| Guardian or boss | 12,000 dressed | never more than one on screen |
| Villager | 4,000 dressed | body plus at most one prop or tool |
| Weapon | 800 (greatsword 1,000) | |
| Shield | 800 | |
| Helm, hood or crest | 1,200 | |
| Body armour pieces together (pauldrons, mantle, spikes, tabard) | 2,000 | |
| Cloak or cape | 400 | moved by the existing cloth shader, no bones |

Scene ceilings:

| Scene | Desktop Full | Phone Safe |
|---|---|---|
| Duel: characters, drawn once | 30,000 (hero + guardian, or hero + three grunts) | 30,000 |
| Duel: whole frame on the primitives monitor | 200k (today 126k-156k) | 95k: no higher than today (89k-94k) |
| Duel: draw calls | 450: below today (552-687) | 410: no higher than today (387-413) |
| Crowded land (hero, 3 foes, 8 villagers, 6 other players: RIG_PLAN's N = 18): characters | 90,000 | 50,000: at most 12 figures drawn (hero, 3 foes, 4 villagers, 4 players) |
| Crowded land: whole frame on the monitor | 220k (today 112k-146k) | 80k: no higher than today (60k-79k) |
| Crowded land: draw calls | 450 (today 424-516) | 320: no higher than today (266-324) |
| Draw calls per character | 8 (2 skinned + up to 6 rigid), 16 with shadows | 8 |

Today's mannequin is not light: 52 parts, most of them 24x12 spheres of about 580 triangles
(`placeholder_visual.gd` lines 99-117), so **est.** 10,000 to 20,000 triangles a figure and about 38-50 draw calls
(RIG_PLAN). The new ceilings are probably no more triangles than today and a fifth of the draw calls. The proof
measures the mannequin's real count first so this is a fact, not a guess.

Meeting the land ceiling with 18 figures needs the far ones to be cheaper. Two means, both to be measured: the
importer's automatic lower-detail meshes switched back on for bodies (R1 switched them off to save 74 KB a
character; they cost index data only, and whether they work for skinned meshes in the web build is **not
verified**), and animating every second frame beyond the nearest six (in RIG_PLAN, not yet built).

### 1.3 Textures: density, atlas sizes, memory

Uncompressed RGBA8 only. Memory is width x height x 4 bytes, plus one third with mipmaps:

| Size | Without mipmaps | With mipmaps |
|---|---|---|
| 64 px | 0.016 MB | 0.021 MB |
| 128 px | 0.06 MB | 0.08 MB |
| 256 px | 0.25 MB | 0.33 MB |
| 512 px | 1.00 MB | 1.33 MB |
| 1024 px | 4.00 MB | 5.33 MB |
| 2048 px | 16.0 MB | 21.3 MB |

**Density.** The game draws 3D at no more than about 640 rows whatever the window (PERF.md), so a 2.3-unit
fighter filling half the duel view is about 300 rows tall: about 130 screen pixels per world unit at the closest
the camera gets (**est.**, measured in the proof). Anything denser than that is memory spent on detail nobody can
see. So:

- **Colour: no density target.** KayKit models are coloured from flat swatches, not painted skins; a swatch is as
  sharp at 128 px as at 1024 px (R1 compared a close shot; R2 ships 128 px per character sheet).
- **Surface detail (Full only): 256 texels per world unit**, from one tiling 256 px map repeating every unit, about
  two texels per screen pixel at the duel camera, about one in the gear screen close-up. Safe: none.

**The sheets, and nothing else:**

| Sheet | Size | Memory | Full | Safe |
|---|---|---|---|---|
| Swatch atlas: colour in RGB, material class in alpha. Today 256 px with four 128 px character sheets (R2); grows to 512 px (sixteen sheets) when a fifth is needed, never further | 256 px now, 512 px ceiling, no mipmaps | 0.25 MB now, **1.00 MB** ceiling | yes | yes |
| Detail grain: four tiling materials in four channels (plate, mail, cloth, leather and bone), from the owner's Knight RPG pack, which `docs/ART_BIBLE.md` already planned as the "Armour" map | 256 px, mipmaps | 0.33 MB | yes | no |
| Detail normal: two tiling materials (hammered metal, weave) packed two channels each | 256 px, mipmaps | 0.33 MB | only if the owner picks it in the proof | no |
| Device sheet: sixteen 64 px one-colour marks (the family's device, foe marks, tallies, crests) drawn on shields and tabards in the identity colour | 256 px, mipmaps | 0.33 MB | yes | no (plain identity colour) |
| **Total, every character and all gear** | | **2.0 MB ceiling** (1.7 MB without normals) | | **1.0 MB ceiling** (0.25 MB today) |

For comparison: one 1024 px texture per skin, the usual way, is 5.33 MB each; the game's roughly twenty looks
(9 land foes, 5 guardians, the tower's guards, 3 hero sets, villagers) would be about 107 MB. Compressed formats
would cut that by 4 to 8 times and still lose to the shared sheets, which is why this plan does not need them.

Mesh memory: R1 measured about 0.1 MB of buffers per rigged character on top of the shared meshes. Ceiling for the
whole character system (textures, meshes, instances): **+8 MB of Godot video memory on Full, +3 MB on Safe**, and
**+8 MB / +4 MB of wasm memory in use**, each against the same scene with mannequins. The expectation is well
under: RIG_PLAN estimated about 12 MB all told, and the mannequins' own memory goes away when they do.

### 1.4 Gear tiers that must be told apart

Sizes on screen (**est.**, measured in the proof): the hero is about 60 px tall on the land and 160 px in a duel
on the phone (844x390); about 100 px and 270 px in the 817x645 window.

| | Phone size | Desktop 817x645 |
|---|---|---|
| Armour looks | **3**: starting, Warden, Duelist (every set the game has) | **5**: those three and room for two more tiers above them |
| Weapon families | **3**: longsword, twin blades, greatsword | 3, and the two weapons within each family apart |
| Weapon upgrade levels (0, 1, 2) | by glow only | **3**, each level adding a shape (guard, fuller, pommel), not only glow |
| Shields | **3** outlines: heater, buckler, tower | 3, plus the device on the face |
| Helms | **3** outlines: sallet, great helm with fin, hood | 3 |
| Foe ranks | **3**: grunt, elite, guardian | 3, and each foe kind apart from the others on the same body |

What makes two things distinct, in this order. A tier may not differ from its neighbour only by items 3 to 5:

1. **Silhouette.** Shoulder width and mantle, helm outline (crest, fin, hood point), shield outline, blade length
   and width, cloak length and hem, posture (hunch, lean). The test: fill the figure black; the two outlines must
   differ over at least **12% of their combined area at phone size and 8% at 817x645**, in the idle pose from the
   land camera and in one wind-up pose from the duel camera. (R2 already has a check of this kind: bag shots that
   must differ over 8% of the hero.)
2. **Value blocks.** Where the dark and light masses sit (dark plate under a pale tabard reads differently from
   pale plate under a dark cloak) in a greyscale picture.
3. **Material.** Plate, mail, cloth and leather answer light differently (the class in the atlas alpha, the detail
   grain on Full).
4. **Emissive accents.** Runes by element, eye slits, how much fire a piece holds.
5. **Hue.** Last, and never alone: all three directions restrict hue on purpose.

Known failure against this today: on the R2 rig the three helms are the same KayKit helmet with a different
`helm_style` (RIG_R2 "Looks"); the great helm and the hood need their own shapes.

### 1.5 Animation set and bones

**Skeleton: KayKit's "Rig", 41 skin joints, for every humanoid** (hero, foes, villagers, other players). Godot
shows up to 50 bones with the mount points. Ceilings: 48 skin joints, 4 influences a vertex, 56 bones with mounts.
No cloth, hair or face bones: cloaks stay in the vertex shader, faces stay hidden or shaded. All five foe body
styles in `enemy_def.gd` and `land.gd` (knight, duelist, brute, sentinel, boss) are humanoid, so one skeleton
covers the whole cast; a non-humanoid foe would be a new decision.

**Clips: 39 from KayKit plus up to 3 authored, ceiling 50** (RIG_PLAN). At 15-19 KB a clip that is about 0.8 MB of
download; the library's memory is **est.** 2 MB, shared by every character. R1 ships the first 16 (marked *).
Names are KayKit's; those in the two right-hand groups were not re-read from the files in this lane.

| Use | Clips | Needed by |
|---|---|---|
| Land movement | `Idle`*, `Unarmed_Idle`, `Walking_A`*, `Running_A`* (also the sprint, faster with a forward lean), `Dodge_Forward` (the dash, 4.5 u in 0.22 s), `Dodge_Backward` | COMBAT_RULES section 6 (S1) |
| Land actions | `Interact`, `PickUp`* (herbs; also the "broken" kneel), `Sit_Chair_Down`, `Sit_Chair_Idle`, `Sit_Chair_StandUp`; wood and ore reuse the chop | gathering, villagers |
| Duel, melee: the four directions | `1H_Melee_Attack_Slice_Horizontal`* (RIGHT; played backwards for LEFT; its strike section is the parry), `1H_Melee_Attack_Chop`* (OVER), `1H_Melee_Attack_Stab`* (THRUST, and the finisher) | RIG_PLAN section 3; each cut into wind-up, strike, recovery |
| Duel, defence and reaction | `Blocking`*, `Block_Hit`* (guard), `Hit_A`*, `Hit_B`* (heavy hit, stagger), `Dodge_Left`*, `Dodge_Right`*, `Death_A`*, `Death_B` (finisher victim), `Lie_StandUp` | today's duel |
| Duel, show | `Taunt`* (in the skeleton files only; plays on every base), `Cheer`* (victory) | today's duel |
| Ranged and magic | `2H_Ranged_Aiming`, `2H_Ranged_Shoot`, `2H_Ranged_Reload`, `Throw`, `Spellcast_Raise`, `Spellcast_Shoot`, `Spellcasting` (rune drawing) | COMBAT_RULES sections 3-5 (S4, S5); archer and caster foes |
| Weapon identities | `2H_Melee_Idle`, `2H_Melee_Attack_Chop` (also the Brute's "quake"), `2H_Melee_Attack_Slice`, `2H_Melee_Attack_Stab`, `Dualwield_Melee_Attack_Chop`, `Dualwield_Melee_Attack_Slice`, `Dualwield_Melee_Attack_Stab` | COMBAT_RULES S6; DECISIONS 15 Nov (two-handed and dual clips wait for S6) |
| Authored only if the stand-ins read weakly | a kneel for "broken", a reel for "stagger", a blade-upright guard for the Duelist's "riposte" | RIG_PLAN section 3; COMBAT_RULES section 7 |

Not clips: feints, stance swaps (0.2 s blends), chest lean toward the wind-up side, head scale and body
proportions (bone offsets applied after each animation step, as R1 does), cloak sway, and each direction's death
effect (a shader).

**Duel timings stay law** (RIG_PLAN section 3): the wind-up ends at 0.6 of its duration and holds, contact comes
0.05 s after `strike`, the visual decides nothing. The R1 check already proves this for 32 actions.

### 1.6 The budget in one table

| | Desktop Full | Phone Safe (estimate until a phone is measured) |
|---|---|---|
| Character textures, all | 2.0 MB | 1.0 MB |
| Character system, Godot video memory against mannequins | +8 MB | +3 MB |
| wasm memory in use against mannequins | +8 MB, and the size stays at 96 MB at 817x645 | +4 MB, and the size stays at 96 MB |
| Draw calls, duel / crowded land | 450 / 450 | 410 / 320 |
| Primitives monitor, duel / crowded land | 200k / 220k | 95k / 80k |
| Shadows | hero and current foe; blob under the rest | none (as today) |
| Detail grain, device sheet, normals | yes, yes, owner's choice | none |
| Figures animated | 18; every second frame beyond the nearest six | 12; every second frame outside a duel |
| Download added (gzip) | 1.5 MB (R2 measured 0.57 MB for the hero's part) | the same pack |

## 2. The plan to reach it

### 2.1 The common core (the same under every art direction)

1. **One skeleton, one animation library.** Done in R1: KayKit "Rig", one shared `AnimationLibrary`, section play
   by `AnimationPlayer` driven by the duel code. Villagers and other players use it too.
2. **Bodies: at most six loaded at once** (RIG_PLAN's cap), each two skinned meshes. The cast maps onto the free
   KayKit characters: knight style to Knight; duelist to Rogue and Rogue_Hooded; brute to Barbarian with bone-scaled
   bulk; sentinel to Skeleton_Warrior with a large shield; boss to Knight with a two-handed sword, crown and cape;
   casters to Mage and Skeleton_Mage; the dead to the skeleton bases. Rank and kind then come from gear, posture,
   scale and palette, not from more bodies.
3. **Modular gear on bone mounts.** Weapon, off-hand, helm, back, hips and shoulders; each piece one rigid mesh
   within the section 1.2 ceilings, sharing the atlas. Three sources, in order of preference: KayKit pieces (nine
   weapons, five shields, three hats, capes); Ashgrave's own shapes built in code by `MeshKit` as today (great helm,
   fin, spikes, mantle, coal cage, crests); and, where code-built shapes look too crude, pieces written as `.glb`
   by a script. **There is no modelling tool and no modeller in this pipeline**, so bespoke silhouettes are
   code-built; that is the main limit on how far the look can move from KayKit's.
4. **One fighter shader, palette swap and masks.** The atlas alpha already holds a class per swatch (R2: face,
   cloth, keep, metal). It grows to about eight classes (plate, mail, cloth, leather, skin, bone, emissive, keep).
   The shader recolours by class from a handful of per-character values (metal tint, identity colour, accent,
   emissive colour and strength, wear), sets roughness and metallic per class as constants (no maps), and adds the
   chosen direction's edge treatment in the same pass. One sheet and one shader then give every skin in the game;
   a new foe kind is a row of data. Palette values live in a data table (this is also Stage 4's item 3).
5. **Detail only where there is room.** Full only: the tiling grain picks its channel by class. KayKit models
   have one UV set that points at swatches, so the pack script must write a second UV set (a box projection of the
   rest pose, so the grain does not swim when the figure moves) into each mesh. Normals, if the owner picks them,
   need tangents back in the import (R1 stripped them: about 74 KB a character). Safe loads neither.
6. **Proportions by bones, not by new meshes.** Head scale (0.85 today), bulk, height, hunch and limb length are
   bone offsets applied after each animation step. Each art direction's proportions (section 2.3) are a row of
   numbers per body.
7. **Cost controls.** Shadows for the hero and the current foe only; lower-detail meshes and half-rate animation
   for distant figures (section 1.2); everything heavy in static caches with the existing `release()`; the rig
   kept out of memory entirely when it is not allowed.

### 2.2 How R1 and R2 fit, and what must change

Kept as built: the skeleton and library; `RigVisual` and its contract (`play`, `configure`, `set_tell`,
`set_walk`, `set_pace`, `flash`, `get_clash_point`); manual ticking and the hidden or off-screen skip; the static
caches and `release()`; the atlas with its class mask; `rig_looks.gd`; the factory and `hero_swap`; the leg-rate
rule; `tools/pack_characters.py`, `import_assets.py`, the `--rig` build switch and the `rig` check.

Must change:

| R1/R2 as built | Change | Why |
|---|---|---|
| Rig only at Full; Safe gets the mannequin | Rig at Safe too, if the proof measures it inside section 1.6 (owner question 2) | otherwise `placeholder_visual.gd` (CODE.md finding 1) can never be removed and the two modes diverge |
| Four classes in the alpha; metal partly chosen by colour saturation | About eight classes, all from the mask; hand-check every sheet | materials must be told apart (section 1.4), and the directions crush saturation, which breaks the saturation rule |
| Three helms are one mesh | Own shapes for the great helm and the hood | fails the silhouette rule |
| Lift 0.45, metallic 0.35, the mannequin's rim | Replaced by the chosen direction's lighting terms | tuned for the old look |
| Head 0.85, faces at shade 0.4, no other proportion | A proportions row per body and direction | the three directions want heads at 0.84 to 1.12 and different bulk |
| Every rig animates every frame | Nearest six every frame, the rest every second | RIG_PLAN, needed for 18 |
| No second UV set, no tangents, no lower-detail meshes | Second UV set always; the other two as section 2.1 says | detail maps and the land ceiling |
| Duels on mannequins (R3 not started) | R3 is the proof step's core | section 3 |
| Idle holds the sword out sideways; the clash point (1.4 u) sits in the rig's face | Another idle or a held section; a clash point per body | RIG_R2 "For R3" |
| Built and checked on Godot 4.4.1 only | Re-run `check.js rig` on 4.5.2 if the engine is upgraded | PLATFORM_DECISION recommends 4.5.2; the rig files were never loaded on it |
| Two materials per rig | Kept | instance uniforms ran out on the web renderer (RIG_R1); two per figure against about 21 today is already the saving |

The rest of RIG_PLAN's stages keep their order: R3 (duel) is the proof; R4 (every enemy by data) and R5
(villagers, players) are the roll-out; R6 removes the mannequin once Safe is settled.

### 2.3 What each art direction changes

The owner has not picked. The core above does not wait for the pick; these parts do.

| | A. Cinderlight | B. The Ash Ledger | C. Hearth and Hoar |
|---|---|---|---|
| Proportions (bone rows) | head 0.86, bulk 1.1, hunch 4 degrees: closest to R2 as built | head 1.12 with a crest per kind: the head scale reverses, helms get bigger | height 1.07, bulk 0.88, head 0.84: longer limbs change stride and reach, so the foot-slide and wind-up checks are re-run |
| Shader edge treatment | ember light on the side facing the tower: one term, no extra draw | ink outline: every mesh drawn twice (16 draws a figure), and the pack script must store smoothed normals so the line does not break at hard edges | frost on up-facing surfaces, removed near the heir: one term and one shared "where is the heir" value |
| Palette and what tiers can use | soot range, saturation 0.15 or less: tiers cannot lean on hue at all; a tier is shape plus how much fire it holds | paper, ink, one spot colour, oath red for the bloodline: tiers are shape plus device | cold and warm poles: colour belongs to the light, not the gear; tiers are shape |
| Detail maps | most useful here (a grazing light on hammered metal); normals worth testing | none: flat tones only. Saves 0.7 MB; the device sheet does the work | grain useful, normals optional |
| Signature gear to build | fur mantle, calf-length cloak with a burnt hem, coal cage at the hip | tabards on everyone, a crest per foe kind, the heir's banner on a back pole | lantern on a crook, long cloaks, long blades |
| Death effect | burn down to an ash outline (dissolve by the grain map) | break into ink flecks | a breath of warmth; the lantern passes on |
| Animation feel | weight: slow starts, hard stops, long hit-stop (speed curves on the same clips) | held poses, fewer in-betweens (stepped playback; free with manual ticking) | flow: cloak and lantern swing (shader and one swinging mount) |
| Net effect on this plan | least change; reuses most of R2 | most change: double draws push the draw-call ceilings (up to 8 more draws a figure: 450 becomes about 600 in a crowded land of 18), most bespoke shapes | middle; one new mount and a proportion re-check |

## 3. The proof step

**What is built** (on a lane, behind `--rig` / `?rig=1`, nothing released):

- **One hero:** the heir on the Knight base in the starting set, with the chosen direction's proportions, shader
  and one signature piece. If no direction is picked yet, the proof uses A's rows as placeholders and says so.
- **One enemy:** the Field Thrall on the Skeleton_Warrior base (already packed; it is the first foe a player
  meets and the one the duel checks use), in a full duel: RIG_PLAN's stage R3 for one foe.
- **One full gear tier:** the Warden set, all four slots (Warden's Brand, Watcher's Helm, Warden's Plate, Warden's
  Tower Shield), shown next to the starting set, plus the Brand at upgrade levels 0, 1 and 2.
- The second UV set and the detail grain; the hero also rendered with detail normals for question 3.

**What is measured** (same scenes, mannequin against rig; 817x645 Full, 1920x1080 Full, 844x390 Safe):

| Measurement | Pass |
|---|---|
| Triangles of every body and piece, from the files; and of today's mannequin | within section 1.2; the mannequin's figure recorded |
| The frozen duel scene and the north-road land scene of `docs/art/DIRECTIONS.md`: draw calls, primitives, texture and video memory, wasm in use | within section 1.6 |
| `rig18`: 18 figures (and 12 at Safe) | within the crowded-land rows of section 1.6 |
| Six land/tower/duel scene changes | nothing grows (R2's counts) |
| Silhouettes: starting against Warden; Brand level 0, 1, 2; Thrall against hero | 12% at phone size, 8% at 817x645 (levels: desktop only) |
| On-screen height of the hero in the four views of section 1.4 | recorded; replaces the estimates |
| `check.js rig` (32 actions, contact at 0.05 s), and the five `duel-*` scenarios with `--rig` | pass; with a fixed seed the damage log equals the mannequin's |
| The whole of `check.js` without the flag | unchanged |
| Pack size and cold load time, with and without the rig | pack within +1.5 MB gzip; load time recorded |
| The same checks on Godot 4.5.2, if the upgrade has happened | pass |

Not measurable on the build machine: frame rate on a real GPU, and anything on a phone.

**What the owner signs off**, on the desktop at 817x645 and full screen (the brief asked for the phone; phone
testing is off since 3 Dec, so the phone is optional here):

1. From one sheet of pictures: does the heir look like Ashgrave's and not like a kit knight? Starting and Warden
   sets told apart at a glance at the small size? The Thrall told from the heir?
2. From the link, one duel against the Thrall: can each of the four attack directions be read from the wind-up
   (RIG_PLAN's test: name 40 wind-ups, at least 38 right), and does parrying feel as it did?
3. The frame-rate readout (`?perf=1`) during that duel and in the village: no worse than without `?rig=1`.
4. Detail normals: yes or no, from the side-by-side picture.
5. The numbers table: accepted as the budget for the roll-out.
6. Optional, if a phone is to hand: the same link once at Safe quality; report only whether it loaded and whether
   it reloaded by itself.

A "no" on 1 goes back to shapes and proportions before anything else is built. After sign-off the roll-out is
R4 (every foe by data), R5 (villagers and other players), then R6.

## 4. Download list

**The required packs need no download by the owner.** `git ls-remote` from the build machine reached all three
KayKit repositories on GitHub today (3 Dec 2026) and they are at the commits recorded on 12 Nov. If GitHub stops
being reachable, download each as a zip (green "Code" button, "Download ZIP") into the folder shown.

Folders: zips go in `assets_src/_packs/` (git-ignored, where the owner's two texture packs already are) and stay
zipped there. `tools/import_assets.py` imports every model and picture it finds under `assets_src/`, so the packs
must **not** be unzipped inside `assets_src/`; the build lane unzips them to a scratch folder and points
`tools/pack_characters.py --src` at it. Its outputs go to `assets_src/rig/`, as today.

| # | Pack (exact name) | Source | Licence | Needed for | Destination | Verified? |
|---|---|---|---|---|---|---|
| 1 | KayKit Character Pack: Adventures 1.0 (the itch.io page calls it "KayKit Adventurers"; free tier) | https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 at commit 672074b (same pack: https://kaylousberg.itch.io/kaykit-adventurers) | CC0 1.0, no credit required | **Required.** Knight, Barbarian, Mage, Rogue, Rogue_Hooded; weapons, shields, hats, capes; all clips | `assets_src/_packs/kaykit/KayKit-Character-Pack-Adventures-1.0.zip` | Licence read in the repo's LICENSE.txt on 12 Nov (ASSETS.md); repository and commit reachable today. About 142 MB |
| 2 | KayKit Character Pack: Skeletons 1.0 (free tier) | https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0 at commit 15b62b9 (https://kaylousberg.itch.io/kaykit-skeletons) | CC0 1.0 | **Required.** Skeleton Warrior, Rogue, Mage, Minion; skeleton gear; the `Taunt` clip | `assets_src/_packs/kaykit/KayKit-Character-Pack-Skeletons-1.0.zip` | As row 1. About 131 MB |
| 3 | "Knight RPG" texture pack (`knight_rpg_texture_starter_pack.zip`) | the owner's own pack, supplied 12 Nov | AI-generated by the owner, approved 12 Nov | **Required for the detail grain** (steel plate, chainmail, gambeson, cloth) | `assets_src/_packs/knight_rpg_texture_starter_pack.zip` | Recorded in ASSETS.md. DECISIONS 3 Dec says the owner re-uploads the pack zips for Stage 3: **this is the one file the owner must supply again** if it is not on the build machine |
| 4 | KayKit Dungeon Remastered 1.0 (free tier) | https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0 at commit b0ca9bd (https://kaylousberg.itch.io/kaykit-dungeon-remastered) | CC0 1.0 | Not needed by the proof. Banners and props for the tower later | `assets_src/_packs/kaykit/KayKit-Dungeon-Remastered-1.0.zip` | Licence read 12 Nov, not re-read since; reachable today. About 72 MB |
| 5 | KayKit Dungeon (the older, superseded pack) | https://kaylousberg.itch.io/kaykit-dungeon | CC0 per the page | Optional: said to hold 24 weapons in three tiers, which would help the gear ladder | `assets_src/_packs/kaykit/` (keep the zip's own name) | **Not verified.** Page read once through a summarising tool (docs/shortlists/VISUAL.md); contents and licence file not seen. itch.io only: owner download |
| 6 | KayKit RPG Tools Bits (free tier) | https://kaylousberg.itch.io/rpg-tools-bits | CC0 per the page | Optional: tools for villagers (pickaxe, hammer, lantern); the lantern for direction C | `assets_src/_packs/kaykit/` | **Not verified**, as row 5. Owner download |
| 7 | KayKit Character Animations (free tier) | https://kaylousberg.itch.io/kaykit-character-animations | CC0 per the page | Optional, only if a clip is missing from rows 1-2 (a kneel, a crouch) | `assets_src/_packs/kaykit/` | **Not verified.** Its rigs are named Rig_Medium and Rig_Large; whether its clips fit the 41-joint "Rig" of rows 1-2 is unknown. Not on GitHub. Owner download |
| 8 | Poly Haven "rusty_metal_03", 1K, normal map (GL) only | https://polyhaven.com/a/rusty_metal_03 | CC0 per Poly Haven's licence page | Optional, only if detail normals are approved and the ones derived from row 3 look poor | `assets_src/_packs/polyhaven/rusty_metal_03_nor_gl_1k.png` (a `.png` here would be imported: keep it zipped or outside until used) | **Not verified** beyond the shortlist. Download by hand (their terms forbid bulk download) |

Not on the list, on purpose: the paid KayKit "Extra" tiers (about $7.95 each: a large Barbarian, Druid and
Engineer; the Skeleton Golem and Necromancer). The free bodies cover the cast. Quaternius packs stay avoided
(DECISIONS 12 Nov).

The importer also needs the Godot editor binary on the build machine (`tools/get_godot.sh`; DECISIONS 3 Dec: the
owner says "download Godot"). It must match the engine in use: 4.4.1 today, 4.5.2 if the upgrade goes ahead.

Every pack that enters the project gets its `docs/ASSETS.md` row first, as the manifest requires. CC0 needs no
credit; KayKit is credited anyway in `CREDITS.md` if the owner wishes.

## 5. What this plan does not know

- Frame rate on any real GPU, and everything on a phone.
- The triangle count of a KayKit body without its gear, and of today's mannequin (both first jobs of the proof).
- Whether the importer's lower-detail meshes work for skinned meshes in the web build.
- Whether code-built gear can carry a look "unmistakably Ashgrave" at the duel camera, or whether script-written
  meshes are needed: the proof's signature piece is the test.
- `docs/PLATFORM_DECISION.md` was read from the main checkout; it was not yet committed on the branch this lane
  was cut from (a4b3ac9).
