extends RefCounted
## Nance Ord's survey (docs/NANCE.md). Nance drew the land's map without leaving the snug of the Black Bull, and sent a lad
## round with white posts to put wherever she was not sure. At each post the hero reads what her map says is there and
## writes in what really is, or something worse; the map shows it from then on (map_notes.gd, which holds the words and
## the drawings). With every post answered an X turns up on the map: her savings.
##
## What was written is the save's `survey`: post id -> which of its three answers (a number; the browser gives floats back).
## In the east's pack (tools/build.py EAST_FILES); overworld.gd makes one when the land is played and calls `frame`.
## Only posts near the hero are built, all from one mesh. Check: `survey` (survey_bot.gd).

const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const NOTES := "res://scripts/map_notes.gd"  # loaded at the first post read or the first look at the map

## [id, x, z, turn in degrees]. The spots were settled by survey_bot.gd (`--survey-spots`) on the built land: dry, near level
## and clear of everything that stands there.
const POSTS := [
	["teeth", 52, 110, 20], ["light", -58, -64, 200], ["soup", -98, 158, 60], ["dragon", 150, 24, 300], ["house", 132, -192, 150],
	["glass", -62, -158, 80], ["garlic", 10, -58, 10], ["three", 346, 30, 330], ["cow", 384, 128, 40], ["puddle", 262, -86, 260],
	["wall", 458.8, -148.9, 180], ["shrooms", 552, -18, 30], ["fog", 445.5, 239, 90], ["pud", 576.5, 222.4, 220], ["edge", 622, 256, 270]]
const HOARD := Vector2(284, 326)
const PAY := 40
const PAY_HOARD := 1500
const XP := 12
const FAR := 110.0
const WHITE := Color("#EDE8DA")
const SHADE := Color("#A9B4CC")
const RED := Color("#D23A2A")
const BRASS := Color("#D9A441")

var ow: Overworld
var ents: Array = []
var _root: Node3D
var _spot := Vector2.INF
var _made := {}


func _init(world: Overworld) -> void:
	ow = world
	_root = Node3D.new()
	_root.name = "Survey"
	ow.add_child(_root)


## Which answer was written at a post, or -1.
static func answer_of(id: String) -> int:
	return int((Run.data.get("survey", {}) as Dictionary).get(id, -1))


static func count() -> int:
	return (Run.data.get("survey", {}) as Dictionary).size()


static func finished() -> bool:
	return count() >= POSTS.size()


static func dug() -> bool:
	return Run.data.flags.has("nance_hoard")


## Not where the player's camp or homestead stands: it comes back when that is moved.
func _stands(p: Vector2) -> bool:
	if ow.clan != null and ow.clan.home(Vector3(p.x, 0, p.y)):
		return false
	return ow.build == null or (ow.build.solids_near(p.x, p.y) as Array).is_empty()


func frame(_delta: float) -> void:
	_solid()
	var here := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if here.distance_to(_spot) > 12.0:
		_gather(here)


## The posts stand in the way: told to each chunk once, as it comes.
func _solid() -> void:
	for k: Vector2i in ow._chunks:
		var ch: Dictionary = ow._chunks[k]
		if ch.has("survey"):
			continue
		ch.survey = true
		var box := Rect2(ch.origin, Vector2(Land.CHUNK, Land.CHUNK))
		for q: Array in POSTS:
			if box.has_point(Vector2(q[1], q[2])) and _stands(Vector2(q[1], q[2])):
				ch.obstacles.append(Vector3(q[1], q[2], 0.42))


func _gather(here: Vector2) -> void:
	_spot = here
	ents = []
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	for q: Array in POSTS:
		var p := Vector2(q[1], q[2])
		if p.distance_to(here) < FAR and _stands(p):
			var foot := Vector3(p.x, Land.height(p.x, p.y), p.y)
			_put(_mesh("told" if answer_of(q[0]) >= 0 else "post"), foot, q[3])
			ents.append({"id": q[0], "type": "survey", "pos": foot, "label": "Survey post", "height": 2.4})
	if finished() and not dug() and HOARD.distance_to(here) < FAR:
		var at := Vector3(HOARD.x, Land.height(HOARD.x, HOARD.y), HOARD.y)
		_put(_mesh("mound"), at, 20.0)
		ents.append({"id": "hoard", "type": "survey_x", "pos": at, "label": "Suspiciously tidy grass", "height": 1.0})
	ow._collect_ents()


