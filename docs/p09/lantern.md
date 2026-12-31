# Playtest 09: the Lantern House

**Friend tables are for trusted friends only.** One player's own game deals, runs the villagers and keeps the account. Nothing below makes them a fair competition between strangers, and no text in the game says it does.

## Hold'em rules: what was wrong

| Was | Now |
| --- | --- |
| When a seat was knocked out, somebody could post the big blind twice or be skipped | The big blind goes to the next seat still in, every hand; heads up the button posts the small blind, acts first before the flop and last after |
| Chips nobody had called could go into a pot, and could vanish when the one who paid the most left | Uncalled chips go back to whoever put them in; pots are cut only at the stakes of seats still in; the total is constant at every step |
| Hands were shown in seat order | The last to bet or raise shows first, else left of the button (`order`) |
| A player who left was folded only when their turn came, or their pot was void | `gone(seat)`: folds at once unless all in; everybody else plays for what is in |
| The villagers paid off any bet: "patient" play earned 1.08 garlic a hand | They weigh price, risk and draws (`_worth`, `TEMPER`): calling −4.0, all in 0.0, tight −0.1, patient +0.2 |

Short all-ins that do not reopen the betting, the minimum raise and odd chips (left of the button) were right and are now covered. A folded hand is not shown; a loser cannot muck.

**Still open:** a player who thinks about odds still wins (a sturdier bot of our own, +1.2 garlic a hand over 6,000 hands; +2.3 before). It is a slow garlic faucet.

## The ledger

`lantern_book.gd` keeps every bet in a file of its own (`save_book.json`; in a browser `<save key>_book`). `run.gd` has one new line: as a save is loaded, the book is opened. The save gains one key, `lantern`: which book, up to which sum of it the purse has got, and how much is held.

A round has a random id and goes `offered` (nothing staked) → `open` (staked, out of the purse) → `closed`; a guest whose host went quiet is `waiting` in between.

1. The purse is moved only by `sync()`, by what the book's running total has moved since the save last heard. So a window that writes an old save cannot bring back lost garlic or lose a win; the next start puts it right. What a purse cannot cover stays owed.
2. A second `close` on a closed or unknown round moves nothing. The book keeps 12 closed rounds plus outstanding host accounts and refuses new stakes on the last 128 pruned IDs. Once an ID falls out of that history, the ledger alone cannot distinguish it from a new invitation.
3. Desktop writers check the previous contents while holding a per-book lock. A dead writer's lock can be reclaimed. If replacement removed the old file, the complete pending file is read on restart. The main story save has its own write path. Browser tabs compare the previous contents in localStorage without a cross-tab lock.
4. Total = base + Σ(back + pay − stake), always (`audit()`).
5. Only the playing window can update or close a live round. After 8 seconds of silence another window can recover it. A hand folds or runs out if all in, and a spin pays its known pocket. A waiting guest can receive the host's account in another window. A different hero's book blocks play if the save already names its own book.

| Who goes | What happens |
| --- | --- |
| You, alone, in a hand | As above. Reloading takes no bet back |
| Guest | Their seat folds unless all in; the host plays on. They are settled from the host's account when they are back |
| Host | The guest's unbet chips come back at once; the bet waits. When the host's game starts again it closes the hand and answers the guest. If it never does, the bet is lost after 7 days |
| Either, before both locked the wheel | The slips go back |

## Who has to be trusted with what

