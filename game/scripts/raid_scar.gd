extends RefCounted

## The scar map: what a raid did, laid on the camp as it stood when the horn blew. The rules alone, on plain data that a save can hold
## (raid_scar_page.gd draws it, raid.gd feeds it; docs/p09/clans.md). It takes the raid's own events, a story raid's (raid_*) or the shared
## war's (o_*), and keeps of them only what somebody of the clan could have witnessed:
##
##   - on the clan's own land and HEM round it (the horn, the walls and the tracks there tell it), or
##   - within EYE of the hero or of a hired guard on their feet at that moment.
##
## A sack's trail therefore stops where it was last seen. No later point, no gun, no way in and no camp of the enemy's is kept, so
## that nothing drawn from this, or read out of the save, can tell where they went.
##
## One thing may be pinned on it: the broken wall to mend, or the end of the trail to look at. A pin is a mark and pays nothing.

const Clan := preload("res://scripts/clan.gd")
const CELL := 400  # a stretch of wall, in cm (clan.gd's edges)
const EYE := 2200
const HEM := 400
const STEP := 250  # between two points of a trail
const POINTS := 48
const TRAILS := 6
const MARKS := 24
const DIRS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
## The shared war's names for the same things.
const SAME := {"o_wall": "raid_wall", "o_took": "raid_robbed", "o_pull": "raid_banner", "o_fallen": "raid_fallen", "o_seized": "raid_seized", "o_drop": "raid_down"}

## {"v", "at", "from", "plan": {"name", "mask", "cord", "claims", "gate", "vault", "walls": {key: [tier, health]}}, "marks": [{"t", "what", "x", "z", ...}],
## "sacks": [{"goods", "way": [[x, z, t, 1 after a gap]], "left": t or -1, "end": "" | "gone" | "down"}], "pin": {} or {"what", "x", "z", "key"}}. cm, and ticks of 0.1 s from the horn.
var rec := {}
var _t0 := 0
var _of := {}  # who carries -> index in rec.sacks
var _lost := {}  # who was out of sight at the last look
var _clan := ""  # this clan's id, in the shared war: only what is done to it counts


## The camp as it stands now is the plan. `from`: the side the horn told of.
func begin(st: Dictionary, from: String, tick: int, at: int, id := "") -> void:
	_t0 = tick
	_clan = id
	var walls := {}
	for k: String in Clan.edge(st):
		var w := Clan.wall(st, k)
		walls[k] = [int(w[0]), int(w[1])]
	rec = {"v": 1, "at": at, "from": from, "marks": [], "sacks": [], "pin": {}, "plan": {"name": st.name, "mask": st.mask, "cord": st.cord, "gate": int(st.gate),
		"claims": (st.claims as Array).duplicate(true), "vault": [int(st.vault.at[0]) * 100, int(st.vault.at[1]) * 100], "walls": walls}}


## A record as a save gives it back (numbers come back as floats), or {} when it is not one.
static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).has_all(["v", "plan", "marks", "sacks", "pin"]) or int(raw.v) != 1 or not raw.plan is Dictionary \
			or not raw.plan.get("claims") is Array or not raw.marks is Array or not raw.sacks is Array or not raw.pin is Dictionary or (raw.plan.claims as Array).is_empty():
		return {}
	return raw


# ---------------------------------------------------------------- what was witnessed

static func on_land(claims: Array, x: float, z: float, hem := 0) -> bool:
	for q: Array in claims:
		if Rect2(q[0] * Clan.SQUARE * 100.0, q[1] * Clan.SQUARE * 100.0, Clan.SQUARE * 100.0, Clan.SQUARE * 100.0).grow(hem + 0.5).has_point(Vector2(x, z)):
			return true
	return false


func _seen(x: float, z: float, eyes: Array) -> bool:
	return on_land(rec.plan.claims, x, z, HEM) or eyes.any(func(e: Vector2i) -> bool: return Vector2(x - e.x, z - e.y).length() <= EYE)


