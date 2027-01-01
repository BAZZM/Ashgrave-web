extends RefCounted
## The ember trail: the Cinderlight's loose guide along the main story (owner's ask, 19 Dec).
##
## `goal()` names where the story wants the heir next: the current step of the first open main-line quest
## (quests.json `main`), or the giver of the next main-line quest that can be taken. A step is turned into a spot on
## the land: who to talk to, the place to reach, where the foe stands or roams, where the material is found, the
## tower gate for a relic or a guardian. With no main-line quest to follow, the quest at the head of the tracker.
##
## The trail is a dozen embers drifting ahead of the hero toward that spot. It keeps to the roads where the straight
## way is cut by the river, the canal or the town wall (`route`), and it is loose on purpose: it shows the next
## stretch only, sways, is seen through walls (it is a sight, not a thing), and stops short of the spot, where a slow ring marks the ground instead. One MultiMesh and one
## ring, two draws. G (or the line under the tracker) turns it off and on; the choice is kept in the save's settings.
##
## Made by Overworld when the land begins (never in War mode), with `load()`, so the title does not compile it.
## The HUD reads `line()` for the words under the tracker and `map_route()` for the map.

const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")

const WISPS := 12
const GAP := 3.0
const LEAD := 1.8
const NEAR := 9.0
const STEP := 4.0
## A metre off the road counts this many on it, so the trail takes a road that goes roughly the right way.
const OFF_ROAD := 1.35
const EMBER := Color("#FFB347")
const GOLD := Color("#FFE3A0")

## Where a region's foes are looked for when none is in sight.
const ANCHORS := {"meadow": Vector2(8, -62), "forest": Vector2(-110, -8), "marsh": Vector2(-60, 118),
	"quarry": Vector2(126, -30), "ruins": Vector2(126, -160), "ashlands": Vector2(-20, -150),
	"spa": Vector2(330, 62), "dale": Vector2(270, 40), "moor": Vector2(340, 150),
	"strid": Vector2(292, -118), "brim": Vector2(498, -2), "cove": Vector2(505, -100), "edge": Vector2(374, 247), "nab": Vector2(524, 302)}
## Where a gathered material is found (the rest come from foes: loot.json).
const MAT_AT := {"marigold": Vector2(30, 80), "bogroot": Vector2(-60, 118), "copper_ore": Vector2(120, -10),
	"iron_ore": Vector2(140, -30), "oak_log": Vector2(-80, 2), "pine_log": Vector2(-140, -8), "trout": Vector2(91, 90),
	"pike": Vector2(88, 113.5), "ashbloom": Vector2(-20, -150), "raw_meat": Vector2(8, -62), "meal_meat": Vector2(14, 6), "meal_pike": Vector2(85, 110),
	"tonic": Vector2(20, 22), "copper_nails": Vector2(-19, 13), "iron_rivets": Vector2(-19, 13), "arrow": Vector2(-22, 28),
	"meal_trout": Vector2(85, 110)}

var ow: Node3D
var on := true
var _mmi: MultiMeshInstance3D
var _ring: MeshInstance3D
var _goal := {}
var _goal_rev := -1
## A temporary detour. Leave the story selection and saved guide preference alone.
var job := ""
## A hall's door ("hall_<id>") the trail leads to for now, asked for by a tap on its mark on the map; "" for the story.
var hall := ""
## A quest picked off a city's notice board (overworld_board.gd): followed till it is done or the main line moves a step. "" for the story.
var asked := ""
var _story := ""
var _was_on := false
var _path := PackedVector2Array()
var _path_t := 9.0
var _flow := 0.0
var _show := 0.0
var _field_for := Vector2.INF
var _dist := PackedFloat32Array()
var _next := PackedInt32Array()

var _field_near := false
var _walls: Array = []
var _hit: Array = []
var _in_wall := {}
static var _nodes := PackedVector2Array()
static var _links: Array = []


func _init(owner_world: Node3D) -> void:
	ow = owner_world
	on = bool(Run.data.settings.get("guide", true))
	for a in OS.get_cmdline_user_args():
		if a == "--guide=off":
			on = false
	# The ending's film waits in memory alone. Quit before it began (at the result of the last fight), it would be lost for good.
	var ending := str(Run.data.get("flags", {}).get("ending", ""))
	if ending != "" and Quests.active("a3_after") and int(Quests.state("a3_after").get("step", 0)) == 0:
		Run.cutscene().call(&"event", "ending:" + ending)


func toggle() -> void:
	if job != "":
		toggle_job()
		return
	on = not on
	Run.data.settings["guide"] = on
	Run.save()
	Run.captions.append("The embers lead on." if on else "The embers rest. (G wakes them.)")


