# Lantern House • Playtest 07

In Ballusbag, press L or click Lantern House under the map. Drag the view to look around. Use Tables or Esc between hands and again to return to the same spot. The first village quest gives 30 garlic. There is no free bankroll. Stakes use the story save in this playtest folder.

- Hold’em seats the equipped Heir and three villagers. The buy-in is 20 garlic with 1/2 blinds. The wallet tracks uncommitted chips. Check, call, fold, raise to a total or go all in. The button rotates between local hands. Side pots, split pots, short raises and all-in runouts are handled in `holdem.gd`.
- Roulette uses a single zero and chips of 1, 5, 10 or 25. Bet on numbers, lines between numbers, four-way intersections, dozens, columns or outside bets. Undo and clear release chips before a spin. Spin locks bets. The ball lands on the pocket used to settle the slips.
- Offline and Online.cmd use the same isolated Playtest folder. Run only one at a time. Use distinct saves for friends. Pick Host Hold’em or Host roulette on one client and enter the code on the other. P means 20 garlic. R means roulette from 1. Each code lasts one round. The other Heir occupies the opposite seat. Both people lock bets with SPIN on roulette. The host runs two bots in poker. Online turns time out to check or fold after 30 seconds.

## By pad or keys

What can be pressed is `spots()` in `lantern_house.gd` (the mat's are `roulette.gd`'s), which `desk_spots.gd` hands to the pad and the arrow keys move a ring between. The button in the village is the last stop on the pad's row of seals (Start).

| Page | Starts on | Then | B or Esc |
| --- | --- | --- | --- |
| Ballusbag | Start: the row of seals | right to Bag, down to Lantern House, A. Keys: L | the pointer goes |
| Tables | Hold'em | down to Roulette, the friend's buttons and the code when online, Leave last (top right) | leaves |
| Roulette | the chip in hand | up to the mat, right along the chips, down to UNDO, CLEAR, REPEAT, SPIN, RETURN | the tables, chips returned. While it spins: stays |
| Hold'em, our turn | Call or Check | left to Fold, right to −, Raise, +, All in, up to Tables | stays until the hand is over |
| Hold'em, settled | Deal next hand | up to Tables | the tables |
| Invite | Copy invite | up to Tables | the tables |

Enter, E or Space press what the ring is on. The mat's edges and corners (splits, fours) are reached by the pad's right stick, or by Shift with an arrow. A friend's code can be typed only on a keyboard. L does nothing in a raid (it is the slam there), in a cutscene, in a conversation or on an open page.

Checks: the desktop build's `--lanterntest --start=act2 --start-fresh --at=3.4,28.2` (`desk_test.gd`) walks all of it; `node tools/hud_shots.js OUTDIR after` takes the pictures at five window sizes.

## Trust boundary

The existing public MQTT relay transports messages. A code routes the invitation. It cannot authenticate a person or protect traffic from observers. The host can inspect the deal and the saves are local. Use disposable profiles with trusted friends. Ordinary snapshots omit the deck and unrevealed opposing cards. The rules reject malformed snapshots and out-of-turn actions, but there is no trusted settlement service. On disconnection the committed portion may be lost. Uncommitted chips stay in the local wallet. No real-money stakes.

Before wider play, design authenticated invites, private card delivery, durable escrow and idempotent settlement with disconnect and recovery tests. Add persistent seats, rematches and more human seats. Review the economy before allowing online winnings into a live save. Test on two separate networks. Revisit hand poses, camera orbit and small-screen type.

## How the room is drawn

- `lantern_room.gd` takes its materials from `Mats` and writes each colour as drawn (the look's ramp would turn wood to slate). In the cel look lamps light nothing, so the room has a key light of its own (`_key`); the walls cast no shadow because the light comes from outside them.
- `seated.gd` poses whoever sits, every frame, from the bones' rests: legs, a bent back, eyes on the table and both forearms on it. `rest_at` is where the wrists lie. `lantern_room.gd` `see` moves them back to the rim for the wheel. What hangs on the hands is hidden.
- Pictures and numbers of it, and of the cast, for any commit (Linux, headless Chromium, writes nothing in the repo): `python3 tools/lantern/look.py OUTDIR [--rev=REV] [--only=room,cast]`. A hand on the table reads height 0.86 to 0.89 and 1.3 to 1.4 from the middle.

## Reproduce the checks

Use Windows with Python 3.12 and an extracted Godot 4.5.2 desktop game executable. From the root, substitute the actual executable path below. Both commands use a temporary instrumented pack built from the checkout. They leave the original game and its saves alone.

```
python tools/lantern/check.py path/to/BonsaiBadmen44.exe
python tools/lantern/check.py path/to/BonsaiBadmen44.exe --pair
python tools/act1_cost.py
```

On Linux `check.py` takes the Godot binary itself (`tools/get_godot.sh DIR` prints its path), headless. The bad network, the bad player and the closed window are `tools/lantern/qa.js` (Linux; rules, wire, saves and browser; its head says how to run a part or one case). It uses loopback relays and throwaway saves only, and reads every wallet from the save on disk.

```
GODOT_BIN=$(tools/get_godot.sh ~/godot) node tools/lantern/qa.js
```

The pair test uses the repo's Playwright, Aedes and ws packages in tools. It starts a loopback broker, runs two independent clients and compares the winner, stacks, local wallet deltas and roulette number. The rules test includes 100 seeded poker simulations and roulette refunds and payouts. The [cost report](act1_cost.md) covers the quest-only floor at 1× and 10×, excluding loot and optional activities.

The lantern mesh is authored by the [Blender script](../tools/waystone/build.py). Copy its generated waystone.json to game/data after review. No external asset pack is needed.
