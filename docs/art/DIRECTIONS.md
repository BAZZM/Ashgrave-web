# Stage 2: three candidate art directions

Lane B1, 3 Dec 2026. **The owner picks; this document does not.** It ends with a recommendation and the reasons,
and says what would change it.

Each direction is original to Ashgrave: it starts from the Story Bible (the Burning, the closed sky, the pyre that
burns on the family's blood, the hearth lit from it, the names written in one hand), not from another game. Each is
implemented as a debug look, off by default, and rendered on the **same two scenes** at the owner's two window sizes.

![current and the three directions, two scenes, 1920x1080](contact-sheet.webp)

- `contact-sheet.webp`: current, A, B, C (columns) by overworld view and duel (rows), 1920x1080.
- `contact-sheet-817.webp`: the same at 817x645, the owner's small window.
- `extras-817.webp`: the duel with its HUD, the hero close up, and the Ashlands in each look.
- Single frames: `land-<cur|a|b|c>-<1920|817>.webp`, `duel-<cur|a|b|c>-<1920|817>.webp`.

**The two scenes.** Overworld: the heir on the north road at the ash line, the Ashgrave ahead
(`--golden=b1-land`, fixed time of day, no weather, fixed camera). Duel: a Greywood Bandit at the wind-up of its
first attack, frozen (`--at=-112,40 --g3duel=3.14 --g3foe=bandit --g3empty`). Both are the game's real scenes and
code, not a mock-up.

**Run a look yourself:** `python3 tools/build.py`, serve the folder, and add `--look=a`, `--look=b` or `--look=c` to
the game arguments (`node tools/look_shots.js` does it for a list of shots; `tools/look_shots.js` and
`tools/look_sheet.py` made every picture here). Without the argument the game is unchanged.

**What the debug looks are and are not.** They change, in code only: the palette of ground, trees, props and
fighters; sky, fog and lights; fighter proportions, edge treatment and one piece of hero gear; particles; the duel
HUD's bars, discs and text colours; and the duel camera's framing in a narrow window. They do not restyle the
tower interior or its arena, the menus, the villagers, the foes' bodies, the animation, or sound. The hero under
each look is still today's code-built mannequin: silhouette work in the tables below is mostly specification, with
one implemented piece per direction to show the idea. No new texture, font, model or other imported asset is used.

---

## A. Cinderlight

*The pyre is the only light in the world.*

**Rationale.** The Burning closed the sky two hundred years ago and the king's pyre has never gone out. So in
Ashgrave there is no sun to light anything: what you see, you see by fire. The land is soot and ash-grey shapes;
the Ashgrave stands on the northern horizon under a column of ember light that stains the cloud above it, and every
figure, tree and wall is edged in that light on the side that faces the tower. The heir carries a coal from the
hearth at the hip, which is why a foe's face can be seen at sword's length and no further. The further north you
walk the stronger and redder the light: the game's whole journey is drawn as a gradient you can read from any
screenshot.

| | Definition | In the debug look |
|---|---|---|
| Silhouette and proportions | Heavy and top-weighted: wide mantled shoulders, heads at about 85% of today's on bodies 10% broader, a slight forward hunch (people who carry ash on their backs). Cloaks to the calf with burnt, uneven hems. Foes of the land are thin where the heir is broad; the tower's are broad and burning. Villagers are bare-headed or hooded, never helmed | Bulk x1.1, hunch +4 degrees, head x0.86, height x0.96; the heir gets a fur mantle, a longer cloak, and the coal cage at the hip |
| Palette | Everything that is not fire sits in a soot range: saturation 0.15 or less, value 0.08 to 0.45. Fire is the only saturated hue (ember `#FF6A1E`, coal `#B8401C`, bone-white `#CFC6B4` for the eyes of the land's dead) | Ground, trees, props and armour desaturated to 25 to 30% and darkened; emissives pulled to ember |
| Palette by region (ground / shadow / accent) | Hearthvale `#4A463C` / `#22201E` / hearth gold `#FFCC66` (the one warm place). Meadows `#44463C` / `#201F1E` / straw `#B8A65A`. Greywood `#30362F` / `#141614` / ember through trunks. Mirefen `#353A38` / `#161A1A` / drowned teal `#4FA89A`, low. The Scar `#484440` / `#1E1C1B` / forge orange. Old Ruins `#3E3F45` / `#18191D` / bone. Ashlands `#3A3636` / `#120F10` / ember, everywhere | By rule from today's region colours (not yet hand-set per region) |
| Material language | Matte, sooted, rough 0.85: nothing shines except a hot edge. Metal reads as dark iron with ember caught on its rims. Cloth is the one soft thing. No visible texture colour; grain only | Roughness 0.85, metallic 0.1, a second pass that adds ember light at grazing angles on the side facing the tower |
| Lighting and atmosphere | Three lights with reasons: a cold, weak, high skylight (the closed sky); the pyre, a low orange light from the tower's direction that grows with nearness; the heir's coal (6 m). Fog is smoke: brown-black, denser than today, reddening toward the tower. The sky is dark cloud lit from below in the tower's direction | As described: unshadowed second directional light aimed from the tower, omni light on the heir, sky shader with an underlit band |
| Signature effect | **The pyre's column**: a shaft of ember light from the tower's crown into the cloud, visible from every point on the land, with ash falling everywhere and one flake in six still lit. In a duel: every blow that lands throws live embers, and a fallen foe burns down to an outline of ash | Column, sky glow and ash-fall are in. The burn-down death is not |
| UI type and frames | Bone text on soot. No boxes: a hairline ember rule under a title, and bars drawn as a wick that burns down toward an ember at its live end. Buttons are thin iron rings. Cinzel stays for names and titles (it suits carved stone); body text needs a plain humanist face, which is a new font import (about 40 KB) | Wick bars, ring buttons, bone and ember text in the duel HUD |
| Motion feel | Weight. Slow starts, hard stops, a long hit-stop; cloaks lag the body; ash kicks up at each footfall and hangs. Light flickers; the world does not | Not implemented (animation is unchanged) |

**Memory, measured** (same scene, same frame, Full quality, against the current look):

| Scene | Texture memory | Video memory | Wasm heap | Draw calls | Triangles |
|---|---|---|---|---|---|
| Overworld 1920x1080 | 25.59 MB, +0 | 27.61 to 27.95 MB, **+0.34** | 95.8 MB, +0 | 189 to 237, +25% | 49.0k to 67.7k |
| Overworld 817x645 | 12.24 MB, +0 | 14.27 to 14.60 MB, +0.33 | 95.8 MB, +0 | 163 to 209, +28% | 41.5k to 60.1k |
| Duel 1920x1080 | 35.69 MB, +0 | 37.65 to 37.98 MB, +0.33 | 95.8 MB, +0 | 317 to 427, +35% | 91.9k to 149.9k |
| Duel 817x645 | 14.59 MB, +0 | 16.55 to 16.88 MB, +0.33 | 95.8 MB, +0 | 284 to 447, +57% | 83.4k to 156.7k |

The added video memory is vertex buffers (the ash particles, the column, the hip coal). The added draw calls are
the ember-edge pass, which draws each fighter part a second time; merged into one fighter shader it costs none.
At 817x645 part of the rise in every look is the wider duel framing (more of the forest is on screen).

**Risks.** It is dark: a whole session in it could tire the eye, and it will band on poor screens; the value
floor, the coal light and a brighter Hearthvale are the levers. Orange on black is a familiar pairing in fantasy
games, so the *shape* of the idea (the column on every horizon, light from one direction) must carry the identity,
not the colours.

---

## B. The Ash Ledger

*The world as the family's own record of it: ink, ash-grey paper, and one red thread.*

**Rationale.** The story's central object is a list. The First Vow holds the oath and the heirs' names in one
hand; the altar carries thirty names; the gate repeats the family name; six letters come down "To my heir".
Ashgrave's history exists as something written and re-written by one family, so this direction draws the game as
the pages of that ledger: ink line on paper the colour of ash, flat blocks of tone, one rubbed-in spot colour per
region, and oath red kept for the bloodline alone. The sky is the blank of the page. The heir is the one red mark
on it, carrying the names up the stair on a banner.

| | Definition | In the debug look |
|---|---|---|
| Silhouette and proportions | Cut-out, heraldic, flat-reading: big helms (about 112% of today's) with a distinct crest per kind, long narrow tabards, hard angular cloaks. Shapes are designed as black silhouettes first. A foe's kind is told by its crest and its tabard's device, like a row of woodcut figures | Head x1.12, a tabard on every fighter, an ink line round every part; the heir carries a ruled, swallow-tailed red banner on a back pole |
| Palette | Paper `#D8D0BF`, ink `#1B1819`, two greys, one spot colour per region, and oath red `#A3261C` for the heir, blood and the Regent only. Nothing else | As listed |
| Palette by region (spot colour on paper) | Hearthvale ochre `#B9893A`. Meadows straw green `#8C9A4A`. Greywood moss `#4F6B4A`. Mirefen verdigris `#3F7A78`. The Scar rust `#A0603A`. Old Ruins slate violet `#6A6488`. Ashlands ember `#C4521E`. Tower tiers: one spot each on black paper (the page inverts inside the Ashgrave) | Ground is paper washed 20% with the region's spot; canopies keep a muted leaf hue |
| Material language | No highlights, no metal: two or three flat tones per surface with a hard step between them, shadow as a flat darker wash. An ink outline on everything built or alive; none on the ground. Paper tooth over the whole frame | Toon shading with no specular, outline by a pushed-out back-face pass, a multiply overlay of grain and faint laid lines (it reads nothing from the screen, so it costs no buffer) |
| Lighting and atmosphere | High, flat, pale: light exists to separate tones, not to model form. Distance is paper: far things lose their ink and become a wash, so the Ashgrave is always a pale tower-shaped stain at the top of the page. Night is the same page in negative | Linear tonemap, fog the colour of the paper, the tower as a wash |
| Signature effect | **Ash is ink.** Whatever dies or burns breaks into flecks that blow off the page; hits land as a brushed stroke; and the count is kept on screen as tally marks, with the ledger itself (thirty names, one hand, yours added) as the result and death screens | The banner, the tally bars and drifting flecks are in. The break-up, strokes and ledger screens are not |
| UI type and frames | Dark text on paper, ruled lines, tally strokes, a red initial. Cinzel works for headings as engraved capitals; the body text wants a hand or a humanist serif, which is a new font import. Panels are pages, not boxes | Ink text with a paper halo, ruled bars with tally marks, paper discs with an ink ring |
| Motion feel | Held poses and quick changes: fewer in-betweens, a smear on a fast blade, a two-frame settle. Things appear as if drawn in: a stroke, then the fill | Not implemented |

**Memory, measured:**

| Scene | Texture memory | Video memory | Wasm heap | Draw calls | Triangles |
|---|---|---|---|---|---|
| Overworld 1920x1080 | 25.59 to 22.25 MB, **-3.34** | 27.61 to 24.27 MB, **-3.34** | 95.8 MB, +0 | 189 to 326, +72% | 49.0k to 61.6k |
| Overworld 817x645 | 12.24 to 8.91 MB, -3.33 | 14.27 to 10.92 MB, -3.35 | 95.8 MB, +0 | 163 to 286, +75% | 41.5k to 56.4k |
| Duel 1920x1080 | 35.69 to 32.69 MB, -3.00 | 37.65 to 34.93 MB, -2.72 | 95.8 MB, +0 | 317 to 594, +87% | 91.9k to 171.8k |
| Duel 817x645 | 14.59 to 11.59 MB, -3.00 | 16.55 to 13.83 MB, -2.72 | 95.8 MB, +0 | 284 to 620, +118% | 83.4k to 176.7k |

The saving is plain: this look loads no ground or tree grain at all (the same saving Safe quality has today), so
the phone's Safe mode and the desktop would look alike. The cost is draw calls: the ink line draws every outlined
object twice. That is the price of doing the line with no extra buffer; the other way to draw it (finding edges on
the finished frame) was avoided because it needs a full-screen copy, about 8 MB at 1920x1080.

**Risks.** The most work to do well: every prop needs a deliberate shape because the line shows everything, boxes
with hard corners leave gaps in the line (visible on the stall in `extras-817.webp`), and it needs a second font.
The pale ground makes the heir read instantly but leaves little room for the telegraph and hit effects, which must
be redesigned in ink and red. It is the furthest from what the game is now.

---

## C. Hearth and Hoar

*Warmth is the only colour, and you are carrying it.*

**Rationale.** "While one of us tends the fire, none of us need burn." The pyre keeps two brothers alive and one
vale warm; put it out and Hearthvale "gets winter". This direction makes that bargain visible: the world beyond a
fire's reach is cold, hoar-frosted and blue-grey, and colour exists only in the pools of light round the hearth, a
cooking fire, the tower, and the heir, who walks in a circle of thawed ground under a lantern lit from the hearth.
Hoar frost lies on everything that faces the sky and melts where your light falls, foes included.

| | Definition | In the debug look |
|---|---|---|
| Silhouette and proportions | Tall and narrow: bodies about 7% taller and 12% slimmer, small heads (about 84%), long cloaks, long blades. A line of descendants, not a tank. The heir's silhouette is the lantern on a crook above the shoulder; foes of the land are the same tall figures bent and rimed with frost | Height x1.07, bulk x0.88, head x0.84, blade x1.12, cloak x1.25, lantern on a crook |
| Palette | Two poles. Cold: slate `#566684`, hoar `#7A88A0`, night `#1E2538`. Warm: amber `#FFB45E`, coal `#D07A2A`, lit earth `#8A5A3A`. A surface takes its colour from which pole lights it; nothing is coloured in its own right | World tints pulled 35 to 45% toward hoar; warm light restores colour near the heir |
| Palette by region (cold ground / what the light finds there) | Hearthvale `#5A6658` / green-gold grass, the one region mostly lit. Meadows `#566260` / dry straw. Greywood `#3E4C5E` trunks blue-black / russet leaf litter. Mirefen `#46545C` / black water, green reed. The Scar `#5C6068` / rust ore. Old Ruins `#555A6C` / pale stone, gold leaf. Ashlands `#646A78`, ash lying like snow / black ground under it | By rule from today's region colours |
| Material language | Soft and matte, lit in gradients: no outlines, no hard highlights. Frost is a pale layer on up-facing surfaces; warm light removes it. Emissive cores (lantern, hearth, eyes) are the only bright things | A second pass adds frost on up-facing ground and armour outside about 7 m of the heir; roughness 0.7 |
| Lighting and atmosphere | Permanent blue dusk under the closed sky; a cold key low from one side; the heir's lantern (13 m, warm, flickering); fires as islands. Fog is cold and pale. The sky has slow dark cloud and one warm tear over the Ashgrave | As described |
| Signature effect | **The thaw.** The ground thaws in a circle round the heir and re-freezes behind; the lantern is the health bar's twin (it gutters and the circle shrinks as you are hurt; at one hit left you fight in the dark). A foe killed breathes out a little warmth; a dead heir's lantern is what the next heir picks up | The thawed circle, the lantern and its light are in. Tying it to health is not |
| UI type and frames | Light text, rounded soft-edged bars with a warm halo; health is drawn as fire, the foe's as frost. Cinzel is acceptable for titles but is harder than this look wants; a softer serif would be a new font import | Rounded haloed bars, amber health, frost-blue foe health |
| Motion feel | Flow: cloaks and the lantern swing, light breathes, ash drifts like snow. Blows are quick and quiet; the drama is in the light changing | Not implemented (the lantern's light flickers) |

**Memory, measured:**

| Scene | Texture memory | Video memory | Wasm heap | Draw calls | Triangles |
|---|---|---|---|---|---|
| Overworld 1920x1080 | 25.59 MB, +0 | 27.61 to 27.95 MB, **+0.34** | 95.8 MB, +0 | 189 to 255, +35% | 49.0k to 73.8k |
| Overworld 817x645 | 12.24 MB, +0 | 14.27 to 14.60 MB, +0.33 | 95.8 MB, +0 | 163 to 224, +37% | 41.5k to 65.0k |
| Duel 1920x1080 | 35.69 MB, +0 | 37.65 to 37.98 MB, +0.33 | 95.8 MB, +0 | 317 to 436, +38% | 91.9k to 154.8k |
| Duel 817x645 | 14.59 MB, +0 | 16.55 to 16.88 MB, +0.33 | 95.8 MB, +0 | 284 to 453, +60% | 83.4k to 159.7k |

The extra draw calls are the frost pass, which draws the ground chunks and each fighter part a second time; in a
finished version frost belongs inside the ground and fighter shaders and costs none.

**Risks.** A lone figure with a lantern in a blue, snowy dusk is a picture other games have made; of the three
this is the one a stranger is most likely to place somewhere else. It is the gentlest of the three, which may be
wrong for a story about feeding a fire with a family. Its best idea, light as health, is a game-design change as
much as an art one.

---

## How the measurements were taken

`node tools/look_shots.js` with `"perf": true` reads the game's own `PERFLOG` line (Godot's monitors:
texture memory, video memory, buffer memory, draw calls, primitives; the wasm heap from the page) a few seconds
after each scene has settled, in the same frozen frame the picture shows. Headless Chromium, software renderer,
Full quality, fresh save, 3 Dec 2026. The heap reads 95.8 MB in all sixteen runs: it grows in steps and none of
the looks crossed one. Texture memory differs between window sizes because the frame buffers are counted in it.
Not measured: frame time on a real GPU (the test machine has none), and anything on a phone.

## What the three have in common (and would be worth doing whichever is picked)

1. **The Ashgrave is visible from the land.** All three put the tower and its fire in the sky of every northward
   view. This is the cheapest identity the game has and it is free.
2. **Every light has a source in the fiction** (pyre, hearth, carried coal or lantern).
3. **The heir stops being blue and silver.** Fire colours or oath red belong to the bloodline.
4. **Ash is in the air.**
5. **The duel is framed for the window it is in** (`Look.fov`): in the owner's 817x645 window the current look
   crops the hero out; all three looks keep both fighters in frame.
6. **Flat colour is enough.** None depends on a texture, so the phone's Safe mode keeps the look.

## Recommendation

**A, Cinderlight**, with the owner's eyes on two things before saying yes: whether it is too dark to play in for an
hour, and whether Hearthvale should be clearly brighter than the picture here (I think it should: the vale is what
the fire buys).

Why A:
- It is the direction most directly made of the story: the fire is literally what you see by, and the walk north
  is a walk up a gradient of light. Nothing in it needs explaining.
- It answers the audit's worst findings in one move: the landmark that cannot be seen, light with no source, no
  colour rule, nothing in the air.
- It keeps and sharpens two of the three existing signatures (the closed sky becomes a sky lit from below; faces
  in shadow become a helm with one line of fire in it) and gives the third a reason (small heads on heavy bodies).
- It is the least work to bring to the whole game: the tower's interior already looks like it. It asks for no new
  font before it can ship and no redesign of every prop.
- Cost: +0.3 MB of video memory, no textures, and draw calls that go away when the edge light moves into the
  fighter shader.

Why not B first: it is the most distinctive of the three in a single screenshot and the cheapest in memory, and if
the owner's first reaction to the sheet is "that one", it is a legitimate choice. It is also the largest job, the
furthest from the current game, and the one where a half-finished version looks worst.

Why not C first: its picture is the least Ashgrave's own. Its best part, the carried light, can live inside A (the
coal at the hip already does a small version of it).

What would change this recommendation: the owner finding A oppressive at play length; a wish for the game to be
lighter in mood than its story; or frame-time measurements on the owner's desktop showing the second light or the
ash particles cost more than they look.

## If a direction is picked: what Stage 2 still owes

The written bible (`docs/ART_BIBLE.md`, with today's kept as `ART_BIBLE_V1.md`): hand-set region palettes in place
of the rule-derived ones; the tower tiers and the arena; villagers without helms; five foe bodies redesigned to the
silhouette rules; the menus and the map; the death and result screens; the motion rules applied to the clips; and
the look's Safe-quality form on the phone.
