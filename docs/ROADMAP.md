# Ashgrave • shared development roadmap

**Next handover** · Fable 11 → Astra 12. [Fable 11 assignment and results](https://github.com/BAZZM/Ashgrave-web/blob/e7c9caa485167d62f4e626c494acc29523ccba8b/docs/HANDOVER_FABLE_10.md) · [Protocol](ROADMAP_HANDOFF.md) · [Evidence](BUILD33.md) · [Costs](LEDGER.md)

**10 First Blade** and **09** are separate Windows review checkpoints. No production changes. Fetch this tracking branch separately. The tested 10 game is `b4f39a0300b954b7c5546fe405addf31dbab9814`. Use the docs tip in the register as the 11 base.

## Checkpoint register

| Checkpoint | Owner | Status | Tested revision and evidence | First unresolved work |
| --- | --- | --- | --- | --- |
| 08 | Astra | Playable | [fa696d8f](https://github.com/BAZZM/Ashgrave-web/commit/fa696d8f395b00ed22088c7e8368af84bd450d47) · [08 report and art](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b031bd44bd6dbe2b02d226d92756e/docs/PLAYTEST_08.md) | P00 phone limits, P03 PvP consistency, S03 settlement |
| 09 | Fable | Windows checkpoint | [ce4ede74 and 09 return](https://github.com/BAZZM/Ashgrave-web/blob/035c0460028bb42324536a193cd29806ddd0eb81/docs/PASSBACK_ASTRA_09.md) | 22/23 quick, content pin approval pending. 82/82 Windows loopback now passed. |
| 10 | Astra | Windows checkpoint | [b4f39a03 and evidence](https://github.com/BAZZM/Ashgrave-web/blob/e7c9caa485167d62f4e626c494acc29523ccba8b/docs/HANDOVER_FABLE_10.md) | First Blade passed. Tower over cap, PvP late, ledger timeout. No human sign-off. |
| 11 | Fable | Assigned | Start from `e7c9caa485167d62f4e626c494acc29523ccba8b` on `lane/astra-playtest-10` | Recheck blockers, then north road and regional identity. |

**08 results.** Two isolated Windows startup checks and 48/48 private War assertions passed. Web passed 20/23 initially and 22/23 across runs. Both HUD references and PvP passed separately. The first duel recorded 11 replies for 13 attacks, then 12/12 on retry. The phone memory check remains open. All 176 quest IDs were accounted for in the scope of the inventory comparison. This does not prove end-to-end accessibility.

## Start here on the next window

1. **P00 and P03** · Read [10 results](https://github.com/BAZZM/Ashgrave-web/blob/e7c9caa485167d62f4e626c494acc29523ccba8b/docs/HANDOVER_FABLE_10.md). Repeat the full two-tier budget and tick PvP on the joined game. Isolate S03 ledger timeouts before new stakes. Keep references and budgets intact. Record real networks separately.
2. **P05 and P1A** · Give the north road and Pale Acres distinct landmarks. Check hearth and Maren collision paths, mobile HUD and the optional first fight. Integrate owner impressions as they arrive.
3. **P02 and P5A** · Record defeat, recovery, win, next objective and reload on the same clean 10× profile. Aim for a campaign traversal by 12 and repeat at 15. Owner approval is required before release.

After each handover, replace these three priorities with the most valuable outstanding checks or playable changes. Close a row only against its own evidence. Preserve rejected attempts and gaps in the ledger.

## Build 33 overhaul

At 08 the working estimate was **35–40% complete, 60–65% remaining** on the original overhaul. Percentages below are a judgement at that checkpoint, not weighted totals, test coverage or a release forecast. Keep the 08 column as a baseline. Update the status and link evidence when work advances.

| ID | Work | 08 estimate | Status at last review | Evidence required to finish |
| --- | --- | ---: | --- | --- |
| P00 | Stability and content preservation | 80% | Blocked · Tower 17.836 / 17.343 MB vs 17 | Quarry passed isolated checks. Repeat both tiers. Compare IDs and links, not just counts. Check rematch purchase and reload, raids, sheep, crossing, dye, bow and movement interactions. Verify copied early, middle and late saves. |
| P01 | Tooling and development cost | 85% | Partial | Preserve scenario names, flags, failure semantics and pack parity. Finish short startup and performance guides. Demonstrate a cold start under 10k tokens of reading. |
| P1A | Opening and Ballusbag | 65% | Partial · 10 fresh First Blade route passed with two sidesteps | Compare title to control, first fight, reward and destination on web and desktop. Record HUD readability, camera, movement, first input and a busy scene. |
| A01 | Modular characters and animation | 60% | Partial | Visible differences at combat levels 1, 10, 25, 45, 70, 90. Masked adult eyes, Ashen Blade to Exiled Noble, earned Hollow details, specialist gear overrides, readable NPCs, enemies and bosses. Check clipping and grips at play scale. |
| H01 | HUD and accessibility | 60% | Partial | Preserve matching pins. Inspect narrow and wide screens, controls, readability and focus across menus, rewards, combat and Clan. Identify every untested device. |
| P03 | Combat overhaul | 40% | Partial · 13/13 responses, median 35 ticks late in isolated 10 retry | Record eight distinct encounters with tells, counters, punish windows and likely mistakes. Compare viable bow and melee tactics, reach, visible impact, movement and PvP agreement. |
| P02 | Economy and progression | 30% | Partial · Act 1 floor | Carry purchases, time, prerequisites, materials, rewards and variable drops through the journey. Table every step. Fix and replay the worst five genuine barriers, or document fewer. |
| P04 | Quest and journey integration | 25% | Partial | One clear main goal and up to three suitable side goals. Confirm scroll, map, NPC and world markers agree after detour, defeat, reload and act transitions. |
| P05 | World and regional identity | 20% | Partial | Review the road every 100 m in both directions. Vary repeated silhouettes and framing. Give each land and hall a distinct purpose, palette and reveal. Recheck collision, navigation, reach and performance. |
| P5A | Complete campaign verification | 10% | Open | Continuous clean 10× normal-input run through ending, credits and return. Check alternate routes separately. Compare saves, inventory, flags, settings, frame times, long play and both entry points. |
| P06 | Build 33 candidate | 10% | Open | Integrated revision, full checks, before/after evidence, release notes, faults, five-minute comparison and rollback. Owner approval required before any release. |

## Additional game systems

| ID | Work | 08 estimate | Status at last review | Next proof |
| --- | --- | ---: | --- | --- |
| S01 | Lantern House | 65% | Playable | Vary poses, eyelines and camera while keeping cards, faces, bets and equipment visible. Check cloth and chair contact. |
| S02 | Hold’em and roulette | 65% | Playable · trusted peers, 09 table checks 75/75 | Verify garlic stakes, 20 buy-in and 1/2 blinds, side pots, ties, walkouts, single zero, early close and shared results. Improve dealing, wheel, chips and seated reactions. |
| S03 | Secure online garlic settlement | 20% | Blocked · 10 lock race passed, recovery timed out even in isolation | Authoritative round IDs, held stakes, durable receipts and private cards. Simulate stale tabs, reconnect and host loss. Prove each result settles once. |
| B00 | The False Bell | 65% | Playable · solo | Six orders, three routes, crew and decoy, free practice and optional banner. Test both roles, silent cues and route choice. No rewards or story balance changes. |
| W01 | One persistent faction world | 20% | Partial · read-only realm restart passed on Windows | Use the same earned Heir and one Clan page. Separate local and hosted authority. Verify disconnect, rejoin and reload without a duplicate raid, inventory transfer or changed local profile. |
| W02 | Clan warfare | 60% | Private tests · 82/82 Windows and sealed restart passed | Build and claim before siege. Verify power, vulnerable edges, protected home, allies, walls, raids, stolen cargo, counterplay and restart. Preserve legacy profiles. Retire the separate War entry last. |
| W03 | Competitive economy | 10% | Partial · sealed exchange and receipts tested, competitive deposits blocked | Server-issued resources, validated loadouts, authenticated ownership and replay-safe durable orders before deposits. Exercise trade, robbery, delivery, death and reconnect on private loopback. |
| I01–I02 | Scar Map and Last Bonsai | Prototypes | 09 local only | See the first two experiments below. |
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
| 10 | Astra | First Blade, PvP timing and Windows realm verification | P00 P03 W01 W03 P02 P1A |
| 11 | Fable | Environmental transformation and regional identity | P05 A01 I08 |
| 12 | Astra | Bosses, enemy intelligence and early campaign traversal target | P03 A01 I02 I03 P5A |
| 13 | Fable | Quest integration, economy and exploration | P02 P04 P05 H01 |
| 14 | Astra | Multiplayer consolidation, faction warfare and social systems | W01 W02 W03 S01 S02 S03 I01 |
| 15 | Fable | Full campaign, visual consistency and optimisation | P5A P00 P01 A01 H01 |
| 16 | Astra | Final polish and Build 33 release candidate for owner review | P5A P06 |

If a gate is still open at 16, report the gap and keep the last working build. No automatic publication.
