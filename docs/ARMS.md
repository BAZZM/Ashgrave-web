# Generated weapons (`game/scripts/arms.gd`)

The owner's ask (28 Dec 2026): a looter's variety of weapons, some of them ridiculous, that fuse into stronger ones. A
generated weapon is an ordinary weapon row, made from a seed and a level. `Arms.forge(seed, level, opts)` gives the same
weapon for the same seed and level as long as the tables stay as they are; what the hero keeps is saved whole, so a change of tables changes nothing owned.

Counted by the `arms` check before lane work met (six families, a stand-in table of 12 procs): 19,200 without procs, 1.87 million
with the sets of procs, before any number is rolled. The robot prints the count for the tables as they are (`ARMSTEST SPACE`).

## What one is made of

| Part | Table | What it means |
|---|---|---|
| Family | items.json `families` | read at run time: a family there that every school names is picked |
| School | `SCHOOLS` | who made it: its name on the slip, favoured element (35% of the time; 40% none, else any), eight colours, lean (damage, lock, parry window added, posture), two names a family |
| Rarity | `RARITY`, `LUCK` | procs and their ranks, damage against the tier's, price, last rank, procs it can hold. `LUCK` is the weight by where it is found; epic and legend grow with the level |
| Quirk | `QUIRKS` | weight, families, size from and to, then damage, lock, window, posture at the largest size (half of that at the smallest), words for the name, words for the slip |
| Element | items.json `element_colors` | also colours its cord and what glows |
| Procs | procs.gd `TABLE`, `ids_for`, `text` | docs/GEAR_EFFECTS.md; none until that script is there |
| Trait | `TRAIT` | a rare or better one may have one of `Tune.TRAITS` as well |

**The ladder holds.** A level opens the tier its Blade level does (`ladder`). `norm()` is the straight line through a family's weapons
in items.json, so it follows that table. No weapon cuts more a second than the tier above's plain one; a legend starts from
the tier above's damage and passes it by a tenth at most. Measured against the tier's own pace: common 0.97, uncommon 1.01, rare 1.04, epic 1.07, legend 1.11 to 1.16.

**The name** is a first word (its quirk's, a proc's `prefix`, or a plain one), what the school calls such a weapon, and a legend's title
(`TITLES`). No word comes twice; past 34 letters the first word goes.

Row keys past a static weapon's: `size`, `model`, `dyes` (made again from the school on load, not saved), `procs`, `rarity`, `forged`, `like`, and for these rules
`school`, `quirk`, `ranks` (its last rank: `Items.rank_max`), `noun`.

## Where they are

- Save key `forged`: id to row; the id is `f_` and the seed in eight hex digits. `Items.WEAPONS` holds them too: from a save (`load_save`, before the
  bag is read), from a drop on the ground (`register`), and the smith's three of the day. `Run.drop_item` and `Run.sell` forget one.
- The hero keeps `CAP` (24). A find past that takes the place of the cheapest one that is not worn, fused or honed if it is worth more, else it is
  sold on the spot. The smith's Sell strip sells any other. The smith pays 15% of a generated weapon's price (40% of others').
- **Other players never see an id.** `Items.stand_in(id)` is its `like`, a static weapon of the same family, near tier, same school or element where it can be. It goes
  out on the land, in challenges and in the shared war, fights for it in a raid on the camp, and lends its icon and its mastery (so a sale loses no perk points).

## Where they drop

`loot.gd` `ARMS`: foes 7%, elites 30%, bosses always, chests 25% (land, tower and hall), a hall's ordinary foes 3%, and every hall clear gives one. They come beside the named
drops and roll on dice of their own, so a seed's named drops did not change. The level is the foe's (`level_of`), the hall's, the tower tier's, or
for a chest on the land the hero's combat level. The smith shows three a day at the hero's Blade level.

## Fusing

In hand at the smith, FUSE opens the bench: the cloth shows the others of its family. Point at one, turn through the ways with OTHER WAY, then FUSE IT IN twice.
The fed one is gone. The kept one is a rank up (Smithing 3, 8, 12, 16, 20: `combine`), and one of these: a proc both have grows a
rank, one of the fed one's procs comes over (into an empty place, or for one of its own), or it keeps its own. Ranks one and two
are +15% cut each, as for any weapon; later ones +8% (`Items.rank_gain`), so a legend at its fifth is +54%, not +75%. At ranks 2 and 4 (`STEPS`) it is
a rarity better: a higher last rank, a higher price, a place for another proc, and a title once it is a legend. Honing is the same as for any weapon.

## Adding

- **A school:** a row in `SCHOOLS` with eight colours (`DYED` says which swatch each is for) and two names for all seven families, `name=model` when the name has a
  model of its own (models/weapons.json). Without one, a school in `HALLS` uses `<school>_<family>`, any other the plain tier models; a chain is the kusarigama. A name must not be a static weapon's.
- **A quirk:** a row in `QUIRKS`. Trade one thing for another: damage over lock should stay near 1.
- **A family:** items.json `families` and `Tune.WEAPON`, some weapons of it in items.json (two tiers at least, for the line; with fewer it stands between greatsword and polearm), and two
  names of it in every school.

## Testing

`node tools/check.js arms`. `--arms-test` runs the rules and prints twelve weapons in full. `--forge=SEED:LEVEL[:part=value,...]` puts one in hand in
a duel or on the land (`--forge=7:16:rarity=legend,quirk=oversized,family=greatsword`; parts: family, school, rarity, quirk, element, from); it can be given several times.
