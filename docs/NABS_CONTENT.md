# The Three Nabs: people, foes, quests

People: Tick Clegg, the inn's timekeeper (521.5,298.5), and the runners Dot Fleet (526,293), Bob Cragg (530,297) and
Joss Tarn (532,302). Rest fire `nab_fire` Hawton Hearth (fast travel). Spots: `nab_clock` (starts the race), `whern`,
`pen`, `arches`, `ingle`.

Foes: `rustler` Sheep Rustler (27), `boggart` Bog Boggart (30). No boss, no climb.

The round: clock, Whern Nab, Pen Nab, under Batty Arches, Ingle Nab, clock. Rivals, slowest first: Dot, Bob, Joss.

All six quests open after `a1_stair` and any one Brimstone quest; the races also chain: `nab_clock`, `nab_dot`,
`nab_bob`, `nab_joss` (`game/data/quests_nab.json`).

| quest | giver | steps | reward |
|---|---|---|---|
| Clocking On `nab_clock` | Tick | talk; reach whern, pen, arches, ingle; talk | 650 garlic, agility 700, foraging 300, 2 tonic |
| Dot's Round `nab_dot` | Dot | beat Dot; talk | 750, agility 850, guard 300, 2 tonic |
| Bob's Round `nab_bob` | Bob | beat Bob; talk | 900, agility 1100, guard 400, 2 tonic, 3 ember ore |
| Joss's Round `nab_joss` | Joss | beat Joss; talk | 1400, agility 1600, guard 600, slaying 400, 6 cinder, 2 crown shard |
| Counting Sheep `nab_rustlers` | Tick | 4 rustler/boggart; talk | 750, slaying 750, agility 600, 3 wolf fang, 2 tonic |
| Runner's Tea `nab_tea` | Tick | bring 2 roast meat, 3 marigold, 2 bogroot; choose (share: 2 more tonic; sell: 250 more garlic) | 700, agility 600, cooking 700, 1 ember glass |
| The Long Round `nab_long` | Tick | beat Dot round the Long Round (post on the green); talk | 1400, agility 2200, 1 ember glass |

`race` steps are completed by `Quests.step_event("race", rival)`; a runner already beaten before the quest was taken
passes the step at once (the clock would not send them again).

Check (after a build): `--questbot=nab` (`toffq_bot.gd`) walks `nab_clock`, `nab_rustlers` and `nab_tea`; the races are
not run by it. Not run in game.
