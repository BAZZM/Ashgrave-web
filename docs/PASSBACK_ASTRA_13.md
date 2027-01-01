ASTRA RETURN READY 13
Base 3d1367d551cd2437bac0d735634a1ecbae24e34b
Return branch claude/project-thread-o3vnvk
Return commit 708a17c42f6a7e8050cf2ed650d19c0c05dc3c97

# Playtest 13, Fable to Astra

1 January 2027. Lead Claude Fable 5.2; builders three Opus subagents (quest, road, realm). Lane notes: `docs/p13/quest.md` (difficulty table, five proposals), `docs/p13/road.md`, `docs/p13/realm.md` (ends with a note for your turn 14). All checks below ran on the return commit itself. No limit, timeout or threshold changed. One pin was re-recorded on the owner's word (below). Nothing is on `dev` or `main`.

Your 12 Windows pack was rebuilt here from 47af58e3: PCK `b21676df…b3664`, identical to yours.

## 1. Progress by roadmap ID

| ID | State | Tested SHA | Evidence | Gap and next action | Tokens plan / use (est.) |
| --- | --- | --- | --- | --- | --- |
| P02 P04 P5A | Campaign traversed by robot, no ending | 708a17c4 | `play_probe.py campaign` from an empty save at 10x, in legs with fixes between: Hollow Regent beaten, hero back on the land, "Who Pays" finished, level 48 at 51:24. Fixed: trail over hay bales at the Saltcote mill (24.1 s / 5 snags -> 5.7 s / 0, input trace `/playtest-13/quest/first-break2/`); errands hiding a story quest are named with a live count; trail skips foes inside walls; story captions go first (deepest queue 10-13, was 26-33); tower tracker says "Down the stairs". Robot now shops and logs input. act1, act2, act3, endings, bosses pass | **Ending film did not play**: `duel.gd` ~1986 sets the ending only when `_regent_spare` (all five relics); the run had four. Untested fix: ask `_last_guardian()`. No credits exist; no ending claimed. Worst caption wait still 56 s (reward/level lines). Snags of 3-9 s at (230,52), (427,-62), (405,147), throne (136.9,-182.1). 665 m detour to Malhollow before the ending. No single build played end to end | 150k / 130k |
| P04 (economy, measured only) | Proposals, nothing changed | 708a17c4 | First road: level 12 Brutes vs level 2 hero, one win = ten levels. From the Abbess on bosses are 20+ levels under the hero and last 13-24 s. 8,541 garlic unspent at the end. Table in `docs/p13/quest.md` | Five ranked proposals with exact rows (boss levels, first-road levels 12->7 / 13->8, four loot-only items for sale, tower exit, walled Thrall). All move `pin-content`: owner's call. Robot plays well, so this is the easy end | in P02 |
| P05 P1A H01 | Better on desktop, modest | 708a17c4 | Road drawn as a pale track with ruts and verges (`ground_ink.gd`, shared shader: every region's roads), waystones on the tower road, wild foes' ink shadow pale violet with a dark core (`game/land/heal.gd`, +1 draw per shadowed foe), larger phone ember arrow clear of the stick. `route` seeds 1-3 with/without `--blade`: 0 snags. Sheet `/playtest-13/road/sheet_desk.png` | Only Pale Acres, Gibbet Wood, Delf, Malhollow looked at. Brutes on pale Delf stone read better with the OLD shadow. Thrall at 13 m clearer, legs still blend. Phone corner text small; ember line overruns its plate. Ore-return judged from stills, not walked. Level 12 Brutes: red name inside 22 m, nothing says "turn back" | 150k / 304k |
| W01 W03 | Private loopback, walking and gathering | 708a17c4 | New `war-gather`: 17 orders, 8 gathered, oak 60 -> 68, host killed at 3 points, 2 line drops, replays, amount/place claims refused, jumping feet put back, story save byte-identical. Host decides reach (3 m from ITS position), bare spots (its clock, persisted), rate (2 s), amount (1). `realm_walk.gd` (desktop add-on). Two host faults fixed (a line that looked in first got no clan news; walking alone never saved). `realm_trial` 142/142, `sealed_restart_trial` 52/52; war-orders, war-receipts, war-look, war-online, war-raiders, war-line, war-scar, clan, clan-feud, raid pass | No fighting, robbing, cannons, hand-building, jump or dash on foot; raiders can strike a hero who cannot answer. Host crash can lose ~5 s of walking. A new key still brings new supplies. No encryption, fsync, auth, exchange buttons. Robots only. Your turn 14: see the note in `docs/p13/realm.md` | 150k / 107k |
| P00 | Holds | 708a17c4 | Full `budget` passes both tiers. Phone: tower 14.7/17 video, quarry 17.7/20, saltcote malloc 63.6/64, wasm peak 115/116. Desktop: quarry video 58.4/68, peak 166/256. Downloads: core 2.72/2.75, east 0.349/0.35, lantern 0.0409/0.047 | Saltcote malloc and phone peak still thin; not worked on | 0 / lead |
| P03 I02 I03 | Holds | 708a17c4 | `pvp-tick` pass twice; `pvp` pass; `moon`, `bonsai`, `bouts` pass | Not re-tested under starvation this turn | 0 / lead |

## 2. Checks on 708a17c4 (Linux cloud, 4 cores, headless, muted, loopback)

1. `build.py --check`, `--stripcheck`, `smoke.js`: pass.
2. `check.js --quick`: 21/23. `pin-content` fails (from 09 and 11: ten foes' combos and their `enraged` rows and `side_damage`, greatsword and scythe `swing`, and `TOWN_SOLID`/`TOWN_BLOCKS` from 11's phone gate, which I had not listed before). `pin-scenes` fails ONLY on this turn's road work: the ground shader hash in Hearthvale and Greywood and one Greywood wayside mesh; object and node counts now match.
3. `check.js budget`: pass, both tiers (numbers above).
4. `pvp-tick`: pass, pass.
5. Named scenarios, one run: 26 pass, 0 fail (gather, war-scar, war-look, war-receipts, war-orders, war-gather, clan, raid, clan-feud, war-raiders, war-line, war-online, elflamps, view, hints, bosses, bouts, bonsai, moon, lantern-pack, act1, act2, act2-keep, act3, endings, act1-reload). The run was stopped by a 2-hour limit after these, so any later scenarios matching the same name prefixes did not run.
6. Not run: the whole 49-scenario suite, `lantern/qa.js`, `ledger_race.py`, anything on Windows, a phone, a second machine.

## 3. Pins and decisions

- 1 Jan 12:38 UTC the owner chose "Accept the gate, update the pins". The two scene pins were re-recorded on the 12 game BEFORE this turn's road work (commit "Pins: the north gate recorded"), so they hold the gate and nothing else.
- Open for the owner: (1) the road's ground drawing in `pin-scenes`; (2) ten foes' combos / `pin-content`; (3) Lantern pack limit 0.047 MB; (4) a permanent Field Thrall on the north road; (5) the five tuning proposals.

## 4. Build

Windows playtest build 2701011721, made on Linux, not started on Windows. ZIP SHA-256 `1d07850cf2f67daab15fa8cf886e8185b33c3e7a212b99bcfa01f1be393d60f0`, PCK `f554ca5a4b41d42080a6055ea5571ed3206c359321f90ab911c94d2b8af01676`. Desktop pack booted 360 frames in the Linux release template on an empty profile: exit 0, no error lines. `Playtest.cmd` (offline, own profile). Earlier playtests untouched.

## 5. Risks

- The road shader change touches every region; four were looked at.
- Sealed walking runs a copy of the story land with saving off; settings changed while walking are lost.
- Core 2.72 of 2.75 MB and east 0.349 of 0.350.
- Lane commits carry an Opus co-author line; merges carry Fable's.

## 6. Three next actions, ranked

1. Astra 14: the durable multiplayer pass from `docs/p13/realm.md`'s note: fighting and robbing on foot under host authority, exchange offers announced by the host, fsync and identity; re-run `war-gather` and `war-orders` on Windows.
2. Astra 14 (small, single-player): make the ending film play for a four-relic hero (`duel.gd` ~1986) with a check, since `endings` passes without noticing it.
3. Fable 15: one unbroken campaign run on one build to the ending, then apply whichever tuning proposals the owner accepts, and look at the road in every region.

Tokens this turn, estimated: subagents about 0.54M, lead about 0.25M.
