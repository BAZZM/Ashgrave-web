# Ashgrave joint implementation plan

## Parallel phases 04 and 05 · 2 January 2027

Owner completed 17 (`4a69fd61`) without specific change requests. Both leads continue from `e429c0db6d3ab31f008266045b5c9dec2398ceec`. The next owner playtest comes after implementation of the whole plan. No intermediate owner gate. No live changes, public hosting or spending without explicit approval.

Fable owns the integrated game and packs. [Phase 05 handover](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/HANDOVER_FABLE_PHASE_05.md) · [Keeper, clan and table contracts](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/PHASE_05_CONTRACTS.md). Merge `lane/astra-phase-05` at `04dff6e58b70f4712315977638e4a282362dbecb` with phase 04. Tested source `c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1`. Private Windows evidence only. Build the shared packs once on Fable's branch. This supersedes older sequencing below.
[Roadmap and build register](ROADMAP.md) · [Handover protocol](ROADMAP_HANDOFF.md) · [Cost and evidence ledger](LEDGER.md) · [Decisions](DECISIONS.md)

Both leads use the latest `origin/lane/astra-join` version of this file. Review branches hold the tested game and proof. This plan replaces the alternating Playtest 08–16 schedule. One lead completes a phase, which can span multiple windows and playable builds. Aim for roughly 75% of development effort with Fable and 25% with Astra. Adjust for actual allowance, risk and player impact. These figures are planning targets.

## Current handover

| Field | Current value |
| --- | --- |
| Expected return | Fable's integrated 04/05/06 review handback with the actual tested commit and both histories. Use the next unused PASSBACK_ASTRA_NN marker and the common base in its header. Record the phase 05 tip separately. |
| Incoming base | `lane/astra-next` full docs tip `e429c0db6d3ab31f008266045b5c9dec2398ceec` · tested tools `bb2953851cf7547f9fd2eeec0d2abbdc4c7b74d2` · unchanged [17 game](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/PLAYTEST_17.md) `4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d` |
| Last processed Claude return | 17 marker `a156c1153d13a67a44c220f045acc831bf1323e4` · tested game `4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d`. Full 16 docs ancestry verified. The two files after testing were documentation. |
| Independent work | Local 16 Field `c204a31621b4f985da148ccfab5609b46d1679b9` adds journal navigation. The journal file is unchanged on 17. Keep Field separate for the identical game pack and review the east download limit before integration. |
| Owner feedback | 17 played. No specific changes. Continue to completion. |
| Next Astra work | Phase 07 integration checks on Fable's joined revision. Avoid retesting unaffected source. |

### Next three actions

1. **Fable** joins the complete phase 05 tip with phase 04. Keep both sets of Lantern House changes. Update browser and Steam manifests as listed in the handover.
2. **Fable** wires the sealed table, diplomacy and history screens, builds the joined packs, and records tested code and evidence on the review branch.
3. **Astra** verifies the integrated return and continues phase 07 automatically. No intermediate owner playtest required.

## Phase tracker

Update an existing row when its status changes. Keep one integration owner at a time. Use Queued, Active, Partial, Blocked or Verified. Record the revision and a link to actual evidence for each verified row. A lack of owner feedback leaves that check open.

