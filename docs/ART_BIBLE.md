# Ashgrave Art Bible: Cinderlight

*The pyre is the only light in the world.*

Lane G1, 3 Dec 2026. The owner picked direction A of `docs/art/DIRECTIONS.md` on 3 Dec 2026 (`docs/DECISIONS.md`).
This file replaces the bible of 13 Nov, which is kept as `docs/ART_BIBLE_V1.md`; code comments that cite "Art Bible
section N (G1)" mean that older file. Where the two disagree, this one wins.

**Status.** Since the Build 22 candidate (lane J1, 3 Dec 2026) everything here that is marked *built* is the game's
default look, with the characters of `docs/CHAR_PROOF.md`. `?look=classic` on the page URL (`--look=classic` in the
game arguments) gives the look before it and is kept for one release as a fallback. Build 22 is the first restyled
build and is not released without the owner's go (`docs/ORCHESTRATION_3.md`, "Working with the owner").
Rows marked *spec* are rules for later lanes and are not built. Sections 11 and 12 were measured and drawn while the
look was still behind `?look=a` with the code-built figures; the Build 22 numbers are in `docs/PERF_BUDGET.md` and
the Build 22 pictures in `docs/art/build22/`.

Colours are sRGB hex. S and V are HSV saturation and value, 0 to 1. A ref px is a pixel of the 1280x720 UI viewport.
The numbers live in two scripts: `game/scripts/look.gd` (world, light, figures) and `game/scripts/look_ui.gd` (menus).

![The look across the game, 817x645](art/cinderlight/contact-sheet.webp)

## 1. The idea, and the five rules that carry it

The Burning closed the sky two hundred years ago and the king's pyre has never gone out. There is no sun. What you
see, you see by fire: the pyre on the Ashgrave's crown, the hearth lit from it, and the coal the heir carries. The
land is soot; the further north you walk, the stronger and redder the light.

| # | Rule | Test a screenshot must pass |
|---|---|---|
| 1 | **The pyre is on every horizon.** The Ashgrave and the column of light above it are visible from every point on the land | Looking north with the HUD hidden, the column is in frame |
| 2 | **Every light has a source you can point at.** Three on the land: the closed sky (cold, weak, from above), the pyre (ember, low, from the tower), the coal (ember, 6.5 m, at the heir's hip). Indoors: the tier's own fire and the coal | No warm light without a fire; no shadowless fill |
| 3 | **Only fire is saturated.** Surfaces sit in the soot range. Each place is allowed one more hue, and only as light or glow | Sample any non-emissive surface: S at most 0.30 (0.15 outside Hearthvale and the Meadows) |
| 4 | **Ash is in the air, and one flake in six is still lit.** | Flakes visible against any dark area of the frame |
| 5 | **The heir is the one warm figure.** Ember cloak, ember eye-line, a coal in an iron cage. Nobody else on the land wears fire; the tower's guards do | The heir can be found in a crowd by colour alone |

What this does to the three older signatures (`docs/audit/VISUAL.md` section 6, `VISUAL_B1.md`):

- **Always-overcast sky: kept and made into something.** The grey gradient is gone. The sky is dark cloud in bands,
  lit from below in the direction of the Ashgrave, with the pyre's column standing into it (section 5). "Overcast"
  now means *no sun*, never *grey*. *Built.*
- **Faces in shadow: kept for anyone who fights, dropped for the people of the vale.** A fighter's helm is black
  inside and holds one line of light whose colour says what the wearer is: ember for the heir, bone-pale for the
  land's dead, the tier's light for the tower's guards. Villagers are never helmed: hood, hat, scarf or bare head.
  A hood's face is in shadow (45% of skin value); a bare face is plain and unlit, no features. *Built* (Oswin keeps
  his helm: he was a guard of the stair).
- **Heads at 85%: kept, as part of a body rule, not alone.** 86% heads on bodies 10% broader, 4% shorter and
  hunched 4 degrees forward. The head is never the largest shape on a figure. *Built* on the code-built figures; the
  rig takes the same numbers as bone scales (`docs/FIDELITY.md` 2.3).

