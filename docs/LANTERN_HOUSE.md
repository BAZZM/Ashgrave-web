# Lantern House • Playtest 07

In Ballusbag, press L or click Lantern House under the map. Drag the view to look around. Use Tables or Esc between hands and again to return to the same spot. The first village quest gives 30 garlic. There is no free bankroll. Stakes use the story save in this playtest folder.

- Hold’em seats the equipped Heir and three villagers. The buy-in is 20 garlic with 1/2 blinds. The whole buy-in leaves the wallet when the cards are dealt and what is left of it comes back when the hand is over. Check, call, fold, raise to a total or go all in. The button rotates between local hands. Side pots, split pots, short raises and all-in runouts are handled in `holdem.gd`.
- Roulette uses a single zero and chips of 1, 5, 10 or 25. Bet on numbers, lines between numbers, four-way intersections, dozens, columns or outside bets. Undo and clear release chips before a spin. Spin locks bets. The ball lands on the pocket used to settle the slips.
- Offline and Online.cmd use the same isolated Playtest folder. Use distinct saves for friends. Pick Host Hold’em or Host roulette on one client and enter the code on the other. P means 20 garlic. R means roulette from 1. Each code lasts one round. The other Heir occupies the opposite seat. Both people lock bets with SPIN on roulette. The host runs two bots in poker. Online turns time out to check or fold after 30 seconds.

## By pad or keys

What can be pressed is `spots()` in `lantern_house.gd` (the mat's are `roulette.gd`'s), which `desk_spots.gd` hands to the pad and the arrow keys move a ring between. The button in the village is the last stop on the pad's row of seals (Start).

| Page | Starts on | Then | B or Esc |
| --- | --- | --- | --- |
| Ballusbag | Start: the row of seals | right to Bag, down to Lantern House, A. Keys: L | the pointer goes |
| Tables | Hold'em | down to Roulette, the friend's buttons and the code when online, Leave last (top right) | leaves |
| Roulette | the chip in hand | up to the mat, right along the chips, down to UNDO, CLEAR, REPEAT, SPIN, RETURN | the tables, chips returned. While it spins: stays |
| Hold'em, our turn | Call or Check | left to Fold, right to −, Raise, +, ½ pot, Pot, All in, up to Lean in and Tables | stays until the hand is over |
| Hold'em, settled | Deal next hand, or New table once you or all the others are out | up to Tables | the tables |
| Invite | Copy invite | up to Tables | the tables |

Enter, E or Space press what the ring is on. The mat's edges and corners (splits, fours) are reached by the pad's right stick, or by Shift with an arrow. A friend's code can be typed only on a keyboard. L does nothing in a raid (it is the slam there), in a cutscene, in a conversation or on an open page.

Checks: the desktop build's `--lanterntest --start=act2 --start-fresh --at=3.4,28.2` (`desk_test.gd`) walks all of it; `node tools/hud_shots.js OUTDIR after` takes the pictures at five window sizes.

## Trust boundary

Friend tables are for trusted friends only. The host's game deals and can see every card; saves are local files anyone can edit; whoever has the invite code can read the table. No real-money stakes. What is and is not guarded, the round ledger and its rules, and the design for a table host that nobody at the table runs are in [p09/lantern.md](p09/lantern.md).

- The house is a pack of its own, fetched the first time its door is opened ([PERF_BUDGET.md](PERF_BUDGET.md), "The Lantern House's pack"). `lantern_gate.gd` (the door) and `lantern_book.gd` are core and must not preload the rest.
- `lantern_book.gd` is the ledger: every bet goes through `hold`, `note` and `close`. Never change `Run.data.gold` for a table in any other way.
- `lantern_net.gd` seals what is sent with the invite code's key; `lantern_fair.gd` holds the seal, the promise and the replay of a finished hand.
- `lantern_play.gd` is the cards and chips on the felt, played from the rules' state; `lantern_room.gd` has the camera and the ball.
- Codes are 20 characters. A game from before Playtest 09 cannot join and is told so.

## How the pages are drawn

`lantern_page.gd` holds what the four pages share, over `ink_ui.gd`: no boxes. Each other seat, the board, the pot and what just happened are
slips of paper. This player's stack, bet, cards and hand are on the one cloth. Fold, Check or Call, Bet or Raise and All in are round seals with the amount in
them; what is done outside a hand is a pull of the brush. A red pull across a slip says who is thinking, a jade one on the cloth that it is your turn; a red stamp
says who won. The roulette mat is one kept mesh.

