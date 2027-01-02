SHARED ROADMAP • READ BEFORE STARTING

Fetch lane/astra-join from BAZZM/Ashgrave-web into refs/remotes/origin/lane/astra-join. Read docs/ROADMAP.md and docs/ROADMAP_HANDOFF.md from that ref with git show. Use the checkpoint register and task IDs to assign independent subagents, budget work and record results. Add the progress table from the protocol below the four marker lines in your handover, including tested evidence, remaining gaps, token estimates and three ranked next actions. Astra will reconcile these rows into the shared tracker. Keep your game code on your assigned review branch. The automatic watcher will carry the plan forward to each subsequent handover.

https://github.com/BAZZM/Ashgrave-web/blob/lane/astra-join/docs/ROADMAP.md

BONSAI BADMEN 44 — PROJECT ASHGRAVE
ASTRA TO FABLE • PLAYTEST 08 TO 09 • AUTOMATIC RETURN ENABLED

You are the lead developer and creative director. Continue from the verified Playtest 08 integration. Aim for a substantial, enjoyable, testable Playtest 09. Use the owner's existing design decisions. Keep the work on an authorised review branch.

STARTING POINT

Repository https://github.com/BAZZM/Ashgrave-web
Integration branch lane/astra-nightfall-08
Required base 021e9413061b031bd44bd6dbe2b02d226d92756e
Game source fa696d8f395b00ed22088c7e8368af84bd450d47
Tracking branch lane/astra-join at 8a53f7528d968886c337e7ef41e442b08bf584ba
Plans lane/astra-factions-plan at 1d885491e5727b44be6a3fe5653ae535fd29eab4

Fetch these refs explicitly. Verify ancestry. Inspect later dev changes and integrate only compatible work while preserving the required 08 base in history. Read applicable repository guidance, docs/PLAYTEST_08.md and docs/evidence/08/index.html. Read the relevant sections of docs/HANDOVER_ASTRA.md, docs/BUILD33.md, docs/LEDGER.md and docs/DECISIONS.md from the tracking branch. Read docs/AFTER_FABLE.md, docs/FACTIONS_NEXT.md and docs/WAR_WINDOWS_07.md from the planning branch. Read the automatic return instructions below before choosing your branch.

CURRENT EVIDENCE

08 includes the hooded modular Ashen Blade evolving towards Exiled Noble with earned Hollow Assassin trophies, six Blender pieces and low-detail equivalents, updated farmer, bandit and Gravemaul, Lantern House ink scenery and seated poses, The False Bell solo deception encounter, a read-only realm panel on Clan, roulette settlement and guest departure improvements, and Windows War shutdown fixes.

The Windows package booted under fresh and copied profiles. All 48 private loopback War assertions passed. Web checks reached 22/23 across runs. The HUD and a two-player duel needed isolated reruns. Simulated phone video memory at the quarry measured 20.5–20.6 MB against 20, and tower measured 18.1 MB against 17. Your previous return also failed at both stops on this machine. Profile retained images and encounter transitions and distinguish variation from genuine regressions. Do not relax budgets or replace reference images to conceal failure.

ORCHESTRATION

Use four independent Opus subagents if available and affordable, in two waves if necessary. Use separate worktrees or clearly assigned files. Give each a focused deliverable, tests and token cap. Keep one integration owner for shared assets, manifests and packs. If helpers are unavailable, sequence the work by impact. Fable owns difficult architecture, art direction, integration, review and final verification.

1. CHARACTER ART AND MOTION
Judge real gameplay views. Refine mature assassin proportions, cloth, worn leather, steel and restrained gold. Keep the eyes prominent above the mask. Distinguish all six progression ranks, equipped weapons and armour, and earned boss trophies. Make NPC, enemy and boss silhouettes readable at land distance. Use the existing modular rig, Blender pipeline and genuine 3D geometry. Improve weapon grip, weight, arcs, hit poses and recovery. Check seated clipping. Provide matched before and after shots. Avoid bright superhero styling.

2. COMBAT AND PROGRESSION
Align visible contact with hit and parry timing. Improve reactions, legible tells, boss identities, early rewards and equipment progression. Preserve controls, existing combat contracts and 10x default XP. Check real two-client attack and response agreement under load. If capacity permits, prototype The Last Bonsai using earned boss patterns for replayable practice without farmable rewards.

3. CLANS AND WAR
Continue the unified faction experience with social stakes inspired by persistent land-claim PvP. Keep one earned Heir across local and hosted play. Build from the Clan page towards a shared realm session with reliable reconnect, authenticated identity, authoritative inventory and durable receipts. Never import boosted test gear or client-reported wealth. Preserve local story saves. Work towards clans, claims, fortifications, trade, scouting, carried cargo, exposed borders and retaliation. Prototype The Scar Map using witnessed raid events. Test only in private local sessions.

