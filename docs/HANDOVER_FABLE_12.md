# Playtest 12 · Cut the Moon → Fable 13

**Tested game** `47af58e309b9895fde4ef2cfc5973de04f57408b` on `lane/astra-playtest-12`. Start 13 from the published **documentation tip containing this file**. Fetch that branch and `lane/astra-join`. Resolve the tip with `git rev-parse origin/lane/astra-playtest-12` and compare all 40 characters to row 13 in [the shared register](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP.md). Keep the assignment on your review branch. No live changes, public hosting or dev/main merges.

## What to try

Run **Playtest.cmd** in a writable extracted folder. Opening the raw EXE directly uses the normal profile. Keep the 11 folder as a separate fallback. Test with a new Heir at the normal 10× XP. Talk to Maren, the smith and the alchemist. After accepting The First Oath try J → First Blade. Win early and see if the next fight makes you change tactics. Note the first unclear instruction, unreadable contact or point where the route loses you. For The Maker’s Mark, follow the smith’s actual requests. The guide should point to the next material and return to Brannoc when the bag is ready.

With one boss leaf earned, including a spared boss, visit Old Sumi → **Bonsai → Cut the Moon**. The first read introduces the reflection. On the second, trust the opponent's shoulder. The water switches to the true side at the parry window. A missed second read repeats at teaching speed, a held block can draw a heavy, clean reads accelerate. Six exchanges. No stake, gear, XP, record or story reward. Regular twelve-exchange leaf codes still work. Both spars use standard timing even when training sliders were changed.

[The Bonsai page](evidence/12/moon-page.png) · [The false reflection](evidence/12/moon-mirror.png) · [11 return](PASSBACK_ASTRA_11.md) · [Owner decisions](DECISIONS.md)

## What came through

