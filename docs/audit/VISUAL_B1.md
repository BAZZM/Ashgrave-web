# Stage 0 visual audit

> Second, independent visual audit (lane B1, 3 Dec 2026), written alongside the one in `docs/audit/VISUAL.md` without seeing it. It is the audit the three directions in `docs/art/DIRECTIONS.md` were built from. Its pictures are in `docs/audit/visual/`. The two agree on the main causes (one mannequin figure for everyone, a default grey sky and light, the tower lost in fog, a stock menu kit).

Lane B1, 3 Dec 2026. Every picture here was taken from the `dev` build (81eceaa, Build 20 plus the flag-only rig work)
in headless Chromium at the owner's two desktop sizes, **817x645** (the small, nearly square window) and **1920x1080**,
and at phone size (844x390) only where the phone differs. Full quality, fresh save. I looked at every picture; the
sheets in `docs/audit/visual/` are the ones the notes below point at. The owner's own screenshots
(`docs/audit/owner/`) agree with these in every respect that both show.

How to retake them: `python3 tools/build.py`, then `node tools/look_shots.js --jobs=FILE.json --out=DIR` (a job is a
window size, game arguments and what to wait for; the header of the tool has the format), and
`python3 tools/look_sheet.py sheet ...` for the sheets. The game arguments used are the existing debug ones:
`--golden=<name>`, `--shot-when=<screen>`, `--at=X,Z`, `--wild=<foe>`, `--kind=guardian --floor=N`, `--pack=2`,
`--goldequip=<items>`, `--g3duel=YAW` (with two additions from this lane: `--g3foe=<foe>` and `--g3hud`).

