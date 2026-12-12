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
## Health. A placeholder until world combat (phase 2) and the death zones (phase 5): towers are the only thing that
## hurts, and a downed player stands up in Ballusbag with everything they carried.
const HP_MAX := 100
