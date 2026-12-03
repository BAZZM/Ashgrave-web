# Visual audit: what makes Ashgrave look generic (Build 20, `dev`)

Stage 0 critique for the art-direction stage. Based on all 91 pictures in `docs/audit/shots/` and the owner's two desktop shots in `docs/audit/owner/` (cited as `owner/...`). Every picture was opened and looked at. Colours given as `#hex` were measured from the pictures (average of a patch); S is saturation (how colourful, 0 to 1), V is brightness (0 to 1). Nothing here comes from the code or from what the docs say should be there.

## 1. Verdict

**The owner is right.** With the HUD hidden, no picture says "Ashgrave" except the ones that happen to include the tower, and those say "a game with a tower in fog". The four causes, biggest first:

1. **Everyone is the same mannequin knight (about 40% of the problem).** The hero, the villagers, all nine wild foes and every tower foe are one jointed figure made of balls and tubes with a bucket helmet, recoloured, with two or three bolt-ons (horns, shoulder spikes, a cape). A "bandit", a "poacher", a "seer" and a "bog wight" are all knights in plate (`foe-bandit`, `foe-poacher`, `foe-seer`, `foe-wight`). The hero is a silver knight with a blue shield and a blue plume, the most common hero in the genre (`hero-starting-gear`). The duel is the game and the fighters fill the frame, so this weighs most.
2. **The light and the sky are a default (about 25%).** The day sky is one flat grey card with no cloud, sun, gradient or horizon: `#898F8D` in four different places (`land-02-meadows-wide-nohud`, `land-08-lake-shore-nohud`, `land-09-tower-road-wide-nohud`, and `#90908D` in `land-01-hearthvale-wide-nohud`). One colourless light; shadows are the same hue as the lit ground, only darker (grass lit `#557254`, shaded `#384E3D` in `land-03-greywood-wide-nohud`). The air is empty: not one particle of ash, dust, mist or ember in any land or tower picture.
3. **The world is made of first-draft shapes (about 20%).** Houses are a box with a roof, a dark rectangle for a door and a flat white square for a window (`land-01b-village-wall-nohud`). Trees are a ball on a stick or three stacked cones (`land-03-greywood-wide-nohud`, `land-03b-greywood-conifers-nohud`). Ruins are grey blocks (`land-06-ruins-play`). The tower inside is box corridors (`tower-01-tier1`). Nothing is built in a way only this game would build it.
4. **The menus are the stock "dark fantasy" kit (about 15%).** One font (Cinzel, a Roman-inscription face) in small capitals for everything, near-black panels with a one-pixel gold line, no icons, no pictures of items, no ornament but a diamond (`menu-skills`, `menu-craft`, `menu-bag`).

### Against the November art bible

| The bible meant | The pictures show |
|---|---|
| "Ash and ember": dim, low-colour world; fire, gold and blood carry the colour | Day land is mid-grey, not dim (Hearthvale picture averages V 0.50). Fire appears only as a few small glows. Greywood's canopy is S 0.62, the most colourful thing in the world, against a cap of 0.50. No ash is visible anywhere. As an intent it is also the standard dark-fantasy palette. |
| "Chunky form, quiet grain"; no bare single-colour surface wider than 2 m | Forms are raw primitives, not bevelled. Grain exists on the ground and tree canopies only. Every house wall and every tower wall is one bare colour (`land-01b-village-wall-nohud`, `tower-02-tier2`). |
| "Fighters read first" | Met. The hero is the lightest shape in every picture (helm `#C7A9A2`, V 0.78, on a floor of V 0.36 in `duel-02-windup-nohud`). The cost: he looks like white plastic. |
| Every structure has base, body and cap; trees lean and have a broken canopy | Not met. Houses have no base; trees are one upright ball. |
| Grunts hunched; elites carry one silhouette signature; boss two | Grunts stand upright like the hero. The floor-1 elite is slimmer and plainer than the grunt (`tower-foe-elite` against `tower-foe-lesser`). The boss does have two (`tower-foe-boss-f5`). |
| Each screenshot names its region by colour alone | Fails for Hearthvale against the Meadows; close to failing for Old Ruins against Ashlands (section 4). |
| Gold-on-black Cinzel UI, "no textures"; blue-heraldry knight; skeleton grunts; horned elites | These intentions were themselves genre defaults. Meeting them could not have produced a distinct look. |

## 2. The squint test

"If someone saw only this picture, what says Ashgrave?"