## The trail to a hall's door, or back to the story when it already leads there.
func lead_to(key: String) -> void:
	if job != "":
		toggle_job()
	hall = "" if hall == key else key
	asked = ""
	on = on or hall != ""
	_goal_rev = -1
	Run.captions.append("The embers lead to the red gate. Tap its mark again for your story." if hall != "" else "Back to the story.")


## The trail to quest `id` (its giver, or its next step); false, and back to the story, when it already leads there.
func follow(id: String) -> bool:
	if job != "":
		toggle_job()
	hall = ""
	asked = "" if asked == id else id
	_story = _story_at()
	on = on or asked != ""
	_goal_rev = -1
	return asked != ""


## The main line's quest and its step, or "" when the story does not lead.
static func _story_at() -> String:
	var id := quest()
	return "%s %s" % [id, Quests.state(id).get("step", -1)] if Quests.MAIN.has(id) else ""


# ---------------------------------------------------------------- where the story points

## The player's own choice of quest for the trail (the quest page's FOLLOW, `settings.follow`): it holds until that quest is
## done; asked for again it is let go. `guide`: the land's trail, which wakes and leaves any detour for it.
static func choose(id: String, guide: RefCounted = null) -> void:
	var same := str(Run.data.settings.get("follow", "")) == id
	Run.data.settings["follow"] = "" if same else id
	if guide != null and not same:
		guide.job = ""
		guide.hall = ""
		guide.asked = ""
		guide.on = true
		Run.data.settings["guide"] = true
	Quests.touch()
	Run.save()


## The quest the trail follows: the one the player chose (choose), else the open main-line quest that moved last this session (so a strand the player has just
## taken up, such as the road east, is followed until the tower's line moves again), else the first open one in the
## main line's order, else the first one that can be taken, else the head of the tracker. "" when there is nothing to follow.
static func quest() -> String:
	var f := str(Run.data.settings.get("follow", ""))
	if Quests.active(f) or Quests.QUESTS.has(f) and Quests.offerable(f):
		return f
	# While a child is missing the road east can wait; and the last stair waits for what else the story has open.
	var urgent: bool = ["a3_taken", "a3_raid", "a3_glass", "a3_rite"].any(func(q): return Quests.active(q))
	if Quests.active("a1_thirty_first"):
		return "a1_thirty_first"  # Maren hands out the walk to the tower in the same breath: the town first
	for id in Quests.recent + Quests.MAIN:
		if Quests.MAIN.has(id) and Quests.active(id) and id != "a3_court" and not (urgent and id.begins_with("rd_")):
			return id
	if Quests.active("a3_court"):
		return "a3_sluice" if Quests.offerable("a3_sluice") else "a3_court"
	for id in Quests.MAIN:
		if Quests.QUESTS.has(id) and Quests.offerable(id) and Quests.npc_shown(str(Quests.QUESTS[id].giver)):
			return id
	var t := Quests.tracker_ids()
	return t[0] if not t.is_empty() else ""


static func _place(id: String) -> Dictionary:
	for pl in Land.PLACES:
		if pl.id == id:
			return pl
	if id == "harry":  # his cart (harry.gd SPOT) is no place of the land's own
		return {"pos": Vector2(62, -8), "label": "Harry's cart"}
	return (load("res://scripts/dungeon_gate.gd") as GDScript).call(&"place", id) if id.begins_with("hall_") else {}


static func _at_place(id: String, quest_id: String, label := "") -> Dictionary:
	var pl := _place(id)
	if pl.is_empty():
		return {}
	if pl.pos.x > 650.0 and float(Run.data.ow_x) < 650.0:
		pl = _place("quay")  # aboard the Midnight: first to the boat
	return {"quest": quest_id, "person": pl.id if pl.type in ["npc", "smith"] else "", "pos": pl.pos, "label": label if label != "" else str(pl.label), "r": float(pl.get("r", 3.0))}


static func _npc(npc: String, quest_id: String) -> Dictionary:
	if not Quests.npc_shown(npc):
		return {}
	if npc == "villager":  # they walk about the square
		return _at_place("hearth", quest_id, "a villager in the square")
	if npc == "gerald":
		return {"quest": quest_id, "pos": Land.BUTTS.get_center(), "label": "Gerald at the butts", "r": 12.0}
	if Quests._high == 1:
		for w: Array in (load("res://scripts/overworld_high.gd") as GDScript).get(&"WHO"):
			if w[0] == npc:
				return {"quest": quest_id, "pos": (w[2] as Vector2) + Vector2(w[4].x, w[4].z), "label": "%s, at the top" % w[1], "r": 5.0}
	# The smith is a place of his own type; everyone else is an NPC of the same id.
	return _at_place(npc, quest_id, str(Quests.NPCS.get(npc, npc)))


