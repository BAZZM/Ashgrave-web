# Playtest 09

Review build only. Base 021e9413 (Astra's Playtest 08). Nothing here is on `dev` or `main`. Keep 07 and 08 for comparison.

IDs are the shared roadmap's (`origin/lane/astra-join:docs/ROADMAP.md`). Who did what: Claude Fable 5.2 led, joined and verified; six Opus subagents built
(four lanes, two follow-ups); one Sonnet subagent ran the first verification; GPT Astra delivered the 18-file module patch (`docs/p09/ASTRA_MODULES.md`).

## 1. What changed, by ID

| # | ID | Change | Where to see it | Notes |
|---|---|---|---|---|
| 1 | A01 | The Heir's six ranks (combat level 1, 10, 25, 45, 70, 90) each have their own coat, cape, shoulders, hood and boots, cut by `tools/hollow.py`. Larger earned trophies. Rank 90 is named Hollow Assassin and its blacks are lifted to cold slate so it reads in the dim arena | `docs/evidence/09/art-*-ranks-front.png`, `-ranks-back.png`, `-land-6.png`, `-duel-6.png` | No stats. Old outfit ids keep working |
| 2 | A01 | Side-on duel stance, eyes kept on the foe; plates and knives follow the cape. Gravemaul carries grave boards, the bandit wears his takings | `art-*-foes-a.png`, `art-*-strike-R.png` | Poacher, thrall, farmer unchanged |
| 3 | A01, P03 | Reach and arcs: foe thrust now 0.22 m from the body at contact (was 0.84), scythe up-cut 0.00 (was 1.51), chain cuts close; left hand stays on greatsword, polearm and scythe hafts; big weapons recover more slowly | `docs/evidence/09/arcs-*`, `docs/p09/art.md` "Reach and arcs" | Picture only. Parry windows identical in both tables |
| 4 | P03 | Number, freeze, shove and sound now land with the drawn blade: foe hits were 115 ms early, executions 450 ms, final blows up to 899 ms; all now within 0 to +25 ms | `/mnt/project-files/playtest-09/combat/contact-before.md`, `contact-after.md` | Scoring and PvP timing unchanged |
| 5 | P03 | Ten land foes fight in their own way (hatless, crowlad, gryker, gytrash, boggart, wight, sohei, drumlad, barguest, rustler): own combos and an enraged set | `docs/p09/combat.md` | This is why `pin-content` differs. See section 4 |
| 6 | I02 | **The Last Bonsai**, prototype: Old Sumi's page, second strip. Three leaves from beaten bosses make a spar of just their tells, with a code to share. No drops, no story | `/mnt/project-files/playtest-09/combat/bonsai-*.png`; check `bonsai` | Untried by two people |
| 7 | W01 | One owner behind the Clan page (`realm_session.gd`): local, live test, or a host looked in on. **LOOK IN ON A HOST** shows a localhost realm read only and writes nothing to the story save | `/mnt/project-files/playtest-09/clans/hosted_realm_page.png`; checks `war-look` | Desktop build, this machine only |
| 8 | W02, W03 | Sealed realm (`war_host.gd --sealed`): server-held bags, orders numbered for good with receipts on disk, login by proof; Astra's patch adds server-side two-party exchange, 64 witnessed impact records a player, timers that survive restart | checks `war-receipts`; `tools/sealed_restart_trial.gd` | Only the test client speaks it. Open realms still trust the client |
| 9 | I01 | **The Scar Map**, prototype: after a raid, the camp as it stood, up to four numbered witnessed events, one pin (mend that wall, or go where the sack was last seen) | `/mnt/project-files/playtest-09/clans/scar_map.png`; check `war-scar` | Desktop tier. Nobody has timed the 15 seconds |
| 10 | S02 | Hold'em rules put right: blinds, uncalled bets, showdown order, leaving mid-hand; villagers play for value. Roulette rejects invalid chips (Astra) | `tools/lantern/qa.js` | |
| 11 | S03 | Durable round ledger: round ids, stakes held out of the purse, exactly-once settlement across power cuts, two tabs, forged and false hosts; per-book lock for desktop writers (Astra) | `docs/LANTERN_HOUSE.md`, `docs/p09/lantern.md` | **Trusted friends only.** The host sees every card |
| 12 | S01 | 3D cards and chips, seated camera with Lean in, and all four pages redrawn in paper, brush, cloth and seals | `/mnt/project-files/playtest-09/lanternpack/before-` and `after-table-*.png` | |
| 13 | B00 | The False Bell: a watch with a post, a lantern to read and habits on show. Taking turns blindly now wins 53% (was 84%), reading the lantern 88% | `docs/p09/lantern.md` | Feints read by shape and text, without sound |
| 14 | P00 | The Lantern House is its own pack, fetched when its door is first opened. Core first download 2.746 to 2.707 MB of 2.75 | `docs/PERF_BUDGET.md`, "The Lantern House's pack"; check `lantern-pack` | New limit 0.047 MB is Claude's pick, for the owner to confirm |
| 15 | A01, S02, B00 | Audio (Astra): the web mixer ignores late and oversized refills, pooled position nodes reset; wheel, chip, deal and False Bell cues from existing effects | `node tools/audio/worklet_test.cjs`, `offline_audio.cjs` | Nobody has listened to it |

## 2. Try it in ten minutes

1. New test game. Look at the hood and scarf, then fight: watch that the number and the shove come when the blade lands.
2. **L** in Ballusbag. First time there is a short wait while the house opens. Hold'em with 20 garlic; Lean in; then the wheel; then The False Bell.
3. **C**. On a save with a clan that has been raided, LAST RAID opens the Scar Map.
4. Old Sumi's ring east of Ballusbag, second strip: The Last Bonsai (needs one beaten boss).

## 3. Launching the Windows build

See section 5 for the files and hashes. `Playtest.cmd` is offline with an isolated profile. `Online.cmd` uses the same playtest profile with presence and friend tables; it does **not** connect to a War server. Close one before opening the other. Do not start the EXE directly.

## 4. Verification, all on commit ce4ede74f6fa96f36290aae27fb3428cb86ddcc1

Linux cloud machine, 4 cores, nothing else running. Headless Chromium (muted) for the web checks; Godot 4.5.2 release template with `--headless --audio-driver Dummy` for native ones; loopback only. Logs: `/mnt/project-files/playtest-09/verify/final/`.

| # | Check | Result | Numbers |
|---|---|---|---|
| 1 | `python3 tools/build.py --check`, `--stripcheck`, `node tools/smoke.js` | Pass | packs match the source |
| 2 | `node tools/check.js --quick` | **22 of 23** | Only `pin-content` fails, on purpose (193 values: ten foes' combos, two swing pictures). `pin-figures`, `pin-hud`, `pin-scenes` identical. `pvp` passed first time |
| 3 | `node tools/check.js budget` (P00) | **Pass**, both tiers | Phone quarry video **19.1 of 20 MB**, phone tower **16.6 of 17 MB**; phone wasm peak 115 of 116; desktop 166 of 256. On 6e92483a two earlier phone runs read 18.8 and 19.1, 16.6 and 16.6 |
| 4 | bonsai, bouts, bosses, duel-tick, rig, rig-cycle, clan, clan-feud, raid | Pass (9) | |
| 5 | war-online, war-raiders, war-line, war-look, war-scar, war-receipts | Pass (6) | Linux loopback |
| 6 | lantern-pack | Pass | fetch, failure page, settlement |
| 7 | `node tools/lantern/qa.js` | **75 of 75** | rules, ledger, bell, saves, browser, wheel, net cases |
| 8 | `node tools/audio/worklet_test.cjs`, `offline_audio.cjs` | Pass | 7 of 7; 44.1 and 48 kHz |
| 9 | `pvp-tick` | **Fail** | blows decided a median 4 ticks after landing, wanted 2. Astra's untouched base fails the same way here (5, 5) |
| 10 | Desktop pack booted in the Linux release template, empty profile, 360 frames | Pass | exit 0, no error lines |
| 11 | `--lanterntest` in that pack | **9 pad checks fail headless** | The same 9 fail on the 08 base; with stretch aspect "keep" the lane had 42 ok, 0 fail |

Earlier, on the first join (6e92483a), a Sonnet run passed 43 of 46 (`/mnt/project-files/playtest-09/verify/REPORT.md`): gear, wear, walk, tally, hints, boss-acts, pvp, pvp-mixed, pvp-clash passed then and were not repeated on the final commit; pvp-2relay failed once under load and passed alone.

**Not run:** the whole 49-scenario suite; anything on Windows (the War harness `tools/war_windows.py`, the EXE itself, `tools/lantern/ledger_race.py`); a real phone, pad or second network; any listening test.

### P00, what is and is not known about the phone memory

The two stops that failed on 08 pass on this commit by 0.9 and 0.4 MB with no limit, pin or stop changed. The drop arrived with the character lane (its own run read 18.6 and 16.6): the six ranks were recut and the starter no longer wears the pieces it wore in 08. I did **not** isolate which retained resource was responsible; the dump tool that would show it (`BUDGET_DUMP=1`) breaks on the phone tier after the title, because `soak_bot.gd` `_survey_kept` lists `res://land/`, which phones do not have. Readings wobble by about 0.3 MB, so the tower's 0.4 MB of room is not safe. Treat P00 as passing but not closed.

## 5. The Windows build

- Build ID **2612312250**, made by `python3 tools/desktop.py --playtest --update-url= --build=2612312250` at ce4ede74.
- `/mnt/project-files/desktop/playtest-09/BonsaiBadmen44-Playtest09-windows.zip`, 99.2 MB
- ZIP SHA-256 `e251d5b29aa93ba6a9193e719208d4b389d2d3b522f48c1234de28e2d7306e98`
- PCK SHA-256 `b5c22860de2e0a2a4d8721ea8978781d32531ff0fa3865d4117d551af167a02c`
- EXE SHA-256 `9a31dd7da135283b27d47a6d747550b0e9e1a47a02ea00c79b25c81632ebdfb6`
- Made on Linux and **not started on Windows**. No Desktop shortcuts were made: this session had no access to the owner's PC at the end. To make them, extract the ZIP and send `Playtest.cmd` and `Online.cmd` to the Desktop as shortcuts.

## 6. Known faults and risks

1. `pin-content` fails until the owner accepts or rejects the ten foes' combos (docs/DECISIONS.md).
2. `pvp-tick` fails, as before this work.
3. No fight on the trail north before the tower; the first fight a robot finds is a level 22 Pyre Guard at level 2. Open owner question.
4. Leaping slam lands 2.1 m short; foes with big weapons use one-handed clips; chain ender 0.60 m off; twin finisher 1.65 m off in one run under load; scythe right and down cuts turn the body about 60 degrees.
5. Rank 90's torn crest is still hard to read in the arena. Tier IV and V sets get no rank shoulders. Rank 90's aura crosses the cards at the table.
6. Robots lost 15.3% health a fight against 13.7% before the foes' new combos.
7. Friend tables: the host sees every card and can abandon a round; saves are editable; a host that never returns costs the guest its bet after 7 days; old builds cannot join new tables (codes are 20 characters).
8. Open realms trust the client. Sealed realms have no live client and no gathering. Host save is plain JSON with key hashes.
9. The engine's JS and worklets changed under their old file names (rename before any release).
10. Phone wasm peak 115 of 116 MB; east pack 0.350 of 0.35; sea 0.796 of 0.80; halls 0.347 of 0.36.
11. `game/land/byways.gd`, `wayside.gd`, `folk.gd` define a `_set` the editor binary rejects (the release template accepts it): native tools must use the template.
12. Nobody has played any of this by hand.

## 7. Rollback

Playtest 08 is 021e9413 (`lane/astra-nightfall-08`), untouched. The first join without Astra's patch, the reach work or the Lantern pack is 6e92483a.
