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

# Armour (`game/scripts/arms_wear.gd`)

The same for helms, body armour and shields: `forge(seed, level, opts)` gives a row like items.json's `armour`. A Bell Sisters helm sits beside a Bell
Sisters blade: the schools, their colours, the rarities, `LUCK`, `STEPS` and `TITLES` are arms.gd's.

| Part | Table | What it means |
|---|---|---|
| Base | items.json `armour` | a fixed piece of the slot and of the tier the level's Guard rung opens: its model, picture and numbers, and its stand-in (`like`). Stout or light as the school leans (seven times in ten); a hall's school takes the hall's own piece where the tier has one that fits |
| School | `SETS` | lean, the effect it favours (half the time), two names a slot (stout/light), the bonus |
| Rarity | `GRADE` | its numbers against the base: common 0.85 to 0.92 (no effect), uncommon 0.90 to 0.97 (rank I), rare 0.94 to 1.0 (I), epic 0.97 to 1.03 (II), legend 1.0 to 1.06 (II). Last ranks 2, 3, 4, 5, 5 as for weapons |
| Quirk | `QUIRKS` | below |
| Effect | `Tune.EFFECTS` | one of mending, fire ward, frost ward, paper double, thorns, steady, mirror; the row's `rank` is where it starts |

**Bounds.** No defence, health or shield passes the best fixed piece of the slot and tier; a legend's passes it by 6% at most. A rank is +10% to the second
and +3% after it (`Items.fuse_gain`), so a legend at its fifth has 1.14 times what the best fixed piece has at its second.

| Quirk | Defence | Else |
|---|---|---|
| Overbuilt | x1.12 | health and shield x1.1, dodges refill x0.9 |
| Airy | x0.86 | dodges refill x1.12 |
| Quilted, Fur-lined | x0.94 | 5% off fire, or frost, blows |
| Clear-sighted | x0.92 | parry window +0.01 s |
| Roomy | x0.9 | health x1.15, +3 a tier |
| Jangling | x0.93 | surge fills 5% faster |
| Moth-eaten | x0.8 | health and shield x0.85, its effect starts a rank higher |

## Worn together

Two pieces of a school, then three, then three with the same school's blade in hand (a hall's fixed blades count, its fixed armour does not):

| School | Two | Three | And their blade |
|---|---|---|---|
| Still Water | dodge refill +4% | +7% | chill 8% longer (0.4 s; frost blades) |
| Old Pine | thorns +3% | +6% | openings 5% longer (snare) |
| Lantern Vault | ward from fire +4% | +7% | burn +7% (ember blades) |
| Hollow Drum | guard saved +4% (steady) | +7% | parry bolts +7% (storm blades) |
| Paper Keep | surge +4% | +7% | bleed +3%, never past 20% in all |
| Twelve Below | defence +4% | +7% | guard breaking +6% (quake) |
| Glass Kiln | mirror +4% | +7% | +5% to broken guards (keen) |
| Bagside Forge | health +3% | +5% | damage +3% |
| Crow Wood | parry window +2% | +4% | cutting speed +3% |
| The Big Lads | guard breaking +4% | +7% | damage +4% |
| Bell Sisters | mending +1.2% a minute | +2.4% | surge +6% |
| Night Ferry | arrow damage +4% | +7% | ward from frost +7% |

`add_to` puts these and a quirk's ward into `Run.stats()`, under the caps of `Tune.EFFECT_MOST` (mending 0.4% a second). Against another player
`Run.stats(true)` leaves them out, as `gear_fx` is emptied there; a piece's own numbers count as any armour's do. The slip says how many are worn.

## Where it is

- **In the east's pack** (`tools/build.py` `EAST_FILES`), not in the first download. `Run.wear()` gives the script once the pack is here and null until then, and the
  callers do nothing on null: no drops, none at the smith, no fusing, no bonus. `Run.maker(id)` is the script for either kind of id. Never `preload` it.
- Save key `wrought`, id to row; ids are `f_w` and eight hex digits. `arms.gd` `load_worn` (core) makes them armour again as a save is read, so what the hero wears keeps
  its saved numbers, effect and colours before the pack comes. A build older than this drops them and gives plain gear.
- The hero keeps 24, apart from the weapons' 24, by the same rule. Other players, the shared war and older builds are told the stand-ins (`overworld_remote.gd` `worn`).
- The figure wears the base piece's models in the school's colours (`mj_figure.gd` `_outfit_pieces`); the mantle is dyed too. The war-forged finish does not go over them.
- Drops, beside a generated weapon's and on dice of their own (`ODDS`): foes 4%, elites 18%, bosses 50%, chests 12%, a hall's foes 1.5%. The smith shows two a day at the hero's Guard level.
- **Fusing** is the weapons' bench: worn, at the smith's Worn strip, FUSE lays out the others of its slot. The fed one is gone; the kept one is a rank up in numbers and in its effect
  (to III). If both have the same effect it can grow by two; else the fed one's effect can take the place of its own (a common piece has none, so it gains one).

Testing: `node tools/check.js wear` (`wear_bot.gd`, `--wear-test`, then a duel in three Old Pine pieces). `--forge-wear=SEED:LEVEL[:part=value,...]` puts one on in a duel or on the
land once the pack is here (parts: slot, school, rarity, quirk, effect, from); it can be given several times, and then `WEARSET` lines say which bonus is on.

## Re-forging

The smith changes a generated piece's quirk, or its procs (armour: its effect), for garlic, dearer each time, and the player keeps the old or the new:
`docs/MAKING.md`, "Forging again". A row that was forged again has `recasts` (how often) and perhaps `plain` (its numbers with no quirk).