## Where a foe is met: a quest foe at its place (foes.json `quest`), a wild one in its region.
static func _foe(foe: String, quest_id: String) -> Dictionary:
	var rows: Dictionary = Content.file("foes").get("quest", {})
	if rows.has(foe):
		var row: Dictionary = rows[foe]
		return _at_place(str(row.get("place", "")), quest_id, str(row.get("name", "")))
	for b in Land.BIOMES:
		if b == Land.biome_of(foe):
			if ANCHORS.has(b):
				return {"quest": quest_id, "pos": ANCHORS[b], "label": str(Land.BIOMES[b].name), "r": 26.0, "foe": foe}
	return {}


static func _mat(mat: String, quest_id: String) -> Dictionary:
	if MAT_AT.has(mat):
		var p: Vector2 = MAT_AT[mat]
		return {"quest": quest_id, "pos": p, "label": str(Land.BIOMES[Land.biome(p.x, p.y)].name), "r": 22.0}
	var tables: Dictionary = Content.dict("loot", "tables")
	var who := ""
	for foe in Land.FOES:
		# The weakest that carries it: the ore is the Delf's brutes', not a drummer's twice as strong at the land's other end.
		if who != "" and int(Land.FOES[foe].level) >= int(Land.FOES[who].level):
			continue
		for e in tables.get(foe, {}).get("entries", []):
			if str(e.get("id", "")) == mat:
				who = foe
				break
	return {} if who == "" else _foe(who, quest_id)


## Whoever gives the story's quest `id` speaks of this one first (Quests.talk): goods they still wait for, or an offer of theirs
## that comes before it. Brannoc's Cold Forge and bones stood so before the Mark, and Sister Wren's bogroot before the Drowned Bell.
## Change only the next stop. The chosen quest stays on the player's trail.
static func _first_asked(id: String) -> String:
	var npc := str(Quests.QUESTS[id].giver)
	for o: String in Quests.ids():
		if Quests.active(o) and Quests.step(o).do == "bring" and Quests.step_to(Quests.step(o)) == npc:
			return o
	for o: String in Quests.ids():
		if str(Quests.QUESTS[o].giver) == npc and Quests.offerable(o):
			return o
	return id


static func _missing(mats: Dictionary) -> String:
	for m in mats:
		if Run.mat(m) < int(mats[m]):
			return m
	return ""


## Goods to bring: where the first that is missing is found, then who waits for them, with the count as it stands.
static func _delivery(st: Dictionary, id: String) -> Dictionary:
	var need := _missing(st.mats)
	var target := _mat(need, id) if need != "" else {}
	if target.is_empty():
		target = _npc(Quests.step_to(st), id)
	if target.is_empty():
		return {}
	target.mats = st.mats
	target.need = need
	target.action = st.get("track", st.text)
	if need != "":
		var action := {"copper_ore": "Mine copper ore", "oak_log": "Cut oak logs",
			"bone": "Hunt Field Thralls for bones", "ember_ore": "Hunt Stone Brutes for ember ore"}
		target.have = Run.mat(need)
		target.action = "%s (%d/%d)" % [action.get(need, st.track), target.have, st.mats[need]]
	return target


static func _delivery_changed(g: Dictionary) -> bool:
	return g.has("mats") and (_missing(g.mats) != g.need or (g.need != "" and Run.mat(g.need) != g.have))


## {quest, pos, label, r[, foe, action]} for the story's next spot (or quest `id`'s), or {} when there is none on the land.
static func goal(id := "") -> Dictionary:
	if id == "":
		id = quest()
	if id == "":
		return {}
	var story := id
	if Quests.MAIN.has(id) and Quests.offerable(id):
		id = _first_asked(id)
	if not Quests.started(id):
		var giver := _npc(str(Quests.QUESTS[id].giver), id)
		if not giver.is_empty() and (id != story or id == "a2_mark"):
			giver.action = "Ask %s about %s" % [str(giver.label).trim_suffix(" the Smith"), Quests.QUESTS[id].name]
		return giver
	var st := Quests.step(id)
	match str(st.do):
		"talk", "choose":
			return _npc(Quests.step_to(st), id)
		"bring":
			return _delivery(st, id)
		"reach", "escort", "sea":
			return _at_place(str(st.place), id)
		"race":
			return _at_place("nab_post" if str(st.rival).begins_with("long_") else "nab_clock", id)
		"clear":
			return _at_place("hall_" + str(st.hall), id)
		"open":
			var high: Array = Land.HEIGHTS.get(str(st.chest), [])
			return {} if high.is_empty() else {"quest": id, "pos": high[0], "label": str(high[1]), "r": 10.0}
		"feud":
			return _feud(str(st.what), id)
		"kill":
			return _foe(str(st.foes[0]), id) if not (st.foes as Array).is_empty() else {}
		"find", "win":
			return _at_place("tower", id)
		"lamps":
			for i in Land.LAMPS.size():
				if not (Run.data.get("edge_lamps", []) as Array).any(func(n): return int(n) == i):
					return {"quest": id, "pos": Land.LAMPS[i], "label": "a dark lantern", "r": 3.0}
		"feat":
			return _npc(str(Quests.QUESTS[id].giver), id)
	return {}