## 2. Palette

### 2.1 The soot range and the fire range

| Name | Hex | Use |
|---|---|---|
| Soot (panel) | `#141214` | UI panels, the inside of a helm |
| Iron | `#3A3436` | hairlines, rings, cages, dark metal |
| Ash flake | `#8A817A` | falling ash, dust |
| Bone | `#CFC6B4` | all body text; the eyes of the land's dead; the Old Ruins' accent |
| Dim bone | `#8C857A` | secondary text |
| Ember | `#FF6A1E` | the pyre, the column, the heir's eye-line and coal, a lit rule, live sparks |
| Coal | `#B8401C` | the heir's accent colour (trim, plume) |
| Burnt cloak | `#5A1E12` | the heir's cloak |
| Ember rule | `#7A3A1C` | unlit hairlines in the UI, bar frames |
| Ember gold | `#E8A45A` | titles, names, currency (replaces the old UI gold `#FFD68C`) |
| Hearth gold | `#FFCC66` | Hearthvale's fires and windows only |
| Heir's armour | `#45434A` | dark iron |

A surface that is not fire: S at most 0.15 and V between 0.08 and 0.45. Hearthvale and the Meadows may reach S 0.30
(the vale is what the fire buys). Emissives are pulled to hue 20 degrees (ember) at S 0.9 unless they are the place's
one accent.

### 2.2 The land, by region (*built*: `Look.CINDER`)

Ground is the vertex colour of the terrain (roads and shores keep their lighter and darker step against it). Shade
is canopies and anything that stands against the sky. Skylight is the colour of the closed sky's light there, and
lift is how much of it reaches the ground against the Meadows.

| Region | Ground | Shade | Stone | Accent (light and glow only) | Smoke (fog) | Skylight | Lift |
|---|---|---|---|---|---|---|---|
| Hearthvale | `#5E5843` | `#2A2620` | `#59544C` | hearth gold `#FFCC66` | `#3E3428` | `#7A746A` | 1.5 |
| The Meadows | `#484A3D` | `#22211E` | `#4A4945` | straw `#B8A65A` | `#302D29` | `#4C4E56` | 1.0 |
| Greywood | `#30362F` | `#141614` | `#3A3D3A` | ember, seen through trunks | `#1D211E` | `#3A4240` | 0.85 |
| Mirefen | `#353A38` | `#161A1A` | `#3C4140` | drowned teal `#4FA89A`, low and small | `#222B2A` | `#3C4A4A` | 0.9 |
| The Scar | `#4A4540` | `#1E1C1B` | `#57514B` | forge orange `#E0762A` | `#2F2A26` | `#4E4A48` | 1.0 |
| The Old Ruins | `#3E3F45` | `#18191D` | `#55565E` | bone `#CFC6B4` | `#24252C` | `#444858` | 0.95 |
| The Ashlands | `#3A3636` | `#120F10` | `#2C2829` | ember, everywhere | `#2C1B16` | `#3A3436` | 0.8 |

Rules that go with the table:

- Hearthvale is the brightest place in the game and the only one with warm ground. Leaving it should feel like
  leaving a lit room.
- The smoke reddens toward the tower: the fog colour is blended up to 25% toward `#5A2E1A` by nearness
  (nearness = 1 at the gate, falling to its floor of 0.15 about 360 m away).
