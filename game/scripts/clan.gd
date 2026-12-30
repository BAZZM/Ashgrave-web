extends RefCounted

## The rules of a clan, its land and its vault, apart from the game that draws them: plain data in, a command, plain data
## changed. Nothing here reads the save, the hero or a node, so a server could hold the same dictionary and run the same
## commands one day. Today it is one player's own clan, in the save as Run.data.clan ({} = none).
## The drawing is overworld_clan.gd and world_hud_clan.gd. Plan: docs/DECISIONS.md, 22 Dec ("Claim first, then build").
##
## State: {"v": 1, "id", "name", "mask", "cord", "founded", "safe_until", "stage", "claims": [[x, z], ...] (20 m squares),
## "gate" (which side: 0 north, 1 east, 2 south, 3 west), "vault": {"at": [x, z], "items": {id: n}},
## "walls": {"x,z,c": [tier, health, paid-up health]} for each stretch of fence or gate that is no longer the plain whole one,
## "plans": [{"look", "pieces"}, ...] (overworld_clan_plans.gd) and "site": [piece, ...], paid for and still to go up,
## "harm": {where: [piece id, health, paid-up health]} for each damaged building on the land (overworld_clan_harm.gd),
## "built": [[id, x, z, turn], ...] only in the shared war, where what a member builds is the whole clan's (elsewhere it is
## the player's own, Run.data.builds),
## "members": {player id: {"name", "rank", "take", "power"}}, "log": [[time, player id, "put", "take" or "built", id, n], or
## [time, leader id, "trust", member id, 1 or 0], ...]}. Times are unix seconds.
## The first claim is the home square: the camp and its walls stand there, and only the banner's fall loses it. The others
## are open land joined to it. A raiding band (band()) has the same shape, "band": true, no home and perhaps no claims yet.
##
## Power, in hundredths: every member has some, it grows while they play and is lost when a rival downs them. A clan holds
## a square for each whole one (POWER.square); one that has less than its land needs is exposed: a rival with power to
## spare takes its outer squares, from the edge inward (overclaim), and it may take them back the same way.

const SQUARE := 20.0  # metres; five of the building grid's cells
const CELLS := 5
const MASKS := ["fox", "helm", "reed", "crow"]
const CORDS := {"vermilion": Color("#D23A2A"), "indigo": Color("#4A5CA8"), "pine": Color("#4F8A5B"), "brass": Color("#D9A441"), "paper": Color("#EFE7D2")}
const STAGES := ["Camp", "Timber fort", "Stone fort", "Keep"]
const NAME_MAX := 18
const LOG_MAX := 40

## ---- Tuning: every price, strength and limit of a clan's fort is here and nowhere else.
##
## What the claim's edge is made of, stretch by stretch: 20 stretches, each with this health, for this much from the vault.
## What the old stretch was made of comes back out of it. A paid stretch goes up from the health it had: hammered, not instant.
const TIERS := [
	{"name": "fence", "health": 100, "cost": {}},
	{"name": "timber", "health": 300, "cost": {"oak_log": 3}},
	{"name": "stone", "health": 900, "cost": {"copper_ore": 4}},
	{"name": "iron", "health": 1800, "cost": {"iron_ore": 4, "oak_log": 2}},
]
## How much the vault holds at each of STAGES, all kinds together.
const ROOM := [200, 600, 1500, 4000]
## The health of what is built on the clan's land, by piece (overworld_build.gd). Floors are not struck. The clan's own
## banner ("standard") is the ward's post, and its keep ("tenshu") locks the vault: their harm is kept under POST and KEEP.
const BUILT := {"fence": 60, "door": 250, "wall": 300, "stone": 900, "roof": 150, "fire": 80, "bench": 80, "banner": 60, "standard": 200, "tenshu": 1200, "watch": 400}
## What putting a broken banner or keep up again takes; part of it for part of the damage. The keep's first time is free.
const POST_COST := {"oak_log": 3}
## What a cannon of the clan's own takes to cast ({"do": "cast"}), once its walls are timber.
const GUN_COST := {"iron_ore": 24, "oak_log": 20, "copper_ore": 8}
const KEEP_COST := {"oak_log": 20, "iron_ore": 12}
## Seconds of hammering, with a member on the land, that put a whole stretch or building up, and the keep.
const RISE := 6.0
const KEEP_RISE := 24.0
## Watchtowers: how many a clan may have and how far apart, and how one shoots at raiders, member at home or not: `hurt` to the
## nearest within `range` metres, once in `every` seconds, for one `arrow` of the vault's.
const WATCH := {"most": 4, "apart": 5.0, "range": 20.0, "every": 4.0, "hurt": 10, "arrow": "arrow"}
const SAFE := 3 * 86400
const PLANS_MAX := 4
const PLAN_PIECES := 60
## Hundredths. `start` is a new member's, `most` the most one can have, `square` what a square needs, `death` what being downed
## costs; `rest` grows back every `every` seconds of play (100 in 20 minutes). A band's is all its raiders' together.
## Trades (owner's yes to clan rewards, 25 Dec 2026): a member whose gathering or smithing skill has reached `level` holds
## that trade for the clan (the best of theirs; {"do": "trade"} says which), and while anyone in the clan holds one, what
## it covers costs the clan `cut` of the price: a woodcutter logs, a miner ore, a smith all mending.
const TRADES := {"smith": "smithing", "miner": "mining", "woodcutter": "woodcutting"}
const TRADE := {"level": 20, "cut": 0.75}
const POWER := {"start": 300, "most": 500, "square": 100, "death": 100, "rest": 1, "every": 12, "band": 400}
const LAND_MOST := 25
const MEMBERS := 8
## What each square past the first adds to the vault's room.
const ROOM_SQUARE := 100
const PROPS := ["fire", "bench", "banner", "watch"]
## What those cost, for the shared war's server, which works prices out for itself (the same as overworld_build.gd's PIECES;
## the clan check compares them).
const COST := {"floor": {"oak_log": 3}, "wall": {"oak_log": 3}, "door": {"oak_log": 2}, "stone": {"copper_ore": 4}, "fence": {"oak_log": 1},
	"roof": {"oak_log": 2, "marigold": 2}, "fire": {"oak_log": 2}, "bench": {"oak_log": 4}, "banner": {"oak_log": 1, "hide": 1},
	"watch": {"oak_log": 10, "copper_ore": 4}}