| HUD-free pictures | Answer |
|---|---|
| Village, Meadows, Greywood, lake (`land-01-hearthvale-wide-nohud`, `land-01b`, `land-02-meadows-wide-nohud`, `land-03-*`, `land-03b-*`, `land-08-lake-shore-nohud`, `quality-village-*`) | **Nothing.** Any low-poly starter project. |
| Views with the tower (`land-01c-trail-nohud`, `land-02b-meadows-graze-nohud`, `land-09-tower-road-wide-nohud`) | The tower: a pale shaft with a flared head, fading into fog. It is a featureless cylinder and a common motif, but it is the one recurring landmark. |
| `land-07-ashlands-wide-nohud` | The only land picture with a mood of its own: black leaning spikes, a dark tapered tower, a sky that goes from mauve to rust at the horizon. The door is still a flat orange rectangle. |
| Arena duels (`duel-02-windup-nohud`, all `foe-*`, all `tower-foe-*`, `quality-duel-*`) | Almost nothing: toy knights in a purple drum with square pillars. The nearest thing to a signature is the hero's hooked blue plume and striped, ragged-hemmed cloak. |
| `tower-06-hall-nohud` | Nothing specific. A pleasant warm-torch, cool-floor dungeon corridor. |
| Hero gear (`hero-*`) | Nothing. A silver knight in a grey village. |
| Rig probe (`rig-01`, `rig-04`, `rig-05`, `rig-06`) | These say **KayKit** outright: the opposite of the goal. |

## 3. By group

### Land regions

*Reads as generic*
- **Sky:** a flat colour, identical across four places (section 1). Only the Ashlands sky has a gradient.
- **Light:** colourless. Hard, long shadows (`land-03-greywood-play`, `land-09-tower-gate-play`) under a sky with no sun: the two contradict each other, so the overcast reads as "no sky was made" rather than weather.
- **Houses:** box, roof, rectangle door, glowing square window that is the brightest thing in frame (`land-01b-village-wall-nohud`). No timber, stone, thatch, eaves or base.
- **Trees:** ball-on-stick with a leaf print that repeats like wallpaper (top right of `land-03-greywood-wide-nohud`); pines are stacked cones. Both are the first tree in any asset pack.
- **Pick-ups:** marigolds are bright yellow T-shaped pegs (`land-02b-meadows-graze-nohud`); ashwood is a yellow blob on a spike (`land-06-ruins-play`). They read as markers left in the world, not as plants.
- **Surfaces:** the ground has a noisy grass texture and nothing standing on it has any, so objects look pasted on.
- **Camera:** in every play picture the horizon is in the top third and the lower 60% is empty ground (`land-05-scar-play`, `land-07-ashlands-play`).
- **Phone size:** foes and villagers at play distance are about 50 px tall in these pictures, so about 25 at phone width. They are identified by their name labels, not their shapes (`land-05-scar-play`, `land-04-mirefen-play`).
- **Greywood is not grey:** canopy `#235420`, S 0.62.

*Has character worth keeping*
- The tower seen from far off as a ghost in the fog (`land-09-tower-road-wide-nohud`), and its huge diagonal shadow at the gate (`land-09-tower-gate-play`).
- The Ashlands kit: black leaning spikes, rust horizon (`land-07-ashlands-wide-nohud`).
- Firelight pooling warm on the ground round the Hearth and the fisher's fire (`land-01-hearthvale-play`, `land-08-lake-shore-play`): the only place where light has colour.
- Old Ruins is nearly monochrome and the bone-coloured Keepers stand out against it (`land-06-ruins-play`).
- Mirefen's spear-like reeds and leaning stakes give it a vertical rhythm (`land-04-mirefen-play`).

### Tower

*Reads as generic*
- Tiers 1, 2, 3 and 5 are the same corridor from the same spot with the light colour changed (`tower-01`, `-02`, `-03`, `-05`). Walls are bare flat planes; the only prop is a pillar.
- "Ash Gate" has no ash. The Foundry's lava is two yellow strips that look like road markings (`tower-03-tier3`).
- The Rookery is an open-topped maze of low blue boxes: it looks like a level blockout (`tower-04-tier4`).
- Lamps are a ball on a stick (`tower-06-hall-nohud`).

*Worth keeping*
- Colour per tier names tiers 2, 3 and 4 at a glance (teal, red, blue-violet).
- The leaning, faceted pillars with flared feet (`tower-06-hall-nohud`): the one piece of architecture with attitude.
- Warm torch pool on the wall (`#6D3217`) against a cool lilac floor (`#655860`) in `tower-06-hall-nohud`: the game's only two-colour lighting.
- The red banner at the end of the corridor as a goal marker.

