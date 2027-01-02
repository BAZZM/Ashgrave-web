extends RefCounted
## Who keeps the hours (docs/HOURS.md): in each of the five towns a few people with a job by the clock, who walk to it, do it
## and go in again; Ballusbag's market stalls, lane lamps and cat; a bench in each town to sit out the hours on; the stars. The
## light itself is hours_light.gd's.
##
## Everybody is where the clock says, worked out afresh each frame (`where`), so the clock may jump and a town may be left and come
## back to. Who they are and when is hours.json; both that and the lines they walk along are written by tools/hours_ways.py from tools/hours_plan.json. Indoors is
## not there at all. A part of play.gd: only where `Play.live(ow, "hours")`.

const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")
const Light := preload("res://land/hours_light.gd")

const DAY := 480.0        # seconds in a day (overworld.gd)
const SPEED := 1.7        # metres a second, where a row gives none
const LIVE := 78.0        # a town is set up when the hero is this near its middle
const GONE := 90.0        # and cleared away again from here
const SEE := 58.0         # a figure is made this near,
const LOSE := 70.0        # and given back this far
const MOST := 6           # figures at once
const SHADE := 13.0       # only this near do they throw a shadow: six of them in all their pieces cost more than the houses
const STOOD := 20.0       # and the townsfolk who stand where they stand
const STEP_ASIDE := 2.6   # they make room for a hero this near
const REACH := 3.0        # with somebody else to talk to this near, they have no prompt
const LAMP := Color("#FFB347")
const TAILS := ["AND NOWT", "AND ALL'S WELL", "SAME AS LAST NIGHT", "IT IS DARK", "GO TO SLEEP"]
const HOURS := ["TWELVE", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN"]
const SHOUTS := {"hush": ["SHHH.", "SHH."], "orders": ["LAST ORDERS!", "LAST ORDERS, EVERYBODY!"], "chase": ["GRAVY!", "COME HERE, GRAVY!"],
	"rant": ["SAY THAT AGAIN", "WHO ARE YOU LOOKING AT?", "NO. YOU LISTEN."], "sell": ["ROLL UP"], "late": ["SORRY! SORRY!", "MY DINNER!"],
	"doze": ["...FOUR...", "...WHERE WAS I..."], "run": ["ON YOUR LEFT!"]}
const SAT := {"dawn": ["You sit until it gets light. Nobody asks you to move.", "The sky goes the colour of a peach. You would have liked a peach."],
	"dusk": ["You sit until the lamps are lit. It is the most you have got done all week.", "The day goes by. You let it. It did not stop to talk."]}

class Person:
	var d: Dictionary
	var rows: Array = []      # each: {t, do, secs, p, at, end, loop, say, face}
	var lag := 0.0            # seconds behind the clock: they waited for somebody
	var aside := Vector2.ZERO
	var node: FighterVisual
	var hand: Skeleton3D
	var bone := -1
	var prop: MeshInstance3D
	var ent := {}
	var now := {}
	var said := 0
	var next := 0.0           # when they next do or shout something
	var stop := -1            # the stop they last did something at


var ow: Overworld
var ents: Array = []
var on := false
var data := {}
var people: Array = []
var town := ""
var cat: MeshInstance3D
var lamps: Array = []        # [{lit, at}]
# person -> [the sheet, open, his hats]
var stalls := {}

var _root: Node3D
var _solid: Array = []
var _givers: Array = []
var _look := 0.0
var _make := 0.0
var _last := -1.0
var _stars: MultiMeshInstance3D
var _turn := 0
var _glows: Array = []
var _glass: StandardMaterial3D
var _t := 0.0
var _busy := false


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	on = (load("res://land/play.gd") as GDScript).call(&"live", ow, "hours")
	if not on:
		return
	data = JSON.parse_string(FileAccess.get_file_as_string("res://land/hours.json"))
	for d: Dictionary in data.people:
		var p := Person.new()
		p.d = d
		for i in d.day.size():
			p.rows.append(_row(d, i))
		p.ent = {"id": "hour_" + str(d.id), "type": "spot", "verb": "TALK", "pos": Vector3(0, -999, 0), "label": d.name, "height": 2.3, "node": null, "use": _talk.bind(p)}
		people.append(p)


## A row of somebody's day with the second they come to each point of its line.
static func _row(d: Dictionary, i: int) -> Dictionary:
	var row: Dictionary = d.day[i]
	var r := {"t": float(row.t), "do": str(row.do), "secs": fposmod(float(d.day[(i + 1) % d.day.size()].t) - float(row.t), 1.0) * DAY, "p": PackedVector2Array(), "stay": PackedFloat32Array(),
		"at": PackedFloat32Array(), "loop": int(row.get("loop", -1)), "say": row.say, "face": row.get("face", [])}
	var s := 0.0
	for w: String in row.way.split(","):
		var n := w.split_floats(" ")
		var k: int = r.p.size()
		var q := Vector2(n[0], n[1])
		if k > 0:
			s += q.distance_to(r.p[k - 1]) / float(d.get("speed", SPEED))
		r.p.append(q)
		r.at.append(s)
		r.stay.append(n[2] if n.size() > 2 else 0.0)
		s += r.stay[k]
	r.end = s
	return r


# ---------------------------------------------------------------- where the clock has everybody

## Where somebody is at `day`, `ahead` seconds further on: {row, at, dir (the way they walk, or nothing), stop (the point they stand at, or -1), k (how fast), in}.
static func where(p: Person, day: float, ahead := 0.0) -> Dictionary:
	var row: Dictionary = p.rows[0]
	for r: Dictionary in p.rows:
		if fposmod(day - r.t, 1.0) < fposmod(day - row.t, 1.0):
			row = r
	var s := fposmod(day - row.t, 1.0) * DAY + ahead
	var k := 1.0
	if row.loop >= 0 and s > row.at[row.loop]:
		# Round a whole number of times, a little faster or slower for it, so that they end where the next row begins.
		var from: float = row.at[row.loop]
		var lap: float = row.end - from
		k = maxf(roundf((row.secs - from) / lap), 1.0) * lap / (row.secs - from)
		s = from + fmod((s - from) * k, lap)
	var n: int = row.p.size()
	var w := {"row": row, "at": row.p[n - 1], "dir": Vector2.ZERO, "stop": n - 1, "k": k, "in": row.do == "in"}
	for i in range(1, n):
		if s < row.at[i]:
			w["in"] = false
			w.at = row.p[i - 1]
			w.stop = i - 1
			var left: float = row.at[i - 1] + row.stay[i - 1]
			if s >= left:
				w.stop = -1
				w.at = w.at.lerp(row.p[i], (s - left) / maxf(row.at[i] - left, 0.001))
				w.dir = (row.p[i] - row.p[i - 1]).normalized()
			break
	return w


func person(id: String) -> Person:
	for p: Person in people:
		if p.d.id == id:
			return p
	return null


## The clock as somebody who has been held up has it.
func _clock(p: Person) -> float:
	return fposmod(ow.sky._day - p.lag / DAY, 1.0)


## Whether lamp `i` burns: from when the lamplighter reached it at dusk until he comes round at dawn.
func burns(i: int) -> bool:
	var p := person("lanty")
	var lit := _at_lamp(p.rows[0], i)
	return fposmod(_clock(p) - lit, 1.0) < fposmod(_at_lamp(p.rows[2], i) - lit, 1.0)


static func _at_lamp(row: Dictionary, i: int) -> float:
	for k in row.p.size():
		if row.stay[k] > 0.0:
			if i == 0:
				return row.t + (row.at[k] + 0.7) / DAY
			i -= 1
	return row.t


## Whether somebody is behind their stall.
func open(id: String) -> bool:
	var w := where(person(id), _clock(person(id)))
	return w.row.do == "sell" and w.stop == w.row.p.size() - 1


# ---------------------------------------------------------------- once a frame

func frame(delta: float) -> void:
	if not on:
		return
	_t += delta
	var day: float = ow.sky._day
	if _last >= 0.0:  # the clock runs on while a page is open: nobody walks off in the middle of a word
		var gone := fposmod(day - _last, 1.0) * DAY - delta
		if gone > 0.05 and gone < 40.0:
			for p: Person in people:
				if p.node != null:
					p.lag += gone
	_last = day
	_sky(day)
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		_near()
		for p: Person in people:
			if p.node != null:  # again and again, as their clothes arrive
				_shade(p.node, SHADE)
		# The town's own people, three at a time: the sun's shadows end a few steps past STOOD.
		var stood := ow.ents.filter(func(e: Dictionary) -> bool: return e.type in ["npc", "smith"] and not str(e.id).begins_with("hour_") and e.get("node") is Node3D and is_instance_valid(e.node))
		for i in mini(3, stood.size()):
			_turn = (_turn + 1) % stood.size()
			_shade(stood[_turn].node, STOOD)
	if town == "":
		return
	_make -= delta
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	for p: Person in people:
		if p.d.town == town:
			_live(p, hero, delta)
	if town == "ballusbag":
		_market()
		_cat(delta)


func _near() -> void:
	var hero := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if town != "":
		if hero.distance_to(_mid(town)) > GONE:
			_clear()
		else:
			_givers.clear()
			for e: Dictionary in ow.ents:
				if e.type in ["npc", "smith", "store", "task", "board", "station"] and e.id != "villager" and str(e.label) != "":
					_givers.append(Vector2(e.pos.x, e.pos.z))
			return
	for id: String in data.towns:
		if hero.distance_to(_mid(id)) < LIVE:
			_set_up(id)
			return


func _mid(id: String) -> Vector2:
	return Vector2(data.towns[id][0], data.towns[id][1])


func _clear() -> void:
	for p: Person in people:
		_give_back(p)
		p.lag = 0.0
	ents = []
	_solid.clear()
	lamps.clear()
	stalls.clear()
	cat = null
	town = ""
	if _root != null:
		_root.queue_free()
		_root = null
	for key: String in Kit.spots()._meshes.keys():
		if key.begins_with("reg_hr_"):
			Kit.spots()._meshes.erase(key)


func _set_up(id: String) -> void:
	town = id
	_root = Node3D.new()
	ow.add_child(_root)
	for p: Person in people:
		if p.d.town == id:
			ents.append(p.ent)
	for b: Array in data.benches:
		if b[3] == id:
			var n := _piece("hr_bench", Vector2(b[0], b[1]), b[2])
			_solid.append(Solids.box(b[0], b[1], deg_to_rad(b[2]), 2.3, 0.7, -INF, n.position.y + 0.5, 0.0))
			ents.append({"id": "hour_bench_" + id, "type": "spot", "verb": "SIT", "pos": n.position, "label": "A bench, and time to spare", "height": 1.2, "node": n, "use": sit})
	if id != "ballusbag":
		return
	var f: Array = data.fox
	_solid.append(Solids.box(f[0], f[1], deg_to_rad(f[2]), 1.1, 1.3, -INF, _piece("fox", Vector2(f[0], f[1]), f[2]).position.y + 2.0, 0.0))
	for l: Array in data.lamps:
		var at := Vector3(l[0], Land.walk_height(l[0], l[1]), l[1])
		_solid.append(Solids.box(l[0], l[1], 0.0, 0.5, 0.5, -INF, at.y + 2.6, 0.0))
		lamps.append({"lit": false, "at": at})
	# All the lamps are drawn at one go, and so is what they give: eleven apart cost the town some 65 draws.
	var posts := _many(_mesh("hr_lamp"))
	posts.material_overlay = Kit.tree_hull(posts.multimesh.mesh)
	for i in lamps.size():
		posts.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i].at))
	_glow()
	var tables := _many(_mesh("town_stall"), data.stalls.size())
	tables.material_overlay = Kit.tree_hull(tables.multimesh.mesh)
	tables.visibility_range_end = 88.0
	for who: String in data.stalls:
		var s: Array = data.stalls[who]
		_solid.append(Solids.box(s[0], s[1], deg_to_rad(s[2]), 2.9, 1.6, -INF, Land.walk_height(s[0], s[1]) + 1.0, 0.0))
		var at := Vector2(s[0], s[1])
		tables.multimesh.set_instance_transform(stalls.size(), Transform3D(Basis(Vector3.UP, deg_to_rad(s[2] - 90.0)), Vector3(at.x, Land.walk_height(at.x, at.y), at.y)))
		stalls[who] = [_piece("hr_shut", at, s[2]), false, _piece("hr_hats", at, s[2]) if who == "derek" else null]
	cat = _piece("hr_cat", Vector2(-1.9, 20.3), 130.0)
	_market(true)