## The clan war's steps (feud.gd): the rival's camp for what is done there (only roughly, until it has been found), else the
## clan's own land, or some free land to begin on.
static func _feud(what: String, id: String) -> Dictionary:
	var theirs: Dictionary = Run.data.get("rival", {})
	var other: Dictionary = Run.data.get("rival2", {})
	if theirs.get("band", true) and not other.get("band", true):
		theirs = other  # the one of the two that has a camp
	var ours: Dictionary = Run.data.get("clan", {})
	var sq := func(s: Dictionary) -> Vector2: return (Vector2(s.claims[0][0], s.claims[0][1]) + Vector2(0.5, 0.5)) * 20.0
	if what in ["found", "wall", "home", "banner"] and not theirs.is_empty() and not theirs.get("band", true) and not theirs.claims.is_empty():
		if theirs.get("seen", false):
			return {"quest": id, "pos": sq.call(theirs), "label": str(theirs.name), "r": 26.0}
		return {"quest": id, "pos": sq.call(theirs) + Vector2(24, -18), "label": "Cannon ruts", "r": 45.0}
	if not ours.is_empty():
		return {"quest": id, "pos": sq.call(ours), "label": str(ours.name), "r": 14.0}
	return {"quest": id, "pos": ANCHORS.meadow, "label": "Free land", "r": 26.0}


# ---------------------------------------------------------------- the way there

## The roads as points every STEP metres, joined along each road and where two roads meet.
static func _graph() -> void:
	if not _nodes.is_empty():
		return
	var road_of := PackedInt32Array()
	for ri in Land.ROADS.size():
		var road: Array = Land.ROADS[ri]
		var first := true
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var n := maxi(int(ceil(a.distance_to(b) / STEP)), 1)
			for k in range(0 if first else 1, n + 1):
				_nodes.append(a.lerp(b, float(k) / n))
				road_of.append(ri)
				_links.append([])
				if not (first and k == 0):
					_link(_nodes.size() - 2, _nodes.size() - 1)
			first = false
	for i in _nodes.size():
		for j in range(i + 1, _nodes.size()):
			if road_of[i] != road_of[j] and _nodes[i].distance_to(_nodes[j]) < STEP * 1.2:
				_link(i, j)
	# Ballusbag's roads meet on its hearth: the trail passes it by.
	for i in _nodes.size():
		if _nodes[i].distance_to(Vector2(0, 22)) < 2.5:
			_nodes[i].x += 1.9


static func _link(a: int, b: int) -> void:
	(_links[a] as Array).append(b)
	(_links[b] as Array).append(a)


## Whether the straight walk from a to b meets no open water and no wall.
static func clear(a: Vector2, b: Vector2) -> bool:
	# Counted back from b, the end that stays: counted from the hero, the same bank was met or missed by where each step fell.
	var far_ := a.distance_to(b)
	for i in int(far_ / 1.6) + 2:
		var p := b.move_toward(a, minf(i * 1.6, far_))
		if Land.wall_hit(p.x, p.y) or Land.is_water(p.x, p.y):
			return false
	# The mills and the press hall by their whole sides: a line that cut a corner was open or shut by where its steps fell.
	for r: Rect2 in Land.BLOCKS:
		if AABB(Vector3(r.position.x, -1.0, r.position.y), Vector3(r.size.x, 2.0, r.size.y)).intersects_segment(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y)) != null:
			return false
	return true


## The same, and no house or wall of the land round the hero stands on the line: what is over a metre and a half across and
## is higher than a step (a lamp or a crate is walked round without the trail's help).
## The room a body wants on each side of the trail's line past a house or a wall.
const ROOM := 0.45
## What rises more than this over the hero's feet stops them (solids.gd STEP, and a little for the slope): Saltcote's bales are
## knee high, and the trail led straight into them.
const KERB := 0.5


func _open(a: Vector2, b: Vector2) -> bool:
	_hit = []
	if not clear(a, b):
		return false
	var mid := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5
	if half > 60.0:
		return true
	var foot := Land.walk_height(a.x, a.y)
	var first := 2.0
	for s in _walls:
		if mid.distance_to(Vector2(s[0], s[1])) < half + s[9] and s[7] + s[8] > foot + KERB and s[6] < foot + 2.2:
			var t: float = preload("res://scripts/solids.gd").enter(s, a, b, -0.15 if _by(s, a) or _by(s, b) else ROOM)
			if t < first:
				first = t
				_hit = s
	return first > 1.0