### Duels

*Reads as generic*
- **Arena:** a dark drum, square pillars, two glowing balls. It says nothing about where the fight is.
- **Close-ups show the construction.** The finisher camera goes in until the helmet is plainly a cylinder, the shoulder a sphere and the plume a gold lump, in glossy plastic with pink-white highlights (`duel-03-execute-moment`, `duel-tower-03-execute-guardian`). The moment meant to look best is where the models look worst.
- **Effects:** the death burst is large flat cream squares, like confetti (`duel-tower-06-guardian-finisher`). During a windup the sword turns solid flat yellow (`foe-thrall`). No trail, spark or impact effect appears in any captured frame.
- **Land duels:** the foe stands against a blank grey house wall and the hero is not in the picture at all (`duel-land-01-stance`).
- **Prompt pile-up:** "SWIPE TO EXECUTE", a tutorial box and the block button all sit on the foe at the key moment (`duel-tower-03-execute-guardian`).

*Worth keeping*
- Over-the-shoulder framing with the hero large in the near corner (`duel-02-windup-nohud`).
- Lilac floor with long pillar shadows and warm edges on the pillars (same picture).
- The letterbox bars and the dying lines: "...cold again...", "He will be glad of you. That is the horror of it." (`duel-04-finisher`, `duel-tower-06-guardian-finisher`). The writing has a voice; the pictures do not yet.
- The orange ring-and-arrow tell reads clearly at phone size (`duel-01-windup-hud`).
- The beaten foe as a heap of empty plates (`duel-06-result-win`).

### Hero and gear

*Reads as generic*
- Silver knight, blue kite shield, blue plume (`hero-starting-gear`). Smooth egg helmet, ball joints: an artist's mannequin in armour.
- **Warden's plate** makes him charcoal with orange trim and a red tabard: now he looks like a tower guardian (`hero-gear-warden-plate` beside `tower-foe-guardian-f1`). Only a thin blue visor band still says "hero".
- **Duelist's leathers** read as an undressed wooden dummy: bare tan body, mint straps, bald head. No hood is visible and "Twin Fangs" shows one blade (`hero-gear-duelist-leathers`).
- **Hunter's bow:** no visible change (`hero-gear-hunter-bow` is the same picture as `hero-starting-gear` but for one small brown shape on the cloak).
- Elder Maren is the same silver knight with the same striped cloak, so the quest-giver looks like a second hero (`land-01-hearthvale-play`). The smith is a gold knight (`hero-front-close-starting`).

*Worth keeping*
- The hooked blue plume (`duel-02-windup-nohud`) and the striped cloak with a torn hem, which reads from behind at play distance in every land picture.
- Adult proportions. They are not KayKit's.
- Warden's plate does change the outline (spiked shoulder, slab shield): proof that gear can.

### Wild foes

*Reads as generic*
- Two bodies only. Heavy: thrall, keeper, wight, brute, pyre. Slim: bandit, poacher, hexer, seer. Within each body the difference is colour.
- All wear closed helms and plate whatever their name. Nothing says poacher, hexer or seer.
- Thrall and keeper are the same figure in tan and in cream (`foe-thrall`, `foe-keeper`). Hexer and seer are the same figure in two pinks (`foe-hexer`, `foe-seer`).

*Worth keeping*
- Brute (bulk, horns, shoulder spikes) and pyre (wide bull horns, crown spikes, glowing chest disc) have outlines of their own (`foe-brute`, `foe-pyre`).
- The lit visor slit on every foe.

### Tower foes

*Reads as generic*
- Same two bodies. `tower-foe-elite-f4` and `tower-foe-guardian-f1` are nearly the same picture (grey, orange trim, red tabard).
- The floor-1 elite is slim, plain and wears the hero's cyan plume and cyan visor (`tower-foe-elite`).

*Worth keeping*
- The boss (`tower-foe-boss-f5`): black, long horns, crown, cape, glowing disc, oversized blade. The strongest character silhouette in the set.
- The floor-3 guardian's bulk (`tower-foe-guardian-f3`).

### Rig probe (planned KayKit characters, not shipped)

