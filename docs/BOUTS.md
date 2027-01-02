# Old Sumi's ring: rematches with beaten bosses

Old Sumi is a blind ink painter who sits by a painted ring on the grass east of Ballusbag (54, 22). For garlic, paid up
front, he paints a boss the hero has already beaten. The ink stands up and fights: the boss's own figure sunk in black
with its own colour round the edge, and its own moves, lines and trick (`docs/BOSS_ACTS.md`).

- `game/scripts/bouts.gd`: him, his ring, the rules, the painting and the pay (its head says how).
- `game/scripts/world_hud_bouts.gd`: his page, twelve hanging scrolls and a slip with RANK and FIGHT.
- `game/data/bouts.json`: every number and every word.

All three ship in the east's pack. `overworld_duels.gd` `_bouts` makes the ring when the hero comes within 66 m.

## The rules

- **Who can be painted.** A boss the hero has had down (the tally, its first drop, or a quest that is past it). The others hang as bare sheets with a hint.
- **The door.** Each boss asks for one skill, which rises a little each rank.
- **Ranks.** Five for each boss. Beating one opens the next; a lower one can be fought again.
- **The fee.** The boss's fee times the rank's. It is never given back on a loss, and a loss costs nothing else. If the
  hero walks 17 m off before the ink stands up, it is.
- **The pay.** The boss's own spoils again (not its first-time drop), whetstones, rolls at generated weapons and
  armour at the boss's level plus the rank's, a chance at a piece of
  Sumi's own set (`Loot.roll_theme("sumi", chance)`; nothing while no item has that theme, and a cinder vial in place of a
  promised one), and a one-time prize for the first win at each rank. Ink carries no
  garlic of its own.
- **Seals.** One for each rank of each boss, sixty in all. He gives the hero a new title at 1, 5, 12, 25, 40 and 60.
- **No story.** The encounter carries `bout`, and `run.gd` `_apply_win` hands it to `reward` before any quest, flag, first
  drop, sparing or ending. The kill still counts in the tally.

| Rank | Health | Blows | Fee | Weapon level | Sumi's set | Whetstones | First win also gives |
|---|---|---|---|---|---|---|---|
| Wet Ink | x1.0 | x1.0 | x1.0 | +0 | 12% | 1 | 2 whetstones |
| Second Coat | x1.2 | x1.15 | x1.5 | +3 | 20% | 1 | 2 ember glass |
| Bold Stroke | x1.45 | x1.3 | x2.2 | +6 | 30% | 2 | a piece of Sumi's set, 1 whetstones |
| Master Copy | x1.7 | x1.5 | x3.0 | +10 | 40% | 2 | 1 cinder vial, 2 whetstones |
| Dry For Good | x2.0 | x1.75 | x4.0 | +15 | 55% | 3 | a piece of Sumi's set, 1 crown shard, 3 whetstones |

| Boss | Fee | Skill at rank 1 | More a rank | Own health, blows |
|---|---|---|---|---|
| `abbess` | 90 | Fishing 10 | 3 | x1.4, x1.3 |
| `foreman` | 120 | Smithing 12 | 3 | x1.2, x1.2 |
| `precentor` | 130 | Sorcery 11 | 3 | x1.2, x1.1 |
| `gaz` | 150 | Alchemy 15 | 3 | x1.0, x1.0 |
| `jamsheed_last` | 160 | Blade 22 | 4 | x1.0, x1.0 |
| `king` | 180 | Slaying 14 | 4 | x1.0, x1.0 |
| `knocker_up` | 150 | Guard 20 | 4 | x1.6, x1.2 |
| `white_doe` | 170 | Foraging 16 | 3 | x1.0, x1.0 |
| `rombald` | 180 | Mining 18 | 3 | x1.0, x1.0 |
| `mayor_both` | 190 | Cooking 18 | 3 | x1.0, x1.0 |
| `dancing_bear` | 210 | Agility 22 | 3 | x1.0, x1.0 |
| `peregrine` | 260 | Fletching 24 | 3 | x1.0, x1.0 |

The last column brings an early boss up to the rest; it multiplies the real row, which is not changed.

