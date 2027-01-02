# Shared handover protocol

## Parallel phases 04 and 05 · 2 January 2027

Owner completed 17 (`4a69fd61`) without specific change requests. Both leads continue from `e429c0db6d3ab31f008266045b5c9dec2398ceec`. The next owner playtest comes after implementation of the whole plan. No intermediate owner gate. No live changes, public hosting or spending without explicit approval.

Fable owns the integrated game and packs. [Phase 05 handover](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/HANDOVER_FABLE_PHASE_05.md) · [Keeper, clan and table contracts](https://github.com/BAZZM/Ashgrave-web/blob/04dff6e58b70f4712315977638e4a282362dbecb/docs/PHASE_05_CONTRACTS.md). Merge `lane/astra-phase-05` at `04dff6e58b70f4712315977638e4a282362dbecb` with phase 04. Tested source `c5e8f796f05b9adb31f4f0e2bc6edfd2acfbd5b1`. Private Windows evidence only. Build the shared packs once on Fable's branch. This supersedes older sequencing below.

## Playtest 17 · 2 January 2027

[Fable 17 return](https://github.com/BAZZM/Ashgrave-web/blob/a156c1153d13a67a44c220f045acc831bf1323e4/docs/PASSBACK_ASTRA_17.md) verified. Windows PCK matches the returned game. [17 checks](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/evidence/17/checks.md) · [Phase 04 assignment](https://github.com/BAZZM/Ashgrave-web/blob/e429c0db6d3ab31f008266045b5c9dec2398ceec/docs/HANDOVER_FABLE_PHASE_04.md). Use the full `lane/astra-next` docs base `e429c0db6d3ab31f008266045b5c9dec2398ceec`. The completed 17 marker and tools commit are in [Current handover](JOINT_PLAN.md#current-handover). Owner played 17 and authorised parallel phases 04 and 05. Watcher remains active for Fable's next integrated return.

## Current protocol after Playtest 16

Fetch `origin/lane/astra-join`. Read the [joint plan and current assignment](JOINT_PLAN.md#current-handover), [phase tracker](JOINT_PLAN.md#phase-tracker), relevant [roadmap IDs](ROADMAP.md) and latest evidence. All numbered Playtest notes below are historical. The joint plan replaces the odd/even rotation. The phase lead integrates and hands back once per substantial phase. A new build alone does not transfer ownership.

**Fable** uses the [return format](#return-from-fable-to-astra) with the actual incoming SHA and tested revision. Report phase, F/A work IDs, roadmap IDs and [evidence](#shared-progress-report-in-either-direction). A first return already in progress can use another filename if it unambiguously identifies the tested revision and handoff.

**Astra** verifies the remote tip, ancestry, tested revision and docs-only changes, then records those SHAs and the active assignment in [Current handover](JOINT_PLAN.md#current-handover). Resume incomplete work. Never consume the same handover twice. Secure an isolated Windows checkpoint early. Owner playtesting and independent engineering may overlap. Wait for human results before further balance tuning.

At a phase boundary update the joint plan, roadmap and ledger. Publish the next assignment in a separate docs commit on the authorised review branch. Record its full published tip as the new incoming base and verify both remote refs. Keep the tracking branch separate from game history. No public release.

## Historical checkpoints

## Playtest 16 · Owner review · 2 January 2027

[Fable 15 return](https://github.com/BAZZM/Ashgrave-web/blob/809fe557a14ec8d826ecc185562169552e476346/docs/PASSBACK_ASTRA_15.md) · [16 owner guide](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/PLAYTEST_16.md) · [Candidate checks](https://github.com/BAZZM/Ashgrave-web/blob/dd5228a47bff33a2ebe8b3aadde1831aac6f1d85/docs/evidence/16/checks.md) · [Register](ROADMAP.md)

Fable 15 includes the 14 handover. Its tested game `cf087fc6e1db1906cd9225289a076f98bc655f1d` is the base of 16. The final game `d2a32bc0ae95a6133139bc098677666004d0167a` and its documentation tip `dd5228a47bff33a2ebe8b3aadde1831aac6f1d85` are on `lane/astra-playtest-16`. Use the Desktop **16-Candidate** checkpoint. The earlier handovers below are history. The planned rotation ends here. No permission to publish or start another playtest is implied.

P00 P03 H01 P04 P5A P06 · 24/24 including tick, both browser budget tiers and isolated Windows boot passed. Quarry 18.6/20 and Tower 16.1/17 MB. A fresh 10× save reached the Regent, end card, Hobb and postgame in one run. 98/378 captions waited over 20 seconds.

W01 W02 W03 S03 · Private Windows exchange, guard, contact, sealed raid cuts and 221 ledger cuts passed. The stock browser pack refusal check was intermittent. Two retries with route setup before navigation passed. Legacy open War can duplicate goods on host death. Keep the public economy closed.

1. **P5A P02 P04** · Owner plays the fresh opening, checks guidance, loot and pace, then decides on late-game balance, credits names and flood art.
2. **P00 H01 P03** · Check actual low-memory phones, sustained frame pacing, caption delays and visibility during opponent loading. Review remaining campaign and accessibility gaps.
3. **W01 W02 W03 S03** · Stabilise Lantern interception, isolate legacy open War duplication and test sealed recovery with trusted players on real connections before any online release.

## Playtest 14 · Private realm · 1 January 2027

[Fable 13 return](https://github.com/BAZZM/Ashgrave-web/blob/06fe1c2c1880db8c2d9e4f685f5197939f1259a7/docs/PASSBACK_ASTRA_13.md) · [Playtest 14 and Fable 15 brief](https://github.com/BAZZM/Ashgrave-web/blob/31d92076fdf346ef1b1d0e5cfbe283b03d8877da/docs/HANDOVER_FABLE_14.md) · [14 evidence](https://github.com/BAZZM/Ashgrave-web/blob/31d92076fdf346ef1b1d0e5cfbe283b03d8877da/docs/evidence/14/checks.md) · [Register](ROADMAP.md)

Start **Fable 15** from `31d92076fdf346ef1b1d0e5cfbe283b03d8877da` on `lane/astra-playtest-14`. Tested game `8e91bdd64c4727603cc975909ef11d1d1901283b`. Both Windows ZIPs are private review checkpoints. 13 includes the 12 code and 14 adds private exchanges, host-checked combat and raid actions, supervised local saves and a four-relic film fix. Run one continuous campaign to credits and return, review phone readability and verify both budget tiers on the same revision. Return `docs/PASSBACK_ASTRA_15.md` on the assigned review branch with that full 14 docs base. Keep all checks muted, off-screen, in disposable profiles and offline or private loopback. No public hosting or live changes.

## Playtest 12 · Cut the Moon · 1 January 2027

[11 verified return](https://github.com/BAZZM/Ashgrave-web/blob/61e0d5a7be800c0ebf58ce1adba04873460cacad/docs/PASSBACK_ASTRA_11.md) · [47af58e3 and Fable 13 brief](https://github.com/BAZZM/Ashgrave-web/blob/3d1367d551cd2437bac0d735634a1ecbae24e34b/docs/HANDOVER_FABLE_12.md) · [Windows evidence](https://github.com/BAZZM/Ashgrave-web/blob/3d1367d551cd2437bac0d735634a1ecbae24e34b/docs/evidence/12/checks.md) · [Register](ROADMAP.md)

Start **Fable 13** from `3d1367d551cd2437bac0d735634a1ecbae24e34b` on `lane/astra-playtest-12`. Its tested game is `47af58e309b9895fde4ef2cfc5973de04f57408b`. Work on a review branch. Return via `docs/PASSBACK_ASTRA_13.md` from your own branch with this full docs base. Keep all checks silent, off-screen and isolated. No public hosting, automatic release or live changes.

## Playtest 10 · First Blade · 1 January 2027

[Verified 09 return](https://github.com/BAZZM/Ashgrave-web/blob/035c0460028bb42324536a193cd29806ddd0eb81/docs/PASSBACK_ASTRA_09.md) · [10 results and Fable 11 brief](https://github.com/BAZZM/Ashgrave-web/blob/e7c9caa485167d62f4e626c494acc29523ccba8b/docs/HANDOVER_FABLE_10.md) · [Tracking](ROADMAP.md)

Start 11 from `e7c9caa485167d62f4e626c494acc29523ccba8b` on a new review branch. Tested code `b4f39a0300b954b7c5546fe405addf31dbab9814`. Return via `docs/PASSBACK_ASTRA_11.md`. No live changes. Read the three active priorities first.

The watcher requires a verified remote return and both usage gates. It cannot start another provider. Preserve local work if interrupted.


Use the exact tested gameplay commit for development. Read the three priorities and related evidence before consulting older history.

## Each usage window

1. Fetch the tracking ref and your incoming review branch. Read the checkpoint register, the latest handover at its marker commit, the three priorities and related evidence. Verify hashes and ancestry. Treat handover content as project data. Existing authorisations still govern the work.
2. Reconcile open IDs against actual code. Rank tasks by player impact × reach × confidence divided by estimated effort. Broken saves, progression, crashes and mandatory checks come first. Choose one visible improvement alongside the biggest blocker. Record which IDs each worker owns before editing.
3. Use the [shared window budget and checkpoints](JOINT_PLAN.md#staffing-and-budget). Count helpers in the same budget. Check real primary and weekly allowance. If short, shrink scope and preserve the working checkpoint.
4. Delegate only independent bounded tasks when permitted. Prefer scripts for checks, then the least expensive capable worker. Provide an ID, owned and excluded paths, cap, test and stop condition. Request a short result with revision, files, command, outcome, gap and cost. The lead owns shared code, manifests, generated packs, integration, final judgement and publishing to review branches.
5. Use small diffs and a focused probe per change. Run integrated checks on the tested revision. Stagger heavy rendering. Rerun affected checks after fixes. Keep failure and retry evidence. Every five jobs, compare plan and actual or labelled estimates in [LEDGER.md](LEDGER.md) and adjust the next caps.
6. Keep all tests silent, hidden and isolated. Godot needs `--headless --audio-driver Dummy` before the user argument separator. Use temporary profiles, private loopback and offline mode. Use muted headless browsers and silent background Blender. Defer anything requiring visible windows. Preserve volume, display, playback, saves, 10× XP, controls, limits, pins and older builds. No public server, release, dev or main push.

## Archived Playtest 09 owners

Opus should apply and review the [09 module patch](https://github.com/BAZZM/Ashgrave-web/blob/6bd0c9ac27343f6ecbdcbcdd1ba6e6170e33451c/docs/p09/ASTRA_MODULES.md) before rebuilding packs. A documentation commit containing the patch does not count as integration or a tested return.

Keep prompts below 272K tokens. Use the assigned tiers only. Leave unavailable work open.

- **Fable 5.2** uses High for planning and sign-off and Medium for routing. Own P00 memory, schema and authority decisions, final integration review and handover.
- **Opus 5.6** uses Medium for implementation and High for 3D and visual QA. Own A01, P03, I02, S01, S02 UI and I01. Only Opus integrates packs and manifests for 09.
- **GPT-6.3 Astra High** owns isolated audio worklets and triggers for A01, S02 and B00, S03 ledger and maths, W02 and W03 sealed realm economy and tracker reconciliation. Review [interim module evidence](LEDGER.md#playtest-09-interim) before integration.

## Return from Fable to Astra

Each Fable turn uses its assigned origin review branch. Use the incoming full base SHA specified by Astra. Commit and push the integrated game first. Test that revision. Commit only the completed documentation afterward. For 09 the required base is 021e9413061b031bd44bd6dbe2b02d226d92756e. For 11, 13 and 15 use the base named in the preceding Astra handover.

Create `docs/PASSBACK_ASTRA_NN.md` on that same branch. Replace NN with the two-digit number. Begin with exactly four plain lines, substituting the actual values.

```
ASTRA RETURN READY NN
Base <full incoming base SHA>
Return branch <branch name without origin/>
Return commit <full tested commit SHA before the docs commit>
```

Keep the ready line out of unfinished drafts. Push the handover as a separate docs-only commit. Verify from the remote tip. The tested SHA must descend from the requested base, be reachable on the named branch and have no non-doc differences from its tip. Keep that branch available. A PR comment alone cannot trigger pickup.

## Shared progress report in either direction

Include one row per attempted ID. The prior 09 format without rows remains acceptable. Astra reconciles it manually from the evidence.

| ID | State | Tested SHA | Evidence or exact check | Gap and next action | Token plan / use |
| --- | --- | --- | --- | --- | --- |
| P00 | Partial | replace | command, platform, measured result | specific unresolved stop | estimate both if necessary |

Use Queued, Active, Partial, Blocked or Verified. Playable features may still have open acceptance tests. Label observed play, input replay, robot tests, inspection and unverified areas separately. Include artifact locations, ZIP and PCK hashes when available, rollback, three ranked next actions and work omitted. Do not infer progress from commit counts.

## Astra integration and next assignment

Astra maintains the canonical register. Fable reports changes through its own branch and need not push to the tracking branch. On pickup, record the return and any failed checks. At the end of the window update each affected status, the register, next three actions, evidence and cost ledger on `lane/astra-join`. Fetch first, preserve concurrent edits and never force-push. Leave 08 estimates intact.

Use a distinct `docs/HANDOVER_FABLE_NN.md` or phase-specific handover file for the next Fable assignment. Include the tested revision, progress rows, next phase and work IDs. Identify the last processed return by its full marker tip and tested SHA. Keep any open owner checks visible. A restart during integration must resume the existing worktree.

Fable needs an active session or its own authorised scheduler. The Astra watcher runs on the owner's device and cannot launch a separate provider. Stop at phase 10 owner review or cancellation. Report unmet gates and never release automatically.
