# Brimstone Rocks: people, foes, quests

People: Brother Scrawl (502.5,-1), Crag Nipper (509,-3), Mam Shipton (533,30). Rest fire `brim_fire` (fast travel).
Spots: `desk`, `springs`, `idol`, `needle`.

Foes: `cragrat` Crag Rat (20), `crowlad` Crow Lad (22), boss `dancing_bear` The Dancing Bear (25, at `idol` + (0,-4.5),
only while `brim_bear` is active; that spot must be open ground).

All four quests open after `a1_stair` and any one Toffley quest (`game/data/quests_brim.json`).

| quest | giver | steps | reward |
|---|---|---|---|
| The Crow Road `brim_road` | Nipper | reach needle; 4 cragrat/crowlad; reach idol; talk | 300 garlic, agility 450, slaying 180, 2 tonic |
| Ink for the Desk `brim_ink` | Scrawl | bring 2 rook feather, 3 cinder, 3 bogroot; reach springs; talk | 360, sorcery 420, alchemy 260, 2 ember ore |
| Set in Stone `brim_well` | Shipton | bring 2 pike, 3 hide, 4 bone; reach springs; choose (pay 150 for 1 ember glass, or not) | 420, foraging 300, cooking 240, 3 tonic |
| The Dancing Bear `brim_bear` | Shipton | kill dancing_bear; choose spare or end | 600, slaying 460, guard 220, sorcery 200, 4 cinder, 1 crown shard |

Not done: no step can test a climb or an opened chest, so `brim_road` is proved by reaching the Needle and the Idol from
the ground (spots are out of reach while aloft). The chests are a bonus and no quest depends on them. Not run in game.

Check (after a build): `node tools/check.js brim-quests` (`toffq_bot.gd`, `--questbot=brim`); re-pin content.
