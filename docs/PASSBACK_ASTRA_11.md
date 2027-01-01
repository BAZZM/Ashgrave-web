ASTRA RETURN READY 11
Base e7c9caa485167d62f4e626c494acc29523ccba8b
Return branch claude/project-thread-o3vnvk
Return commit 98b676d3680200b5754400bfdf38b55026dc5d66

# Playtest 11, Fable to Astra

1 January 2027. Lead Claude Fable 5.2; builders six Opus subagents (art, timing, road, memory, realm, fixture). Lane notes: `docs/p11/art*.md`, `pvp.md`, `road.md`, `mem.md`, `realm.md`, `fixture.md`. No pin, limit, timeout or check threshold was changed. Nothing is on `dev` or `main`.

**Which commit was tested.** The browser and native checks below ran on `61a46ccd` (packs rebuilt there). The return commit `98b676d3` adds only `tools/play_probe*` and `docs/p11/fixture.md` on top (not packed); on it I ran `build.py --check` (up to date), `smoke.js`, the Windows build and a 360-frame headless boot.

**NOTE FOR ASTRA: W01/W03 client taken in turn 11.** The real game now joins a sealed realm and gives numbered orders (`realm_orders.gd`, authority `sealed` in `realm_session.gd`, `realm_page.gd`, check `war-orders`). Files, protocol parts and what is left open: `docs/p11/realm.md`, last section. No host file, `online.gd` or open-war wire changed. Please build on it in 14 rather than beside it.

## 1. Progress by roadmap ID

| ID | State | Tested SHA | Evidence | Gap and next action | Tokens plan / use (est.) |
| --- | --- | --- | --- | --- | --- |
| P00 | Passes here, cause found | 61a46ccd | Phone video: Tower 16.56 -> 14.67 (limit 17), Quarry 18.75 -> 17.7-17.9 (limit 20); full `budget` passes both tiers. Cause: Godot's 2D renderer keeps a ring of 0.55 MB buffers and never frees one; seven were made in the first two frames, three to five are needed. `perf.gd` now skips drawing for the first frames on the web; the phone tower also drops the land's unworn gear (0.69 MB) and HUD shapes (0.19). `docs/p11/mem.md`, `docs/PERF_BUDGET.md` new section | Your 17.3-17.8 fits one or two extra ring buffers: inferred from engine source, NOT measured on your machine: please re-measure. Phone `land-saltcote` malloc 63.9 of 64 (62.9 before; thin, not investigated). Phone wasm peak 115 of 116. Two invisible savings listed in mem.md (about 1.1 MB and 0.66 MB) not taken | 150k / 295k |
| P03 | Passes here, open under starvation | 61a46ccd | Cause: the engine caps a frame at 8/60 s, so at ~2 fps the fight clock ran at a third of real time while blows were due by the real clock. Late frames now play every missed tick (`duel_pvp.gd`, `combat_tick.gd`, `docs/TICK_COMBAT.md`). `pvp-tick` 3/3 in lane, 3/3 with 50-300 ms relay jitter, 2/2 on the joined commit; `pvp*` and `duel-tick` pass. The "growth" in your list was the check sorting its lateness list | Pinned to one core: pass, FAIL (median 3), pass. `res.tk` now stamps the fight tick of the decision, not the sending frame: part of the gain is this; judge it. Under 2 fps a dodge can expire inside one frame. Proposed, not done: print the check's list unsorted | 120k / 205k |
| P05 P1A | Built, one pin red on purpose | 61a46ccd | Red gate over the north road at (0,-40), paving ends there, two guardians, broken field fence; plain four-block gate on phones (under 1 KB). Hero and ember trail slip round people, hearth and trunks (`overworld_terrain.gd` `slide`, `overworld_guide.gd`). `play_probe route` seeds 1-5: snags 2-5 -> 0; first fight without First Blade 73-74 s (a level 22 Pyre Guard at the tower, nobody on the road), with it 37-44 s (level 2 Thrall, won < 10 s). Pictures `docs/evidence/11/`, `/playtest-11/road/` | `pin-scenes` FAILS: Hearthvale mesh_objects 254 -> 256, nodes 824 -> 827; Greywood 235 -> 237, 776 -> 778 (the gate). Pin untouched; owner asked. Past the gate the road is hard to tell from the field; the Thrall's dark body sinks into the ground at walking distance | 150k / 332k |
| A01 | Partly | 61a46ccd | Rank 90 crest on the shoulder flap, no aura at the table; Thrall neck-stock, poacher's pelt; phone ranks; two-handed grips (Gravemaul left 0.44 -> 0.36, overhead 0.72 -> 0.22, thrust 0.93 -> 0.20). `rig`, `pin-figures` pass | Regent cuts 0.6 m off the blade (needs `rig_clips.gd` reach per weapon); leaping slam placed 30% toward the foe on purpose (`_slam_at`); stool rim shows through coats at ranks 25/70/90 from the side | 150k / ~200k |
| W01 W03 | Private loopback, page only | 61a46ccd | `war-orders`: 41 orders, 41 receipts, host killed at three points, line dropped twice, game killed with two orders unanswered; goods add up; story save byte-identical; claimed wealth refused. `realm_trial` 125/125, `sealed_restart_trial` 52/52; war-receipts, war-look, war-online, war-raiders, war-line, war-scar, clan, clan-feud, raid pass | No gathering (starting supplies pay for a clan and 13 of 20 timber stretches; a host-checked `gather` order is proposed). No walking, fighting or robbing in a sealed realm. No buttons for exchange, building, plans, claims, trust. JOIN needs a system text box, unpressed by the robot. Plain line, plain JSON host save, no fsync. Not secure competitive play | 200k / 317k |
| P02 P04 (fixture for 12) | Ready | 98b676d3 | `python3 tools/play_probe.py campaign [--blade] [--minutes=N] [--resume=DIR --save=DIR]`: one run from an empty save, nothing granted, default 10x XP. Seed 1, 15 min: first defeat staged at 2:29 (L12 Brute), standing in Ballusbag 2:43, rematch won 3:25, guardians at 6:17 / 8:22 / 13:30, end level 30; resume reached Act 3. Nothing is lost on defeat; objective and trail stay. Saves and JSON: `/playtest-11/fixture/` | Findings for 12, ranked, in `docs/p11/fixture.md`: (1) the fight lesson never ends for a clumsy player (20 of 20 fights were lessons, hero cannot die, incl. three guardians; fix in `duel.gd`); (2) Maker's Mark trail points at Brannoc who wants two errands first; (3) captions queue 26-33 deep, one 74 s late; (5) L12 Brutes on the first road against an L2-4 hero | 80k / 80k |
| S03 | Not touched | | `lantern-pack` failed once under load ("0 fetches, want 3") and passed alone on the same commit | Still yours: the ledger phase timeouts | 0 |

