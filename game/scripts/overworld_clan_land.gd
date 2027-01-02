extends RefCounted

## More land than the home square (overworld_clan.gd's `land`): choosing a square beside the clan's, taking one back from the
## band that seized it, power growing while the hero plays, and the marked edges of all of it on the ground and the map.
## The rules are clan.gd's. The bands (Run.data.rival, and the second one feud.gd brings, rival2) only exists once raiders have come for this clan (raid.gd). In the shared
## war there are many other clans, and war_online.gd gives them.

const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const STEP := 5.0  # metres between posts

var c: RefCounted  # overworld_clan.gd
## The other clans of the shared war as clan.gd states, or null where the band is the only one.
var others: Variant = null
var _rest := 0.0
var _at := 0
var _marks: Array = []
var _on := ""


func _init(clan: RefCounted) -> void:
	c = clan


func rival() -> Dictionary:
	return Run.data.rival


func rivals() -> Array:
	return others if others != null else [rival(), Run.data.get("rival2", {})].filter(func(s: Dictionary) -> bool: return not s.is_empty())


## The other clan that holds square q, or {}.
func holder(q: Array) -> Dictionary:
	for s: Dictionary in rivals():
		if q in s.get("claims", []):
			return s
	return {}


## The others' camps for the builder, where they have one, and their wards.
func camps() -> Array:
	var out: Array = []
	c.ow.wards = []
	for s: Dictionary in rivals():
		if not s.get("band", false):
			out.append({"pieces": Clan.camp(s) + s.get("built", []), "cord": Clan.CORDS[s.cord], "mask": s.mask, "state": s})
			c.ow.wards.append(s)
	return out


## Whose square this is: "ours", "rival" or "".
func owner(q: Array) -> String:
	return "ours" if c.has() and q in c.state().claims else "rival" if not holder(q).is_empty() else ""


## ---- Once a frame


func tick() -> void:
	var t := Time.get_ticks_msec()
	if t < _at:
		return
	var secs := minf((t - _at + 500) / 1000.0, 1.0)
	_at = t + 500
	var raid: Variant = c.ow.raid
	if raid == null or not raid.on():
		rest(secs)
	var who := owner(Clan.square_at(c.ow.hero_pos.x, c.ow.hero_pos.z))
	if who != _on:
		_on = who
		if who == "rival":
			var s := holder(Clan.square_at(c.ow.hero_pos.x, c.ow.hero_pos.z))
			Run.captions.append("%s holds this land.%s" % [s.name, " They are short of power: take it from the clan's page (C)." if c.has() and Clan.exposed(s) else ""])


## Power grows back with play, not with the clock on the wall.
func rest(secs: float) -> void:
	_rest += secs
	var n := floori(_rest / float(Clan.POWER.every))
	if n < 1:
		return
	_rest -= n * float(Clan.POWER.every)
	for s in [[c.state(), c.me()], [rival(), "band"], [Run.data.get("rival2", {}), "band"]]:
		if not s[0].is_empty():
			Clan.act(s[0], {"do": "rest", "by": s[1], "n": n * int(Clan.POWER.rest)}, 0)


## ---- Choosing


## Why the clan can hold no more land whatever the square, or "": asked before the hero is sent out to look for some.
func full() -> String:
	for q: Array in around():
		return Clan.may_grow(c.state(), q)
	return ""


## The squares beside the clan's that are not its own.
func around() -> Array:
	var out: Array = []
	for q: Array in c.state().claims:
		for d in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var by := [q[0] + d[0], q[1] + d[1]]
			if not by in c.state().claims and not by in out:
				out.append(by)
	return out


func start() -> void:
	c.start("", "", "", true)


## "" when the clan may take square q, free or the band's, else why not.
func why_not(q: Array) -> String:
	if owner(q) == "rival":
		return Clan.overclaim(c.state(), holder(q), q, 0, true)
	var no := Clan.may_grow(c.state(), q)
	return no if no != "" else ground(q)


## Open land asks less of the ground than a camp does: roads may cross it, and it may be steep.
func ground(q: Array) -> String:
	var a := Vector2(q[0], q[1]) * Clan.SQUARE
	for i in 5:
		for j in 5:
			var o := a + Vector2(i, j) * 5.0
			if not Land.in_bounds(o.x, o.y):
				return "Off the land"
			if o.distance_to(Land.VILLAGE) < Land.WALL_R + 6.0:
				return "Ballusbag's land is not yours to claim"
			if o.distance_to(Land.TOWER) < 40.0:
				return "Too near the Ashgrave"
	if Land.is_water(a.x + 10.0, a.y + 10.0):
		return "Not on water"
	var box := Rect2(a, Vector2.ONE * Clan.SQUARE)
	for pl in Land.PLACES:
		if box.grow(float(pl.r) + 3.0).has_point(pl.pos):
			return "Too near %s" % pl.label
	return ""


func prompt() -> String:
	if owner(c.square) == "ours":
		return ""
	return "BLOCKED" if c.why != "" else "TAKE BACK" if owner(c.square) == "rival" else "CLAIM"


func status() -> String:
	if owner(c.square) == "ours":
		return "No land beside yours can be claimed" if c.beside.is_empty() else "Walk into a square marked in green"
	if c.why != "":
		return c.why
	return "%s cannot hold this land: take it" % holder(c.square).name if owner(c.square) == "rival" else "This land is free: %d of %s power would hold it" % [c.state().claims.size() + 1, Clan.said_power(Clan.power(c.state()))]


