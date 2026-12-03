# Visual audit: screenshots of `dev` (Build 20)

Pictures are JPEG q85, 1266x585 (an 844x390 phone window at device scale 1.5), taken in headless Chromium with software GL (lighting and frame timing may differ a little from a real GPU). Fresh profile, dead relay. Retake any one with `node tools/audit/audit.js <name>` (writes `docs/audit/shots/<name>.jpg`); the tables give the game arguments each uses (see `tools/audit/jobs.js` and the header of `tools/audit/audit.js`). Rig pictures need `python3 tools/build.py --looktest` first (never commit that build).

"nohud" = HUD hidden by the golden-shot tooling; there is no other way to hide it without changing game code. Everything else shows the HUD, as played. Land pictures are by day only (see the end).


## Land

| File | What | Quality | Game args |
|---|---|---|---|
| `land-01-hearthvale-wide-nohud.jpg` | Hearthvale (village), fixed low camera behind the hero, houses and hearth ahead, daylight. Called "wide", but the golden camera is only 2 m up: it is the widest village view the shot tooling has. | full (default) | `--golden=g3-hearthvale` |
| `land-02-meadows-wide-nohud.jpg` | The Meadows (south of the village), fixed camera, houses far off. | full (default) | `--golden=g4a-hearthvale` |
| `land-03-greywood-wide-nohud.jpg` | Greywood forest, deciduous trees, fixed camera. | full (default) | `--golden=g3-greywood` |
| `land-03b-greywood-conifers-nohud.jpg` | Greywood conifer zone (west), fixed camera. | full (default) | `--golden=g4a-conifer` |
| `land-07-ashlands-wide-nohud.jpg` | The Ashlands with the tower and its gate ahead, fixed camera. | full (default) | `--golden=g3-ashlands` |
| `land-08-lake-shore-nohud.jpg` | Lake / water edge, low camera across the water (no hero in frame). | full (default) | `--golden=g3-water` |
| `land-09-tower-road-wide-nohud.jpg` | The only truly wide view: the road north across the meadow to the tower, hero small in frame. | full (default) | `--golden=road-wide` |
| `land-02b-meadows-graze-nohud.jpg` | Meadow ground at a grazing camera angle (terrain read). | full (default) | `--golden=terrain-graze` |
| `land-01b-village-wall-nohud.jpg` | Close-up of a village house wall (no hero). | full (default) | `--golden=wall-close` |
| `land-01c-trail-nohud.jpg` | Dirt trail towards the tower with a deer on the left (beast). | full (default) | `--golden=g3-trail` |
| `land-01-hearthvale-play.jpg` | Hearthvale at normal play distance, HUD on; Hearth brazier and Elder Maren (villager) visible. The region-name banner is fading in. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `land-02-meadows-play.jpg` | The Meadows at play distance, HUD on, marigold pick-ups, a deer in the distance. Region banner showing. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=20,-30` |
| `land-03-greywood-play.jpg` | Greywood at play distance, HUD on; a tree fills the upper frame. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=-110,30` |
| `land-04-mirefen-play.jpg` | Mirefen (marsh) at play distance, HUD on; a Wight stands ahead. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=-60,120` |
| `land-05-scar-play.jpg` | The Scar (quarry) at play distance, HUD on, iron rocks and brutes ahead. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=205,30` |
| `land-06-ruins-play.jpg` | The Old Ruins at play distance, HUD on, Keepers ahead, ashwood tree on the left. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=150,-170` |
| `land-07-ashlands-play.jpg` | The Ashlands at play distance, HUD on, tower and pyre guards ahead. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,-165` |
| `land-08-lake-shore-play.jpg` | Fisher's camp by the lake, HUD on; deer and the fisher's fire. Banner says The Meadows (the lake lies in that biome). | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=82,108` |
| `land-09-tower-gate-play.jpg` | The tower gate, HUD on, "The Ashgrave" door label. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,-200` |

## Tower interior

| File | What | Quality | Game args |
|---|---|---|---|
| `tower-01-tier1.jpg` | Tower tier 1 "Ash Gate" interior, hero walking, HUD on, Ash Thrall ahead. | full (default) | `--shot=/tmp/none.png --shot-when=world --floor=1` |
| `tower-02-tier2.jpg` | Tower tier 2 "The Cisterns". | full (default) | `--shot=/tmp/none.png --shot-when=world --floor=2` |
| `tower-03-tier3.jpg` | Tower tier 3 "The Foundry". | full (default) | `--shot=/tmp/none.png --shot-when=world --floor=3` |
| `tower-04-tier4.jpg` | Tower tier 4 "The Rookery" (open maze view). | full (default) | `--shot=/tmp/none.png --shot-when=world --floor=4` |
| `tower-05-tier5.jpg` | Tower tier 5 "The Pyre Court". | full (default) | `--shot=/tmp/none.png --shot-when=world --floor=5` |
| `tower-06-hall-nohud.jpg` | Tower hall and corridor by torch light, HUD hidden (golden tower-hall). | full (default) | `--golden=tower-hall` |