func solids_near(x: float, z: float) -> Array:
	return _solid.filter(func(s: Array) -> bool: return absf(x - s[0]) < s[9] + 2.0 and absf(z - s[1]) < s[9] + 2.0)


func _mesh(key: String) -> Mesh:
	if key.begins_with("town"):
		return Kit.spots().drawn_mesh(key)
	return (load("res://land/regions.gd") as GDScript).call(&"_mesh", "reg_" + key)


func _piece(key: String, at: Vector2, turn: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _mesh(key)
	m.material_overlay = Kit.tree_hull(m.mesh)
	m.position = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
	m.rotation.y = deg_to_rad(turn)
	m.visibility_range_end = 80.0
	if key in ["hr_shut", "hr_hats", "hr_cat"]:  # the stall's own shadow is there already
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(m)
	return m


## One mesh in many places: at every lamp, unless told how many.
func _many(mesh: Mesh, n := lamps.size()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	_root.add_child(m)
	return m


## What a lamp gives when it is lit: the paper alight, and its light on the ground in two flat rings. A dark lamp's are drawn at no size.
func _glow() -> void:
	_glows = []
	if _glass == null:
		_glass = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Color("#FFD27A")}, "hours|lit")
	var box := BoxMesh.new()
	box.size = Vector3(0.38, 0.44, 0.38)
	var b := _many(box)
	b.material_override = _glass
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a light; the lamp round it has its own
	_glows.append([b, 1.98])
	for k: Array in [[3.4, 0.13, 0.035], [1.7, 0.2, 0.05]]:
		var disc := CylinderMesh.new()
		disc.top_radius = k[0]
		disc.bottom_radius = k[0]
		disc.height = 0.01
		disc.radial_segments = 28
		disc.rings = 0
		disc.cap_bottom = false
		var d := _many(disc)
		d.material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color(LAMP, k[1])}, "hours|pool%.1f" % k[0])
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glows.append([d, k[2]])
	for i in lamps.size():
		_light(i)


