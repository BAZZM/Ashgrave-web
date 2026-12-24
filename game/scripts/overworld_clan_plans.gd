extends RefCounted

## A clan's own plans (overworld_clan.gd's `plans`): point at something built and its whole joined-up structure is kept as
## a plan; stamp a plan on the clan's land and the vault pays for all of it at once; its pieces then go up one at a time
## while a member is there, floors first, then walls, roofs and the rest. What is still to come stands as an outline.
## A plan is {"look": the quarter turn it was seen from, "pieces": [[id, a, b, c], ...]}, its first cell at 0, 0.

const Clan := preload("res://scripts/clan.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Mats := preload("res://scripts/mats.gd")
## Pieces go up in this order, one every EACH milliseconds.
const KINDS := ["cell", "edge", "roof", "prop"]
const EACH := 900

var c: RefCounted  # overworld_clan.gd
var _next := 0
var _outline: MultiMeshInstance3D
var _mat: StandardMaterial3D


func _init(clan: RefCounted) -> void:
	c = clan


func count() -> int:
	return (c.state().get("plans", []) as Array).size() if c.has() else 0


func _b() -> Variant:
	return c.ow.builder()


## ---- Shapes


## The corners of the 4 m grid a piece touches: two pieces that share one are joined.
static func _corners(p: Array, kind: String) -> Array:
	var x := int(p[1])
	var z := int(p[2])
	if kind == "edge":
		return [Vector2i(x, z), Vector2i(x + 1, z) if int(p[3]) == 0 else Vector2i(x, z + 1)]
	if kind == "prop":
		x = floori(x / 4.0)
		z = floori(z / 4.0)
	return [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1), Vector2i(x + 1, z + 1)]


## Every built piece joined to piece i.
func joined(i: int) -> Array:
	var b: Variant = _b()
	var left: Array = (Run.data.builds as Array).duplicate()
	var out: Array = [left.pop_at(i)]
	var at := {}
	var from := 0
	while from < out.size():
		for k in _corners(out[from], b.PIECES[out[from][0]].kind):
			at[k] = true
		from += 1
		for j in range(left.size() - 1, -1, -1):
			if _corners(left[j], b.PIECES[left[j][0]].kind).any(func(k): return at.has(k)):
				out.append(left.pop_at(j))
	return out


## Piece p (of a plan, kind `kind`) after k quarter turns to the right about the plan's first cell.
static func turned(p: Array, kind: String, k: int) -> Array:
	var q: Array = p.duplicate()
	for i in k:
		var x := int(q[1])
		var z := int(q[2])
		match kind:
			"edge":
				q = [q[0], 1 - z, x, 1] if int(q[3]) == 0 else [q[0], -z, x, 0]
			"prop":
				q = [q[0], 4 - z, x, posmod(int(q[3]) - 1, 4)]
			_:
				q = [q[0], -z, x, q[3]]
	return q


## The quarter turn the camera looks along.
func _look() -> int:
	var d: Vector3 = -c.ow.cam.global_basis.z
	return posmod(roundi(atan2(-d.x, -d.z) / (PI * 0.5)), 4)


## Plan i's pieces on the land, its middle at t, turned as the camera has turned since it was kept.
func pieces_at(i: int, t: Vector3) -> Array:
	var b: Variant = _b()
	var pl: Dictionary = c.state().plans[i]
	var k := posmod(int(pl.look) - _look(), 4)
	var out: Array = []
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in pl.pieces:
		var q := turned(p, b.PIECES[p[0]].kind, k)
		out.append(q)
		lo = lo.min(b.centre(q))
		hi = hi.max(b.centre(q))
	var by := ((Vector2(t.x, t.z) - (lo + hi) * 0.5) / 4.0).round()
	for q in out:
		var step := 4 if b.PIECES[q[0]].kind == "prop" else 1
		q[1] += int(by.x) * step
		q[2] += int(by.y) * step
	return out


func bill(pieces: Array) -> Dictionary:
	var cost := {}
	for p in pieces:
		var one: Dictionary = _b().PIECES[p[0]].cost
		for id in one:
			cost[id] = int(cost.get(id, 0)) + int(one[id])
	return cost


## ---- Keeping and stamping


