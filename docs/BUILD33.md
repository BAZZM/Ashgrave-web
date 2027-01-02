# Build 33 • journey checks

**Current assignment** · [Joint implementation plan](JOINT_PLAN.md) · [Phase tracker](JOINT_PLAN.md#phase-tracker) · [Current handover protocol](ROADMAP_HANDOFF.md#current-protocol-after-playtest-16). The checkpoint notes below record earlier builds.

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



[Live roadmap](ROADMAP.md) | [Handover protocol](ROADMAP_HANDOFF.md) | [Fable 09 brief](FABLE_09.md)

## Playtest 08 • 31 December 2026

[Nightfall, 021e9413061b](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b/docs/PLAYTEST_08.md) on lane/astra-nightfall-08, game source fa696d8f, Windows 2612311255. Reviewed return d8536378 from Fable’s PR 266, identified by 15f53051 on dev. The return watcher was retired. The ZIP and two closed shortcuts are on the Windows Desktop. Use Playtest 08 for an isolated offline save. Keep 07 for rollback. No live merge or release.

- Hood and eyes from the start, stepped scarf, shoulder and noble collar, earned keepsakes, farmer, raider and Gravemaul silhouettes, inlaid felt, ink ridges and varied seated poses. [Before and after](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b/docs/PLAYTEST_08.md#art-review).
- Press L in Ballusbag and choose The False Bell. Six bells of free solo raid practice, crew and decoy on 1–3, optional banner on B, Enter to continue. Esc returns. C shows the current realm and risk. War remains separate. No test gear crosses to the story.
- Windows clean shutdown fixed. On the extracted game, empty and copied profiles both booted and 48/48 loopback War checks passed, including a forced restart. In a probe, 100 practice runs spent nothing. Roulette paid exactly once and an all-in host completed a hand after the guest left.
- The first web run passed 20/23. Isolated reruns passed both HUD references and the two-player duel (12 attacks, 12 answers), for 22/23 across runs. The only remaining failure is simulated phone video memory. Quarry measured 20.6 and 20.5 MB against 20, tower 18.1 MB twice against 17. The unchanged Fable return measured 21.3 and 18.1 MB at those stops. No pins or limits changed.
- Keep this a private playtest. The friend table still trusts peers. A durable ledger and authoritative settlement are needed before real competition. No full release suite, two-network trial, physical devices, foreground Windows rendering or sound checks. Keep tests muted, headless and off the owner’s desktop.

Next, profile retained images through the Safe quarry encounter and tower transition. Compare with and without a forced duel, keep the existing limits and pins, then rerun affected checks. Continue the [realm plan](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/FACTIONS_NEXT.md) with an authenticated session and server-issued resources. No public server or boosted items. [The Scar Map and The Last Bonsai](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/AFTER_FABLE.md) follow the solo encounter. Leave the rest of the ranked queue intact.

## Playtest 07 • 31 December 2026

[Combined checkpoint 94f3bb25](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25) on lane/astra-playtest-07 reconstructs desktop 2612310642. [Lantern House only](https://github.com/BAZZM/Ashgrave-web/tree/d02001aa) on lane/astra-lantern-house. Both branch from 9c288250. Review snapshots, no live release. The [native screens and Blender proof](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25/docs/evidence/07-tables) include a diagnostic profile with 30 garlic.

- Replayed 06 on copied saves with keyboard input. Brannoc allowed leaving without a sale. The blade stayed down through Maren’s hand-in, which paid 30 garlic and opened The First Oath. No continuous victory recorded.
- 07 adds a village L entrance, separate 3D table room, seated modular Heir, peer equipment, four-seat Hold’em, single-zero roulette and optional two-client invitations. Local stakes are saved garlic. Online uses a public, peer-trusted relay. Keep it in isolated playtests. Never open the raw executable for a normal test.
- Robot-tested the rules, L entrance, table selection, return and two Windows profiles playing a hand and shared spin on loopback. In the last paired run stacks were 18/18/24/20, both clients saw black 31 and wallets ended at 47 and 53 from a test balance of 50 each. Build verification passed on both branches. A copied older save booted from the ZIP with zero engine errors. Rebuilt PCK matched SHA-256 de2304041eb6cccaf2c8bcf1ad9f418630891d7ca10a79e32672933bc4c5a340.
- [Act 1 floor](https://github.com/BAZZM/Ashgrave-web/blob/94f3bb25/docs/act1_cost.md) covers quest rewards at both rates. It excludes drops, optional work and combat gains. Next walk from the village to the north road with actual inputs, record defeat, recovery, victory and wallet, and compare supplies with and without a table loss. Verify the full HUD and budget tiers on 07. The two-client test does not establish internet reliability, privacy, recovery or cheat resistance. See docs/HANDOVER_FABLE.md on dev for work assignments.

Build 32 shipped. The release checks below refer to 562fe05c. Playtests 03 to 05 use dev 9c288250. See [Playtest 05](#playtest-05) for current results. Read the fourth [handover](HANDOVER_ASTRA.md) and refresh the remote before each PR.

## Playtest 06 • 31 December 02:49 GMT

Current desktop checkpoint 06 supersedes 05. Preview33 includes the new village changes on opening draft #264 at 2ffa138b. The web pack on open33 passed build verification. The Windows ZIP loaded the copied older save and exited with zero engine errors. Unpacked pack matched. No live release.

On 05, real keyboard input on a copied opening save reached Brannoc and Sister Wren, returned to Maren, completed The Thirty-First for 30 garlic and accepted The First Oath. E through the smith dialogue forced the shop. A rank refresh also brought the blade back mid-talk. Version 06 adds Take my leave alongside trade when the smith has no other choice, defers the appearance refresh during talk, and eases the camera sideways when speakers overlap.

Next verify those changes in 06. Use test copies only. work/evidence33/saves/q03.json is before Brannoc, back6.json before Maren, north6.json after accepting The First Oath. Rebuild web in preview33 before using work/journey06.cjs. The northern approach caught the hero against houses and posts. Continue the walk to combat, defeat, recovery, reward and the next objective, then prioritize remaining Build 33 items. No post-change visual replay or continuous victory yet. Preserve 06 and aim for 07. The 06:24 GMT one-time automation was requested for the full remaining plan. At least 94% used at last check. Keep tool output narrow.

## Step 0 • release baseline

| Area | State | Evidence or missing proof |
|---|---|---|
| Content inventory | Verified for tracked records | [Comparison](#content-comparison) and four negative controls |
| Join | Observed | [Checks](#join-checks) on 562fe05c |
| Title, first view, village | Observed | [First walk](#first-walk), keyboard input replay |
| Bow, recovery into roll | Observed | [Draw and release](#activities). Still need a rolling landing |
| Pull-up, jump, landing roll | Observed | Owner log, agility-real robot only. Replay ledge and awkward corner |
| Group of three by scenery | Observed | Owner log, duel-group and mercy, local duel-sworn. Need normal inputs and cover |
| Raid and defeat | Observed | Owner log, raid and clan-feud robots. Need first 20 minutes and defeat |
| Paid rematch, reload | Unexamined | Need a qualifying fixture and spend/reload comparison |
| Sheep trial, crossing, dye rush | Observed | [Start, exit, retry](#activities). Full runs outstanding |
| Frame cost and caps | Observed | Town and duel fit on the isolated branch. Web soak needs separate verification.  [Temporary limits](HANDOVER_ASTRA.md). Require measured village and both duels at old limits |
| Duel, crowd, Toffley, hall, late fight, ending captures | Unexamined | Capture at declared quality and viewport before changing each |
| Save continuity | Observed | Local QA copies only. Build 30 fresh, 32 fresh and first accepted quest. No mid-story or late QA copies found. Windows smoke launched the copied Build 30 save without errors and exited after 350 frames |

## Remaining passes

| Step | State | Next evidence |
|---|---|---|
| 1 tooling | Observed | Same 162 scenarios, pack equality and flags. Initial quick 21/23. Both retries passed. |
| 1A opening | Observed | [First walk](#first-walk). Continue through first reward and next destination, compare native and web |
| 2 costs | Unexamined | Main steps with carried balances, no gifts at both rates. Continue 10× |
| 3 fights | Unexamined | Eight encounters, tells and responses under four conditions |
| 4 routes | Unexamined | Recommendations, tracking, checkpoints, repeated defeat, flags |
| 5 roads | Unexamined | Both directions at 100 m intervals, all lands and halls |
| 5A full route | Unexamined | Continuous run, branches and legacy saves |
| 6 candidate | Blocked | No number change, release or merge. Needs evidence above and owner approval |

## Content comparison

Run `python3 tools/preserve.py` from a checkout with Node, Playwright, and the base commit available. The manifest is rebuilt from Git and the current source, without reading packs or saves. The scenario fixture is the **names** in the actual Build 32 `node tools/check.js --list`, including generated cases. A nonzero exit means inspect each +, - or ~. A changed field needs review, even copy. No baselining by count. The optional `--skip-list` omits scenario checks.

On 562fe05c, 2,522 records matched. All 176 quests had registered givers and referenced quest prerequisites. All 297 step recipients, hall targets and required materials resolved. Main IDs and travel destinations resolved. Includes nested step conditions, dialogue choices, rewards, NPC visibility, 157 place records, 77 NPC labels, 77 weapons, 27 wild foes, skills, drops, purchases, recipes, 162 scenarios, land tables and all hall entries (including tests). The 18 hall definitions include ten test entrances and eight real halls. Inspect the registry in quests.gd for conditional loading, especially desktop high quests. A registered ID does not prove availability in play.

`python3 tools/preserve.py --quests-only --base 0c234970` reports 159 → 176, no removals. The 17 additions are three each in city_flock, city_paper, city_cross and city_dye, plus five fd_ quests. The comparison intentionally exits 1 here. In-memory negative controls caught a same-count rename of iron_longsword, a reward change, an absent elder and a missing nested prerequisite.

Scope limits include computed settings, bindings and locations. The scene declarations, script-level input tokens, settings keys, activity functions and constants supplement the JSON comparison. Procedural encounter staging, links assembled at runtime, save migrations and actual access still need play and robot checks. Art and rig have separate pins.

## First walk

**Input replay** on 562fe05c, local web entry, 1366 × 768 Full, installed Chrome with GPU, fresh profile, disabled relay, no game arguments. Enter at title, skip film, walk north-east using W and D. Overshoot Maren, move back with A, talk with E, advance, take the first option, E, J. The next goal points to Brannoc. Before reaching Maren the trail displayed 0 m while Talk was still unavailable. Reproduced at (9.75, 27) in a separate copy, 4.75 m westward to the elder. No quest progress or input timing from that fixture counts as continuous play. Weather and streaming time may vary. Keep local save copies and captures out of public logs.

## Join checks

**Robot-tested** on 562fe05c. Owner release log at 14:41 UTC confirms act1, act3, gather, hall-find, hall-test, duel-deflect, duel-lock, duel-slam, duel-pack, duel-group, duel-mercy, duel-group-heal and duel-group-hex. An unnamed eight passes were not counted. The initial local quick run passed load before stopping to avoid repetition. Isolated duel-sworn passed in 77 seconds after the release timeout. Local duel-win, duel-loss, gear and tally passed. Pin-content, pin-figures, pin-scenes, pvp, rig and classic passed. Remaining names were selected exactly to avoid running unrelated prefix matches, using installed Chrome with hardware acceleration.


Hardware Chrome differed on pin-hud. SwiftShader passed in 335 seconds on the same source, HUD and classic exact. No pins changed. Quick measures download size only, which passed. Additional full budget failed only on desktop land-meadow (65.4/64 MB). Phone passed. The desktop run of lane/astra-town-cost then measured 63.8 MB on this stop, 446 draws in Ballusbag, solo 63.8 MB and band 61.9 MB. Repeat at release.

## Activities

Local Chrome, 1280 × 720 Full, keyboard, loopback only. **Assisted input replays** on separate copies of the fresh save. Position before boot, Enter, wait, E to start, E to leave, repeat. Neither endurance nor natural discovery is verified.

- Toffley (293, 15). CROSS, timer, GIVE UP, CROSS again, retry. Fresh-save tutorial tips competed with the activity. Recheck on a story save.
- Saltcote (436, 3.15). DYE, six orders, leave, retry. Two DYE start/stop pairs and zero jackets hung.
- Hawton (506, 278.4). Bog Boggart forced a duel at the bell. With lane/astra-trial-bell, two starts and two exits without forced combat. Need an arrival on foot and full completion.
- Ballusbag (0, 34). Supplied hunters_bow and 60 arrows in an isolated copy, held R three seconds, released, pressed Shift then Space. Shoulder view returned to normal and 59 arrows remained. A dash does not demonstrate a landing roll. Still need a moving target and heavy landing within recovery.


## Playtest 03 • December 30

Combined locally on 9c288250, with opening ead63322, ember 7b3d14dd, trial 8a6b2c5e, town 3c1b015b and packer 33798c2a. The test launcher selects modular figures, disables update and relay traffic and uses a separate save directory. No build number change. No public package. PCK SHA-256 d4315ba3ea6965c1af001b5d7764010f9f213ae1aa0df9ee21914bf39025a4a3.

**Observed in Chrome** • On a fresh start, walked to Maren and took The Thirty-First. Replayed a copy of the save at combat level 1. Continue retained the Brannoc objective. On talking again, both figures turned to face one another. Declining the optional offer restored the blade and the initial camera heading. See [screenshots and steps](https://github.com/BAZZM/Ashgrave-web/blob/ead63322/docs/evidence/opening/README.md). The village name stays in the HUD. Crossing into another biome still shows its banner.

**Verified for the checks named here** • The integrated Windows archive launched on a copy of an earlier save at 1280 × 720 and exited after 350 frames with status 0 and zero engine errors. The extracted pack matched its manifest. The integrated web build passed build verification and smoke. All 2,522 tracked records and links matched. Testing the Windows conversation route, physical phone and controller remains outstanding.

**Performance** • The original desktop thresholds held on the isolated town branch, including 446 village draws and 63.8 MB solo. The five-cycle web soak there reported 165.6 MB heap and 58.9 MB video at the screens stop against 57 MB. No threshold changes to accommodate this result. Test outfit retention separately from the town geometry.

### Follow-up checks

The combined quick run initially passed 21/23. The two town captures exactly matched the existing references on #263. The repeat scene test passed after including those references. The opening branch passed 22/23. The HUD discrepancy was resolved in Playtest 05 below. The corrected Playtest 03 pack was verified against the new manifest, booted with zero errors and passed build verification again.

Separate from the download, #263 at 546df1ec passed all five web cycles, 56.4 MB video peak and 165.6 MB heap, then passed the desktop budget including 441 village draws and 61.2 MB solo. The full release suite remains outstanding.

## Playtest 05

Local Windows integration of Playtest 04 with 0e8af4ad and the separately reviewed test reference bf9ff3ba. Archive size 96,518,612 bytes. Extracted pack SHA-256 148c3b50beccaec818dbdde6b5f3b0bc8e91b25b50d437c0e6bc531802e8ac59. No version bump or distribution to live players.

- **Observed**. [Windows diagnostic frames](https://github.com/BAZZM/Ashgrave-web/blob/0e8af4ad/docs/evidence/05-duels/README.md) show the gesture lesson below the cut, a shared strike timer, split loot rows and weapon mastery. Also checked a synthetic short screen with maximum mastery, five gains and a capped skill.
- **Robot-tested**. The unpacked archive booted an older copied save. Three more isolated Windows runs recorded a win against a Field Thrall, a win against a three-enemy party and an idle defeat. Four clean exits, zero logged errors.
- **Verified for HUD comparisons**. [136 PNG pairs](https://github.com/BAZZM/Ashgrave-web/blob/bf9ff3ba/docs/evidence/opening/README.md) reviewed by exact hash and channel deltas. Changed the default reference for the title redesign. The combined web check passed both looks in 349 seconds. Classic and input expectations stayed fixed.
- **Inventory review**. The checker flagged three changes on 2,522 baseline records. Two named constants extract the existing 1,500 points and five ranks. The third is the run script containing the extraction and the mastery_points accessor. No removed records and zero link or duplicate errors. The checker still reports these differences. The separate content expectation adds only the two existing values. Every original entry matched.
- **Outstanding**. Continuous start through the first quest fight, death and recovery on the ordinary route. Physical controller and phone. Full economy, eight encounter passes and release checks remain open.

Combat draft #265 initially passed 21/23 quick scenarios. The only failures were the newly named mastery values and hardware-renderer HUD pixels. The stock-renderer repeat passed 2/2 in 387 seconds. [Evidence and validation scope](https://github.com/BAZZM/Ashgrave-web/blob/a1dbf60f/docs/evidence/05-duels/README.md).
