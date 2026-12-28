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

## The story: Eleven Lamps, and One Letter Short

Two side quests from Old Hobb (`game/data/quests_elf.json`; plot, names and jokes are Claude's).

- **Eleven Lamps** (`elf_lamps`, once `a1_thirty_first` is done, so in a new player's first minutes): the parish paid for
  eleven street lamps and got a forest. Wake one tree on the tower road, then all six, then tell Hobb. The tower's sign is
  up, up and down again: whoever planted the trees wanted folk back. With that road done there are eleven more.
- (Both are offered after anything of the main story that Hobb has, and before the halls.)
- **One Letter Short** (`elf_wick`, after `a1_stair`): the lamplighter Nora Wick rubbed an E out of the order for ELEVEN
  lamps and planted ELVEN ones. She walked beside the children the vale sends east (`docs/story/ROAD_EAST.md`) and taught
  each a road's sign, so that one who ran could light the way home. They went out when the uncles began to use carts.
  Light the Gibbet Wood road, read Dunn's order, hear Hetty, and choose where Nora's last seed goes (flag `elf_wick`:
  `gate` or `hearth`). Nora's lamp stands there for good; its sign is a long one, and lighting it sends the light through
  every lit lamp in sight.

The step kind is `{"do": "elf", "way": <road of WAYS, "seed" or "paid">, "n": how many lit}`. It reads the save, so trees lit
before the quest count. `Quests.road()` adds the file as soon as the east's pack is here. Check: `elf-quests`.

## How it is built

- `game/scripts/elflamps.gd`: the roads and their trees (`WAYS`), the sign, the light and the drawing. It is in the
  east's pack, because the core pack is full, and `overworld.gd` makes it once the land is played and the pack is there.
- Save key `elflamps`: `{road: [tree numbers], "paid": [roads], "told": 1}`. Trees are saved by number, so add new ones at
  the end of a road's row.
- The trees near the hero are three batches (trees, lights, halos) and one mesh of ground light, on every tier.
- A tree is left out where the player's camp or homestead stands, and the road is then complete without it.
- Nora's lamp is one more row after the roads (`SEED`, `SEED_AT`), smaller, and on no road.
- Places come from `elflamp_bot.gd` `--elf-survey`, which reads the land as built. Run it again after roads move, or when
  something new stands by one, and compare.
- Check: `node tools/check.js elflamps`. Pictures: `--probe "--autoplay=gather --delf-test --elf-shot=N"`.
  `--elflamps=lit` shows every tree lit for a session.