## Take the square the hero is in. Returns "" or why not.
func take() -> String:
	var q: Array = Clan.square_at(c.ow.hero_pos.x, c.ow.hero_pos.z)
	var back := owner(q) == "rival"
	var no := why_not(q)
	if no == "":
		no = Clan.overclaim(c.state(), holder(q), q, c.now()) if back else c.ask({"do": "claim", "by": c.me(), "square": q, "taken": rivals().reduce(func(all: Array, s: Dictionary) -> Array: return all + s.claims, [])})
	if no != "":
		Run.captions.append(no + ".")
		Sfx.ui("ui_close")
		return no
	c._key = []
	Sfx.ui("craft")
	c.ow.hud.announce("LAND TAKEN BACK" if back else "LAND CLAIMED")
	Run.captions.append("%d squares, and power for %d." % [c.state().claims.size(), Clan.power(c.state()) / int(Clan.POWER.square)])
	draw()
	Run.save()
	return ""


## Let the square the hero is in go. Returns "" or why not.
func let_go() -> String:
	var no: String = c.ask({"do": "unclaim", "by": c.me(), "square": Clan.square_at(c.ow.hero_pos.x, c.ow.hero_pos.z)})
	if no == "":
		c._show()
		Run.save()
	return no


## ---- Drawing


## Posts along the outer edge of these squares, as [post, flag] boxes: none between two of them, nor round the home square,
## which has its walls.
func posts(squares: Array, home: Array = []) -> Array:
	var out := [[], []]
	var seen := {}
	for q: Array in squares:
		if q == home:
			continue
		for d in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var by := [q[0] + d[0], q[1] + d[1]]
			if by in squares:
				continue
			var a := Vector2(q[0] + (1 if d[0] > 0 else 0), q[1] + (1 if d[1] > 0 else 0)) * Clan.SQUARE
			var along := Vector2(0, 1) if d[0] != 0 else Vector2(1, 0)
			for i in int(Clan.SQUARE / STEP) + 1:
				var p := a + along * STEP * i
				if seen.has(p) or Land.is_water(p.x, p.y):
					continue
				seen[p] = true
				var tall := 2.4 if i % 4 == 0 else 1.1
				var y: float = c.ow.walk_y(p.x, p.y)
				out[0].append(Transform3D(Basis.from_scale(Vector3(0.14, tall, 0.14)), Vector3(p.x, y + tall * 0.5, p.y)))
				var turn := Basis(Vector3.UP, 0.0 if d[0] == 0 else PI * 0.5)
				if i % 4 == 0:
					out[1].append(Transform3D(turn * Basis.from_scale(Vector3(0.62, 0.8, 0.05)), Vector3(p.x, y + tall - 0.45, p.y) + turn * Vector3(0.36, 0, 0)))
				else:
					out[1].append(Transform3D(turn * Basis.from_scale(Vector3(0.2, 0.22, 0.2)), Vector3(p.x, y + tall - 0.16, p.y)))
	return out


## The edges of the clan's outer land and of the band's, each in its cord's colour.
func draw() -> void:
	for n in _marks:
		n.queue_free()
	_marks = []
	if Kit.dressed() and ResourceLoader.exists("res://land/clan_camp.gd"):
		_marks.append(load("res://land/clan_camp.gd").new())  # the same and the camp's dressing, on the desktop tier
		c.ow.add_child(_marks[0])
		_marks[0].show_all(self)
		return
	for s in [c.state()] + rivals():
		if s.is_empty():
			continue
		var xf := posts(s.claims, [] if s.get("band", false) or s.claims.is_empty() else s.claims[0])
		_marks.append(_many(xf[0], Kit.mat("clan_post", Color("#4A3B2C"))))
		_marks.append(_many(xf[1], Kit.mat("clan_flag_" + s.cord, Clan.CORDS[s.cord])))
	_marks = _marks.filter(func(n): return n != null)


func _many(xfs: Array, mat: Material) -> MultiMeshInstance3D:
	if xfs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.mesh("block")
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.ow.add_child(n)
	return n


## The squares on the map, in their cords' colours; the band's name on its first one.
func draw_mark(h: WorldHud, at: Callable) -> void:
	for s in [c.state()] + rivals():
		var theirs: bool = not is_same(s, c.state())
		for q in s.get("claims", []):
			if theirs and not s.get("band", false) and q == s.claims[0] and not s.get("seen", false):
				continue  # nobody has found it yet
			var p0: Vector2 = at.call(q[0] * Clan.SQUARE, q[1] * Clan.SQUARE)
			var p1: Vector2 = at.call((q[0] + 1) * Clan.SQUARE, (q[1] + 1) * Clan.SQUARE)
			var r := Rect2(p0, p1 - p0).abs()
			h.draw_rect(r, Color(Clan.CORDS[s.cord], 0.55))
			h.draw_rect(r, Color("#0D0F1A"), false, 1.5)
			if theirs and q == s.claims[0]:
				h._text(s.name, r.get_center() + Vector2(0, r.size.y * 0.5 + 16.0), 14, Color("#EFE7D2"))
