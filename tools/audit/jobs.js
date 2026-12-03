// [name, game args, ready, settle ms, quality, keys]   (see audit.js for the fields)
const G = (s) => `--golden=${s}`;
const AT = (x, z) => `--shot=/tmp/none.png --shot-when=pvp --at=${x},${z}`; // a fresh-save hero at a spot, default follow camera, HUD on
const WILD = ['thrall', 'bandit', 'wight', 'brute', 'keeper', 'poacher', 'hexer', 'seer', 'pyre'];
const J = [];
const add = (...r) => J.push(r);

// ---- land: wide establishing views (golden shots: HUD hidden, daylight, fixed camera)
add('land-01-hearthvale-wide-nohud', G('g3-hearthvale'), 'golden', 1500);
add('land-02-meadows-wide-nohud', G('g4a-hearthvale'), 'golden', 1500);
add('land-03-greywood-wide-nohud', G('g3-greywood'), 'golden', 1500);
add('land-03b-greywood-conifers-nohud', G('g4a-conifer'), 'golden', 1500);
add('land-07-ashlands-wide-nohud', G('g3-ashlands'), 'golden', 1500);
add('land-08-lake-shore-nohud', G('g3-water'), 'golden', 1500);
add('land-09-tower-road-wide-nohud', G('road-wide'), 'golden', 1500);
add('land-02b-meadows-graze-nohud', G('terrain-graze'), 'golden', 1500);
add('land-01b-village-wall-nohud', G('wall-close'), 'golden', 1500);
add('land-01c-trail-nohud', G('g3-trail'), 'golden', 1500);
// ---- land: play distance behind the hero (default follow camera, HUD on)
add('land-01-hearthvale-play', AT(0, 36));
add('land-02-meadows-play', AT(20, -30));
add('land-03-greywood-play', AT(-110, 30));
add('land-04-mirefen-play', AT(-60, 120));
add('land-05-scar-play', AT(205, 30));
add('land-06-ruins-play', AT(150, -170));
add('land-07-ashlands-play', AT(0, -165));
add('land-08-lake-shore-play', AT(82, 108));
add('land-09-tower-gate-play', AT(0, -200));
// ---- tower interior (tower scene, HUD on; --floor picks the tier)
for (let f = 1; f <= 5; f++) add(`tower-0${f}-tier${f}`, `--shot=/tmp/none.png --shot-when=world --floor=${f}`, 'ms:32000', 1500);
add('tower-06-hall-nohud', G('tower-hall'), 'golden', 1500);
// ---- characters: hero gear sets (golden r2-gear = three-quarter view, HUD hidden; primitive hero)
add('hero-starting-gear', `${G('r2-gear')} --goldequip=`, 'golden', 1500);
add('hero-front-close-starting', G('hero-close'), 'golden', 1500);
add('hero-gear-warden-plate', `${G('r2-gear')} --goldequip=wardens_plate,watchers_helm,tower_shield,pyre_greatsword`, 'golden', 1500);
add('hero-gear-duelist-leathers', `${G('r2-gear')} --goldequip=duelists_leathers,duelists_hood,buckler,twin_fangs`, 'golden', 1500);
add('hero-gear-hunter-bow', `${G('r2-gear')} --goldequip=hunters_bow`, 'golden', 1500);
// every wild foe, windup close-up with the tell (golden duel-mid freezes at the windup, HUD hidden)
for (const w of WILD) add(`foe-${w}`, `${G('duel-mid')} --wild=${w}`, 'golden', 1500);
// tower encounter kinds (floor 1, and floor 5 for the boss-style guardian)
add('tower-foe-lesser', `${G('duel-mid')} --kind=lesser --floor=1`, 'golden', 1500);
add('tower-foe-elite', `${G('duel-mid')} --kind=elite --floor=1`, 'golden', 1500);
add('tower-foe-guardian-f1', `${G('duel-mid')} --kind=guardian --floor=1`, 'golden', 1500);
add('tower-foe-lesser-f4', `${G('duel-mid')} --kind=lesser --floor=4`, 'golden', 1500);
add('tower-foe-elite-f4', `${G('duel-mid')} --kind=elite --floor=4`, 'golden', 1500);
add('tower-foe-guardian-f3', `${G('duel-mid')} --kind=guardian --floor=3`, 'golden', 1500);
add('tower-foe-boss-f5', `${G('duel-mid')} --kind=guardian --floor=5`, 'golden', 1500);
// ---- duels in the arena (duel scene)
add('duel-01-windup-hud', G('duel-hud'), 'golden', 1500);
add('duel-02-windup-nohud', G('duel-mid'), 'golden', 1500);
add('duel-03-execute-moment', '--autoplay=x --wild=thrall --hold=exec,fin', 're:DUELHOLD (exec|fin)', 1500);
add('duel-04-finisher', '--autoplay=x --wild=thrall --hold=exec,fin', 're:DUELHOLD fin', 1200);
add('duel-05-stun', '--autoplay=x --wild=thrall --hold=stun', 're:DUELHOLD stun', 1000);
add('duel-06-result-win', '--shot=/tmp/none.png --shot-when=result --wild=thrall', 'ms:75000', 500);
add('duel-tower-03-execute-guardian', '--autoplay=x --kind=guardian --floor=1 --hold=exec,fin', 're:DUELHOLD (exec|fin)', 1500);
add('duel-tower-04-finisher-guardian', '--autoplay=x --kind=guardian --floor=1 --hold=exec,fin', 're:DUELHOLD fin', 1200);
add('duel-tower-06-guardian-finisher', '--autoplay=x --kind=guardian --floor=1 --skills=30', 're:^RESULT ', 10000);
// ---- menus
add('menu-00-title', '', 'ms:26000', 1000);
add('menu-bag', AT(0, 36), 'chunks', 1500, '', 'KeyI');
add('menu-map', AT(0, 36), 'chunks', 1500, '', 'KeyM');
add('menu-skills', AT(0, 36), 'chunks', 1500, '', 'KeyK');
add('menu-quests', AT(0, 36), 'chunks', 1500, '', 'KeyJ');
add('menu-shop', '--shot=/tmp/none.png --shot-when=shop --floor=1', 'ms:34000', 800);
add('menu-dialogue', '--shot=/tmp/none.png --shot-when=talk --at=0,36', 'ms:30000', 300);
add('menu-craft', '--shot=/tmp/none.png --shot-when=craft --at=0,36', 'ms:30000', 300);
add('menu-players', '--shot=/tmp/none.png --shot-when=players --at=0,36', 'ms:30000', 300);
add('menu-perks', '--shot=/tmp/none.png --shot-when=perks --at=0,36', 'ms:30000', 300);
// ---- quality and time of day
add('quality-village-full', G('g3-hearthvale'), 'golden', 1500, 'full');
add('quality-village-safe', G('g3-hearthvale'), 'golden', 1500, 'safe');
add('quality-duel-full', G('duel-mid'), 'golden', 1500, 'full');
add('quality-duel-safe', G('duel-mid'), 'golden', 1500, 'safe');
add('duel-08-pause', G('duel-hud'), 'golden', 800, '', 'KeyP');
exports.JOBS = J;
// burst jobs (run with --burst=N --gap=MS; the pictures -b1.. are picked by eye and renamed)
J.push(['burst-duel-land', '--g3duel=3.14 --shot=/tmp/none.png --shot-when=pvp --at=0,60', 'ms:24000', 0]);
J.push(['burst-duel-arena-bandit', '--autoplay=idle --wild=bandit', 'ms:19000', 0]);
// rig group: needs `python3 tools/build.py --looktest` (the committed pack leaves the KayKit rig out); never commit that build's output
J.push(['rig-01-knight-skeleton-wide', '--looktest=wide', 'ms:30000', 1000]);
J.push(['rig-02-knight-close', '--looktest=close', 'ms:30000', 1000]);
J.push(['rig-03-skeleton-warrior', '--looktest=skeleton', 'ms:30000', 1000]);
J.push(['rig-04-knight-swing', '--looktest=swing', 'ms:30000', 1000]);
J.push(['rig-05-hero-as-rig-village', '--golden=r2-stand --rig', 'golden', 1500]);
J.push(['rig-06-hero-as-rig-gear', '--golden=r2-gear --rig --goldequip=wardens_plate,watchers_helm,tower_shield,pyre_greatsword', 'golden', 1500]);
