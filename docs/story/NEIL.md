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

## Clocking Off, his second half

Written 28 Dec 2026 (the owner to the idle threads: go on in the theme, quests may be "quite funny and slightly out of
place as long as they look good and are well developed"). Check: `node tools/check.js union-quests` (both choices).

The bell that Wren rang was the Night Foreman, and nobody told him that the shift was over either. The jokes are a
strike's; under them it is Wren's story, who was nine and has now said "the shift is over" to both of them.

| Quest | Giver | What happens |
|---|---|---|
| `neil_notice` Final Notice | Old Tam | A brass tag on Neil and a letter: absent sixty years, 788,400 pulls owed. Wren says who sent it |
| `neil_union` One Out, All Out | Daz | The Brotherhood of Seals and Allied Trades: three names (Brannoc, Nan Harrow, Old Hobb) and a flat cap for Neil |
| `neil_foreman` Clocking Off | Sister Wren | The petition is taken to the Drowned Bell, the Foreman is fought, and Wren asks where he should go |

- **The Night Foreman** (`foes.json` `quest.foreman`, `foreman_figure.gd`): a walking temple bell in a straw hat, his rota
  hung on him, a striking log for a weapon. Level 17. Every combination he has is in threes, as the bell was rung.
- **Neil pays what he owes** (`neil_help.gd`): at half the Foreman's health, or sooner if the hero is under 40%, Neil comes
  through on his belly and the Foreman's guard is gone. Once the quest is done he does the same against any boss of the
  land, when the hero is under 40% of his health, once in each twenty minutes of his clock (`flags.neil_owed`). With his
  rope kept he does it asleep. Never in the tower, a hall, a group fight or a two-player duel, and never against himself.
- **The choice** is `flags.neil_foreman`: `tam` (the Foreman fishes in the lake beside Old Tam) or `daz` (he minds Daz's
  cart). `neil.gd` `JOBS` stands him there from then on, and he lifts his hat.
- Neil keeps the flat cap (`neil_figure.gd` `_hat`), in the slide too.

## Rules it keeps

- It gates nothing and is not in the main line. All seven are offered, never started for the player.
- Wren and Tam keep the old cast's dry voice; Daz keeps his own.
- It says nothing about whether the flood will work, and nothing that any of the four endings contradicts.
- The step kind `neil` is "stand within 7 m of him asleep". While a quest wants him he is a red mark on both maps.
- The file is in the east's pack and joins with the walked-out's (`Quests.road()`), so a new game holds none of it.
