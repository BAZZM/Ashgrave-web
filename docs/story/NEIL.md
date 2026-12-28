# Neil the Seal: his story

Written 28 Dec 2026 (the owner: "Expand the Neil storyline"). The design is Claude's; the owner has not yet read it.
Data: `game/data/quests_neil.json` (ids `neil_*`). Check: `node tools/check.js neil-quests`. His fight and his places: `game/scripts/neil.gd`.

## The idea

Wren's order cut cisterns into the tower to drown the pyre. Nobody asked who carried the water up. It was Neil: he came
up the river after herring, as a pup, and the Sisters roped him to the wheel. A bell was rung three times an hour so that
he should not sleep, and the child who rang it was Wren. When the Drowned Bell sank nobody rang, and he lay down where he
was. He has been asleep since, and still does his round in his sleep. That is why he moves every twenty minutes, why he
wakes cross, and what the rope and papers on him are.

| Quest | Giver | What happens |
|---|---|---|
| `neil_lump` The Lump | Daz (after `a1_stair`) | A hill flattened Daz's cart. Stand by it and listen: it counts gates in its sleep, and its label is a rota |
| `neil_nights` Nights: Neil | Sister Wren | The stone at the Drowned Bell; what Old Tam sees at night; what Wren did at nine |
| `neil_shift` Night Shift | Old Tam | He is too tired to eat. Five trout, then wake him and stand firm. He casts his coat, which is what NEILSEAL ARMOUR is |
| `neil_rope` Let Him Lie | Sister Wren | The rope can come off, or stay with a new paper, or he can be rung back to the wheel (Wren refuses). Then do it, and tell Tam |

The choice is `flags.neil_rope`: `free`, `keep` or `ring` (which ends as `free`). It shows on him from then on: no rope, or
the rope with LET HIM LIE on it. He stops saying "heave" and has new words before a fight. He still moves, still fights
and still drops his armour: he likes the view.

## Rules it keeps

- It gates nothing and is not in the main line. All four are offered, never started for the player.
- Wren and Tam keep the old cast's dry voice; Daz keeps his own.
- It says nothing about whether the flood will work, and nothing that any of the four endings contradicts.
- The step kind `neil` is "stand within 7 m of him asleep". While a quest wants him he is a red mark on both maps.
- The file is in the east's pack and joins with the walked-out's (`Quests.road()`), so a new game holds none of it.
