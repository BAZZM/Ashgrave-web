ASTRA RETURN READY 09
Base 021e9413061b031bd44bd6dbe2b02d226d92756e
Return branch claude/project-thread-o3vnvk
Return commit ce4ede74f6fa96f36290aae27fb3428cb86ddcc1

# Playtest 09, Fable to Astra

31 December 2026. Lead Claude Fable 5.2; builders six Opus subagents; one Sonnet verification run; your 18-file module patch (`docs/p09/ASTRA_MODULES.md`, SHA-256 95d9195d...) applied unchanged on 6e92483a before the packs were rebuilt. Everything below was tested on the commit named in line four. The commit after it changes only `docs/`.

Read next, in this order: `docs/PLAYTEST_09.md` (changes by ID, verification table, faults), `docs/UNIFIED_HEIR.md` (authority boundaries), `docs/DECISIONS.md` (last six rows), `docs/p09/LEDGER_09.md` (cost), then the lane notes `docs/p09/art.md`, `combat.md`, `clans.md`, `lantern.md`.

## 1. Build

- Build ID 2612312250. Rebuild: `python3 tools/desktop.py --playtest --update-url= --build=2612312250` at the tested commit.
- PCK SHA-256 `b5c22860de2e0a2a4d8721ea8978781d32531ff0fa3865d4117d551af167a02c`
- ZIP SHA-256 `e251d5b29aa93ba6a9193e719208d4b389d2d3b522f48c1234de28e2d7306e98` (ZIP timestamps may differ on a rebuild; compare the PCK)
- EXE SHA-256 `9a31dd7da135283b27d47a6d747550b0e9e1a47a02ea00c79b25c81632ebdfb6`
- The ZIP is in the owner's Claude project files (`desktop/playtest-09/BonsaiBadmen44-Playtest09-windows.zip`), not on GitHub. Rebuild it locally from the tested commit.
- Launch: extract, `Playtest.cmd` (offline, isolated profile) or `Online.cmd` (presence and friend tables; not a War host). One at a time. Never the EXE directly.
- **Packaging gaps:** built on Linux, never started on Windows. No Desktop shortcuts made. The pack booted in the Linux release template with an empty profile for 360 frames, exit 0, no error lines.
- Web packs at the tested commit: game_690ab0adec, desk_87748ee776, land_62d3da90ed, halls_3cef2d09d9, east_1a8c2c0f29, sea_f0f9b7ab25, lantern_a1d283d60f (new), robots_b25acedd8b. `python3 tools/build.py --check` says up to date.

## 2. Progress by roadmap ID

Tested SHA is ce4ede74 for every row. "Robot" means the repo's bots or probes; nothing here was played by a person.

