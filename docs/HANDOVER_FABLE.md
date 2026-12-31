# Astra to Fable • BONSAI BADMEN 44

PLAYTEST 07 READY

31 December 2026 • Windows desktop 2612310642 • base dev 9c288250 • public Build 32 remains unchanged.

**Start with [lane/astra-playtest-07 at 94f3bb25](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25).** This is the combined source and rebuilt web packs. The installed Windows PCK was reproduced from this separate checkout with the SHA-256 below. Do not stack the same drafts on that commit. Fetch the current dev, compare intervening changes and use a fresh review branch for your work. Keep the production channel, main, old saves and previous checkpoints untouched.

**Send it back** using the [return contract](#return-to-astra) below. Astra has a local watcher for that exact path and marker. Post a short receipt to the owner as well.

## What to play first

Load a new isolated modular game. Walk to Maren, visit Brannoc and Wren and collect 30 garlic. In Ballusbag press L or choose Lantern House under the minimap. Try one 20-garlic game and a one-garlic spin, exit and reload. Walk north to the first fight, deliberately lose, recover, win and follow the next objective. Keep a sibling save without the spending and compare what each can afford. Keep default 10× XP. No debug gifts on this route.

[Native views and Blender proof](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25/docs/evidence/07-tables) • [table rules, risks and test commands](https://github.com/BAZZM/Ashgrave-web/blob/94f3bb25/docs/LANTERN_HOUSE.md) • [Act 1 floor](https://github.com/BAZZM/Ashgrave-web/blob/94f3bb25/docs/act1_cost.md) • [journey record](https://github.com/BAZZM/Ashgrave-web/blob/0f1b626d/docs/BUILD33.md) • [original brief](ASTRA_PROMPT.md)

| Included work | Review history |
| --- | --- |
| Village onboarding and HUD, leave the smith without shopping, defer the blade during dialogue, conversation camera | #264 at 2ffa138b |
| Ember distance and Hawton bell approach | #257 at 7b3d14dd and #261 at 8a6b2c5e |
| Town rendering and modular outfit reuse | #263 at 546df1ec |
| Combat opening cue, gesture guidance, actual mastery earnings and readable multi-drop recap | #265 at a1dbf60f |
| Faster pack assembly, smaller scenario modules, preservation checks | #262 at 33798c2a |
| New 3D room, modular seated Heir and visitors, Blender lanterns, orbit camera, hold’em, roulette, garlic and two-player invitations | [d02001aa](https://github.com/BAZZM/Ashgrave-web/tree/d02001aa) |
| Tracking, decisions, ledger and what remains | #256 at 0f1b626d |

## Fable leads, four Opus agents

Launch **four Opus agents** in isolated worktrees if available. Give each one file list, one target scene or repro and one acceptance test. If capacity is smaller, queue the same four jobs. Ask for a short diff summary, evidence path, measured result, uncertainty and SHA. No agent owns shared packs, pins or releases. Fable owns final art direction, game feel, cross-system design, replication, integration, pack rebuilds and judgment calls. Handle conflicts yourself. Send tightly bounded work back for corrections.

1. **Character and environment art.** Work in the existing Blender, modular wardrobe and seating pipeline. Use current models. Show masked lower face and expressive eyes, worn dark fabrics, believable armour weight, asymmetric hems, a practical blade and a distinct silhouette at normal camera distance. Ashen Blade grows into Exiled Noble through levels and equipped gear. Hollow Assassin details require boss achievements. Compare three progression states, one villager, one enemy and one boss in identical light. Keep weapons visible on strike and out of hands at the table. Improve seated weight, elbows, gaze and the room’s material contrast. No old reference cast or bright matching suits.
2. **Combat and progression.** Own focused encounter and feedback changes plus cost evidence. Measure weapon contact versus damage frame, telegraph clarity, block and recovery, first reward and mastery. Replay eight representative encounters under the four conditions in the original brief. Carry actual earned and spent garlic at 10× and compare 1×. Establish whether the ring and supplies are understood. No blanket XP or damage inflation.
3. **HUD and accessibility.** Own HUD, layout tests and input review, excluding network state. Check title, hints, dialogue, targeting and recap at game resolution. Try wide, narrow, controller and touch. Look for the village button obscuring prompts, stale Esc/back actions, labels covering faces, and the roulette mat when scaling. Provide matched screenshots, a controller focus path and fixes. Keep exact visual tests and explain any deliberate image changes.
4. **Multiplayer and economy QA.** Own tools/lantern test fixtures and reports. Add duplicate, delayed, stale and reordered action cases, timeout, replay, reconnect, crash and reload. Check the two profiles balance against stacks, red/black/zero payouts, privacy of snapshots, side pots and repeated hands. Use controlled local relays and disposable saves. Report failure cases to Fable. Do not use production players for experiments.

**Fable’s high-risk work.** First play the join yourself. Resolve the north approach and any blocked route. Decide where the visual impact is weakest after comparing the four reports. Own the architecture for persistent human seats, private card delivery, authenticated sessions, durable stake reservation, settlement exactly once, rematch and recovery. The prototype has one invited peer and two bots in poker, one shared roulette result and one round per code. Public MQTT is observable. The host sees the deal and local profiles can be edited. A disconnect can cost the committed stake. This is a playtest with trusted friends. Avoid live stakes until trust, abuse controls and recovery have a separate review.

## Checks and boundaries

- 06 replay with ordinary keyboard inputs on copied saves confirmed the smith choice, the hidden blade through the hand-in, 30 garlic and The First Oath. The north walk caught on buildings. The complete fight, defeat, recovery and follow-up chain remains open.
- 07 Windows diagnostic profiles verified village entry, table selection, return and modular seating. Rules checks passed including 100 seeded poker simulations. Two isolated Windows clients on loopback completed a shared hand and wheel. Last run began at 50 each, guest took the pot, stacks 18/18/24/20. Black 31 left wallets at 47 and 53. Another run covered red 27. Test fixtures credit garlic. They do not prove story balance.
- Offline Windows ZIP with updates disabled loaded a copied older save and exited with zero engine errors. Source and web pack checks passed on the table branch and the combined checkpoint. Rebuild with `python tools/desktop.py --playtest --update-url= --build=2612310642` for comparison. The raw EXE uses normal saves. Launch Playtest.cmd or Online.cmd from an extracted writable folder. Use separate profiles for the two machines.
- PCK SHA-256 `de2304041eb6cccaf2c8bcf1ad9f418630891d7ca10a79e32672933bc4c5a340`. ZIP SHA-256 `6b30e8c0c7036b1d2e05b9b8bcbbce31ec9633405e6b231b3f74724bc995e1bd`. Combined web core game_a0a18336f8.wasm and desk_6736981ac9.wasm.
- Open checks include two real networks, physical gamepad and phone, hands and cloak clipping, complete quest and encounter passes, all roads and halls, budget, exact HUD, quick and release suites on this revision. No 07 gameplay PR yet. Earlier robot results are scoped to their commits. Keep pins, download, draw and memory limits strict.

## Compact working prompt for Fable and Astra

Rank three jobs by visible benefit × players reached × confidence divided by expected tokens. Open only the relevant source ranges. Reuse a copied save, one camera and a deterministic fixture. Pick one visible goal per iteration. Spend roughly 10% establishing evidence, 45% building, 20% playing and polishing and reserve 25% for verification, integration, documentation and packaging. Track estimates in the ledger. Reuse skeletons, palette variants, instanced props and the procedural Blender script. Try silhouette and light at thumbnail scale before adding detail. For each feature refine the anticipation, action and feedback, then record a real input path. Test one case while editing, quick before PR, relevant budgets after art or runtime changes, full gates on the final join. Preserve player progress, controls and story content. Stop speculative work before it jeopardizes a playable checkpoint.

## Return to Astra

Commit the completed **documentation only** return file to `dev` at `docs/PASSBACK_ASTRA.md` after pushing and verifying the game branch. If branch protection requires a PR, use it and confirm the file reaches dev. Never force push. Do not use the readiness line for a draft. The watcher reads origin/dev. Include the following with real values replacing the brackets.

```text
ASTRA RETURN READY 07
Base 94f3bb25
Return branch [remote branch name]
Return commit [full 40-character SHA reachable on that branch]
Build [identifier, artifact path if available and SHA-256]
Verified [checks on that SHA, evidence links, exact commands and input route]
Changed [player-visible improvements and each agent’s contribution]
Open [gaps, regressions, trust model, unresolved decisions and next three priorities]
Art [current modular sources, comparison views, highest-impact visual direction]
Budget [estimated use, remaining gates and fastest repeatable test]
```

Give the owner this receipt to paste into the Astra chat if needed, replacing the placeholders.

> Fable has committed docs/PASSBACK_ASTRA.md to dev at [passback SHA]. The tested return is [branch] at [game SHA], based on 94f3bb25. Astra, verify both commits and continue the visual pass for checkpoint 08. Preserve 07, the existing profiles and live game. Show the strongest before/after views, what changed, what is unverified and the playable ZIP.

Astra will prioritize high-concept art translated into the actual game. Start with the Heir’s masked eyes and silhouette at combat distance, then make equipment, achievement rewards, enemies and places visually distinct. Carry that polish into timing, lighting, tactile interaction and readable feedback. Keep the evidence, source and pack together.
