# Boss acts

Each boss that fights alone has one trick of its own between its blows, so that no two boss fights are the same fight with
different numbers. `game/scripts/boss_acts.gd` runs them, `game/data/boss_acts.json` says who has which, how often it comes and
what is said. Hall bosses keep their room laws (`docs/DUNGEONS.md`) and named bands keep their set plays (`docs/GROUP_FIGHTS.md`):
an act never runs in a group, in a duel with laws, or against another player.

| Boss | Act | What happens | Right answer | Otherwise |
|---|---|---|---|---|
| The Cinder Warden | `toll` | asks 5 garlic, then 15, then 40 | hold block to pay (free to the penniless): he looks away, open 2.6 s | a cut refuses: one harder overhead. Waiting: nothing |
| Ashbound Duelist | `bow` | bows; roused, she feints twice to test it | keep still: open 2.6 s | a cut is rude: three fast cuts |
| Gravemaul | `stuck` | leaps from the second combo on, then every third | dodge: the maul sticks, open 1.8 times as long | the slam lands |
| Keeper of the Grave Gate | `bolts` | bars the gate | three cuts in the order shown, inside 5.4 s (4.2 s roused): open, a third of his posture | barred: cuts do 55% for 9 s |
| The Hollow Regent | `says` | Regent says: KNEEL (block), RISE (cut up), BOW (cut down) | obey, but only what he *says* he says: open 3 s | a trap obeyed or an order missed: a combo |
| The Usurper King | `says` | the same, in thy own voice | | |
| The Drowned Abbess | `tide` | water rises all fight long | each parry sends some back | full: no dodging until a parry |
| Big Gaz Cindermouth | `breath` | breathes in for 3.6 s and swells | four cuts (six roused): he swallows it, open 3 s | a heavy thrust, 1.5 times |
| The Precentor | `verse` | sings his next combo, 3 to 5 strokes | come through it unhurt: open 3 s | the blows are the price. Roused, he shows no tell in it |
| The Unburied King | `grave` | each wound sinks the hero a step: slower dodge charges, and none at three | a perfect parry climbs out one step | |
| | | below 60% health he takes the hero for his son, once | hold still: open 4 s, out of the grave | a cut: two heavy blows |
| Jamsheed | `ledger` | writes down the hero's favourite cut | use another: the known one does 40% until the next page. A different cut while he writes blots it | |
| Rombald | `legged` | below 55% health he runs and throws rocks, three at most | send one back (a late swipe up): open 3.6 s | he comes back when he runs out |
| The Dancing Bear | `dance` | shows steps | dodge the way each points: open 3.4 s, a quarter of his posture | a cut or a wrong step: a combo |
| The Peregrine | `stoop` | flies out of sight, her shadow stays | dodge the dive: talons stuck, open 1.6 times as long | the slam lands |
| Neil the Seal | `snore` | nods off in the middle of the fight | one cut to a snore, three of them (four roused): still asleep, open 3.2 s | a cut in the quiet wakes him: two blows |
| The White Doe of Barden | `lights` | goes into the mist; three lights change places three times (five roused, and faster) | cut toward hers: open 3.2 s | a bolt out of the mist |
| Captain Flash Maud | `flash` | counts in a big finish, and cheats at it when roused | raise the guard on EIGHT and not before: she dazzles herself, open 3.2 s | her next combo has no tells. Too soon: from the top, twice |
| The Night Foreman | `pulls` | three pulls and a rest, twice round; roused, faster, and he does not call the second round | cut down on each pull, nothing on the rest: open 3.2 s | a cut on the rest, or a missed pull: his three |
| Alderman Pomfret | `ballot` | two ballot papers (three roused, and worded by himself) | cut toward the one vote against him: open 3.2 s | he is elected: a combo |
| The Knocker-Up | `knock` | knocks 2 to 4 times (3 to 5 roused, with a pause to trip on) | as many cuts, then stop: open 3.2 s | a miscount: two thrusts. No answer: an overhead |

Rules every act keeps: it takes no health by itself, a wrong answer costs an opening or brings a blow that is told like any other,
and the paper slip always says what to do. Lines follow the house voice (Yorkshire, dry, never winking at the player).

**Where it is.** In the east's pack (`tools/build.py` `EAST_FILES`), because the core pack is full. The land mounts it long before
a boss is met; until then the boss fights as it did before. `duel.gd` `_boss_acts` makes it as the duel's `law`, and `input_swipe`
offers it each swipe (`law_event("swipe:L")`), which it takes only while it is asking something.

**A new one.** A row under the foe's display name, then `_ask_<act>` (put a slip up with `_put`), and any of `_hold_<act>` (each
tick), `_cut_<act>` (a swipe) and `_done_<act>` (time ran out); settle it with `_reward` or `_price`. A trick that runs all fight is
a case in `_rule`, `stops` and `value`. `first` is how many combos pass before it, `every` how many between.

**Trying one.** `node tools/check.js --probe "--autoplay=x --wild=gaz --skills=30 --acts=right"`; `wrong` and `none` answer so,
`--acts=show:1.0` stops the fight for a picture when an ask is a second old, `--acts=show:0:2` when a gauge stands at 2. `--act=snore` gives an act to whatever
foe is fought, for the ones whose own fight is far off. Tower
guardians: `--kind=guardian --floor=1..5`. The check is `boss-acts` (about four minutes).
