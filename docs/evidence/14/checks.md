# Playtest 14 · Windows checks · 1 January 2027

Tested `8e91bdd64c4727603cc975909ef11d1d1901283b`. The ZIP came from this revision before the handover. All runs used offline or local loopback with disposable profiles, dummy audio for Godot and muted headless browsers. No production sessions.

## Comparison with the latest Claude return

13 game `708a17c42f6a7e8050cf2ed650d19c0c05dc3c97` is the direct parent of 14. Verified the following published checkpoints in the history of that game.

- 08 · `021e9413061b031bd44bd6dbe2b02d226d92756e`
- 09 modules · `c8c00ce14484d41816dc776a25ca0d8d189f03b0`
- 10 · `e7c9caa485167d62f4e626c494acc29523ccba8b`
- 12 · `3d1367d551cd2437bac0d735634a1ecbae24e34b`

No deleted game or tool paths from 12 to 13. Overlapping 12 and 13 edits under game and tools were game/scripts/overworld_guide.gd, game/scripts/quests.gd, tools/build.py. The new delivery helper checks quantities and relevant offers across quest givers. Check the smith after a detour in the next long run. This is a source and ancestry comparison. It cannot certify unchanged behaviour in every quest or the inclusion of every experiment.

## Delivered Windows files

- 13 .zip SHA-256 `9b14b879984214313d8f4a545964ea4d20a635c27704e9edb4197ee2240bc621`
- 13 .pck SHA-256 `f554ca5a4b41d42080a6055ea5571ed3206c359321f90ab911c94d2b8af01676`
- 13 .exe SHA-256 `9a31dd7da135283b27d47a6d747550b0e9e1a47a02ea00c79b25c81632ebdfb6`
- 14 .zip SHA-256 `b0262f8be32e0f05e9baf1c20b78adcea646657ccc7d21bae8e1e3bad61cd124`
- 14 .pck SHA-256 `7941baef636a4ee6c445ec6632b527ad104d24ed323c89926802ac346879efd1`
- 14 .exe SHA-256 `9a31dd7da135283b27d47a6d747550b0e9e1a47a02ea00c79b25c81632ebdfb6`

## Selected log lines

The two boot lines show fresh and copied Build 30 startup, exit code, log length and errors. Rule lines cover a separate test pack at the same game revision. The earlier hands cases are listed by name for context. Web size results cover downloads only.

### boot14

~~~text
None 0 53 []
build30-fresh.json 0 47 []
~~~

### math

~~~text
sealed_restart_trial 56 0 [] ['sealed restart failures 0', 'DESK build=2701011902 quality=high']
realm_trial 154 0 [] ['REALM pass', 'DESK build=2701011902 quality=high']
~~~

### realm_trial

~~~text
ok   hands: distant vault refused
ok   hands: no amount claim
ok   hands: host starts the job
ok   hands: a wound stops the robbery
ok   hands: replay cannot restart
ok   hands: carried from the vault
ok   hands: carry and receipt survive
~~~

### size

~~~text
ok: 1/1 passed in 2s
~~~

### keeper

~~~text
PASS invite gate, three peers, private terms, stale quote, atomic swap, wrong location, restart, replay
~~~

### duet

~~~text
PASS paired exchange, guard, contact and both story saves
WARO w settled ok=true { "copper_ore": 12, "iron_ore": 8, "marigold": 4, "oak_log": 57 }
WARO w lock ok=true
WARO w guard ok=true
WARO w contact ok=true hurt=true cut=true
WARO w story ok=true
WARO w review ok=true ["review"]
WARO w settled ok=true { "copper_ore": 12, "iron_ore": 4, "marigold": 4, "oak_log": 63 }
WARO w lock ok=true
WARO w guard ok=true
WARO w contact ok=true hurt=true cut=true
WARO w story ok=true
~~~

### sealed13

~~~text
WARO w story ok=true 4271 characters, 4321 garlic
war-gather 17 orders, 8 gathered
war-gather PASS
war-orders ok   settled "[44, 45] vault=10 bag=2"
war-orders ok   one player, one order a number, one receipt an order "45 receipts, the server's last number is 45"
war-orders 45 orders
war-orders PASS
~~~

### sealed14

~~~text
WARO w story ok=true 4245 characters, 4321 garlic
war-gather 17 orders, 8 gathered
war-gather PASS
war-orders ok   settled "[44, 45] vault=10 bag=2"
war-orders ok   one player, one order a number, one receipt an order "45 receipts, the server's last number is 45"
war-orders 45 orders
war-orders PASS
~~~

### ledger

~~~text
PASS live lock respected, abandoned lock recovered, 3 clients, 40 holds, one winner per round
CASE PASS ledger-host-return
CASE PASS ledger-once
CASE PASS ledger-two-windows
CASE PASS ledger-saves
CASE PASS ledger-no-pack
CASE PASS ledger-no-pack
CASE PASS ledger-no-pack
PASS focused in 49.0s, 12 hands, 221 cuts
~~~

### end-final

~~~text
[bot 21s] ENDING_FILM queued=end_finish
[bot 21s] ENDING_FILM queued=end_finish
[bot 22s] ENDING_FILM queued=end_finish
[bot 22s] ENDING_FILM queued=end_spare
[bot 21s] ENDING_FILM queued=end_finish
[bot 21s] ENDING_FILM queued=end_throne
[bot 21s] ENDING_FILM queued=end_finish
[bot 21s] ENDING_FILM queued=end_finish
PASS  endings      312s  the Regent duel to each of the four endings (flags.ending, new bloodline on throne and on flood by the heir's own hand), spare_flag, and the Act 3 quest engine self-check
finish with four relics queues the film: ok
spare with four relics is a finish: ok
spare: ok
ok: 1/1 passed in 312s
~~~

### image2

~~~text
PASS native to web
~~~

### parity

~~~text
up to date
~~~

### strip

~~~text
14492 comment lines made empty or comments cut off, 1239074 characters, ok
~~~
