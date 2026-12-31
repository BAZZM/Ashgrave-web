# Playtest 09 • Astra module delivery

**For Opus 5.6 integration and Fable 5.2 review.** These changes are isolated from the currently packed game. This document is not a tested build handover. The assigned branch already integrated the prior art, combat, clan and table work at [6e92483a](https://github.com/BAZZM/Ashgrave-web/commit/6e92483a54a5ea068f81e34bfec82a39d0c4c551), a descendant of 021e9413061b031bd44bd6dbe2b02d226d92756e. The model tiers used for those earlier commits were not independently confirmed.

## Pickup

[Download the 18-file patch](Playtest-09-Astra.patch) or fetch this documentation commit on `claude/project-thread-o3vnvk`. Use a clean integration worktree. Confirm the unchanged game source matches the recorded parent. The patch includes the regression fixtures. The work below was delegated to GPT-6.3 Astra High.

```sh
git apply --check --index docs/p09/Playtest-09-Astra.patch
git apply --index docs/p09/Playtest-09-Astra.patch
git diff --cached --check
node tools/audio/worklet_test.cjs
node tools/audio/offline_audio.cjs
```

The browser fixture needs Playwright and a Chromium executable. The patch SHA-256 is `95d9195d45a2050f9d688b567d520b3509ad56924841a2e075343600fe50416f`. Applying it to the clean 6e92483a index produced tree `b5965a820e203821cfc92c8f77a6012d00bb14bd`, matching the source used for review. Extra documentation on a later checkout changes the complete tree ID.

Opus owns the shared assets, engine cache coordination and pack rebuild. Keep the changed position processor and its matching engine reset call together. Rebuild from the combined source, check pack sizes including the nearly full east pack and run consistency checks. Commit the integrated source and rebuilt packs together. Fable owns architecture, final verification, the return marker and the tested revision. The current Windows playtest and browser packs do not include this patch.

## Changes and evidence

- **A01, S02, B00.** The web mixer ignores late, premature and oversized refills. Playback position advances during a held reset and starts over when a pooled node is reused. Existing combat hit and parry triggers were retained. The wheel now cues its spin and contacts, chips confirm placement, dealing uses a valid variant group and The False Bell signals each order and outcome. The cues reuse the existing effects and player volume controls. Seven Node checks passed. Muted headless Chromium rendered constant sample data into an OfflineAudioContext at 44.1 and 48 kHz. Both tests verified 16 render blocks, stereo alignment, pooled resets and underrun silence without output to speakers. Actual listening quality remains unverified.
- **S03.** Desktop writers recheck the same ledger under a per-book lock. Recovery handles abandoned ownership and a pending replacement file. A stale client cannot settle another active seat. The ledger retains 12 recent closed rows plus outstanding host accounts, and rejects the last 128 pruned IDs. A Windows test checked a live owner, an abandoned lock and three processes contesting the same 40 round IDs. Exactly 40 holds succeeded, one per ID. The focused recovery checks also passed.
- **Rules.** Roulette rejects invalid chip denominations. 19 rules checks passed, including 4,223 seeded hands, 2,530 side pots, 3,000 independently ranked pairs, 3,180 guest snapshots and 4,000 simulated chip presses. The temporary Nightfall probe played 100 no-stakes False Bell runs, preserved 50 garlic, settled red and zero once, and returned an all-in host to 53 after the guest walked out.
- **W02, W03.** Sealed realms require numbered operations, reject unsupported profession discounts and retain independent copies of order receipts. Server-side bilateral exchange requires matching terms and both parties. No goods are granted from a client inventory. Offers expire on disconnect or restart. Completed balances and paired receipts survive reload. The latest 64 impact records per player describe witnessed events without exposing player coordinates or creating a second payout. Pickup delay, the builder undo window and scheduled idle raid deadlines survive restart.
- **War evidence.** 52/52 focused sealed assertions passed, including a five-oak for three-copper exchange, rejection of changed terms, insufficient inventory, cancellation, reload and replay. One simulated raid recorded a wall breach, lost banner and 60 oak lost without a duplicate entry on reload. The Windows loopback rerun using the same War scripts as the patch passed 48/48. Three players passed 11 + 9 + 14 assertions, the AI siege passed 9, and forced restart passed 5. Reconnect accounted for all 260 goods before and after. All five test clients finished and the harness returned zero. These 48 exercise the legacy network path. The sealed tests exercise server logic separately.
- **Final ledger rerun.** All 7 ledger and 19 rules cases passed on the final sources, with zero engine errors in their logs. The 30-hand test injected 531 interrupted writes. Another 24 interruptions covered the wheel. A randomized run completed 391 rounds with about 30% of attempts interrupted, ending with villagers +135, wheel −312 and player +177. The three balances sum to zero.

All game checks used temporary profiles and diagnostic packs. Windows Godot ran headless with Dummy audio and private loopback or offline mode. The changes have not passed a combined release suite or a physical-device test.

## Remaining authority and integration work

Friend tables require trusted partners. The host sees all cards. The end-of-round reveal allows reconstruction of folded hands, and somebody with the invitation code can access table traffic. A missing host leaves the committed part waiting up to seven days. A recovered receipt can close a waiting guest exactly once within the retained history. There is no permanent transaction archive, independent competitive bank or cross-device guarantee. The desktop writer lock does not cover browser tabs or all story-save writes.

The sealed exchange and history are server modules. A production client, offer notifications and a network history view remain outstanding. Existing open War remains a separate test path. Never use client-reported wealth or boosted gear for competitive deposits. In-progress sieges are not resumed mid-attack. Only completed raids produce a final loss summary.

Fable should resolve P00 under the original memory limits and approve the unified Heir authority boundary. Opus should review remaining contact poses, the six ranks at game scale and the Scar Map. Use [the shared roadmap](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP.md) and [handover instructions](https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP_HANDOFF.md) after the integrated revision is tested.
