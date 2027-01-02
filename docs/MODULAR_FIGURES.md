# Modular figures (`?figures=mod`)

A test flag. Without it the game is unchanged and none of these scripts load.

One slim body on KayKit's 41 bones wears outfit pieces by slot; the same body serves the hero, the foes and the tower
bosses. The files stream from `models/` at the site root, outside the pack.

| File | What |
|---|---|
| `models/mod_body.glb` | the body: six build sliders (blend shapes `bulk`, `lean`, `broad`, `thick_arms`, `heavy`, `narrow_waist`); its surfaces are named `hide_<region>` |
| `models/mod_<piece>.glb` | one outfit piece, skinned to the same bones, with the same sliders and its own `cloth_*` chain bones |
| `models/mod_manifest.json` | every piece (slot, layer, `hides_regions`, `hides_slots`) and `outfits`: name -> pieces, `default_build`, optional `scale` |
| `models/mod_wear.json` | what the hero wears: a default per slot, then what equipped items change (`kinds` by id part or look, `items` by exact id) |
| `models/anims_slim.glb` | the clips fitted to this body: KayKit's names, plus `Jog_A`, `Sprint_A`, `Sprint_B`; and nine KayKit weapon clips (twin blades, greatsword, the family finishers; rotations and hips only) appended by `tools/add_kaykit_clips.py` from KayKit Skeletons 1.0 `Skeleton_Warrior.glb` (CC0), listed in `rig_clips.gd` `EXTRA` |

They are made on the owner's laptop by the scripts kept on branch `claude/project-thread-b4ckei` under
`docs/art-to-3d/modular/` (its REPORT.md has the recipe for a new piece or outfit). A new outfit named for a rig kind
needs no code: add its pieces and its `outfits` entry.

## In the game

- `game/scripts/mj_figure.gd` (loaded only under a `?figures=` flag). Every rig asks for the body; once the manifest
  is read, a rig kind with no outfit keeps its KayKit figure, and one with an outfit swaps to the modular figure when
  it is fully dressed. Pieces are merged into one mesh with a surface per material; skin under a piece is dropped.
- The hero's build comes from the save's skills (`_stat_build`): thick_arms = blade, heavy = guard, broad = their
  mean, lean = 0.6 archery + 0.4 agility, bulk = vitality, narrow_waist = agility. A foe takes its outfit's
  `default_build` and `scale`.
- `game/scripts/rig_gait.gd`: gaits by ground speed (walk, jog, sprint) with a phase-matched hand-over; above the top
  gait the cadence is capped and the figure leans. KayKit figures use the same code with their old numbers.
- `game/scripts/mod_aura.gd`: the sorcery aura (one MultiMesh, at most 40 quads), four tiers at 10, 35, 65 and 90%
  of the top level; calmer under the reduced-flashing setting; capped at tier 2 on the phone tier.
- Phone tier (Safe quality): no spring bones, and no ink hull on figures other than the hero.

## Flags (page address; the same as game arguments with `--`)

| Flag | What |
|---|---|
| `figures=mod` | the modular figures (`slim`, `heir`, `mj` are the earlier trials kept for comparison) |
| `outfit=NAME` | force an outfit from the manifest on the hero and on foes that have one |
| `build=bulk:1,lean:0.5` | force the sliders |
| `mjlevels=blade:99,guard:50` | pretend skill levels, for the build |
| `aura=99` (`:calm`, `:safe`) | the aura at a level |
| `mjscale=1.2`, `mjgait=a`, `mjdebug`, `mjstage=mod_body`, `runtest=1`, `runview=side`, `runsweep`, `mjnomerge`, `mjtone` | debug |

## Known gaps

- A first duel shows the KayKit foe for a few seconds until the outfit has streamed in.
- Long skirts and gowns cross a raised thigh in the sprint (the seer most).
- Another player in exactly the hero's gear shows the hero's build (the rig is not told whose figure it draws).
- Jamsheed and the town cast have no outfits yet.

