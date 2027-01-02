# Owner's joint plan (2 January 2027)
These are the owner's own words, copied from the project chat (10:26 UTC), and are the newest word on how to work.
The owner's later amendments of the same day are at the end of this file, below the plan.

# PROJECT ASHGRAVE
## Joint implementation and token-efficiency plan

**Objective**

Develop Ashgrave into a polished, distinctive RPG with a persistent multiplayer faction world while maximising meaningful progress per usage window.

Fable owns approximately 75% of development workload. Astra owns approximately 25%, concentrating on specialist engineering and verification. These are planning targets and can change with available usage.

## 1. Division of responsibilities

| Workstream | Lead | Supporting role |
|---|---|---|
| T1 — Characters and 3D art | Fable | Astra develops procedural tools and performance checks |
| T2 — Integration and packaging | Fable | Astra automates builds and conflict detection |
| T3 — Handover management | Shared | Astra maintains automated tracking |
| T4 — Testing and debugging | Astra | Fable resolves gameplay and visual regressions |
| T5 — Combat and progression | Fable | Astra develops simulations and telemetry |
| T6 — Multiplayer and Clan War | Astra | Fable develops environments, interfaces and player experience |
| Quests, dialogue and storytelling | Fable | Astra verifies progression and save integrity |
| Performance and memory | Astra | Fable optimises assets |
| Final release approval | Owner | Both provide evidence |

---

# 2. Fable implementation programme

## F1 — Complete Build 33

**Priority — Immediate**

- Review Playtest 16 and resolve outstanding regressions.
- Implement the approved final boss balance changes.
- Cap Old Sumi's rematches.
- Retain the existing flood ending artwork temporarily.
- Resolve delayed messages and objective visibility.
- Verify Precentor loot collection around the throne.
- Address the legacy War duplication issue or safely isolate the affected functionality.
- Leave personal credit names pending owner input.
- Produce a consolidated Windows release candidate.

Complete this phase before undertaking another major feature expansion.

## F2 — Character and visual identity

**Priority — High**

Continue refining the existing modular character system.

### The Heir

- Ashen Blade starting appearance.
- Exiled Noble progression.
- Hollow Assassin elements earned through boss achievements.
- Six clearly distinguishable progression ranks.
- Mature proportions and prominent eyes above the mask.
- Weathered leather, restrained gold and worn steel.
- Equipment-driven changes to armour, helmets and weapons.
- Improved weapon grip, stance, impact and recovery.

### NPCs, enemies and bosses

- Distinct regional clothing.
- Recognisable silhouettes at gameplay distance.
- Individual boss identities and readable attack tells.
- Improved idle, movement and combat animations.
- Consistent lower-detail equivalents.

### Token-saving approach

Use Blender scripts, reusable modular components, shared materials and procedural variations.

Approve a small representative selection before expanding an entire character family.

Produce comparison contact sheets instead of sending individual full-resolution renders through repeated review rounds.

## F3 — World, atmosphere and exploration

- Establish distinct regional identities.
- Improve roads, settlements and environmental transitions.
- Add environmental storytelling and discoverable secrets.
- Improve dungeon entrances and boss arenas.
- Add meaningful landmarks and navigation cues.
- Expand NPC routines and regional encounters.
- Develop dynamic world events with persistent consequences.

Prioritise improvements that reuse existing systems and assets.

## F4 — Combat, progression and narrative

- Refine early-game difficulty following owner feedback.
- Improve melee impact and weapon-specific identities.
- Strengthen enemy behaviour and boss patterns.
- Expand meaningful equipment choices.
- Improve quest variety and branching consequences.
- Develop rewarding exploration and optional encounters.
- Preserve default 10× XP unless the owner approves a change.

Develop the existing experimental concepts where they remain valuable, including The Last Bonsai and The False Bell.

## F5 — Social and multiplayer presentation

- Improve Lantern House interiors and atmosphere.
- Refine seated character poses and camera framing.
- Improve poker and roulette presentation.
- Add readable garlic stakes, chip movement and reactions.
- Develop Clan interfaces, faction banners and territorial identity.
- Improve The Scar Map and witnessed raid history.

Coordinate with Astra on multiplayer contracts before implementing dependent interfaces.

---

# 3. Astra implementation programme

## A1 — Automated development infrastructure

**Priority — Highest leverage**

Build reusable systems that reduce future development costs for both agents.

- Automated Windows build and packaging pipeline.
- Automated regression summaries.
- Screenshot comparison and contact-sheet generation.
- Performance and memory reporting.
- Save compatibility checks.
- Quest and content integrity validation.
- Build provenance and commit verification.
- Automatic identification of changed systems and affected tests.