## Duel

| File | What | Quality | Game args |
|---|---|---|---|
| `duel-01-windup-hud.jpg` | Arena duel, enemy windup with its tell (orange ring and arrow), full duel HUD. Field Thrall. | full (default) | `--golden=duel-hud` |
| `duel-02-windup-nohud.jpg` | Same moment, HUD hidden. | full (default) | `--golden=duel-mid` |
| `duel-03-execute-moment.jpg` | The "swipe to finish" moment (posture broken; the bot is held by --hold). | full (default) | `--autoplay=x --wild=thrall --hold=exec,fin` |
| `duel-04-finisher.jpg` | Finisher close-up with the thrall's dying line. | full (default) | `--autoplay=x --wild=thrall --hold=exec,fin` |
| `duel-06-result-win.jpg` | Victory result screen (phone size). | full (default) | `--shot=/tmp/none.png --shot-when=result --wild=thrall` |
| `duel-tower-03-execute-guardian.jpg` | Tower guardian (Cinder Warden, floor 1): "swipe to execute" prompt. | full (default) | `--autoplay=x --kind=guardian --floor=1 --hold=exec,fin` |
| `duel-tower-06-guardian-finisher.jpg` | Tower guardian finisher / death burst. | full (default) | `--autoplay=x --kind=guardian --floor=1 --skills=30` |
| `duel-08-pause.jpg` | Pause menu in a duel (guide arrows, sound, combo list). | full (default) | `--golden=duel-hud` |

## Characters

| File | What | Quality | Game args |
|---|---|---|---|
| `hero-starting-gear.jpg` | Hero in starting gear (iron longsword, default helm and shield), three-quarter view, HUD hidden. | full (default) | `--golden=r2-gear --goldequip=` |
| `hero-front-close-starting.jpg` | Hero close-up from the front, starting gear. | full (default) | `--golden=hero-close` |
| `hero-gear-warden-plate.jpg` | Hero in Warden's plate, Watcher's helm, tower shield, Pyre greatsword. | full (default) | `--golden=r2-gear --goldequip=wardens_plate,watchers_helm,tower_shield,pyre_greatsword` |
| `hero-gear-duelist-leathers.jpg` | Hero in Duelist's leathers, hood, buckler, Twin Fangs. | full (default) | `--golden=r2-gear --goldequip=duelists_leathers,duelists_hood,buckler,twin_fangs` |
| `hero-gear-hunter-bow.jpg` | Hero with Hunter's Bow equipped; no bow is visible on the hero in the overworld. | full (default) | `--golden=r2-gear --goldequip=hunters_bow` |
| `foe-thrall.jpg` | Wild foe "thrall" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=thrall` |
| `foe-bandit.jpg` | Wild foe "bandit" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=bandit` |
| `foe-wight.jpg` | Wild foe "wight" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=wight` |
| `foe-brute.jpg` | Wild foe "brute" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=brute` |
| `foe-keeper.jpg` | Wild foe "keeper" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=keeper` |
| `foe-poacher.jpg` | Wild foe "poacher" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=poacher` |
| `foe-hexer.jpg` | Wild foe "hexer" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=hexer` |
| `foe-seer.jpg` | Wild foe "seer" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=seer` |
| `foe-pyre.jpg` | Wild foe "pyre" at its windup, arena, HUD hidden. | full (default) | `--golden=duel-mid --wild=pyre` |
| `tower-foe-lesser.jpg` | Tower lesser encounter, floor 1, at its windup (arena, HUD hidden). | full (default) | `--golden=duel-mid --kind=lesser --floor=1` |
| `tower-foe-elite.jpg` | Tower elite, floor 1. | full (default) | `--golden=duel-mid --kind=elite --floor=1` |
| `tower-foe-guardian-f1.jpg` | Tower guardian, floor 1. | full (default) | `--golden=duel-mid --kind=guardian --floor=1` |
| `tower-foe-lesser-f4.jpg` | Tower lesser, floor 4. | full (default) | `--golden=duel-mid --kind=lesser --floor=4` |
| `tower-foe-elite-f4.jpg` | Tower elite, floor 4. | full (default) | `--golden=duel-mid --kind=elite --floor=4` |
| `tower-foe-guardian-f3.jpg` | Tower guardian, floor 3. | full (default) | `--golden=duel-mid --kind=guardian --floor=3` |
| `tower-foe-boss-f5.jpg` | Floor-5 guardian: the boss look (horned, cape, large blade). | full (default) | `--golden=duel-mid --kind=guardian --floor=5` |
| `rig-01-knight-skeleton-wide.jpg` | Rigged KayKit knight and skeleton warrior in a dungeon test set (look-test build only). | full (default) | `--looktest=wide` |
| `rig-04-knight-swing.jpg` | Same set with the swing animation. | full (default) | `--looktest=swing` |
| `rig-05-hero-as-rig-village.jpg` | Hero drawn as the rigged knight (--rig) in the village. | full (default) | `--golden=r2-stand --rig` |
| `rig-06-hero-as-rig-gear.jpg` | Rig hero with warden gear. | full (default) | `--golden=r2-gear --rig --goldequip=wardens_plate,watchers_helm,tower_shield,pyre_greatsword` |