| Phase | Lead | Work | State | Evidence needed to finish |
| --- | --- | --- | --- | --- |
| 01 | Fable | F1 · Build 33 consolidation | Verified | [Fable 17 return](https://github.com/BAZZM/Ashgrave-web/blob/a156c1153d13a67a44c220f045acc831bf1323e4/docs/PASSBACK_ASTRA_17.md). Candidate delivered. Open issues carry forward. |
| 02 | Owner | Playtest 17 | Verified | Owner confirmed playing 4a69fd61. |
| 03 | Astra | A1 A2 A5 A6 · tools and independent checks | Verified | [17 checks](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/checks.md) and [Boss comparisons](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/duels.md). Technical scope complete. Real devices, campaign feedback and independent seeds remain open. |
| 04 | Fable | F2 F3 F4 | Active | Art, world, combat, narrative, integration and pack build. |
| 05 | Astra | A3 A4 and isolated A2 A5 | Verified | [Phase 05 handover](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/HANDOVER_FABLE_PHASE_05.md) · Private source delivered. Joined screens and packs, real links, device pacing and human play remain separate. |
| 06 | Fable | F5 · multiplayer presentation and social play | Queued | Playable tables, faction interfaces and shared events using agreed state contracts |
| 07 | Astra | A3 A4 A5 A6 · integration, performance and reliability | Queued | Same-revision budget, compatibility, interruption and multiplayer results |
| 08 | Trusted players | Device and network evidence | Queued | Record evidence where available. Owner playtest moves after full implementation. |
| 09 | Fable | F2–F5 · feedback and creative polish | Queued | Addressed feedback linked to comparisons and documented deferrals |
| 10 | Astra | A6 · final candidate | Queued | Tested candidate, build hashes, rollback, open risks and explicit owner review. No automatic release. |

## Fable work

| ID | Roadmap IDs | Deliverable and checks |
| --- | --- | --- |
| F1 | P00 P02 P03 P04 P5A P06 H01 W02 | Review 16 regressions. Implement agreed D8 final-boss changes for the Regent, guards, Usurper King and Precentor, D9 Old Sumi rematch cap and D10 temporary flood picture. Record actual values and decision evidence. Keep D11 names pending. Measure late captions and objectives, verify collection beside the throne and fix or isolate R2 duplication after open War host death. Produce a consolidated Windows candidate before major expansion. |
| F2 | A01 P03 P00 | Preserve the masked modular Heir. Refine Ashen Blade through Exiled Noble with boss-earned Hollow Assassin details over six ranks. Check mature proportions, eyes, leather, weathered steel, restrained gold, armour, helmets, weapons, grip, anticipation, contact and recovery. Give NPCs regional clothing and enemies distinct silhouettes and tells. Compare gameplay distance and low-detail equivalents. |
| F3 | P05 P1A P04 | Improve roads, settlements, transitions, regional identity, landmarks, navigation, exploration, secrets, storytelling, entrances and arenas. Reuse assets for NPC routines and dynamic events. Verify consequences survive reloads. |
| F4 | P02 P03 P04 P5A I02 B00 | Tune the opening after player feedback. Differentiate weapons, melee impact, equipment choices, enemy behaviour and boss patterns. Add quest variety, branching consequences and exploration rewards. Reassess The Last Bonsai and The False Bell against existing work. Preserve default 10× XP. |
| F5 | S01 S02 S03 W01 W02 I01 | Agree state contracts with Astra first. Refine Lantern House interiors, seated poses, cameras, Hold’em and roulette, garlic stakes, chips and reactions. Improve Clan interfaces, banners, territories, the Scar Map and witnessed raid history. Verify readable and consistent local and remote states. |

## Astra work

| ID | Roadmap IDs | Deliverable and checks |
| --- | --- | --- |
| A1 | P01 P00 | Inventory existing tools first. Automate Windows packaging, build provenance, changed-system test selection, short regression reports, visual contact sheets, performance and memory summaries, save compatibility and quest/content integrity. Demonstrate repeatable runs. |
| A2 | P03 P02 P5A | Build repeatable combat comparisons across levels and fresh, average and optimised equipment. Measure fight duration, damage, healing, parries, dodges, difficulty spikes and outlier weapons. Test encounters before replaying a campaign. Preserve human judgement of enjoyment. |
| A3 | W01 W02 W03 | Build towards one persistent Heir. Keep local and hosted authority separate. Validate inventory, loadouts, combat, ownership, reconnects and durable receipts. Test clan creation, recruitment, claims, gathering, construction, forts, vaults, alliances, sieges, stolen cargo, recovery, retaliation, raid history and trade. Prove migration and recovery before retiring legacy War. Keep test gear and client-reported wealth out of shared sessions. |
| A4 | S01 S02 S03 | Verify full Hold’em rules, roulette probabilities, garlic payouts, seating and synchronisation. Exercise concurrent clients, held stakes, stale tabs, interrupted hands, duplicate payment prevention, host loss and recovery. Document private-card visibility and host trust. Garlic stays in-game. |
| A5 | P00 H01 P05 | Audit retained images, transitions, streaming, distant scenery and modular character costs. Measure caption waits, frame consistency and input response. Preserve memory budgets and reference images. Report simulated phone and physical-device tests separately. |
| A6 | P00 P06 P5A | Verify ancestry and integrated content, old saves, targeted regressions and combined checks on the final game revision. Confirm archive, isolated startup and rollback. Update this tracker, roadmap, handover and ledger after each material phase. |

## Reducing the six largest costs

The order reflects experience. Per-job costs have not been measured consistently.

| Cost | Lead and method | Evidence to keep |
| --- | --- | --- |
| T1 · 3D art | Fable selects representative designs first. Use reusable Blender scripts, materials, modular parts and procedural variation. Astra helps with tooling and performance. | Small matched contact sheets before large renders, accepted sources, rejected directions and reasons |
| T2 · Joining parallel work | One integration owner assigns paths. Helpers work on source. The lead reconciles scenes, manifests, references and generated packs centrally. | File ownership, merged SHA and integrated checks |
| T3 · Handover | Complete a whole phase before swapping. Read the latest return, active rows and changed evidence. Reuse unaffected results with their revision and scope. | One short change report, decisions and three next tasks |
| T4 · Test failures | Astra automates targeted checks and summaries. Retain full logs locally. Inspect failing sections, reproduce in isolation and preserve retries. Fable resolves visual and gameplay regressions. | Initial failures, reruns, timing conditions and final combined results |
| T5 · Balance | Fable owns feel and narrative. Astra uses seeded simulations and representative saves. Run the campaign at integration milestones. | Comparison table plus human feedback before another tuning pass |
| T6 · Multiplayer | Astra defines state, authority and failure handling. Fable builds the presentation. Prove deterministic transitions privately. | Receipts, before/after inventories, disconnect and replay results |

### Staffing and budget

Use one lead. Add two independent specialists when worthwhile, with a third for a separate bounded task. Prefer scripts for checks and summaries, then the least expensive capable model available for routine changes and documentation. Use Opus where available for specialist 3D or gameplay work. Avoid duplicate investigation. Give each helper an ID, context, owned and excluded files, expected outcome, test, scope limit and stopping condition. The lead owns shared integration and sign-off. Count helpers in the same budget.

| Discovery | Implementation | Integration | Testing and debugging | Packaging and verification | Handover |
| --- | --- | --- | --- | --- | --- |
| 5% | 50% | 15% | 15% | 10% | 5% |

Use actual remaining primary and weekly allowance. At 50% consumed have a working integrated revision, by 70% secure a playable checkpoint, at 85% protect delivery and at 95% preserve recovery notes. Package earlier when the window is short. Aim for a private Desktop build in each substantial window. Report a genuine blocker and recoverable revision if packaging fails. Label estimates and unknowns in the ledger.

## Updating the plan

- Fable reports phase and work IDs on its review branch. Astra records the verified incoming and outgoing tips on `lane/astra-join`. Fetch before editing and preserve concurrent work. Use the [handover template](ROADMAP_HANDOFF.md#shared-progress-report-in-either-direction).
- Update the phase row, current handover fields, next three actions, affected roadmap rows and ledger. Include the tested commit, published branch, incoming base, completed IDs, material changes, results and failures, build location and hashes, rollback, risks, owner decisions, next three tasks and estimated usage with savings opportunities.
- A checkpoint within a phase does not transfer ownership. Persist active work across windows and skip previously processed returns. At a phase boundary, record the next lead and full incoming base. Fable needs its own session. The Astra watcher cannot start Claude.
- Preserve controls, compatibility, older builds, pins, budgets and saves. Keep tests muted, hidden and isolated. No public hosting, real-profile testing, boosted gear in shared play, release or push to dev/main. Only the owner decides whether to release.
