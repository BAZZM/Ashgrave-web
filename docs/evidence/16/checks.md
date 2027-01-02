# Playtest 16 · verification record

2 January 2027 · [Owner notes and archive hashes](../../PLAYTEST_16.md)

Game commit d2a32bc0ae95a6133139bc098677666004d0167a. All candidate results below use this revision. Windows checks used isolated profiles and muted headless processes. Browser results are automated in Chromium. The phone viewport measures the Safe tier on a PC. It cannot establish physical phone performance. No production traffic, leaderboard, public hosts or owner saves were used.

## P5A P04 P02 · campaign

**Passed on one fresh save at 10×.** The native campaign probe issued normal inputs from an empty profile with no granted items or stats, staged loss or reload. The probe packs an isolated input driver with the tested game files. This is an automated run, separate from the desktop startup tests. Repeat with `py -3 tools/play_probe.py campaign --seed=1 --lose=0 --minutes=51 --save=FRESH_DIRECTORY` in the silent test environment.

| Game clock | Observed result |
| --- | --- |
| 00:01 | Empty save. Elder Maren at 00:16. |
| 01:15 | First fight against a level 2 Field Thrall. Won in 9.6 s with no hits taken. |
| 06:50 | Act 1 complete. |
| 22:32 | Act 2 complete. |
| 40:07 | Precentor defeated. All five listed reward units accounted for. |
| 40:59 | Unburied King defeated. |
| 47:15 | Hollow Regent defeated after a 25 s fight with four hits taken and 50% health lost. |
| 47:37 | end_finish completed including its end card. No personal credits names yet. |
| 47:40 | Left the tower. Spoke to Old Hobb at 48:02. |
| 48:39 | Act 3 complete. Continued into the next errand. |
| 51:56 | Probe complete, level 49, 58 fight rows, zero defeat rows, 9,151 garlic. No script errors. |

The route logged 11 navigation snags. One attempt to stand at the Precentor drop timed out. The probe asks for a distance under 0.9, while the game picks up within 1.5. The reward list and inventory change agreed on two forks, one cinder and two pieces of equipment. Retest movement by the throne manually. The earlier five-drop arrangement is covered separately by a simulated obstruction test.

98 of 378 displayed captions waited over 20 seconds, compared with 112 of 401 in the 15 report. This is a different run. The worst measured delay was 94.6 seconds for the Broken altar discovery and the queue peaked at 16. Ordering improved in targeted tests but delays remain. No alternate finish, manual pacing or complete side-quest coverage is claimed.

## P00 P03 H01 · browser

Quick plus pvp-tick passed 24/24 in 1,217 s. Quick checks the download slice. The separate full budget run below measured both tiers. PvP recorded 11 attacks with 11 replies. Eight of nine measured decisions were on the landing tick, one was a tick later. Timing on a real connection remains open.

| Check | Result | Time |
| --- | --- | --- |
| load | PASS | 38s |
| duel-win | PASS | 17s |
| duel-loss | PASS | 23s |
| gear | PASS | 64s |
| duel-deflect | PASS | 18s |
| duel-lock | PASS | 24s |
| duel-slam | PASS | 20s |
| duel-pack | PASS | 26s |
| duel-group | PASS | 100s |
| duel-mercy | PASS | 42s |
| duel-sworn | PASS | 56s |
| duel-group-heal | PASS | 67s |
| duel-group-hex | PASS | 101s |
| budget | PASS | 3s |
| hall-test | PASS | 58s |
| hall-find | PASS | 55s |
| pin-content | PASS | 17s |
| pin-figures | PASS | 29s |
| pin-hud | PASS | 198s |
| pin-scenes | PASS | 60s |
| pvp | PASS | 100s |
| pvp-tick | PASS | 70s |
| rig | PASS | 12s |
| classic | PASS | 19s |

### Full budget run

The figures in parentheses are the unchanged limits. The closest download is the east land at 0.349/0.35 MB. Do not treat the available margin as space for more assets.