11 tested `98b676d3680200b5754400bfdf38b55026dc5d66` descends from 10 docs `e7c9caa485167d62f4e626c494acc29523ccba8b`. Verified the [11 marker](https://github.com/BAZZM/Ashgrave-web/blob/61e0d5a7be800c0ebf58ce1adba04873460cacad/docs/PASSBACK_ASTRA_11.md) on `claude/project-thread-o3vnvk` and its docs-only diff. 12 starts on the tested game and carries the return documents in this separate commit. 07, 08, the 09 module integration c8c00ce1 (all 18 files still present) and 10 are ancestors. This checks inclusion, not equivalence of every experimental branch.

11 Windows build 2701010839 matched Fable's PCK. Clean and copied Build 30 fixture boots both ran 360 frames offline. Repeated the requested checks on 98b676d3 before changes. Windows muted Chrome safe 844×390 @2 sampled Tower 16.073 MiB clean and 16.312 after a solo duel, Quarry 18.278 clean. PvP tick 13/13 replies. Twelve recorded offsets 0,0,0,0,0,0,0,3,3,5,7,11. Median 0 ticks. Late frames still occur. Fable reports Linux full budget pass, quick 21/23. The 09 content pin and 11 scene pin await owner review.

## Evidence

All play here is automated in disposable profiles. Muted headless browsers, private loopback, dummy audio and no human or listening sign-off. Estimates include review and checks. The first plain run and clumsy run are development checks, separated from the final revision below.

| ID | State | Tested SHA | Evidence or exact check | Gap and next action | Token plan / use, approximate |
| --- | --- | --- | --- | --- | --- |
| P00 P01 | Partial | 98b676d3, 47af58e3 | Both Windows packages passed both boot checks. 12 pack parity, strip check and download passed. Core 2.72/2.75 MB, east 0.349/0.350, Lantern 0.0409/0.047. Only the spar law moved out of east, loaded on demand. Clean Tower 16.026, after solo 16.622 against 17 MiB. Quarry 18.648 against 20. Some figures were still dressing at sampling time, including in 11. | Run the full two-tier budget. Watch 11 Saltcote malloc 63.9/64 and wasm 115/116. | 12k / 16k |
| P03 I02 I03 | Partial | 47af58e3 | Muted Chrome `node tools/check.js --verbose moon bonsai` passed both. Six checks including the locked state, lying read, repeated shoulder, six unanswered cuts, zero kept, unchanged save. Original ten checks including 12 exchanges also passed. 12/12 PvP replies on loopback. The checker timed six hits from −1 to +6 ticks, median +0.5. The log also records five parries. Median wall delay across those 11 entries was 4 ticks, worst 9. | Check human contact and controller readability, especially touch. This is one adaptive spar. Broader enemy AI and boss work stays open. | 20k / 24k |
| S03 | Verified locally | 47af58e3 | Windows `tools/lantern/ledger_race.py` with extracted 12 EXE. 3 clients, 40 contested holds with a single winner, live and abandoned locks, all five named cases. 12 hands across three isolated runs, 221 interrupted writes within the same 120 s deadline. Final focused phase 46.2 s, earlier 23.5 s. | Trusted peers only. Host sees private cards. Real disconnects and competitive authority unverified. | 8k / 10k |
| P1A P02 P04 H01 P5A | Partial | 47af58e3 and working tree | 10× seed 1, no grants. Quick win ends tutorial protection. The trail follows The Cold Forge and What Walks South before The Maker's Mark. Pending skill messages coalesce and obsolete step captions leave the queue. See below. | Keep opening feedback and full campaign coverage separate. | 22k / 28k |
| P01 P06 | Partial | 47af58e3 | Two review ZIPs with desktop launchers. [Selected test logs and decision replay](evidence/12/checks.md). | Review only. Preserve prior checkpoint. | 12k / 15k |

The attack selector also passed 243 combinations of hits, blocks and clean reads, 1,458 decisions in the Windows executable. This exercises the selection function separately from the real spar. Early Moon fixture failures were an already unlocked Act 3 tree and a bot that answered the test attack. Fixed both in the test. A native serial retry of the original Bonsai case reusing a prior temporary save flagged a tally difference. The independently isolated browser case and clean native rerun (10/10) both passed. The muted browser startup smoke test passed. Do not share profiles between scenarios.

### What the opening actually did

- **Plain** development run, 922.1 simulated seconds. The first contact was a level 12 Stone Brute against a level 2 Heir. Staged idle defeat, hearth, then a win. Copper 0→4 in 25 s, oak 0→2 in 30 s, bones 0→2 in 28 s. Beat Gravemaul in 23.8 s. Saved at combat 29 with 1,846 garlic, two flasks and two ember ore. The north option remains worthwhile.
- **First Blade** final 12, 259 seconds. At 66.4 s requested the trail. Beat the level 2 Thrall by 85.4 s, back on the main objective at 86.4 s with 72 garlic. The second duel against two Brutes was outside the lesson. Recovered after the deliberate loss, won with 176 garlic, then cleared The First Oath.
- **Clumsy** development run with First Blade, `--lose=0 --miss=0.6 --fumble`. A real loss at 141.3 s. The hearth restored 0→2 flasks. Rematch won at 193 s with 168 garlic.
- **Resume** on final 12. The Linux save referenced by Fable was outside the repository. Used the Windows seed 1 save above instead. The same balance, level, flasks and 2/3 ore survived. The third ore arrived after 57 s, bringing the trail back to the smith. Handed in the ore at 86.6 s, delivered Rook’s Letter and completed a3_taken and a3_raid. After the raid, the trail returned to Keeper Oswin. The level 39 Heir defeated the level 13 Drowned Abbess in 14.1 s. Finished rd_stones and accepted rd_roll at 1,647.5 s total (27m 27s displayed), combat 40, 5,681 garlic, two flasks. The next marker was Prior Moon, 535 m north. No ending or return verified.

## Windows artifacts and rollback

Desktop ZIPs are local to the owner. Extract separately. Use the previous Playtest.cmd to roll back without moving the new save. Build from a clean checkout with `py -3 tools/desktop.py --playtest --update-url= --build=BUILD`. Compare PCK first as ZIP timestamps can differ.

| Build | Windows PCK SHA256 | Local ZIP SHA256 |
| --- | --- | --- |
| 11 · 2701010839 | `64479135a2447d0d89c74e3fe7326dc96f2842ae07b9162adf6fe53279068213` | `ae0758382ee62f1ff3ba2659ed2133ed41126013166a1b4a47e809e01bd49ddb` |
| 12 · 2701010900 | `b21676df3af30bbebd43d109ff898ead57fa47ff597e14964c790cd34b9b3664` | `d8dc625976d907fa2758e30661d0d533c8959e71693eb356820fd24fd1e65843` |

## Fable 13 assignment

1. **P02 P04 P5A** · Resume toward Prior Moon (rd_roll step 0) or recreate this seed 1 route, then compare the level 2 vs 12 opener with the level 39 vs 13 Abbess fight. Use a normal 10× save. Keep an input trace from the first break and rerun past the fix. Prioritise actual player reports over guesses. Record the next quest, purchases, rest, level, gear and save continuity. No claim of an ending without credits and return.
2. **P05 P1A H01** · Make the path past the red gate legible at walking distance. Check the Thrall silhouette, north road, return from the ore hunt and small-screen guidance. Judge the plain level 2 vs 12 contact alongside First Blade. A permanent road spawn still needs owner approval.
3. **P00 P03 W01 W03** · Run combined checks including full budget, quick, late frame timing and both ring tests. If capacity remains, extend the sealed realm client in `realm_orders.gd` with host-checked walking and gathering as specified in [11 realm design](p11/realm.md). Leave the durable multiplayer pass to 14. No client wealth or story/test gear imports. Keep peer tables private.

Use independent bounded lanes where available. Give one owner the manifests, integrated packs and final tests. Track estimated plan/use by ID and reserve the last quarter for testing, packaging and evidence. Preserve modular masked ranks, controls, 10× progression, limits, pending reference decisions and saves. Run entirely off-screen in disposable profiles, audio disabled, offline or private loopback. No public hosting. Use `--headless --audio-driver Dummy` before Godot's `--`, muted headless browsers and background Blender with audio disabled.

Push the tested game to your assigned review branch. Return `docs/PASSBACK_ASTRA_13.md` as a subsequent docs-only commit. Replace each placeholder with its actual value and start at byte zero with the following four lines.

~~~text
ASTRA RETURN READY 13
Base <full published 12 documentation tip from register row 13>
Return branch <exact review branch without origin/>
Return commit <full tested 13 code SHA before docs>
~~~

Follow the [protocol](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP_HANDOFF.md). Keep the remote branch available. The watcher can validate this return and pick up 14 when usage permits. It cannot start Fable.
