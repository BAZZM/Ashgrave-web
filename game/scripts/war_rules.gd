extends RefCounted

## War mode's numbers, all in one place (war_sim.gd reads them, nothing else decides a rule). Lengths are centimetres,
## times are ticks of war_sim.TICK (0.1 s), so 600 ticks are a minute.

## Clans: what founding costs at the registry, how many members, and the garlic a new war character starts with.
const CLAN := {"found_cost": 50, "cap": 8, "start_garlic": 100, "name_max": 20}
## A claim: the circle's radius, the gap kept between two claims, from the town wall and from a gather node.
const CLAIM := {"r": 1000, "gap": 400, "town_gap": 600, "node_gap": 200}
## A war day: upkeep falls due once a day. 12000 ticks are 20 minutes (`--war-day=N` shortens it for tests).
const DAY_TICKS := 12000
## Upkeep a day: this much for every `per` pieces (rounded up), taken from the clan store. Unpaid, every piece loses
## `decay` percent of its full health that day.
const UPKEEP := {"cost": {"log": 2}, "per": 6, "decay": 10}
## A cost named here may be paid in any of these materials (the first the payer has).
const GROUPS := {"log": ["oak_log", "pine_log"]}
## Materials War has that the story does not (game/data/crafting.json has the rest).
const MATS := {"stone": "Delf stone", "pyre_salt": "Pyre salt", "iron_bar": "Iron bar", "carriage": "Gun carriage", "stone_shot": "Stone shot",
	"iron_shot": "Iron shot", "powder": "Powder"}
