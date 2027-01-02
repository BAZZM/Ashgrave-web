# Handover to Astra: everything since Build 30

**Current assignment** · Follow the [joint phase tracker](JOINT_PLAN.md#phase-tracker) and [post-16 pickup protocol](ROADMAP_HANDOFF.md#current-protocol-after-playtest-16) on `origin/lane/astra-join`. Earlier handovers below are historical.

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


[Live roadmap](ROADMAP.md) | [Handover protocol](ROADMAP_HANDOFF.md) | [Fable 09 brief](FABLE_09.md)

## Playtest 08 • 31 December 2026

[Nightfall, 021e9413061b](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b/docs/PLAYTEST_08.md) on lane/astra-nightfall-08, game source fa696d8f, Windows 2612311255. Reviewed return d8536378 from Fable’s PR 266, identified by 15f53051 on dev. The return watcher was retired. The ZIP and two closed shortcuts are on the Windows Desktop. Use Playtest 08 for an isolated offline save. Keep 07 for rollback. No live merge or release.

- Hood and eyes from the start, stepped scarf, shoulder and noble collar, earned keepsakes, farmer, raider and Gravemaul silhouettes, inlaid felt, ink ridges and varied seated poses. [Before and after](https://github.com/BAZZM/Ashgrave-web/blob/021e9413061b/docs/PLAYTEST_08.md#art-review).
- Press L in Ballusbag and choose The False Bell. Six bells of free solo raid practice, crew and decoy on 1–3, optional banner on B, Enter to continue. Esc returns. C shows the current realm and risk. War remains separate. No test gear crosses to the story.
- Windows clean shutdown fixed. On the extracted game, empty and copied profiles both booted and 48/48 loopback War checks passed, including a forced restart. In a probe, 100 practice runs spent nothing. Roulette paid exactly once and an all-in host completed a hand after the guest left.
- The first web run passed 20/23. Isolated reruns passed both HUD references and the two-player duel (12 attacks, 12 answers), for 22/23 across runs. The only remaining failure is simulated phone video memory. Quarry measured 20.6 and 20.5 MB against 20, tower 18.1 MB twice against 17. The unchanged Fable return measured 21.3 and 18.1 MB at those stops. No pins or limits changed.
- Keep this a private playtest. The friend table still trusts peers. A durable ledger and authoritative settlement are needed before real competition. No full release suite, two-network trial, physical devices, foreground Windows rendering or sound checks. Keep tests muted, headless and off the owner’s desktop.

Next, profile retained images through the Safe quarry encounter and tower transition. Compare with and without a forced duel, keep the existing limits and pins, then rerun affected checks. Continue the [realm plan](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/FACTIONS_NEXT.md) with an authenticated session and server-issued resources. No public server or boosted items. [The Scar Map and The Last Bonsai](https://github.com/BAZZM/Ashgrave-web/blob/1d885491/docs/AFTER_FABLE.md) follow the solo encounter. Leave the rest of the ranked queue intact.

Current window at final checks, about 20% remaining. No active return watcher. Check allowance again before further work.

## Playtest 07 • 31 December 2026

[Combined checkpoint 94f3bb25](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25) on lane/astra-playtest-07 reconstructs desktop 2612310642. [Lantern House only](https://github.com/BAZZM/Ashgrave-web/tree/d02001aa) on lane/astra-lantern-house. Both branch from 9c288250. Review snapshots, no live release. The [native screens and Blender proof](https://github.com/BAZZM/Ashgrave-web/tree/94f3bb25/docs/evidence/07-tables) include a diagnostic profile with 30 garlic.

- Replayed 06 on copied saves with keyboard input. Brannoc allowed leaving without a sale. The blade stayed down through Maren’s hand-in, which paid 30 garlic and opened The First Oath. No continuous victory recorded.
- 07 adds a village L entrance, separate 3D table room, seated modular Heir, peer equipment, four-seat Hold’em, single-zero roulette and optional two-client invitations. Local stakes are saved garlic. Online uses a public, peer-trusted relay. Keep it in isolated playtests. Never open the raw executable for a normal test.
- Robot-tested the rules, L entrance, table selection, return and two Windows profiles playing a hand and shared spin on loopback. In the last paired run stacks were 18/18/24/20, both clients saw black 31 and wallets ended at 47 and 53 from a test balance of 50 each. Build verification passed on both branches. A copied older save booted from the ZIP with zero engine errors. Rebuilt PCK matched SHA-256 de2304041eb6cccaf2c8bcf1ad9f418630891d7ca10a79e32672933bc4c5a340.
- [Act 1 floor](https://github.com/BAZZM/Ashgrave-web/blob/94f3bb25/docs/act1_cost.md) covers quest rewards at both rates. It excludes drops, optional work and combat gains. Next walk from the village to the north road with actual inputs, record defeat, recovery, victory and wallet, and compare supplies with and without a table loss. Verify the full HUD and budget tiers on 07. The two-client test does not establish internet reliability, privacy, recovery or cheat resistance. See docs/HANDOVER_FABLE.md on dev for work assignments.

Fourth version, 30 Dec 2026, 16:35 UTC, written after Build 32 went live. It covers everything since your last work (PRs 117 to 135, merged 21 to 22 Dec, released as Build 30: `main` c3d7240, `dev` f4c2e38), and replaces the version of 29 Dec. The brief that goes with it is `docs/ASTRA_PROMPT.md`. What the last round (29 to 30 Dec) added is in section 5; if you read the first version, start there.

Labels used below: **owner** = the owner decided it. **Claude's pick** = an agent chose it, the owner has not judged it, and it is easy to change. **Robot-tested** = the check bots pass; no person has judged it.

## 1. Where things stand

| | State |
|---|---|
| Live game (`main` 0600f7a8) | **Build 32**, released 30 Dec 2026, 16:23 UTC (PR 258, from commit 562fe05c). https://bazzm.github.io/Ashgrave-web/ (capital A). To roll back: 64aba967, which is Build 31 with the iPhone fix |
| `dev` 470af72b | The same game as live; only these two documents are newer. Work marked "dev" in section 3 was new in Build 32, so it is live now |
| Preview site | https://bazzm.github.io/ashgrave-preview/ at Build 32 |
| Desktop | Windows and Linux builds from `tools/desktop.py`. The owner has a Windows build of Build 32 (30 Dec). The newest published release is still `desktop-v2` (13 Dec), so installed copies have not updated since. Only the owner publishes `desktop-vN` |
| Size since Build 30 | 910 commits, 3,400 files, +215,000 lines; scripts went from 112 to 375 |
| Content now | 176 quests, 15 lands, 8 dungeon halls, 77 weapons in 7 families, 27 wild foes, 22 quest foes, 6 named bands, 162 check scenarios |

**Who does what now.** The Claude project that wrote this has released Build 32 and starts no other work on the game. Everything from here is yours, and your first release is Build 33. Branch from the newest `dev`. Releasing to `main` still needs the owner's yes each time.

**The main risk:** the amount of content has grown far faster than human play. The owner has played parts: the first dungeon halls (too narrow, since widened), group fights (three attackers at once too hard, since eased) and some looks. Nobody is recorded as having played the game from start to finish, and almost nothing that landed on 29 and 30 Dec has been judged by a person. The one verdict so far: the owner tried the new jump, disliked that letting go of Space cut it short, and had that removed (PR 254). Nearly all balance numbers rest on robots, and the quest robot is handed materials, levels and teleports, so a passing quest check does not prove that a player can get there.

## 2. Owner's decisions since your work

1. **Theme: Medieval Ninja Magic** (22 Dec, locked). "Not ash and grave stuff." This overrides the old ash, bone and graves subject matter. Ink outlines and cel shading stay. Looks change first; names and story later, after the owner has played it. Rules: `docs/ART_BIBLE_CEL.md` section 10.
2. **Characters**: original, not boxy, not too colourful, fluid, all in one clean style. No floating diamonds, no torn hems, no hovering bits of outline.
3. **Menus**: no generic square boxes. Paper tells you something, brush ink is an action, cloth is what you own, round seals are buttons (`ink_ui.gd`). The vault reads like a RuneScape bank.
4. **World**: "Rooftops and cliffs": solid things you can climb and stand on.
5. **Clan war belongs in the main game** and aims at old Minecraft factions: land by power, cannons against walls, real loss, secret bases. Real players first, game-run clans fill gaps. Raids on offline clans have no limit on losses. War rewards change looks only.
6. **Groups attack all at once**, with roles, not in turn. Three at once was "quite difficult" for the owner, so the numbers were eased and a TRAINING panel was added to a fight's pause menu.
7. **Halls** must be wide, tall and allow running, 15 to 25 minutes each.
8. **Weapons**: rank (fusing, permanent) is separate from edge (honing, damage only, one step lost when a real player kills you). Larger weapons, own moves per family, Borderlands-like variety.
9. **BOOOKINESS**: the bookier a land, the less colour it has. Calmed lands slip back slowly, never below A BIT BOOKY.
10. **Experience stays at 10x** for testing until the owner says otherwise.
11. **Desktop and Steam first.** Phones only need to keep working.
12. **Do not hold development for a playtest.** Add depth without asking; odd, funny quests are welcome if they look good and are well made.
13. **29 Dec, latest**: speed everything up: playability, physics, a bow that shoots like Minecraft's, new models, and all the ideas still outstanding. Section 5 is the answer to that. On the first new models the owner said "these are looking good by the way" (30 Dec).
14. **Standing limits**: nothing goes to `main`, and no money is spent, without the owner's yes. Renting a server is not approved. Finished work that passes its checks may go into `dev`.

All dated rows are in `docs/DECISIONS.md`. Search it; do not read it whole.

## 3. What changed, by system

### Fights
- Camera frames tall foes whole, under the name panel (PR 136). A spinning killing blow no longer leaves the hero turned (144).
- **Group fights** (148): one beat line for all attackers, at most two blows on the way, roles (striker, archer, healer, hexer), an arrow and number per attacker. `duel_group.gd`, `duel_roles.gd`, `groups.json`, numbers in `Tune.GROUP`. Doc: `GROUP_FIGHTS.md`.
- **Named bands** (198, 213, dev): six camps of three with names, signs and their own way of fighting. Desktop only. `BANDS.md`.
- **Boss tricks** (197, 210, 212, dev): each single boss has one of its own between blows. `BOSS_ACTS.md`.
- Keyboard keys for duels, and gamepad support in the menus. Outside duels the gamepad also has spell and flask (207, dev).
- **Mac** (221, 222, 229, dev): a boss nobody can beat, five rounds, SNOT ROCKET. Any new way to finish a foe must go through `law_event("fell")` and `foe_down`, or he becomes beatable. `MAC.md`.

### Gear
- Armour tiers IV and V (147): Ronin, Fox, Shogun, Raven.
- New families: polearm, chain and sickle, charm staff (157, tuned in 183); scythe (190, dev).
- **Rank and edge** split, 35 modelled hall weapons, new steel shader, generated weapons and armour, 42 procs, move sets per family (190, dev). `GEAR_EFFECTS.md`, `ARMS.md`.
- Themed gear for each hall with effects, fusing and skill-gated doors (150, 151, 159, 165, 167).
- Three one-off quest weapons (194, dev); buy back what you sold (193, dev); the smith asks before spending (182, dev).

### World
- Theme pass on the world, town, title and whole cast, modelled in Blender (140).
- **Solid ground** (141): roofs, walls and rocks hold you; drop attacks. No physics engine is used, on purpose. A climb in each of the six old lands, plus the Delf (153, 156, 161). `solids.gd`.
- **New land to the east and south**: Toffley, the moor and the dale (146), Strid Woods and Saltcote (154), Brimstone Rocks and Malhollow (160), Howarth Edge (169), the Three Nabs with a fell race (170).
- **On dev only**: a second, longer fell race and a times board shared by players (172, 184, 186); Toffley and Saltcote grown into cities, Hawton and Howarth extended (191, 228); the Nowt Sea with a ninja cruiser, rideable griffins and a kraken who knits (188); elflamps lit by drawing signs (189); Neil the Seal, a roaming sleeping boss (187); wayside oddities and byways (199, 218, 225); creatures on the climbs (203, 206, 208); Nance Ord's map posts (195); the archery ground (209); Harry's odd shop (230, 231).
- Corner map and painted full map (145).

### Bow and magic on the land (202, 205, 207, dev)
Visible arrows with arc, draw strength, sticking and pick-up; foes that shoot; slipping out of a duel by Agility. `overworld_shots.gd`, `RANGED.md`. Aiming was reworked on 29 Dec (section 5).

### Dungeon halls
Eight: Still Water, Lantern Vault, Paper Keep, Twelve Below, Old Pine, Hollow Drum, Glass Kiln, and on dev the Midnight Noodle House (200). Puzzles are built from fight moves. Residents, secrets and errands were added on dev (201, 216, 217, 224, 226, 227). `DUNGEONS.md`.

### Clans and war
- Founding, land, walls in four stages, your own saved plans, vault (137, 139, 143). `clan.gd`.
- Raids on your camp and visits to a rival's (142, 181). Since 30 Dec they also run in the normal save on `dev` (section 5).
- A shared online war on a free server run from the owner's PC (`war_host.gd`). **Never tried by real people or on Windows.**
- War names, prices on heads, war-forged finish (181, dev), rival clans with characters (192, dev), clan trades (215, dev).

### Story and guidance
- "The walked-out": eight main-story quests across the east (185, dev).
- One-time hints. The scroll (J) on dev: quests with FOLLOW, land pages with next goals, a tally, famous things (196, 214).
- Ember trail walks round walls in the cities (228, dev).

### Under the hood
- The build is now several packs: core, east, halls, sea, land (desktop), desk, robots. New far-off builders go in the **east** pack, not core.
- **Save fault fixed in Build 32**: in Build 31 a reload lost save keys missing from `Run.defaults()`, such as race times and Howarth's lanterns.
- **Engine crash fixed** (Build 31): Godot 4.5.2 dies when a canvas draws an exact multiple of the item buffer. Keep `item_buffer_size` at 4096.
- Compiled scripts drop their source text to save memory, so nothing may read a script's `source_code`.

## 4. Limits now, and the room left

Gzip MB. The core pack is read from Build 32; the others are the same as in f42c9467, the last full test build.

| Pack | Now | Limit |
|---|---|---|
| Core (first download) | 2.691 | 2.75 (owner) |
| East | 0.347 | 0.35 (Claude's pick) |
| Halls | 0.347 | 0.36 (owner) |
| Land (desktop) | 1.304 | 1.50 (Claude's pick) |
| Sea | 0.796 | 0.80 (Claude's pick) |

Halls, sea and east are full: the next thing for the far lands needs room made first, or the owner's yes to a higher limit. East scripts already ship without spare spaces (`build.py` `close_up`). So are the phone's total download (11.81 of 11.90 measured with PR 245), music (6.8 of 7.0 MB) and the packed sound effects (299.5 of 300 KB); new effects go in `audio/fx/`, which is streamed.

Desktop stops allow 500 draw calls and 64 MB of video memory, with these exceptions:

| Desktop stop | Reading | Limit |
|---|---|---|
| One-on-one fight (`duel-solo`), video | 65.0 MB | 68 MB, **this build only** (was 64) |
| Band fight (`duel-band`), video | 63.0 MB | 68 MB, **this build only** (was 64) |
| Ballusbag (`land-village`), draws | 504 | 560, **this build only** (was 500) |
| Band fight (`duel-band`), draws | 749 | 800 (Claude's pick) |
| Quarry (`land-quarry`), video | | 68 MB |

**The three raises marked "this build only" are the owner's (30 Dec: "Raise both, this build only").** They are not room to build into. "This build" is Build 32. For Build 33, bring the one-on-one fight back under 64 MB and Ballusbag under 500 draws, put the old limits back in `tools/check.js`, or ask the owner again. Phone limits did not change.

Anything that adds textures or figures to a fight has to free some first; readings spread by about 2 MB. Spare levers: idle outfits kept in `mj_figure.gd` `_made` (5 to 9 MB), and packing the town pieces' corners as `regions.gd` `_mesh` does.

## 5. The last round, 29 to 30 Dec: what is new

Ten Claude threads and a few more worked at once, then joined their work in `dev`. The test build before Build 32 passed the 31 checks run on it, with three desktop limits raised for this build only (section 4). Everything here is Claude's design, **robot-tested only**.

| Topic | What the player gets | Where |
|---|---|---|
| Bow (234) | Over-the-shoulder aim with the mouse, full draw, hit mark, shove, arrows that stay in foes, arrows for sale | `bow_feel.gd`, `RANGED.md` |
| Movement and playthings (238) | Forgiving jumps (a tap makes the whole jump), ledge pull-up, landing rolls; the second jump is now learnt; 64 things to kick, seven rope slides, nine drums, the Slippy Stones | `PLAYTHINGS.md` |
| Fair fights (233) | With three or more attackers: more time between blows and a third foe who hangs back; easier after a defeat; breaking a chant makes the party falter | `Tune.GROUP`, `tools/duel_sim.js` |
| Sworn parties (244) | Five named bands with captains for level 25 and up | `groups.json`, check `duel-sworn` |
| Clan war in the normal save (235, 241) | Raids after 20 minutes of play, two rival bands with camps that grow and that raid each other, your own cannon, five quests, banners as prizes, hired guards | `feud.gd`, `CLAN_WAR_STORY.md` |
| Looks of the land (237) | New skies, 160 buildings and landmarks at spots in every region (desktop) | `game/land/regions.gd`, `ART_BIBLE_CEL.md` section 11 |
| Models (239) | 12 creatures, 8 hall masters, 7 hall sets, 14 weapons, 7 bows, 12 townsfolk, five tower masters; bows show in duels | `tools/parts/make/PARTS.md` |
| Sound (236) | Five pieces of music, a bed of ambience for each far land, 38 effects | `tools/audio/CONTRACT.md` |
| Easier to play (243, 247) | All 159 quests of the time read against the code; two story locks fixed; the tower gate offers your highest stair, and the last stair stays shut until "A Keeper" opens; clearer talk, menus and quest page | `docs/story/`, `quests.gd` |
| Hawton and Howarth (242) | A sheep trial, a midnight paper round, best-times boards, six quests, 11 street props | `flock.gd`, `paper_round.gd` |
| Toffley and Saltcote games (250) | A river crossing on floats in Toffley and a dye rush in Saltcote, with six quests | `crossing.gd`, `dye_rush.gd`, `CITIES.md` |
| Bag (240) | Smithed tools and oils now show in the bag | `world_hud_bag.gd` |
| Loot and rewards (245) | Paid rematches with 12 bosses at Old Sumi's ring, the Sumi set, meals and charms, three hunts to choose from, 15 marked foes, skill milestones | `BOUTS.md`, `MAKING.md`, `HUNTS.md` |
| Speed (246) | Laptop frame at 1080p, the King's keep about 40 to 21 ms and the Delf about 41 to 12; a Smooth setting | `PERF_BUDGET.md`, "What a desktop frame costs" |
| Rolling barrels (248) | A barrel at speed knocks a wild foe back and dazes it | `play_loose.gd`, `Tune.BOWL` |
| People (249) | 18 people at the new buildings, eight with a small job | `ODD_JOBS.md` |
| Modelled climbs (desktop) | The six old climbs, Brimstone and Malhollow, Harry's cart, the archery ground's bell gate | `tools/land_parts.py` |

Nothing from the round was left out.

**Open PRs that need no work:** 187, 190, 212 and 225 show as open, but their work is already in `dev` (it was merged by hand). 116 is replaced by this file. They can be closed with the owner's yes.

**A branch to leave alone:** `claude/project-thread-b4ckei` holds the Blender source models (about 1,950 files). Take single pieces from it; never merge it whole.

## 6. Known problems and gaps

**Needs a person**
- A full play from a new save, all eight halls by hand, the online war with friends, and the iPhone fix on a real phone.
- Everything in section 5. Most in doubt: how the bow and the ledge pull-up feel, whether three attackers are now fair, whether raids at 20 minutes are welcome or a nuisance, and all the sound, which nobody has ever listened to.
- The gamepad's right-stick aim for the bow, and the desktop app's 3D DETAIL setting (246), have never been run.
- The owner changed TRAINING numbers in some copy of the game, but they were never found. If the owner sends a `TRAIN …` line, fold it into `Tune.GROUP` and match `war_rules.gd` `RAID.beat`.

**Design**
- An execution takes a fixed share of a foe's health, so a fight lasts as many posture breaks as it needs and fights tend to feel alike. Raising health barely changes length. Better blades now add up to 35% to that share (`Tune.EXEC_MIGHT`).
- At 10x experience the early tiers pass in a few fights, so tuning done now does not describe the final game.
- Boons, honing, rematches and re-forging are the lasting garlic sinks. The last two are new (245) and their prices are judged by numbers only.
- A defeat on the land sends you to the hearth in Ballusbag from anywhere (`overworld_duels.gd`, `Land.START`). From the far east that is a very long walk back.
- The scroll offered 18 to 21 pages of quests in the middle and late game when played by hand on 29 Dec. It now puts the main story first, but the number of side quests has grown again.
- The first fights and Act 1 of a new save have been played by the robot only. The hand play covered the first talks in town and parts of two mid-game saves.
- Howarth and Hawton have no tune of their own, and named bosses share one.
- A Sister Maren quest still open when the player takes the flood ending can never be finished.
- Names and story still mix the old ash theme with the new one. This waits for the owner.

**Technical**
- `duel.gd` is 2,167 lines and still mixes rules with presentation. `tools/check.js` is 4,464 lines.
- One run in seven of `shots` crashed with "function signature mismatch" on 29 Dec. The cause is unknown.
- **Three checks fail on Build 32's own commit.** Two were faults in the check and are corrected on dev; `perf-soak` is a real reading over its limit. The full list is `BUILD32_RELEASE_LOG.md`, given with this file.
  - `rig-cycle` (land to tower and back), corrected: Ballusbag has more townsfolk to dress, so it now has 360 s. Video memory flips between two values from visit to visit (43.20 and 43.33 MB) and nothing else moves over twelve changes, so it now compares visits 3 and 7, not 3 and 5.
  - `home-quests`, corrected: the robot now goes round the back of Hawton's inn on its way to Tick, as it does in `towns-quests`.
  - `perf-soak`, open: video memory peaks at 59.3 MB with the menus open over the land, and the ceiling is 57 (the owner's, 23 Dec). It is flat over five journeys, so not a leak. Trim the menus or ask the owner for a new ceiling.
- Checks that fail or wobble without your change: `pvp-tick`, `duel-slam` and `procs` (chance, or a busy machine: run them alone), `boss-acts` (the robot never dodges the Peregrine's dive).
- Figures are now the largest part of a desktop frame: hiding them saved 10 to 13 of about 25 ms on the owner's laptop. Next ideas: draw a figure's shade and ink line from one bent mesh, and pose far figures every second frame.
- Phone `land-quarry` memory sits at its limit and flips between runs.
- Many branches touching the same one-line JSON files (`mod_manifest.json`, `rig.json`, `art.json`) conflict. Merge those by key with a script, never as text.

**Waiting on the owner:** publishing `desktop-v3`, an always-on server, the season length for war, whether land bosses need skill levels, the names and story pass, and whether arrows may hurt other players.

## 7. Rules that still hold

- No Godot editor. Scripts are plain text packed by `tools/build.py`. No `class_name` on new scripts. Materials only through `mats.gd`.
- Desktop-only code is loaded with `load()`, never `preload`. Test robots too.
- Two scripts must not name each other: the engine then never frees either one's text.
- Never leave an `await` holding meshes on a node that can be freed: Godot leaks them.
- `STEP_` numbers in `overworld_terrain.gd` must be unique. A clash gives no error; a region just disappears.
- Old saves must load, and online messages must stay readable by older builds.
- Every source change is committed with its rebuilt packs and `index.html`. On a pack conflict, take dev's side, delete the stale pack files and rebuild.
- `git rm --cached` old pack files after a merge; `build.py --check` does not catch extras.
- After adding any place to the land, run `tools/region_plan.py` again: it moves the 160 buildings off it.
- Anything that changes in `world_hud_explore.gd` `draw_still` needs its value in `tend`'s key, or it shows stale (246).
- Do not rebuild the packs while `check.js` runs: it serves the same files.
- Test pages must pass `?relay=ws://127.0.0.1:1`, or they reach the public relays.
- This repository is public. Commit no personal details, private photos or keys.

## Playtest 06 • 31 December 02:49 GMT

Current desktop checkpoint 06 supersedes 05. Preview33 includes the new village changes on opening draft #264 at 2ffa138b. The web pack on open33 passed build verification. The Windows ZIP loaded the copied older save and exited with zero engine errors. Unpacked pack matched. No live release.

On 05, real keyboard input on a copied opening save reached Brannoc and Sister Wren, returned to Maren, completed The Thirty-First for 30 garlic and accepted The First Oath. E through the smith dialogue forced the shop. A rank refresh also brought the blade back mid-talk. Version 06 adds Take my leave alongside trade when the smith has no other choice, defers the appearance refresh during talk, and eases the camera sideways when speakers overlap.

Next verify those changes in 06. Use test copies only. work/evidence33/saves/q03.json is before Brannoc, back6.json before Maren, north6.json after accepting The First Oath. Rebuild web in preview33 before using work/journey06.cjs. The northern approach caught the hero against houses and posts. Continue the walk to combat, defeat, recovery, reward and the next objective, then prioritize remaining Build 33 items. No post-change visual replay or continuous victory yet. Preserve 06 and aim for 07. The 06:24 GMT one-time automation was requested for the full remaining plan. At least 94% used at last check. Keep tool output narrow.

## Build 33 working handover • 31 Dec 2026, 02:14 UTC

**Playtest 05 is the current offline checkpoint.** Build 32 remains live. The new Windows archive, desktop shortcut and earlier checkpoints are separate. The current test launcher enables the modular cast and keeps saves in a local Playtest directory. Do not publish, merge to live or bump the build number without owner approval.

- Read BUILD33.md and LEDGER.md. Playtest 05 is a local integration on dev 9c288250. Refresh refs before starting another topic. The tracking draft is #256 on lane/astra-join. Existing drafts cover ember distance (#257), Hawton (#261), tooling (#262), town cost and the outfit cache (#263), opening and HUD (#264), and combat feedback (#265).
- The Windows package includes the gameplay changes from #265 at 0e8af4ad. Commit a1dbf60f adds only the two existing mastery values to the test reference and related evidence. The archive passed startup on a copied older save and three isolated fights including a loss. The launcher and ZIP are in outputs under BONSAI-44-Astra-Playtest-05. The portable version remains marked Build 32.
- Resolved the HUD issue. The reviewed title reference on bf9ff3ba was compared against 136 images. Only the four title screens changed visibly. Combined default and classic checks passed exactly. No looser comparisons. On #265 build check and smoke passed. Initial quick 21/23. Isolated content and HUD retries on the stock renderer passed 2/2. The preservation report still lists two constants and the run script where they were extracted. No original content entry or existing rule changed value.
- Integrate by rebuilding all packs from joined sources. Preserve both title and mastery references and the two town scene references. When combining the runner split with the town changes, carry the restored thresholds into tools/check/budget.js. The local preview is not a release checkout. Never commit QA saves, diagnostic harnesses or personal folders.
- Next, complete the ordinary Maren to Brannoc route through the first fight, reward and next goal on web and Windows. Check a loss and recovery. Use copied saves, no grants and a local or disabled relay. A real route is still needed even though standalone battle checks passed. Physical phone and controller checks, economy and level curves, the eight-encounter pass and the full story are open. See the checklist for remaining Step 0 gaps.
- Last usage check showed about 42% remaining. Reserve it for the owner. Next job estimate 14k with a 24k cap. Use small logs and thumbnails, avoid repeat runs on equivalent inputs and check usage at milestones. This one-time scheduled continuation has ended.
