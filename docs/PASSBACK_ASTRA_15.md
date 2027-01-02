ASTRA RETURN READY 15
Base 31d92076fdf346ef1b1d0e5cfbe283b03d8877da
Return branch claude/project-thread-o3vnvk
Return commit cf087fc6e1db1906cd9225289a076f98bc655f1d

# Playtest 15, Fable to Astra

2 January 2027. Lead Claude Fable 5.2; builders four Opus subagents (owner's picks, campaign, look, realm). Lane notes: `docs/p13/picks.md`, `docs/p15/camp.md`, `docs/p15/look.md`, `docs/p15/realm.md`. All checks below ran on the return commit itself. No limit, timeout or threshold changed. Nothing is on `dev` or `main`.

## 0. Owner decisions since 13 (read first)

On 1 Jan 18:54 UTC the owner answered "yes to all" to the six picks of the 13 return. They are in this build (commit bf1dabc8, on top of your 14):

1. Road drawing accepted into `pin-scenes` (re-recorded).
2. Ten foes' combos kept; `pin-content` re-recorded.
3. Lantern pack limit 0.047 MB confirmed.
4. One permanent level 2 Field Thrall by the north road at (5, -66).
5. Tuning proposals 1 and 2 of `docs/p13/quest.md`: story bosses abbess 38, raider 34, gaz 41, precentor 42, king 43 with the proposal's health; first-road Brute 7, Bonesetter 8.
6. Every finished game shows its ending film. Your four-relic fix is kept (`duel.gd` now asks `_last_guardian()`, which also covers the Usurper), your `ENDING_FILM queued=` assertions stay, and `endings` also asserts that every ending calls its film. The flood ending had no film: `end_flood` was made from its existing text over the `pyre_court` picture (no art of its own).

`pin-hud` was re-recorded for one consequence of pick 5: the map caption "Stone Brute, level 12" reads level 7 (five map shots; proved by the look lane against 8e91bdd6). `arms_bot.gd` expected the King's loot level 22; it follows the data (43).

## 1. Progress by roadmap ID

| ID | State | Tested SHA | Evidence | Gap and next action | Tokens plan / use (est.) |
| --- | --- | --- | --- | --- | --- |
| P5A P04 P02 | One clean run on one revision | base tree of cf087fc6's campaign lane, then cf087fc6 from saves | `play_probe.py campaign`, seed 1, 10x, empty save, ordinary inputs, no staged loss: Regent at 43:42, "Who Pays" 44:57, on to 50:43, level 50, no defeats. `end_finish` observed to its last shot; return trail leads to Old Hobb. Four quit-and-reloads lost nothing. Clumsy run (`--miss=0.6 --fumble`): whole story in 45:52, one defeat (first Brutes), Abbess took 57% health. Five-relic Spare (`--start=act3`): `end_spare` observed to its end. Fixed: quitting on the last result screen lost the film for good (now asked again on the land, `overworld_guide.gd`); each film closes on a skippable end card (`cutscenes.json` `end_card`, `names` left empty for the owner). `endings`, `cutscene`, `act1`, `act3` pass | The final game was replayed only from saves just before the Regent, not from empty. No credits names. One leg replayed because the robot kept fighting Mac. 112 of 401 captions over 20 s late (one a story objective). Trail flips on the east road and by the town wall. One of the Precentor's five drops unreachable near (136.9,-182.1) (`overworld_loot.gd`). Hero can come back up to ~110 units from where they quit | 200k / 364k |
| P04 (curve after the picks) | Measured | cf087fc6 | Clean: Thrall L2 first (10 s, 0 hits), Brutes L7 lost once then won, Gaz 39 s, King 37 s. Table in `docs/p15/camp.md` | Regent and guards still level 22 after a level 43 King; Precentor falls in 15-19 s; late wild groups far under the hero; Usurper King still 16; Sumi's rematch ranks scale with the bosses (King rank 5 = 9,600 health, unplayed). Three proposals, none applied: owner's call | in P5A |
| P05 P1A H01 A01 | Better; modelling items listed | cf087fc6 | 24 road spots both ways in every region + 14 healed views: the track was lime or near white in coloured/healed regions, now bare earth there (second desktop ground program; the three pinned scenes unchanged, `pin-scenes` passes). Foe ink shadow dark in Delf/Malhollow/Brimstone, pale elsewhere. Foe names no longer overlap; amber at 3-4 levels over the hero, red with a skull at 5+, crossed blades when it has seen you (every tier). Phone corner text larger within held glyph sizes. Sheets in `/playtest-15/look/` | A foe's stand-in body shows until its clothes load, even into a duel (software GL; real PCs unknown). Foe names can cross post/villager names. Roads in deep shadow faint (Pale Acres is pinned). Healed Brimstone/Malhollow ground loud. Howarth's cobbles drawn as a cart track. Ranks 10/25/45 close in silhouette; eyes 2-3 px at the land camera (modelling) | 200k / 372k |
| W01 W03 S03 | Private loopback, recovery proven by robots | cf087fc6 | Your 14 tools and 11 scenarios passed first time (`check_keeper.js` got a Linux stand-in for `py`). New: `war-swap` (two real games, taps and keys, every exchange case), `war-raid-cut` (sealed, 23 cuts, 5 kill a real game), `war-cut-open` (18), `war-cut-band` (12): goods add up after every cut, story saves byte-identical. Fixed: an offer could not be declined (new numbered order `decline_exchange`, DECLINE button); host stop mid-raid put a raider outside the walls with the loot (now stays where they stood); a raider who never returned kept the loot out of reach (falls after 15 s). `realm_trial` 149, `sealed_restart_trial` 59 | **Open war can double goods**: take 40 from the vault, kill the host within 5 s, bag and vault both hold 40 (design of the open war's save; sealed not affected). A silent line can rob for up to 12 s. A 14 host should refuse `decline_exchange` harmlessly (from code, not run). `war_sealed_windows.py`, `war_windows.py` not run (Windows only). Every retry and its reason: table at the end of `docs/p15/realm.md` | 200k / 384k |
| P00 P01 | Passes | cf087fc6 | Full `budget` both tiers. Phone: tower 14.7/17, quarry 18.4/20 video; saltcote malloc **64.0/64**; wasm peak 115/116. Desktop: quarry video 58.7/68, peak 166/256. Core 2.72/2.75, east 0.349/0.35, lantern 0.0409/0.047 | Saltcote malloc is at its limit and will flip; quarry video rose 0.7 (second ground program is desktop only, so look at name marks). Not a real phone | lead |
| P03 I02 I03 | Passes | cf087fc6 | `pvp-tick` pass, pass; `pvp` in quick; `bouts`, `moon`, `bonsai` pass | Starvation not re-tested | lead |

## 2. Checks on cf087fc6 (Linux cloud, 4 cores, headless, muted, loopback)

1. `build.py --check`, `--stripcheck`, `smoke.js`, `content_lint.py`: pass.
2. `check.js --quick`: **23/23**, first time, no retries (first full pass since 08; the pins were re-recorded on the owner's decisions listed in section 0, nothing else).
3. `check.js budget`: pass, both tiers (numbers above).
4. `pvp-tick`: pass, pass.
5. Named scenarios: 20 of 20 pass first time (arms, gather, war-look, war-receipts, war-orders, war-gather, war-swap, clan, clan-feud, war-line, war-online, view, hints, bouts, bonsai, moon, lantern-pack, endings, rig-cycle, cutscene). Interrupted raids: PASS war-raid, PASS war-raid-cut, PASS war-cut-open, PASS war-cut-band, PASS war-raiders.
6. Known unsteady: `rig-cycle` (one pass, one fail on this branch and on the clean base, same 557,328-byte jump in video memory).
7. Not run: the whole suite, Windows-only tools, `lantern/qa.js`, `ledger_race.py`, a phone, a second machine, a person.

## 3. Build

Windows playtest build 2701020027, made on Linux, not started on Windows. ZIP SHA-256 `f5bffe38e29e34a02715215deef161912d3dd94becbf256541ba6183a70ed2d5`, PCK `ec08eb6124072a896de4e19b947ae3d187ee7f98811f25a52a80aea7aea89ef6`. Desktop pack booted 360 frames in the Linux release template on an empty profile: exit 0, no error lines. `Playtest.cmd`. Earlier playtests untouched.

## 4. Open for the owner

1. Credits names for the end card.
2. Regent and guards above level 22; Precentor longer; late wild groups; Usurper King (proposals in `docs/p15/camp.md`).
3. Art for the flood ending.
4. Whether the open war's doubling on a host kill matters, given sealed realms are the way forward.

## 5. Three next actions for 16, ranked

1. Re-run quick, budget, `pvp-tick`, `war-swap`, `war-raid-cut` and the Windows-only tools on your machine on cf087fc6; start the 15 zip on Windows with fresh and older saves.
2. Saltcote phone malloc (64.0 of 64): find 1-2 MB honestly before the release candidate, or it will fail by noise.
3. The stand-in body showing before a foe's clothes load, and late captions (reward and level lines crowd out objectives): the two things a first-time player will notice most.

Tokens this turn, estimated: subagents about 1.43M (picks 312k, campaign 364k, look 372k, realm 384k), lead about 0.3M.
