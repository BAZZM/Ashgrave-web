# Clans, 9th playtest: whose word counts, what a server keeps, and the scar map

What was built on `p09/clans` for `docs/FACTIONS_NEXT.md` ("First merge seam", read-only slice), the authority groundwork behind it, and
the prototype in `docs/AFTER_FABLE.md`, priority 1. Everything was tried on one machine over 127.0.0.1.

## The seam: who owns what

`realm_session.gd` stands behind the one clan page and answers four things: whose word counts, what the clan is, what comes of an order, and in
order how each ended (`results`, `told`).

| `authority()` | The clan is | An order | Kept where |
|---|---|---|---|
| `local` | `Run.data.clan` | `Clan.act` at once | the story's save |
| `live` (`--start=war`) | the game's guess ahead of the server | ends when the server acknowledges or refuses it | the war's own test save; the server's save |
| `look` (a host looked in on) | the server's `glance` | refused | nowhere |

- The page, camp mending, land claims and plans order through it (`overworld_clan.gd` `ask`). Home building (`overworld_build.gd`) and the feud's cannon still call `Clan.act` themselves.
- **LOOK IN ON A HOST** is on the clan page's realm slip, on the desktop build, or in a browser given `--war-at=`. It shows the clan there, its people and who is about, power, walls, vault, log and flags met. Only DISCONNECT, TRY AGAIN and close can be pressed. Addresses off this machine are refused.
- Nothing of it is written to the story's save. The one thing kept is a reference, `user://realms.json`: realm name to the key this player is known by there. A clan founded with `--start=war` on the same machine is recognised by reading that test save's key.
- The story stands still under the page, a raid of its own included. Closing the page drops the line.
- The scripts are in the desktop add-on; without them the page is as before.

## What a sealed realm keeps (`war_host.gd --sealed`)

- **Goods**: the server holds every bag (`war_ledger.gd`). It issues a small starter supply once to each identity. Goods, garlic and gear a game claims to have are ignored.
- **Orders**: numbered for good. An order and its receipt are saved together before the answer goes out, so asking again, on a new line or after a crash, brings the same receipt and does nothing twice.
- **Identity**: a game proves it holds its key without sending it.
- An open save is never turned into a sealed one. An unreadable save is kept as `.bad`.

## What a hostile player can still do

- In an **open** realm (the default, and all the live game speaks): claim any goods and gear, as before.
- In a sealed realm: make new keys for new starter supplies; say where their feet are, within the speed and wall checks.
- Read or alter an unencrypted line. The proof stops a password being stolen, not a line being taken over once in.
- The host's owner can edit the save, which is plain JSON and holds the key hashes that proofs are checked with. Whoever copies it can come in as anybody.
- A power cut can lose the last save: files are flushed, not forced to disk.

## The scar map

`raid_scar.gd` (rules, plain data) and `raid_scar_page.gd` (the picture), in the land's pack: desktop tier only. Phones keep the written report.

- **Recorded**: the camp as it stood at the horn (squares, gate, walls, vault), each wall hit, hands on the banner, land staked, and each sack's goods and trail.
- **Witnessed only**: on the clan's land and 4 m round it, or within 22 m of the hero or a hired guard on their feet. Later points are never stored, nor are the cannon's place, the raiders' way in or their camp, so the save cannot give them away either.
- **Shown** before the written report when a raid hit something, up to four numbered lines in time order; again with LAST RAID on the clan page. The latest one is kept in `Run.data.feud.scar`.
- **One pin**: mend that wall, or go where the sack was last seen. It marks the spot until the wall is whole or the hero gets there, and pays nothing.
- The shared war's events (`o_wall`, `o_took`, ...) make the same record in the check, but no live realm feeds it yet.

## Checks

`node tools/check.js war-receipts war-look war-scar` (native; `GODOT_BIN` must be a **release** template: the editor binary rejects `_set` in `game/land/byways.gd` and `wayside.gd`, which are not this lane's). `tools/war_windows.py` has `look` and `scar` cases, tried only through a Linux stand-in.

## Not done

- No live game client speaks the sealed orders; only the test client does. A sealed realm has no gathering either.
- A hosted clan cannot be ordered about from a story save, and there is no travel between the two.
- Whether a person can explain a loss from the map in 15 seconds has not been tried on anybody.
