# Elflamps

The owner's idea, 28 December 2026: "make trees that are like eleven streetlights on paths that you have to light up by
using magic", with "eleven" read as "elven". The design below is Claude's reading of it.

**What they are.** Fifty-nine slender pale trees stand by twelve country roads. Each arches over the path like a street
lamp and hangs five glass drops from its curls. They begin dark: slate leaves, dull glass.

**Lighting one.** Stand under it, take the LIGHT prompt (E) and draw the road's sign: three to five strokes with the
walking keys, a swipe each, or the left stick. A wrong stroke begins the sign again; E, Escape or a tap leaves it. The
light leaps from the hero's hand into the tree. Every road has one sign, so the second tree of a road is quicker than the
first and the last is done from memory. Roads near Ballusbag have three strokes, the far ones five.

**What it is good for.**

| | |
| --- | --- |
| One tree | Sorcery experience (`XP_TREE`), and no wild foe comes for a hero within 9 m of it. Walking into a foe still starts the fight. |
| A whole road | the light runs along it from end to end; 15 garlic a tree and more Sorcery, once |
| All twelve | 1,000 garlic, once |

A road shows on the full map, jade for lit and grey for dark, once the hero has lit one of its trees. Lit trees stay lit.

**Not BOOOKINESS.** The amber lanterns by the same roads go dark and come back with the region. Elflamps are jade, the
colour kept for magic, and only the player's own work changes them. They do not count toward a region's level.

## How it is built

- `game/scripts/elflamps.gd`: the roads and their trees (`WAYS`), the sign, the light and the drawing. It is in the
  east's pack, because the core pack is full, and `overworld.gd` makes it once the land is played and the pack is there.
- Save key `elflamps`: `{road: [tree numbers], "paid": [roads], "told": 1}`. Trees are saved by number, so add new ones at
  the end of a road's row.
- The trees near the hero are three batches (trees, lights, halos) and one mesh of ground light, on every tier.
- A tree is left out where the player's camp or homestead stands, and the road is then complete without it.
- Places come from `elflamp_bot.gd` `--elf-survey`, which reads the land as built. Run it again after roads move, or when
  something new stands by one, and compare.
- Check: `node tools/check.js elflamps`. Pictures: `--probe "--autoplay=gather --delf-test --elf-shot=N"`.
  `--elflamps=lit` shows every tree lit for a session.