func _light(i: int) -> void:
	var any := lamps.any(func(l: Dictionary) -> bool: return l.lit)
	for g: Array in _glows:
		(g[0] as MultiMeshInstance3D).visible = any
		(g[0] as MultiMeshInstance3D).multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 if lamps[i].lit else 0.0001)), lamps[i].at + Vector3(0, g[1], 0)))


# ---------------------------------------------------------------- the market, the lamps and the cat

## Whether somebody throws a shadow: only nearer to the hero than `far`. What never threw one is left as it is.
func _shade(who: Node3D, far: float) -> void:
	var near := who.global_position.distance_to(ow.hero_pos) < far
	for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
		if near != (m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) and (not near or m.has_meta("shade")):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_meta("shade", true)


func _market(at_once := false) -> void:
	for i in lamps.size():
		var l: Dictionary = lamps[i]
		var lit := burns(i)
		if lit != l.lit:
			l.lit = lit
			_light(i)
			if not at_once and _heard(l.at, 22.0):
				Sfx.ui("step_wood", -16.0)
	for who: String in stalls:
		var s: Array = stalls[who]
		var now := open(who)
		if now == s[1] and not at_once:
			continue
		s[1] = now
		s[0].visible = not now
		if s[2] != null:
			s[2].visible = now
		if not at_once and _heard(s[0].position, 25.0):
			Sfx.ui("step_grass", -8.0)