## Whether p is within a body's width of s, seen from above: a line that begins or ends against a wall is judged by the wall itself.
func _by(s: Array, p: Vector2) -> bool:
	var x: float = (p.x - s[0]) * s[2] - (p.y - s[1]) * s[3]
	var z: float = (p.x - s[0]) * s[3] + (p.y - s[1]) * s[2]
	return absf(x) <= s[4] + ROOM and absf(z) <= s[5] + ROOM


## The houses and walls within `r` of `c`, for `_open`: gathered once for a route, not once for each line it tries.
## The people, hearths and stations of the land's places are among them, as square as the trail goes round them, but for the one at `to`.
func _gather(c: Vector2, r: float, to: Vector2) -> void:
	_walls = []
	for pl in Land.PLACES:
		if pl.type in ["npc", "brazier", "station"] and c.distance_to(pl.pos) < 40.0 and to.distance_to(pl.pos) > 2.0:
			_walls.append(preload("res://scripts/solids.gd").box(pl.pos.x, pl.pos.y, 0.0, 1.8, 1.8, -INF, INF))
	for k in ow._chunks:
		for s in ow._chunks[k].solids:
			if maxf(s[4], s[5]) >= 1.5 and s[5] > 0.0 and c.distance_to(Vector2(s[0], s[1])) < r:
				_walls.append(s)


## For every road point, how far the spot is by road (and the point to walk to next): worked out once per spot.
func _field(to: Vector2) -> void:
	_graph()
	_field_for = to
	var n := _nodes.size()
	_dist.resize(n)
	_next.resize(n)
	var open: Array = []
	var best := -1
	for i in n:
		_dist[i] = 1.0e9
		_next[i] = -1
		var d := _nodes[i].distance_to(to)
		if best < 0 or d < _nodes[best].distance_to(to):
			best = i
		if d < 70.0 and _open(_nodes[i], to):
			_dist[i] = d * OFF_ROAD
			open.append(i)
	if open.is_empty() and best >= 0:
		# Nothing in sight of the spot (it stands past water): the nearest road point will have to do.
		_dist[best] = _nodes[best].distance_to(to) * OFF_ROAD
		open.append(best)
	while not open.is_empty():
		var at := 0
		for k in open.size():
			if _dist[open[k]] < _dist[open[at]]:
				at = k
		var u: int = open[at]
		open.remove_at(at)
		for v: int in _links[u]:
			var nd := _dist[u] + _nodes[u].distance_to(_nodes[v])
			if nd < _dist[v] - 0.01:
				_dist[v] = nd
				_next[v] = u
				if not open.has(v):
					open.append(v)


## The walk from `from` to `to` as a line of points: straight where that is open and not much longer than the
## roads, else onto the nearest useful road point and along the roads.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	# Worked out again once the hero is near: only then is the land round the spot there, with its houses.
	var close := from.distance_to(to) < 90.0
	if _field_for != to or close != _field_near:
		_gather(to, 80.0, to)
		_field(to)
		_field_near = close
	_gather(from, 130.0, to)
	var direct := from.distance_to(to)
	var direct_ok := direct < 6.0 or _open(from, to)
	if not direct_ok and direct < 60.0:
		# Something stands in the straight way to a near place: round its corner, if that is all it takes.
		var corner := _round(from, to)
		if is_finite(corner.x):
			return PackedVector2Array([from, corner, to])
	var cands: Array = []
	for i in _nodes.size():
		if _dist[i] < 1.0e8:
			var d := from.distance_to(_nodes[i])
			if d < 160.0:
				cands.append([d * OFF_ROAD + _dist[i], i])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var start := -1
	var shut: Array = []
	for c in cands:
		if shut.size() >= 10 or direct_ok and c[0] >= direct * OFF_ROAD:
			break
		var at := _nodes[c[1]]
		# (past one that is shut off, its neighbours on the same road are too: ten tries reach further along)
		if shut.any(func(s: Vector2) -> bool: return s.distance_to(at) < 9.0):
			continue
		if _open(from, at):
			start = c[1]
			break
		shut.append(at)
	if start < 0 and not direct_ok and not cands.is_empty():
		# The best of them lie past water or a wall (the far bank's roads): the nearest road that can be walked to, then.
		var near := cands.duplicate()
		near.sort_custom(func(a, b): return _nodes[a[1]].distance_squared_to(from) < _nodes[b[1]].distance_squared_to(from))
		for k in mini(near.size(), 12):
			if _open(from, _nodes[near[k][1]]):
				start = near[k][1]
				break
	if start < 0 and not direct_ok and not cands.is_empty():
		start = cands[0][1]
	# A road point just behind the hero, with the next one before them: on to the next, or the embers begin by leading back.
	if start >= 0 and _next[start] >= 0 and (_nodes[start] - from).dot(_nodes[_next[start]] - from) < 0.0 and _open(from, _nodes[_next[start]]):
		start = _next[start]
	var out := PackedVector2Array([from])
	var guard := 0
	while start >= 0 and guard < 600:
		out.append(_nodes[start])
		start = _next[start]
		guard += 1
	out.append(to)
	if not _open(from, out[1]):
		var by := _round(from, out[1])
		if is_finite(by.x):
			out.insert(1, by)
	return out


