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
const MATS := {"stone": "Delf stone"}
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
const RECIPES := {"arrow": {"label": "Arrows", "in": {"log": 1}, "out": {"arrow": 5}, "ticks": 20}}
## How near its store, workshop or the registry a player must stand to use it, and a sack to loot it.
const USE_REACH := 500
## What a fallen fort or a broken store drops lies in a sack for this long.
const SACK_TICKS := 3000
## Health. A downed player stands up in Ballusbag with everything they carried (the death zones are phase 5).
const HP_MAX := 100
## What a war character starts with: ids of game/data/items.json (the story's starting weapon; no ranged weapon).
const KIT := {"weapon": "iron_longsword", "ranged": ""}
## Fighting in the world (phase 2). Lengths are centimetres. Times are seconds, the duel's own where it has one
## (docs/TICK_COMBAT.md, the tick table), and war_sim.gd turns each into whole ticks with combat_tick.gd; a light
## swing's windup is not here, it is tick combat's player-against-player windup (Tick.pvp_windup_ticks).
const FIGHT := {
	# the soft lock-on reaches this far; a blow lands within `reach` of its target after a step of `lunge` toward it
	"lock": 700, "reach": 260, "slam_reach": 320, "lunge": 140,
	# windup of a heavy swing, a slam and a shot; after the blow, before the next action
	"windup": {"heavy": 1.2, "slam": 1.4, "shoot": 0.6},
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
const SHOT := {"range": 1400, "speed": 220, "dmg": 4}