Limits of these pictures: the test browser draws with a software renderer, so edges are a little rougher than on a
real GPU; nothing was looked at on a phone; the arena behind every foe in sheet 04 is the Ash Gate's, because the
debug arguments that pick the foe are read after the arena is built (the tower's own tiers are in sheet 05).

## The verdict in ten lines

1. **One composition everywhere.** Every region is a flat, single-colour ground plane under grey fog with small props
   scattered on it. Regions differ by ground tint and by which lathe-turned prop is scattered. Hide the place name and
   Hearthvale, the Meadows and Mirefen are the same picture.
2. **The Ashgrave, the game's one landmark, cannot be seen.** From the village it is a faint grey rectangle; from
   the Meadows it is fogged out; its pyre (a small orange ball at the top) is cropped by the camera at every distance.
   Nothing in a land screenshot says "there is a burning tower north of here".
3. **The hero is a toy knight.** Silver plate, blue cape, blue plume, heater shield: the default "knight" of any
   low-poly kit, and brighter and cleaner than anything else on screen. No ash, no fire, no family.
4. **Every foe is the same mannequin recoloured.** Nine land foes and all the tower's guards, elites and guardians come from five body
   styles; four foes (Bandit, Poacher, Hexer, Seer) are one silhouette in four colours. Horns are the only shape
   that separates a boss from a grunt.
5. **Lighting is the engine's default overcast.** One dim key, flat ambient, grey distance fog. No light has a source
   you can point at except the tower's torches. The fire the story is about lights nothing.
6. **Colour has no rule the eye can read.** Grass green, sky grey, UI gold, hero blue, enemy trails yellow, telegraph
   orange, purple warnings. Fire-orange, the one colour the fiction owns, is spent on touch-button rings and hit text.
7. **The UI is black boxes with a 1 px gold line and one all-caps display font, down to about 10 px.** It could be any dark-fantasy
   mobile game. Body text in Cinzel small caps is hard to read at both desktop sizes.
8. **It is laid out for a phone held sideways, on a desktop.** In the 817x645 window the duel camera crops the hero
   off the left edge, and a joystick, DASH, dodge, block and flask buttons sit over the scene at thumb size although
   the owner plays with keys and a mouse.
9. **Almost nothing moves or is left behind.** No ash in the air (in a land named for it), no smoke, no embers
   outside the arena, no footprints, no weather except occasional rain. Hits have sparks; deaths have nothing of the
   world's fiction in them.
10. **What is worth keeping:** the overcast premise, the hidden faces, the telegraph ring's clarity, the code-built
    helm and gear system (five gear sets already change the silhouette), the tower tiers' strong single-hue lighting,
    and the tone of the writing, which the pictures do not yet live up to.

## Sheet by sheet

### 01 and 02: the land (`visual/01-land-817.webp`, `visual/02-land-1920.webp`)

Hearthvale, the Meadows (standing stones), Greywood, Mirefen, the Scar, the Old Ruins, the Ashlands, the bridge; then
1920x1080 of the same, the water edge, a house wall, the ground at a grazing angle.

Generic:
- **Ground.** A plane with a faint grain. No paths worn by use, no fields, no fences, no walls, no graves, no stream
  banks; the road is a brown smear blended into the grass. The Scar is brown ground with brown boulders; the Ruins
  are grey ground with grey boxes; the Ashlands are grey ground with black spikes.
- **Props.** Every tree is the same lathe ball on a stick (oak) or cone (pine); the dead trees of the Ashlands and
  the Ruins are the same spike. Houses are a box, a pyramid roof, a door rectangle and one white glowing square for a
  window (`gold-wall-close`): the least finished thing in the game, and it is the home the story is fought for.
  The hearth, the object the whole oath is about, is a yellow ball on a grey disc.
- **Fog and sky.** Flat grey to the horizon in every region by day. The sky has no cloud shape, no direction, no
  light in it. "Always overcast" reads as "no sky was made", not as a choice.
- **Light.** Trees cast hard shadows from a sun the sky does not show. Fires (hearth, fisher's fire) light a
  2 m patch of grass and nothing else.
- **Scale and density.** At 1920x1080 the emptiness shows: a wide green floor with eight objects on it.
- **Greywood** is the best of the regions (dense trunks, real shadow shapes, a darker floor), and still reads as
  "low-poly forest" because the canopy green is the kit green.

Worth keeping:
- The textured ground and tree grain are quiet and do not fight the shapes.
- Greywood's shadow pattern; the Ashlands' ember-lit dead trees and ember veins (small, but the only place the
  land glows); Mirefen's reeds and warm road against cold ground.
- Region fog colours already differ slightly; the idea of a colour script per region is right, it is only too timid.

### 03: the hero and the people (`visual/03-hero-npc.webp`)

The hero in starting gear, the Warden set, the Duelist set, a greatsword build, a storm build; Elder Maren, the
Smith, the Trader, Sister Wren, Old Tam, Warden Isolde as the player meets them.

Generic:
- Starting hero: chrome-white armour that mirrors nothing, royal blue shield with a pale boss, blue cape. This is the
  figure on the title screen and in every land screenshot.
- Proportions are a toy soldier's: ball joints at elbow, knee and fist; sausage limbs; a round helm. Nothing is
  exaggerated on purpose, so nothing is remembered.
- The people of the vale are the same armoured mannequin at 60% brightness with a floating name. Elder Maren, two
  hundred years old and the centre of the plot, cannot be told from a guard at 817x645. Nobody has a robe, a
  stoop, a tool, a child, an age.
- Faces: a helm with a glowing slit on everyone, villagers included. On fighters this is a signature; on a
  fisherman it is a missing character.

Worth keeping:
- Gear already changes the silhouette: the Warden set (dark plate, spikes, tower shield, fin helm, orange) and the
  Duelist set (bare-headed leather, buckler, half cape) are told apart at a glance, and blades change length and
  colour. The system is right; the default set is the weak one.
- The cape and tabard cloth shader (it sways and has a ragged hem) is the one material with character.

### 04: foes (`visual/04-foes.webp`)

Field Thrall, Greywood Bandit, Greywood Poacher, Bog Wight, Mire Hexer, Stone Brute, Ruin Keeper, Ruin Seer, Pyre
Guard; an Ash Thrall, a Sworn Maul; the five guardians (Cinder Warden, Ashbound Duelist, Gravemaul, Keeper of the
Grave Gate, the Hollow Regent). All at the wind-up of an attack, HUD on.

Generic:
- Five bodies: knight (Thrall, Ruin Keeper, Ash Thrall, Cinder Warden), duelist (Bandit, Poacher, Hexer, Seer,
  Ashbound Duelist), brute (Stone Brute, Sworn Maul, Gravemaul), sentinel (Bog Wight, Keeper of the Grave Gate),
  boss (Pyre Guard, Hollow Regent). A bog-dead wight and a tower gatekeeper are the same model; a hexer is a bandit
  in purple.
- The dead (Thrall, Wight), the living (Bandit, Poacher), the stone (Brute) and the burning (Pyre Guard) are all
  polished plate armour. Nothing is rotten, drowned, cracked, charred or on fire.
- The Hollow Regent, the child-king at the top of the story, is a horned armour with a cape: the stock final boss.
  The Drowned Crown is child-sized; the figure is not.
- The strike trail is a flat yellow wedge (large on the Maul and Gravemaul) with no relation to the weapon's element.

Worth keeping:
- Scale steps (1.1 to 1.5) do read; the Brute's bulk and hunch is the one body with posture.
- The eye-slit glow in the enemy's accent colour is a good, cheap identity mark.
- The telegraph (ring that closes, arrow, DODGE / CANNOT BLOCK) is clear at every size. Keep its logic; restyle its
  line weight and colour.

### 05: duels in the arena, the result screen, the tower (`visual/05-duel-tower.webp`)

Solo duel at 1920x1080 and phone size; a pack duel (three Thralls) at both desktop sizes; the Keeper of the Grave
Gate at 1920x1080; the victory screen; the tower hall and three tiers with the HUD.

Generic:
- The arena is a disc with ten square pillars and five glowing balls for torches, the same in every tier. It has no
  door, no stair, no sign of whose hall it is.
- In the pack duel the two waiting foes are the same model as the one being fought, in the same pose.
- The tower interior is boxes with one hue per tier. Corridors have no ceiling detail, no doors, no stairs, no
  inscriptions on the walls although the text has them.
- The victory screen is centred text on a dimmed frame with one outlined row. Nothing of the bloodline, the count,
  the letters: the story's best device (the ledger of heirs) never appears on a screen.

Worth keeping:
- **The tower's light is the best lighting in the game**: one saturated hue per tier (rust, teal, slate blue), deep
  shadow, a visible light source. This is the only place the game already looks like somewhere.
- Warm torch against cool moonlight in the arena; the drifting embers.
- At 16:9 the over-the-shoulder duel framing is good: hero's back as a dark frame, foe lit in the centre.

### 06: screens (`visual/06-menus.webp`, `visual/title-1920.webp`)

Title, map, skills, quests, gear, the Smith's shop, crafting, the trader, perks, players, a conversation.

Generic:
- One font, Cinzel 700, for everything, in all capitals, down to rows of stats and recipes about 10 px tall at 817x645. It is a title
  face; as body text it is a wall of small caps.
- Frames are a black rectangle with a 1 px gold line; buttons are the same rectangle. No icons anywhere: gear,
  skills, materials and quests are text rows.
- The map is a blurred colour blob per region with labels on top; "Hearthvale" and "Hearth" overlap (also in the
  owner's shot). It is the one screen that could carry the world's history and it is a debug view.
- The title is the word ASHGRAVE in gold over the hero standing in a field. The tower is not in it.
- Layout: panels are anchored for 1280x720. At 817x645 the gear panel leaves the model squeezed at the left and at
  1920x1080 everything is simply larger; nothing uses the extra room.

Worth keeping:
- Gold on near-black is legible and the place-name banner entrance ("HEARTHVALE") has presence.
- The gear screen showing the hero turning beside the list is the right idea.
- The dry voice of the text ("Before I send you north, ask Brannoc what came back down the stair").

### 07: duels on the land, where most fights happen (`visual/07-landduel.webp`, `visual/landduel-greywood-817.webp`, `visual/landduel-greywood-1920.webp`)

Bandit in Greywood at all three sizes; Thrall in Hearthvale, Pyre Guard in the Ashlands, Bog Wight in Mirefen,
Stone Brute in the Scar, Ruin Keeper in the Ruins at 817x645.

Generic:
- A land duel is the land with two figures closer to the camera. No ring, no change of light, no weather, no sound
  made visible; the fight has no stage.
- The silver hero against grey fog and the grey-green foe against green trees: the two fighters are the least
  saturated things in a Greywood frame.

Worth keeping: the fight happening where you met the foe, with deer still walking in the background, is a real
strength. A direction should light the fight, not move it.

### 08: the rigged hero behind `--rig` (`visual/08-rig.webp`)

The KayKit knight with the game's gear mapping (stages R1 and R2, off by default).

- Seen in the same three golden cameras as the code-built hero, it is a rounder, smoother version of the same
  figure: white plate, blue heater shield, blue plume, and a pale blue band for a visor where the code-built helm
  has a dark slit. The limbs are fuller and the hands and feet larger; the read is still "starter knight from a
  low-poly pack", and shown without the HUD nothing in it says Ashgrave. That is the test in the owner's brief, and
  the rig alone does not pass it.
- The blue visor band is a step back from the shadowed slit: it gives the helm a friendly face.
- These are stills; I did not judge its animation.
- If a direction is chosen that keeps rigged characters, the pack body needs new proportions, new materials and
  new gear silhouettes, not a tint.

## Desktop framing (the owner's main way to play)

| Problem | Where it shows | Cause | Fix a direction should carry |
|---|---|---|---|
| Hero cropped off the left edge in a duel | `landduel-greywood-817`, owner's `desktop-03` | The duel camera keeps a 55 degree vertical field of view; the hero stands 36 degrees left of the view axis, inside the 43 degree half-width of a 16:9 window and outside the 33 degree half-width of an 817x645 one | Keep the 16:9 horizontal angle and let the vertical angle grow in narrower windows (done in the debug looks, `Look.fov`: 72 degrees at 817x645; both fighters are in frame, see `docs/art/`) |
| Thumb-sized touch buttons on a desktop | every HUD picture | The HUD always draws the joystick, DASH, dodge, block, flask and SURGE discs at 88+ px | Draw them only when the last input was a touch; show small key hints for keys and mouse |
| The HUD scales with window height only | 1920x1080 pictures: top bars and 170 px discs | 1280x720 design size stretched | Cap the UI scale on large windows; anchor bars to a centred column of fixed width |
| The land camera shows mostly ground | every land picture at both sizes | Follow camera pitched down at a flat plane; the horizon sits in the top fifth | Lower the pitch a few degrees and raise the look-at point so the sky and the tower are in frame while walking |
| The tower's top is never on screen | `gold-road-wide`, Ashlands pictures | Same camera; the pyre is at 116 m | Any direction that uses the pyre as a signature needs it visible: a column of light, a lit sky, or both |
| The title's text sits on the hero | `06-menus` title at both sizes: TAP TO BEGIN is drawn across the hero's legs, the BLOODLINE / COMBAT line just above the plume | Fixed centred layout over a centred figure | Put the figure off centre (or the text in a column beside it) and put the tower behind |
| Phone (Safe) | `01` village at 844x390 | The same picture, smaller; flat ground and flat trees at Safe | Any direction must survive flat colour: the look cannot depend on textures |

## The three existing signatures

**Always-overcast sky: keep, and sharpen hard.** It is the best-founded choice in the game: the Burning left the
sky closed (Story Bible, section 2). Today it is drawn as an empty grey gradient, which reads as a missing sky. A
closed sky needs to be *about* something: cloud with weight and direction, and the one thing under it that makes
light, the pyre. Whichever direction is picked, the sky should show where the Ashgrave is from anywhere on the map.
Drop the idea that overcast means grey: it means no sun, which leaves the fire as the only warm light there is.

**Faces in shadow: keep for fighters, sharpen; drop for the people of the vale.** On an heir and on a guardian a
closed helm fits the fiction exactly (guardians treat the heirs as "one person in a new face"; thirty heirs, one
armour reforged). It should become deliberate: the helm's inside is black, and the only thing in it is a line of
light whose colour says what the wearer is. But a helm on the Elder, the Smith, the fisherman and Sister Wren
throws away the only six characters the land has. Villagers need hoods, hats, hair, a bare head in profile; their
faces can stay simple or turned away, not armoured.

**Heads at 85%: undecided by itself; it must follow the direction.** It only exists on the flag-only KayKit rig,
where it makes the toy proportions a little more adult and nothing more. It is too small a change to be a
signature: nobody will notice 85%. Either go far enough to be a style (around 80%, on taller or heavier bodies, as
directions A and C in `docs/art/DIRECTIONS.md` do) or go the other way and make the helm the largest, most readable
shape on the figure (direction B, 112%). Keeping 85% on stock KayKit bodies is the one option I would drop.

## What this means for Stage 2

The look is generic for reasons that cost almost no memory to change: where the light comes from, what colour is
allowed where, what the sky shows, how a figure's edge is drawn, what hangs in the air, and what the hero carries.
None of the findings above needs a bigger texture or a denser mesh. `docs/art/DIRECTIONS.md` takes three different
answers to those questions and renders each on the same two scenes.