| | |
| --- | --- |
| A listener on the public relay | Sees that two games talk, not what. Messages are sealed with a key made from the invite code (20 characters, 10 of them random). Forged, repeated and altered messages are dropped |
| Whoever else has the code | Can read and write everything, both hands too |
| The host, before the hand | Must promise a secret (its hash) before the guest adds a random answer; both make the deck and the pocket. So it **cannot choose** the cards after the fact, and the guest's game replays the finished hand and refuses a false one |
| The host, in the hand | The host's game knows all private cards, including the guest's. The guest receives its own cards during play. The host can break off a losing hand and runs the villagers |
| Both seats after settlement | The revealed secret and the guest's answer reproduce the whole deal, including folded cards. The host keeps an unanswered account for up to seven days. Acknowledgement or expiry removes its secret and moves. A guest checks the replay before settling, with a notice if villager choices differ |
| The guest | A changed game that ignores a wheel result it lost gets its slips back. The host cannot tell |
| Both | Saves are plain local files. Anyone can edit their garlic, so an "authoritative" balance does not exist |

**Mental poker** (both shuffle and encrypt the deck) would hide cards from the host with no server. It needs a slow big-number cipher in GDScript and several relay trips a street, the hand dies with whoever leaves, and the villagers' cards would still have to be known to someone. Not worth it at 20 garlic.

**The sound design** is a small table host: a third process that neither player runs, reusing `war_host.gd` (one port, WebSocket, saves on disk, the tunnel). It would keep `holdem.gd` (node-free already), one secret a hand, the turn clock and this same ledger, give each seat only its own cards and take only `act` and `bet`. The table must then have a purse of its own, handed out by the host, because story garlic stays editable. If one of the players runs that process they can still read its memory. Not built.

## The False Bell

Robots of several minds, 4,000 raids each. The old game was measured outside the engine from its rules; the new numbers are the real script (`node tools/lantern/qa.js bell`).

| | Old: cargo / perfect | New: cargo / perfect |
| --- | --- | --- |
| Random | 66 / 34 | 50 / 20 |
| Always the bridge | 18 / 4 | 28 / 7 |
| Taking turns, never looking | **84 / 56** | 53 / 22 |
| By the watch's habits only | the best printed % : 85 / 59 | 68 / 30 |
| Believing every lantern | – | 82 / 42 |
| Reading the lantern | – | **88 / 64** |
| Best possible | 87 / 61 | not worked out |

- The bridge was never the best choice. Taking turns was: as good as thinking. And the page printed each choice's chance, so thinking was picking the largest number.
- Sight lines came first: the watch stands where it last went and half sees the crossing two away. Then one thing to read: its lantern. Steady, it looks where it points. Half shuttered it is bait, and it waits at the quieter of the other two.
- A stopped bell was a dead turn. Now the next lantern is always steady, so it buys something. A raid that can no longer succeed ends at once.
- What the watch knows is nine marks a crossing, always on the page, with the change (+3, −1) after each bell. The chance is told afterwards.
- A bell marks each new order. Clicks confirm crew choices and changes, and distinct effects mark interception, progress and a successful escape. All clues remain visible with sound off. Bait differs in shape (a closed shutter, a broken beam), in a line of text, and only then in how it swings.

## At the table

Cards are dealt, turned and folded and chips pushed as things on the felt; the ball runs against the wheel, drops, hops and lies in its pocket. A ring marks whose turn it is. Stacks, bets, pot and what it costs to call are on one row under the table. Drag looks around, the mouse wheel moves in, "Lean in" looks down at the board. The others look at whoever acts, reach for chips, and take a win or a loss.

## Not done

- Rematches on one code, more than two people, getting back into a hand after a drop, choosing to muck.
- Two desktop windows writing the book in the same microseconds could still race; two browser tabs cannot.
- A tab still running a build without the ledger can undo a loss as before, until it reloads.
- Not tried by people, on two networks, on a real phone, or browser against desktop.
- The scripts are in the core pack, which is nearly full. A pack of their own, fetched at the door, would free about 27 KB; it wants a line in `build.py` and in `index.html`'s list. The book must stay in the core: it is read as the save loads.

## Checks

`GODOT_BIN=… node tools/lantern/qa.js [rules|ledger|bell|net|saves|browser]`, one case by the start of its name; `python3 tools/lantern/look.py OUT --only=table [--rev=REV]` for the pictures. Loopback relays and throwaway saves only.
