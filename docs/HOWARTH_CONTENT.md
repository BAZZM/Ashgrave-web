# Howarth Edge: people, foes, quests

People: Currer Bell (305.5,266), Ellis Bell (309,252), Acton Bell (294.5,270), their brother Branwell (294,312), and Cath,
the ghost at Top Withens (no place row; her figure is `npc_cath`). Rest fire `edge_fire` (fast travel).
Spots: `parsonage`, `window`, `bull`, `withens`.

Foes: `gytrash` Gytrash (31), `barguest` Barguest (34). No boss.

All five quests open after `a1_stair` and any one Brimstone quest; `edge_ghost` also wants `edge_lamps`
(`game/data/quests_edge.json`).

| quest | giver | steps | reward |
|---|---|---|---|
| Oil for the Lanterns `edge_oil` | Acton | bring 3 cinderfish, 3 bogroot, 4 pine logs; talk | 650 garlic, alchemy 700, foraging 350, 3 tonic |
| Light the Way `edge_lamps` | Currer | 5 lanterns; all 10; reach withens; talk | 800, agility 700, sorcery 500, 3 ember ore, 2 tonic |
| Dogs in the Mist `edge_hounds` | Branwell | 5 gytrash/barguest; talk | 700, slaying 750, guard 400, 3 wolf fang, 2 tonic |
| Let Me In `edge_ghost` | Ellis | reach withens; walk Cath to the window; choose (let her in: 2 more ember glass; leave her: 300 more garlic) | 1200, sorcery 900, guard 500, agility 400, 6 cinder, 2 crown shard |
| Last Orders `edge_bull` | Branwell | bring 2 roast meat, 1 pike stew, 1 tonic; reach bull; choose (pay 200 for 1 ember glass, or not) | 700, cooking 800, foraging 350, 2 tonic |

`lamps` and `escort` steps are completed by `Quests.step_event(kind, value)`.

Check (after a build): `--questbot=edge` (`toffq_bot.gd`) walks `edge_oil`, `edge_hounds` and `edge_bull`. Not run in game.
