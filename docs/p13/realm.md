# Turn 13: walking and gathering in a sealed realm (W01, W03)

**Private loopback only, for trusted friends. This is not secure competitive play.** The page and the walk's own line on screen say so.

## What a player can do now

COME IN on the clan page as before, then **WALK THERE**. The hero walks the same land with the realm's people in it. At a spot, E gathers:
the game says "I gather at this spot", and the host answers with a receipt. C or I opens the realm's page, its back seal closes it
without leaving, and DISCONNECT goes home to the story exactly where it was.

## How it holds

| | Who decides | Where |
|---|---|---|
| Where the hero is | The host. Steps are checked as in the open war (15 m/s, 26 m burst, the numbers from before); further is put "back" | `war_host.gd`, `war_realm.gd` |
| Reach of a spot | The host, 3 m from where it has the hero, never from what the order says | `war_ledger.gd` `GATHER` |
| What is given | The host: 1 piece an order. An order with anything but the spot in it is refused | `gather`, `_clean` |
| Bare spots | The host's clock; a spot is bare for everybody, kept in the realm's save | `spots`, `take_spots` |
| Rate | 2 s between two gatherings of one player | `GATHER.every` |
| Once only | The order's number and its receipt, in the same save as the bag and the spot | as in turn 11 |
| The story | `realm_walk.gd` walks a copy of it with saving off, and puts the real one back. No story item, garlic or test gear goes in (U2 to U4) | `realm_walk.gd` |

Offered spots are only those whose goods the realm has a use for; stone and pyre salt are left out.

Two faults found and put right in the host: a line that looked in before it came in never heard the clans' news (since turn 11), and
walking alone did not cause a save, so a crash lost the way walked. It now saves within 5 s of a step, in sealed realms only.

The open war's messages and `online.gd` are unchanged. No key is new in `run.gd`. `realm_walk.gd` ships in the desktop add-on.

## Checks (final code)

| Check | Result |
|---|---|
| `war-gather` (new) | pass, 89 s: 17 orders, 8 gathered, oak 60 to 68. Refused: too far, too fast, an amount, unknown spot, bare spot. Host killed applied, saved and told; line dropped twice; numbers said again gave the same receipt; story save byte for byte the same |
| `war-orders`, `war-receipts` | pass, 108 s and 39 s |
| `war-look`, `war-online`, `war-raiders`, `war-line` | pass, 4/4 in 317 s |
| `war-scar`, `clan`, `clan-feud`, `pin-hud` | pass, 4/4 in 322 s (`clan` picks up `clan-feud` by its name); pins untouched |
| `tools/realm_trial.gd` | 142 ok, 0 FAIL (17 new, on gathering) |
| `tools/sealed_restart_trial.gd` | 52 ok, 0 failures |
| `tools/smoke.js` | ok |
| Download size only | ok: core 2.72 of 2.75 MB, east 0.349 of 0.35, phone tier 11.86 of 11.90, add-on 3.79 of 8.00 |

`war-gather` failed several times while it was being written; the faults were in the robot and in the host (above). The full
`budget` (memory), `--quick` and the whole suite were not run here.

## What is still wrong or missing

- No fighting, guarding, robbing, cannons or building by hand on foot. Raiders can strike the hero, who cannot answer.
- No jumping or dashing in the walk. Settings changed in it are lost with the copy.
- A crash can lose about 5 s of walking; an order asked again may then be refused as too far. Nothing is lost or given twice by it.
- A spot inside another clan's ward is not treated specially.
- A new key still brings a new player's supplies, so one person can take them more than once.
- The corner of the map still lists story things (quests, survey posts). Travel from it is refused.
- Played only by robots, on Linux and in headless Chromium. No person, no Windows, no two computers. JOIN has no robot.

## Note for Astra (turn 14)

Take next, in this order:

1. **Durable writes.** Saves are written beside and renamed, with no fsync: a killed host is proved, a power cut is not. A journal
   of orders would also close the 5 s gap in where people stand.
2. **Who somebody is.** Keys are kept as plain hashes and a new key brings new supplies. Decide invitation or account first; supplies follow.
3. **Two people on two machines**, one on Windows, over a private line, before anything new is added.
4. **Hands on foot**: answering a blow first, since a hero can be struck now. Blows in a sealed realm need orders and receipts where goods change hands (robbing, grave sacks).

Left open on purpose: encryption, fsync, authentication, exchange buttons, fighting and robbing in sealed realms. Until the first
two are done, the host must stay on loopback and the words "trusted friends" must stay on the page.
