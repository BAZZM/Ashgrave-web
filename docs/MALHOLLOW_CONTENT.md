# Malhollow: people, foes, quests

People: Shep Arkwright (440.5,-135.5), Queen Jenny (510,-117), Mad Tup (555,-127). Rest fire `cove_fire` (fast travel).
Spots: `cove`, `foss`, `scar`, `pavement`.

Foes: `drumlad` Thunder Drummer (28), `gryker` Gryke Lurker (30), boss `peregrine` The Peregrine (33, at `pavement` +
(9,2), only while `cove_bird` is active; that spot must be open ground).

All four quests open after `a1_stair` and any one Brimstone quest (`game/data/quests_cove.json`).

| quest | giver | steps | reward |
|---|---|---|---|
| Sheep in a Storm `cove_flock` | Shep | 5 drumlad/gryker; talk | 550 garlic, slaying 650, guard 300, 3 tonic, 2 ember ore |
| Tribute to the Foss `cove_foss` | Jenny | bring 2 cinderfish, 3 ashbloom, 3 marigold; choose (pay 200 for a wolf pelt, or not) | 600, sorcery 600, alchemy 400, 1 ember glass |
| Up the Scar `cove_scar` | Tup | reach scar; reach pavement; talk | 650, agility 800, foraging 300, 3 tonic |
| The Peregrine `cove_bird` | Jenny | kill peregrine; choose spare or ground | 1000, slaying 800, guard 450, sorcery 400, 6 cinder, 2 crown shard |

The top must be ground (`Land.walk_height`), not solids: spots and foes are out of reach while aloft.
The figures use pieces the game already has: the Drummer carries one drum (no ring of drums on its back).

Check (after a build): `node tools/check.js cove-quests` (`toffq_bot.gd`, `--questbot=cove`; its walks up and down the
cliff are skipped, so the climb itself wants its own check); re-pin content. Not run in game.