## Stat looks without a slider (11 Dec)

The player's own hero (`hero_cfg()` marks it `me`, RigVisual keeps `_me`) also takes two colour changes from its
levels: slaying turns the `cloth_bone` trim blood red, vitality warms every skin surface (`mj_figure.gd` `_look_tint`).
`?outfit=NAME` dresses the hero only; foes always wear the outfit named for their rig kind.

## Default since 11 Dec (owner's decision, docs/DECISIONS.md)

(Superseded for phones the same day: see "Phones" below.) With no `figures` flag the game shows the modular figures at Full quality and the KayKit figures at Safe (the phone
tier: the modular ones break its memory budget). `?figures=kaykit` keeps the KayKit figures anywhere, `?figures=mod`
forces the modular ones. `index.html` starts downloading the manifest, body, clips and the hero's default pieces with
the engine (Full tier only), so the game finds them in the browser cache. `mj_figure.gd` reads each glTF once
(`_scene`: parsed, normals smoothed, kept as a PackedScene and instantiated per figure) and runs its work through a
queue (`_later`, `_pump`, 5 ms a frame, the player's hero first). The first load still costs one long frame (shaders),
which is why `duel-slam`, a duel that starts at boot, and `pin-scenes`, which must not depend on what has streamed in,
run with `--figures=kaykit`.

## Phones (11 Dec, owner's decision)

The modular figures are the default on the phone tier too (Safe), worn light: no spring bones, no ink hull except on the
hero, the build baked into the joined mesh (no shapes), a dressed outfit kept ready-made and shared by every figure in
it (`_made`, the last 3), a piece read only for the figure that wears it and its bytes let go once nobody waits
(`_sweep`), and the body's mesh kept out of the scene until dressing (a mesh with shapes in the scene costs each
instance its own copy of the vertices). On both tiers: flat colours share one material each, `models/mod_manifest.json`
is a slim copy (the full one stays with the sources), the clips keep only rotations and the hips' movement. The phone
limits were raised for it (docs/DECISIONS.md); the modular figure is still built on top of the KayKit one, which is
where the rest of the cost is.

## Review pass, 12 Dec

- **Duel fighters dress first.** `_later` puts a figure that stands under a duel scene in the first queue with the
  player's hero, and that queue may take `JOB_MS_FIRST` (12 ms) of a frame. Before, a foe met near a town waited
  behind every townsperson and the duel opened on the pack figure for many seconds.
- **A drawn form shadow.** `MJCEL` darkens the side of a figure that faces away from one fixed key (up and left of
  the view) to 0.66, so pale cloth has a lit and a shaded side wherever the scene's light stands.
- Still open: the first seconds of a duel started cold show the pack figure; a 415 ms frame was seen on a first
  hurt; foes' hoods are an empty black (no face piece under them).

## 16 Dec: one mesh an outfit on desktop too, no pack figure first

Desktop now dresses as the phone tier does where memory is concerned: the build baked into the joined mesh, a dressed
outfit kept ready-made and shared (the last 24), read pieces let go when nobody waits. It keeps its spring bones and ink
hull. A figure hides its KayKit body until its outfit is on. Numbers and switches: docs/PERF_BUDGET.md, "Figures share
one mesh on every tier". Of the open items above, the cold duel no longer shows the pack figure, and the 415 ms frame
was the dressing itself.

## 19 Dec: the colour sheet, drawn blades, armour that shows (pass 1 of the anime pass)

- **`MJCEL` keeps colour.** It used to turn every surface into one of four greys. Now each material keeps its own
  colour in two flat tones (lit, and a cool dark one), cut by the same fixed key, with near black where a surface
  faces right away from it. It is unshaded, so the scene's light no longer greys a figure; `grade` is there for a
  scene to tint its figures. The normal is taken in `vertex()` (an unshaded program's `NORMAL` was not usable in
  `fragment()` on the web renderer). `TONE` and `_toned` are no longer used.
