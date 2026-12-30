extends Node3D

## What happens on Howarth Edge as the hero walks (docs/HOWARTH.md): the stone lanterns (Land.LAMPS) take light when the
## hero comes up to them and keep it (the save's `edge_lamps`), and Cath, the ghost of Top Withens, is walked home from
## lantern to lantern to the parsonage window (quest step `escort`). Put in the land once by overworld_edge.gd; in the
## east's pack with it. The mist itself is look.gd's (it asks Land.edge_lit), and the hounds' fear of the light is
## overworld_interact.gd's.

const Kit := preload("res://scripts/overworld_kit.gd")

const LIGHT_AT := 2.4      # how near a lantern the hero comes to light it
const FOLLOW := 2.6        # how far behind the hero Cath keeps
const SPEED := 9.2         # her pace: a run keeps her, a sprint leaves her behind
const LOST_FAR := 15.0     # further from the hero than this, she is lost
const DARK_S := 2.5        # seconds in the mist before she is lost
const WINDOW_AT := 4.0

var ow: Node3D
var _flames: Array = []
var _tick := 0.0
var _cath: Node3D
var _state := ""           # "", "wait" (at her post), "with" (following), "home" (at the window)
var _post := Vector3.ZERO  # where she waits: Top Withens, or the last light she stood in
var _dark := 0.0
var _told := 0.0


func _ready() -> void:
	var mat: Material = Kit.mat("edge_flame", Color("#FFB347"), 0.9, 2.5)
	var fire: Mesh
	if Run.Quality.land() and ResourceLoader.exists("res://land/way_parts.gd"):
		fire = load("res://land/way_parts.gd").mesh("lamp_fire")  # rounded, to sit in the modelled lantern
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.44, 0.4, 0.44)
		fire = box
	for l: Vector2 in Land.LAMPS:
		var m := MeshInstance3D.new()
		m.mesh = fire
		m.material_override = mat
		m.position = Vector3(l.x, Land.height(l.x, l.y) + 1.67, l.y)
		m.visible = false
		add_child(m)
		_flames.append(m)
	_show()


static func lit() -> Array:
	return Run.data.get("edge_lamps", [])


func _show() -> void:
	var on := lit()
	for i in _flames.size():
		(_flames[i] as MeshInstance3D).visible = on.has(i) or on.has(float(i))


func _process(delta: float) -> void:
	if ow == null or ow.hero_pos.z < Land.Z_MAX - 20.0:
		return
	var hp := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	var on := lit()
	for i in Land.LAMPS.size():
		if hp.distance_to(Land.LAMPS[i]) < LIGHT_AT and not (on.has(i) or on.has(float(i))):
			var now: Array = on.duplicate()
			now.append(i)
			Run.data["edge_lamps"] = now
			Quests.rev += 1  # the tracker counts them
			Run.save()
			Sfx.ui("spell_ward")
			Run.captions.append("The lantern takes. The mist draws back. (%d of %d)" % [now.size(), Land.LAMPS.size()])
			_show()
			Quests.step_event("lamps", now.size())
			print("EDGE lamp %d lit=%d" % [i, now.size()])
	_tick += delta
	if _tick > 2.0:
		_tick = 0.0
		Quests.step_event("lamps", lit().size())  # lanterns lit before the quest was taken count as soon as it is
		_show()
	_walk(delta, hp)


## Whether the quest stands at the step where Cath is walked home.
static func _escorting() -> bool:
	return Quests.active("edge_ghost") and String(Quests.step("edge_ghost").get("do", "")) == "escort"


func _walk(delta: float, hp: Vector2) -> void:
	if not _escorting():
		if _cath != null and _state != "home":
			_cath.queue_free()
			_cath = null
			_state = ""
		if _state == "home" and not Quests.active("edge_ghost") and _cath != null:
			_cath.queue_free()  # let in, or left at the glass: either way she is gone from the window
			_cath = null
			_state = ""
		return
	if _cath == null:
		_post = Vector3(Land.WITHENS.x, Land.WITHENS_Y, Land.WITHENS.y)
		_cath = FighterVisual.add_foe(self, "npc_cath", ow.places.Look.npc(ow.places.NPC_LOOKS["cath"], "cath"))
		_cath.position = _post
		_state = "wait"
		print("EDGE cath waits at=%.1f,%.1f" % [_post.x, _post.z])
	var cp := Vector2(_cath.position.x, _cath.position.z)
	var d := cp.distance_to(hp)
	_told = maxf(0.0, _told - delta)
	if _state == "wait":
		(_cath as FighterVisual).set_walk(0.0)
		_face(hp - cp, delta)
		if d < 3.2:
			_state = "with"
			_dark = 0.0
			Run.captions.append("Cath: \"It's so cold. Keep to the light and I'll keep to thee.\"")
			print("EDGE cath with")
		return
	if _state != "with":
		return
	# Following: she walks to a spot behind the hero and stops there.
	var walking := 0.0
	if d > FOLLOW:
		var step := (hp - cp).normalized() * minf(SPEED * delta, d - FOLLOW)
		cp += step
		_cath.position = Vector3(cp.x, Land.walk_height(cp.x, cp.y), cp.y)
		walking = 1.0
		_face(step, delta)
	(_cath as FighterVisual).set_walk(walking)
	if Land.edge_lit(cp, lit()):
		if Land.edge_lit(hp, lit()):
			_post = _cath.position
	var dark := not Land.edge_lit(hp, lit())
	_dark = _dark + delta if dark else 0.0
	if dark and _told <= 0.0 and _dark > 0.6:
		_told = 6.0
		Run.captions.append("Cath falters. Back to the light!")
	if _dark > DARK_S or d > LOST_FAR:
		_state = "wait"
		_cath.position = _post
		_dark = 0.0
		Sfx.ui("spell_hush")
		Run.captions.append("The mist takes Cath. She waits where the light last held her.")
		print("EDGE cath lost back=%.1f,%.1f" % [_post.x, _post.z])
		return
	var win: Vector2 = _window()
	if hp.distance_to(win) < WINDOW_AT and cp.distance_to(win) < WINDOW_AT + FOLLOW + 1.5:
		_state = "home"
		_cath.position = Vector3(win.x - 1.2, Land.walk_height(win.x - 1.2, win.y), win.y)
		_cath.rotation.y = atan2(1.0, 0.0)
		(_cath as FighterVisual).set_walk(0.0)
		print("EDGE cath home")
		Quests.step_event("escort", "window")


func _face(way: Vector2, delta: float) -> void:
	if way.length() > 0.01:
		_cath.rotation.y = lerp_angle(_cath.rotation.y, atan2(-way.x, -way.y), clampf(delta * 8.0, 0.0, 1.0))


static func _window() -> Vector2:
	for pl in Land.PLACES:
		if String(pl.id) == "window":
			return pl.pos
	return Land.LAMP_HOME