*Reads as generic*
- `rig-01` and `rig-04` are stock KayKit: big-headed knight, horned skeleton, barrel, brick wall, in the kit's own colours. Anyone who knows the pack will name it.
- The head is close to half the figure's height and the face is open, lit and cartoon (`rig-05-hero-as-rig-village`, `rig-06-hero-as-rig-gear`). Neither "faces in shadow" nor "smaller heads" is visible.
- The code-built greatsword is a flat pale slab longer than the character is tall (`rig-06`); it does not match the kit's bevelled style.

*Worth keeping*
- Bevelled, chunky forms hold up at small size far better than the mannequin.
- The skeleton's glowing eyes (`rig-01`).

### Menus and HUD (detail in section 7)

*Generic:* one font, black boxes, gold hairlines, no icons. *Keep:* the gold diamond used consistently as a mark; the quality of the words (`menu-dialogue`, `menu-quests`).

### Desktop framing (detail in section 7)

*Generic:* it is the phone layout stretched. *Keep:* nothing specific to desktop.

## 4. Do the regions look different from each other?

| Place | Sky | Ground | Shapes | Fog |
|---|---|---|---|---|
| Hearthvale | `#90908D` flat grey | `#66723E` green | box houses, ball trees | neutral grey |
| Meadows, lake | `#898F8D` flat grey | `#52633C` green | ball trees, yellow pegs | neutral grey |
| Greywood | `#506663` grey-teal | `#567355` cool green | ball trees, cone pines | grey-teal |
| Mirefen | `#6F7672` grey | `#413E2E` olive-brown | reeds, stakes | grey |
| The Scar | `#777370` grey | `#4F4539` brown | boulders | grey-brown |
| Old Ruins | `#696A6F` grey | `#3A3B3D` neutral grey | blocks, black spikes | grey |
| Ashlands | `#504549` mauve, rust horizon | `#5C5351` warm grey | black spikes, boulders, tower | mauve-brown |
| Tower 1 / 2 / 3 / 4 / 5 | none | wall hue orange / teal / red / blue-violet / amber | same corridor (4 is an open maze) | dark |

Fog behaves the same everywhere; only its tint changes.

**Hard to tell apart**
- **Hearthvale and the Meadows:** same sky, same grass, same trees. Only the houses differ.
- **Old Ruins and Ashlands:** both are grey ground with black leaning spikes and boulders. The difference is a slight warm tint and whether the tower is in frame (`land-06-ruins-play`, `land-07-ashlands-play`).
- **The Scar and Ashlands:** both bare brown-grey ground with boulders. The Scar lacks the spikes.
- **Tower tier 1 and tier 5:** wall hue 16° against 23°, same layout (`tower-01-tier1`, `tower-05-tier5`).

**Distinct:** Greywood (by colour), Mirefen (by reeds), tiers 2, 3 and 4 (by colour).

## 5. Do the characters look different from each other?

| Who | By outline at play distance | By colour only | Not at all |
|---|---|---|---|
| Wild foes | brute, pyre; wight (its ear-like helm plates) just | bandit against poacher (olive, brown); thrall against keeper (tan, cream) | hexer against seer |
| Tower foes | boss f5, guardian f3 | lesser f1, lesser f4, elite f1 | elite f4 against guardian f1 |
| Hero gear | Warden's plate | Duelist's leathers (also loses the cloak) | Hunter's bow |

**Is the hero identifiable as the hero?** By colour, yes: he is the only white figure. By shape, no. Elder Maren shares his armour and cloak, the floor-1 elite shares his plume colour, and in Warden's plate he shares the tower guards' colours.

## 6. Existing deliberate choices under review

**Always-overcast sky. Reads as a limitation.** It is a blank card, the same colour in four places, with hard sun shadows underneath. An overcast that was a signature would have something in it. The one sky that reads as chosen is the Ashlands' (`land-07-ashlands-wide-nohud`). The owner's night picture (`owner/desktop-01-victory-greywood-night`) has more atmosphere than any day picture: black trees on deep blue. My view: keep a closed sky as an idea, but as it stands there is nothing to keep; it has to be made, and the hard shadows have to agree with it.

**Faces in shadow. Half works.** On the shipped figures there are no faces: every fighter is a closed helm with a lit slit (white, yellow, cyan, pink). That is consistent and it is the nearest thing to a character rule the game has (`foe-bandit`, `tower-foe-boss-f5`). But villagers and the hero are faceless too, so the whole cast reads as mannequins and the village cannot be told from a war band (`land-01-hearthvale-wide-nohud`). On the rig the rule is simply absent (`rig-05`). My view: sharpen it for foes (the lit slit is the keeper), and decide separately whether villagers should share it.