- A region's values ease in over about a second when the heir crosses a border; nothing snaps.
- Water is soot with a cold sheen (today's water colours at a quarter of their saturation): never blue.
- Not yet per region: props made by `overworld_kit.gd` (houses, stalls, fences) share one soot recipe everywhere.

### 2.3 The Ashgrave, by tier (*built*: `Look.CINDER_TIERS`)

Inside the tower each tier is *the pyre seen through something*: iron, water, a forge, the open cloud, and at last
itself. Stone is soot in every tier; the tier is told by its one light.

| Tier | Seen through | Stone | The tier's light | Smoke | Air | Ash |
|---|---|---|---|---|---|---|
| 1 Ash Gate | the gate's iron | `#2B2829` | ember `#FF6A1E` | `#1C1310` | `#3D3234` | falls |
| 2 The Cisterns | standing water | `#1F2729` | drowned teal `#4FC2B0` | `#0D1718` | `#25383A` | falls |
| 3 The Foundry | the forge | `#2B201C` | forge red `#FF4A10` | `#26110A` | `#43281F` | rises (sparks) |
| 4 The Rookery | the open cloud | `#3B3C43` | cold bone `#B9C4DC` | `#23242C` | `#474C5E` | falls; the lit cloud is overhead |
| 5 The Pyre Court | nothing: the pyre | `#1B1718` | pyre gold `#FFC46A` | `#2C150C` | `#4C3026` | rises |

Braziers and the smith's fire are ember in every tier (fire is fire). The relic's cold blue becomes bone.

### 2.4 Duels

A duel does not change the palette of the place it happens in; it changes how much of the place you see.

| | Rule | State |
|---|---|---|
| Frame | The edge of the frame closes in: the vignette's reach goes from 0.95 to 0.78 over half a second | *built* (land) |
| Coal | The heir's coal burns up: energy x1.3, reach 6.5 m to 9 m, so the foe's face is lit at sword's length | *built* (land) |
| Foe | The foe keeps its own accent at 60% value, 35% saturation, pulled a quarter toward bone. Its eye-line is the brightest thing on it | *built* |
| HUD | Heir's health bone `#D8D0C0`, foe's health ember `#E0521A`, posture `#FFB040`, guard `#8E96A8`, track `#0E0D0F` | *built* (B1) |
| Tells | The wind-up ring stays the clearest thing on screen and keeps today's shapes: ember-gold ring, bone arrow. Unblockable: `#D12929`, the one red in the game | *spec* (today's tell colours are unchanged) |
| Arena (standalone duel scene) | A land duel takes the region's ground, smoke and skylight under the lit cloud; a tower duel takes the tier's row. Key from the closed sky, rim from the pyre behind the foe, fill from the coal | *built* |

## 3. Silhouette and proportions

| | Rule | State |
|---|---|---|
| Everyone | Head 0.86, bulk 1.1, height 0.96, hunch +4 degrees. People who carry ash on their backs | *built* |
| The heir | Wide fur mantle over the shoulders, cloak to the calf (cape length 1.1) with a burnt, uneven hem, the coal in an iron cage at the left hip. Dark iron, not silver; no blue anywhere | mantle, cloak, coal *built*; burnt hem *spec* |
| Foes of the land | Thin where the heir is broad: narrow shoulders, long limbs, bone-pale eye-line. Four of them are still one mannequin in four colours | *spec* (Stage 3) |
| Foes of the tower | Broad and burning: the tier's light in the eye-line and in one seam of the armour | eye-line *built*; seams *spec* |
| Villagers | Never helmed. Elder, alchemist and ranger hooded; the fisher in a wide hat; Nan in a headscarf; walkers bare, hatted or scarfed. Skin four tones between `#5E4A3E` and `#84705E`, hair four between `#1E1A18` and `#6E6A64` | *built*; they still carry a sword and a fighter's body |
| Gear tiers | Tiers cannot lean on hue. A tier is shape plus how much fire it holds: tier 1 none, tier 2 an ember seam, tier 3 a lit edge, tier 4 runes | *spec* (`docs/FIDELITY.md` 1.4) |

## 4. Material language

- **Matte and sooted.** Roughness 0.85, metallic 0.1 on every fighter surface. Nothing shines except a hot edge.
  *Built.*
- **The ember edge.** Every fighter is edged in ember on the side that faces a fire. It is the engine's own rim
  term (`rim` 1.0, `rim_tint` 0.75), which only shows where a light falls, so the pyre light and the coal draw it
  and it costs no draw call. Lane B1 drew it as a second pass that doubled every fighter's draws; `--look-rim` brings
  that pass back for comparison only. *Built.*
- **Self-light.** Fighters carry 42% of their own colour as emission so they never sink into the ground. *Built.*
- **Metal** reads as dark iron. **Cloth** is the one soft thing: the cloth shader's sway stays. **Stone** is soot
  with the region's stone colour; no moss, no colour in any texture.