## A wall stands between a and b: the corner of it to walk round by (the shorter way that is open both sides), or NAN.
func _round(a: Vector2, b: Vector2) -> Vector2:
	var s: Array = _hit
	var best := Vector2(NAN, NAN)
	if s.is_empty():
		return best
	var least := INF
	for i in 4:
		var x: float = (s[4] + ROOM + 0.5) * (1.0 if i < 2 else -1.0)
		var z: float = (s[5] + ROOM + 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var c := Vector2(s[0] + x * s[2] + z * s[3], s[1] - x * s[3] + z * s[2])
		var d := a.distance_to(c) + c.distance_to(b)
		if d < least and _open(a, c) and _open(c, b):
			least = d
			best = c
	return best


# ---------------------------------------------------------------- what the HUD asks

func toggle_job(restart := false) -> void:
	if job == "" or restart:
		if job == "":
			_was_on = on
		on = true
		job = "post"
		Run.captions.append("Follow the embers. Tap the job line to return to your story.")
	else:
		job = ""
		on = _was_on
		Run.captions.append("Back to the story." if on else "The embers rest.")
	_goal_rev = -1
	_path_t = 9.0
	_path.clear()


## A voluntary first fight. No new spawn or quest flag. The next story
## step, another job, a cancelled trail or the lesson itself ends the detour.
func can_seek_blade() -> bool:
	return not Run.data.tutorial_done and Quests.active("oath") and int(Quests.state("oath").get("step", 0)) == 0 and job in ["", "blade"] and ow.war == null


func first_blade() -> void:
	if job == "blade":
		toggle_job()
		return
	if not can_seek_blade():
		return
	_was_on = on
	on = true
	job = "blade"
	_goal = _foe("thrall", "")
	# Leave by the road before tracking an individual. Cutting through
	# the houses can send the trail back and forth between two fields.
	if Land.biome(ow.hero_pos.x, ow.hero_pos.z) == "village":
		_goal = {"quest": "", "pos": Vector2(0, Land.VILLAGE.y - Land.VILLAGE_R - 3.0), "label": "North road", "r": 2.0, "road": true}
	_path_t = 9.0
	_path.clear()
	Run.captions.append("First blade. Follow the embers to a Field Thrall. Open Quests to turn back.")


func _job_goal() -> Dictionary:
	if job == "blade":
		if can_seek_blade() and not _goal.is_empty():
			if _goal.has("road") and Land.biome(ow.hero_pos.x, ow.hero_pos.z) != "village":
				_goal = _foe("thrall", "")
				_path.clear()
			return _goal
		toggle_job()
		return current()
	if job == "marked":  # the way to the marked foe whose contract is held (hunts.gd)
		_goal = ow.hunts.goal()
		if not _goal.is_empty():
			return _goal
		toggle_job()
		return current()
	var task: Dictionary = Run.data.task
	var phase := job
	if not task.is_empty():
		phase = "claim" if int(task.have) >= int(task.need) else "hunt"
	elif job == "claim" or job == "hunt":
		phase = "smith"
	if phase != job or _goal_rev == -1:
		job = phase
		_goal_rev = Quests.rev
		_path_t = 9.0
		_path.clear()
		match job:
			"post": _goal = _at_place("task", "")
			"claim": _goal = _at_place("task", "", "Tally Post")
			"smith": _goal = _at_place("smith", "")
			"hunt": _goal = _foe(str(task.foe), "")
		if _goal.is_empty():
			toggle_job()
			return current()
	return _goal


func current() -> Dictionary:
	if job != "":
		return _job_goal()
	# Gathering or spending materials can change the next stop without advancing a quest.
	if _goal_rev != Quests.rev or _delivery_changed(_goal):
		_goal_rev = Quests.rev
		if asked != "" and (not Quests.active(asked) and not Quests.offerable(asked) or _story_at() != _story):
			asked = ""
		_goal = goal(asked) if hall == "" else _at_place(hall, "")
		if _goal.is_empty() and asked != "":
			_goal = goal()
		_path_t = 9.0
	return _goal


## How far the spot is along the trail, in metres.
func far() -> float:
	var d := 0.0
	for i in _path.size() - 1:
		d += _path[i].distance_to(_path[i + 1])
	return d


## The words under the tracker, or "" with nothing to follow.
func line() -> String:
	var g := current()
	if g.is_empty():
		# A quest picked with FOLLOW whose step has no one spot: say so, rather than go out without a word.
		return "The embers cannot find this one: look in your quests" if on and Quests.active(quest()) else ""
	if not on:
		return "The embers rest" if Look.pad() else "The embers rest  (G)"
	if _path.is_empty():
		return str(g.get("action", g.label))
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	# For a named person, the very same target must have won the interaction prompt.
	# A roof, a nearby chest or a rival conversation can still put them out of reach.
	var person := str(g.get("person", ""))
	var here := hero.distance_to(g.get("target", g.pos)) <= float(g.r) + 2.0
	if person != "":
		here = ow.near.get("id", "") == person and ow.near.get("type", "") in ["npc", "smith"]
	if here and job == "blade" and g.has("foe"):
		return "First blade   /   Approach the Field Thrall" if g.r < 3.0 else "First blade   /   Search the fields for a Thrall"
	if here:
		if g.has("action"):
			return str(g.action)
		return "The embers gather here: %s" % g.label
	var total := far()
	var way := _along(minf(18.0, total)) - hero
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var dir: String = names[posmod(int(round(way.angle() / (PI / 4.0))), 8)]
	# Walk to the person, or to the boundary of a search area. Keep the last ten metres legible.
	var left := total if person != "" else total - float(g.r)
	var metres := maxi(1, roundi(left)) if left < 10.0 else roundi(left / 5.0) * 5
	if job == "blade":
		return "First blade   /   %s   %d m %s" % [g.label, metres, dir]
	if g.has("action"):
		return "%s   /   %d m %s" % [g.action, metres, dir]
	return "The embers lean %s toward %s, %d m" % [dir, g.label, metres]


## A point a little way down the trail, for the HUD's pointer when the trail runs off the screen; null with no trail.
func cue() -> Variant:
	var g := current()
	if not on or g.is_empty() or _path.size() < 2:
		return null
	var total := far()
	if total < NEAR:
		return null
	var p := _along(minf(12.0, total))
	return Vector3(p.x, ow.walk_y(p.x, p.y) + 0.8, p.y)


## The trail for the map: its points, or none when it is off.
func map_route() -> PackedVector2Array:
	return _path if on and not current().is_empty() else PackedVector2Array()


# ---------------------------------------------------------------- the embers

func _build() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 1.0))
	g.add_point(0.27, Color(1, 1, 1, 0.3))
	var tex := GradientTexture2D.new()
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = g
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 0.95)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = WISPS
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "EmberTrail"
	_mmi.multimesh = mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 80, 800))
	_mmi.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "vertex_color_use_as_albedo": true, "albedo_texture": tex,
		"billboard_mode": BaseMaterial3D.BILLBOARD_ENABLED, "billboard_keep_scale": true,
		"disable_receive_shadows": true, "disable_fog": true, "no_depth_test": true}, "guide|ember")
	ow.add_child(_mmi)
	# The ring on the ground at the spot.
	var rg := Gradient.new()
	rg.set_color(0, Color(1, 1, 1, 0))
	rg.set_color(1, Color(1, 1, 1, 0))
	rg.add_point(0.62, Color(1, 1, 1, 0.0))
	rg.add_point(0.7, Color(1, 1, 1, 0.85))
	rg.add_point(0.8, Color(1, 1, 1, 0.0))
	var rt := GradientTexture2D.new()
	rt.width = 64
	rt.height = 64
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(1.0, 0.5)
	rt.gradient = rg
	var disc := QuadMesh.new()
	disc.size = Vector2(1, 1)
	disc.orientation = PlaneMesh.FACE_Y
	_ring = MeshInstance3D.new()
	_ring.name = "EmberRing"
	_ring.mesh = disc
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color(EMBER.r, EMBER.g, EMBER.b, 0.8),
		"albedo_texture": rt, "cull_mode": BaseMaterial3D.CULL_DISABLED, "disable_receive_shadows": true,
		"disable_fog": true}, "guide|ring")
	ow.add_child(_ring)


