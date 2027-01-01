# Playtest 15: the look lane

Pictures and `checks.log`: project files, `playtest-15/look/`. `A_` is the road, `BE_` foes and names, `C_` the phone, `D_` ranks, foes and contact. All are from software-rendered Chromium.

## Step 0: why `pin-hud` fails on this base

One line of writing on the map: the Delf's caption went from "Stone Brute, level 12" to "level 7". It is not the standing Thrall, and no foe dot moved. Commit `65bb9eb1` changed the level. `8e91bdd6` passes; `8e91bdd6` with only that number changed gives this base's two pin texts byte for byte. The classic look differs in its 1280x720 touch map only. Pins not touched.

## Changed

- **Road** (`ground_ink.gd`, a few lines in `overworld_terrain.gd`, `look.gd`, `mats.gd`). 24 road spots were photographed both ways, in every region, and 14 views again at `--booky=3`. In colour the track was a brighter strip of the grass: lime green in Wharrdale and at Saltcote's and Toffley's edges, neon or near white in every healed region. It is now bare earth in Wharrdale, Malhollow and any region at level 1 or more. Elsewhere, and in the three pinned scenes, it is as it was. This is a second ground program on the desktop tier.
- **Foes' ink shadow** (`heal.gd`, `PALE`). Dark in the Delf, Malhollow and Brimstone, pale violet with a dark core elsewhere. It goes by region, not by the exact ground under the foe.
- **Foes' names, every tier** (`world_hud_explore.gd`). Names of foes no longer overlap each other. Three or four levels over the hero is amber (it was the same bone white as an even foe); five or more is red with a skull, and shows sooner. Crossed blades follow the name of a foe that has seen the hero. The level compared is the one the name shows.
- **Phone corner**. Place line, purse, quest lines and seal names are three steps larger, scaled from glyph sizes already held. The plates are long enough for the writing.

## What was seen and not changed

- The six ranks can be told apart from behind on stone and field. 10, 25 and 45 are closest: all dark, told by patch, sling and plates.
- The heir's eyes are two or three pixels at the land camera. The drawn blade reads well; the sheathed one is a thin dark line.
- A level 1 hero sees the level 2 Thrall in white and the level 7 Brutes in red with a skull. At level 3 the Brutes are amber. Posture says nothing: both just stand.

## Checks

- Pass: smoke, stripcheck, load, gather, hints, view, elflamps, rig, pin-figures, **pin-scenes (no difference)**, download (core 2.72 of 2.75 MB, east 0.349 of 0.350, land 1.31 of 1.50). Route, seed 1: 0 snags, 1 fight.
- `pin-hud` fails with exactly the base's differences, nothing added. Its stand-in foes have no level in their names and it does not run the Safe tier, so the new names and the phone corner are **not** covered by it.
- `rig-cycle` (run because its name starts with `rig`) failed once and passed once here; the untouched base also passed once and failed once, each time on the same 557,328-byte jump in video memory. An unsteady check, not this change.
- Not run: the memory budget, frame timing. That the phone gains no video memory is from the code and from rig-cycle's equal Safe land reading (10,199,052 bytes), not from the budget.

## Still wrong

- While a foe's clothes load, its old stand-in body shows, bright-faced or in a heap, even into the start of a duel (`D_contact_series.png`). Seen with slow software rendering; how long it lasts on a real PC is not known. Worth fixing before any modelling.
- A foe's name can still cross a survey post's or a villager's name.
- Roads in deep shadow (Pale Acres, Ashlands, the Priory) are faint. Changing the Pale Acres would touch the pinned scenes.
- Healed Brimstone's mustard ground and healed Malhollow's pale green are still loud.
- Howarth's cobbled street is drawn as a cart track.
- At 12 m the Thrall by the road is still weak against the trees behind it.

For modelling: lighter eyes for the heir, a scabbard with a pale fitting, a stronger outline for ranks 10 to 45, an idle stance that tells a Brute from a Thrall.
