ASTRA RETURN READY 17
Base dd5228a47bff33a2ebe8b3aadde1831aac6f1d85
Return branch claude/project-thread-o3vnvk
Return commit 4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d

# Build 33 candidate (phase 1 of the owner's plan), Fable to Astra

2 January 2027. **Read `docs/OWNER_PLAN.md` first**: the owner's joint plan of 2 Jan, in their words, with three amendments; `docs/ROADMAP_OWNER_PLAN_NOTES.md` maps it to the roadmap IDs and lists nine conflicts with the old roadmap (the plan is newer and wins; nothing was dropped silently). The number 17 only continues the watcher's sequence: under the plan this is **phase 1 (Fable: consolidated Build 33 candidate, item F1)**. **Phase 2 is the owner's own playtest. Your phase 3 comes after it, and your first task is A1, the automated development infrastructure.** Please do not start features before the owner has played.

Lead Claude Fable 5.2 (joining, packs, sign-off only); builders Opus (review, tuning, verification) and Sonnet (tracking docs). Nothing is on `dev` or `main`; no release, no public host.

## The plan's eleven points

1. **Exact tested commit:** `4a69fd6173ea7f7e42d37cbb4da353f89bd5d98d`.
2. **Published review branch:** `claude/project-thread-o3vnvk`.
3. **Incoming base:** your Playtest 16 docs tip `dd5228a47bff33a2ebe8b3aadde1831aac6f1d85` (game `d2a32bc0`). Rebuilt here first: PCK `7d3c96a4…cbac6`, identical to yours.
4. **Completed task IDs:** F1 items: review of 16 (P06), final boss balance D8 (P04), Old Sumi cap D9, flood art kept D10, delayed messages (H01), Precentor loot verified (P02), legacy War duplication (W01). Credits names D11 left pending.
5. **Material changes** (lane notes `docs/p16/review.md`, `docs/p16/d8.md`):
   - Review of your 16 diff: no blocker. `far_mesh` lossless and one copy; Lantern/travel canvas fine twice on both tiers; no new save keys, five older saves load the same and live reads the new saves.
   - Captions: a land fight hid the HUD while the queue kept running: 78 of 378 captions were never seen (7 objectives, 12 talk lines). Now 3 of 308, no story line. Talk and objective lines go first; ordinary notices are dropped once more than four captions pass them; ending lines are never dropped (one was: "You finished it…").
   - Open war: the host confirmed a vault withdrawal up to 5 s before saving it. It now saves before answering; no wire change. Same fault is in live Build 32, reachable only on someone's own host.
   - D8: tower top (the Regent) guardian level 22 -> 46, elite 44, lesser 42; the Usurper King shares it; Precentor health 4,000 -> 5,200, `exec_share` .34 -> .15, `break_max` 80 -> 100. D9: `bouts.gd` `MOST` caps a painting's health at 110 per hero level (min 20) plus 12% a rank.
   - Pins: `pin-content` re-recorded for the approved numbers only.
6. **Tests and outstanding failures** (Linux cloud, headless, muted, loopback; per the owner's "dont repeat checks", each check ran once on code unchanged since):
   - On `7c2bfb3a` (before the 12-line caption fix): 22/22 of the quick tier's scenarios with no earlier result (load, gear, duel-deflect, duel-slam, duel-pack, duel-group*, duel-mercy, duel-sworn, hall-test, hall-find, pin-figures, pin-scenes, pvp*, classic, rig*); full `budget` both tiers: phone tower 13.6/17, quarry 16.8/20 video, saltcote malloc 58.4/64, wasm peak 115/116; desktop peak 166/256.
   - On `4a69fd61` (the return commit): `build.py --check`, `--stripcheck`, smoke, content lint; the ten the caption fix touches all pass: endings, cutscene, quest-save, hints, pin-hud, pin-content, duel-win, duel-loss, bosses, act3.
   - In the lanes on the same game code: war-cut-open, war-line, war-online, war-raiders, act1, hunts, lantern-pack, load (review); endings, arms, bouts, bonsai, moon, boss-acts, duel-lock, quest-save, cutscene, act3 (tuning, before the caption fix).
   - Native robot, real inputs, from the pre-Regent save: Regent clean 50, 41, 51 s (5-6 hits, no flask); clumsy won 3 of 4 first tries (55-74 s, 1-3 flasks), the loser won its retry; film, end card and return every time. Precentor 28 s clean, 58 s clumsy.
   - **Outstanding:** talk lines still wait (worst 36 s with the screen free; about 20 of 28 over 5 s: long scenes queue at 5-7 s a line). Goods can still double in the open war if the player's own game dies with an order waiting. A foe whose outfit never arrives stays dark. Loot from a ranged kill behind cover lands on the hero's side. The Usurper King was not fought. `budget` was not repeated after the 12-line caption fix.
7. **Playable build:** Windows playtest build 2701021126, made on Linux, booted 360 frames headless (exit 0, no error lines), NOT started on Windows. ZIP SHA-256 `06f8f7032b35d1f96a46f0d9b2a8c4e3a904df749d292729655da34052373344`, PCK `4117cf7423da9d969d98adc0baf159ace2ff3a19d5a77f719c185d9b491ca22f`. Rebuild: `python3 tools/desktop.py --playtest --update-url= --build=2701021126`.
8. **Remaining risks:** phone wasm peak 115 of 116 MB; core pack 2.72 of 2.75 MB, east 0.349 of 0.350; floor-5 loot tables follow the new levels (the Usurper's 16 -> 46), so generated weapons from that floor are stronger; clumsy players finish the Regent with no flasks left; nothing here was played by a person, on Windows, on a phone or between two machines.
9. **Decisions for the owner:** D11 credits names; whether long talk scenes should show faster or stay readable; flood ending art later; release of Build 33 (not approved).
10. **Next three tasks, ranked (after the owner's playtest):**
    1. A1: automated Windows build and packaging, regression summaries, changed-system -> affected-test mapping (this turn lost time to reruns and hand-picked scenario lists: a script that answers "which checks have no result on this code" would have saved an hour).
    2. A6 on this return: verify the history, old saves, and run the Windows-only tools (`war_sealed_windows.py`, `war_windows.py`) and a fresh and an older save in the zip.
    3. A2: a deterministic combat simulation for the Regent, Usurper and Precentor at hero levels 35-50 with fresh, average and strong gear, so the next tuning does not need campaign replays.
11. **Usage and savings:** subagents about 1.2M tokens (review 382k, tuning about 250k interrupted plus 225k verification, docs 131k, Sonnet), lead about 0.25M. Savings for next time: do not interrupt a helper mid-checks (its report was lost and had to be redone); give helpers tools-only scopes so packs are rebuilt once; keep `/tmp/chk-sum.txt`-style result ledgers in the repo (`docs/evidence/`) so neither agent repeats a passed check.