```
        ok  download, the core pack game_611ad86223.wasm (gzip): 2.72 MB (limit 2.75)
        ok  download, the engine e452-part*.wasm (gzip): 8.94 MB (limit 9.00)
        ok  download, phone tier: every file but the add-on (gzip; 41.7 MB raw): 11.86 MB (limit 11.90)
        ok  download, desktop add-on desk_74959e83da.wasm (gzip): 3.79 MB (limit 8.00)
        ok  download, the map pieces only the desktop tier fetches, land_*.wasm (gzip): 1.31 MB (limit 1.50)
        ok  download, desktop tier: every file, the add-on and the map pieces (gzip): 16.96 MB (limit 20.40)
        ok  streamed later, the dungeon halls halls_3cef2d09d9.wasm (gzip): 0.347 MB (limit 0.36)
        ok  fetched in the background, the east land's far places east_96b25c89d2.wasm (gzip): 0.349 MB (limit 0.35)
        ok  streamed later, the ninja cruiser sea_f0f9b7ab25.wasm (gzip): 0.796 MB (limit 0.80)
        ok  streamed later, the Lantern House lantern_9141126ab7.wasm (gzip): 0.0409 MB (limit 0.047)
        ok  streamed later, music and beds audio/**/*.ogg (raw): 6.83 MB (limit 7.00)
        ok  streamed later, music and beds audio/**/*.m4a (raw): 6.53 MB (limit 7.00)
        ok  streamed later, cutscene stills and portraits art/*.webp (raw): 2.25 MB (limit 2.40)
        desktop (full) 817x645:  stop        in use MB (limit)  video MB (limit)  draws (limit)  nodes  materials
          ok  title            62.4 ( 128)        37.7 (  64)        374 ( 500)     886    145
          ok  land-village     73.3 ( 128)        46.9 (  64)        479 ( 500)    1100    195
          ok  land-meadow      80.3 ( 128)        55.9 (  64)        378 ( 500)    1503    262
          ok  land-forest      75.6 ( 128)        44.9 (  64)        245 ( 500)     770    163
          ok  land-marsh       77.9 ( 128)        46.4 (  64)        327 ( 500)     864    187
          ok  land-quarry      91.8 ( 128)        60.2 (  68)        378 ( 500)    1274    264
          ok  land-ruins       91.7 ( 128)        53.2 (  64)        395 ( 500)     932    193
          ok  land-ashlands    89.0 ( 128)        46.5 (  64)        303 ( 500)     606     91
          ok  duel-solo       111.5 ( 128)        58.4 (  64)        399 ( 500)    1465    225
          ok  duel-band       114.7 ( 128)        59.1 (  64)        453 ( 800)    1485    273
          ok  tower            99.9 ( 128)        45.7 (  64)        372 ( 500)     312    109
          ok  duel-pack       114.4 ( 128)        48.0 (  64)        276 ( 500)     244    132
        ok  desktop (full) 817x645: wasm memory size, peak: 166 MB (limit 256)
        phone (safe) 844x390@2:  stop        in use MB (limit)  video MB (limit)  draws (limit)  nodes  materials
          ok  title            45.1 (  77)        16.9 (  27)        128 ( 230)     677    147
          ok  land-village     46.6 (  72)        18.1 (23.5)        226 ( 300)     751    160
          ok  land-meadow      48.4 (  71)        18.7 (24.5)        159 ( 200)     778    167
          ok  land-forest      45.2 (  68)        15.6 (  20)        156 ( 180)     411    114
          ok  land-marsh       46.8 (  70)        16.2 (  20)        155 ( 220)     521    153
          ok  land-quarry      52.3 (  73)        18.6 (  20)        166 ( 230)     695    161
          ok  land-ruins       51.8 (  76)        17.6 (25.5)        144 ( 165)     546    115
          ok  land-ashlands    49.7 (  74)        17.0 (  25)        139 ( 155)     316     56
          ok  duel-solo        59.6 (  78)        19.7 (  25)        160 ( 320)     812    193
          ok  tower            53.8 (  69)        16.1 (  17)        157 ( 210)     285    124
          ok  duel-pack        55.5 (  73)        16.4 (  21)         84 ( 250)     220     85
          ok  land-howarth     56.4 (  59)        21.4 (22.5)        155 ( 190)     561    128
          ok  land-hawton      65.7 (  68)        26.5 (  28)        295 ( 360)     916    163
          ok  land-toffley     57.4 (  62)        21.9 (25.5)        160 ( 290)     803    148
          ok  land-saltcote    58.0 (  64)        22.8 (26.5)        171 ( 330)    1005    134
        ok  phone (safe) 844x390@2: wasm memory size, peak: 115 MB (limit 116)
ok: 1/1 passed in 1034s
```

## P00 P04 H01 · desktop and focused checks

- Candidate EXE and PCK booted for 360 frames on an empty profile and a disposable copy of a Build 30 fixture. Both exited 0. The second check proves startup compatibility only.
- Browser smoke captured the start screen. Pack parity, comment stripping and data checks passed with 139 items, 67 recipes, 32 foes and 176 quests.
- far_mesh_trial verified four hide/show cycles. A separate instrumented Safe Saltcote survey found 18 of 35 batches compressed from 4,136,744 to 825,212 bytes. Forced shutdown of the survey reported two resources still in use. The budget table is from the standard build.
- caption_trial passed 12 checks including Maren, objective replacement, milestone order and current bonus. Godot reported an ObjectDB cleanup warning at trial exit. loot_trial passed including the blocked Precentor approach, moving the reported drop from (136.9, -182.1) to (136.985, -187.965).
- With a temporary test itinerary in the survey slot, Lantern entered and exited twice with the HUD restored. A trip to camp released the Safe travel layer. No survey changes shipped.

## W01 W02 W03 · private realm