## A foe of the kind the step asks for that is in sight, nearest first; else the region's anchor.
func _aim(g: Dictionary, hero: Vector2) -> Vector2:
	if not g.has("foe"):
		return g.pos
	var best := 70.0
	var at: Vector2 = g.pos
	# One just past the town wall is near only as the crow flies: aimed at from inside, the trail swung between two gates.
	var inside := hero.distance_to(Land.VILLAGE) < Land.WALL_R
	for e in ow.ents:
		if job == "blade" and (e.has("band") or e.has("sworn") or e.has("bout")):
			continue
		if e.type == "foe" and e.get("wild", "") == g.foe:
			var p := Vector2(e.pos.x, e.pos.z)
			if p.distance_to(hero) < best and (p.distance_to(Land.VILLAGE) < Land.WALL_R) == inside and not _walled(p):
				best = p.distance_to(hero)
				at = p
	return at


## Whether p is inside a house or a tower, where a foe's wandering can leave it (the keep's corner tower, -28,-20): nobody gets
## to it there. Kept per metre of ground, for it is asked every frame.
func _walled(p: Vector2) -> bool:
	var at := Vector2i(p.round())
	if not _in_wall.has(at):
		if _in_wall.size() > 200:
			_in_wall.clear()
		var foot := Land.walk_height(p.x, p.y)
		_in_wall[at] = ow._chunks.values().any(func(c: Variant) -> bool: return c.solids.any(func(s: Array) -> bool:
			return minf(s[4], s[5]) >= 1.5 and s[7] > foot + 2.2 and s[6] < foot + 1.0 and absf((p.x - s[0]) * s[2] - (p.y - s[1]) * s[3]) < s[4] and absf((p.x - s[0]) * s[3] + (p.y - s[1]) * s[2]) < s[5]))
	return _in_wall[at]


