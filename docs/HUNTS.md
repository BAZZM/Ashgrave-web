# Hunts, the marked, finds and marks

Four small reasons to go out again. The owner asked for hunts to choose from, rare foes behind a skill with better drops, gathering that
surprises, and a next goal in every skill. The names, words and numbers are Claude's.

## The Tally Post

E at the Tally Post in south Ballusbag opens its page: three slips, EASY, FAIR and HARD. Each names a foe, its land, how many, the garlic, the
Slaying XP and a prize. They are drawn from the hero's combat level (up to 2, 4 and 9 levels above it), each from another land where there is
one, and are new each day (midnight, UTC) and each time a hunt is handed in.

| Slip | Foes | Prize |
|---|---|---|
| Easy | 3 | materials somebody at that level wants (`hunts.json` `wants`) |
| Fair | 4 | the same and one more of them, or a whetstone |
| Hard | 5 | a generated weapon, named on the slip before you go |

**Streak.** Every hunt handed in raises the next one's pay by 4%, to 32% at eight in a row. Dropping a hunt ends it. Dying does not.

The hunt in hand is the save's `task`, the same keys as before (`foe need have gold xp`) with `tier` and `prize` added, so an old save's hunt is paid as it
was. Without the east's pack the Tallyman picks one hunt, the old way (`overworld_interact.gd` `_task_talk`, which still pays a finished one).

## The marked

Fifteen named foes (`hunts.json` `marked`), each a wild foe with more health and a harder hand, larger, with a pole on its back: a lit red paper lantern and the
Tallyman's bill. Three are out each day, one from each five of the list, at spots worked out from the date, so they are the same for every
player; all fifteen come round in five days. They wait where they stand and never chase.

Without its contract a marked foe can only be looked at (you get its story). The contract is signed on the same page and asks for a Slaying level, 1 to 45. It is
kept until the foe is down, over midnight too; one at a time. The spot is then marked on both maps and the embers lead there.

Down, it pays its bounty (double the first time), a whetstone, a weapon for certain (at a boss's luck from Slaying 10 up), Slaying XP and a hunt's worth of calm for its
land, on top of its own drops, which are its kind's rolled as an elite's. It is gone till another day. They stand in the scroll's tally too.

How: each is a quest foe (`quest_foes.gd`) whose row (`like`, `hp`, `dmg`, `scale`, `rig`) `hunts.gd` puts in with foes.json `quest`; no wild
foe's row is touched. `_gate` turns it from a thing to look at into one to fight.

## Finds

After each gather `finds.gd` may turn up something else (`data/finds.json`): gritstone and ember glass from rocks, rooks' nests and old arrows from
trees, notes in bottles, bell bronze and a pair of boots from the water, purses, red thread and a toad from the herbs. Gritstone is about 1
in 9 on iron and ember, 1 in 25 on copper. The odds grow 1% of themselves a level past the spot's own (60% at most), with the skill's level 45 mark, and double with
the magpie charm (`settings.charm[0]`). A find whose material has no row in `crafting.json` is passed over.

## Marks

Every skill gives something at 10, 20, 30, 45, 60, 80 and 99 (`skills.json` `marks`, read by `skill_marks.gd`). Pressing a skill on the SKILLS page opens its list:
those reached, the next one lit with the XP to go, what it opens next, and the finds so far. Reaching one says so.

| Skills | What the marks do | Where |
|---|---|---|
| Mining, Woodcutting, Fishing, Foraging | two at once, a spot not worn, faster, more finds | `overworld_interact.gd` `_tick_gather` |
| Smithing, Cooking, Alchemy, Fletching | an ingredient back, one extra, longer oils, more arrows | `Craft.make`, one line |
| Blade, Guard, Vitality, Sorcery | mastery, shield, better meals, mana | `run.gd` |
| Archery, Slaying, Agility | extra hides, hunt pay, fuller caches on high places | `overworld_interact.gd`, `hunts.gd` |

## Save and tests

Save key `hunts`: `day`, `n`, `slips`, `streak`, `contract`, `down` (at the head of `hunts.gd`). Finds are counted in `tally.found`.

`node tools/check.js hunts`; `HUNTS_SHOTS=DIR` takes its pictures. `--marked=scarecrow` stands that one nine metres from the hero.