## Menus

| File | What | Quality | Game args |
|---|---|---|---|
| `menu-00-title.jpg` | Title screen. | full (default) | `(none: title screen)` |
| `menu-bag.jpg` | Bag / gear screen. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `menu-map.jpg` | Map screen (QUALITY and UNSTUCK buttons top right). | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `menu-skills.jpg` | Skills screen. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `menu-quests.jpg` | Quests / journal. | full (default) | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `menu-shop.jpg` | The Smith shop (shown from the tower scene). | full (default) | `--shot=/tmp/none.png --shot-when=shop --floor=1` |
| `menu-dialogue.jpg` | Dialogue box (Elder Maren). | full (default) | `--shot=/tmp/none.png --shot-when=talk --at=0,36` |
| `menu-craft.jpg` | Crafting (smithing). | full (default) | `--shot=/tmp/none.png --shot-when=craft --at=0,36` |
| `menu-players.jpg` | Players list (offline relay message). | full (default) | `--shot=/tmp/none.png --shot-when=players --at=0,36` |
| `menu-perks.jpg` | Perks screen. | full (default) | `--shot=/tmp/none.png --shot-when=perks --at=0,36` |

## Quality (Full vs Safe)

| File | What | Quality | Game args |
|---|---|---|---|
| `quality-village-full.jpg` | Village at Full quality. | full | `--golden=g3-hearthvale` |
| `quality-village-safe.jpg` | Same at Safe quality. | safe | `--golden=g3-hearthvale` |
| `quality-duel-full.jpg` | Duel windup at Full. | full | `--golden=duel-mid` |
| `quality-duel-safe.jpg` | Duel windup at Safe. | safe | `--golden=duel-mid` |

Duel pictures duel-09, duel-10, duel-11, duel-land-01 and duel-land-02 are burst frames picked by eye: `node tools/audit/audit.js --out=DIR --burst=6 --gap=1200 burst-duel-land burst-duel-arena-bandit`.


## Desktop

Device scale 1: `node tools/audit/audit.js --set=desktop --vp=1920x1080 --scale=1 --prefix=desktop-1920-` and `--vp=817x645 --prefix=desktop-817-` (jobs in `tools/audit/jobs_desktop.js`). The owner's own desktop shots are in `docs/audit/owner/`.

| File | Window | What | Game args |
|---|---|---|---|
| `desktop-1920-01-village-play.jpg` | 1920x1080 | Village at play distance, HUD on. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `desktop-1920-02-greywood-play.jpg` | 1920x1080 | Greywood at play distance, HUD on. | `--shot=/tmp/none.png --shot-when=pvp --at=-110,30` |
| `desktop-1920-03-duel-stance.jpg` | 1920x1080 | Duel vs Greywood Bandit, opening. | `--autoplay=idle --wild=bandit` |
| `desktop-1920-04-duel-strike.jpg` | 1920x1080 | Duel vs Bandit at the strike (blade extended; no orange trail seen). | `--autoplay=idle --wild=bandit` |
| `desktop-1920-05-result-victory.jpg` | 1920x1080 | Victory result screen. | `--shot=/tmp/none.png --shot-when=result --wild=thrall` |
| `desktop-1920-06-map.jpg` | 1920x1080 | Map screen. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `desktop-1920-07-bag.jpg` | 1920x1080 | Bag screen. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `desktop-817-01-village-play.jpg` | 817x645 | Village at play distance, HUD on. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `desktop-817-02-greywood-play.jpg` | 817x645 | Greywood at play distance, HUD on. | `--shot=/tmp/none.png --shot-when=pvp --at=-110,30` |
| `desktop-817-03-duel-stance.jpg` | 817x645 | Duel vs Greywood Bandit, opening. | `--autoplay=idle --wild=bandit` |
| `desktop-817-04-duel-strike.jpg` | 817x645 | Duel vs Bandit at the strike (blade extended; no orange trail seen). | `--autoplay=idle --wild=bandit` |
| `desktop-817-05-result-victory.jpg` | 817x645 | Victory result screen. | `--shot=/tmp/none.png --shot-when=result --wild=thrall` |
| `desktop-817-06-map.jpg` | 817x645 | Map screen. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |
| `desktop-817-07-bag.jpg` | 817x645 | Bag screen. | `--shot=/tmp/none.png --shot-when=pvp --at=0,36` |

