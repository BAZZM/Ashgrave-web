extends RefCounted

## A clan's ward: what stops raiders going over a fort's walls. Someone who is not of the clan cannot cross the outer edge
## of its home square at any height, on foot or in a jump, where the stretch of wall there still stands. A stretch that is down is
## open, and once the clan's banner in the middle of the land is down (the ward post, inside the walls) the whole edge is.
## Going out is always free, and a band (no home yet) has no ward. Rules only, on the clan's plain state (clan.gd: claims, walls, harm, members), so a
## server or a bot raider can ask the same question. The hero asks it for every land in Overworld.wards.

const SQUARE_CELLS := 5
const CELL := 4.0
## How near the line of the wall the ward stops a body: just before the wall itself does.
const REACH := 0.6
const PAPER := Color("#EFE7D2")
const VERMILION := Color("#D23A2A")
const SHOWN := 0.9  # seconds the talismans hang in the air


## The stretch of ward ("x,z,c", as clan.gd names it) that stops `who` going from a to b (x, z), or "" when none does.
static func bars(s: Dictionary, who: String, a: Vector2, b: Vector2) -> String:
	if s.get("claims", []).is_empty() or s.get("band", false) or s.get("members", {}).has(who) or inside(s, a):
		return ""
	var way := Rect2(a, Vector2.ZERO).expand(b).grow(REACH)
	return crossed(standing(s), a, b) if way.intersects(home(s), true) else ""


## The stretches that keep strangers out, as [key, end, other end]. For whoever asks often (a raid's bots): keep the list
## until a wall or the post changes, and ask crossed() with it, for strangers who are not inside() already.
static func standing(s: Dictionary) -> Array:
	var out: Array = []
	if stands(s) and not s.get("band", false):
		for e in _edge(s.claims[0]):
			if not is_open(s, e):
				var p := Vector2(e[0], e[1]) * CELL
				out.append([_key(e), p, p + (Vector2(CELL, 0) if e[2] == 0 else Vector2(0, CELL))])
	return out


## The first stretch of the list in the way from a to b (from outside), or "". Along it or away from it is free.
static func crossed(list: Array, a: Vector2, b: Vector2) -> String:
	for w in list:
		var to := b.distance_to(Geometry2D.get_closest_point_to_segment(b, w[1], w[2]))
		if to < REACH and to < a.distance_to(Geometry2D.get_closest_point_to_segment(a, w[1], w[2])) \
				or Geometry2D.segment_intersects_segment(a, b, w[1], w[2]) != null:
			return w[0]
	return ""


## Whether the ward is up at all: the clan's banner stands. Its health is kept with the other damage (clan.gd, post()).
static func stands(s: Dictionary) -> bool:
	var post: Array = s.get("harm", {}).get("post", [])
	return post.size() < 2 or int(post[1]) > 0


static func inside(s: Dictionary, p: Vector2) -> bool:
	return home(s).has_point(p)


## The square with the walls: the clan's first. Any other land it holds is open ground.
static func home(s: Dictionary) -> Rect2:
	return Rect2(Vector2(s.claims[0][0], s.claims[0][1]) * SQUARE_CELLS * CELL, Vector2.ONE * SQUARE_CELLS * CELL)


## Whether the stretch is down: the clan's own wall, or what a member built in its place.
static func is_open(s: Dictionary, e: Array) -> bool:
	var w: Array = s.get("walls", {}).get(_key(e), [])
	var h: Array = s.get("harm", {}).get("edge|%d|%d|%d" % e, [])
	return (w.size() > 1 and int(w[1]) <= 0) or (h.size() > 1 and int(h[1]) <= 0)


static func _key(e: Array) -> String:
	return "%d,%d,%d" % e


## The stretches round square q, five to a side.
static func _edge(q: Array) -> Array:
	var x := int(q[0]) * SQUARE_CELLS
	var z := int(q[1]) * SQUARE_CELLS
	var out: Array = []
	for i in SQUARE_CELLS:
		out.append_array([[x + i, z, 0], [x + i, z + SQUARE_CELLS, 0], [x, z + i, 1], [x + SQUARE_CELLS, z + i, 1]])
	return out


## The stretch `key` answers a touch at height y: paper talismans with vermilion seals show in the air along it, and fade.
static func answer(ow: Node, key: String, y: float) -> void:
	var at := key.split_floats(",")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = (load("res://scripts/overworld_kit.gd") as GDScript).mesh("block")
	mm.instance_count = 30
	for i in 15:
		var along := 0.4 + 0.8 * (i % 5)
		var x := at[0] * CELL + (along if at[2] == 0.0 else 0.0)
		var z := at[1] * CELL + (along if at[2] == 1.0 else 0.0)
		var turn := Basis(Vector3.UP, PI * 0.5 * at[2])
		var o := Vector3(x, y + 0.3 + 1.15 * floorf(i / 5.0) + 0.2 * (i % 2), z)
		mm.set_instance_transform(i * 2, Transform3D(turn * Basis.from_scale(Vector3(0.34, 0.8, 0.03)), o))
		mm.set_instance_color(i * 2, PAPER)
		mm.set_instance_transform(i * 2 + 1, Transform3D(turn * Basis.from_scale(Vector3(0.16, 0.42, 0.05)), o))
		mm.set_instance_color(i * 2 + 1, VERMILION)
	var mat: StandardMaterial3D = (load("res://scripts/mats.gd") as GDScript).fresh({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "vertex_color_use_as_albedo": true})
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ow.add_child(n)
	var tw := n.create_tween()
	tw.tween_interval(SHOWN * 0.4)
	tw.tween_property(mat, "albedo_color:a", 0.0, SHOWN * 0.6)
	tw.tween_callback(n.queue_free)