## One event of the raid. `eyes`: where the clan's own stand on their feet, in cm.
func hear(e: Dictionary, eyes: Array = []) -> void:
	if rec.is_empty() or e.has("clan") and _clan != "" and e.clan != _clan:
		return
	var t := int(e.get("t", _t0)) - _t0
	var p := String(e.get("p", ""))
	match SAME.get(e.e, e.e):
		"raid_wall":
			if not rec.plan.walls.has(e.key) and e.key != Clan.KEEP:
				return  # a house or a fence, in the shared war
			var at := mid_of(e.key)
			if e.key == Clan.KEEP:
				at = Vector2(rec.plan.vault[0], rec.plan.vault[1])
			if _seen(at.x, at.y, eyes):
				_mark({"t": t, "what": "keep" if e.key == Clan.KEEP else "wall", "x": int(at.x), "z": int(at.y), "key": e.key, "down": bool(e.down)})
		"raid_robbed":
			if not _of.has(p) and rec.sacks.size() < TRAILS:
				_of[p] = rec.sacks.size()
				rec.sacks.append({"goods": {}, "way": [], "left": -1, "end": ""})
			if _of.has(p):
				var g: Dictionary = rec.sacks[_of[p]].goods
				for m in e.goods:
					g[m] = int(g.get(m, 0)) + int(e.goods[m])
		"raid_down":
			_close(p, "down")
		"raid_gone":
			_close(p, "gone")
		"raid_banner", "raid_fallen":
			var q: Array = rec.plan.claims[0]
			var fell: bool = SAME.get(e.e, e.e) == "raid_fallen"
			_mark({"t": t, "what": "banner", "x": roundi((q[0] + 0.5) * Clan.SQUARE * 100.0), "z": roundi((q[1] + 0.5) * Clan.SQUARE * 100.0), "down": fell})
		"raid_seized":
			_mark({"t": t, "what": "land", "x": roundi((e.square[0] + 0.5) * Clan.SQUARE * 100.0), "z": roundi((e.square[1] + 0.5) * Clan.SQUARE * 100.0), "down": true})


## Where those with a sack are, {who: Vector2i in cm}: whoever feeds this may know more than the clan does, and what it could not see is dropped here.
func step(tick: int, carriers: Dictionary, eyes: Array) -> void:
	for p: String in carriers:
		if not _of.has(p):
			continue
		var at: Vector2i = carriers[p]
		var s: Dictionary = rec.sacks[_of[p]]
		if not _seen(at.x, at.y, eyes):
			_lost[p] = true
			continue
		if s.left < 0 and not s.way.is_empty() and not on_land(rec.plan.claims, at.x, at.y):
			s.left = tick - _t0
		var last: Array = s.way.back() if not s.way.is_empty() else []
		if last.is_empty() or _lost.has(p) or Vector2(at.x - last[0], at.y - last[1]).length() >= STEP:
			s.way.append([at.x, at.y, tick - _t0, 1 if _lost.has(p) else 0])
			_lost.erase(p)
			if s.way.size() > POINTS:
				s.way = _thin(s.way)


## Every second point goes; the first, the last and the gaps stay.
static func _thin(way: Array) -> Array:
	var out: Array = []
	for i in way.size():
		if i % 2 == 0 or i == way.size() - 1 or way[i][3] == 1:
			out.append(way[i])
	return out


func _close(p: String, how: String) -> void:
	if _of.has(p):
		rec.sacks[_of[p]].end = how
		_of.erase(p)


func _mark(m: Dictionary) -> void:
	if rec.marks.size() < MARKS:
		rec.marks.append(m)
	else:
		rec.marks[-1] = m


# ---------------------------------------------------------------- what it says

## Whether it has anything to explain: a wall hit, a sack gone, a hand on the banner, land lost.
static func tells(r: Dictionary) -> bool:
	return not r.is_empty() and (not r.marks.is_empty() or r.sacks.any(func(s: Dictionary) -> bool: return s.end == "gone"))


static func mid_of(k: String) -> Vector2:
	var line := line_of(k)
	return (line[0] + line[1]) * 0.5


## A stretch's two ends, in cm.
static func line_of(k: String) -> Array:
	var p := k.split(",")
	if p.size() < 3:
		return [Vector2.ZERO, Vector2.ZERO]
	var a := Vector2(int(p[0]), int(p[1])) * CELL
	return [a, a + (Vector2(CELL, 0) if int(p[2]) == 0 else Vector2(0, CELL))]


static func dir(d: Vector2) -> String:
	return DIRS[posmod(roundi(d.angle() / (PI * 0.25)), 8)]


static func _mid(r: Dictionary) -> Vector2:
	var q: Array = r.plan.claims[0]
	return (Vector2(q[0], q[1]) + Vector2(0.5, 0.5)) * Clan.SQUARE * 100.0


static func clock(t: int) -> String:
	return "%d:%02d" % [t / 600, t / 10 % 60]


static func _last(r: Dictionary, what: String) -> Dictionary:
	var out := {}
	for m: Dictionary in r.marks:
		if m.what == what:
			out = m
	return out