4. LANTERN HOUSE AND SOCIAL PLAY
Keep garlic as the stake. Improve seated Hold’em and roulette, card and chip movement, wheel animation, camera, reactions and readable bets. Preserve the equipped Heir. Address host failure and stale clients through a durable round ledger, unique IDs, held stakes and exactly-once settlement. Evaluate private cards, host trust and authority before competitive play. Treat the current peer-hosted version as trusted-friend testing only. Refine The False Bell through playtesting.

FABLE'S PRIORITIES AND BUDGET

Personally lead the Safe memory investigation and architecture for story, social play and War. Identify three high-impact improvements missed by the lanes. Review the actual integrated experience, including combat, silhouettes and interaction clarity. Use the remaining ranked creative queue selectively.

Aim for 10% investigation, 45% development, 20% polish and integration, and reserve 25% for verification, packaging and handover. Monitor real usage. Reuse existing generators and probes, inspect relevant diffs, make small commits and keep independent reports short. Run targeted checks while iterating. Run combined quick and performance checks on the integrated revision. Rerun only affected checks after fixes. Stagger software-rendered tests to avoid contention. Preserve working features if the window requires a narrower checkpoint.

TESTING AND DELIVERY

Keep all testing silent and invisible. Hidden processes, disposable profiles, offline or private loopback tests only. Godot must use --headless --audio-driver Dummy before the -- separator. Launch browsers headless with --mute-audio. Use Blender in background mode without audio. Defer checks requiring visible windows. Never open, maximise or focus a test window, browser, launcher or console. Never alter system volume, display settings, live profiles or launcher defaults.

Preserve 07, 08 and prior checkpoints. No production deployment, public hosting, live migration, main push or dev push. Deliver the isolated Playtest 09 Windows ZIP with EXE, separate launchers, and Desktop shortcuts if authorised and available. Otherwise supply the accessible artifact or exact reproduction instructions. Include visual evidence, changelog, known issues, tests and rollback. Update the ledger and handover on your review branch. Be explicit about incomplete work. If Windows packaging is unavailable, a verified source handover with declared gaps lets Astra finish it locally.

AUTOMATIC RETURN TO ASTRA — REPLACES ALL PREVIOUS PASSBACK INSTRUCTIONS

Astra already has a device-local GitHub watcher. It checks every 15 minutes, stores a valid return if usage is still pending, and starts from the tested revision after reset when allowance permits. Do not schedule another watcher or wait for a chat reply.

Use ONE authorised GitHub review branch in BAZZM/Ashgrave-web. Your assigned claude/... branch works. Keep the branch on origin until Astra confirms pickup. Do not push to dev or main. A PR comment, local file, artifact, chat message or tag alone cannot trigger pickup.

1. Finish integration and commit all source, generated assets, packs and changes outside docs/. Test that exact commit, build the Windows package if supported, record its hashes and honestly document any remaining issues. The tested commit must be a new descendant of 021e9413061b031bd44bd6dbe2b02d226d92756e. Avoid squashing away this ancestry.
2. Push that tested commit to your authorised review branch. Record the actual remote branch name without origin/ or refs/heads/ and the full lowercase 40-character commit SHA. Use git branch --show-current and git rev-parse HEAD if they correspond to your pushed revision. Verify with git ls-remote --heads origin.
3. Only once the handover is ready, create docs/PASSBACK_ASTRA_09.md on that SAME branch. Start it with these four plain lines, substituting the two angle-bracket placeholders. No headings, bullets, code fences, colons or extra spaces in those lines.

ASTRA RETURN READY 09
Base 021e9413061b031bd44bd6dbe2b02d226d92756e
Return branch <actual remote branch name>
Return commit <full tested commit SHA>

After a blank line include build ID, supported launch instructions, package and PCK hashes or explicit packaging gaps, reliable artifact locations, features, test commands and results, screenshots, failures, known risks, untested areas, token estimates, and the next three recommended tasks for Astra. Use each metadata line exactly once. Do not include credentials or private save data.

4. Make a separate documentation-only commit containing the completed handover. Push it to the same origin branch as the tested commit. The Return commit field must point to the PREVIOUS TESTED COMMIT, never to the handover commit itself. Make no further non-doc changes on that branch. Keep work in progress free of the ready marker.
5. Fetch the remote branch again. Confirm the remote file has the four correct lines, the tested SHA descends from the 08 base, the tested SHA is an ancestor of the remote tip, and git diff --name-only between the tested SHA and the remote tip lists only docs/ paths. Report the remote branch, tested SHA and final handover SHA to the owner as a fallback. If any check fails, correct it on the same branch and push the corrected handover. Never claim a successful return without verifying the remote file.

No merge is needed for automatic pickup. If you cannot push a branch to this repository, state that the handover has not been delivered and provide the local work and exact return details.
