# The ninja cruiser Midnight, and One More Hour

The owner's ask (27 Dec 2026): a quest on Major Buang, for whom the crew of a US warship pushed helicopters overboard, with
griffins for the helicopters and a huge ninja cruiser in a sea made for it. Names, words and rules below are Claude's picks.

## What it is based on

On 29 April 1975, as Saigon fell, Major Buang-Ly of the South Vietnamese air force flew a two-seat O-1 Bird Dog out to sea
with his wife and their five children aboard. He had no radio. He circled the carrier USS Midway and dropped notes; the first
ones blew over the side, and the one that was read asked for the helicopters to be moved so that he could land, and said he
could fly for one more hour. Captain Lawrence Chambers had helicopters pushed into the sea and turned the ship into the wind.
The major landed safely, on a ship, without a hook. The crew raised money for the family.
Sources: [The Aviationist](https://theaviationist.com/2025/03/14/major-buang-lys-great-escape/),
[Naval History and Heritage Command](https://history.navy.mil/content/history/museums/nnam/education/articles/history-up-close/frequent-wind-delivered-thousands-to-freedom.html),
[HistoryNet](https://www.historynet.com/please-rescue-me.htm).

The game keeps the shape of it and changes the people: Major Binh, Lan and five children in a paper and bamboo kite, Captain
Halyard, and seven griffins. **The griffins are the joke; the family never is.** Keep it so in any new line. No griffin is
hurt: each opens its wings before the water and sits on it, offended.

## The land

- The **Nowt Sea** runs along the whole east side of the map (`land.gd` `shore`, `is_water`). The land's edge for walkers is
  as before but for the strip south of z 204, which now reaches x 742.
- **Robbin' Hood's Quay** (`Land.QUAY`): the road's end from Hawton, a gate, an office, a rest fire, a jetty and Peg's boat.
- The **Midnight** (`Land.SHIP`, 120 long, deck at 9): the decks, jetty and stair are ground (`Land.deck`), so walking, saving
  and prompts work aboard as anywhere. The sides stop a walker; a jump goes overboard, and the hero is put back on the deck.
  `Land.deck` and `tools/sea_parts.py` hold the same numbers: change both.
- The places aboard are rows of `Land.PLACES` that the land never builds (`NOT_HERE`): the map, the guide and the robots read
  them, and `sea.gd` stands the people there.

## The quest (`data/quests_sea.json`, id `sea_hour`)

Peg gives it once `a1_stair` is done. Out by boat; hear the Captain; watch three notes fall (two blow away, one can be read);
hear the order; push seven griffins overboard; catch the kite as it lands; meet Binh; and put 200 garlic in the hat, or shake
hands. Pays 1200 garlic, 900 Agility, 600 Guard, 3 tonics. Its own step kind is `sea` (`docs/CONTENT_DATA.md`).

- **Pushing** (`sea_deck.gd`): walk into a griffin to shove it, E for a heave. Weight sets the pace (Little Alan 0.7, Big
  Brenda 2.4). The deckhands run to whichever one you are at. `HOUR` is 120 s; a robot needs 33. If it runs out, the griffins
  fly back and it starts again; nothing is lost. The clock stops while a page is open or the hero is ashore.
- **The landing**: the kite comes over the stern down the red line. Be within 3 of it and you have hold of it. Missed, it goes
  off the bow and comes round; the third time the deckhands catch it themselves, so nobody can be stuck.
- Afterwards the family lives by the quay.

## After the hour (28 Dec 2026, the owner's "do all")

Three quests follow, each the next one's door: `sea_catch`, `sea_wings`, `sea_rival`. Numbers named below are in the scripts.

- **Fishing** (`sea_fish.gd`, *Something for Derek*): cast from the jetty, the landing stage or the ship's stern; pull when the
  float goes under. Too soon or too late catches nothing and costs nothing. Now and then it is a boot with garlic in it. The
  herring is a real item (sells, and cooks into a kipper). Verna wants all seven griffins fed; Derek eats last.
- **Riding a griffin** (`sea_fly.gd`, *The Long Way Down*): RIDE on Derek. The stick steers and climbs, he flies on by himself.
  Nine hoops round the ship, with the best time kept (flag `sea_best`). He lands on either ship or the quay, where a whistle on
  the jetty calls him. The castle, the water and the edge of his air turn him; nobody falls off, and he flies only over the sea.
- **The rival** (`sea_rival.gd`, *In Broad Daylight*): the *Illumination*, a pleasure barge lit like a seaside front, sails in
  from the north. Four racks of rockets keep callers off; three hits send Derek home, and a rack stays quiet once a
  herring lands on it (the gulls see to the rest). Aboard is Captain Flash Maud, a duel at level 28, then Little Alan to
  bring home and a choice: put the lamps out, or leave them lit. The choice stays (flag `sea_rival`).
- The *Illumination* is ground to walk on only once she has come (flag `sea_glare`). A save made on her deck opens there:
  chunks past the map's edge run the sea's step alone (`overworld_terrain.gd` `_start_chunk`).
- No griffin is hurt here either: a rocket sends him home in a huff.

## The king and the tide (28 Dec 2026, the owner's "progress creative depth without my input")

Two quests that are one joke, told from both ends: a small king thinks the sea obeys him, and the reason the waves come and go
is that somebody very large has been pulling the sea up over herself at night. Claude's picks throughout. **He is never told
to his face, and she is never a monster**: keep both so in any new line.

- **The King of Nowt** (`sea_tide`, `sea_tide.gd`; after `sea_hour`): on the quay's north end sits a king with a blank flag and
  a crab for a court. Waves come at his throne in three lanes; stand on the ring a wave is making for and press BACK! as it
  arrives. Too soon does nothing. Seven end it; three that reach his feet begin it again (nothing is lost). The seventh leaves
  a ball of red wool. Choice kept in flag `sea_tide`: `crowned` or `told`.
- **Eight Sleeves** (`sea_knit`, `sea_wool.gd`; after `sea_tide` and `sea_wings`): the red thread lies on the water from the
  king's feet to *The Dropped Stitch*, a wool barge at (655, 165), reached on Derek. Its keeper is Wyn, a retired ninja; its one
  customer is Doreen, a shy kraken in glasses. She moves her needles in an order and the hero runs to the same colours: rows of
  3, 4, 4 and 5, two sleeves a row. A wrong colour only begins that row again, a little slower each time. Choice kept in flag
  `sea_knit`: a `herring` or an `anchor` on the front.
- What stays: Doreen sits up in her jumper by the barge, seen from the ship; the *Midnight*'s dragon has a bobble hat; the king
  takes the credit for the calm.
- **The hoop board** (`sea_board.gd`, on the ship's deck aft of the castle): the round of the nine hoops with the crew's own
  times, the hero's and other players'. Theirs come as the fell races' do (`docs/NABS.md`, "The times board"): the hoop time is
  key `s` of the same kept message, times heard are kept in the save (`nab_race.hoops`, 30 at most), nothing under 15 s is
  believed. Not yet tried between real players on the public relays.
- The quay's head is now stone out to x 644.6 (it was walkable there before, with nothing drawn under the hero's feet).

## The files

- `game/scripts/sea_gate.gd` (the east's pack): the water and its shader; fetches the rest.
- `game/sea/` (`sea_<hash>.wasm`, a pack of its own, `docs/PERF_BUDGET.md`): `sea.gd` the ship, quay, boat, people; `sea_deck.gd`
  the griffins, deckhands, notes and kite; `sea_kit.gd` puts up the models; `parts.bin` the models; `sea_fish.gd`, `sea_fly.gd`, `sea_rival.gd` the three above;
  `sea_tide.gd`, `sea_wool.gd`, `sea_board.gd` the king, the kraken and the board.
- `tools/sea_parts.py` makes `parts.bin` (`--look DIR` draws them for checking). The griffins, Doreen with her arms and knitting, and the wool
  barge are modelled in Blender (`tools/parts/oni/griffin_*.glb`, `kraken_*.glb`); `--griffins` and `--kraken` put only those into the pack.
- `game/scripts/sea_bot.gd`: checks `sea`, `sea-wings` and `sea-wool` (two robots at once each, about 75 s). Pictures: `--autoplay=gather --delf-test
  --sea-shot=N` or `--sea-tour=N,N` with `--sea-step=0..7|99` and `--sea-hud`; `--sea-late=N` for the later quests (pictures 12 to 22, `--sea-fly`, `--sea-fight`), `--sea-tide=N` and `--sea-knit=N` to stand at a step of
  those two, `--sea-hold=MS` to look longer (a figure takes half a minute to dress on a slow machine).