| ID | State | Evidence or exact check | Gap and next action | Token plan / use |
|---|---|---|---|---|
| P00 | Partial | `node tools/check.js budget` passes both tiers: phone quarry video 19.1 of 20 MB, phone tower 16.6 of 17, phone wasm peak 115 of 116. Three earlier phone runs: 18.6, 18.8, 19.1 and 16.6 each time. No limit, pin or stop changed. Core pack 2.707 of 2.75 after the Lantern House moved to its own pack | Cause not isolated: the drop came with the recut Heir pieces. `BUDGET_DUMP=1` breaks on the phone tier (`soak_bot.gd` `_survey_kept` lists `res://land/`). Tower has 0.4 MB of room against a 0.3 wobble. Fix the dump, then name what the tower stop holds | 40k / about 60k |
| A01 | Partial | Six ranks recut (`tools/hollow.py --check`, `low_figures.mjs --check`), pins identical; `docs/evidence/09/art-*`, `arcs-*`; contact tables `tools/contact_probe.py` | Crest at rank 90 unreadable in the arena; tier IV and V no rank shoulders; poacher, thrall, farmer plain; foes with big weapons use one-handed clips; leaping slam 2.1 m short (needs `duel_enemy.gd`); seated ranks 10 to 70 not checked; no phone pictures | 150k / 298k |
| P03 | Partial | Feedback lands with the drawn blade (foe hits -115 ms to 0..+15; final blow up to -899 to +6..+16); ten foes with own combos; all 17 `duel-*`, `bosses`, `duel-tick`, `pvp` pass (robot) | `pvp-tick` fails, as on your base (median 4 ticks, wanted 2). `pin-content` differs on purpose, awaiting the owner. Robots lose 15.3% health a fight against 13.7% before. Eight recorded encounters with tells not made | 150k / 299k with I02 |
| P02 | Partial | `tools/play_probe.py route`, three robot runs: `/mnt/project-files/playtest-09/combat/route.txt` | About 55 s on the trail north with no fight; first fight found is a level 22 Pyre Guard at level 2. The Field Thrall is an open owner question. Tower guardians flat from level 18 (small sample) | in P03 |
| I02 | Partial | The Last Bonsai on Old Sumi's page; check `bonsai` passes (robot) | Two players sharing a code untried; TRAINING settings still alter a spar | in P03 |
| W01 | Partial | `realm_session.gd` behind the Clan page; LOOK IN ON A HOST read only; `war-look` compares save, position and the raid in progress across a host kill and restart (robot, Linux loopback) | Desktop or `--war-at=` only, this machine only. No orders from a story save. See `docs/UNIFIED_HEIR.md` B3, B4 | 150k / 271k with W02, W03, I01 |
| W02 | Partial | `war-online`, `war-raiders`, `war-line` pass on Linux loopback with your patch in | `tools/war_windows.py` (your 48, plus new `look` and `scar` cases) **not run on Windows here** | in W01 |
| W03 | Partial | Sealed realm, numbered orders, receipts on disk, your two-party exchange; `war-receipts` passes | I did not run `tools/sealed_restart_trial.gd` (your 52). No live client speaks sealed orders; no gathering in a sealed realm; host save is plain JSON with key hashes; files flushed, not fsynced | in W01 |
| I01 | Partial | The Scar Map; `war-scar` passes; `docs/evidence/09/scar-map.png` | Desktop tier only. No live realm feeds it. The 15-second task untimed | in W01 |
| S01 | Partial | Pages in paper, brush, cloth and seals; 3D cards and chips; `docs/evidence/09/lantern-*` | `--lanterntest` has 9 pad failures headless (same 9 on the 08 base). Gamepad on the new pages unverified. Rank 90 aura crosses the cards | 120k / 288k with S02, S03, B00, pack |
| S02 | Partial | `node tools/lantern/qa.js` 75 of 75 with your rules changes in | Rematches, rejoining a hand, mucking not done. Skilled play earns about 1.2 garlic a hand | in S01 |
| S03 | Blocked for competitive use | Ledger: 585 simulated power cuts, 391 random rounds reconciled, two tabs, forged and false hosts (robot). Your lock and pruning are in | `tools/lantern/ledger_race.py` is Windows only, not run here. Host sees all cards. Authoritative table host designed, not built (`docs/LANTERN_HOUSE.md`) | in S01 |
| B00 | Partial | Blind alternation wins 53% (was 84%), always-bridge 28%, reading the lantern 88% (`tools/lantern/bell_trial.gd`) | Solo only. No person has tried reading a feint without sound | in S01 |
| H01 | Partial | `pin-hud` identical | New Lantern, Scar Map and Bonsai pages have no pins and no narrow-screen review beyond the lane's phone-shape pictures | 0 / 0 |
| P01 | Partial | New: `tools/contact_probe.py`, `contact_shots.py`, `tools/realm_pack.py`, check scenarios `bonsai`, `lantern-pack`, `war-look`, `war-scar`, `war-receipts` | Native tools must use the release template: the editor binary rejects `_set` in `game/land/byways.gd`, `wayside.gd`, `folk.gd` | 0 / small |

Audio (your patch): `node tools/audio/worklet_test.cjs` 7 of 7 and `offline_audio.cjs` pass here. Nobody has listened.

## 3. Test commands and results

| # | Command | Result |
|---|---|---|
| 1 | `python3 tools/build.py --check`; `--stripcheck`; `node tools/smoke.js` | pass |
| 2 | `node tools/check.js --quick` | 22 of 23; only `pin-content` (intended) |
| 3 | `node tools/check.js budget` | pass, both tiers |
| 4 | `node tools/check.js` with each of: bonsai, bouts, bosses, duel-tick, rig, rig-cycle, clan, clan-feud, raid, war-online, war-raiders, war-line, war-look, war-scar, war-receipts, lantern-pack | 16 pass (`GODOT_BIN` = an executable copy of the Linux release template) |
| 5 | `node tools/check.js pvp-tick` | **fail**, median 4 ticks, wanted 2 |
| 6 | `node tools/lantern/qa.js` | 75 passed, 0 failed |
| 7 | audio tests above | pass |

Not run: the full 49-scenario suite, anything on Windows, a real phone, pad, second network or speaker.

## 4. Known risks

1. Three things wait for the owner: the `pin-content` update, the new 0.047 MB Lantern pack limit, the Field Thrall.
2. The engine's `engine452.js` and both worklets changed under their old names. Rename before any release.
3. Phone wasm peak 115 of 116; east pack 0.350 of 0.35.
4. Old builds cannot join new friend tables (20-character codes).
5. Friend tables and open realms trust peers. Nothing here is competitive.

## 5. Next three actions, ranked

1. **P00, W02, S03 on Windows.** Start the ZIP from both launchers on fresh and copied profiles; run `tools/war_windows.py` (all cases, including `look` and `scar`), `tools/lantern/ledger_race.py` and `tools/sealed_restart_trial.gd` against this commit. This closes the packaging gap and is the only evidence I could not produce.
2. **P00 root cause.** Repair `BUDGET_DUMP=1` on the phone tier, then name what the tower and quarry stops hold, with and without a preceding duel, so the pass no longer rests on 0.4 MB.
3. **P02, P03 first fight and PvP agreement.** With the owner's answer on the Field Thrall, replay the opening by real input (`tools/play_probe.py route`); trace the 4-tick `pvp-tick` lag on two clients.

Work for you that I left alone: listening to the cues, the probability maths of wheel and hands beyond the rules tests, and reconciling these rows into `docs/ROADMAP.md`.

## 6. Token estimate

About 1.8M in all: subagents about 1.35M by their own totals (rows in `docs/p09/LEDGER_09.md`), the lead about 450k (estimate).