**The most health a painting has** is `MOST` in `bouts.gd`: 110 for each of the hero's combat levels (20 at the least), and 12% of that more
for each rank past the first. At level 47: 5,170 at Wet Ink, 7,652 at Dry For Good. Without it the King's fifth rank had 9,600.

## Who is left out

- The hall masters: their figures and laws live in the halls' pack, which is fetched only when a hall is entered.
- Mac (nobody beats him), Neil and the sea's bosses, which have figures and rules of their own.
- Fights against a group, and the tower's guardians, who can be met again in the tower.

## Adding a boss

A row in `bosses`: `id` (a boss in `foes.json` `quest`), `face` (its picture in the tally, or empty), `fee`, `hp`, `dmg`, `skill`, `at`,
`step`, `why` (said at a shut door) and `hint` (on the bare sheet). The page has twelve places; a thirteenth needs a new grid.

## The save

`bouts`: `rank` (boss to highest rank beaten), `n` (visits), `said` (titles given), `seen`, `met`; the bonsai's are below. No flags.

## The last bonsai

The second strip on Sumi's page, "Bonsai", and the little tree on the stool by his easel. Every boss of the ring and every
guardian of the tower is a leaf (`game/data/bonsai.json`: a letter, a name, the boss's own tell as a combo). A leaf is grown when its
boss has been beaten, however it ended: sparing counts. Three different leaves make a spar: each is shown once under its boss's name,
then they are asked for nine times, the last three quicker (`bonsai.gd` `spar`). A leaf is kept when none of its blows touched the
hero or was taken on the guard.

- No fee, no XP, no mastery, nothing spent and nobody falls: `duel.gd` `_spar` gives the hero the fair stats of a duel between
  players and ends the fight as a `spar`, neither won nor lost. TRAINING's numbers do not count in it (`duel.gd` `train`), so two friends get the same test. The foe is one plain swordsman of ink, the same for everyone.
- The code is the three letters and a check letter (`FSP-C`). `bonsai.gd` `read` knows only letters of the table, so a code can
  carry nothing else. The order comes from the code alone. A friend's code is entered by tapping its letters; leaves not grown can be
  borrowed that way, but one of the three has to be one's own.
- Adding a leaf changes the check letter and the order of every code (both count in the table's length): agree on the table first.

Why to come back (`bonsai_grow.gd`, rules alone, in the core pack for want of room in the east's; words in `bouts.json` `tree`):

- **Gold leaves.** A leaf of one's own that came three times or oftener in one spar (the showing counts) and was kept every time is
  gold for good: a gold edge on the page, a gold leaf on the drawn tree there and on the one on the stool.
- **Today's cutting.** With no three leaves chosen the COPY CODE button is TODAY'S CUTTING: it chooses the day's three. The code comes
  from the number of the day (UTC) alone, so it is everybody's, needs no leaf of one's own, and every leaf in it comes at least three
  times. The first time all twelve are kept pays one whetstone, once a day. The save keeps the last day paid, so a clock put back pays
  nothing and one put forward pays once a day passed over; a paid day more than a week ahead is taken for a wrong clock and put
  right without paying. Nobody can stop a player who moves the clock on a day at a time: it is one whetstone for a clean spar.
- **The whole tree.** The eighteenth cell is the tree itself. With eight gold leaves (`NEED`) the red button asks for every leaf grown, once
  each, in an order that changes with the day, nothing shown first, each quicker than the last (1.0 down to `FAST` 0.8). Its best is
  kept. Keeping all of it gives the name "the Last Leaf" on the page and a gold pot, once; neither does anything in a fight.

Save, all in `bouts`: `spar` (the best of the last twelve codes), `gold` (letters), `cut` (last day paid), `whole` ([kept, of]), `leaf`.
An older save has only `spar`. Check: `node tools/check.js bonsai`; `BOUTS_SHOTS=<folder> BOUTS_SIZE=844x390` takes its pictures at a size.

## Trying it

`node tools/check.js bouts` plays it. With `BOUTS_SHOTS=<folder>` (and `BOUTS_PAINT=gaz,king`) it takes pictures instead.
