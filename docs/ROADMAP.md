# Ashgrave • shared development roadmap

**Start here** · [Joint Fable and Astra plan](JOINT_PLAN.md) · [Live phase tracker](JOINT_PLAN.md#phase-tracker) · [Handover protocol](ROADMAP_HANDOFF.md) · [Costs and evidence](LEDGER.md)

## Parallel phases 04 and 05 · 2 January 2027

Owner completed 17 (`4a69fd61`) without specific change requests. Both leads continue from `e429c0db6d3ab31f008266045b5c9dec2398ceec`. The next owner playtest comes after implementation of the whole plan. No intermediate owner gate. No live changes, public hosting or spending without explicit approval.

Fable owns the integrated game and packs. [Phase 05 handover](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/HANDOVER_FABLE_PHASE_05.md) · [Keeper, clan and table contracts](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/PHASE_05_CONTRACTS.md). Merge `lane/astra-phase-05` at `04dff6e58b70f4712315977638e4a282362dbecb` with phase 04. Tested source `c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1`. Private Windows evidence only. Build the shared packs once on Fable's branch. This supersedes older sequencing below.

**15 and 16** are isolated Windows checkpoints. [Fable 15 return](https://github.com/BAZZM/Ashgrave-web/blob/809fe557a14ec8d826ecc185562169552e476346/docs/PASSBACK_ASTRA_15.md) · [16 owner guide](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/PLAYTEST_16.md) · [Candidate checks](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/evidence/16/checks.md). 16 Field is a separate local journal experiment. Keep 15 and 16 Candidate available for comparison.

## Checkpoint register

| Checkpoint | Owner | Status | Tested revision and evidence | First unresolved work |
| --- | --- | --- | --- | --- |
| 08 | Astra | Playable | [fa696d8f](https://github.com/BAZZM/Ashgrave-web/commit/fa696d8f395b00ed22088c7e8368af84bd450d47) · [08 report and art](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b031bd44bd6dbe2b02d226d92756e/docs/PLAYTEST_08.md) | P00 phone limits, P03 PvP consistency, S03 settlement |
| 09 | Fable | Windows checkpoint | [ce4ede74 and 09 return](https://github.com/BAZZM/Ashgrave-web/blob/035c0460028bb42324536a193cd29806ddd0eb81/docs/PASSBACK_ASTRA_09.md) | 22/23 quick, content pin approval pending. 82/82 Windows loopback now passed. |
| 10 | Astra | Windows checkpoint | [b4f39a03 and evidence](https://github.com/BAZZM/Ashgrave-web/blob/e7c9caa485167d62f4e626c494acc29523ccba8b/docs/HANDOVER_FABLE_10.md) | First Blade passed. Tower over cap, PvP late, ledger timeout. No human sign-off. |
| 11 | Fable | Windows checkpoint | [11 verified return](https://github.com/BAZZM/Ashgrave-web/blob/61e0d5a7be800c0ebf58ce1adba04873460cacad/docs/PASSBACK_ASTRA_11.md) · game `98b676d3680200b5754400bfdf38b55026dc5d66` | Red gate, first-frame memory, PvP clock and sealed orders. Pending pins. |
| 12 | Astra | Windows checkpoint | [47af58e3 and Fable 13 brief](https://github.com/BAZZM/Ashgrave-web/blob/3d1367d551cd2437bac0d735634a1ecbae24e34b/docs/HANDOVER_FABLE_12.md) · game `47af58e309b9895fde4ef2cfc5973de04f57408b` | Cut the Moon, smith route, tutorial, Windows ledger and reload. No human or release sign-off. |
| 13 | Fable | Windows checkpoint | [Fable 13 return](https://github.com/BAZZM/Ashgrave-web/blob/06fe1c2c1880db8c2d9e4f685f5197939f1259a7/docs/PASSBACK_ASTRA_13.md) · game `708a17c42f6a7e8050cf2ed650d19c0c05dc3c97` | 21/23 quick, road and content approvals outstanding. Campaign split across runs. |
| 14 | Astra | Windows checkpoint | [Playtest 14 and Fable 15 brief](https://github.com/BAZZM/Ashgrave-web/blob/31d92076fdf346ef1b1d0e5cfbe283b03d8877da/docs/HANDOVER_FABLE_14.md) · game `8e91bdd64c4727603cc975909ef11d1d1901283b` | Trusted local realm only. End credits, actual devices and complete budget still open. |
| 15 | Fable | Verified Windows checkpoint | [Fable 15 return](https://github.com/BAZZM/Ashgrave-web/blob/809fe557a14ec8d826ecc185562169552e476346/docs/PASSBACK_ASTRA_15.md) · game `cf087fc6e1db1906cd9225289a076f98bc655f1d` · docs `809fe557a14ec8d826ecc185562169552e476346` | 14 ancestry verified. Owner picks included. See 16 for Windows reruns. |
| 16 | Astra | Owner review | [16 owner guide](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/PLAYTEST_16.md) · [Candidate checks](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/evidence/16/checks.md) · game `d2a32bc0ae95a6133139bc098677666004d0167a` · docs `dd5228a47bff33a2ebe8b3aadde1831aac6f1d85` | Physical phone, human feedback and legacy War risk. No automatic release. |
| 17 | Fable | Private Windows candidate | [Fable 17 return](https://github.com/BAZZM/Ashgrave-web/blob/a156c1153d13a67a44c220f045acc831bf1323e4/docs/PASSBACK_ASTRA_17.md) · game `4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d` · docs `a156c1153d13a67a44c220f045acc831bf1323e4` | Physical phone, human campaign and network checks remain. |
| 17 review | Astra | Technical handback | [17 checks](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/checks.md) · tools `bb2953851cf7547f9fd2eeec0d2abbdc4c7b74d2` · docs `e429c0db6d3ab31f008266045b5c9dec2398ceec` | [Phase 04 assignment](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/HANDOVER_FABLE_PHASE_04.md) on same game and separate tooling. |

**08 results.** Two isolated Windows startup checks and 48/48 private War assertions passed. Web passed 20/23 initially and 22/23 across runs. Both HUD references and PvP passed separately. The first duel recorded 11 replies for 13 attacks, then 12/12 on retry. The phone memory check remains open. All 176 quest IDs were accounted for in the scope of the inventory comparison. This does not prove end-to-end accessibility.

## Owner review and next three checks

1. **P5A P02 P04** · Owner played 17. Fable joins the new sources and checks the fixed-armour comparison before further combat changes.
2. **P00 H01 P03** · Review the simulated boss results with human feedback. Confirm actual phone readability, outfit loading, sustained frame pacing and dialogue delay.
3. **W01 W02 W03 S03** · Wire the sealed keeper controls. Verify the joined build before testing across permitted private connections. Keep legacy open War isolated.

After each handover, replace these three priorities with the most valuable outstanding checks or playable changes. Close a row only against its own evidence. Preserve rejected attempts and gaps in the ledger.

## Build 33 overhaul

At 08 the working estimate was **35–40% complete, 60–65% remaining** on the original overhaul. Percentages below are a judgement at that checkpoint, not weighted totals, test coverage or a release forecast. Keep the 08 column as a baseline. Update the status and link evidence when work advances.

| ID | Work | 08 estimate | Status at last review | Evidence required to finish |
| --- | --- | ---: | --- | --- |
| P00 | Stability and content preservation | 80% | 05 realm lookup p95 4.90 to 0.74 ms on a synthetic route. 17 final browser budget passed both tiers. Safe peak 115/116 MB, Tower 16.4/17 MB, Quarry 18.8/20 MB. Windows fresh, Build 30 and road7 startup verified | Quarry passed isolated checks. Repeat both tiers. Compare IDs and links, not just counts. Check rematch purchase and reload, raids, sheep, crossing, dye, bow and movement interactions. Verify copied early, middle and late saves. |
| P01 | Tooling and development cost | 85% | A1 · [17 checks](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/checks.md) · automated private packaging, receipt summaries and affected checks. Manual mapping remains for unknown inputs | Preserve scenario names, flags, failure semantics and pack parity. Finish short startup and performance guides. Demonstrate a cold start under 10k tokens of reading. |
| P1A | Opening and Ballusbag | 65% | Partial · 12 First Blade win, genuine defeat and recovery exercised | Compare title to control, first fight, reward and destination on web and desktop. Record HUD readability, camera, movement, first input and a busy scene. |
| A01 | Modular characters and animation | 60% | Partial · 11 grips, crest and field silhouettes. Human review open | Visible differences at combat levels 1, 10, 25, 45, 70, 90. Masked adult eyes, Ashen Blade to Exiled Noble, earned Hollow details, specialist gear overrides, readable NPCs, enemies and bosses. Check clipping and grips at play scale. |
| H01 | HUD and accessibility | 60% | 17 protects objectives and story lines during fights. Fable reports 3/308 unseen, none story. Long dialogue waits up to 36 s remain open | Preserve matching pins. Inspect narrow and wide screens, controls, readability and focus across menus, rewards, combat and Clan. Identify every untested device. |
| P03 | Combat overhaul | 40% | A2 · 05 added 54 paired duels and 15 weapon comparisons under fixed armour.  [Boss comparisons](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/duels.md) · 24 seeded tick-mode comparisons, including Usurper. Human pacing and real-network play remain | Record eight distinct encounters with tells, counters, punish windows and likely mistakes. Compare viable bow and melee tactics, reach, visible impact, movement and PvP agreement. |
| P02 | Economy and progression | 30% | Partial · 10× first lesson ends on victory, Act 2 reload passed | Carry purchases, time, prerequisites, materials, rewards and variable drops through the journey. Table every step. Fix and replay the worst five genuine barriers, or document fewer. |
| P04 | Quest and journey integration | 25% | 17 final bosses raised and Sumi capped. Fable verified 960 throne pickups and 11 real drops, then fixed the robot target distance. Check side routes by hand | One clear main goal and up to three suitable side goals. Confirm scroll, map, NPC and world markers agree after detour, defeat, reload and act transitions. |
| P05 | World and regional identity | 20% | Partial · 15 approved road and north Thrall. 16 compresses hidden scenery. Road-by-road review open | Review the road every 100 m in both directions. Vary repeated silhouettes and framing. Give each land and hall a distinct purpose, palette and reveal. Recheck collision, navigation, reach and performance. |
| P5A | Complete campaign verification | 10% | Partial · A fresh 10× save reached the Regent, end card, Hobb and postgame in one run. 98/378 captions waited over 20 seconds. Named credits, alternative paths and human pacing open | Continuous clean 10× normal-input run through ending, credits and return. Check alternate routes separately. Compare saves, inventory, flags, settings, frame times, long play and both entry points. |
| P06 | Build 33 candidate | 10% | [Playtest 17](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/PLAYTEST_17.md) · Windows ZIP verified. Await owner feedback. No release approval | Integrated revision, full checks, before/after evidence, release notes, faults, five-minute comparison and rollback. Owner approval required before any release. |

## Additional game systems

| ID | Work | 08 estimate | Status at last review | Next proof |
| --- | --- | ---: | --- | --- |
| S01 | Lantern House | 65% | Playable | Vary poses, eyelines and camera while keeping cards, faces, bets and equipment visible. Check cloth and chair contact. |
| S02 | Hold’em and roulette | 65% | Private · 05 checked 300 uneven-stack hands and every roulette cell across 37 outcomes. Earlier trusted peers passed 75/75 checks. | Verify garlic stakes, 20 buy-in and 1/2 blinds, side pots, ties, walkouts, single zero, early close and shared results. Improve dealing, wheel, chips and seated reactions. |
| S03 | Secure online garlic settlement | Partial | 05 keeper held stakes and recovery passed 130 source checks and private 4+1 socket test with restart and seat replacement. | Connect the joined screens. Trusted host and separate-device risks remain. |
| B00 | The False Bell | 65% | Playable · solo | Six orders, three routes, crew and decoy, free practice and optional banner. Test both roles, silent cues and route choice. No rewards or story balance changes. |
| W01 | One persistent faction world | Partial | [Phase 05 handover](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/HANDOVER_FABLE_PHASE_05.md) · Five disposable processes, four actual client kills and two host kills. All 40 logs conserved in the open vault test. | Keeper remains authoritative. Keep legacy migration and wider disruption coverage open. |
| W02 | Clan warfare | 60% | Sealed Windows gather, orders, swaps and 23 raid interruptions including five client kills passed. 05 added 52 alliance checks including retained rights and hostile action blocking. Real-network siege still open | Build and claim before siege. Verify power, vulnerable edges, protected home, allies, walls, raids, stolen cargo, counterplay and restart. Preserve legacy profiles. Retire the separate War entry last. |
| W03 | Competitive economy | 10% | Private · 05 added 15 keeper authority checks. Earlier invite, stale quote, wrong location, trade, replay, restart, gather and orders passed locally. No competitive identity | Server-issued resources, validated loadouts, authenticated ownership and replay-safe durable orders before deposits. Exercise trade, robbery, delivery, death and reconnect on private loopback. |
| I01–I02 | Scar Map and Last Bonsai | Prototypes | 09 local, 12 original 12 exchanges passed | See the first two experiments below. |
| I03–I10 | Eight further experiments | Planned | I03 playable, seven queued | Choose the best fitting one after core gates. |

[Full faction sequence](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/FACTIONS_NEXT.md) · [Windows War evidence](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/WAR_WINDOWS_07.md)

## Ranked experiments

Keep these as options until the [design tests](https://github.com/BAZZM/Ashgrave-web/blob/1d885491e5727b44be6a3fe5653ae535fd29eab4/docs/AFTER_FABLE.md) support wider use. Each row needs a playable result and an observed decision.

| ID | Idea | First acceptance test | State |
| --- | --- | --- | --- |
| I01 | The Scar Map | Explain a breach and pin a response within 15 seconds without exposing hidden enemy coordinates. | Partial · time a breach explanation |
| I02 | The Last Bonsai | Two players reproduce the same boss-tell sequence. Spared bosses grant leaves. No farmable drops. | Partial · compare two players with different training settings |
| I03 | Cut the Moon | Recognise the tell after one miss and still see contact and counter timing. | 12 prototype · six answers, no payout. Human timing open |
| I04 | The Stolen Name | Read the reversible crest at duel distance without impersonation, bonuses or duplicate awards. | Queued |
| I05 | One More Chair | Refusing or losing a bet preserves quest information and card privacy. | Queued |
| I06 | Garlic on the Run | Reconcile both bundles after transfer, death, deposit, return and reconnect. | Queued |
| I07 | Rooftop Wake | Regroup by ground or roof. Restore identity while keeping vault losses. | Queued |
| I08 | The Sword Has a Shadow | Improve silhouette recognition in three outfits under matched light. Keep contact visible. | Queued |
| I09 | The Wrong Funeral | Allow either side to win by observation and positioning. | Queued |
| I10 | The Blacksmith’s Signature | Distinguish intact and twice-breached forts at range despite repairs. | Queued |

## Historical checkpoint order

The 08–16 rotation ended at owner review. Follow the [joint phase tracker](JOINT_PLAN.md#phase-tracker) for all subsequent work.

| Playtest | Lead | Main outcome | Work IDs |
| --- | --- | --- | --- |
| 08 | Astra | Nightfall, character progression, Lantern House, War stability | A01 S01 B00 W02 |
| 09 | Fable | Character quality, combat, performance and faction architecture | P00 A01 P03 W01 S03 |
| 10 | Astra | First Blade, PvP timing and Windows realm verification | P00 P03 W01 W03 P02 P1A |
| 11 | Fable | Environmental transformation and regional identity | P05 A01 I08 |
| 12 | Astra | Bosses, enemy intelligence and early campaign traversal target | P03 A01 I02 I03 P5A |
| 13 | Fable | Quest integration, economy and exploration | P02 P04 P05 H01 |
| 14 | Astra | Multiplayer consolidation, faction warfare and social systems | W01 W02 W03 S01 S02 S03 I01 |
| 15 | Fable | Full campaign, visual consistency and optimisation | P5A P00 P01 A01 H01 |
| 16 | Astra | Final polish and Build 33 release candidate for owner review | P5A P06 |

If a gate is still open at 16, report the gap and keep the last working build. No automatic publication.