## The point `d` metres along the path.
func _along(d: float) -> Vector2:
	for i in _path.size() - 1:
		var seg := _path[i].distance_to(_path[i + 1])
		if d <= seg or i == _path.size() - 2:
			return _path[i].lerp(_path[i + 1], clampf(d / maxf(seg, 0.01), 0.0, 1.0))
		d -= seg
	return _path[_path.size() - 1]


func tick(delta: float) -> void:
	var g := current()
	var want := on and not g.is_empty()
	_show = move_toward(_show, 1.0 if want else 0.0, delta * 1.5)
	if _mmi == null:
		if not want:
			return
		_build()
	_mmi.visible = _show > 0.01
	_ring.visible = _mmi.visible
	if not _mmi.visible or g.is_empty():
		return
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var aim := _aim(g, hero)
	_path_t += delta
	if _path_t > 0.5 or _path.is_empty():
		_path_t = 0.0
		# Once the trail finds a live quarry, measure to that foe instead of
		# subtracting a whole region's search radius from the last few metres.
		if job in ["hunt", "blade"] and g.has("foe"):
			g.target = aim
			g.r = 2.0 if aim != g.pos else 26.0
			g.label = Land.FOES[g.foe].name if aim != g.pos else Land.region_of(g.foe)
		_path = route(hero, aim)
	else:
		_path[0] = hero
	var total := far()
	var stop := maxf(total - minf(float(g.r), 4.0), 0.0)
	_flow = fmod(_flow + delta * 1.1, GAP)
	var t: float = ow._t
	var mm := _mmi.multimesh
	var here := total < NEAR + float(g.r)
	for i in WISPS:
		var d := LEAD + i * GAP + _flow
		var k := (i * GAP + _flow) / (WISPS * GAP)
		var a := minf(minf(k * 8.0, (1.0 - k) * 3.0), 1.0) * _show
		if d > stop:
			a = 0.0
		var p := _along(minf(d, stop))
		var nx := _along(minf(d + 0.6, total)) - p
		var side := Vector2(-nx.y, nx.x).normalized() * sin(t * 0.9 + i * 1.7) * 0.55
		p += side
		var y: float = ow.walk_y(p.x, p.y) + 0.75 + 0.22 * sin(t * 1.6 + i * 2.1)
		var s := 1.0 + 0.3 * sin(t * 2.3 + i * 0.9)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(p.x, y, p.y)))
		var c := EMBER.lerp(GOLD, 0.5 + 0.5 * sin(t * 3.1 + i * 1.3))
		mm.set_instance_color(i, Color(c.r, c.g, c.b, a * 0.95))
	# The ring: on the spot itself for a person or a place, wide for a region; brighter when close.
	var rr := maxf(minf(float(g.r), 3.0) * 0.9, 1.4) * (1.0 + 0.08 * sin(t * 2.0))
	_ring.position = Vector3(aim.x, ow.walk_y(aim.x, aim.y) + 0.08, aim.y)
	_ring.scale = Vector3(rr * 2.0, 1.0, rr * 2.0)
	_ring.rotation.y = t * 0.3
	_ring.visible = _show > 0.01 and (not g.has("foe") or aim != g.pos) and hero.distance_to(aim) < 90.0
	if here and not g.has("foe"):
		_ring.scale *= 1.15
