# Phase 05 · private integration checkpoint

Base `e429c0db6d3ab31f008266045b5c9dec2398ceec` on lane/astra-next. Review lane/astra-phase-05, through `4467c953b9ba0c615b4c2875c385b21af13b8b07`. Phase 02 is complete. Continue in parallel. No release or playtest gate here.

## Fable integration

- [Screen fields](PHASE_05_CONTRACTS.md) shipped in d38e14d20413dc5a8c55493a35a2e96afe99a332. Native clan isolation, offline view, lobby and four private perspectives passed.
- Keep the existing sealed keeper as the sole shared faction world. Use its server-issued bag, equipment, membership, claims and receipt sequence. Never import open War or story balances into it. Open War is a compatibility mode with a local bag, unsuitable for competitive play.
- Join both sides of the new open vault protocol together. Include scripts/war_vault.gd wherever war_online.gd ships. No transfer to older hosts. A put reserves locally, a take pays only after a matching receipt. A different realm cannot claim a pending transfer. Rejoin the original host to finish. The new optional settings field disappears on settlement.
- In tools/build.py put scripts/lantern_table.gd and scripts/lantern_local.gd in LANTERN_FILES when joining. Keep these off the core preloads. Wire your private table screen to the service below. Existing solo and paired relay controls stay available. Only Fable rebuilds shared packs and checks final integrated fits.
- No reference, XP, controls, campaign data, appearance, memory cap or pack changes here. All tests silent. Use evidence below to avoid repeating unchanged checks.

## Private tables

A single trusted native host calls LanternTable.open with a private user file, two to four distinct host identities and their host-funded garlic. Opening the same file restores its wallets and outstanding round. Never accept funding or identity from a client packet. These private balances stay separate from campaign and sealed War balances. One writer per file. Protect the file as private, since the host can reconstruct all cards.

Call start("poker") or start("roulette"). LanternLocal.start(table) binds only to 127.0.0.1. Call poll each frame. Provide each local player an individual one-use invite(identity). Use a PacketPeerStream over TCP carrying UTF-8 JSON, first packet {"invite":"..."}. Reissue for reconnect. A new bind supersedes earlier tickets. Stop the listener on exit. No public relay or internet matchmaking.

Echo round and revision from the latest view with seq increased by one for that seat and action "ready". Roulette also sends bets as an array of {index,amount} using the existing wheel cells. Wait for the latest state after concurrent submissions. Stale actions return a refreshed view. Hold’em accepts check, call, fold, raise with to, and allin on the acting seat. Server decides seat, deck, pot and payouts. A host may cancel and refund before dealing. Once dealt, the hand waits for reconnect. No autonomous forfeiture. Settled payouts include stake. Defaults are 20 garlic per poker seat, 1/2 blinds, rotating button and a single-zero wheel. All reversible.

## Evidence and limits

- 831a61745dc210ee388c0a5017c5a25be5e3d6de · `py -3 tools/phase05_probe.py war hold send take paid again` passed 31 checks across five processes with real profile and realm serialization, including retained land, interrupted deposits and withdrawals, denied refunds, changed terms, repeated receipts and failed storage. Controlled restart boundaries. This does not certify arbitrary process kills in every open War action or multiple profile copies.
- 7fed152c4c4a22ffc7607785f08b1b191f032839 · deal, resume and wheel passed 31, 36 and 155 checks respectively including all 37 outcomes per cell. Separate refund and pots trials passed 4 and 302 including 300 unequal stack hands. A test initially tried to raise with no eligible opponent, corrected to call. 9df0db9b59e0b8f29670cb6f255920c48050ac7b · table network passed 45 checks with four simultaneous loopback connections, 800 garlic conserved. Separate devices untested.
- [54 isolated duels](evidence/05/duels.jsonl) using the 7fed152c probe, levels 42/46, fresh/average/strong, seeds 501–503, miss 0.1. Wins 16/18, 16/18, 18/18 respectively. All losses at level 42. Regent and Usurper registered different names yet all 18 paired durations matched. Check intended identity in guardian combat data and duel selection before balancing. These are scripted results.
- [Historical phone-shaped Chrome run](evidence/05/safe.json) on 4a69fd61 analysed by 4467c953. Quarry 18.8/20 and Tower 16.4/17 MiB. Ten of 15 stops had dressing over 20 seconds. Median of isolated FPS samples 7. Investigate outfit loading first. This is neither physical-device evidence nor a measurement of joined packs. Use tools/phase05_report.py with --budget or --duels for future comparisons.