**Heads at 85%. Not visible.** It applies only to the rig, and in `rig-05` and `rig-06` the head is still the biggest shape on the figure, with a cartoon face. I cannot confirm from the pictures that the reduction was applied. Either way a 15% change does not alter the read: it is still a KayKit figure. My view: drop it as a signature. If head size is to matter, it needs a change large enough to see.

## 7. Menus, HUD and type

### Generic (for the art stage)

- **Type:** Cinzel small capitals for titles, buttons, body text and numbers alike. Long text in capitals is slow to read (`menu-dialogue`). The numeral 1 looks like a capital I: the skills screen is fifteen boxes each showing "I" (`menu-skills`). The smallest lines (recipe ingredients in `menu-craft`, "60 XP to next" in `menu-skills`, the stats row in `duel-06-result-win`) are about 11 px tall in the picture, so about 6 at phone width.
- **Frames:** near-black rectangle, one-pixel gold line, square corners. No material, no corner detail.
- **Icons:** none in any menu. Items, skills and perks are words only. The duel buttons have four simple line icons (chevrons, shield, flask, arrow) that match nothing else.
- **Two button styles:** black rectangles on land (`land-01-hearthvale-play`), thin-ringed circles in duels (`duel-01-windup-hud`); DASH is a black square, PICK a gold-ringed circle (`land-02-meadows-play`).
- **Map:** a blurry low-resolution block picture, like debug output (`menu-map`).
- **Title:** the wordmark over an ordinary view of the village (`menu-00-title`).
- **Screen use:** controls and HUD cover roughly a tenth of the screen. Placement is the issue, not area: the flask button sits on the hero's back and the block button on the foe's legs (`duel-01-windup-hud`).
- **Dialogue:** the box covers the lower half of the screen and the hero; the speaker is a small figure off to one side (`menu-dialogue`).

### Broken (bugs to fix now)

1. **Desktop duels crop the hero off the left edge** at 817x645, with the flask button on top of what is left (`desktop-817-03-duel-stance`, `desktop-817-04-duel-strike`, `desktop-817-05-result-victory`, `owner/desktop-03-duel-greywood-bandit`, `owner/desktop-01-victory-greywood-night`).
2. **Touch controls on desktop at phone proportions.** At 1920x1080 each dodge circle is about 250 px across and the joystick and DASH are drawn on land (`desktop-1920-03-duel-stance`, `desktop-1920-01-village-play`). No keyboard or mouse hints appear in any picture.
3. **Map labels overprint:** "Hearthvale", "Hearth" and the player marker are on top of each other (`menu-map`, both `desktop-*-06-map`). At 817x645 the map also covers the start of the "GPU textures" line and butts the buttons (`desktop-817-06-map`).
4. **Debug text on a player screen:** "GPU textures: S3TC ETC2 ASTC BPTC" on the map, beside QUALITY and UNSTUCK (`menu-map`).
5. **World labels pile up:** "Iron rock" twice over itself (`land-05-scar-play`); "Ruin Ke / Ruin Keeper Lv 38 / Old chest" in a heap (`land-06-ruins-play`).
6. **Pause screen:** the Flurry arrows overprint into a blot, the Tempest arrows are out of line, and the combo list sits on the touch buttons (`duel-08-pause`).
7. **Bag at 817x645:** the item name shrinks to tiny while "EQUIPPED" stays large; the hero preview is cut by the panel (`desktop-817-07-bag`).
8. **Gear that does not show:** Hunter's bow; the Duelist's hood; the second blade of Twin Fangs (`hero-gear-*`).
9. **A hollow tube with an open end** stands in the finisher close-up (`duel-04-finisher`, lower centre).
10. **Land duel without the hero in frame** (`duel-land-01-stance`, `duel-land-02-windup-tell`). The owner's land duel does show him, at the edge, so this may be a capture quirk.
11. **Region banner** is drawn across the tower and across tree canopies (`land-01-hearthvale-play`, `land-03-greywood-play`). `SHOTS.md` says the banner is cut in half by the stats in `land-04-mirefen-play`; I do not see that there. It also says "GREYWOOD" is cut from the enemy name at 817x645; in `desktop-817-03` and `-04` the full name shows.
12. **Rig only:** a grey wedge hangs from the top of the sky where the tower should be (`rig-05-hero-as-rig-village`). I cannot tell whether it is the tower or a glitch.

