# Handover to Astra: everything since Build 30

Written 29 Dec 2026, 23:00 UTC, from `dev` = `579167c1`. It covers the changes since your last work (PRs 117 to 135, merged 21 to 22 Dec, released as Build 30: `main` c3d7240, `dev` f4c2e38). It replaces `docs/HANDOVER.md` from PR 116. The brief that goes with it is `docs/ASTRA_PROMPT.md`.

Labels used below: **owner** = the owner decided it. **Claude's pick** = an agent chose it, the owner has not judged it, and it is easy to change. **Robot-tested** = the check bots pass; no person has judged it.

## 1. Where things stand

| | State |
|---|---|
| Live game (`main` 64aba967) | **Build 31**, released 24 Dec (PRs 136 to 170), plus one iPhone full-screen fix (PR 219, 29 Dec). https://bazzm.github.io/Ashgrave-web/ (capital A) |
| `dev` 579167c1 | **413 commits ahead of live.** Everything in section 3 marked "dev" is not live. `run.gd` still says `BUILD := 31`, so bump it for the next release |
| Preview site | https://bazzm.github.io/ashgrave-preview/ at dev 0c234970, one limits-only commit behind dev |
| Desktop | Windows and Linux builds from `tools/desktop.py`. The newest published release is still `desktop-v2` (13 Dec), so installed copies have not updated since. Only the owner publishes `desktop-vN` |
| Size since Build 30 | about 700 commits, 2,670 files, +166,000 lines; scripts went from 112 to 310 (about 120,000 lines) |
| Content now | 159 quests, 15 lands, 8 dungeon halls, 69 weapons in 7 families, 27 wild foes, 22 quest foes, 6 named bands, 145 check scenarios |

**The main risk:** the amount of content has grown far faster than human play. The owner has played parts: the first dungeon halls (too narrow, since widened), group fights (three attackers at once too hard, since eased) and some looks. Nobody is recorded as having played the game from start to finish. Nearly all balance numbers rest on robots, and the quest robot is handed materials, levels and teleports, so a passing quest check does not prove that a player can get there.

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
13. **29 Dec, latest**: speed everything up: playability, physics, a bow that shoots like Minecraft's, new models, and all the ideas still outstanding.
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
Visible arrows with arc, draw strength, sticking and pick-up; foes that shoot; slipping out of a duel by Agility. `overworld_shots.gd`, `RANGED.md`. It is being reworked now (section 5).

### Dungeon halls
Eight: Still Water, Lantern Vault, Paper Keep, Twelve Below, Old Pine, Hollow Drum, Glass Kiln, and on dev the Midnight Noodle House (200). Puzzles are built from fight moves. Residents, secrets and errands were added on dev (201, 216, 217, 224, 226, 227). `DUNGEONS.md`.

### Clans and war
- Founding, land, walls in four stages, your own saved plans, vault (137, 139, 143). `clan.gd`.
- Raids on your camp and visits to a rival's (142, 181). In `dev` these still run only on the `--start=raid` test save.
- A shared online war on a free server run from the owner's PC (`war_host.gd`). **Never tried by real people or on Windows.**
- War names, prices on heads, war-forged finish (181, dev), rival clans with characters (192, dev), clan trades (215, dev).

### Story and guidance
- "The walked-out": eight main-story quests across the east (185, dev).
- One-time hints. The scroll (J) on dev: quests with FOLLOW, land pages with next goals, a tally, famous things (196, 214).
- Ember trail walks round walls in the cities (228, dev).

### Under the hood
- The build is now several packs: core, east, halls, sea, land (desktop), desk, robots. New far-off builders go in the **east** pack, not core.
- **Save fault fixed on dev, still live in Build 31**: a reload lost save keys missing from `Run.defaults()`, such as race times and Howarth's lanterns. This is a good reason to release.
- **Engine crash fixed** (Build 31): Godot 4.5.2 dies when a canvas draws an exact multiple of the item buffer. Keep `item_buffer_size` at 4096.
- Compiled scripts drop their source text to save memory, so nothing may read a script's `source_code`.

## 4. Limits now, and the room left

Gzip MB, read from the packs at 579167c1.

