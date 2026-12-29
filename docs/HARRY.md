# Harry the tradesman

Asked for by the owner on 29 Dec 2026: "Harry the tradesman will sell obscure items", with a photograph. The stock, the spot, the
words and the prices are Claude's.

He stands by a handcart on the north side of the Delf road, just before the river bridge east of Ballusbag. He sells the things every
apprentice is sent out for and never finds. His all work.

| Thing | Garlic | A day | What it does |
|---|---|---|---|
| Long weight | 40 | 1 | He says "Stand there." About twenty seconds beside the cart later you have had it: Guard experience, and the weight |
| Tin of elbow grease | 180 | 1 | Sharpens the weapon in hand one step of its edge, with no smith and no whetstone |
| Bucket of steam | 90 | 2 | 45 seconds in which no foe comes for the hero, unless walked into (a fight ends it) |
| Skyhook | 120 | 3 | Hoists the hero 9 m straight up; coming down on a foe opens the fight as a drop attack |
| Tin of tartan paint | 75 | 1 | The weapon in hand is tartan for good; a second tin takes it off |
| Glass hammer | 110 | 1 | Goes off by itself at the next fight: the foe begins with half its posture gone |
| Box of nowt | 5 | 3 | Nowt. Every tenth box holds a whetstone and 100 garlic |

**Rules.** The stock comes back at midnight, UTC, like the smith's. The things are rows of `crafting.json` `materials`, so they lie
with the goods in the bag, and the trader gives 1 garlic for one. A row's `use` is the word on the bag's button, `about` what the slip
says, `rank` the word beside the name. They are bought and used by the button alone, never by a second click on the thing. They can be
used on the land only, not in War or a raid, and a skyhook not in a race. A long weight stops its clock while you are away from the
cart and is kept in the save if you leave.

**Where it is.** `harry.gd` (him, the cart, what the things do), `world_hud_harry.gd` (his page: the trader's, with his stock),
`data/harry.json` (prices, words), all in the east's pack. `overworld.gd` `tradesman()` makes him, asked by `overworld_duels.gd`
near his spot and by the bag. The hammer goes off in `duel.gd` (`_glass`); the paint is a uniform of the blade's shader (`mats.gd`
`MJBLADE`, `mj_figure.gd` `_steel`), and covers the whole of a thing with no steel. Save key `harry` (its fields are at the head of
`harry.gd`). His body is made by `tools/harry_parts.py`, on the head and tailoring of `tools/mac_parts.py`; `rig.json` `npc_harry`.
Shape and colours were drawn from a photograph the owner supplied, which is not in this repository and must not be put here.

**Trying him.** Walk east out of Ballusbag toward the Delf once the first fight of a save is done. Check: `node tools/check.js harry`
(buys and uses everything); `HARRY_SHOTS=DIR` takes his pictures. `--harry-foes` as a further argument runs only the part among foes,
`--harry-spots` lists clear ground nearby should he have to move. His page needs the cel look, which is the default.