## 8. What already points somewhere

Observations only. Each is visible in the pictures named.

- **The tower on every horizon**, pale in fog with a flared head, and black with a long shadow up close (`land-09-tower-road-wide-nohud`, `land-09-tower-gate-play`).
- **Fire is the only colour in the land.** Hearths, the fisher's fire and windows glow; warm light pools on the ground round them (`land-01-hearthvale-play`, `land-08-lake-shore-play`).
- **The lit visor slit.** Every fighter's eye-line is a glowing bar, coloured by type.
- **Hollow armour.** Beaten foes are a heap of empty plates, and their last words are about cold and light (`duel-06-result-win`, `duel-04-finisher`, `duel-land-01-stance`).
- **Stripes and torn hems.** Every cloak and tabard, hero and foe, is vertically striped with a ragged edge. It is the one repeated cloth motif.
- **Things lean.** Tower pillars, ashland spikes, mire stakes and the tower's own walls all tilt or taper (`tower-06-hall-nohud`, `land-07-ashlands-wide-nohud`, `land-04-mirefen-play`).
- **Black spikes on grey ground** in the Ashlands and Old Ruins.
- **One colour per tower tier.**
- **The gold diamond:** currency, bar ends, dodge charges, the title rule.
- **Night:** flat black tree shapes on deep blue (`owner/desktop-01-victory-greywood-night`).
- **Ash:** named everywhere (Ashgrave, Ash Gate, Ashlands, ashwood, Ash Thrall), shown nowhere.

## 9. Cheap levers that are unused or underused

| Lever | State today | Picture |
|---|---|---|
| Custom shaders | Not visible on any wall, prop or character; surfaces look like stock materials | `land-01b-village-wall-nohud` |
| Colour grading | None visible: day scenes sit in a mid-grey band with no dark point and no tint | `land-01-hearthvale-wide-nohud` |
| Fog and light design | Fog is present but neutral and even; light has no colour outside the tower | `land-09-tower-road-wide-nohud` |
| Rim and outline | A pale edge shows on arena fighters but reads as plastic gloss; no outline; nothing on land | `duel-02-windup-nohud`, `land-03-greywood-play` |
| Vertex colour (colour painted per corner of a model, for gradients) | Absent: each part is one flat colour | `hero-starting-gear` |
| Particles | Absent on land and in the tower; a few specks and square confetti in duels | `land-07-ashlands-wide-nohud`, `duel-tower-06-guardian-finisher` |
| Palette-swap materials | Overused: recolouring is the only thing that separates most foes | `foe-thrall` against `foe-keeper` |
| Redesigned UI | Untouched default | `menu-skills` |
| Bespoke hero gear silhouettes | Weak: one of three gear sets changes the outline | `hero-gear-warden-plate` against `hero-gear-hunter-bow` |

Full and Safe quality differ only by ground grain and cast shadows (`quality-village-full`, `quality-village-safe`), and not visibly at all in a duel (`quality-duel-*`). The Full look has very little in it to lose.

## 10. Gaps in the evidence

- **No dusk, night or rain** from the capture tool. One owner night shot, very dark. The lighting critique is about day only.
- **No hit, parry, stun or element effect was caught**, and no swing trail. "Missing effects" means missing from these frames; some may exist in play. The owner's report of large orange diamonds on a swing is not in any filed picture.
- **Software rendering.** The owner's real-GPU day duel (`owner/desktop-03-duel-greywood-bandit`) matches the captures in colour, sky and flatness, so I trust the day critique. Gloss and shadow softness may differ a little on a real GPU.
- **Stills only:** nothing here judges animation, cloth movement or camera motion.
- **Mirefen, the Scar and Old Ruins** have only HUD-on play views, no wide or HUD-free picture.
- **Wild foes are shown only in the arena**, not under their own region's light, and all at the windup pose.
- **Fresh save:** level 1 and an empty bag, so the menus are shown nearly empty. The "JOINING" button and the Players panel reflect the test set-up's dead relay.
- **Rig:** taken from a throwaway build; two close-ups failed; the planned recolouring is not visible. My view of the rig look is provisional.
- **Not shot:** boar, defeat screen, tower map, pack fights, player-against-player duels.
- **Phone size** is judged by halving these pictures, not on a phone.

Unsure: whether the Duelist's hood and second blade exist but are hidden by the angle; whether land duels really frame the hero out (item 10 in section 7); what the grey wedge in `rig-05` is.