The rule probes reported 149 realm and 59 restart checks with no failures. The keeper test exercised three peers, invite, private terms, stale quote, wrong location, atomic swap, restart and replay. Two Windows clients exchanged 3 oak for 2 iron and checked guard, contact, wounds and both story files. The sealed driver exercised 23 raid interruptions including five real client process kills. The first three raid setup assertions are excluded from that count.

```
PASS invite gate, three peers, private terms, stale quote, atomic swap, wrong location, restart, replay
PASS paired exchange, guard, contact and both story saves
war-swap PASS
war-gather PASS
war-orders PASS
war-raid-cut PASS
```

To repeat with the extracted Windows executable as EXE, run the following privately in the tested tree. The Windows runners handle the disposable directories and headless flags.

```
node tools/check_keeper.js EXE
py -3 tools/war_duet.py EXE
py -3 tools/war_sealed_windows.py EXE war-swap war-gather war-orders war-raid-cut
```

## S03 · Lantern House

The isolated Windows ledger run passed the live lock, abandoned lock recovery, three clients and 40 holds. Across 12 hands there were 221 interrupted writes including recovery without the pack. This supports trusted private testing. The host still controls private information and settlement.

```
PASS live lock respected, abandoned lock recovered, 3 clients, 40 holds, one winner per round
CASE PASS ledger-no-pack | 4 hands cut at every write, 60 cuts, the game started twice without the house's pack: 44 wait with the stake out of the purse, cannot be staked again, and are paid once when the pack is here; a spin and a guest's seat do not wait
CASE PASS ledger-no-pack | hands 1-4 cut at every write, 77 cuts, 61 wait for the pack
CASE PASS ledger-no-pack | hands 5-8 cut at every write, 84 cuts, 68 wait for the pack
PASS focused in 33.5s, 12 hands, 221 cuts
```

The stock browser lantern-pack run failed twice, separately from Quick. The old hand had already returned to 100 garlic in the first run. The second missed both intended refusals on the new hand. This is consistent with a race installing request interception. Two diagnostic reruns installed the existing route before navigation. Both saw 404, 404, 200 for entry and 404, 200 for recovery. Each kept 20 garlic out of the 100 balance until the download and settled once. The game, test assertions and deadlines were unchanged. The stock test still needs a reliable setup barrier.

```
TRACE route ready
TRACE before navigation
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 200 /lantern_9141126ab7.wasm
TRACE route ready
TRACE before navigation
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 200 /lantern_9141126ab7.wasm
ok: 1/1 passed in 79s
TRACE route ready
TRACE before navigation
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 200 /lantern_9141126ab7.wasm
TRACE route ready
TRACE before navigation
TRACE response 404 /lantern_9141126ab7.wasm
TRACE response 200 /lantern_9141126ab7.wasm
ok: 1/1 passed in 82s
```

Diagnostic setup for this single test only. Preload this CommonJS file with Node before tools/check.js --verbose lantern-pack in the muted headless harness. Do not use it with cases that never register a route.

```
const {chromium}=require("playwright");
const launch=chromium.launch.bind(chromium);
chromium.launch=async opt=>{
 const browser=await launch(opt);
 const create=browser.newPage.bind(browser);
 browser.newPage=async args=>{
   const page=await create(args);
   const route=page.route.bind(page),go=page.goto.bind(page);
   let resolve;
   const setup=new Promise(r=>resolve=r);
   page.on('response',r=>{if(r.url().includes('lantern_'))console.log("TRACE response",r.status(),new URL(r.url()).pathname)});
   page.route=async (...a)=>{const done=await route(...a);console.log("TRACE route ready");resolve();return done};
   page.goto=async(...a)=>{await setup;console.log("TRACE before navigation");return go(...a)};
   return page;
 };
 return browser;
}
```

## Failed attempts and comparison

- 15 (cf087fc6) on Windows under load passed 20/24. The failures were a blank load, audio time in gear, slam dodge and PvP outcome. Quarry 20.9/20, Tower 19.0/17, Howarth 23.2/22.5 and Hawton 28.5/28 exceeded video caps. Saltcote used 63.3/64 MB. These are separate from the [Linux results](../../PASSBACK_ASTRA_15.md). Windows 15 sealed swap, gather, orders and raid interruption tests passed. Legacy clans passed, a host startup timed out, then the remaining legacy scenarios passed separately. The 15 and interim 16 ledger tests hit the time limit under concurrent load and passed in isolation.
- 16 ffcb6e0f improved Saltcote to 58.7 MB. Quarry 21 and Tower 18.3 were still high. Sharing the entry canvas and releasing unused travel buffers addressed the remaining video overhead. An intermediate 21/24 run missed scene references, slam and PvP.
- 6b2f4f3c restored the shader, isolated the loading colour to incoming foes and passed both budget tiers. The 23/24 quick run still found two missing Full travel nodes. Restoring those on Full gave the final passing result. No scene references or caps were edited to obtain a pass.
- The earlier rig-cycle intermittency, human multiplayer, actual phones, a complete all-scenario matrix and the legacy open-host duplication risk remain outside this sign-off. No release approval is implied.
