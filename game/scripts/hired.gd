extends RefCounted

## The clan's hired guards in the story's own save (docs/CLAN_WAR_STORY.md): paid in garlic, they keep the yard of the camp
## when raiders come, with the hero there or not. This is both the payroll (static; the save's `feud.guards`, a list of
## {"k": which of FOLK, "hurt": seconds until they are up again}) and, made anew for each raid, their side of it: raid_sim.gd holds
## it as `hired` and hands itself in at each call, so neither keeps the other in memory. Nobody pushes them out of the gate: they
## fight whoever comes in, and the bowman shoots over the wall from its step. In the east's pack; held by feud.gd.

const Rules := preload("res://scripts/war_rules.gd")
const Clan := preload("res://scripts/clan.gd")
## What one asks to come, and each of them after every raid. Who is not paid goes home.
const PRICE := 150
const WAGE := 30
## One for a fenced camp and one more for each better wall.
const MOST := 3
## Seconds in bed for one who was downed; percent of blows they answer; how far from the banner they fight (centimetres).
const BED := 600.0
const SKILL := 55
const YARD := 1500
## Who can be had, in this order.
const FOLK := [
	{"n": "Mild Peril", "w": "iron_longsword", "wear": ["duelists_hood", "duelists_leathers"],
		"hi": ["Nothing to report. I was asleep, but nothing woke me.", "Someone looked at the gate earlier. I looked back. They left.", "I have a scar for every raid. This one is from the kettle."]},
	{"n": "Nan Thatch", "w": "iron_longsword", "r": "hunters_bow", "wear": ["duelists_hood", "duelists_leathers"],
		"hi": ["I can hit a crow at sixty paces. It was my crow. We don't speak of it.", "Eat something. You look like a bowstring.", "Eighty-one years old and still nobody else's arrows fly straight."]},
	{"n": "Both Kevins", "w": "watch_glaive", "wear": ["duelists_hood", "worn_plate"],
		"hi": ["There were two of us at the interview. The other one is on nights.", "Kevin says all quiet. I agree with Kevin.", "One wage between us. We take turns being hungry."]},
]

## As raid_sim.gd's `crew`, by their ids there.
var crew := {}
## How many raiders they downed, and who of them went down.
var downs := 0
var fallen: Array = []
var _beats := {}


# ---------------------------------------------------------------- the payroll

static func roll(b: Dictionary) -> Array:
	if not b.get("guards") is Array:
		b["guards"] = []
	return b.guards


static func seats(st: Dictionary) -> int:
	return clampi(int(st.get("stage", 0)) + 1, 1, MOST)


## Who would come next, or -1.
static func next(b: Dictionary) -> int:
	for i in FOLK.size():
		if not roll(b).any(func(g: Dictionary) -> bool: return int(g.k) == i):
			return i
	return -1


## "" when hired and paid for, else why not.
static func hire(b: Dictionary, st: Dictionary) -> String:
	if roll(b).size() >= seats(st):
		return "That is all this camp can feed" if seats(st) >= MOST else "Better walls first: no guard sleeps behind these"
	if int(Run.data.gold) < PRICE:
		return "%s wants %d garlic" % [FOLK[next(b)].n, PRICE]
	Run.data.gold = int(Run.data.gold) - PRICE
	roll(b).append({"k": next(b), "hurt": 0.0})
	Run.save()
	return ""


static func rest(b: Dictionary, delta: float) -> void:
	for g: Dictionary in roll(b):
		g.hurt = maxf(float(g.hurt) - delta, 0.0)


static func well(b: Dictionary) -> Array:
	return roll(b).filter(func(g: Dictionary) -> bool: return float(g.hurt) <= 0.0)


## One line about each, for the clan's page.
static func said(b: Dictionary) -> Array:
	return roll(b).map(func(g: Dictionary) -> String:
		return String(FOLK[int(g.k)].n) + (", in bed %d min" % ceili(float(g.hurt) / 60.0) if float(g.hurt) > 0.0 else ", on watch"))


## After a raid: who fell goes to bed and all are paid, or go. Returns the report's line about it, "" with nobody on the roll.
func settle(b: Dictionary, banner: bool) -> String:
	if roll(b).is_empty():
		return ""
	var out := ""
	if not crew.is_empty() or not fallen.is_empty():
		out = "Your guards downed %d." % downs
	for g: Dictionary in roll(b):
		if int(g.k) in fallen:
			g.hurt = BED
			out += " %s is in bed." % FOLK[int(g.k)].n
	if banner:
		b.guards = []
		return (out + " With no camp to guard, they have gone home.").strip_edges()
	var paid := 0
	for g: Dictionary in roll(b).duplicate():
		if int(Run.data.gold) >= WAGE:
			Run.data.gold = int(Run.data.gold) - WAGE
			paid += WAGE
		else:
			roll(b).erase(g)
			out += " %s was not paid, and left." % FOLK[int(g.k)].n
	return (out + (" Wages: %d garlic." % paid if paid > 0 else "")).strip_edges()