## Keep what built piece i is part of as a plan. Returns "" or why not.
func keep(i: int) -> String:
	if not c.has():
		return "Only a clan keeps plans: found one with C"
	if i < 0 or i >= (Run.data.builds as Array).size():
		return "Point at something you built to keep its plan"
	var b: Variant = _b()
	var all := joined(i)
	var first := Vector2i(1 << 20, 1 << 20)
	for p in all:
		for k in _corners(p, b.PIECES[p[0]].kind):
			first = first.min(k)
	var out: Array = []
	for kind in KINDS:
		for p in all:
			if b.PIECES[p[0]].kind == kind:
				var step := 4 if kind == "prop" else 1
				out.append([p[0], int(p[1]) - first.x * step, int(p[2]) - first.y * step, int(p[3])])
	var no := Clan.act(Run.data.clan, {"do": "plan", "by": c.me(), "look": _look(), "pieces": out}, c.now())
	if no == "":
		Run.save()
		Run.captions.append("Kept as plan %d: %d pieces. It is on the wheel, under BUILD." % [count(), out.size()])
	return no


func forget(i: int) -> String:
	var no := Clan.act(Run.data.clan, {"do": "forget", "by": c.me(), "i": i}, c.now())
	_b().choose(_b().pick, false)
	Run.save()
	return no


## Why these pieces may not be stamped here, or "".
func why_not(pieces: Array) -> String:
	var b: Variant = _b()
	if (Run.data.builds as Array).size() + site().size() + pieces.size() > b.MAX_PIECES:
		return "No more room: %d pieces at most" % b.MAX_PIECES
	var taken := {}
	for p in site():
		taken[b.slot(p)] = true
	for p in pieces:
		var at: Vector2 = b.centre(p)
		if not Clan.holds(c.state(), at.x, at.y):
			return "A plan goes up on the clan's own land"
		var no: String = "Something is built there" if taken.has(b.slot(p)) else b.why_not(p, true)
		if no == "":
			no = b.in_way(p)
		if no == "" and p[0] == "watch":
			no = Clan.may_watch(c.state(), site() + pieces.slice(0, pieces.find(p)) + Run.data.builds, p[1], p[2])
		if no != "":
			return no
	return c.said(Clan.act(c.state().duplicate(true), _order(pieces), c.now()))


## The order carries the price: a server would work it out for itself.
func _order(pieces: Array) -> Dictionary:
	return {"do": "stamp", "by": c.me(), "pieces": pieces, "cost": bill(pieces)}


func stamp(pieces: Array) -> String:
	var no := why_not(pieces)
	if no != "":
		return no
	no = Clan.act(Run.data.clan, _order(pieces), c.now())
	if no == "":
		_next = Time.get_ticks_msec() + EACH
		Run.save()
		draw()
	return no


## ---- Going up


func site() -> Array:
	return c.state().get("site", [])


## Give up what has not gone up yet: its goods go back in the vault.
func call_off() -> String:
	var no := Clan.act(Run.data.clan, {"do": "drop", "by": c.me(), "pieces": site().duplicate(), "cost": bill(site())}, c.now())
	Run.save()
	draw()
	return no


func tick() -> void:
	if site().is_empty() or Time.get_ticks_msec() < _next:
		return
	_next = Time.get_ticks_msec() + EACH
	if c.ow.raid != null and c.ow.raid.online:
		return  # the server puts it up, for everyone
	if Clan.holds(c.state(), c.ow.hero_pos.x, c.ow.hero_pos.z, 12.0):
		raise_next()


## Put up the next piece that can go up. One that no longer may (something else went there) is given up, its price back.
func raise_next() -> void:
	var b: Variant = _b()
	var edges := false
	for p in site().duplicate():
		var roof: bool = b.PIECES[p[0]].kind == "roof"
		if roof and edges:
			continue  # it waits for its walls
		var no: String = b.why_not(p, true)
		if no == "" and roof and b._walls_round(p[1], p[2]) < 2:
			no = "A roof needs two walls under it"
		if no == b.STEP_BACK:
			edges = edges or b.PIECES[p[0]].kind == "edge"
			continue
		Clan.act(Run.data.clan, {"do": "drop", "by": c.me(), "pieces": [p], "cost": {} if no == "" else bill([p])}, c.now())
		if no == "":
			(Run.data.builds as Array).append(p)
			Sfx.ui("ui_click")
			b._changed()
			c.ow.mover.settle_position("wall")
			draw()
			return
	draw()
	Run.save()


## The outline of what is still to go up.
func draw() -> void:
	if _outline != null:
		_outline.queue_free()
		_outline = null
	if not c.has() or site().is_empty():
		return
	var xfs: Array = []
	for p in site():
		for bx in _b().boxes(p):
			xfs.append(bx[1])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.mesh("block")
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	if _mat == null:
		_mat = Mats.fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA})
		_mat.albedo_color = Color(0.25, 0.88, 0.69, 0.22)  # after it is made: the cel look would grey it
	_outline = MultiMeshInstance3D.new()
	_outline.multimesh = mm
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.material_override = _mat
	c.ow.add_child(_outline)
