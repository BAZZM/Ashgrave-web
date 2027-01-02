# Phase 05 · Astra source return to Fable

**Tested source** `c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1` on `lane/astra-phase-05`. Base `e429c0db6d3ab31f008266045b5c9dec2398ceec` on `lane/astra-next`. Windows, headless, dummy audio, private loopback and disposable profiles. Phase 02 is complete with no change requests. Continue 04 and 06 without an intermediate playtest gate. Only the owner can approve publication, paid work or public servers.

A Git merge preview of this revision and `claude/project-thread-o3vnvk` at `6f01d1b443b45d25d296fd1078ffdc4923a342a3` resolved cleanly. Both branches touch lantern_house.gd. Keep the desktop room changes and the new state adapter. This preview did not build, test or modify the joined game. Merge the full documentation tip listed in lane/astra-join, keeping both histories. No shared packs were built or committed by Astra.

## Fable integration

- [Screen fields](PHASE_05_CONTRACTS.md) shipped in d38e14d20413dc5a8c55493a35a2e96afe99a332. Native clan isolation, offline view, lobby and four private perspectives passed.
- Keep the existing sealed keeper as the sole shared faction world. Use its server-issued bag, equipment, membership, claims and receipt sequence. Never import open War or story balances into it. Open War is a compatibility mode with a local bag, unsuitable for competitive play.
- Join both sides of the new open vault protocol together. Include scripts/war_vault.gd wherever war_online.gd ships. No transfer to older hosts. A put reserves locally, a take pays only after a matching receipt. A different realm cannot claim a pending transfer. Rejoin the original host to finish. The new optional settings field disappears on settlement.
- In tools/build.py add scripts/lantern_table.gd and scripts/lantern_local.gd to LANTERN_FILES. Exclude scripts/war_table.gd alongside the other host-only scripts. Keep realm_spots.gd and war_vault.gd with the realm walk and open client respectively. Native keeper needs war_table.gd and the Lantern scripts. In tools/steam.py exclude war_table.gd when either house or online is omitted. Exclude war_vault.gd and realm_spots.gd with online. Check the Steam script loader after joining. No change to any shipping switch on this branch.
- In the clan, realm and Lantern screens use [the extended contracts](PHASE_05_CONTRACTS.md). Route shared play through the sealed session. Display its own member history and the pending or allied status. Use table_state, open_table and table_action for seats. No private invitations, seat tickets or story balances in public state. Preserve the solo and paired options. Only Fable edits the final manifests, scenes and shared packs.
- No reference, XP, controls, campaign data, appearance, memory cap or pack changes here. All tests silent. Use evidence below to avoid repeating unchanged checks.

## Keeper tables and faction rules

One lasting faction authority per private keeper. The existing authenticated member and inventory back the new 2–4 seat game, action numbers, holds, wallet changes, round recovery and alliance decisions. Members cannot bring in story equipment or garlic. The trusted host can reconstruct all cards. Protect realm saves. No fairness claim against a dishonest host.

Each participant explicitly opts in. Only the active initiator pays on opening. Before the deal any participant may cancel. Unanswered invitations refund everyone after 90 seconds. After dealing, a missed 90-second turn folds just that seat. Restarting grants a new interval. There is one simultaneous table per realm. An active table cannot be replaced. The existing private roster and keeper remain mandatory for shared testing. The journal is local to that host. There is no host migration or remote matchmaking.

Mutual leader consent protects allies from combat, overclaims and siege actions. Shared territory access and shared vault rights remain off. Clan dissolution removes pacts. Members see the latest twelve of their own recorded events. Keep open War isolated pending broader recovery tests and migration evidence.

## Standalone loopback fixture

For service tests only. The user-facing shared game uses the keeper described above.

A single trusted native host calls LanternTable.open with a private user file, two to four distinct host identities and their host-funded garlic. Opening the same file restores its wallets and outstanding round. Never accept funding or identity from a client packet. These private balances stay separate from campaign and sealed War balances. One writer per file. Protect the file as private, since the host can reconstruct all cards.

Call start("poker") or start("roulette"). LanternLocal.start(table) binds only to 127.0.0.1. Call poll each frame. Provide each local player an individual one-use invite(identity). Use a PacketPeerStream over TCP carrying UTF-8 JSON, first packet {"invite":"..."}. Reissue for reconnect. A new bind supersedes earlier tickets. Stop the listener on exit. No public relay or internet matchmaking.

Echo round and revision from the latest view with seq increased by one for that seat and action "ready". Roulette also sends bets as an array of {index,amount} using the existing wheel cells. Wait for the latest state after concurrent submissions. Stale actions return a refreshed view. Hold’em accepts check, call, fold, raise with to, and allin on the acting seat. Server decides seat, deck, pot and payouts. A host may cancel and refund before dealing. Once dealt, the hand waits for reconnect. No autonomous forfeiture. Settled payouts include stake. Defaults are 20 garlic per poker seat, 1/2 blinds, rotating button and a single-zero wheel. All reversible.

