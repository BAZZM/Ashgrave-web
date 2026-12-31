# Ashgrave • shared development roadmap

**Next handover** · Fable 09 → Astra 10. [How to pick up and return work](ROADMAP_HANDOFF.md) · [Build evidence](BUILD33.md) · [Cost ledger](LEDGER.md) · [Astra handover](HANDOVER_ASTRA.md)

The last verified playable checkpoint is **08 Nightfall**. 09 is in progress. [Interim evidence](LEDGER.md#playtest-09-interim) covers merged lanes and isolated modules. Builds remain unverified and the return marker is absent. Start from the game revision in the handover. This branch tracks decisions and evidence. Fetch it explicitly from `origin/lane/astra-join` each time.

## Checkpoint register

| Checkpoint | Owner | Status | Tested revision and evidence | First unresolved work |
| --- | --- | --- | --- | --- |
| 08 | Astra | Playable | [fa696d8f](https://github.com/BAZZM/Ashgrave-web/commit/fa696d8f395b00ed22088c7e8368af84bd450d47) · [08 report and art](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b031bd44bd6dbe2b02d226d92756e/docs/PLAYTEST_08.md) | P00 phone limits, P03 PvP consistency, S03 settlement |
| 09 | Fable | Partial | Base [021e9413](https://github.com/BAZZM/Ashgrave-web/tree/021e9413061b031bd44bd6dbe2b02d226d92756e) · [merged lanes](https://github.com/BAZZM/Ashgrave-web/tree/6e92483a54a5ea068f81e34bfec82a39d0c4c551/docs/p09) | Integrate [Astra modules](https://github.com/BAZZM/Ashgrave-web/blob/6bd0c9ac27343f6ecbdcbcdd1ba6e6170e33451c/docs/p09/ASTRA_MODULES.md), verify P00 and builds, obtain sign-off |
| 10 | Astra | Waiting for 09 | Verify the exact return before picking up work | Complete missing 09 packaging or checks first |

**08 results.** Two isolated Windows startup checks and 48/48 private War assertions passed. Web passed 20/23 initially and 22/23 across runs. Both HUD references and PvP passed separately. The first duel recorded 11 replies for 13 attacks, then 12/12 on retry. The phone memory check remains open. All 176 quest IDs were accounted for in the scope of the inventory comparison. This does not prove end-to-end accessibility.

## Start here on the next window

1. **P00 · Release blocker.** Reproduce the Safe quarry and tower allocations with and without a preceding duel. 08 measured 20.5–20.6 MB against 20 and 18.1 MB against 17. Fable's preceding build also exceeded both. Identify what survives the transition. Keep limits and reference pins intact. Run the affected stops, then the combined budget after a fix.
2. **P03 · Combat reliability.** Trace late or missing PvP responses under load. Reconcile each attack and result on two clients. Recheck bow recovery, roll, group attacks near scenery and weapon contact. Give one enemy a distinctive readable decision and capture it at play distance.
3. **P02 · Progression.** Carry a clean ordinary-input save through the village, northern road, first defeat, recovery, victory and next objective. Record time, inventory and spend. Carry it forward into the full journey. In parallel, choose one independent improvement in A01, S03 or W01.

After each handover, replace these three priorities with the most valuable outstanding checks or playable changes. Close a row only against its own evidence. Preserve rejected attempts and gaps in the ledger.

## Build 33 overhaul

At 08 the working estimate was **35–40% complete, 60–65% remaining** on the original overhaul. Percentages below are a judgement at that checkpoint, not weighted totals, test coverage or a release forecast. Keep the 08 column as a baseline. Update the status and link evidence when work advances.

| ID | Work | 08 estimate | Status at last review | Evidence required to finish |
| --- | --- | ---: | --- | --- |
| P00 | Stability and content preservation | 80% | Partial · phone blocked | Old budgets pass. Compare IDs and links, not just counts. Check rematch purchase and reload, raids, sheep, crossing, dye, bow and movement interactions. Verify copied early, middle and late saves. |
| P01 | Tooling and development cost | 85% | Partial | Preserve scenario names, flags, failure semantics and pack parity. Finish short startup and performance guides. Demonstrate a cold start under 10k tokens of reading. |
| P1A | Opening and Ballusbag | 65% | Partial | Compare title to control, first fight, reward and destination on web and desktop. Record HUD readability, camera, movement, first input and a busy scene. |
| A01 | Modular characters and animation | 60% | Partial | Visible differences at combat levels 1, 10, 25, 45, 70, 90. Masked adult eyes, Ashen Blade to Exiled Noble, earned Hollow details, specialist gear overrides, readable NPCs, enemies and bosses. Check clipping and grips at play scale. |
| H01 | HUD and accessibility | 60% | Partial | Preserve matching pins. Inspect narrow and wide screens, controls, readability and focus across menus, rewards, combat and Clan. Identify every untested device. |
| P03 | Combat overhaul | 40% | Partial | Record eight distinct encounters with tells, counters, punish windows and likely mistakes. Compare viable bow and melee tactics, reach, visible impact, movement and PvP agreement. |
| P02 | Economy and progression | 30% | Partial · Act 1 floor | Carry purchases, time, prerequisites, materials, rewards and variable drops through the journey. Table every step. Fix and replay the worst five genuine barriers, or document fewer. |
| P04 | Quest and journey integration | 25% | Partial | One clear main goal and up to three suitable side goals. Confirm scroll, map, NPC and world markers agree after detour, defeat, reload and act transitions. |
| P05 | World and regional identity | 20% | Partial | Review the road every 100 m in both directions. Vary repeated silhouettes and framing. Give each land and hall a distinct purpose, palette and reveal. Recheck collision, navigation, reach and performance. |
| P5A | Complete campaign verification | 10% | Open | Continuous clean 10× normal-input run through ending, credits and return. Check alternate routes separately. Compare saves, inventory, flags, settings, frame times, long play and both entry points. |
| P06 | Build 33 candidate | 10% | Open | Integrated revision, full checks, before/after evidence, release notes, faults, five-minute comparison and rollback. Owner approval required before any release. |

## Additional game systems

| ID | Work | 08 estimate | Status at last review | Next proof |
| --- | --- | ---: | --- | --- |
| S01 | Lantern House | 65% | Playable | Vary poses, eyelines and camera while keeping cards, faces, bets and equipment visible. Check cloth and chair contact. |
| S02 | Hold’em and roulette | 65% | Playable · trusted partners, isolated rules 19/19 | Verify garlic stakes, 20 buy-in and 1/2 blinds, side pots, ties, walkouts, single zero, early close and shared results. Improve dealing, wheel, chips and seated reactions. |
| S03 | Secure online garlic settlement | 20% | Partial · desktop lock and recovery tested, competitive use blocked | Authoritative round IDs, held stakes, durable receipts and private cards. Simulate stale tabs, reconnect and host loss. Prove each result settles once. |
| B00 | The False Bell | 65% | Playable · solo | Six orders, three routes, crew and decoy, free practice and optional banner. Test both roles, silent cues and route choice. No rewards or story balance changes. |
| W01 | One persistent faction world | 20% | Partial · local host inspection and read-only realm panel | Use the same earned Heir and one Clan page. Separate local and hosted authority. Verify disconnect, rejoin and reload without a duplicate raid, inventory transfer or changed local profile. |
| W02 | Clan warfare | 60% | Private tests · 48/48 Windows and 52/52 sealed module checks | Build and claim before siege. Verify power, vulnerable edges, protected home, allies, walls, raids, stolen cargo, counterplay and restart. Preserve legacy profiles. Retire the separate War entry last. |
| W03 | Competitive economy | 10% | Partial · sealed exchange and receipts tested, competitive deposits blocked | Server-issued resources, validated loadouts, authenticated ownership and replay-safe durable orders before deposits. Exercise trade, robbery, delivery, death and reconnect on private loopback. |
| I01–I02 | Scar Map and Last Bonsai | Planned | Partial | See the first two experiments below. |
| I03–I10 | Eight further experiments | Planned | Queued | Choose the best fitting one after core gates. |

[Full faction sequence](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/FACTIONS_NEXT.md) · [Windows War evidence](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/WAR_WINDOWS_07.md)

## Ranked experiments

Keep these as options until the [design tests](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/AFTER_FABLE.md) support wider use. Each row needs a playable result and an observed decision.

| ID | Idea | First acceptance test | State |
| --- | --- | --- | --- |
| I01 | The Scar Map | Explain a breach and pin a response within 15 seconds without exposing hidden enemy coordinates. | Partial · time a breach explanation |
| I02 | The Last Bonsai | Two players reproduce the same boss-tell sequence. Spared bosses grant leaves. No farmable drops. | Partial · compare two players with different training settings |
| I03 | Cut the Moon | Recognise the tell after one miss and still see contact and counter timing. | Queued |
| I04 | The Stolen Name | Read the reversible crest at duel distance without impersonation, bonuses or duplicate awards. | Queued |
| I05 | One More Chair | Refusing or losing a bet preserves quest information and card privacy. | Queued |
| I06 | Garlic on the Run | Reconcile both bundles after transfer, death, deposit, return and reconnect. | Queued |
| I07 | Rooftop Wake | Regroup by ground or roof. Restore identity while keeping vault losses. | Queued |
| I08 | The Sword Has a Shadow | Improve silhouette recognition in three outfits under matched light. Keep contact visible. | Queued |
| I09 | The Wrong Funeral | Allow either side to win by observation and positioning. | Queued |
| I10 | The Blacksmith’s Signature | Distinguish intact and twice-breached forts at range despite repairs. | Queued |

## Proposed checkpoint order

These are planning targets. Carry blockers forward explicitly and revise the order as evidence changes. The lead alternates by handover. Every window should leave an isolated playable checkpoint or a clearly identified blocker with a recoverable revision.

| Playtest | Lead | Main outcome | Work IDs |
| --- | --- | --- | --- |
| 08 | Astra | Nightfall, character progression, Lantern House, War stability | A01 S01 B00 W02 |
| 09 | Fable | Character quality, combat, performance and faction architecture | P00 A01 P03 W01 S03 |
| 10 | Astra | Integration, persistent world foundations, progression and gameplay | W01 W03 P02 P1A |
| 11 | Fable | Environmental transformation and regional identity | P05 A01 I08 |
| 12 | Astra | Boss overhaul, enemy intelligence and advanced combat | P03 A01 I02 I03 |
| 13 | Fable | Quest integration, economy and exploration | P02 P04 P05 H01 |
| 14 | Astra | Multiplayer consolidation, faction warfare and social systems | W01 W02 W03 S01 S02 S03 I01 |
| 15 | Fable | Full campaign, visual consistency and optimisation | P5A P00 P01 A01 H01 |
| 16 | Astra | Final polish and Build 33 release candidate for owner review | P5A P06 |

If a gate is still open at 16, report the gap and keep the last working build. No automatic publication.