- Text keeps to sizes the HUD draws already (15 to 24, 30, 36; a card's rank is one size, scaled). On the phone tier everything with a figure in it is in the
  plain face: the carved face's 1 reads as an I.
- What can be pressed is still `actions`, so `spots()`, the keys and the pad follow what is drawn. A new button is `_btn` or `_seal`.
- The village button is put away while a page is open, and while the map or the report of a raid is (`raid.gd` `paper()`).
- `look.py --only=table` also takes the friend's lobby, an invitation and a hand with the clock running.

## How the room is drawn

- `lantern_room.gd` takes its materials from `Mats` and writes each colour as drawn (the look's ramp would turn wood to slate). In the cel look lamps light nothing, so the room has a key light of its own (`_key`); the walls cast no shadow because the light comes from outside them.
- `seated.gd` poses whoever sits, every frame, from the bones' rests: legs, a bent back, eyes on the table and both forearms on it. `rest_at` is where the wrists lie. `lantern_room.gd` `see` moves them back to the rim for the wheel. What hangs on the hands is hidden.
- Pictures and numbers of it, and of the cast, for any commit (Linux, headless Chromium, writes nothing in the repo): `python3 tools/lantern/look.py OUTDIR [--rev=REV] [--only=room,cast]`. A hand on the table reads height 0.86 to 0.89 and 1.3 to 1.4 from the middle.

## What only the desktop shows (F5, 2 January 2027)

Two scripts in the land's pack, `game/land/lantern_rich.gd` and `lantern_feel.gd`. `lantern_room.gd` `extra(name)` gives one or null; on null (a phone, or
a land pack that never came) the house is drawn exactly as before. They decide nothing: no stake, card or pocket is touched, and they throw their own dice.

- **The room** (`lantern_rich.gd`): the bar and its keeper, casks, a folding screen, the sword rack, a clay tanuki, a hearth, hanging lanterns, a cat, two
  onlookers. `Pen` builds solid shapes with their ink line into one mesh. Lamps light nothing in the cel look, so halos and pools are added light.
- **The eye** (`VIEWS`): lobby, seat, lean, bets, spin. The page covers part of the picture, so `frame` says where on the page the eye's middle is drawn and the
  lens is shifted to it. The Heir sits to the left, clear of the board. During a spin the eye goes low, then follows the ball down.
- **Stakes** (`lantern_feel.gd`): tokens stamped with a bulb (1 clove, 5 red, 10 indigo, 25 brass), in piles of eight, thrown one by one. A slip with the number hangs over each bet
  and the pot. On the mat lost chips go to the house and won ones to the purse; places that paid are ringed; the last nine numbers stand under the wheel.
- **People** (`Pose`, asked by `seated.gd` every frame): a hand to the chin when it is their turn, arms folded once out, both hands behind an all-in, a look under the cards when
  dealt, arms up and round the pot on a win, a hand over the eyes on a loss. Lines are `LINES`. **A rule:** only what every seat can see may move them, never a hidden card.
- Hooks: `seated.gd` `art`, `lantern_play.gd` `feel`, `roulette.gd` `art`, `lantern_house.gd` `feel` and `slip_at`.
- Pictures in half a minute on Linux: `python3 tools/lantern/native_look.py OUTDIR` (`--tier=safe` for the phone's drawing, `--rev=REV` for an older commit).

## The shared table of a sealed realm (F5, 2 January 2027)

`game/land/lantern_shared.gd` (the land's pack, a desktop's alone) is Astra's keeper table (`docs/PHASE_05_CONTRACTS.md`) in this room: two to four friends of one
realm at hold'em or the wheel. It extends `lantern_house.gd` and uses its `_stage`. The realm's page opens it with its TABLE button (`realm_page.gd`, `lantern_gate.gd` `share`) and has it back.

- It knows no rules. Cards, turns, raises and payouts are the host's `table_state`; what a player does is a numbered order (`open_table`, `table_action`). Nothing is shown
  as won before the host says "settled". The story's purse and the house's ledger are neither read nor written.
- Pages (`stage`): friends, mat, asked, wait, hand, spin, off. `_where` reads them off the host's word, so a dropped line or a restarted host comes back to the same page.
- Every page says that it is private play with trusted people, that the host's machine could show its owner every card, and that no real money is in it. Keep that line.
- **What the host does not tell is not made up.** The table names seats by number, so only the one who asked sees everybody's names; nobody is told who folded at a table of
  three or four, what the others held, or, after coming back, where their chips lay on the mat.
- Nobody is issued garlic in a sealed realm, so a new member has nothing to stake until the realm pays some out.
- The same hand-over brought `realm_pacts.gd` (the desktop add-on): alliances between clans and the last happenings, a page of the realm's page.
- Check: `war-table` (a Linux Godot binary, `GODOT_BIN`), two real games by mouse and by keys alone.

## Reproduce the checks

Use Windows with Python 3.12 and an extracted Godot 4.5.2 desktop game executable. From the root, substitute the actual executable path below. Both commands use a temporary instrumented pack built from the checkout. They leave the original game and its saves alone.

```
python tools/lantern/check.py path/to/BonsaiBadmen44.exe
python tools/lantern/check.py path/to/BonsaiBadmen44.exe --pair
python tools/act1_cost.py
```

On Linux `check.py` takes the Godot binary itself (`tools/get_godot.sh DIR` prints its path), headless. The bad network, the bad player and the closed window are `tools/lantern/qa.js` (Linux; rules, ledger, the False Bell, wire, saves and browser; its head says how to run a part or one case). It uses loopback relays and throwaway saves only, and reads every wallet from the save on disk.

```
GODOT_BIN=$(tools/get_godot.sh ~/godot) node tools/lantern/qa.js
```

The pair test uses the repo's Playwright, Aedes and ws packages in tools. It starts a loopback broker, runs two independent clients and compares the winner, stacks, local wallet deltas and roulette number. The rules test includes 100 seeded poker simulations and roulette refunds and payouts. The [cost report](act1_cost.md) covers the quest-only floor at 1× and 10×, excluding loot and optional activities.

The lantern mesh is authored by the [Blender script](../tools/waystone/build.py). Copy its generated waystone.json to game/data after review. No external asset pack is needed.