func _put(m: ArrayMesh, at: Vector3, turn: float) -> void:
	var n := Kit._part(_root, m, at - Vector3(0, 0.06, 0), Kit.baked_mat())
	n.rotation.y = deg_to_rad(turn)
	n.scale = Vector3.ONE * 1.3
	if not Look.lean() and Look.cel():
		n.material_overlay = Mats.shaded("celhull", {"width": 0.024, "far_k": 4.0}, "look|hull|survey")


# ---------------------------------------------------------------- at a post

## The prompt was taken (overworld_interact.gd).
func begin(e: Dictionary) -> void:
	if e.type == "survey_x":
		_dig()
		return
	var n: Dictionary = (load(NOTES) as GDScript).NOTES[e.id]
	var was := answer_of(e.id)
	var said := {"name": "Survey post", "lines": [], "choices": []}
	if was < 0:
		if count() == 0:
			said.lines.append("A white stone post with a slip of paper pinned to it. \"If found, please tell me what is here. I have put something down already. N. Ord, mapmaker, the snug, the Black Bull.\"")
		said.lines.append("Her map says: \"%s\"" % n.says)
		said.lines.append("The pen on the string is warm, and the ink is still wet. What do you write?")
		for i in 3:
			said.choices.append([n.write[i], "survey:%s:%d" % [e.id, i]])
	else:
		said.lines.append("Her map said: \"%s\" In your own hand under it: \"%s\"" % [n.says, n.write[was]])
		said.choices = [["Leave it as it is.", "bye"], ["Write something else.", "survey:%s:again" % e.id]]
	ow.hud.talk(said)


## An answer was picked (world_hud_talk.gd). What she writes back.
func answer(action: String) -> Array:
	var part := action.split(":")
	var id := part[1]
	var n: Dictionary = (load(NOTES) as GDScript).NOTES[id]
	if part[2] == "again":
		var offer: Array = []
		for i in 3:
			offer.append([n.write[i], "survey:%s:%d" % [id, i]])
		ow.hud.talk.call_deferred({"name": "Survey post", "lines": ["You cross it out. What do you write?"], "choices": offer})
		return []
	var i := int(part[2])
	var fresh := answer_of(id) < 0
	if not Run.data.has("survey"):
		Run.data["survey"] = {}
	Run.data.survey[id] = i
	Sfx.ui("quest" if fresh else "ui_open")
	_spot = Vector2.INF
	var out: Array = ["The ink sinks in. Far off in a warm snug it comes up on the real map, and then the slip writes back: \"%s\"" % n.back[mini(i, 1)]]
	if fresh:
		Run.data.gold += PAY
		Run.train("agility", XP)
		out.append("A small purse drops out of the paper. %d garlic. %d of %d posts answered." % [PAY, count(), POSTS.size()])
		if finished():
			out.append("\"That is every post. I have never known so much about anywhere. There is an X on your map now. It is the one place I ever walked to myself. Dig.\"")
	print("SURVEY wrote id=%s n=%d of=%d" % [id, i, count()])
	Run.save()
	return out


func _dig() -> void:
	Run.data.flags["nance_hoard"] = true
	Run.data.gold += PAY_HOARD
	_spot = Vector2.INF
	Sfx.ui("quest")
	ow.hud.announce("Nance's savings")
	ow.hud.talk({"name": "A biscuit tin", "lines": [
		"Under the turf, twelve paces from the back door of the Black Bull, is a biscuit tin. It holds %d garlic and a letter." % PAY_HOARD,
		"\"Forty years I have drawn this land and been too frit to look at it. You went. All I did was the colouring in. Have this. I was saving it for a horse.\"",
		"\"P.S. I have put your name on the map. It is spelt right. I asked.\""], "choices": []})
	print("SURVEY dug")
	Run.save()


## On either map: the posts, red until answered (`near`: only within so many metres of the hero).
static func marks(pen: Variant, area: Rect2, to_map: Callable) -> void:
	for q: Array in POSTS:
		var p: Vector2 = to_map.call(q[1], q[2])
		if area.has_point(p):
			post_mark(pen, p, answer_of(q[0]) >= 0)
	if finished() and not dug():
		var x: Vector2 = to_map.call(HOARD.x, HOARD.y)
		if area.has_point(x):
			for turn: float in [PI / 4.0, -PI / 4.0]:
				pen.shape(x, [Vector2(-10, -2.2), Vector2(10, -1.6), Vector2(9, 2.2), Vector2(-9, 1.8)], 1.0, turn, RED)