## 11. Appendix: per-picture notes

| File | Reads generic | Worth keeping |
|---|---|---|
| `land-01-hearthvale-wide-nohud` | Flat grey sky; box houses; silver knight | nothing |
| `land-01-hearthvale-play` | Empty lower half; Maren is a second hero; banner over tower | Warm light pool round the Hearth |
| `land-01b-village-wall-nohud` | Bare grey box, rectangle door, white square window | nothing |
| `land-01c-trail-nohud` | Ball trees, blank sky | Tower fading into fog at the end of the trail |
| `land-02-meadows-play` | Same as Hearthvale without houses; yellow peg flowers | nothing |
| `land-02-meadows-wide-nohud` | Blank sky fills over half the frame | nothing |
| `land-02b-meadows-graze-nohud` | Peg flowers read as markers | Tower's flared head above the tree line |
| `land-03-greywood-play` | Saturated ball trees; canopy hides banner | Dappled shadow pattern on the ground |
| `land-03-greywood-wide-nohud` | Leaf print repeats like wallpaper; cone pines | Cooler sky sets it apart from the village |
| `land-03b-greywood-conifers-nohud` | Stock stacked-cone pines | nothing |
| `land-04-mirefen-play` | Foe is a tiny figure known only by its label | Reeds and leaning stakes |
| `land-05-scar-play` | Brown ground, lumps for rocks; labels overprint | nothing |
| `land-06-ruins-play` | Ruins are grey blocks; label heap | Near-monochrome ground; pale Keepers stand out |
| `land-07-ashlands-play` | Door is a flat orange rectangle; empty foreground | Black spikes; tower as a dark mass |
| `land-07-ashlands-wide-nohud` | Flat door; featureless tower wall | Rust-horizon sky, spikes, tower: the best land picture |
| `land-08-lake-shore-nohud` | Blank sky; flat white ring on the water | Muted grey-teal water |
| `land-08-lake-shore-play` | Fire is a glowing ball, half under the DASH button | Warm fire glow on the bank |
| `land-09-tower-gate-play` | Flat orange door with a text label | Tower's diagonal shadow across the ground |
| `land-09-tower-road-wide-nohud` | Blank sky, bare meadow | Ghost tower with flared head: the game's one landmark |
| `tower-01-tier1` | Bare box corridor; no ash at "Ash Gate" | Warm wall against cool floor |
| `tower-02-tier2` | Tier 1 with teal light | Teal names the tier at once |
| `tower-03-tier3` | Lava is two yellow road stripes | Red names the tier |
| `tower-04-tier4` | Looks like a level blockout | Blue-violet names the tier |
| `tower-05-tier5` | Hard to tell from tier 1 | nothing |
| `tower-06-hall-nohud` | Ball-on-stick lamp; bare walls | Leaning faceted pillars; torch pool on the wall |
| `duel-01-windup-hud` | Flask button on the hero, block button on the foe | Clear ring-and-arrow tell |
| `duel-02-windup-nohud` | Toy knights in a purple drum | Over-the-shoulder framing; hooked plume; long shadows |
| `duel-03-execute-moment` | Close-up shows cylinder helm and sphere shoulder; prompt on the foe's face | Letterbox bars |
| `duel-04-finisher` | Plastic gloss; hollow tube in view | The dying line |
| `duel-06-result-win` | Stock gold-on-black result text | Foe as a heap of empty plates |
| `duel-08-pause` | Plain boxes; combo arrows overprint | nothing |
| `duel-09-opening-stance-bandit` | "Bandit" is a knight in olive | Lit white visor slit |
| `duel-10-enemy-strike-bandit` | Thrust has no trail or effect | nothing |
| `duel-11-hero-down-after-hits` | Fallen hero is a jumble of parts | nothing |
| `duel-land-01-stance` | Foe against a blank grey wall; hero absent | The foe's spoken line |
| `duel-land-02-windup-tell` | Same blank wall | Tell stays readable on a bright backdrop |
| `duel-tower-03-execute-guardian` | Three layers of prompt over a plastic close-up | Orange trim glow |
| `duel-tower-06-guardian-finisher` | Square confetti particles | The dying line |
| `foe-thrall` | Tan mannequin knight; sword goes flat yellow | Striped tabard |
| `foe-bandit` | Slim mannequin in olive | Visor slit |
| `foe-wight` | Heavy mannequin in green | Ear-like helm plates give a hint of outline |
| `foe-brute` | Flat pink slab for a blade | Bulk, horns and spikes read at a glance |
| `foe-keeper` | Thrall in cream | Pale tone suits the Ruins |
| `foe-poacher` | Bandit in brown | nothing |
| `foe-hexer` | Slim mannequin in pink; nothing says magic but a white ball | nothing |
| `foe-seer` | Same as hexer | nothing |
| `foe-pyre` | Same body as the rest | Bull horns, crown, glowing chest disc |
| `tower-foe-lesser` | Thrall in dark iron | Orange trim on dark metal |
| `tower-foe-elite` | Plainer than the grunt; wears the hero's cyan | nothing |
| `tower-foe-guardian-f1` | A slightly larger grunt | nothing |
| `tower-foe-lesser-f4` | Slim mannequin in grey | nothing |
| `tower-foe-elite-f4` | Same as guardian f1 | nothing |
| `tower-foe-guardian-f3` | Flat yellow wedge for a swing | Sheer size |
| `tower-foe-boss-f5` | Same plastic gloss | Best silhouette in the game |
| `hero-starting-gear` | Stock silver-and-blue knight | Kite shield; cloak hem |
| `hero-front-close-starting` | Not close; mannequin joints; gold-knight smith | Tower behind the hero |
| `hero-gear-warden-plate` | Looks like a tower guard | Spiked shoulder and slab shield change the outline |
| `hero-gear-duelist-leathers` | Bare wooden dummy; no hood; one blade | Round buckler differs from the kite |
| `hero-gear-hunter-bow` | No visible change | nothing |
| `rig-01-knight-skeleton-wide` | Stock KayKit set and characters | Bevelled forms; skeleton's lit eyes |
| `rig-04-knight-swing` | Same | Same |
| `rig-05-hero-as-rig-village` | Big-headed cartoon knight, lit face; grey wedge in sky | Readable hands and helm shape |
| `rig-06-hero-as-rig-gear` | Slab sword bigger than the figure; cartoon face | nothing |
| `menu-00-title` | Wordmark over an ordinary village view | Gold rule with diamond |
| `menu-bag` | Text-only item; mostly empty panel | Hero preview beside the list |
| `menu-craft` | Fifteen text boxes; tiny lines | Item names |
| `menu-dialogue` | Box covers hero and half the screen; all capitals | The writing |
| `menu-map` | Blurry block map; labels overprint; debug text | Region shapes are readable |
| `menu-perks` | Nine text boxes | nothing |
| `menu-players` | Empty black panel | nothing |
| `menu-quests` | Text rows | Quest titles |
| `menu-shop` | Text-only goods | Green and red stat changes read quickly |
| `menu-skills` | Fifteen identical boxes showing "I" | nothing |
| `quality-village-full` | Same as `land-01-hearthvale-wide-nohud` | nothing |
| `quality-village-safe` | Flat ground, no shadows | nothing |
| `quality-duel-full` | Same as `foe-thrall` | nothing |
| `quality-duel-safe` | No visible difference from Full | nothing |
| `desktop-817-01-village-play` | Phone HUD on a desktop | Layout holds at this shape |
| `desktop-817-02-greywood-play` | Canopy hides the banner; joystick shown | nothing |
| `desktop-817-03-duel-stance` | Hero cropped to a sliver; flask on top | nothing |
| `desktop-817-04-duel-strike` | Same crop | nothing |
| `desktop-817-05-result-victory` | Hero cropped at the edge | nothing |
| `desktop-817-06-map` | Map crowds the header; labels overprint | nothing |
| `desktop-817-07-bag` | Item name shrunk; hero cut by panel | nothing |
| `desktop-1920-01-village-play` | Phone HUD scaled up; joystick on desktop | nothing |
| `desktop-1920-02-greywood-play` | Same | nothing |
| `desktop-1920-03-duel-stance` | 250 px touch circles; flask on hero | Fighters read well at this size |
| `desktop-1920-04-duel-strike` | Same; small "STRIKE!" | nothing |
| `desktop-1920-05-result-victory` | Stock result text | nothing |
| `desktop-1920-06-map` | Small map in a wide empty panel; debug text | nothing |
| `desktop-1920-07-bag` | Mostly empty panel | Hero preview is large and clear |
| `owner/desktop-01-victory-greywood-night` | Hero cropped; text dim; readout covers the foe | Black trees on deep blue |
| `owner/desktop-03-duel-greywood-bandit` | Hero cropped; phone buttons; ball trees | Duel set in the region, not the drum |