- **Blades** (`Mats.CINDER_CEL`, `w_tier`, `w_plus`, set from `RigLooks.cinder` for the heir's weapon): two-tone metal
  with a bone-white flash that slides as the view turns; from tier III the edges are lit in the weapon's fire colour,
  brighter each tier; each combine at the smith burns one tally mark above the hilt.
- **Armour** (`models/mod_wear.json`): Worn Plate adds greaves; any `plate` armour wears cuirass, both pauldrons,
  vambraces, greaves and sabatons.
- `pin-scenes` was re-taken for the weapon program's new text.

## 19 Dec: the heir from the painting, a blade model per tier (laptop batch 9)

- **The heir** wears the `heir2` pieces by default (`models/mod_wear.json`): ragged cloak (slot `cloak`, chains
  `cloak_l`, `cloak_r` in `CLOTH_PANELS`), open hood, face, long hair, shawl, harness, ember-cracked arms, knee guards,
  bone foot caps, one bone pauldron, the dark tabard (same file name as before, so the old `heir` outfit has it too).
  Worn Plate is that look; other `plate` armour adds cuirass, both pauldrons, vambraces, greaves and sabatons.
  `back_heir_sheath` (slot `back`) is in `models/` but not worn: he always has his sword in hand.
- **Blades**: `models/wpn_<family>_t<tier>.glb` (longsword, twin, greatsword, tiers 1-5, rows in `models/weapons.json`).
  `mj_figure.gd` `_tier_blade` puts the equipped weapon's family and tier in the modular heir's hand in place of the
  pack blade. Each combine at the smith sets one lit ember stud into the blade above the guard (`--plus=N` after `--equip=` in a
  boot duel shows it). The pack blade's rarity colour and lit edge (`w_tier`) do not show on these models; foes keep
  their pack weapons.
- Sources and QC sheets: branch `claude/project-thread-b4ckei`, `docs/art-to-3d/modular/qc_v9/`.

## Held poses, a trial (`?anim=twos`, 19 Dec)

With the flag, a modular figure in an action (windup, strike, hit) takes a new pose 12 times a second; standing and
walking stay smooth, and cloth keeps swinging every frame. Only the picture is held (`mj_figure.gd` `sync`): the rig's
clock, contacts and parry windows are unchanged. Off by default until the owner has seen it move.

## Glow by level (19 Dec, owner)

Every surface of the player's own hero whose material name starts `ember` (the cracks, a blade's inlay and combine
studs, and the lit eye once the new face is in) takes its colour from the combat level: `mj_figure.gd` `GLOW_LADDER`
(1 ember, 10 gold, 25 blood red, 45 violet, 70 frost, 90 bone white), through `_look_tint`. `?glow=N` shows a level.

## 2 Jan 2027: dressed before they are met, and the shade

Foes' outfits are made before their figures come (`ahead`), and a foe that still has to wait stands (desktop tier; flat ink on phones, which have no memory for it) as an ink shade with a paper charm on
its face, out of which its clothes appear. How, and what it measured: docs/PERF_BUDGET.md, "Foes dressed before they are met".

## The heir's middle ranks told apart from far off (2 January 2027)

Ranks 10, 25 and 45 were three dark hoods at the land's distance. Each now has one big shape behind and over the shoulders (`tools/hollow.py`:
`road_hat`, `knife_fan`, `great_sode`, and the brow in `hoods`): a pale straw hat slung on the back with an ochre scarf; six knives in a fan, rings up;
square laced shoulder boards, a neck guard and brass horns. They are in `night_r2` to `night_r4`, so the duelist's and the warden's sets show them too.
See them: `python3 tools/figure_sheet.py /tmp/r.png --figs=start#1,start#2,start#3,start#4,start#5,start#6 --small=.33`.