const WALLED := ["wall", "door", "stone"]
const EDGES := ["wall", "door", "stone", "fence"]
const BUILT_MOST := 300
## The plans a new clan starts with, as "plan" keeps them: a hut with a workbench, and a watchtower behind a bit of fence.
const FIRST_PLANS := [
	{"look": 0, "pieces": [["floor", 0, 0, 0], ["wall", 0, 0, 0], ["wall", 0, 0, 1], ["wall", 1, 0, 1], ["door", 0, 1, 0], ["roof", 0, 0, 0], ["bench", 2, 1, 0]]},
	{"look": 0, "pieces": [["fence", 0, 0, 0], ["watch", 2, 2, 0]]},
]

## ---- Names
const POST := "post"
const KEEP := "keep"
## The camp's own pieces that can be struck: where their harm is kept, the piece and what mending takes.
const OWN := {POST: ["standard", POST_COST], KEEP: ["tenshu", KEEP_COST]}
const NO_NEED := "Nothing here needs it"
const EDGE := [["pale", "campgate"], ["palisade", "timbergate"], ["rampart", "stonegate"], ["bastion", "keepgate"]]


static func square_at(x: float, z: float) -> Array:
	return [floori(x / SQUARE), floori(z / SQUARE)]


static func holds(s: Dictionary, x: float, z: float, margin := 0.0) -> bool:
	for q in s.get("claims", []):
		if x > q[0] * SQUARE - margin and x < (q[0] + 1) * SQUARE + margin and z > q[1] * SQUARE - margin and z < (q[1] + 1) * SQUARE + margin:
			return true
	return false