## The sack that got away with the most, or {}.
static func away(r: Dictionary) -> Dictionary:
	var best := {}
	var most := 0
	for s: Dictionary in r.sacks:
		var n := 0
		for m in s.goods:
			n += int(s.goods[m])
		if s.end == "gone" and n > most and not s.way.is_empty():
			best = s
			most = n
	return best


## What happened in the order it did, [{"x", "z", "t", "head", "text"}, ...], four at most: the last wall hit, the sacks that went, the banner, the land.
## `words` turns goods into words.
static func story(r: Dictionary, words: Callable) -> Array:
	var out: Array = []
	var w := _last(r, "wall")
	var k := _last(r, "keep")
	if int(k.get("t", -1)) > int(w.get("t", -1)):
		out.append({"x": int(k.x), "z": int(k.z), "t": int(k.t), "head": "THE KEEP " + ("FELL" if k.down else "WAS HIT"), "text": "Through the gap in the wall."})
	elif not w.is_empty():
		out.append({"x": int(w.x), "z": int(w.z), "t": int(w.t), "head": "LAST WALL HIT", "text": "The %s side. It %s." % [dir(Vector2(w.x, w.z) - _mid(r)), "fell" if w.down else "held"]})
	var s := away(r)
	if not s.is_empty():
		var goods := {}
		var n := 0
		for o: Dictionary in r.sacks:
			if o.end == "gone":
				n += 1
				for m in o.goods:
					goods[m] = int(goods.get(m, 0)) + int(o.goods[m])
		var end: Array = s.way.back()
		var off := (Vector2(end[0], end[1]) - _mid(r))
		out.append({"x": int(end[0]), "z": int(end[1]), "t": int(end[2]), "head": "%s LAST SEEN" % ("THE SACK" if n == 1 else "%d SACKS" % n), "text": "%s. %d m to the %s, then nobody saw." % [words.call(goods), roundi(off.length() * 0.01), dir(off)]})
	var b := _last(r, "banner")
	if not b.is_empty():
		out.append({"x": int(b.x), "z": int(b.z), "t": int(b.t), "head": "YOUR BANNER", "text": "It came down." if b.down else "They had their hands on it. It stands."})
	var l := _last(r, "land")
	if not l.is_empty():
		out.append({"x": int(l.x), "z": int(l.z), "t": int(l.t), "head": "LAND LOST", "text": "They staked the square to the %s." % dir(Vector2(l.x, l.z) - _mid(r))})
	out.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return a.t < c.t)
	return out


# ---------------------------------------------------------------- one choice

## What may be pinned now, for the clan as it stands (`st`, or {} when it has no land): [{"what", "x", "z", "key", "words"}, ...], two at most.
static func choices(r: Dictionary, st: Dictionary) -> Array:
	var out: Array = []
	var w := _last(r, "wall")
	if not w.is_empty() and hurt(st, w.key):
		out.append({"what": "mend", "x": int(w.x), "z": int(w.z), "key": w.key, "words": "MEND THAT WALL"})
	var s := away(r)
	if not s.is_empty():
		var end: Array = s.way.back()
		out.append({"what": "follow", "x": int(end[0]), "z": int(end[1]), "key": "", "words": "GO WHERE IT WAS SEEN"})
	return out


static func hurt(st: Dictionary, k: String) -> bool:
	if st.is_empty() or not k in Clan.edge(st):
		return false
	var w := Clan.wall(st, k)
	return int(w[1]) < int(Clan.TIERS[int(w[0])].health)


## One at a time: pinning another lets the first go, and pinning the same one again unpins it.
static func pin(r: Dictionary, c: Dictionary) -> void:
	r.pin = {} if r.pin.get("what", "") == c.what else {"what": c.what, "x": c.x, "z": c.z, "key": c.key}


## The pin is done with once the wall is whole or the hero stands at the trail's end: the words to say then, else "".
static func reached(r: Dictionary, st: Dictionary, x: float, z: float) -> String:
	var p: Dictionary = r.get("pin", {})
	if p.is_empty():
		return ""
	if p.what == "mend" and not hurt(st, p.key):
		r.pin = {}
		return "The wall they came through is whole again."
	if p.what == "follow" and Vector2(x - float(p.x), z - float(p.z)).length() < 500.0:
		r.pin = {}
		var s := away(r)
		var way: Array = s.get("way", [])
		var to := Vector2.ZERO
		if way.size() > 1:
			to = Vector2(way[-1][0], way[-1][1]) - Vector2(way[maxi(way.size() - 5, 0)][0], way[maxi(way.size() - 5, 0)][1])
		return "The tracks end here. They were heading %s." % dir(to) if to != Vector2.ZERO else "The tracks end here."
	return ""