## Gravy: a length or two ahead of Little Edna by day, asleep by the hearth when she has gone in.
func _cat(delta: float) -> void:
	var p := person("edna")
	var w := where(p, _clock(p), 0.95)
	var runs: bool = w.row.do == "chase" and fposmod(_clock(p) - w.row.t, 1.0) * DAY > 3.0
	var to: Vector2 = w.at if runs else Vector2(-1.9, 20.3)
	var at := Vector2(cat.position.x, cat.position.z)
	var step := to - at
	var moves := step.length() > 0.05
	if moves:
		at = at.move_toward(to, 6.5 * delta) if step.length() < 30.0 else to
		cat.rotation.y = lerp_angle(cat.rotation.y, atan2(step.x, step.y), minf(delta * 10.0, 1.0))
	cat.position = Vector3(at.x, Land.walk_height(at.x, at.y) + (absf(sin(_t * 11.0)) * 0.16 if moves else 0.0 if runs else -0.17), at.y)
	cat.rotation.x = sin(_t * 11.0) * 0.16 if moves else 0.0


# ---------------------------------------------------------------- the people

func _live(p: Person, hero: Vector2, delta: float) -> void:
	p.lag = move_toward(p.lag, 0.0, delta * 0.35)
	p.now = where(p, _clock(p))
	var d: float = hero.distance_to(p.now.at)
	if p.now["in"] or d > LOSE:
		_give_back(p)
		return
	if p.node == null:
		if d > SEE or _make > 0.0 or figures() >= MOST or not _dress(p):
			return
		_make = 0.25
	var at: Vector2 = p.now.at
	# Room for the hero: a step to the side, and if that is not enough, they wait.
	var off := at + p.aside - hero
	var want := Vector2.ZERO
	if off.length() < STEP_ASIDE and ow.duel == null:
		var side: Vector2 = (p.now.dir as Vector2).orthogonal() if p.now.dir != Vector2.ZERO else off.normalized()
		want = side * (1.0 if side.dot(off) >= 0.0 else -1.0) * 0.9
		if not _room(at + want):
			want = -want if _room(at - want) else Vector2.ZERO
		if off.length() < 0.85 and p.now.dir != Vector2.ZERO and p.lag < 15.0 and (p.now.dir as Vector2).dot(hero - at) > 0.0:
			p.lag += delta * 1.35
	p.aside = p.aside.lerp(want, minf(delta * 5.0, 1.0))
	at += p.aside
	p.node.position = Vector3(at.x, Land.walk_height(at.x, at.y), at.y)
	var walks: bool = p.now.dir != Vector2.ZERO
	var speed := float(p.d.get("speed", SPEED)) * float(p.now.k)
	p.node.set_walk(clampf(speed * 0.27, 0.3, 1.0) if walks else 0.0)
	var yaw := p.node.rotation.y
	if walks:
		yaw = atan2(-p.now.dir.x, -p.now.dir.y)
	elif p.now.stop == p.now.row.p.size() - 1 and not p.now.row.face.is_empty():
		yaw = atan2(at.x - float(p.now.row.face[0]), at.y - float(p.now.row.face[1]))
	if not walks and off.length() < 2.6 and p.now.row.do != "rant":
		yaw = atan2(off.x, off.y)  # somebody has come up to them
	p.node.rotation.y = lerp_angle(p.node.rotation.y, yaw, minf(delta * 6.0, 1.0))
	_do(p, walks)
	_hold(p)
	var clear := not _givers.any(func(g: Vector2) -> bool: return g.distance_to(at) < REACH)
	# nor does somebody running by
	if clear and walks and speed > 3.0:
		clear = not people.any(func(q: Person) -> bool: return q != p and q.node != null and q.node.position.distance_to(ow.hero_pos) < REACH + 1.5)
	p.ent.pos = p.node.position if clear else Vector3(at.x, -999.0, at.y)
	if clear and p.now.row.do == "sell" and not walks:  # over the counter
		p.ent.pos += Vector3(float(p.now.row.face[0]) - at.x, 0, float(p.now.row.face[1]) - at.y).normalized()


