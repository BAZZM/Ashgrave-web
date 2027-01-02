# Roadmap notes on the owner's joint plan (2 January 2027)

Compares [OWNER_PLAN.md](OWNER_PLAN.md) with `docs/ROADMAP.md` and `docs/ROADMAP_HANDOFF.md` as read from `origin/lane/astra-join` on 2 Jan 2027. Neither file was edited. The mapping and the "kept" list are the writer's reading, not the owner's words.

## 1. Plan items against roadmap IDs

| Plan item | Roadmap IDs (main first) |
|---|---|
| F1 Complete Build 33 | P06 (Build 33 candidate), P00, P03, P04, H01 (messages, objectives), W01 (legacy War duplication). Old Sumi's cap and the flood art have no ID. |
| F2 Character and visual identity | A01 (modular characters and animation), I08 |
| F3 World, atmosphere, exploration | P05 (world and regional identity) |
| F4 Combat, progression, narrative | P03, P02, P04, P1A (early difficulty), I02 Last Bonsai, B00 False Bell, I03–I10 where still valuable |
| F5 Social and multiplayer presentation | S01 Lantern House, S02 (presentation), W02 (interfaces, banners), I01 Scar Map |
| A1 Automated development infrastructure | P01 (tooling and development cost), P00 (save and content checks) |
| A2 Combat mathematics and balancing | P03, P02 |
| A3 Multiplayer and Clan War | W01, W02, W03, I01 |
| A4 Lantern House engineering | S02, S03 (garlic settlement), S01 (seating, sync) |
| A5 Performance and optimisation | P00, H01 (HUD and message timing) |
| A6 Independent release verification | P5A (campaign verification), P06 |

## 2. Conflicts

The plan and the owner's later amendments are newer, so they should win in each row.

| # | Old doc says (section) | Plan says | Should win |
|---|---|---|---|
| 1 | "The lead alternates by handover." 08 Astra, 09 Fable, 10 Astra … 16 Astra (ROADMAP, "Proposed checkpoint order") | "Complete substantial development phases before swapping agents"; "Internal playable checkpoints do not require changing development leads"; ten phases (§4) | Plan. Replace the numbered order with the ten phases; keep the old register as history. |
| 2 | "Next handover · Fable 15 → Astra 16"; 15 is "Campaign, visual review and integrated verification" (ROADMAP, top and register). "Keep the watcher waiting for exactly the following odd number" (HANDOFF, "Astra integration and next assignment") | Phase 1 is "Consolidated Build 33 candidate" (Fable), phase 2 the owner's playtest, phase 3 Astra | Plan. Open point: which number phase 1's return carries (15 is the one assigned). |
| 3 | "P5A P06 … 16 Astra … Final polish and Build 33 release candidate" (ROADMAP, "Proposed checkpoint order") | Build 33 is consolidated in phase 1 (F1); the final release candidate is phase 10 | Plan. |
| 4 | No share is stated; leads alternate, one window each (ROADMAP) | "Fable owns approximately 75% of development workload. Astra owns approximately 25%" (Objective) | Plan. |
| 5 | Testing, multiplayer and performance fall to whoever leads the checkpoint: "09 Fable … performance and faction architecture", "15 Fable … optimisation" (ROADMAP); "Fable … Own P00 memory, schema and authority decisions" (HANDOFF, "Archived Playtest 09 owners") | Astra leads testing and debugging (T4), multiplayer and Clan War (T6), and performance and memory (§1) | Plan. |
| 6 | "roughly 10% for discovery, 45% independent implementation, 20% integration and polish, and protect the last 25% for regression, packaging, evidence and handover" (HANDOFF, "Each usage window", 3) | Discovery 5%, implementation 50%, integration 15%, testing 15%, packaging 10%, handover 5%; checkpoints at 50/70/85/95% (§7) | Plan. |
| 7 | "Astra can use up to three helpers. Fable can use up to four" (HANDOFF, "Each usage window", 4) | One lead, two helpers, one more (§6). Amended: "dont worry about the amount of subagents unless it explicitly takes away from the task output" | Amendment. The lead (Fable) decides number and model; neither cap applies to Fable. The amendment does not mention Astra's own windows. |
| 8 | "Repeat both memory tiers, quick, ring and frame timing…" (ROADMAP, "Start here", 3); "Repeat both tiers" (row P00) | "Reuse valid test evidence when the affected code is unchanged"; amendment: "dont repeat checks" | Plan and amendment. A recorded result on unchanged code is not rerun; changed code is still checked. |
| 9 | "Fable 5.2 uses High for planning and sign-off…" (HANDOFF, "Archived Playtest 09 owners", archived) | "dont over use fable use opus for whatever you think is neccessary"; "that decision is made by fable" | Amendment. |

## 3. Handover: are the two forms compatible?

Yes. Keep `docs/PASSBACK_ASTRA_NN.md` beginning with the **exact four marker lines** (the watcher needs them), then the progress table, then cover the plan's eleven points below.

| Plan §8 point | Where it already is |
|---|---|
| 1 Exact tested commit | Marker line `Return commit` |
| 2 Published review branch | Marker line `Return branch` |
| 3 Incoming base commit | Marker line `Base` |
| 4 Completed task IDs | Progress table, `ID` and `State` |
| 5 Material changes | Not a named field: add |
| 6 Test results and failures | Table, `Evidence or exact check` and `Gap` |
| 7 Playable build location | "artifact locations, ZIP and PCK hashes" |
| 8 Remaining risks | Partly (gaps, rollback): add a short list |
| 9 Decisions requiring the owner | Not in the old form: add |
| 10 Next three tasks | "three ranked next actions" |
| 11 Usage and ways to cut cost | Table, `Token plan / use`; add the cost-cutting note |

## 4. In the old docs, not mentioned by the plan (kept, not dropped)

1. The four marker lines, the watcher's usage gates, and no PR comment as a trigger.
2. Tracking ref `origin/lane/astra-join`, kept apart from game history; fetch first, never force-push; Astra maintains the register.
3. The return must descend from the requested base, with only doc differences after the tested commit.
4. `HANDOVER_FABLE_NN.md` / `PASSBACK_ASTRA_NN.md` names and the state words Queued, Active, Partial, Blocked, Verified.
5. Labelling observed play, input replay, robot tests, inspection and unverified areas separately.
6. Closing a row only against its own evidence; leaving the 08 estimates intact.
7. Ranking tasks by player impact × reach × confidence ÷ effort; broken saves and crashes first.
8. The ledger's plan-against-actual review every five jobs (LEDGER.md).
9. Test hygiene details: `--headless --audio-driver Dummy`, temporary profiles, private loopback, muted headless browsers, background Blender.
10. Review branches only: no dev or main push, no public server or release; no change to limits or pins just to pass.
11. The rows' acceptance tests, and experiments I01–I10.

## 5. Where things stand (2 January 2027)

| Item | State |
|---|---|
| Phase 1: Fable, consolidated Build 33 candidate (F1) | In progress on `claude/project-thread-o3vnvk` |
| Phase 2: owner's playtest | Next |
| Phase 3: Astra | First task after the playtest is A1, automated development infrastructure |