## Final checks and assignments

| Task | State | Source | Result | Remaining |
| --- | --- | --- | --- | --- |
| A3 W01 | Verified locally | a5ac33a0a77c723d6e4a0ee881f4741315618cdb | `py -3 tools/war_05_crash.py` killed four real Windows clients and two real hosts around a 40-log deposit and withdrawal. First reconnect now waits for the clan view. Final bag 40, vault 0, no pending row. | Single profile, one host, forced process exits. No guarantee against copied saves or filesystem rollback. |
| A3 W02 | Verified locally | b40b622571f71e22a1da9c46985b32ad3053b8db | `py -3 tools/phase05_probe.py pacts` passed 52 checks including leadership, recruitment, stale decisions, separate property, history, in-flight shot and raid, restart and disband. | Joined clan and history UI and human siege. |
| A3 W03 | Verified locally | c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1 | authority trial passed 15 including offline, invalid, full, legacy and replayed transfers. | Competitive identity and adversarial hosting remain outside private scope. |
| A4 S01 S02 S03 | Verified locally | 9f6e061d0c0bd42c135de2e4f37a6ac6de5a13ea and c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1 | keeper trial passed 130. Final `py -3 tools/keeper_05_socket.py` exercised real keeper writes, four simultaneous authenticated seats plus observer, duplicate packets, host death, card continuity, old connection replacement, receipt recall and one settlement. Revision 5 to 9, 500 garlic conserved. | Fable wires shared seats. Try actual separate devices only with authorised connectivity. |
| A5 P00 H01 | Partial | 20591e8d9edb58a1a5e9f53d342a0302f2452ee5 | stream trial tested 6,144 generated gathering spots. 160/160 selections matched, 676 peak candidates, single-run p95 4,904 to 735 microseconds. 69 nodes streamed in 18 batches of four or fewer then evicted. Off-screen terrain work and stale appearance cache reduced. | Local lookup timings, not device FPS. Fable checks merged Safe/Full budgets, outfit loading, input and sustained pace. |
| A2 P03 P04 P5A | Partial | c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1 | [15 fixed-armour fights](evidence/05/blades.jsonl) with level 46 average kit against Regent, seeds 601–603. Each weapon won 3/3. Median seconds from tier one to five were 55.4, 53.6, 53.5, 53.3 and 53.3. | Fable reviews the small spread after combat changes. No tuning based on three samples. |

Use `py -3 tools/phase05_report.py --duels docs/evidence/05/blades.jsonl` to read the paired damage, healing, timing, dodges and parries. The 69 duel traces include the earlier matrix below. The matching guardian times have a source explanation. In enemy_def.gd the throne flag replaces the display name and look while preserving the guardian's stats and combo source. Review any intended divergence on Fable's branch.

Reuse evidence at the listed hashes. Final changed-path tests included the authenticated sockets and authority checks. Separate component tests belong to their checkpoints. Exact token use was unavailable. No helper agents or paid resources were used. Roll back in a private copy by returning to the common base with matching pre-test snapshots. Do not run an older keeper against outstanding holds, since older code would omit new journal fields. Resolve all pending actions and archive saves before any downgrade.

## Earlier component evidence

- 831a61745dc210ee388c0a5017c5a25be5e3d6de · `py -3 tools/phase05_probe.py war hold send take paid again` passed 31 checks across five processes with real profile and realm serialization, including retained land, interrupted deposits and withdrawals, denied refunds, changed terms, repeated receipts and failed storage. Controlled restart boundaries. This does not certify arbitrary process kills in every open War action or multiple profile copies.
- 7fed152c4c4a22ffc7607785f08b1b191f032839 · deal, resume and wheel passed 31, 36 and 155 checks respectively including all 37 outcomes per cell. Separate refund and pots trials passed 4 and 302 including 300 unequal stack hands. A test initially tried to raise with no eligible opponent, corrected to call. 9df0db9b59e0b8f29670cb6f255920c48050ac7b · table network passed 45 checks with four simultaneous loopback connections, 800 garlic conserved. Separate devices untested.
- [54 isolated duels](evidence/05/duels.jsonl) using the 7fed152c probe, levels 42/46, fresh/average/strong, seeds 501–503, miss 0.1. Wins 16/18, 16/18, 18/18 respectively. All losses at level 42. Regent and Usurper registered different names yet all 18 paired durations matched. These are scripted results.
- [Historical phone-shaped Chrome run](evidence/05/safe.json) on 4a69fd61 analysed by 4467c953. Quarry 18.8/20 and Tower 16.4/17 MiB. Ten of 15 stops had dressing over 20 seconds. Median of isolated FPS samples 7. Investigate outfit loading first. This is neither physical-device evidence nor a measurement of joined packs. Use tools/phase05_report.py with --budget or --duels for future comparisons.