func figures() -> int:
	var n := 0
	for p: Person in people:
		n += int(p.node != null)
	return n


func _room(at: Vector2) -> bool:
	return not ow.terrain._blocked(Vector3(at.x, 0, at.y)) and _solid_free(at)


func _solid_free(at: Vector2) -> bool:
	return solids_near(at.x, at.y).all(func(s: Array) -> bool: return Solids.top_at(s, at.x, at.y) == -INF)


func _give_back(p: Person) -> void:
	p.ent.pos = Vector3(0, -999, 0)
	p.ent.node = null
	if p.node != null:
		p.node.queue_free()
		p.node = null
		p.hand = null
		if p.prop != null:
			p.prop.queue_free()
		p.prop = null
		p.aside = Vector2.ZERO
		p.stop = -1


func _heard(at: Vector3, far: float) -> bool:
	return at.distance_to(ow.hero_pos) < far


## Their clothes are somebody else's of the manifest with another hat and other colours (hours.json `looks`): put in the
## figures' own tables the first time they are wanted. False until the manifest has come.
func _dress(p: Person) -> bool:
	var id := "npc_hour_" + str(p.d.id)
	var rig: Dictionary = Content.file("rig")
	var mj: GDScript = load("res://scripts/mj_figure.gd")
	if not rig.figures.has(id):
		var l: Dictionary = data.looks[p.d.id]
		var o: Variant = mj.call(&"_man_outfit", str(l.like))
		if not (o is Dictionary):
			return false
		var drop: Array = l.get("drop", [])
		o.pieces = (o.pieces as Array).filter(func(x: String) -> bool: return x not in drop and not (l.has("hat") and x.begins_with("head_town_")))
		if l.has("hat"):
			o.pieces.append(l.hat)
		o.dyes.merge({"cloth_soot": "33343F", "cloth_bone": "EFE7D2"}, true)
		for c: String in l.cloth:
			o.dyes["cloth_" + c] = l.cloth[c]
		if l.has("weapon"):
			o["weapon"] = l.weapon
			o["offhand"] = ""
		if l.has("scale"):
			o["scale"] = l.scale
		(mj.get(&"_man_outfits") as Dictionary)[id] = JSON.stringify(o).to_utf8_buffer()
		rig = rig.duplicate()
		rig.figures = rig.figures.duplicate()
		rig.figures[id] = {"base": "rogue", "own_head": true, "face": 0.6, "skin": 1, "fire": "none", "head": 0.82, "bulk": 1.0, "tall": 0.98, "hunch": 6.0, "arm": 1.05, "clash": 1.1,
			"parts": [["WalkStaff", "weapon"]] if l.has("weapon") else []}
		Content._files["rig"] = rig
	p.node = FighterVisual.add_foe(_root, id, {"style": "duelist", "scale": 0.96, "body": Color("#" + str(data.looks[p.d.id].cloth.navy)), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false}})
	p.node.position = Vector3(p.now.at.x, Land.walk_height(p.now.at.x, p.now.at.y), p.now.at.y)
	if p.now.dir != Vector2.ZERO:
		p.node.rotation.y = atan2(-p.now.dir.x, -p.now.dir.y)
	p.ent.node = p.node
	p.next = _t + randf_range(1.0, 4.0)
	# Agatha's broom, and the watchman's two blocks of hardwood.
	if p.d.id == "agatha":
		p.prop = _stick(0.05, 0.05, 1.5, "#74644C")
		var twigs := _stick(0.08, 0.34, 0.55, "#B89C5C")
		twigs.reparent(p.prop, false)
		twigs.position.y = -0.85
	elif p.d.id == "norris":
		p.prop = _stick(0.14, 0.14, 0.34, "#B5382C")
	if p.prop != null:
		p.prop.visible = false
	return true