- **Texture is grain only** (unchanged from V1 section 2): a luminance map coloured by the palette. The look does
  not need it: at Safe the ground and trees are flat colour and the look holds.
- **Emissives** are the only bright surfaces: windows, fires, eye-lines, the coal, the column.
- *Spec:* one fighter shader for the rig (Stage 3) with the edge term, the soot ramp and a burn mask built in.

## 5. Lighting and atmosphere

### 5.1 The land (*built*: `Look.env`, `Look.fx`, `Look.tick`)

| Light | Colour | Energy | Direction | Shadows |
|---|---|---|---|---|
| The closed sky (the engine's sun, repurposed) | `#A9B4CC` blended 35% to the region's skylight | today's day-night curve x 0.62 x the region's lift | fixed pitch, 62 degrees down: no sunrise, no long shadows | yes at Full, none at Safe |
| Ambient | the region's skylight | today's curve x the region's lift | flat | |
| The pyre | `#FF6A22` | 0.15 + 1.1 x nearness squared | from the tower toward the heir, 11 degrees down | none |
| The coal | `#FF8A3A` | 2.2, flickering by 0.2 | at the heir's left hip, reach 6.5 m | none |

- **Day and night** stay, as the closed sky growing and failing; the pyre and the coal do not change, so at night
  the land is lit by fire alone.
- **Fog is smoke:** density 0.009, denser than today's, in the region's smoke colour, 12% over the sky.
- **The sky** (replaces the overcast gradient): a sky shader with top `#121116`, the horizon in the smoke colour,
  cloud bands `#241F23` at 80%, and an ember glow `#FF5A14` in the tower's direction that lights the cloud bands
  from below. Glow amount 0.2 + 0.85 x nearness^1.5. It is redrawn only when a value moves visibly.
- **The frame's edge** is darkened toward `#3A2A24` by a multiply overlay that reads nothing from the screen.
- **Rain** keeps its fog and drops; rain colour goes to ash-grey (*spec*).
- **The walking camera** sits 0.5 m lower and aims 0.7 m higher than today's, so the sky and the column are in the
  frame while walking (today's shows mostly ground). *Built.*

### 5.2 Indoors (*built*: `Look.theme`, `Look.indoors`, `Look.coal`)

The tier's torches carry the tier's light (section 2.3); the "moon" stays as a weak cold fill from above; the heir's
white lantern becomes the coal (`#FF8A3A`, energy 1.9, 7.5 m). The Rookery, open to the sky, gets the lit cloud
overhead. Ash rides the camera (110 flakes; rising in the Foundry and the Pyre Court).

## 6. The signature effect: the pyre's column and the ash

| Part | Definition | State |
|---|---|---|
| The column | A 70 m by 420 m card of ember light standing from the tower's crown (116 m) into the cloud, additive, not fogged, always turned to the camera. Seen from every point on the land | *built* |
| The lit cloud | The sky's glow in the tower's direction (5.1) | *built* |
| Ash-fall | 220 flakes in a 36 m box that follows the camera, falling at 0.35 to 1.0 m/s with a slow drift; 3.5 cm quads; ash `#8A817A`; one in six is a live spark (`#FF6A1E` at double brightness). Everywhere, always | *built* |
| Embers on a hit | Every blow that lands throws live embers (the hit sparks, recoloured ember, 12 to 28 by weight) | *spec* (sparks are today's colour) |
| The burn-down | A fallen foe burns from the feet up to an outline of ash that the wind takes: a dissolve by the grain map with an ember front 3 cm wide, 1.2 s | *spec* (needs the Stage 3 fighter shader) |
| Footfalls | Ash kicks up at each step and hangs for a second | *spec* |

## 7. UI: type and frames

- **Type.** Cinzel 700 for the wordmark, screen titles, names and banners (it suits carved stone), at 26 ref px and
  up. Everything smaller, and every figure, is in a plain humanist face. Today that is the engine's built-in Open
  Sans, which needs no import; Alegreya Sans Medium (SIL OFL, about 40 KB) is the intended face and needs the Godot
  editor. *Built* in the land and tower menus (`LookUi.font`); the duel HUD is still all Cinzel.
- **Colour.** Bone on soot. White text becomes bone, the old gold becomes ember gold; warnings keep their hue. A
  6 px black outline at 80% under Cinzel, 4 px under body text.
- **Frames: no gold boxes.** A panel is a block of soot (`#141214` at 93%; a card at 86%) between two iron
  hairlines. A screen's panel has one ember hairline under its title band with a live coal at its left end. The card
  that is lit (chosen, equipped, current) turns `#2A1A14` and gets an ember rule along its foot with a coal at the
  right end. *Built* (`LookUi.box`).
- **The coal** (an ember dot with a pale core and a soft halo) is the one ornament: the end of a lit rule, the
  burning end of a wick. The old gold diamond is kept only as a counter (currency, dash pips), in ember gold.
- **Bars are wicks:** a thin track that burns down toward a coal at its live end. *Built* in the duel HUD (B1) and
  for gathering on desktop.
- **Buttons are thin iron rings** (2 px ring, a second faint ring 6 px inside). *Built* in the duel HUD (B1).
- **The title:** the wordmark in bone, set high and to the side the heir is not on (centred above the heir in a
  window narrower than 3:2), an ember rule under it that burns at its right end, one line of bone figures, and the
  prompt at the foot of the screen. Behind it the camera stands behind the heir and looks north to the Ashgrave.
  Nothing is written across the figure. *Built* for the land's title; the tower's and the duel scene's titles are
  still today's layout in the look's colours.
- **The map:** the land in its soot colours, water dark, the Ashgrave an ember mark. *Built* (recoloured only; the
  overprinting labels are a separate bug).
- *Spec:* icons for items and skills (none exist); the result and death screens; the dialogue box.

## 8. Motion feel: weight

Nothing here is built; animation is unchanged. These are the numbers for the lane that does it.

| | Rule |
|---|---|
| Starts and stops | Slow in, hard out: an attack's wind-up eases in over its first 40%; the strike ends on a hold of 0.06 s before recovery begins |
| Hit-stop | 1.5 x today's on a landed hit, 2 x on a perfect parry and an execution. Never on a miss |
| Cloaks and mantles | Lag the body by 0.12 s; the cloak's sway amplitude is 1.5 x today's and its speed 0.7 x |
| The camera | No bounce. A landed heavy blow pushes the camera 0.15 m along the blow and it returns in 0.25 s |
| Light | Fire flickers (the coal by 10%, torches by 15%, two sines that never line up). The world does not: no swaying trees, no pulsing UI except the one live prompt |
| Ash | Falls at walking pace or slower. A dash drags a wake of it for 0.4 s |
| Walk | The heir leans 4 degrees into a walk and 9 into a sprint; footfalls land on the beat of the stride and kick ash |
| UI | Screens cut in with no slide; a lit rule burns across in 0.15 s; nothing bounces or scales |

## 9. Desktop framing

Desktop is the owner's main way to play, in any window shape: a small, nearly square window (817x645) and full
screen (1920x1080) are both first-class. The phone is a supported lower-quality mode (section 10).

| | Rule | State |
|---|---|---|
| Duel camera | Keeps the 16:9 horizontal angle and lets the vertical angle grow in a narrower window (55 degrees at 16:9, 72 at 817x645, capped at 82), so both fighters are in frame at any shape | *built* (`Look.fov`, B1) |
| Land camera | 0.5 m lower, aim 0.7 m higher: the horizon sits near the middle of the frame, not in the top fifth | *built* |
| Input | Mouse and keyboard first. Thumb controls (the stick, DASH, the act disc) are drawn only when the device's main pointer is a finger (`Look.touch`: a touch screen whose primary pointer is coarse). In a duel on desktop the dodge, block, flask, SURGE, shot and spell discs shrink to half size in a cluster at the foot of the screen, each with its key under it, and a click lands where the disc is drawn (`Hud._hit_rects`) | *built* |
| Key hints | In place of a thumb button: the key in an iron ring and the word beside it, low and centred (E); the dash pips and "SHIFT dash" bottom left; a small key letter on BAG, MAP, SKILLS, QUESTS (I, M, K, J) | *built* |
| Duel hints | A, D, SPACE, Q, F, R, C under their discs, P under the pause mark; the prompts say "click" and name the key where a phone's say "tap" (`Look.tap`) | *built* |
| UI scale | The UI scales with window height today (1280x720 stretched). Cap the scale at 1.25 on windows taller than 900 px; anchor bars to a centred column no wider than 900 ref px | *spec* |
| Text | Nothing is drawn across a fighter or the heir. Region banners sit in the top fifth | title *built*; banners *spec* |

## 10. Safe quality (the phone)

The look is designed for desktop; the phone gets what fits. Safe keeps every colour, light, the sky, the column and
the UI, because none of them costs memory. Rules (*built*: `Look.lean()` is true when the level refuses textures):

| | Full | Safe |
|---|---|---|
| Ground and trees | grain textures, tinted by the palette | flat palette colour (as today's Safe) |
| Ash-fall | 220 flakes on the land, 110 indoors | 90 on the land, 40 indoors |
| Shadows | from the closed sky | none (as today's Safe) |
| Ember edge | the rim term | the same (no extra pass at either level) |
| The pyre light, the coal | on | on (unshadowed lights add no buffer) |
| The frame's edge | multiply overlay | the same (it reads no screen copy) |
| New textures, render targets, screen reads | none | none |

Hard rules for later lanes: the look may not add a texture, a viewport or a screen-reading shader at Safe; a new
effect must fit inside the `budget` limits of `docs/PERF_BUDGET.md` at Safe with the look on
(`AG_LOOK=a node tools/check.js budget`); and the look may not depend on anything Safe drops.

## 11. What it costs, measured

`AG_LOOK=a BUDGET_PRINT=1 node tools/check.js budget` against the same run without the variable, on this build, one
run each, 3 Dec 2026 (headless Chromium, software WebGL; the method and the limits are in `docs/PERF_BUDGET.md`,
"Budgets that fail the build"). Each cell is current, then Cinderlight. MB is 1,048,576 bytes.

**817x645, Full** (limit in brackets; **bold** is over it)

| Stop | malloc in use, MB | video memory, MB | draw calls |
|---|---|---|---|
| title | 58, 58.7 [62] | 19.4, 19.6 [21.5] | 342, **523** [430] |
| land-village | 61.8, 63.3 [66] | 21.7, 22 [24] | 424, 437 [530] |
| land-meadow | 63, 64.5 [67] | 21.3, 21.7 [23.5] | 191, 207 [250] |
| land-forest | 60.5, 62.1 [65] | 20.8, 21.2 [23] | 235, 260 [300] |
| land-marsh | 60.7, 62.2 [65] | 20.8, 21.2 [23] | 399, 382 [500] |
| land-quarry | 61.3, 62.9 [65] | 21.4, 21.8 [23.5] | 316, 270 [410] |
| land-ruins | 64.4, 68.7 [71] | 24.3, 27 [29] | 232, 240 [290] |
| land-ashlands (first run) | lost, 66.1 [70] | lost, 25.4 [28.5] | lost, 161 [190] |
| duel-solo | 66, **71.1** [71] | 24.2, 27.1 [28] | 544, **711** [700] |
| tower | 54.3, 56.9 [58] | 14.8, 15.8 [17] | 576, 594 [720] |
| duel-pack | 59.3, **62.5** [62] | 19.8, **21.4** [21] | 323, **522** [410] |

**844x390 at pixel ratio 2, Safe** (limit in brackets; **bold** is over it)

| Stop | malloc in use, MB | video memory, MB | draw calls |
|---|---|---|---|
| title | 57.8, 58.1 [62] | 13.5, 13.7 [15.5] | 214, **332** [270] |
| land-village | 61.6, 62.4 [66] | 15.8, 16.3 [18] | 315, 351 [430] |
| land-meadow | 62.8, 63.6 [67] | 15.7, 16.2 [18] | 244, 254 [310] |
| land-forest | 60.3, 61.1 [64] | 15.4, 15.9 [17.5] | 207, 215 [260] |
| land-marsh | 60.5, 61.3 [65] | 15.4, 15.9 [17.5] | 246, 260 [310] |
| land-quarry | 61.1, 61.9 [65] | 15.5, 16 [17.5] | 237, 246 [300] |
| land-ruins | 65.8, 65.3 [70] | 19.8, 18.9 [22.5] | 148, 155 [190] |
| land-ashlands | 64.4, 65.4 [69] | 19.6, 20.2 [23] | 108, 118 [140] |
| duel-solo | 67.2, 68.6 [71] | 19.8, 20.7 [22] | 496, 516 [630] |
| tower | 54, 54.9 [58] | 9.4, 10 [11.5] | 289, 297 [370] |
| duel-pack | 57.6, 58.6 [63] | 12.9, 13.5 [16.5] | 291, 324 [370] |

"Lost" is a stop the survey bot did not reach in that run (a foe caught it; the scenario allows two). Where the
second Cinderlight run lost a stop, the first run's reading is given.

What the numbers say:

- **Safe: no memory limit is passed.** The look adds 0.3 to 1.4 MB of malloc in use and 0.2 to 0.9 MB of video memory
  (ash particles, the column, the sky and edge shaders, the tables) at every stop but the Old Ruins, which read
  lower with the look on: their readings spread by more than that between runs of the same build
  (`docs/PERF_BUDGET.md`). The wasm memory
  stays at 96 MB at both levels.
- **Full: 0.7 to 1.7 MB more than that** (the Full difference less the Safe one, stop by stop), which is the plain body face (a second set of glyph textures and caches;
  Safe does not load it, and `--look-onefont` drops it at Full). With it, the two duel stops sat at or just over
  their malloc limits in one run of two (duel-solo 71.1 against 71, duel-pack 62.5 against 62 with 21.4 MB of video against 21; 69.0, and
  60.9 with 19.6, in the other run). If the look becomes the default, either the Full limits for those stops move by the measured amount
  under the rule in `PERF_BUDGET.md`, or the body face waits for Stage 4's savings. That is the orchestrator's call;
  no limit was changed here.
- **Draw calls: three stops pass their limits, for two reasons, neither of them the ember edge.** The title (523
  against 430 at Full, 332 against 270 at Safe) because its camera now looks across the vale to the Ashgrave where
  today's looks at the heir with the village behind the lens. The duels at Full (duel-pack 522, duel-solo 711)
  because the duel camera shows the 16:9 width in the 817x645 window (72 degrees against 55), so more of the place
  is on screen, and at Full each object is drawn again for the shadow. Everywhere else the look is within 46 draws of today either way, which is the run-to-run spread.
- Lane B1's second-pass edge cost a further 100 to 250 draws at Full (duel-solo 947, title 722, tower 800); the rim
  term replaced it.
- The flag itself costs nothing when off: the same build without `?look=a` passes `budget` and the three `pin`
  scenarios unchanged.

Not measured: 1920x1080, frame time on a real GPU, and any phone.

## 12. Golden shots

`docs/art/cinderlight/`, WebP, 0.74 MB in all. `<name>-1920.webp` is 1920x1080 and `<name>-817.webp` is 817x645, Full
quality, fresh save, headless Chromium (software renderer: edges are rougher than on a real GPU).

| Picture | What | Sizes |
|---|---|---|
| `contact-sheet.webp` | every 817x645 picture below on one sheet | |
| `title` | the title | both |
| `land-hearthvale`, `land-meadows`, `land-greywood`, `land-mirefen`, `land-scar`, `land-ruins`, `land-ashlands` | each region, framed toward the Ashgrave, HUD hidden, fixed time of day | both |
| `land-village-hud` | Hearthvale as played, with the desktop HUD | 817 |
| `tower-hall` | the Ash Gate, HUD hidden | both |
| `tower-tier2` to `tower-tier5` | the other four tiers as played | 817 |
| `duel-solo` | a duel on the land (Greywood Bandit at the wind-up), with its HUD | both |
| `duel-pack` | a pack duel in the arena (three Field Thralls), with its HUD | both |
| `duel-tower` | a guardian in the Foundry's arena, HUD hidden | 817 |
| `menu-bag`, `menu-map` | the bag and the map | both |
| `menu-skills`, `menu-quests`, `menu-shop` | skills, quests, the smith's shop | 817 |

To retake them: `python3 tools/build.py`, then

```bash
python3 tools/cinderlight_shots.py jobs /tmp/cl.json
node tools/look_shots.js --jobs=/tmp/cl.json --out=/tmp/cl --conc=2
python3 tools/cinderlight_shots.py pack /tmp/cl
```

`jobs ... --look=` (empty) makes the same list in the current look, for a side-by-side.

## 13. Where each part lives, and what is not restyled yet

| Part | Code |
|---|---|
| The flag, `?look=a`, Safe and touch tests | `Look.id`, `Look.lean`, `Look.touch` |
| Region and tier palettes | `Look.CINDER`, `Look.CINDER_TIERS`, `Look.tint`, `Look.theme`, `Look.arena_theme` |
| Sky, fog, the three lights | `Look.env` (called from `overworld_sky.gd`) |
| Column, ash, coal, frame edge, duel focus | `Look.fx`, `Look.tick`, `Look.indoors`, `Look.coal` |
| Figures: proportions, materials, eye-line, heir's gear | `Look.style`, `Look.scale_head`, `Look.fighter_mat`, `Look.eye`, `Look.dress` |
| Villagers' heads | `Look.npc`, `Look.head` (hooks in `overworld_places.gd`, `placeholder_visual.gd`) |
| Cameras | `Look.fov` (duel), `Look.cam_drop`, `Look.cam_lift`, `Look.title_yaw` (land) |
| Menus, title, land HUD | `look_ui.gd`; hooks in `world_hud.gd` (`_text`, `_box`, `_diamond`, `_draw_title`, `_draw_explore`, `_draw_dash`) |
| Duel HUD | `Look.ui*` hooks in `hud.gd` (B1) |

Not restyled, in rough order of how much they show (the list as it stands in the Build 22 candidate):

1. **Motion** (all of section 8), **the burn-down death**, ember hit sparks, footfall ash. Not built. One cheap part
   was: a broad figure's stride now follows its bulk, so the heir's feet slide 10% of his speed where they slid 20%.
2. **Props of the land** (houses, stalls, shrine, standing stones): one soot recipe everywhere, not per region; no
   new shapes.
3. **Sound.** Nothing.
4. **The body font** is the engine's fallback, not Alegreya Sans; no icons. At Safe every text is Cinzel (a second
   face is a second set of glyph textures).
5. **UI scale cap and bar column** on large windows; region banners still sit across the middle of the frame; the
   overlapping map and world labels (bugs listed in `docs/audit/VISUAL.md` section 7). The tower's and the stand-alone
   duel scene's titles.
6. **Looks B and C** are as lane B1 left them and can be removed when the owner approves the first restyled build;
   so can the classic look, one release later.

Done since this list was first written (lanes H1, I1 and J1): foe bodies, villagers and other players are the
characters of `docs/CHAR_PROOF.md` (no villager carries a sword); the duel HUD's small text is in the plain face and
its desktop discs are clicked where they are drawn; the result, death and pause screens, the tutorial hint and the
caption take the soot panel and the ember rule in place of gold boxes (dialogue, craft, perks and players already
did, and were checked one by one for Build 22: `docs/art/build22/`); a villager's bare face is plain, with none of
the KayKit features showing through.

## 14. For the owner to look at before the first restyled build

1. Is it too dark to play for an hour? The levers are the region's lift (section 2.2) and the coal's reach.
2. Is Hearthvale bright and warm enough against the rest?
3. The cold lights (teal in the Cisterns and Mirefen, pale blue in the Rookery): keep, or should every light be fire?
4. Villagers with heads and no helms: right direction?
5. The plain body face in menus against all-Cinzel.