The intended result is that future development sessions spend less time rediscovering project state and reading repetitive logs.

## A2 — Combat mathematics and balancing

- Develop repeatable combat simulations.
- Measure time to defeat enemies and bosses.
- Compare weapon effectiveness.
- Measure damage, healing, parry and dodge effectiveness.
- Identify excessive difficulty spikes.
- Analyse progression at multiple character levels.
- Compare fresh, average and optimised equipment configurations.
- Detect ineffective or disproportionately powerful equipment.

Use automated simulations to narrow balance decisions before expensive campaign replays.

Preserve human playtesting as the final measure of enjoyment.

## A3 — Multiplayer architecture and Clan War

**Primary specialist responsibility**

Continue consolidating War into a persistent faction experience inspired by the principles of Minecraft faction servers.

### Foundation

- One persistent Heir identity.
- Separate trusted multiplayer authority from local story saves.
- Authoritative inventory and progression.
- Durable transactions and recovery.
- Reconnection and host-disconnection handling.
- Protection against duplicated resources and boosted test equipment.

### Faction gameplay

- Clan creation and recruitment.
- Territory claiming.
- Resource gathering.
- Fortification and construction.
- Clan vaults.
- Diplomacy and alliances.
- Raiding and siege mechanics.
- Stolen cargo and recovery.
- Retaliation and persistent raid history.
- Faction economy and trading.

### Competitive integrity

- Server-validated actions.
- Reliable combat agreement.
- Durable ownership records.
- Repeatable interruption and recovery testing.
- Migration away from the separate legacy War mode once replacement features are proven.

Keep public hosting disabled until explicitly approved.

## A4 — Lantern House engineering

- Complete Texas Hold'em rules and settlement verification.
- Verify roulette probability and payouts.
- Maintain garlic as the in-game stake.
- Implement reliable multiplayer seating and synchronisation.
- Handle interrupted rounds and stale clients.
- Prevent duplicate payments.
- Verify recoverable held stakes.
- Document private-card and host-trust limitations.
- Test multiple simultaneous players.

Keep the economy entirely within the game.

## A5 — Performance and technical optimisation

- Audit retained images and scene memory.
- Improve asset streaming and loading behaviour.
- Optimise distant scenery and modular character resources.
- Resolve persistent HUD and message timing issues.
- Improve frame consistency and input responsiveness.
- Maintain existing performance budgets.

Never increase memory limits or replace reference images merely to obtain passing tests.

## A6 — Independent release verification

At the end of each substantial Fable development phase:

- Verify the complete incoming commit history.
- Identify missing or overwritten functionality.
- Check compatibility with previous saves.
- Run targeted regression tests.
- Run integrated checks on the final candidate.
- Produce an isolated playable Windows build.
- Update the shared roadmap and evidence register.

---

# 4. Development sequence

| Phase | Lead | Deliverable |
|---|---|---|
| 1 | Fable | Consolidated Build 33 candidate |
| 2 | Owner | Approximately one hour of fresh-save playtesting |
| 3 | Astra | Automation, technical fixes and independent verification |
| 4 | Fable | Major character, world, combat and narrative expansion |
| 5 | Astra | Persistent multiplayer, Clan War and economy architecture |
| 6 | Fable | Multiplayer environments, social experiences and visual polish |
| 7 | Astra | Integration, performance, reliability and multiplayer verification |
| 8 | Owner and trusted players | Real-world multiplayer and campaign testing |
| 9 | Fable | Final creative improvements and feedback resolution |
| 10 | Astra | Final release candidate and evidence |

Each phase can span multiple usage windows. Internal playable checkpoints do not require changing development leads.

---

# 5. Token-efficiency rules

## T1 — Reduce repeated visual work

- Establish the visual direction before mass production.
- Reuse the existing modular character system.
- Generate variations programmatically.
- Use background Blender rendering.
- Review small comparison sheets first.
- Reserve detailed visual inspection for shortlisted designs.
- Preserve successful experiments and record why rejected ones failed.

## T2 — Reduce integration costs

- Assign one integration owner per phase.
- Keep parallel work in separate source files wherever possible.
- Subagents must avoid editing shared generated game packs.
- Rebuild shared assets centrally.
- Maintain a register of files owned by each contributor.
- Rebuild and verify the integrated revision before delivery.

## T3 — Reduce handover costs