## A name as it is kept: one line of plain letters, figures and a little punctuation.
static func tidy(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == " " and (out == "" or out.ends_with(" ")):
			continue
		if c == " " or c == "'" or c == "-" or (c >= "0" and c <= "9") or (c.to_lower() >= "a" and c.to_lower() <= "z"):
			out += c
	return out.left(NAME_MAX).strip_edges()


## Do command c to state s at time t. Returns "" or why not; s is changed only when it returns "".
##   {"do": "found", "by", "by_name", "name", "mask", "cord", "square": [x, z], "gate", "vault_at": [x, z]}   s must be {}
##   {"do": "put" | "take", "by", "id", "n"}   the caller moves the same amount out of or into the player's own bag
##   {"do": "raise", "by", "keys": [wall key, ...], "to": tier}   pays from the vault, as many of them as it can, in order;
##       what a stretch was made of goes back in. {"do": "mend", "by", "keys"} the same, for lost health only
##   {"do": "patch", "by", "key", "cost"}   pays to mend a damaged building
##   {"do": "work", "by", "key", "n"}   n of hammering on a paid stretch or building
##   {"do": "plan", "by", "look", "pieces"}   {"do": "forget", "by", "i"}   keep a plan or let it go
##   {"do": "stamp", "by", "pieces", "cost"}   pays for a plan from the vault: its pieces join the site
##   {"do": "drop", "by", "pieces", "cost"}   pieces leave the site, gone up (cost {}) or given up (their price goes back)
##   {"do": "rob", "by", "by_name", "goods": {id: n}}   a raid takes goods, as many as there are; {"do": "won", "goods"} what
##       a downed raider dropped goes back, whatever the room; {"do": "fall"} the banner is taken: the clan's land is lost
##   {"do": "trade", "by", "trade": one of TRADES or ""}   the trade their skills give them
##   {"do": "trust", "by", "who": player id, "on": bool}   the leader lets a member take and spend from the vault, or stops it
##   {"do": "cast", "by", "at": [x, z]}   a cannon paid from the vault (GUN_COST), kept as `gun` in centimetres (camp_gun.gd)
##   {"do": "loose"}   a watchtower takes an arrow: ordered by whoever runs the raid, not by a member, and not logged
##   {"do": "leave", "by"}   gives the land up; the caller returns what the vault held
##   {"do": "claim", "by", "square", "taken": [[x, z], ...]}   one more square beside the clan's; taken are other clans'
##   {"do": "unclaim", "by", "square"}   lets one go. Taking one from another clan is overclaim() below
##   {"do": "join", "by", "by_name"}   someone new, without leave to take; {"do": "quit", "by"} one who is not the leader goes;
##       {"do": "out", "by", "who"} the leader puts one out
##   {"do": "build", "by", "p": piece}   {"do": "down", "by", "p", "own": bool}   {"do": "swap", "by", "p", "id"}   the shared war's
##       buildings; the caller moves the materials. Only the trusted take down what others built (own: they put it up just now)
##   {"do": "rest", "by", "n"}   n of power grown back; {"do": "died", "by"} a rival downed them
static func act(s: Dictionary, c: Dictionary, t: int) -> String:
	var no := _act(s, c, t)
	if no == "" and watch.is_valid():
		watch.call(s, c)
	return no


## Told (state, command) of whatever was done: how a game that is joined to a war server passes its player's orders on
## (war_online.gd).
static var watch := Callable()


static func _act(s: Dictionary, c: Dictionary, t: int) -> String:
	if c.get("do", "") == "found":
		return _found(s, c, t)
	if s.is_empty():
		return "You have no clan yet"
	# A raid's: done by people who are not of the clan.
	if c.get("do", "") == "rob":
		var got := {}
		for id in c.goods:
			var n := mini(int(c.goods[id]), int(s.vault.items.get(id, 0)))
			if n > 0:
				got[id] = n
		if got.is_empty():
			return "The vault does not hold that"
		_move(s, got, -1)
		for id in got:
			_robbed(s, [t, String(c.get("by_name", "Raiders")), "robbed", id, got[id]])
		return ""
	if c.get("do", "") == "won":
		_move(s, c.goods, 1)
		return ""
	if c.get("do", "") == "fall":
		s.clear()
		return ""
	if c.get("do", "") == "join":
		if s.members.size() >= MEMBERS:
			return "A clan has %d people at most" % MEMBERS
		if s.members.has(c.by):
			return "You are of this clan"
		s.members[c.by] = {"name": String(c.get("by_name", "")), "rank": "member", "take": false, "power": POWER.start}
		_note(s, [t, c.by, "joined", "", 1])
		return ""
	if c.get("do", "") == "loose":
		return "" if loose(s) else "The vault has no arrows"
	var who: Dictionary = s.members.get(c.get("by", ""), {})
	if who.is_empty():
		return "You are not of this clan"
	match c.get("do", ""):
		"put":
			var n := int(c.get("n", 0))
			if n < 1:
				return "Nothing to put in"
			if stored(s) + n > room(s):
				return "The vault is full: it holds %d" % room(s)
			s.vault.items[c.id] = int(s.vault.items.get(c.id, 0)) + n
			_note(s, [t, c.by, "put", c.id, n])
			return ""
		"take":
			var n := int(c.get("n", 0))
			if not who.take:
				return "The leader has not given you leave to take"
			if n < 1 or int(s.vault.items.get(c.id, 0)) < n:
				return "The vault does not hold that much"
			s.vault.items[c.id] = int(s.vault.items[c.id]) - n
			if int(s.vault.items[c.id]) == 0:
				s.vault.items.erase(c.id)
			_note(s, [t, c.by, "take", c.id, n])
			return ""
		"raise", "mend":
			if not who.take:
				return "The leader has not given you leave to spend"
			var no := NO_NEED
			var done := 0
			for k in c.get("keys", []):
				var why := _pay(s, k, int(c.get("to", 0)) if c.do == "raise" else -1)
				if why == "":
					done += 1
				elif why != "-":
					no = why
			var was: int = s.stage
			s.stage = stage_of(s)
			if s.stage == STAGES.size() - 1 and was < s.stage:
				s.harm[KEEP] = ["tenshu", 0, BUILT.tenshu]  # the ring is paid for: the keep goes up over the vault
			return "" if done > 0 else no
		"patch":
			var e: Array = s.harm.get(c.key, [])
			if not who.take:
				return "The leader has not given you leave to spend"
			if e.is_empty() or e[2] >= int(BUILT[e[0]]):
				return NO_NEED
			c.cost = cut(s, c.cost, true)
			for id in c.cost:
				if int(s.vault.items.get(id, 0)) < int(c.cost[id]):
					return "The vault is short of %s" % id
			_move(s, c.cost, -1)
			s.harm[c.key] = [e[0], e[1], int(BUILT[e[0]])]
			return ""
		"work":
			if s.harm.has(c.get("key", "")):
				var h: Array = s.harm[c.key]
				var now := mini(h[1] + maxi(int(c.get("n", 0)), 0), h[2])
				if now >= int(BUILT[h[0]]):
					s.harm.erase(c.key)
				else:
					s.harm[c.key] = [h[0], now, h[2]]
				return ""
			var w := wall(s, c.get("key", ""))
			if w[1] >= w[2]:
				return "It is as strong as it was paid for"
			s.walls[c.key] = [w[0], mini(w[1] + maxi(int(c.get("n", 0)), 0), w[2]), w[2]]
			return ""
		"trust":
			var m: Dictionary = s.members.get(c.get("who", ""), {})
			if who.rank != "leader":
				return "Only the leader says who may take from the vault"
			if m.is_empty():
				return "They are not of this clan"
			if m.rank == "leader":
				return "The leader always may"
			var on := bool(c.get("on", false))
			if m.take != on:
				m.take = on
				_note(s, [t, c.by, "trust", c.who, 1 if on else 0])
			return ""
		"build":
			var no := may_build(s, c.p)
			if no == "" and c.p[0] == "roof" and walls_round(s, c.p[1], c.p[2]) < 2:
				no = "A roof needs two walls under it"
			if no == "":
				s.get_or_add("built", []).append(c.p.duplicate())
			return no
		"down", "swap":
			var i: int = s.get("built", []).find(c.p)
			if i < 0:
				return "Nothing there"
			if not who.take and not c.get("own", false):
				return "The leader has not given you leave to take that down"
			var frees: bool = c.p[0] in WALLED and (c.do == "down" or not c.id in WALLED)
			if frees and s.built.any(func(q): return q[0] == "roof" and _held(s, q) and _under(c.p, q[1], q[2]) and _held(s, c.p) and walls_round(s, q[1], q[2]) <= 2):
				return "Take the roof down first"
			if c.do == "down":
				s.built.remove_at(i)
				s.harm.erase(slot(c.p))
				return ""
			if not c.id in EDGES or not c.p[0] in EDGES:
				return "Point at a wall, doorway or fence to swap it"
			if s.harm.has(slot(c.p)):
				return "It is damaged: mend it first"
			s.built[i] = [c.id, c.p[1], c.p[2], c.p[3]]
			return ""
		"cast":
			if not who.take:
				return "The leader has not given you leave to spend"
			if s.get("gun") is Array:
				return "The clan has a cannon already"
			if int(s.stage) < 1:
				return "Nobody casts a cannon behind a fence: raise your walls to timber first"
			var price_ := cut(s, GUN_COST)
			for id in price_:
				var short := int(price_[id]) - int(s.vault.items.get(id, 0))
				if short > 0:
					return "The vault needs %d more %s" % [short, id]
			_move(s, price_, -1)
			for id in price_:
				_note(s, [t, c.by, "built", id, int(price_[id])])
			s["gun"] = [int(c.at[0]), int(c.at[1])]
			return ""
		"plan":
			if s.plans.size() >= PLANS_MAX:
				return "The clan keeps %d plans: let one go on the clan's page (C)" % PLANS_MAX
			if c.pieces.is_empty() or c.pieces.size() > PLAN_PIECES:
				return "A plan holds %d pieces at most, this is %d" % [PLAN_PIECES, c.pieces.size()]
			s.plans.append({"look": int(c.look), "pieces": c.pieces.duplicate(true)})
			return ""
		"forget":
			if who.rank != "leader":
				return "Only the leader lets a plan go"
			if int(c.i) < 0 or int(c.i) >= s.plans.size():
				return "There is no such plan"
			s.plans.remove_at(int(c.i))
			return ""
		"stamp":
			if not who.take:
				return "The leader has not given you leave to spend"
			c.cost = cut(s, c.cost)
			for id in c.cost:
				var short := int(c.cost[id]) - int(s.vault.items.get(id, 0))
				if short > 0:
					return "The vault needs %d more %s" % [short, id]
			_move(s, c.cost, -1)
			for id in c.cost:
				_note(s, [t, c.by, "built", id, int(c.cost[id])])
			s.site.append_array(c.pieces)
			return ""
		"drop":
			for p in c.pieces:
				s.site.erase(p)
			_move(s, cut(s, c.cost), 1)
			return ""
		"trade":
			if not (TRADES.has(c.get("trade", "")) or c.get("trade", "") == ""):
				return "Nobody knows that trade"
			who["trade"] = String(c.trade)
			return ""
		"claim":
			var no := may_grow(s, c.square)
			if who.rank != "leader":
				no = "Only the leader claims land"
			elif c.square in c.get("taken", []):
				no = "Another clan holds this land"
			if no == "":
				s.claims.append([int(c.square[0]), int(c.square[1])])
			return no
		"unclaim":
			if who.rank != "leader":
				return "Only the leader lets land go"
			if not c.square in outer(s):
				return "Only a square on the edge of your land can go"
			s.claims.erase(c.square)
			_forget_off(s)
			return ""
		"rest":
			who.power = mini(int(who.power) + maxi(int(c.get("n", 0)), 0), most(s))
			return ""
		"died":
			who.power = maxi(int(who.power) - int(POWER.death), 0)
			return ""
		"quit":
			if who.rank == "leader":
				return "The leader gives up the land instead"
			s.members.erase(c.by)
			return ""
		"out":
			if who.rank != "leader" or c.get("who", "") == c.by or not s.members.has(c.get("who", "")):
				return "Only the leader can put someone out"
			s.members.erase(c.who)
			return ""
		"leave":
			if who.rank != "leader":
				return "Only the leader can give up the land"
			s.clear()
			return ""
	return "Unknown command"


static func _found(s: Dictionary, c: Dictionary, t: int) -> String:
	if not s.is_empty():
		return "You have a clan already"
	var name := tidy(String(c.get("name", "")))
	if name.length() < 3:
		return "A clan's name needs three letters or more"
	if not c.get("mask", "") in MASKS or not CORDS.has(c.get("cord", "")):
		return "Pick a mask and a cord"
	if String(c.get("by", "")) == "":
		return "A clan needs a leader"
	s.merge({"v": 1, "id": "%s-%d" % [c.by, t], "name": name, "mask": c.mask, "cord": c.cord, "founded": t, "safe_until": t + SAFE, "stage": 0,
		"claims": [[int(c.square[0]), int(c.square[1])]], "gate": int(c.gate), "vault": {"at": [int(c.vault_at[0]), int(c.vault_at[1])], "items": {}}, "walls": {}, "plans": FIRST_PLANS.duplicate(true), "site": [], "harm": {},
		"members": {c.by: {"name": String(c.get("by_name", "")), "rank": "leader", "take": true, "power": POWER.start}}, "log": []}, true)
	return ""


## ---- Power and land


## A band of raiders as a clan: no home, no vault worth the name, one member who stands for them all.
static func band(name: String, mask: String, cord: String, t: int) -> Dictionary:
	return {"v": 1, "id": "band-%s" % name, "band": true, "name": name, "mask": mask, "cord": cord, "founded": t, "safe_until": 0, "stage": 0, "claims": [], "gate": 0,
		"vault": {"at": [0, 0], "items": {}}, "walls": {}, "plans": [], "site": [], "harm": {},
		"members": {"band": {"name": name, "rank": "leader", "take": true, "power": POWER.band}}, "log": []}


## A band that has settled: the same people with a camp of their own. "band" is false then, for its walls and ward stand.
static func settle(s: Dictionary, square: Array, gate: int, vault_at: Array, tier: int, goods: Dictionary) -> void:
	s.band = false
	s.claims.erase(square)
	s.claims.push_front(square.duplicate())
	s.gate = gate
	s.vault = {"at": vault_at.duplicate(), "items": goods.duplicate()}
	s.walls = {}
	s.harm = {}
	for k in edge(s):
		s.walls[k] = [tier, int(TIERS[tier].health), int(TIERS[tier].health)]
	s.stage = tier


## Whether the game runs this clan: one member stands for all its people, and its outer squares may lie anywhere.
static func pooled(s: Dictionary) -> bool:
	return s.get("members", {}).has("band")


static func most(s: Dictionary) -> int:
	return POWER.band if pooled(s) else POWER.most


static func power(s: Dictionary) -> int:
	var n := 0
	for id in s.get("members", {}):
		n += int(s.members[id].get("power", POWER.start))
	return n


## Whether it holds more land than its power can.
static func exposed(s: Dictionary) -> bool:
	return not s.is_empty() and s.claims.size() * int(POWER.square) > power(s)


static func beside(a: Array, b: Array) -> bool:
	return absi(int(a[0]) - int(b[0])) + absi(int(a[1]) - int(b[1])) == 1


## The squares that can go without cutting the rest in two, the farthest from home first. Never the home square.
static func outer(s: Dictionary) -> Array:
	var out: Array = []
	var from := 0 if s.get("band", false) else 1
	if pooled(s):
		return s.claims.slice(from)
	for i in range(from, s.claims.size()):
		var rest: Array = s.claims.duplicate()
		rest.remove_at(i)
		if _joined(rest):
			out.append(s.claims[i])
	if s.claims.is_empty():
		return out
	var o: Array = s.claims[0]
	out.sort_custom(func(a, b) -> bool:
		var da := absi(a[0] - o[0]) + absi(a[1] - o[1])
		var db := absi(b[0] - o[0]) + absi(b[1] - o[1])
		return da > db if da != db else a < b)
	return out


static func _joined(squares: Array) -> bool:
	if squares.is_empty():
		return true
	var seen := [squares[0]]
	var i := 0
	while i < seen.size():
		for q in squares:
			if not q in seen and beside(q, seen[i]):
				seen.append(q)
		i += 1
	return seen.size() == squares.size()


## "" when the clan could hold square q as well, whoever has it now, else why not. A band without land may start anywhere.
static func may_grow(s: Dictionary, q: Array) -> String:
	if s.is_empty():
		return "You have no clan yet"
	if q in s.claims:
		return "This land is yours"
	if not s.claims.is_empty() and not pooled(s) and not s.claims.any(func(o): return beside(o, q)):
		return "New land has to touch your own"
	if s.claims.size() >= LAND_MOST:
		return "A clan holds %d squares at most" % LAND_MOST
	var need: int = (s.claims.size() + 1) * int(POWER.square)
	if power(s) < need:
		return "%d squares need %d power, your clan has %s" % [s.claims.size() + 1, need / 100, said_power(power(s))]
	return ""


static func said_power(n: int) -> String:
	return "%.1f" % (floorf(n / 10.0) / 10.0)


## Clan `to` takes square q from clan `of`, which must be short of power. "" when done, else why not, with nothing changed.
static func overclaim(to: Dictionary, of: Dictionary, q: Array, t: int, dry := false) -> String:
	if not q in of.get("claims", []):
		return "They do not hold this land"
	if not exposed(of):
		return "%s has the power to hold this land" % of.name
	if not q in outer(of):
		return "Take it from the edge inward"
	var no := may_grow(to, q)
	if no != "" or dry:
		return no
	of.claims.erase(q)
	var had: Array = of.get("built", []).duplicate()
	var hurt: Dictionary = of.harm.duplicate()
	_forget_off(of)
	to.claims.append(q.duplicate())
	# What stands on the land goes with it.
	for p in had:
		if not p in of.built and may_build(to, p) == "":
			to.get_or_add("built", []).append(p)
			if hurt.has(slot(p)):
				to.harm[slot(p)] = hurt[slot(p)]
	_note(of, [t, String(to.name), "seized", "land", 1])
	if watch.is_valid():
		watch.call(to, {"do": "claim", "square": q})
	return ""


## Land was let go: damage and unbuilt pieces that are no longer on the clan's are nobody's to mend or raise.
static func _forget_off(s: Dictionary) -> void:
	for k: String in s.harm.keys():
		var at := k.split("|")
		if at.size() == 4 and not _on(s, at[0], int(at[1]), int(at[2]), int(at[3])):
			s.harm.erase(k)
	s.site = s.site.filter(func(p): return _on(s, kind(p[0]), p[1], p[2], p[3]))
	if s.has("built"):
		s.built.assign(s.built.filter(func(p): return _on(s, kind(p[0]), p[1], p[2], p[3])))


## Whether a building's piece stands on the clan's land: its kind and numbers as overworld_build.gd's slot() has them.
static func _on(s: Dictionary, kind: String, x: int, z: int, turn: int) -> bool:
	if kind == "p":
		return holds(s, x, z, 0.1)
	var cell := SQUARE / CELLS
	var mid := Vector2(x + 0.5, z + 0.5) if kind != "edge" else Vector2(x + 0.5, z) if turn == 0 else Vector2(x, z + 0.5)
	return holds(s, mid.x * cell, mid.y * cell, 0.1)


## ---- What a clan builds together (the shared war)


static func kind(id: String) -> String:
	return "p" if id in PROPS else "edge" if id in EDGES else "roof" if id == "roof" else "cell"


## A piece's spot, as overworld_build.gd's slot() writes it.
static func slot(p: Array) -> String:
	var k := kind(p[0])
	return "%s|%d|%d|%d" % [k, p[1], p[2], p[3] if k == "edge" else 0]


static func price_of(id: String) -> Dictionary:
	return COST.get(id, {})


## "" when the clan may have this piece where it says, else why not. The ground is the caller's to ask.
static func may_build(s: Dictionary, p: Array) -> String:
	if p.size() != 4 or not COST.has(p[0]):
		return "Nobody knows how to build that"
	if s.get("built", []).size() >= BUILT_MOST:
		return "No more room: a clan builds %d pieces at most" % BUILT_MOST
	if not _on(s, kind(p[0]), p[1], p[2], p[3]):
		return "Build on your clan's own land"
	var at := slot(p)
	if s.get("built", []).any(func(q): return slot(q) == at) or p[0] in EDGES and key_of(p) in edge(s):
		return "Something is built there"
	return may_watch(s, s.get("built", []), p[1], p[2]) if p[0] == "watch" else ""


## Whether a built piece stands: a raid may have brought it down, and then it is a heap until it is mended.
static func _held(s: Dictionary, p: Array) -> bool:
	var e: Array = s.harm.get(slot(p), [])
	return e.is_empty() or int(e[1]) > 0


## Whether wall p is one of the four round cell (x, z).
static func _under(p: Array, x: int, z: int) -> bool:
	return p[1] == x and (p[2] == z or p[2] == z + 1) if int(p[3]) == 0 else p[2] == z and (p[1] == x or p[1] == x + 1)


static func walls_round(s: Dictionary, x: int, z: int) -> int:
	return s.get("built", []).filter(func(q): return q[0] in WALLED and _under(q, x, z) and _held(s, q)).size()


## Roofs with fewer than two walls left under them come down. Returns their slots.
static func fell(s: Dictionary) -> Array:
	var out: Array = []
	for q in s.get("built", []):
		if q[0] == "roof" and _held(s, q) and walls_round(s, q[1], q[2]) < 2:
			hit_built(s, slot(q), "roof", 1 << 20)
			out.append(slot(q))
	return out


## What mending a damaged building takes, its harm being e: {id: n}.
static func mend_price(e: Array) -> Dictionary:
	var out := {}
	var full: int = BUILT[e[0]]
	var cost: Dictionary = POST_COST if e[0] == "standard" else KEEP_COST if e[0] == "tenshu" else price_of(e[0])
	for id in cost:
		var n := ceili(float(cost[id]) * (full - e[2]) / full)
		if n > 0:
			out[id] = n
	return out


## ---- Walls


static func key_of(p: Array) -> String:
	return "%d,%d,%d" % [p[1], p[2], p[3]]


## A stretch: [tier, health, the health it is paid up to].
static func wall(s: Dictionary, key: String) -> Array:
	return s.get("walls", {}).get(key, [0, TIERS[0].health, TIERS[0].health])


## The keys of every stretch round the land, the gate first and then side by side.
static func edge(s: Dictionary) -> Array:
	var gate := ""
	var out: Array = []
	for side in 4:
		for i in CELLS:
			var k := key_of(_edge_at(s, side, i))
			if i == 2 and side == int(s.gate):
				gate = k
			else:
				out.append(k)
	return [gate] + out


static func _edge_at(s: Dictionary, side: int, i: int) -> Array:
	var x0: int = s.claims[0][0] * CELLS
	var z0: int = s.claims[0][1] * CELLS
	return [["", x0 + i, z0, 0], ["", x0 + CELLS, z0 + i, 1], ["", x0 + i, z0 + CELLS, 0], ["", x0, z0 + i, 1]][side]


## The stage the whole ring has reached: its weakest stretch's.
static func stage_of(s: Dictionary) -> int:
	var low := TIERS.size() - 1
	for k in edge(s):
		low = mini(low, wall(s, k)[0])
	return low


## The trade somebody's skills give them: the highest of TRADES' skills at TRADE.level or more ("" if none). level(skill) -> int.
static func trade_of(level: Callable) -> String:
	var best := ""
	var top := int(TRADE.level) - 1
	for t: String in TRADES:
		if int(level.call(TRADES[t])) > top:
			top = int(level.call(TRADES[t]))
			best = t
	return best


static func has_trade(s: Dictionary, t: String) -> bool:
	for id in s.get("members", {}):
		if s.members[id].get("trade", "") == t:
			return true
	return false


## `cost` as the clan's trades leave it (never under 1 of a thing): {id: n}. mend: the price is a mending.
static func cut(s: Dictionary, cost: Dictionary, mend := false) -> Dictionary:
	var out := cost.duplicate()
	for id: String in out:
		if int(out[id]) > 1 and ((mend and has_trade(s, "smith")) or (id.ends_with("_log") and has_trade(s, "woodcutter")) or (id.ends_with("_ore") and has_trade(s, "miner"))):
			out[id] = maxi(floori(int(out[id]) * float(TRADE.cut)), 1)
	return out


## What it takes to bring stretch k to tier `to`, or to mend it (to = -1): {id: n}, less what comes back out of the old one.
static func price(s: Dictionary, k: String, to: int) -> Dictionary:
	var w := wall(s, k)
	var out := {}
	var full: int = TIERS[w[0]].health
	if to < 0:
		for id in TIERS[w[0]].cost:
			out[id] = ceili(float(TIERS[w[0]].cost[id]) * (full - w[2]) / full)
		return cut(s, out, true)
	for id in TIERS[to].cost:
		out[id] = int(TIERS[to].cost[id])
	for id in TIERS[w[0]].cost:
		out[id] = int(out.get(id, 0)) - floori(float(TIERS[w[0]].cost[id]) * w[2] / full)
	return cut(s, out)


## Pay for one stretch. "" when done, "-" when it needs nothing, else why not.
static func _pay(s: Dictionary, k: String, to: int) -> String:
	if not k in edge(s):
		return "That is not a wall of yours"
	var w := wall(s, k)
	if to >= TIERS.size():
		return "Nobody knows how to build that yet"
	if (to < 0 and w[2] >= int(TIERS[w[0]].health)) or (to >= 0 and to <= w[0]):
		return "-"
	var cost := price(s, k, to)
	for id in cost:
		if int(s.vault.items.get(id, 0)) < int(cost[id]):
			return "The vault is short of %s" % id
	_move(s, cost, -1)
	var tier: int = w[0] if to < 0 else to
	s.walls[k] = [tier, w[1], int(TIERS[tier].health)]
	return ""


## A blow of n on stretch k (a raid's, one day; nothing in the game strikes a wall yet). At 0 it is down.
static func hit(s: Dictionary, k: String, n: int) -> void:
	if not k in edge(s) or n < 1:
		return
	var w := wall(s, k)
	s.walls[k] = [w[0], maxi(w[1] - n, 0), maxi(w[2] - n, 0)]


## A blow of n on the building of piece `id` at `key`. Returns the health left; at 0 it is down.
static func hit_built(s: Dictionary, key: String, id: String, n: int) -> int:
	var e: Array = s.harm.get(key, [])
	if e.is_empty() or e[0] != id:
		e = [id, BUILT[id], BUILT[id]]
	s.harm[key] = [id, maxi(e[1] - n, 0), maxi(e[2] - n, 0)]
	return s.harm[key][1]


## The banner's health: 0 when it is broken (it can be mended; the clan keeps its land).
static func post(s: Dictionary) -> int:
	return s.get("harm", {}).get(POST, ["standard", BUILT.standard])[1]


## The keep's health: 0 while the clan has none, before it is up and once it is down. While it stands nobody robs the vault.
static func keep(s: Dictionary) -> int:
	return s.get("harm", {}).get(KEEP, ["tenshu", BUILT.tenshu])[1] if int(s.get("stage", 0)) >= STAGES.size() - 1 else 0


static func keep_stands(s: Dictionary) -> bool:
	return keep(s) > 0


## ---- Watchtowers. `pieces` is what is built: the save's own list, or a server's.


## Whether a watchtower may stand at (x, z): "" or why not.
static func may_watch(s: Dictionary, pieces: Array, x: float, z: float) -> String:
	if s.is_empty() or not holds(s, x, z, -1.5):
		return "A watchtower stands on your clan's land, inside the walls"
	var n := 0
	for p in pieces:
		if p[0] == "watch" and holds(s, p[1], p[2]):
			n += 1
			if Vector2(p[1] - x, p[2] - z).length() < WATCH.apart:
				return "Too near another watchtower"
	if n >= WATCH.most:
		return "A clan keeps %d watchtowers at most" % WATCH.most
	return "" if Vector2(s.vault.at[0] - x, s.vault.at[1] - z).length() > 2.6 else "Too near the vault"


## The watchtowers that stand and can shoot: [{"key": where its harm is kept, "at": [x, z]}, ...].
static func watches(s: Dictionary, pieces: Array) -> Array:
	var out: Array = []
	for p in pieces:
		var key := "p|%d|%d|0" % [p[1], p[2]]
		if p[0] == "watch" and holds(s, p[1], p[2]) and int(s.harm.get(key, ["", 1])[1]) > 0:
			out.append({"key": key, "at": [int(p[1]), int(p[2])]})
	return out


## A watchtower looses one arrow of the vault's. No member gives this order: whoever runs the raid does. False when there is none.
static func loose(s: Dictionary) -> bool:
	if int(s.vault.items.get(WATCH.arrow, 0)) < 1:
		return false
	_move(s, {WATCH.arrow: 1}, -1)
	return true


## Goods into the vault (sign 1) or out of it (-1), whatever the room.
static func _move(s: Dictionary, goods: Dictionary, sign: int) -> void:
	for id in goods:
		var n := int(s.vault.items.get(id, 0)) + int(goods[id]) * sign
		if n > 0:
			s.vault.items[id] = n
		else:
			s.vault.items.erase(id)


## A robbery in the log: one line for each raider and thing, its number growing. The line holds the raider's name, who is
## not among the members.
static func _robbed(s: Dictionary, line: Array) -> void:
	for i in range(s.log.size() - 1, maxi(s.log.size() - 12, -1), -1):
		var l: Array = s.log[i]
		if l[2] == "robbed" and l[1] == line[1] and l[3] == line[3] and line[0] - l[0] < 600:
			l[4] += line[4]
			return
	_note(s, line)


static func _note(s: Dictionary, line: Array) -> void:
	s.log.append(line)
	if s.log.size() > LOG_MAX:
		s.log = s.log.slice(-LOG_MAX)


static func stored(s: Dictionary) -> int:
	var n := 0
	for id in s.vault.items:
		n += int(s.vault.items[id])
	return n


static func room(s: Dictionary) -> int:
	return ROOM[clampi(int(s.stage), 0, ROOM.size() - 1)] + maxi(s.claims.size() - 1, 0) * ROOM_SQUARE


## A saved state made whole again: JSON turns whole numbers into floats. {} when it is not a clan this build can read.
static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).has_all(["v", "name", "mask", "cord", "claims", "vault", "members", "log"]):
		return {}
	var s: Dictionary = (raw as Dictionary).duplicate(true)
	if not s.claims is Array or not s.vault is Dictionary or not s.members is Dictionary or not s.log is Array or not s.vault.get("items") is Dictionary \
			or not s.vault.get("at") is Array or (s.claims.is_empty() and not s.get("band", false)):
		return {}
	for k in ["v", "founded", "safe_until", "stage", "gate"]:
		s[k] = int(s.get(k, 0))
	s.claims = s.claims.map(func(q): return [int(q[0]), int(q[1])])
	s.vault.at = [int(s.vault.at[0]), int(s.vault.at[1])]
	for id in s.vault.items:
		s.vault.items[id] = int(s.vault.items[id])
	s.log = s.log.map(func(l): return [int(l[0]), l[1], l[2], l[3], int(l[4])])
	for id in s.members:
		if s.members[id] is Dictionary:
			var m: Dictionary = s.members[id]
			m.name = String(m.get("name", ""))
			m.rank = String(m.get("rank", "member"))
			if not TRADES.has(m.get("trade", "")):
				m.erase("trade")
			m.take = m.rank == "leader" or bool(m.get("take", false))
			m.power = clampi(int(m.get("power", POWER.start)), 0, most(s))
	if s.has("gun"):
		if s.gun is Array and s.gun.size() == 2:
			s.gun = [int(s.gun[0]), int(s.gun[1])]
		else:
			s.erase("gun")
	var walls := {}
	var raw_walls: Variant = s.get("walls", {})
	if raw_walls is Dictionary:
		for k in raw_walls:
			if raw_walls[k] is Array and raw_walls[k].size() == 3:
				var t := clampi(int(raw_walls[k][0]), 0, TIERS.size() - 1)
				walls[k] = [t, clampi(int(raw_walls[k][1]), 0, TIERS[t].health), clampi(int(raw_walls[k][2]), 0, TIERS[t].health)]
	s.walls = walls
	s.site = _pieces(s.get("site"))
	if s.has("built"):
		s.built = _pieces(s.built).filter(func(p): return COST.has(p[0]))
	var harm := {}
	if s.get("harm") is Dictionary:
		for k in s.harm:
			var e: Variant = s.harm[k]
			if e is Array and e.size() == 3 and BUILT.has(e[0]):
				harm[k] = [e[0], clampi(int(e[1]), 0, BUILT[e[0]]), clampi(int(e[2]), 0, BUILT[e[0]])]
	s.harm = harm
	var plans: Array = []
	if s.get("plans") is Array:
		for pl in s.plans:
			if pl is Dictionary and not _pieces(pl.get("pieces")).is_empty():
				plans.append({"look": posmod(int(pl.get("look", 0)), 4), "pieces": _pieces(pl.pieces)})
	s.plans = plans
	if not s.mask in MASKS:
		s.mask = MASKS[0]
	if not CORDS.has(s.cord):
		s.cord = CORDS.keys()[0]
	return s