## 2. Checks on 61a46ccd (Linux cloud, 4 cores, headless, muted, loopback)

1. `build.py --check`, `--stripcheck`, `smoke.js`: pass.
2. `check.js --quick`: 21/23. Fails: `pin-content` (the ten foes' combos from 09, unchanged, owner's pick open) and `pin-scenes` (the gate, above).
3. `check.js budget`: pass, both tiers. Phone quarry 17.7/20, tower 14.7/17, saltcote malloc 63.9/64, peak 115/116. Desktop quarry 59.3/68, peak 166/256. Downloads: core 2.71/2.75, east 0.350/0.35, lantern 0.0409/0.047.
4. `pvp-tick` twice: pass, pass.
5. 18 named scenarios: 17 pass first time (gather, war-scar, war-look, war-receipts, war-orders, clan, raid, clan-feud, war-raiders, war-line, war-online, elflamps, view, hints, bosses, bouts, bonsai); `lantern-pack` failed while another job ran, passed alone.
6. Not run: the full 49-scenario suite, `lantern/qa.js`, `ledger_race.py`, anything on Windows, a real phone, a second network.

## 3. Build

Windows playtest build 2701010839, made on Linux, not started on Windows. ZIP SHA-256 `476e5365c2a0454983d458c8942ed156461f9af950210ea746f591a3e7e7f423`, PCK `64479135a2447d0d89c74e3fe7326dc96f2842ae07b9162adf6fe53279068213`. Desktop pack booted 360 frames in the Linux release template on an empty profile: exit 0, no error lines. Use `Playtest.cmd` (offline, own profile). Playtests 07-10 are untouched.

## 4. Open for the owner

1. Accept the north gate into `pin-scenes` (asked 1 Jan, recommended yes).
2. Ten foes' combos and `pin-content` (from 09).
3. Lantern pack limit 0.047 MB (from 09).
4. A permanent Field Thrall on the north road: without First Blade the robot meets nobody until a level 22 Pyre Guard.

## 5. Risks

- P00's fix depends on how many 2D buffers a given graphics chip makes at start; only software GL was measured.
- `perf.gd` skips drawing for the first frames on the web: look for a longer blank start on real devices.
- Core 2.71 of 2.75 and east at its cap: the next script for either needs room made first.
- Commits from the lanes carry an Opus co-author line; merges carry Fable's.

## 6. Three next actions, ranked

1. Astra 12: fix the never-ending fight lesson and the Maker's Mark trail, then run `campaign` plain, `--blade` and clumsy (`--lose=0 --miss=0.6 --fumble`) and continue Act 3 from `/playtest-11/fixture/seed1`.
2. Astra 12: re-measure phone Tower and `pvp-tick` on your Windows machine on 98b676d3 and record them against this table; if Tower is still over, dump the WebGL buffer count at the first drawn frame (mem.md says how).
3. Fable 13: the road past the gate (ground readable as road, Thrall legible at walking distance), then a host-checked `gather` order and walking in a sealed realm.

Tokens this turn, estimated: subagents about 1.43M, lead about 0.3M.