static func post_mark(pen: Variant, p: Vector2, done: bool) -> void:
	pen.shape(p, [Vector2(-5.5, 7), Vector2(-3.6, -7.5), Vector2(3.6, -7.5), Vector2(5.5, 7)], 1.0, 0.0, Color("#0D0F1A"))
	pen.shape(p, [Vector2(-3.7, 5.4), Vector2(-2.3, -6), Vector2(2.3, -6), Vector2(3.7, 5.4)], 1.0, 0.0, Color("#EFE7D2"))
	if done:
		pen.shape(p, [Vector2(-3.0, -0.4), Vector2(-2.7, -3.4), Vector2(2.7, -3.4), Vector2(3.0, -0.4)], 1.0, 0.0, Color("#3FE0B0"))
	else:
		pen.dot(p + Vector2(0, -1.2), 1.7, RED)


# ---------------------------------------------------------------- its shape

## A white stone, wider at the foot, with a brass plate on top, a red cord and Nance's slip. Answered, it flies a small flag.
static func _post(told: bool) -> Array:
	var parts: Array = []
	var turn := Basis(Vector3.UP, PI / 4.0)
	parts.append([MeshKit.lathe([[0.0, 0.0], [0.6, 0.0], [0.58, 0.16], [0.44, 0.18], [0.44, 0.19]], 4), Transform3D(turn, Vector3.ZERO), SHADE])
	parts.append([MeshKit.lathe([[0.42, 0.16], [0.29, 1.3], [0.25, 1.36], [0.0, 1.38]], 4), Transform3D(turn, Vector3.ZERO), WHITE])
	parts.append([MeshKit.lathe([[0.37, 0.8], [0.385, 0.84], [0.36, 0.9], [0.345, 0.9]], 4), Transform3D(turn, Vector3.ZERO), RED])
	parts.append([MeshKit.lathe([[0.0, 1.37], [0.13, 1.37], [0.13, 1.43], [0.0, 1.44]], 8), Transform3D.IDENTITY, BRASS])
	parts.append([MeshKit.lathe([[0.0, 0.0], [0.17, 0.0], [0.17, 0.02], [0.0, 0.02]], 4), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.09) * Basis(Vector3.UP, PI / 4.0 + 0.12), Vector3(0.0, 1.08, 0.235)), Color("#F6E7B8")])
	if told:
		parts.append([MeshKit.tube(PackedVector3Array([Vector3(0.0, 1.4, 0), Vector3(0.02, 1.9, 0), Vector3(0.0, 2.35, 0)]), PackedFloat32Array([0.025, 0.02, 0.015]), 5), Transform3D.IDENTITY, Color("#7A5238")])
		parts.append([MeshKit.lathe([[0.0, 0.0], [0.17, 0.06], [0.13, 0.36], [0.0, 0.56]], 4, 1.0, 0.1), Transform3D(Basis(Vector3.BACK, -PI * 0.5 - 0.12), Vector3(0.02, 2.17, 0)), Color("#2FA98A")])
	return parts


static func _mound() -> Array:
	var parts: Array = [[MeshKit.lathe([[0.95, 0.0], [0.8, 0.16], [0.4, 0.26], [0.0, 0.3]], 9), Transform3D.IDENTITY, Color("#7D9A4E")]]
	for i in 2:
		parts.append([MeshKit.tube(PackedVector3Array([Vector3(-0.5, 0.3, 0), Vector3(0, 0.36, 0), Vector3(0.5, 0.3, 0)]), PackedFloat32Array([0.05, 0.06, 0.05]), 5), Transform3D(Basis(Vector3.UP, PI / 4.0 + PI * 0.5 * i), Vector3.ZERO), RED])
	return parts


## One mesh out of the parts of "post", "told" or "mound", kept.
func _mesh(which: String) -> ArrayMesh:
	if not _made.has(which):
		var keep := MeshKit.keep_arrays
		var had := MeshKit._cache.duplicate()
		MeshKit.keep_arrays = true
		_made[which] = MeshKit.merge([_mound() if which == "mound" else _post(which == "told")], true)
		MeshKit.keep_arrays = keep
		for k in MeshKit._cache.keys():  # its pieces are of no use to anyone else
			if not had.has(k):
				MeshKit._arrays.erase(MeshKit._cache[k])
				MeshKit._cache.erase(k)
	return _made[which]
