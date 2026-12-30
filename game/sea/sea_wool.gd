extends Node3D

## The Dropped Stitch and Doreen (docs/NINJA_CRUISER.md, "Eight Sleeves"): a wool barge north-west of the Midnight, reached on
## Derek, and the kraken under it, who is shy, cold, and has been knitting herself a jumper for a very long time. In her quest she
## moves her needles in an order and the hero moves the wool in the same one, by running to the right colour: four rows, two
## sleeves each. Afterwards she sits up in her jumper, and the Midnight's dragon has a hat. The barge is ground (land.gd `deck`).

const Parts := preload("res://sea/sea_kit.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Solids := preload("res://scripts/solids.gd")
const Tide := preload("res://sea/sea_tide.gd")
const MID := Vector2(655, 165)
const TOP := 1.3
const DYES := ["#D23A2A", "#E8B23A", "#3FA58A", "#EFE7D2"]
const NAMES := ["Red wool", "Yellow wool", "Green wool", "White wool"]
const X := [-6.2, -2.1, 2.1, 6.2]    # her four working arms and the wool before each, along the barge's north side
const EDGE := -4.7
const ROWS := [3, 4, 4, 5]           # stitches in each row
const BACK_ARMS := [[Vector2(-9.6, -13.0), 0.7], [Vector2(9.6, -13.0), -0.7], [Vector2(-5.6, -20.0), 0.35], [Vector2(5.6, -20.0), -0.35]]
const ROW_DONE := ["A row! Two sleeves. She holds them up to the moon and squeaks. It rattles the shed.", "Four sleeves. Wyn has stopped pretending not to watch.", "Six. She is humming. The barge is humming. Your teeth are humming."]
const DROPPED := ["Dropped stitch. \"Oh, that's all right, love. I drop them all the time. Again?\"", "She unpicks it with great tact. Watch her once more.", "\"That was nearly a sock,\" says Doreen, kindly."]

var sea: Node3D
var solids: Array = []
var pattern: Array = []
var row := 0
var told := 0                # how many of the row the hero has done
var fails := 0
var state := ""              # "", "show", "copy"
var _head: Node3D
var _arms: Array = []
var _coat: Array = []
var _balls: Array = []
var _ents: Array = []
var _her: Dictionary = {}
var _thread: Node3D
var _cosy: Node3D
var _t := 0.0
var _clock := 0.0
var _shown := -1
var _up := -3.2
var _stage := -9
var _badge := ""


func _ready() -> void:
	position = Vector3(MID.x, 0, MID.y)
	Parts.put(self, "barge", Vector3.ZERO, 0.035)
	Parts.put(self, "barge_glow")
	_head = Node3D.new()
	_head.position = Vector3(0, -4, -14.4)
	_head.rotation.y = PI
	add_child(_head)
	Parts.put(_head, "doreen", Vector3.ZERO, 0.05)
	_coat = [Parts.put(_head, "jumper", Vector3.ZERO, 0.04)]
	for i in 8:
		var n := Node3D.new()
		add_child(n)
		var front := i < 4
		var p: Vector2 = Vector2(X[i], -8.0) if front else BACK_ARMS[i - 4][0]
		n.position = Vector3(p.x, -9.0, p.y)
		n.rotation.y = 0.0 if front else float(BACK_ARMS[i - 4][1])
		n.scale = Vector3.ONE * (1.0 if front else 1.25)
		Parts.put(n, "arm", Vector3.ZERO, 0.035)
		var s := Parts.put(n, "sleeve", Vector3.ZERO, 0.03)
		s.material_override = Parts.dyed(DYES[i % 4])
		s.visible = false
		if front:
			var k := Parts.put(n, "needle", Vector3(-0.2, 5.4, 0.9), 0.02)
			k.rotation.z = 0.12 * (1 if i % 2 else -1)
		_arms.append({"n": n, "sleeve": s, "front": front, "y": -9.0, "dip": 0.0})
	for i in 4:
		var b := Parts.put(self, "ball", Vector3(X[i], TOP, EDGE - 0.75), 0.02)
		b.material_override = Parts.dyed(DYES[i])
		_balls.append({"n": b, "hop": 0.0})
		_ents.append({"id": "sea_knit_%d" % i, "type": "spot", "pos": Vector3(MID.x + X[i], TOP, MID.y + EDGE), "label": NAMES[i], "height": 1.5, "verb": "KNIT", "use": knit.bind(i), "node": null})
	for q: Array in [[5.6, 0.0, 0.6, 0], [6.8, 0.0, 0.6, 1], [5.6, 0.0, 1.8, 2], [6.8, 0.0, 1.8, 3], [6.2, 0.82, 1.2, 0]]:  # the stock, stacked like shot
		var b := Parts.put(self, "ball", Vector3(q[0], TOP + q[1], q[2]), 0.02)
		b.material_override = Parts.dyed(DYES[q[3]])
		b.scale = Vector3.ONE * 1.15
	solids = [Solids.box(MID.x - 5.6, MID.y + 2.7, 0.0, 3.8, 4.6, -INF, TOP + 3.4), Solids.box(MID.x + 6.2, MID.y + 1.2, 0.0, 2.5, 2.5, -INF, TOP + 1.9)]
	sea._spot("woolbarge", MID + Vector2(5.9, -1.5), "LOOK", sea._say.bind("The Dropped Stitch. Wool, wholesale. On the line: one pair of tights, eight legs."))
	sea._stand("wyn", MID + Vector2(-2.4, 1.0), -2.4)
	_her = {"id": "doreen", "type": "npc", "pos": Vector3(MID.x, TOP, MID.y + EDGE), "label": "Doreen", "height": 2.6, "node": _head}
	_cosy = Parts.put(sea, "cosy", Vector3(Land.SHIP.x, 7.0 + 0.62, Land.SHIP.y - 61.5 + 0.55), 0.03)
	_cosy.rotation = Vector3(-0.12, 0.3, 0.1)
	_cosy.visible = false
	_turned(sea.stage("sea_knit"))


## The red thread from the ball at the king's feet, over the edge and out across the water to the barge, wandering as it goes.
func _spin() -> void:
	_thread = Node3D.new()
	_thread.top_level = true
	add_child(_thread)
	var pts: Array = [Tide.WOOL + Vector3(0.3, 0.06, 0), Vector3(645.5, 1.24, 256.6), Vector3(646.4, -0.38, 256.0)]
	var to := Vector3(MID.x - 2.0, -0.38, MID.y + 6.3)
	for i in range(1, 60):
		var k := i / 60.0
		var p: Vector3 = (pts[2] as Vector3).lerp(to, k)
		pts.append(p + Vector3(2.6 * sin(k * 19.0) * sin(k * PI) + 0.7 * sin(k * 61.0), 0, 0))
	pts.append(to)
	pts.append(Vector3(to.x, TOP + 0.05, MID.y + 5.9))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var s := (b - a).cross(Vector3.UP if absf((b - a).normalized().y) < 0.9 else Vector3.RIGHT).normalized() * 0.13
		for v: Vector3 in [a - s, a + s, b + s, a - s, b + s, b - s, a - s, b + s, a + s, a - s, b - s, b + s]:
			st.add_vertex(v)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Kit.mat("sea_thread", Color("#E0402C"), 1.0, 0.9)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thread.add_child(m)


func aboard() -> bool:
	return absf(sea.ow.hero_pos.x - MID.x) < 8.5 and absf(sea.ow.hero_pos.z - MID.y) < 6.5


func sleeves() -> int:
	return 8 if _stage >= 2 else row * 2 if _stage == 1 else 0


## The quest came to a new step, or the barge was put here in the middle of one.
func _turned(at: int) -> void:
	_stage = at
	if at > 0:
		Sfx.ui("kraken", -9.0)
	row = 0
	told = 0
	state = ""
	_clock = 0.0
	for e: Dictionary in _ents + [_her]:
		sea.ents.erase(e)
	if at == 1:
		sea.ents.append_array(_ents)
	elif at >= 0:
		sea.ents.append(_her)
	sea._relist()
	_coat[0].visible = at >= 2
	_cosy.visible = at == 99
	_dress()


func _dress() -> void:
	for i in 8:
		_arms[i].sleeve.visible = i < sleeves()
	var want := str(Run.data.flags.get("sea_knit", ""))
	if want != _badge and _stage >= 2 and want in ["herring", "anchor"]:
		_badge = want
		_coat.append(Parts.put(_head, "badge_" + want, Vector3(0, -2.15, -4.32), 0.02))


func tick(dt: float) -> void:
	_t += dt
	var at: int = sea.stage("sea_knit")
	if at != _stage:
		_turned(at)
	if _badge == "" and at >= 2:
		_dress()
	if _thread == null and sea.stage("sea_tide") == 99:
		_spin()
	var here: bool = aboard() and not sea.fly.on
	if at == 1 and here:
		_row_of(dt)
	elif state != "":
		state = ""
		_clock = 0.0
		sea.ow.remove_meta("race_lines")
	_sway(dt)


func _row_of(dt: float) -> void:
	if sea.ow.hud.screen != "":
		return
	_clock += dt
	var beat := 0.78 + 0.14 * mini(fails, 3)
	match state:
		"":
			if _clock > 1.4:
				if pattern.size() != ROWS[row]:
					pattern = []
					for i: int in ROWS[row]:
						var n := randi() % 4
						pattern.append(n if i == 0 or n != pattern[i - 1] else (n + 1 + randi() % 3) % 4)
				state = "show"
				_clock = -0.5
				_shown = -1
				Run.captions.append("Watch her needles." if row > 0 or fails > 0 else "Watch which needles move, and in what order. Then run to the same colours.")
		"show":
			var i := floori(_clock / beat)
			if i > _shown and i < pattern.size():
				_shown = i
				_dip(pattern[i])
			elif i >= pattern.size():
				state = "copy"
				told = 0
				Sfx.ui("tell")
				Run.captions.append("Now you.")
	for e: Dictionary in _ents:
		e.verb = "KNIT" if state == "copy" else "WATCH"
	sea.ow.set_meta("race_lines", ["EIGHT SLEEVES", "Sleeves done: %d of 8" % (row * 2), "Your stitches: %d of %d" % [told, pattern.size()] if state == "copy" else "Watch her needles"])


func _dip(i: int) -> void:
	_arms[i].dip = 1.0
	_balls[i].hop = 1.0
	Sfx.ui(["step_wood", "coin", "bell", "ui_click"][i])


func knit(i: int) -> void:
	if state != "copy":
		return
	sea.ow.hero.play(&"slash", 2, 0.4)
	_dip(i)
	if i != pattern[told]:
		Run.captions.append(DROPPED[fails % DROPPED.size()])
		Sfx.ui("break", -6.0)
		fails += 1
		state = ""
		_clock = 0.0
		return
	told += 1
	if told < pattern.size():
		return
	row += 1
	fails = 0
	pattern = []
	state = ""
	_clock = 0.0
	_dress()
	Sfx.ui("quest")
	print("SEA knitted row=%d" % row)
	if row < ROWS.size():
		Run.captions.append("%s  (%d of 8)" % [ROW_DONE[row - 1], row * 2])
		return
	sea.ow.remove_meta("race_lines")
	sea.passed("knit")


## She comes up when she is spoken to, and higher once there is something to show. Until then: two eyes and the tips of things.
func _sway(dt: float) -> void:
	var near: bool = Vector2(sea.ow.hero_pos.x - MID.x, sea.ow.hero_pos.z - MID.y).length() < 90.0
	var want := -4.6 if _stage < 0 else -0.8 if _stage < 2 else 3.2
	if _stage < 0 and aboard() and not sea.fly.on:
		want = -3.0  # she has a look at who it is
	_up = lerpf(_up, want, clampf(dt * 0.9, 0.0, 1.0))
	if not near:
		_up = want
	_head.position.y = _up + 0.16 * sin(_t * 0.9)
	_head.rotation = Vector3(0.03 * sin(_t * 0.7), PI + 0.09 * sin(_t * 0.43), 0.035 * sin(_t * 0.6 + 1.0))
	for i in 8:
		var a: Dictionary = _arms[i]
		var n: Node3D = a.n
		var y := -9.0 if _stage < 0 else -0.5 if a.front or _stage >= 2 else -2.6
		a.y = lerpf(a.y, y, clampf(dt * (1.2 + 0.1 * i), 0.0, 1.0))
		a.dip = maxf(0.0, a.dip - dt * 1.9)
		var d := sin(clampf(a.dip, 0.0, 1.0) * PI)
		n.position.y = a.y + 0.14 * sin(_t * 1.1 + i * 1.3) - d * 0.7
		n.rotation.x = 0.06 * sin(_t * 0.8 + i * 0.9) + d * 0.42
		n.rotation.z = 0.07 * sin(_t * 0.62 + i * 2.1)
		n.visible = a.y > -8.0
	for i in 4:
		var b: Dictionary = _balls[i]
		b.hop = maxf(0.0, b.hop - dt * 1.9)
		b.n.position.y = TOP + 1.1 * sin(b.hop * PI)
		b.n.rotation.x = b.hop * 5.0
		b.n.scale = Vector3.ONE * (1.0 + 0.35 * sin(b.hop * PI))


func leave() -> void:
	if state != "":
		sea.ow.remove_meta("race_lines")
