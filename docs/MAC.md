# Mac, whom nobody beats

Asked for by the owner on 28 Dec 2026: "an unbeatable boss called Mac, he needs to have glasses and a moustache". The five rounds,
the ending, the words, the numbers and where he stands are Claude's.

He stands in the open ground south-west of Ballusbag, by the footbridge, with a slate beside him: how often he has won, that you
have not, and how far you got. He is the friendliest man in the land and he has never lost.

| Round | What changes | Speed | A plain blow takes | First time through |
|---|---|---|---|---|
| Round one | he is being nice | 0.92 | 10% of your health | 60 garlic |
| Round two | combos of three | 1.00 | 12% | 120 |
| The jacket is off | feints and a leap | 1.08 | 14% | 240 |
| Glasses up | he cannot see you; he says it is fairer | 1.16 | 17% | 480 |
| The moustache wakes | combos of five, its ends lit with jade | 1.25 | 20% | 960 |
| Home time | his tea is ready: one tap with the newspaper | | all of it | |

**SNOT ROCKET**, his special move (the owner's, 29 Dec: a picture of him as a green and yellow plane, "call it snot rocket"). He sneezes,
turns into a jet with his own face for its nose, backs off like a stone in a sling and flies at the hero. It is a slam: a dodge
either way avoids it and leaves him open for 2.4 seconds; a guard does not stop it; an arrow, frost or the surge brings him down
early. If it lands it costs 1.8 times a plain blow and spatters the edges of the screen for under three seconds, never the middle. It comes
in every round, once a few combos have gone by, and oftener later (`rocket` in each round of `data/mac.json`: the first, then every so many).
How it works in the fight is Claude's. `mac_rocket.gd` draws it, `mac_fight.gd` `_fly` runs it; the plane is `models/wpn_snot_rocket.glb` (`tools/mac_parts.py`
`rocket`, made with the same head he wears), fetched as the figures' pieces are, so it is in no pack. Check: `mac-rocket`; `--mac --mac-bot=sky` stops it for pictures.

**Why nobody can win.** Whatever takes the last of his health only ends the round: `duel.gd` `_damage_enemy` asks the law
`event("fell")` before a foe falls, and `_finish` asks `event("foe_down")` before it is finished. After the fifth round he ends the
fight himself, so it cannot go on for ever either. It is a loss like any other: the hero wakes by the hearth. Between rounds he gives
the hero back 30% of their health and their dodges.

**The prize.** Lasting all five rounds puts MAC'S SPARE GLASSES (`macs_spares`, a helm: tortoiseshell, tape round the bridge) by the
hero's bed, once (`flags.mac_spares`; `mac.gd` `_after`). A save that got through all five before there was a prize gets them the next
time it does. They are worn over the hero's own face and hair (`mod_face_mac_specs.glb`, from `tools/mac_parts.py` `spare_specs`).
`one_off` in `items.json` keeps generated helms from being made in their shape (`arms_wear.gd` `_fixed`).

**His numbers follow the hero** (`data/mac.json`: `hits` is how many plain cuts a round takes, `hurt` the share of the hero's
health a plain blow takes), so the "Lv 99" over his head is for show and no level or weapon gets past him.

**Where it is.** `mac.gd` (stands him, his slate), `mac_fight.gd` (the rounds), `mac_rocket.gd` (his special), `mac_look.gd` (what he wears in each),
`data/mac.json` (numbers and words), all in the east's pack. His body is made by `tools/mac_parts.py`; `rig.json` `mac`.
`flags.mac_best` in the save is the best round, 0 to 5. Shape and colours were drawn from a photograph the owner supplied, which
is not in this repository and must not be put here.

**Trying him.** Walk south-west out of Ballusbag once the first fight of a save is done. Check: `node tools/check.js mac` (five
kinds of killing blow, one a round); `MAC_SHOTS=DIR` takes his pictures; `--mac --mac-bot=play` lets the duel robot fight him fairly.