### Desktop observations (visible in the pictures above)

- 817x645 duels (`desktop-817-03/04`): the hero is cropped off the left edge (the head and shoulders are cut) and the potion and dodge touch buttons sit on top of it; the enemy name at the top of the HUD is partly cut off ("GREYWOOD" is missing above "BANDIT"). The block, dodge and surge circles are phone-sized over the scene.
- 817x645 victory (`desktop-817-05`) and bag (`desktop-817-07`): the hero stands cropped against the left edge. The map (`desktop-817-06`) has its title and the QUALITY/UNSTUCK buttons pushed up against the top edge of the window.
- 1920x1080 duels: the hero is still cropped at the left edge of the frame and the touch circles are drawn at phone size in the corners, so the scene is not centred for a wide window. The map is a small panel in a wide empty frame.
- Land at both sizes (`desktop-*-01/02`): the virtual joystick and the DASH button are drawn over the scene as on a phone; the top-left stats and the button row are small at 1920.
- The orange swing trail (large flat orange diamonds) was not caught in any frame: the strike frames show the blade extended without it. Software rendering at a few frames a second probably does not produce the long gaps between frames that make the trail quads huge, so this audit cannot confirm or refute the owner's picture (`docs/audit/owner/README.md`). The finisher and win bursts do show large flat cream squares as particles (`duel-06-result-win` before the result screen, `duel-tower-06-guardian-finisher`).

## Not captured

- Hit landing: no frame caught the instant a blow lands (software rendering is too slow to time it); `duel-11` is the aftermath. Duel `--hold=stun` never triggered, so no posture-stun frame.
- A land duel's execute moment, finisher and result: land duels run without the bot (the overworld turns `--autoplay` into an arena duel), so these exist for the arena only (`duel-03/04/06`, `duel-tower-03/06`).
- Defeat result screen: the lose result did not show in time; the victory result is `duel-06`.
- True wide establishing views for the Meadows, Mirefen, the Scar, the Old Ruins and the tower gate: the wide views come from the fixed "golden" cameras, which exist only for the village, Meadows (two), Greywood (two), Ashlands, the lake and the road to the tower. The other regions have only the play-distance view. Mirefen, the Scar and the Old Ruins have no HUD-free picture at all.
- A HUD-free tower or land duel is only the windup moments (golden duel-mid); no HUD-free execute, finisher or result.
- Day versus dusk or night: the golden shots fix daylight, and the game has no argument that sets the time of day for the normal follow camera. Not captured.
- Rig: the committed pack does not hold the KayKit rig (confirmed: `--looktest=rig-shots` reports "not in this pack"). The rig pictures were taken from a throwaway `build.py --looktest` pack, then the repo was restored. `rig-02` (knight close) and `rig-03` (skeleton close) did not capture (the headless page stalled on the screenshot); `rig-01`/`04` show both characters from behind in a dungeon set.
- Tower map screen (the in-tower map): the tower-map shot mode drives a wall-test bot instead of showing the map. The land map is `menu-map`.
- Separate "quality" menu: quality is the QUALITY button on the map screen (`menu-map`); the Full/Safe pairs are in the Quality group.
- A battle-beast (boar) close-up: only deer appear (`land-01c-trail-nohud`, `land-08-lake-shore-play`); no way to place the camera on a boar without changing game code.
- The duel `--pack` (multiple foes) and PvP duels were not asked for and not shot.

## Broken, not ugly

- Region banner and tower tier name (top-left) are cut in half by the HUD stats in several play pictures (e.g. `land-04-mirefen-play`: "MIREFEN" above the stats overlaps the area name).
- Spawning at `--at` positions inside the lake falls back to the village start (this is a test-tooling note, not a player bug).
- In the 817x645 and 1920x1080 duels the hero is cropped off the left edge (see Desktop observations).
- Page errors seen only after the game quits itself for a shot: `Cannot read properties of null (reading 'currentTime')` (audio). Ignored by the tool.