func _stick(top: float, foot: float, high: float, colour: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top / 2.0
	c.bottom_radius = foot / 2.0
	c.height = high
	c.radial_segments = 6
	m.mesh = c
	m.material_override = Kit.mat("hour_" + colour, Color(colour))
	_root.add_child(m)
	return m


## The broom and the clappers stay in the right hand and the right way up.
func _hold(p: Person) -> void:
	if p.prop == null:
		return
	if p.hand == null:
		for s: Skeleton3D in p.node.find_children("*", "Skeleton3D", true, false):
			var b := maxi(s.find_bone("handslot.r"), s.find_bone("hand.r"))
			if b >= 0 and s.is_visible_in_tree():
				p.hand = s
				p.bone = b
	if p.hand == null or not is_instance_valid(p.hand):
		return
	p.prop.visible = true
	var at := (p.hand.global_transform * p.hand.get_bone_global_pose(p.bone)).origin
	var yaw := p.node.rotation.y
	var b := Basis(Vector3.UP, yaw)
	if p.d.id == "agatha":
		var sweeps: bool = p.now.stop >= 0
		b = b * Basis(Vector3.FORWARD, sin(_t * 3.4) * 0.42 if sweeps else 0.1) * Basis(Vector3.RIGHT, 0.36)
		at.y = maxf(at.y, p.node.position.y + 1.08)
	p.prop.global_transform = Transform3D(b, at)


## What they do where they stand, and what they shout.
func _do(p: Person, walks: bool) -> void:
	var job: String = p.now.row.do
	if job == "sweep" and not walks:
		p.node.rotation.y += sin(_t * 3.4) * 0.012
	elif job == "doze" and not walks:
		p.node.rotation.x = -maxf(sin(_t * 0.8), 0.0) * 0.14
	elif p.node.rotation.x != 0.0:
		p.node.rotation.x = 0.0
	var new_stop: bool = p.now.stop != p.stop and p.now.stop >= 0 and p.now.row.stay[p.now.stop] > 0.0
	p.stop = p.now.stop
	if new_stop and job in ["light", "dark"]:
		p.node.play(&"cast", 0, 0.8)
		return
	if new_stop and job == "watch":
		p.node.play(&"taunt")
		if _heard(p.node.position, 32.0):
			Sfx.ui("block", -10.0)
			ow.get_tree().create_timer(0.28).timeout.connect(Sfx.ui.bind("block", -12.0))
		_shout(p, "%s O'CLOCK. %s." % [HOURS[int(fposmod(ow.sky._day * 24.0 + 6.5, 12.0))], TAILS[randi() % TAILS.size()]])
		return
	if _t < p.next and not (new_stop and job == "hush"):
		return
	p.next = _t + randf_range(6.0, 13.0)
	if not SHOUTS.has(job) or (walks and job not in ["chase", "late", "run"]):
		return
	if not walks:
		p.node.play(&"taunt")
	_shout(p, SHOUTS[job][randi() % SHOUTS[job].size()])


func _shout(p: Person, words: String) -> void:
	if ow.shots != null and _heard(p.node.position, 26.0):
		ow.shots._say(p.node.position + Vector3(0, 2.5, 0), words, Color("#EFE7D2"))


func _talk(p: Person) -> void:
	if p.node == null or p.now.is_empty():
		return
	var lines: Array = p.now.row.say
	p.node.rotation.y = atan2(p.node.position.x - ow.hero_pos.x, p.node.position.z - ow.hero_pos.z)
	p.node.set_walk(0.0)
	ow.hud.talk({"name": p.d.name, "lines": [lines[p.said % lines.size()]], "choices": []})
	p.said += 1


# ---------------------------------------------------------------- the bench

## The hours go by until the next dawn or dusk. It gives nothing but the time.
func sit() -> void:
	if _busy:
		return
	_busy = true
	var day: float = ow.sky._day
	var dusk := fposmod(Light.DUSK - day, 1.0)
	var dawn := fposmod(Light.DAWN - day, 1.0)
	var to := "dusk" if (dusk < dawn and dusk > 0.03) or dawn <= 0.03 else "dawn"
	var layer := CanvasLayer.new()
	layer.layer = 60
	ow.add_child(layer)
	var dark := ColorRect.new()
	dark.color = Color("#0D0F1A", 0.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dark)
	var tw := layer.create_tween()
	tw.tween_property(dark, "color:a", 1.0, 0.45)
	tw.tween_callback(pass_to.bind(Light.DUSK if to == "dusk" else Light.DAWN))
	tw.tween_interval(0.35)
	tw.tween_property(dark, "color:a", 0.0, 0.7)
	tw.tween_callback(func() -> void:
		_busy = false
		layer.queue_free()
		Run.captions.append(SAT[to][randi() % 2]))


func pass_to(day: float) -> void:
	ow.sky._day = day
	_last = -1.0
	for p: Person in people:
		p.lag = 0.0
		_give_back(p)


# ---------------------------------------------------------------- the stars

var _rim := 0.0


## Cut-paper stars, out when the night is deep.
func _sky(day: float) -> void:
	var k := smoothstep(0.57, 0.66, day) * (1.0 - smoothstep(0.87, 0.94, day))
	if absf(k - _rim) > 0.02 or k == 0.0 and _rim > 0.0:
		_rim = k
		# The thin ink shadow of a milder land's foes (heal.gd `foe`) is black, and so is the grass by night: the pale one behind it comes out.
		var heal: GDScript = load("res://land/heal.gd")
		Mats.shaded("foeshade", {"ink": heal.SHADE, "edge": heal.SHADE_EDGE, "reach": 0.1}).set_shader_parameter("reach", 0.1 + 0.06 * k)
	if k <= 0.0:
		if _stars != null:
			_stars.queue_free()
			_stars = null
		return
	if _stars == null:
		_stars = _make_stars()
		ow.add_child(_stars)
	(_stars.material_override as StandardMaterial3D).albedo_color.a = k
	if ow.cam != null:
		_stars.position = ow.cam.global_position


func _make_stars() -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:  # four points
		var a := Vector2.from_angle(TAU * i / 4.0)
		var l := Vector2.from_angle(TAU * (i - 0.5) / 4.0) * 0.26
		var r := Vector2.from_angle(TAU * (i + 0.5) / 4.0) * 0.26
		for q: Vector2 in [Vector2.ZERO, l, a, Vector2.ZERO, a, r]:
			st.add_vertex(Vector3(q.x, q.y, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = 150
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var far: float = (ow.cam.far if ow.cam != null else 400.0) * 0.86
	for i in mm.instance_count:
		var up := rng.randf_range(0.2, 0.95)
		var a := rng.randf() * TAU
		var d := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var size := far * (0.011 if i % 11 == 0 else rng.randf_range(0.003, 0.006))
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(d, Vector3.UP).scaled(Vector3.ONE * size), d * far))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16384.0
	m.material_override = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "albedo_color": Color("#FFF6DC"),
		"cull_mode": BaseMaterial3D.CULL_DISABLED, "disable_fog": true, "render_priority": -100})
	return m