## Gather spots War adds to the land's trees and rocks (war_world.gd places them by the seed): what they give, the
## regions (the land's biome ids) they are in, how many in each, how much one holds and the ticks before it is back.
## Pyre salt is only in the deadly regions (The Ashlands, Kingsrubble, Mirefen), and rare.
const FINDS := [
	{"mat": "pyre_salt", "kind": "pyre", "regions": ["ashlands", "ruins", "marsh"], "per": 2, "charges": 1, "back": 3000},
	{"mat": "grave_dust", "kind": "mound", "regions": ["ruins", "marsh"], "per": 2, "charges": 2, "back": 1200},
	{"mat": "cinder", "kind": "cinders", "regions": ["ashlands", "quarry"], "per": 2, "charges": 2, "back": 1200},
	{"mat": "hide", "kind": "carcass", "regions": ["meadow", "forest"], "per": 2, "charges": 2, "back": 1200},
]
## A powder keg: one gathering in `one_in` at a spot that gives `from` turns one up as well, worth this much powder.
## (War has no Jamsheed yet; when he comes his drop calls war_sim.gd's grant_keg.)
const KEG := {"from": "pyre_salt", "one_in": 5, "powder": 6}
## Tiers: what one unit of a piece costs, and the health of a piece of 100 percent.
const TIERS := {
	"timber": {"label": "Timber", "cost": {"log": 1}, "hp": 200},
	"stone": {"label": "Stone", "cost": {"stone": 1}, "hp": 700},
	"iron": {"label": "Iron", "cost": {"iron_ore": 1}, "hp": 3000},
}
const TIER_ORDER := ["timber", "stone", "iron"]
## Pieces: kind (edge of a 4 m cell, a whole cell, or the banner), units of the tier's cost, health in percent of the
## tier's, how many a fort may have (0: any number).
const PIECES := {
	"wall": {"label": "Wall", "kind": "edge", "units": 4, "hp": 100, "max": 0},
	"gate": {"label": "Gate", "kind": "edge", "units": 5, "hp": 80, "max": 0},
	"tower": {"label": "Tower", "kind": "cell", "units": 8, "hp": 150, "max": 4},
	"workshop": {"label": "Workshop", "kind": "cell", "units": 6, "hp": 100, "max": 2},
	"store": {"label": "Store", "kind": "cell", "units": 6, "hp": 100, "max": 1},
	"banner": {"label": "Clan banner", "kind": "banner", "units": 3, "hp": 150, "max": 1},
}
const PIECE_ORDER := ["wall", "gate", "tower", "workshop", "store", "banner"]
const FORT := {"max_pieces": 40}
## Damage to a piece by what hits it and the piece's tier. "hand" is hacking at it; the cannons come in phase 4.
const DAMAGE := {
	"hand": {"timber": 4, "stone": 0, "iron": 0},
	"cannon_light": {"timber": 150, "stone": 90, "iron": 0},
	"mortar": {"timber": 250, "stone": 200, "iron": 150},
}
## What a player may hit a piece with by command, and the ticks between two hits.
const HIT := {"by_command": ["hand"], "every": 10, "reach": 300}
## Towers: a tower in range of a player who is not of its clan looses one arrow from the clan store every `every` ticks.
const TOWER := {"range": 1200, "every": 20, "dmg": 8}
## What a workshop makes: materials from the clan store in, into the clan store out.
## The workshop is the forge too.
const RECIPES := {
	"arrow": {"label": "Arrows", "in": {"log": 1}, "out": {"arrow": 5}, "ticks": 20},
	"iron_bar": {"label": "Iron bar", "in": {"iron_ore": 2}, "out": {"iron_bar": 1}, "ticks": 40},
	"carriage": {"label": "Gun carriage", "in": {"log": 4, "hide": 2}, "out": {"carriage": 1}, "ticks": 80},
	"stone_shot": {"label": "Stone shot", "in": {"stone": 1}, "out": {"stone_shot": 4}, "ticks": 30},
	"iron_shot": {"label": "Iron shot", "in": {"iron_bar": 1}, "out": {"iron_shot": 4}, "ticks": 30},
	"powder": {"label": "Powder", "in": {"grave_dust": 1, "cinder": 1, "pyre_salt": 1}, "out": {"powder": 4}, "ticks": 40},
}
const RECIPE_ORDER := ["arrow", "iron_bar", "carriage", "stone_shot", "iron_shot", "powder"]
## Assembling a cannon in a workshop takes this many ticks: 6000 are 10 minutes (`--war-assemble=N` shortens it for
## tests). The parts are loaded into the workshop first; they, and a cannon half made, drop in a sack when it breaks.
const ASSEMBLE_TICKS := 6000
## The cannons. parts: what the workshop needs; hp; speed: centimetres a tick while a player pushes it (a player walks
## 55); settle: ticks it must stand still before it fires; reload: ticks between shots; near and range: how near and
## far it throws; fly: centimetres a tick of its shot; arc: the shot goes over walls and lands where it is aimed, give
## or take `scatter`; hit: the DAMAGE row; splash and splash_dmg: players this near the landing lose this much health;
## hold: the powder, and the shot, it carries.
const CANNONS := {
	"light": {"label": "Light cannon", "parts": {"iron_bar": 4, "carriage": 1}, "hp": 300, "speed": 40, "settle": 10, "reload": 50, "near": 300,
		"range": 1800, "fly": 400, "arc": false, "scatter": 0, "hit": "cannon_light", "splash": 250, "splash_dmg": 10, "hold": 12},
	"mortar": {"label": "Heavy mortar", "parts": {"iron_bar": 8, "carriage": 2}, "hp": 500, "speed": 12, "settle": 100, "reload": 200, "near": 800,
		"range": 3000, "fly": 150, "arc": true, "scatter": 120, "hit": "mortar", "splash": 400, "splash_dmg": 18, "hold": 6},
}
const CANNON_ORDER := ["light", "mortar"]
## What a cannon fires, and the percent of its damage each does. Every shot takes one of these and one powder.
const AMMO := {"stone_shot": 100, "iron_shot": 130}
## Round a cannon: how near a player must stand to work it, how far behind the pusher it trails, how far apart the two
## may come before the grip is lost, how near its landing a mortar's shot finds a piece, what a hand's blow and a
## shot's splash take from a cannon's health.
const CANNON := {"reach": 300, "trail": 150, "lose": 450, "find": 260, "hand": 10, "splash": 60}
## How near its store, workshop or the registry a player must stand to use it, and a sack to loot it.
const USE_REACH := 500
## What a fallen fort or a broken store drops lies in a sack for this long.
const SACK_TICKS := 3000
const HP_MAX := 100
## Death zones (phase 5), by the land's region: "safe" (nobody is hurt there and nothing is lost), "bag" (a downed
## player's bag and the garlic they carry lie in a grave sack where they fell, for SACK_TICKS; the gear in hand is
## kept) or "full" (the gear in hand goes into the sack too, and they stand up with the starting KIT). Ballusbag is
## safe inside its wall. Banked materials and banked garlic are never lost.
const ZONES := {"village": "safe", "meadow": "bag", "forest": "bag", "quarry": "bag", "ashlands": "full", "ruins": "full", "marsh": "full"}
const ZONE_LABELS := {"safe": "safe ground", "bag": "bag drop", "full": "full loot"}
## A downed player stands up at their clan's banner (`off` centimetres from it) when the clan has a fort, else in
## Ballusbag, and nothing hurts them for `prot` ticks or until they attack.
const SPAWN := {"prot": 50, "off": 250}
## The Wanted mark. War has no levels, so "far weaker" is by gear score (war_sim.gd might(): the weapon's damage in
## percent and a quarter of the ranged weapon's power; the starting kit is 100): the downed player's is `weak_pct`
## percent of the killer's or less. `kills` such kills inside `window` ticks mark the killer for `ticks`: everyone sees
## them on the map, and whoever downs them is paid the bounty, `bounty` garlic and a `stake` taken from the killer's own
## (carried, then banked). Each further such kill while marked takes another stake and starts the time again.
const WANTED := {"weak_pct": 70, "kills": 3, "window": 6000, "ticks": 6000, "bounty": 30, "stake": 20}
## What a war character starts with: ids of game/data/items.json (the story's starting weapon; no ranged weapon).
const KIT := {"weapon": "iron_longsword", "ranged": ""}
## Fighting in the world (phase 2). Lengths are centimetres. Times are seconds, the duel's own where it has one
## (docs/TICK_COMBAT.md, the tick table), and war_sim.gd turns each into whole ticks with combat_tick.gd. The windups
## are shorter than the duel's: a server runs the war, so they need not hide a relay's lag.
const FIGHT := {
	# the soft lock-on reaches this far; a blow lands within `reach` of its target after a step of `lunge` toward it
	"lock": 700, "reach": 260, "slam_reach": 320, "lunge": 140,
	# winding up, a player closes on the foe at `press` centimetres a tick (a walk is 55) and no nearer than `close`,
	# turning with them until the last `commit` ticks; the blow then lands on a foe within the arc it faces (`arc_cos`
	# is the cosine of half of it, in thousandths: 707 is 45 degrees to each side)
	# feet further apart in height than `up` are out of a blow's reach (someone on a wall)
	"up": 160,
	"press": {"light": 45, "heavy": 45, "slam": 40}, "close": 150, "commit": {"light": 2, "heavy": 3, "slam": 4}, "arc_cos": 707,
	# a blow that is felt pushes the struck player back `knock` centimetres and slows them to `slow_pct` of a walk for
	# `slow` seconds; behind a guard a player walks at `guard_pct`
	"knock": {"light": 80, "heavy": 200, "slam": 260}, "slow": 1.0, "slow_pct": 55, "guard_pct": 40,
	# windup of a heavy swing, a slam and a shot; after the blow, before the next action
	"windup": {"light": 0.6, "heavy": 1.0, "slam": 1.3, "shoot": 0.6},
	"recover": {"light": 0.4, "heavy": 0.7, "slam": 1.0, "shoot": 0.5},
	# health a blow takes, times the weapon's damage in items.json
	"dmg": {"light": 12, "heavy": 20, "slam": 30},
	# the plain parry window (never more than combat_tune.gd READ.max_of_windup of the windup; +1 tick on touch)
	"window": 0.3,
	# percent of a light blow or an arrow that gets through a guard raised too soon; a heavy blow is not blocked
	"block_pct": 25,
	# after the guard comes down, before it can go up again
	"reblock": 0.4,
	# a parried attacker staggers this long (more after a perfect parry); a dodged slam leaves its owner open
	"stagger": 1.25, "stagger_perfect": 0.5, "open": 1.2,
	# percent of a blow's damage on a staggered player
	"open_pct": 150,
	# a dodge: its length, the safe part of it, perfect when it began this close to the blow, centimetres a tick,
	# and the wait before the next
	"dodge": 0.46, "iframes": 0.38, "dodge_perfect": 0.18, "dodge_speed": 110, "dodge_cool": 1.0,
	# a deflect that meets nothing; a blow taken
	"whiff": 0.34, "hurt": 0.36,
}
## Arrows (a player's, and a tower's): how far a player shoots, centimetres a tick in the air (never fewer ticks than
## tick combat's shortest windup), and the damage, times the ranged weapon's power in items.json.
## An arrow flies to where its mark was heading, and lands on them within `wide` centimetres of that spot. A player
## carries `quiver` arrows to start with (and after being downed), `most` at most: more come from the clan store, or
## from the bank at one garlic for `per_garlic`.
const SHOT := {"range": 1400, "speed": 220, "dmg": 4, "wide": 130, "quiver": 12, "most": 20, "per_garlic": 2}
## A raid on a clan's camp in the story's land (raid_sim.gd). Centimetres, ticks of 0.1 s, and percent.
const RAID := {
	# who comes, in this order: the weapon, the bow and what they wear. The first `crew` of them come to the first raid.
	"kits": [
		{"w": "iron_longsword", "wear": ["duelists_hood", "duelists_leathers"]},
		{"w": "wardens_brand", "wear": ["duelists_hood", "worn_plate"]},
		{"w": "iron_longsword", "r": "hunters_bow", "wear": ["duelists_hood", "duelists_leathers"]},
		{"w": "pyre_greatsword", "wear": ["duelists_hood", "wardens_plate"]},
		{"w": "iron_longsword", "wear": ["duelists_hood", "duelists_leathers"]},
		{"w": "iron_longsword", "r": "hunters_bow", "wear": ["duelists_hood", "duelists_leathers"]},
		{"w": "wardens_brand", "wear": ["duelists_hood", "worn_plate"]},
	],
	# the hero's health against them and against a rival camp's guards (each of them has HP_MAX): 100 until 25 Dec 2026, when the
	# owner agreed camp raids should be easier
	"hero_hp": 160,
	"crew": 2, "names": ["Hollow Reed", "Two Knots", "Ash Heron", "Old Bell", "Wren", "Salt Moth", "Low Lantern"],
	# how well they answer a blow (percent), how many go for one defender at a time, and from how far.
	# `beat`: two or more on one person fight as a group, all at once on one beat line, like the main game's groups
	# (combat_tune.gd GROUP). Ticks between two blows, blows on their way at most, blows in a row and the breath after them; the
	# percent of its damage each deals and takes meanwhile (one alone against four could not live otherwise), and the ticks
	# left to raise a guard after a blow of one's own. Gentler since 23 Dec 2026, with the duels: the owner found three at once quite difficult
	"skill": 45, "at_once": 4, "beat": {"gap": 8, "pending": 2, "phrase": 4, "breath": 22, "dmg": 50, "take": 200, "answer": 3}, "see": 1500, "leash": 2200, "pace": 60,
	# they gather this far out from the wall, at most and at least
	"gather": 200,  # ticks they stand there first, after the horn
	"from": 7000, "from_least": 3600,
	# the cannon: centimetres a tick when pushed, how far from the wall it stops, ticks to load, ticks in the air, and
	# what a shot does to each tier of wall (clan.gd TIERS: fence 100, timber 300, stone 900)
	"gun_speed": 32, "gun_at": 2000, "load": 80, "fly": 7, "shot": [150, 150, 90, 100], "top": [220, 320, 400, 480],
	# holding still by the cannon this many ticks, unhurt, spikes it
	"spike": 30, "spike_reach": 260,
	# one raider takes `rob` things from the vault every `rob_every` ticks; the banner takes `banner` ticks to pull down
	"rob": 6, "rob_every": 6, "banner": 80,
	# while the clan is short of power (clan.gd POWER) one of them drives a stake into its outermost square: ticks it takes.
	# The raiders' own band, whose power falls each time one of them is downed.
	"stake": 70, "band": {"name": "Ashen Kite", "mask": "fox", "cord": "indigo"},
	# whoever has not left by now is gone
	"longest": 4200,
}
## A rival clan's own camp in the story's land, to scout and raid (camp_sim.gd, camp_gun.gd). Centimetres, ticks, and
## metres and seconds where it says so.
const CAMP := {
	# where it may stand: [square, side of the gate, vault], all found free by the raid check; one is picked for each new camp
	"homes": [[[1, 7], 0, [26, 153]], [[-2, 6], 0, [-34, 133]], [[-4, -1], 1, [-74, -7]], [[-3, -3], 1, [-54, -47]]],
	"tier": 1, "goods": {"copper_ore": 70, "oak_log": 60, "iron_ore": 40, "hide": 30, "ember_ore": 3},
	# how many guard it, and the seconds until one who was downed is back
	"guards": 3, "back": 600,
	# the bowman's post (camp_sim.gd `_post`): on the fighting step beside the gate, from where they shoot over the wall while
	# they have arrows; whoever climbs up to them finds a sword. `on` false puts them back on the ground with the others.
	# The step is `under` below the wall's top (overworld_clan_walk.gd), `in` from the wall's middle line; walls lower than
	# `least` have none, and it is gone once the stretch has less than `whole` percent of its health. They stay `hold` near it.
	"post": {"on": true, "under": 30, "in": 90, "least": 300, "whole": 90, "hold": 200},
	# how far they see (not through a wall) and hear, how far from the camp's middle they chase, how far out only `out` go for a stranger, ticks until they calm down
	"see": 1800, "hear": 500, "leash": 3800, "yard": 1700, "calm": 150, "stroll": 22, "out": 4,
	# the hero takes `rob` things every `rob_every` ticks, from this near
	"rob": 12, "rob_every": 10, "reach": 270,
	# metres: the visit begins this near the camp's middle and ends this far; the camp is on the map once seen from `seen`
	"near": 55.0, "away": 70.0, "seen": 45.0,
	# the hero's cannon: how far it shoots, how near the hand must be, the pace when pulled, seconds to load
	"range": 2800, "gun_reach": 320, "gun_pace": 0.55, "load": 5.0,
}
## War names and prices on heads (war_fame.gd): looks and garlic only, nobody fights the better for them. `deeds`: renown for
## downing somebody, for every `per` goods got home, a wall shot down, a raiders' cannon spiked, a banner pulled down and a
## price collected. `names`: the least renown for each war name. `price`: a head has one from `from` downs in a row without
## going down, `each` garlic more for every further one, `most` at most; whoever downs them is paid it. `finish`: the name
## from which tier IV and V armour is drawn war-forged (models/mod_wear.json `finishes`), a look alone.
const FAME := {
	"deeds": {"down": 2, "home": 1, "wall": 5, "spike": 10, "banner": 25, "price": 5}, "per": 10,
	"names": [[0, "Nameless"], [15, "Footpad"], [40, "Night Walker"], [90, "Red Sleeve"], [180, "Gate Breaker"], [320, "Storm Hand"], [500, "Moon Shadow"]],
	"price": {"from": 3, "each": 10, "most": 100}, "finish": 3,
}
## The shared war (war_realm.gd, on whoever's machine runs war_host.gd). Centimetres and ticks unless it says so.
const ONLINE := {
	"port": 8044, "seats": 24,
	# how fast feet may go before the server puts them back: centimetres a second, and as much again at once for a dash or leap
	"feet": 1500, "burst": 2600,
	# metres: how far a player is told of other people and of camps, and from where a camp is theirs to see on the map
	"sight": 110.0, "land": 220.0, "seen": 45.0,
	# metres: from how far what another clan has built is told of; ticks in which whoever built a thing may take it down again
	"look": 150.0, "undo": 3000,
	# someone who leaves in a fight still stands there this long after they last gave or took a blow
	"linger": 150,
	# ticks somebody may be higher up than a sword reaches with nothing known under them; heaps of goods that lie about, and cannons, at most
	"aloft": 30, "piles": 200, "guns": 40,
	# the game's own clans, and seconds before one that lost its camp has another
	"bands": [["Ashen Kite", "fox", "indigo"], ["Salt Moths", "reed", "brass"]], "again": 1200,
	# their raids: seconds between one clan's, before its first, and before a new clan is worth a visit; how much a vault must
	# hold to draw them; how many come (one more for each defender past the first, and for a vault this rich), and at most
	"raid": {"every": 1500, "first": 600, "grace": 900, "least": 20, "crew": 2, "rich": 150, "most": 5},
}
