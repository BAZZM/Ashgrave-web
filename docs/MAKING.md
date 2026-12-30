# Making: meals, charms, whetstones, forging again

What cooking, alchemy, fletching, smithing and garlic are for past the first gear. Rules: `game/scripts/making.gd` (`Run.making()`),
numbers: the materials' rows and the recipes in `game/data/crafting.json`. Check: `node tools/check.js makers` (`makers_bot.gd`;
`MAKERS_SHOTS=DIR` takes its pictures). Nothing here works against another player.

## Meals

Every meal gives health and one thing more for a few fights, eaten with EAT in the bag; one works at a time, and a second press is asked
before one takes another's place. A fight says what was eaten as it begins; the bag's black line says how many are left. The save keeps it as the oil
is kept: `settings.meal` = `[id, fights left, 0]`.

AUTO MEAL, the slip's other button (`settings.auto_meal`, on unless switched off), is the old way: with nothing eaten by choice, the best of the five
old meals is eaten as a fight begins, for its health and that fight only.

| Cooking | Meal | Health | And | Fights |
|---|---|---|---|---|
| 1 | Grilled trout | 20 | one more dodge | 3 |
| 5 | Bone broth | 25 | blocks cost 10% less guard | 3 |
| 8 | Roast meat | 30 | +8% cut damage | 3 |
| 10 | Kipper | 35 | +30 shield | 3 |
| 20 | Pike stew | 45 | heals 0.2% a second | 3 |
| 28 | Meat and tatie pie | 50 | breaks guards 12% faster | 3 |
| 36 | Parkin (makes 2) | 55 | parry window +0.02 s | 4 |
| 45 | Cinderfish feast | 80 | half a surge, fills 15% faster | 4 |
| 60 | Sunday dinner | 110 | +10% cut damage, +40 shield | 5 |

## Paper charms

The trophies foes leave go into these. One hangs on the hero at a time (HANG IT ON in the bag; `settings.charm` = `[id, fights left, the hour it
comes off]`). Ask `Run.charm_is("lucky_cat")`: the word is the row's `charm`, not the material's id.

| Made at | Charm | `charm` | From | Does | Lasts |
|---|---|---|---|---|---|
| Fletching 5 | Magpie | `magpie` | tally pages | more finds when gathering (asked by the gathering code) | a day |
| Fletching 14 | Fat purse | `fat_purse` | broken heir blades, tally pages | kills pay 25% more garlic (`Run._loot`) | 10 fights |
| Fletching 18 | Wolf's-tooth | `wolf_tooth` | ash-wolf fangs | breaks guards 15% faster | 8 |
| Alchemy 12 | Rosary | `rosary` | drowned rosary | heals 0.15% a second | 8 |
| Alchemy 18 | Tuning-fork | `tuning_fork` | bone tuning fork | parry window +0.02 s | 8 |
| Alchemy 24 | Daruma | `daruma` | cinderlight vial | the blow that would down you leaves you 30% health | once |
| Alchemy 28 | Bellows | `bellows` | lung-pipe | a quarter surge, fills 20% faster | 8 |
| Alchemy 32 | Lucky cat (2) | `lucky_cat` | cinderlight vial, tally pages | rare and legendary rolls x1.5 (`loot.gd`) | 10 |
| Alchemy 40 | Kiln-spirit (3) | `kiln_spirit` | ember-glass blade | +10% cut damage | 12 |

A new meal or charm is a row (`meal` or `charm`; `fights`, `day` or `once`; `does`, the words; `boost`), a recipe and an icon. The boosts `making.gd` knows:
`dodge`, `shield` (added), `cut`, `break`, `surge_rate` (a share), `window` (seconds), `surge` (what the fight starts with), `mending`, `steady`
(as the armour effects, under their caps). Anything else is a line where it counts, asked with `Run.charm_is`.

## Whetstones

An edge's last steps want one each. Besides the halls and downed players: Smithing 12 makes one from 2 gritstone and 2 iron ore (gritstone is a find
from ore rocks), and the smith sells one a day for 150 garlic (`settings.stone_day`).

## Forging again

FORGE IT AGAIN on the slip of a generated weapon or armour in use, at the smith. `arms.gd`, "Re-forging"; armour's own part is in `arms_wear.gd`.

- NEW QUIRK swaps the quirk; NEW TRICKS (NEW EFFECT for armour) swaps every proc, or the effect, for others at the same ranks, so nothing fused in is lost.
- It costs 150 garlic and a tenth of the piece's price, and as much again more each time, up to ten times that.
- The smith's offer lies beside the old piece: read both, take one. It waits in the save (`settings.recast`) if the page is closed; paying for another
  drops it. The offer is a row in `Items` under the piece's id with `~` after it, with the same rank and edge, and is never put in the bag.
- What it gives is settled by the piece and how often it has been forged, so loading the save again changes nothing. The numbers without any quirk are
  kept in the row (`plain`), so quirks never pile up, and the ladder's cap holds as it does for a find.

## Rewards

`Quests.give(id)` hands over a quest's piece: one already owned becomes a spare to fuse while there is a rank to gain, else 200 garlic, and the caption
says which. No main quest now gives what a guardian's first kill is certain to leave: The First Stair gives the Watcher's Helm (was
Warden's Brand), The Maker's Mark the Frostbite Pair (was the Pyre Greatsword).