# ---------------------------------------------------------------- in a raid (r: raid_sim.gd)

func muster(r: Object, b: Dictionary) -> void:
	for g: Dictionary in well(b):
		var k := int(g.k)
		var kit: Dictionary = FOLK[k]
		var id := "g%d" % k
		var at: Vector2i = r._free_near(_round(r, k, 0))
		var weapon: String = kit.w if r.sim.gear.has(kit.w) else "iron_longsword"
		r.sim.apply({"c": "join", "p": id, "name": kit.n, "x": at.x, "z": at.y, "w": weapon, "r": kit.get("r", "")})
		r.sim.step()
		r._ready(id, r.HOME, int(Rules.RAID.pace))
		r.sim.players[id].quiver = int(Rules.SHOT.most)
		var bot: RefCounted = (load("res://scripts/war_bot.gd") as GDScript).new(r.sim, id, {})
		bot.skill = SKILL
		bot.beat = Rules.RAID.beat
		bot.beats = _beats
		bot.way = r._way
		crew[id] = {"bot": bot, "bow": kit.has("r"), "i": k, "wear": kit.wear, "w": weapon, "goods": {}, "path": [], "goal": r.NONE, "re": 0, "sent": r.NONE, "last": r.NONE,
			"still": 0, "stuck": 0, "guard": true}


## Where guard k stands and walks: inside the gate, and round the banner and the vault.
func _round(r: Object, k: int, turn: int) -> Vector2i:
	var out: Vector2 = r.SIDES[int(r.clan.gate)]
	if k == 0:
		return r._mid + Vector2i((out * 600.0 + out.rotated(PI * 0.5) * (300.0 if turn % 2 == 0 else -300.0)).round())
	return r._mid + Vector2i((Vector2.from_angle(TAU * (k * 0.37 + (turn % 4) * 0.25)) * 480.0).round())


func think(r: Object) -> void:
	if r.clan.is_empty():
		return
	for id: String in crew:
		if r.sim.players.has(id):
			_think(r, id)


func _think(r: Object, id: String) -> void:
	var c: Dictionary = crew[id]
	var p: Dictionary = r.sim.players[id]
	var here := Vector2i(p.x, p.z)
	var post: Dictionary = r._post() if c.bow and int(p.quiver) > 0 else {}
	p.up = int(post.up) if not post.is_empty() and Vector2(here).distance_to(Vector2(post.at)) <= float(Rules.CAMP.post.hold) else 0
	c.bot.prey = _mark(r, p, not post.is_empty())
	if not post.is_empty() and r._hold(id, c, p, post):
		return
	if c.bot._fight(p, here):
		c.sent = r.NONE
		c.fighting = true
		return
	if c.get("fighting", false):
		c.fighting = false
		r.sim.apply({"c": "stop", "p": id})
	if p.act != "":
		return
	p.pace = int(Rules.CAMP.stroll)
	if r._go(id, c, p, _round(r, c.i, c.get("turn", 0)), 160) or c.stuck > 3:
		c.stuck = 0
		c["wait"] = int(c.get("wait", 40)) - 1
		if c.wait <= 0:
			c.erase("wait")
			c.turn = int(c.get("turn", 0)) + 1


## The nearest raider in the yard and in sight; from the wall's step, any within a bow's reach.
func _mark(r: Object, p: Dictionary, high: bool) -> String:
	var best := ""
	var near := int(Rules.SHOT.range) if high else YARD * 2
	for id: String in r.crew:
		if not r.sim.players.has(id):
			continue
		var o: Dictionary = r.sim.players[id]
		var d: int = r.sim._dist(p, o)
		if d < near and (high or Vector2(o.x - r._mid.x, o.z - r._mid.y).length() <= YARD) and not r._between(p, o):
			near = d
			best = id
	return best


## Somebody went down. True when it was one of the guards: the raid then has nothing more to do with it.
func took(r: Object, e: Dictionary) -> bool:
	if crew.has(e.by):
		downs += 1
	if not crew.has(e.p):
		return false
	fallen.append(int(crew[e.p].i))
	crew.erase(e.p)
	r.sim.players[e.p].clan = ""
	r.sim.apply({"c": "leave", "p": e.p})
	return true
