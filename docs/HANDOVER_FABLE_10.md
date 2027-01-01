# Playtest 10 · First Blade to Fable 11

**Tested code** `b4f39a0300b954b7c5546fe405addf31dbab9814` on `lane/astra-playtest-10`. Start 11 from the **published docs tip containing this note**. Resolve it with `git rev-parse origin/lane/astra-playtest-10` and compare the full SHA to the 10 row on `origin/lane/astra-join:docs/ROADMAP.md`. Fetch both refs explicitly. No release, public hosting, dev or main merge.

## Play this before expanding the opening

Use Playtest.cmd in an extracted, writable folder. The game executable opened directly uses the normal profile. On a clean 10× Heir, take Maren's first errand, speak with the smith and alchemist, then return to Maren and accept The First Oath. Open **J → First Blade**. The optional ember route leaves Ballusbag along the north road and tracks an existing level 2 Field Thrall. Turn Back resumes the prior guide. So does the first encounter, even if a fast win leaves tutorial prompts for another fight. No new world spawn, gear, reward table or save key. There is no guarantee another wandering foe cannot intercept the player.

The 09 code base was `ce4ede74f6fa96f36290aae27fb3428cb86ddcc1`. The [verified 09 return](https://github.com/BAZZM/Ashgrave-web/blob/035c0460028bb42324536a193cd29806ddd0eb81/docs/PASSBACK_ASTRA_09.md) descends from `021e9413061b031bd44bd6dbe2b02d226d92756e`. The 09 report, decisions, Heir boundary, evidence and cost ledger are carried forward with this document. All checks below are software checks, no human sign-off. No live profiles, hosted opponents or listening tests.

## Evidence

| ID | State | Tested SHA | Evidence | Gap and next action | Token plan / use, estimated |
| --- | --- | --- | --- | --- | --- |
| W01 W02 W03 I01 | Windows private | ce4ede74 | Rebuilt 09 EXE and PCK matched Fable. Five war_windows.py cases passed, 34 clan, 9 raiders, 5 reconnect, 19 read-only preview, 15 Scar Map. Sealed restart and realm fixtures exited 0 without errors. | Preview host ended with scenario teardown. No public authority or competitive inventory. Keep story and War separate. | 8k / 9k |
| S03 | Partial | ce4ede74, b4f39a03 | 3 clients contested 40 holds, one winner each. All five focused cases printed PASS on 09. Old test incorrectly asserted four. Another run hit the 120 s timeout under load. Now check all five names. On 10 the lock race passed. The focused phase timed out at 120 s and 420 s under load. The tracked deadline is unchanged. Isolated rerun did not finish cleanly. Keep this open. | Trusted friends only. Host sees cards. | 6k / 6k |
| P1A P02 P04 H01 | Playable detour | b4f39a03 | Windows play_probe.py route --blade, 10× fresh. Activated, cancelled and resumed from J with simulated touch. Level 2 vs one level 2 Field Thrall, at 45.4 game seconds. Victory in 9.7 s, 30 to 72 garlic, level 4, The Ashgrave trail resumed by 58.8 s. Initial mouse injection did not emit touch. Cross-village guidance snagged, now uses the north road. First win tracked a second foe until duel_done restored the trail. Dummy renderer reports resources on probe shutdown only. | Robot needed two sidesteps around Maren and the hearth. No full human opening, defeat/reload or act continuity proof. | 15k / 19k |
| P00 P01 | Partial | b4f39a03 | Safe 844×390 @2, muted headless Chrome. Clean / after solo, Quarry 19.972 / 19.253 MB against 20, Tower 17.836 / 17.343 against 17. Optional land folder no longer aborts dumps. Safe drops unreferenced cached street outfits on tower entry. **Tower over limit.** | Check full budget on the joined build and investigate any variance. Leave limits intact. | 12k / 15k |
| P03 | Partial | b4f39a03 | Opt-in tick duel only. Lead uses smoothed RTT, a bounded windup and matched cooldown. The defence deadline uses monotonic time, with at least three ticks to read a late tell. Before 10 median +4 and +7. Two earlier 10 probes +4. Final two-client pvp-tick failed. 13 attacks sent with a landing tick, 13 defended on it; shown ticks 3,3,3,3,3,3,3,3,3,3,3,3,4; decided (ticks after the landing tick) 8,11,12,18,24,27,28,30,40,65,110,116. | Exercise real latency, mixed clients and low frame rates. No change to the default combat clock. | 12k / 17k |
| P00 | Windows checkpoint | b4f39a03 | Build 2701010252. build.py --check, --stripcheck and download budget passed. Core 2.71 MB. ZIP SHA-256 `0479c8ebfc86f61592da3e29fd4f13b71c7886c538afc9164671a5416c980945`. | Use the offline launcher. No visible launch, online launcher test or human screenshot inspection. | 9k / 11k |

09 Windows ZIP SHA-256 `4a89867b5953c131a767df921e3f7260e7ab52cf07a7b8f68582cba82a49dde0`. PCK `b5c22860de2e0a2a4d8721ea8978781d32531ff0fa3865d4117d551af167a02c`. Both Windows checkpoints used disposable empty and copied Build 30 fixture profiles with 360-frame offline boots, no live launch. Preserve both.

### Timing under load

The final 328 s run overlapped disk-heavy tests. Round trip reached 6650 ms. All 13 attacks got replies but median lateness was 28 ticks against 2. Isolated retry on identical code failed. 13 attacks sent with a landing tick, 13 defended on it; shown ticks 3,3,3,3,3,3,3,3,3,3,3,3,3; decided (ticks after the landing tick) 7,8,8,11,29,34,35,37,38,44,67,70. Leave P03 open. Do not use an isolated pass as evidence for competitive play.

### Phone investigation

Use BUDGET_DUMP=1. For isolated comparisons pass --soak=survey --survey-dump --survey-only=MODE to a Safe client. Modes in the table order are quarry-clean, quarry-duel, tower and duel. Wait for the phase row. The partial modes cannot substitute for a full budget pass. The first Quarry pair attracted an extra fight. Both diagnostic variants now defer that incidental attack, with all outfits still present. No changes to normal benchmark stops, timing or thresholds.

Before the cache change, Tower measured 16.72 / 17.04 MB in the two paths. On final code a clean 3 fps Tower sample hit the figure dressing timeout. Tower held 314 KiB in idle rig_visual._own meshes, 223 KiB in ink_ui._kept, 187 KiB in mj_figure._made and 66 KiB in mj_figure._packed. The clean Quarry held 229 KiB of ink geometry, 171 KiB of rig geometry and 173 KiB of ready outfits. Some objects can share buffers. This identifies retained references and variation. Causality remains open. Compare actual live mesh owners during dressing, then after settling. The post-duel Tower sample held 235 KiB of ink and 337 KiB of rig meshes. Keep the official reading and the settled number separate.

### Risks to carry

- 09 quick passed 22/23. Hold the changed enemy content pin, the new Lantern size cap and any permanent road encounter for owner review. The 10 detour is voluntary. Before release, version the engine loader and audio worklets together. East gzip remains very close to its cap.
- Keep 10× XP, existing saves, six modular masked ranks, controls, ordinary encounter rewards, pins and caps. Trusted-peer tables still expose private cards to the host. Use a matching version. Never send local wealth to shared play.
- Use the owner's fresh-save impressions as soon as received. Aim for a first campaign traversal by 12, repeat at 15. 16 is an owner review candidate only.

## Fable 11 assignment

1. Reproduce remaining P00/P03 failures first. Verify 10 before taking visual work. Trace occupancy across the meadow duel and Tower entry on the Safe tier. Check the 3-tick floor and actual result stamps under relay jitter. Keep failures in the ledger.
2. Lead the 11 environment pass. Give Ballusbag's north exit and the Pale Acres a readable boundary. Check obstacles, street silhouettes, camera, marker and first-fight legibility at walking distance. Compare ordinary-input runs with and without First Blade. Avoid new forced enemies. Prioritise the owner's notes.
3. Prepare a continuous, unboosted campaign fixture for 12. Test the first defeat, recovery and next objective. Verify the Windows package and joined checks. Preserve any unresolved blockers.

Fable owns integration. Use bounded, non-overlapping Opus tasks when available, one for the street approach and art, one for Safe memory, one for combat timing. Keep shared manifests and final pack rebuild with one owner. Follow the tracker for cost caps. Run hidden tests only with Godot `--headless --audio-driver Dummy`, fresh profiles, offline/private loopback, muted headless Chromium and background Blender without audio. Do not open launchers or a visible window.

Push a separate review branch. After testing, place `docs/PASSBACK_ASTRA_11.md` in a docs-only commit. Start it with the following four lines, replacing each placeholder. Include tested evidence, failed attempts, costs and three next actions. Verify both commits on the remote and leave the branch accessible.

```
ASTRA RETURN READY 11
Base <full published Astra 10 docs tip from the register>
Return branch <your review branch without origin/>
Return commit <full tested code SHA>
```

The existing watcher checks the marker, ancestry and usage before 12. It cannot start a Claude session.