- Complete substantial development phases before swapping agents.
- Maintain one authoritative roadmap.
- Provide incremental handover notes.
- Read changed files and relevant evidence first.
- Avoid rereading the entire project history.
- Reuse valid test evidence when the affected code is unchanged.
- Keep a clear list of outstanding decisions.

## T4 — Reduce testing costs

- Run relevant tests first.
- Automatically summarise failures.
- Retain complete logs locally.
- Read detailed logs only when investigating a failure.
- Distinguish genuine regressions from intermittent test problems.
- Preserve failed attempts alongside successful reruns.
- Run comprehensive verification at integration milestones.

## T5 — Reduce balancing costs

- Use deterministic combat simulations.
- Retain representative save fixtures.
- Test individual encounters before replaying the campaign.
- Collect owner feedback before repeated tuning.
- Run continuous fresh-save campaigns at major milestones.

## T6 — Reduce multiplayer complexity

- Agree on shared data structures before parallel implementation.
- Separate visual presentation from authoritative game state.
- Build deterministic rules independently.
- Test interruption, recovery and replay automatically.
- Establish private multiplayer reliability before expanding features.

---

# 6. Subagent orchestration

Use subagents only when their work can proceed independently.

| Role | Preferred allocation |
|---|---|
| Architecture and major creative decisions | Fable |
| Detailed 3D and gameplay implementation | Opus, where available |
| Routine code changes and documentation | Smaller capable models |
| Automated checks and log summaries | Scripts first, smaller models second |
| Deterministic systems and complex debugging | Astra |
| Integration and final acceptance | Current phase lead |

### Recommended concurrency

- **One lead** responsible for shared systems and integration.
- **Two specialist helpers** for significant independent work.
- **One additional helper** when a genuinely separate task justifies it.

Avoid spawning multiple agents to investigate the same problem.

Every helper receives a narrow assignment containing:

- Task ID.
- Relevant files.
- Expected outcome.
- Files they may modify.
- Required tests.
- Maximum useful scope.

The lead retains responsibility for cross-system decisions and final verification.

---

# 7. Usage-window management

Target the following allocation for each development window.

| Activity | Usage allocation |
|---|---:|
| Discovery and planning | 5% |
| Implementation | 50% |
| Integration | 15% |
| Testing and debugging | 15% |
| Packaging and verification | 10% |
| Handover and documentation | 5% |

### Checkpoint policy

- At 50% usage consumed, establish a working integrated revision.
- At 70%, secure a playable checkpoint.
- At 85%, protect packaging, testing and documentation capacity.
- At 95%, preserve remaining work and prepare recovery notes.

Adjust these targets according to actual usage availability.

Every substantial development window should leave a playable Desktop build wherever technically possible.

---

# 8. Shared GitHub tracking

Maintain the existing shared tracking branch.

- `docs/ROADMAP.md`
- `docs/ROADMAP_HANDOFF.md`
- `docs/LEDGER.md`
- `docs/DECISIONS.md`
- Relevant playtest evidence and handover documents.

Each handover must identify:

1. Exact tested commit.
2. Published review branch.
3. Incoming base commit.
4. Completed task IDs.
5. Material changes.
6. Test results and outstanding failures.
7. Playable build location.
8. Remaining risks.
9. Decisions requiring the owner.
10. Next three highest-value tasks.
11. Estimated usage and opportunities to reduce future cost.

The receiving agent verifies the handover before continuing.

---

# 9. Standing development requirements

- Preserve the modular masked Heir.
- Preserve existing saves, controls and progression.
- Preserve default 10× XP.
- Preserve previous playable checkpoints.
- Keep all automated testing silent and in the background.
- Never interrupt the owner's screen or audio.
- Keep test profiles separate from genuine player profiles.
- Never introduce boosted test equipment into shared progression.
- Never deploy publicly without explicit owner approval.

## Definition of success

Judge each development phase by the quality of its playable result, the problems it resolves and the amount of future work it eliminates.

Prioritise meaningful player-facing improvements, reusable engineering and verified stability.

---

## The owner's amendments (2 January 2027), quoted exactly

- 10:27 UTC: "the only difference is dont over use fable use opus for whatever you think is neccessary and dont worry about the amount of subagents unless it explicitly takes away from the task output"
- 10:27 UTC: "that decision is made by fable"
- 10:44 UTC: "dont repeat checks"

**The lead's reading (not the owner's words):** the plan's "Recommended concurrency" limit (one lead, two helpers, one more) no longer applies; the lead (Fable) decides how many subagents and which model; checks with a recorded result on unchanged code are not rerun.
