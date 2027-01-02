# Who is on the roads

Built 2 Jan 2027 (task F3-13). Six people walk the roads between the lands, each on a stretch of their own, by the clock. None is a quest, none has a fight,
none is marked on a map. Names, words and designs are Claude's; the owner has not seen them. Desktop tier only.

| id | Who, and which road | What the hero does | What goes wrong | Pays |
|---|---|---|---|---|
| `stack` | Stan, a porter under his parcels: the Delf to Toffley | Three parcels get off; pick each up and hand it back | He is 20 m on before you do | 160, Guard |
| `slow` | Mrs Ackroyd walking a tortoise: Howarth to Hawton | Keep behind it for 13 seconds | In front (it thinks it is a race), or more than 6.5 m behind | 160, Foraging |
| `lost` | Mr Pell and his map: over Baht'at Moor | Face the way to the place he names and press E, three times | Any other way | 180, Archery |
| `hat` | Miss Garside under a big hat: Toffley to Boltby Priory | Chase the hat, take it when it sits, bring it back | 45 m from her, it goes home by itself | 180, Agility |
| `post` | Len, express post: Saltcote to Malhollow | Be at the red flag before him (a sprint does it) | He is there first | 200, Agility |
| `night` | Ossie, night watchman: Ballusbag to Mirefen, by night | Walk beside him for 38 m | Running, or leaving him for 7 s | 200, Guard |

All six: 500 garlic, once. Each pays once, may be tried again at once when it goes wrong, and knows the hero afterwards.

## How it is built

- `game/land/play_travel.gd`, a part of `play.gd`: the table of roads, hours and pay, and where the clock has everybody (`by_clock`). At most one of them is made,
  when the hero is within 60 m; the stretches are further apart than that. Everybody but Ossie is out from first light to dusk.
- `game/land/traveller.gd` is that one: the words, what they carry, the walk, and one `_<id>_step` for each job. The figures wear outfits the game has.
- **A stretch must stay clear**: after building beside a road run the check; its `_way` rows try every two metres.
- Save: `travel` holds `{id: 1}` for those helped and `paid`.

## Check

`node tools/check.js play-travel`, or natively `python3 tools/land_native.py run --until="PLAY done" --timeout=110 -- --autoplay=gather --delf-test --play=travel
--live=travel` (55 rows, a minute; `--play-only=hat` for one). Pictures: `--play-shot=hat,0.3,-5,2.4,-6` (who, hour, the camera from them).
