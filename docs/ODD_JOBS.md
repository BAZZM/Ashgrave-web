# The odd jobs

The people at the regions' own buildings (`docs/ART_BIBLE_CEL.md`, section 11). Built 30 Dec 2026 as Claude's pick, on the owner's
word of 28 Dec (depth without his input; things may be "quite funny and slightly out of place as long as they look good and are well
developed"). The words and designs are Claude's; the owner has not seen them.

Eight have a small job, each a different thing to do with the hands. None is a quest, none has a fight, none is marked on a map.

| id | Who and where | What the player does | What goes wrong | Pays |
|---|---|---|---|---|
| `crows` | Jed, at the rice in the south meadow | Run at four crows; each settles once more, then goes | A walk only moves a crow along | 220 garlic, Agility |
| `pots` | Enid, at a kiln in Gibbet Wood | Pull a pot when it is the colour of a persimmon, three times | Raw, late, or a puddle | 230, Smithing |
| `eel` | Wet Norman, in a hut village in Mirefen | Watch which of three baskets has the eel, three rounds, each quicker | A boot, and the round again | 240, Fishing |
| `pose` | Ambrose, at the seated giant in the Delf | Stand still on a round stone for ten seconds | A step starts it again | 240, Guard |
| `wedges` | A monk leaning on the pagoda, Kingsrubble | Find five wedges about the yard (a red knob on each) and bring them | He waits | 260, Guard |
| `tea` | Mrs Oolong, by the lake | Take three cups to a duck, a stone fox and a bucket, each its own | The guest will not have it | 220, Cooking |
| `edge` | Wilf, at the giant's sword in the Ashlands | Run three laps about the sword without a stop | It goes cold, or he has run off with the stone | 250, Blade |
| `flash` | Cyril, at a signal tower on the moor | Count the lantern's flashes and press as many back, three times | A much bigger fire is lit far away | 240, Archery |

All eight: 800 garlic and Guard, once. Ten more only talk, three lines each: farms, a mill, tea houses, a lodge, a smelter, a
castle corner, a hut village and a second signal tower.

## How it is built

- `game/land/folk.gd`, in the land's pack: desktop tier only, as the buildings are. It extends `byways.gd` for its drawing. `JOBS` and
  `TALK` say who stands where: the building's kind, a spot near the one meant, and a place in that building's own metres (x along its
  front, z out from it). So they follow when `tools/region_plan.py` moves a building.
- `game/land/regions.gd` keeps the ground about each clear of trees, stands them once the chunk is up (one a frame) and takes them away
  with the buildings when a clan or a home takes the ground.
- The figures wear outfits the game has already (`npc_*` in `rig.json`): no new models. The props are plain round shapes.
- The save's `byway` holds each one's stage beside the byways'; the tally's payment is `paid_f`. How far a job has got is not saved.

## Check

`node tools/check.js way-folk` (`folk_bot.gd`): each stands on ground a hero can reach, each job is played wrong and then right, the
sums are paid, and one leaves when a home takes his ground. `--folk-only=tea,edge` with `--probe` plays some of them.
Pictures: `--autoplay=gather --delf-test --way-folk-shot=<id> --folk-stage=N --booky=2 --quality=full` (about a minute: the clothes come late).