static func _pieces(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for p in raw:
			if p is Array and p.size() == 4 and p[0] is String:
				out.append([p[0], int(p[1]), int(p[2]), int(p[3])])
	return out


## The camp that stands on the claim, as pieces of the building grid (overworld_build.gd): a fence round the square with a
## gate in the middle of one side, the clan's standard, its vault and, at the last stage, the keep over it. Worked out from the state, so nothing of it is saved.
static func camp(s: Dictionary) -> Array:
	var out: Array = []
	for i in CELLS:
		for side in 4:
			var p := _edge_at(s, side, i)
			p[0] = EDGE[wall(s, key_of(p))[0]][1 if i == 2 and side == int(s.gate) else 0]
			out.append(p)
	var mid := [int((s.claims[0][0] + 0.5) * SQUARE), int((s.claims[0][1] + 0.5) * SQUARE)]
	out.append(["standard", mid[0], mid[1], int(s.gate)])
	out.append(["vault", s.vault.at[0], s.vault.at[1], int(s.gate)])
	if int(s.get("stage", 0)) >= STAGES.size() - 1:
		# Over the vault, but clear of the walls when the vault is near a corner.
		out.append(["tenshu", clampi(s.vault.at[0], mid[0] - 6, mid[0] + 6), clampi(s.vault.at[1], mid[1] - 6, mid[1] + 6), int(s.gate)])
	return out