| Pack | Now | Limit |
|---|---|---|
| Core (first download) | 2.635 | 2.75 (owner) |
| East | 0.266 | 0.35 (Claude's pick) |
| Halls | 0.347 | 0.36 (owner) |
| Land (desktop) | 1.239 | 1.50 (Claude's pick) |
| Sea | 0.795 | 0.80 (Claude's pick) |

Halls and sea are full. Desktop stops allow 500 draw calls and 64 MB of video memory (800 draws at the band fight, 68 MB at the quarry). `duel-solo` sits within about 2 MB of its video limit. The ten branches below were promised the east and land room, so measure again after they land.

## 5. Work in progress: do not redo it

Ten Claude threads started at 22:39 UTC on 29 Dec. Claude's weekly allowance may stop them before 30 Dec 23:00 UTC. State read at about 22:55 UTC:

| Topic | Branch (`claude/project-thread-…`) | State |
|---|---|---|
| Bow like Minecraft's | `45k09t` | Pushed: shoulder aim, shove, hit mark, lodged arrows, ammo for old saves. Next: play it in a browser, then PR |
| New models | `0jayl8` | Pushed: Blender tools that run without the laptop. Ranking the weakest shapes |
| Sound and music | `rqmmvo` | Pushed: 5 pieces, 11 ambience beds, 38 effects. Next: place them. Nobody has heard them |
| Raids in the normal save | `do12h2` | Pushed as work in progress: `feud.gd`, own cannon, Dunn's five quests. Not played |
| Movement and physics | not pushed yet | Ledge pull-up, short and full jumps, landing rolls, rope slides, breakables, a new use for the Slippy Stones |
| Fair fights | not pushed yet | Over 700 robot fights measured. The families came out close and stay as they are. Working on three attackers and on healer chants |
| Easier to play | not pushed yet | Playing a new save from the title through Act 1 |
| Dressing every region | not pushed yet | Early finding: places look good, the open land between them is bare |
| Hawton and Howarth streets | not pushed yet | Rebuilding 11 street props lost with an earlier machine; a sheep trial and a paper round |
| Loot and rewards | not pushed yet | Boss rematches with ranks, a new ink set, chosen meals, chosen hunts, gathering milestones |

Find branches pushed later with:
`git fetch && git for-each-ref --sort=-committerdate --count=20 refs/remotes/origin`

**Open PRs that need no work:** 187, 190, 212 and 225 show as open, but their work is already in `dev` (it was merged by hand). 116 is replaced by this file. They can be closed with the owner's yes.

**A branch to leave alone:** `claude/project-thread-b4ckei` holds the Blender source models (about 1,950 files). Take single pieces from it; never merge it whole.

## 6. Known problems and gaps

**Needs a person**
- A full play from a new save, all eight halls by hand, every new sound, the online war with friends, and the iPhone fix on a real phone.
- The owner changed TRAINING numbers in some copy of the game, but they were never found. If the owner sends a `TRAIN …` line, fold it into `Tune.GROUP` and match `war_rules.gd` `RAID.beat`.

**Design**
- An execution takes a fixed share of a foe's health, so a fight lasts as many posture breaks as it needs and fights tend to feel alike. Raising health barely changes length. Better blades now add up to 35% to that share (`Tune.EXEC_MIGHT`).
- At 10x experience the early tiers pass in a few fights, so tuning done now does not describe the final game.
- Boons and honing are the lasting garlic and cinder sinks; late garlic has little else to buy.
- The hand play-test of 24 Dec found that a defeat anywhere in the east sends you back to Ballusbag. Check whether that is still true.
- Names and story still mix the old ash theme with the new one. This waits for the owner.

**Technical**
- `duel.gd` is 2,142 lines and still mixes rules with presentation. `tools/check.js` is 4,166 lines.
- `pvp-tick` failed twice on one branch on 28 Dec and was not traced.
- Phone `land-quarry` memory sits at its limit and flips between runs.
- Many branches touching the same one-line JSON files (`mod_manifest.json`, `rig.json`, `art.json`) conflict. Merge those by key with a script, never as text.

**Waiting on the owner:** the next live release (Build 32), publishing `desktop-v3`, an always-on server, the season length for war, whether land bosses need skill levels, and the names and story pass.

## 7. Rules that still hold

- No Godot editor. Scripts are plain text packed by `tools/build.py`. No `class_name` on new scripts. Materials only through `mats.gd`.
- Desktop-only code is loaded with `load()`, never `preload`. Test robots too.
- Two scripts must not name each other: the engine then never frees either one's text.
- Never leave an `await` holding meshes on a node that can be freed: Godot leaks them.
- `STEP_` numbers in `overworld_terrain.gd` must be unique. A clash gives no error; a region just disappears.
- Old saves must load, and online messages must stay readable by older builds.
- Every source change is committed with its rebuilt packs and `index.html`. On a pack conflict, take dev's side, delete the stale pack files and rebuild.
- `git rm --cached` old pack files after a merge; `build.py --check` does not catch extras.
- Test pages must pass `?relay=ws://127.0.0.1:1`, or they reach the public relays.
- This repository is public. Commit no personal details, private photos or keys.
