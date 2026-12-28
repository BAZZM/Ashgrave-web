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

**Why nobody can win.** Whatever takes the last of his health only ends the round: `duel.gd` `_damage_enemy` asks the law
`event("fell")` before a foe falls, and `_finish` asks `event("foe_down")` before it is finished. After the fifth round he ends the
fight himself, so it cannot go on for ever either. It is a loss like any other: the hero wakes by the hearth. Between rounds he gives
the hero back 30% of their health and their dodges.

**His numbers follow the hero** (`data/mac.json`: `hits` is how many plain cuts a round takes, `hurt` the share of the hero's
health a plain blow takes), so the "Lv 99" over his head is for show and no level or weapon gets past him.

**Where it is.** `mac.gd` (stands him, his slate), `mac_fight.gd` (the rounds), `mac_look.gd` (what he wears in each),
`data/mac.json` (numbers and words), all in the east's pack. His body is made by `tools/mac_parts.py`; `rig.json` `mac`.
`flags.mac_best` in the save is the best round, 0 to 5. Shape and colours were drawn from a photograph the owner supplied, which
is not in this repository and must not be put here.

**Trying him.** Walk south-west out of Ballusbag once the first fight of a save is done. Check: `node tools/check.js mac` (five
kinds of killing blow, one a round); `MAC_SHOTS=DIR` takes his pictures; `--mac --mac-bot=play` lets the duel robot fight him fairly.
