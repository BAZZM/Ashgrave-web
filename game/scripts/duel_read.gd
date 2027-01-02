extends Node
## Reading the foe and the red panel (7 Dec; docs/COMBAT_SPEC.md section 5), loaded only when a fight needs it
## (docs/PERF_BUDGET.md, "Leaner scripts"): hud.gd `_read()` for its static drawing, duel.gd `show_panel` for a panel.
##
## Drawing (static), in ink: a brush arrow over the foe for the swipe that parries the blow winding up, the riposte
## arrow after a perfect parry, and the overlay of the red panel. Palette (docs/ART_BIBLE.md, the cel direction):
## bone for a blow you can parry, ember for a heavy one (parry or dodge, no block), blood red for a thrust (dodge
## only), black ink round everything.
##
## The red panel (an instance, owner 7 Dec: on every perfect parry). For Tune.READ.panel_time real seconds the duel is
## drawn as one flat frame: the two fighters in black ink on a blood-red ground, nothing else of the world, a bone-white
## clash star and black bars drawn by `panel()`. Then it snaps back.
## How: the fighters' meshes join visual layer PANEL_LAYER and get a black unshaded overlay; the duel camera shows
## only that layer, over a plain red background. Their own materials are never touched (rig_visual.gd tweens
## them), and every layer and overlay is put back as it was. Visual only: nothing here changes the fight.
## Reduce flashing (pause menu, save key `calm`): no red and no bars, only the freeze with the colour drained
## from the scene (the world's environment, copied, with saturation and brightness turned down).

const Mats := preload("res://scripts/mats.gd")
const Tune := preload("res://scripts/combat_tune.gd")

## Visual layer 20, which nothing else in the game uses.
const PANEL_LAYER := 1 << 19

var d: Duel
var on := false
## This panel is the reduced one (no red, no bars).
var calm := false
## Where the blades met, in screen space (for the HUD's star).
var at := Vector2.ZERO
var age := 0.0
var _saved: Array = []
var _cam_mask := 0
var _cam_env: Environment
var _env: Environment
var _calm_env: Environment
var _token := 0


func _init(owner_duel: Duel) -> void:
	d = owner_duel
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ink() -> StandardMaterial3D:
	return Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "albedo_color": Tune.READ.panel_ink}, "panel_ink")


func _environment() -> Environment:
	if _env == null:
		_env = Environment.new()
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Tune.READ.panel_red
	return _env


## The scene's own environment with the colour drained; null when there is none to copy.
func _calm_environment() -> Environment:
	var base: Environment = d.cam.environment
	if base == null and d.get_viewport().world_3d != null:
		base = d.get_viewport().world_3d.environment
	if base == null:
		return null
	if _calm_env == null:
		_calm_env = base.duplicate() as Environment
		_calm_env.adjustment_enabled = true
		_calm_env.adjustment_saturation = float(Tune.READ.calm_saturation)
		_calm_env.adjustment_brightness = float(Tune.READ.calm_brightness)
	return _calm_env


## `mid`: the clash point in world space.
func show_panel(mid: Vector3) -> void:
	if d.cam == null or d.player == null or d.enemy == null:
		return
	if not on:
		_saved.clear()
		calm = bool(Run.data.get("calm", false))
		_cam_mask = d.cam.cull_mask
		_cam_env = d.cam.environment
		if calm:
			var grey := _calm_environment()
			if grey != null:
				d.cam.environment = grey
		else:
			for f in [d.player, d.enemy]:
				_ink_all(f)
			d.cam.cull_mask = PANEL_LAYER
			d.cam.environment = _environment()
		on = true
	at = d.cam.unproject_position(mid) if not d.cam.is_position_behind(mid) else d.get_viewport().get_visible_rect().size * 0.5
	age = 0.0
	_token += 1
	var token := _token
	d.get_tree().create_timer(float(Tune.READ.panel_time), true, false, true).timeout.connect(func():
		if token == _token:
			hide_panel())


func _ink_all(n: Node) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).visible:
		var g := n as GeometryInstance3D
		_saved.append([g, g.layers, g.material_overlay])
		g.layers = g.layers | PANEL_LAYER
		g.material_overlay = _ink()
	for c in n.get_children():
		_ink_all(c)


func hide_panel() -> void:
	if not on:
		return
	on = false
	for rec in _saved:
		if is_instance_valid(rec[0]):  # asked first: a freed one cannot be put in a typed variable
			var g: GeometryInstance3D = rec[0]
			g.layers = rec[1]
			g.material_overlay = rec[2]
	_saved.clear()
	if is_instance_valid(d.cam):
		d.cam.cull_mask = _cam_mask
		d.cam.environment = _cam_env


func _process(delta: float) -> void:
	if on:
		age += delta / maxf(Engine.time_scale, 0.01)


func _exit_tree() -> void:
	hide_panel()

const BONE := Color(0.96, 0.92, 0.82)
const EMBER := Color(1.0, 0.48, 0.12)
const BLOOD := Color(0.82, 0.05, 0.04)
const INK := Color(0.02, 0.015, 0.015)
const LENGTH := 250.0
const WIDTH := 26.0


## A brush stroke from `a` to `b`: thin at the tail, full at two thirds, a point at the tip. Ink edge first.
static func brush(ci: CanvasItem, a: Vector2, b: Vector2, width: float, col: Color, ink := 0.9, outline := 0.0) -> void:
	var v := b - a
	if v.length() < 2.0:
		return
	var d := v.normalized()
	var n := Vector2(-d.y, d.x)
	var head := width * 1.25
	var body_end := b - d * head
	var pts := PackedVector2Array()
	var back := PackedVector2Array()
	var steps := 8
	for i in steps + 1:
		var t := float(i) / steps
		var p := a.lerp(body_end, t)
		var w := width * 0.5 * lerpf(0.3, 1.0, minf(t * 1.5, 1.0))
		pts.append(p + n * w)
		back.append(p - n * w)
	pts.append(body_end + n * head * 0.75)
	pts.append(b)
	pts.append(body_end - n * head * 0.75)
	back.reverse()
	pts.append_array(back)
	if ink > 0.0 or outline > 0.0:
		var edge := pts.duplicate()
		edge.append(pts[0])
		if outline > 0.0:
			# The ghost: the stroke's edge alone, in its own colour.
			ci.draw_polyline(edge, col, outline, true)
			return
		ci.draw_polyline(edge, Color(INK, ink * col.a), 7.0, true)
	ci.draw_colored_polygon(pts, col)


const DIRS := {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}


## Over the foe's body, kept on the screen.
static func anchor(duel: Duel, s: Vector2) -> Vector2:
	var c := s * Vector2(0.5, 0.42)
	if duel.cam != null and duel.enemy != null:
		var w := duel.enemy.get_clash_point()
		if not duel.cam.is_position_behind(w):
			c = duel.cam.unproject_position(w)
	return Vector2(clampf(c.x, LENGTH * 0.7, s.x - LENGTH * 0.7), clampf(c.y, 200.0, s.y - 260.0))


## One brush arrow through `c` toward `d`, `k` times the mark's own size: it fills to `fill` while a blow winds up, and once
## `open` (the parry window) it is full and beats with `pulse` (0 to 1), a blood core in its perfect part. `flash` (1 to 0)
## is the moment the window opened. duel_group_read.gd draws the flanks' with it.
static func arrow(hud: Control, c: Vector2, d: Vector2, k: float, base: Color, fill: float, open: bool, perfect: bool, flash: float, pulse: float, feint := false) -> void:
	var tail := c - d * LENGTH * k * 0.5
	var tip := c + d * LENGTH * k * 0.5
	var w := WIDTH * k
	if not open:
		brush(hud, tail, tip, w, Color(INK, 0.35), 0.0)
		brush(hud, tail, tail.lerp(tip, maxf(fill, 0.08)), w * 0.8, Color(base, 0.3 if feint else 0.45 + 0.4 * fill))
		return
	var col := BONE.lerp(Color.WHITE, 0.5 * pulse) if base == BONE else base.lerp(BONE, 0.4 * pulse)
	brush(hud, tail - d * 12.0 * k * flash, tip + d * 30.0 * k * flash, w * (1.15 + 0.25 * flash), col)
	if perfect:
		brush(hud, tail.lerp(tip, 0.15), tail.lerp(tip, 0.8), w * 0.35, BLOOD, 0.0)
	if flash > 0.0:
		hud.draw_arc(c, (40.0 + 140.0 * (1.0 - flash)) * k, 0, TAU, 48, Color(BONE, flash), 4.0, true)


## The tell: the stroke fills while the foe winds up and is full, white and pulsing once the parry window is
## open; a blood core in the perfect part. `flash` (1 to 0) is the moment the window opened.
static func tell(hud: Control, duel: Duel, s: Vector2, clock: float, flash: float) -> void:
	if duel.e_state != Duel.EState.WINDUP or duel.cur_attack == null:
		return
	var a: AttackDef = duel.cur_attack
	var c := anchor(duel, s)
	var left: float = duel.e_left()
	var win: float = duel.window()
	var feint: bool = duel._feint_hold > 0.0
	var shooter := duel.shot()
	if a.dir == AttackDef.Dir.THRUST and shooter == "":
		var k := clampf(1.0 - left / maxf(duel.windup_total, 0.01), 0.0, 1.0)
		for side in [-1.0, 1.0]:
			hud._chevrons(c + Vector2(side * (90.0 + 40.0 * k), 0), side, Color(BLOOD, 0.55 + 0.45 * k))
		hud._text("SLAM: DODGE" if a.slam else "DODGE", c + Vector2(0, 74), 26, BLOOD)
		return
	var d: Vector2 = DIRS["U" if shooter != "" else "LRU"[a.dir]]
	var open := left <= win and not feint
	var fill := clampf((duel.windup_total - left) / maxf(duel.windup_total - win, 0.01), 0.0, 1.0)
	arrow(hud, c, d, 1.0, EMBER if a.heavy else BONE, fill, open, open and left <= duel.perfect_window(), flash, 0.5 + 0.5 * sin(clock * 30.0), feint)
	if shooter != "":
		hud._text("DEFLECT", c + Vector2(0, 70), 26, BONE)
	elif a.heavy:
		hud._text("NO BLOCK", c + Vector2(0, 70), 26, EMBER)


## After a perfect parry the foe is open, and the arrow shows the counter swipe.
static func riposte(hud: Control, duel: Duel, s: Vector2, clock: float) -> void:
	if duel.riposte == "" or duel.e_state != Duel.EState.OPEN:
		return
	var d: Vector2 = DIRS[duel.riposte]
	var c := anchor(duel, s)
	var pulse := 0.5 + 0.5 * sin(clock * 18.0)
	var tail := c - d * LENGTH * 0.55
	var tip := c + d * LENGTH * (0.5 + 0.06 * pulse)
	brush(hud, tail, tip, WIDTH * 1.1, BONE)
	brush(hud, tail.lerp(tip, 0.1), tail.lerp(tip, 0.85), WIDTH * 0.4, BLOOD, 0.0)
	hud._text("RIPOSTE", c + Vector2(0, 78 if d.y >= 0.0 else -78), 26, BONE)


## How the last parry or counter swipe went (duel.gd `grade`), for a second after it: the outline of the stroke that
## was wanted with the stroke that was made over it, and under them a strip of the blow's last moments (the parry
## window in bone, its perfect part in blood, the blow landing at the right end) with a mark where the swipe came.
## A perfect parry shows the strip alone. Tune.READ grade_*.
static func grade(hud: Control, duel: Duel, s: Vector2) -> void:
	var g: Dictionary = duel.grade
	var age := 0.3 if g.has("pin") else (Time.get_ticks_msec() - int(g.ms)) * 0.001
	var life := float(Tune.READ.grade_time)
	if age >= life or (g.kind == "riposte" and duel.e_state == Duel.EState.WINDUP):
		return
	var a := clampf((life - age) / 0.35, 0.0, 1.0) * clampf(age / 0.06, 0.0, 1.0) * float(Tune.READ.grade_alpha)
	# A flank's beat (duel_group.gd): drawn at that foe, at the size and place of its own arrow.
	var flank: bool = is_instance_valid(g.get("from")) and g.from != duel.enemy and duel.group != null
	var c: Vector2 = hud._gread().spot(duel, s, g.from) if flank else anchor(duel, s)
	var need: String = g.need
	var u: Vector2 = g.v
	var right := need != "" and u != Vector2.ZERO and Duel.swipe_letter(u) == need
	if need != "" and not g.perfect:
		var d: Vector2 = DIRS[need]
		var half := LENGTH * (0.27 if flank else 0.42)
		# While the blow is still winding up the tell's own arrow is the stroke that was wanted.
		if flank or duel.e_state != Duel.EState.WINDUP or not (Run.data.assist or duel.tutorial):
			brush(hud, c - d * half, c + d * half, WIDTH, Color(BONE, a * 0.8), 0.0, 2.5)
		if u != Vector2.ZERO:
			brush(hud, c - u * half * 0.9, c + u * half * 0.9, WIDTH * 0.45, Color(Color.WHITE if right else Color(0.42, 0.42, 0.45), a * 0.9), 0.7)
	var word := ""
	var left := float(g.left)
	var win := float(g.win)
	var perf := float(g.perf)
	match g.kind:
		"riposte": word = "RIPOSTE MISSED"
		"dodge": word = "NO PARRY FOR THIS: DODGE"
		"feint": word = "A FEINT: WAIT"
		"none": word = "NO PARRY"
		"late": word = "%.2fs LATE" % float(g.late)
		_:
			if g.perfect:
				word = "PERFECT"
			elif g.hit:
				word = "%.2fs BEFORE PERFECT" % (left - perf) if left > perf else "PARRY"
			elif left > win:
				word = ("WRONG WAY, AND " if not right else "") + "%.2fs TOO EARLY" % (left - win)
			else:
				word = "WRONG WAY"
	var y := c.y + ((74.0 if flank else 96.0) if need != "U" and need != "D" else LENGTH * 0.42 + (22.0 if flank else 34.0))
	if g.kind in ["swipe", "none", "late"] and win > 0.0:
		# The strip: `span` seconds before the blow on the left, the blow at 5/6, a little after it on the right.
		var w := 230.0
		var x0 := c.x - w * 0.5
		var span := maxf(win * 2.2, 0.3)
		var land := x0 + w * 0.84
		var at := func(t: float) -> float: return clampf(land - (land - x0) * t / span, x0, x0 + w)
		hud.draw_rect(Rect2(x0 - 2.0, y - 5.0, w + 4.0, 10.0), Color(INK, a * 0.75))
		hud.draw_rect(Rect2(float(at.call(win)), y - 3.0, land - float(at.call(win)), 6.0), Color(BONE, a * 0.6))
		hud.draw_rect(Rect2(float(at.call(perf)), y - 3.0, land - float(at.call(perf)), 6.0), Color(BLOOD, a))
		hud.draw_rect(Rect2(land - 1.0, y - 8.0, 2.0, 16.0), Color(INK, a))
		if g.kind != "none":
			var x: float = at.call(-float(g.late) if g.kind == "late" else left)
			hud.draw_rect(Rect2(x - 3.5, y - 12.0, 7.0, 24.0), Color(INK, a))
			hud.draw_rect(Rect2(x - 1.5, y - 10.0, 3.0, 20.0), Color(Color.WHITE, a))
		y += 30.0
	hud._text(word, Vector2(c.x, y), 20, Color(BONE if g.hit else Color(0.85, 0.82, 0.78), a))


## Blade lock: the balance as a bar over the bound blades (the foe's red from the left, your bone from the right),
## and what to do.
static func lock_bar(hud: Control, duel: Duel, s: Vector2, clock: float) -> void:
	if duel.lock < 0.0:
		return
	var c := anchor(duel, s)
	var w := 380.0
	var r := Rect2(c.x - w * 0.5, c.y - 14.0, w, 28.0)
	var x := r.position.x + w * (1.0 - clampf(duel.lock, 0.0, 1.0))
	hud.draw_rect(r.grow(5.0), INK)
	hud.draw_rect(Rect2(r.position, Vector2(x - r.position.x, r.size.y)), BLOOD)
	hud.draw_rect(Rect2(Vector2(x, r.position.y), Vector2(r.end.x - x, r.size.y)), BONE)
	hud.draw_rect(Rect2(x - 4.0, r.position.y - 10.0, 8.0, r.size.y + 20.0), Color.WHITE.lerp(EMBER, 0.5 + 0.5 * sin(clock * 20.0)))
	hud._text("MASH!  CLICK OR SPACE" if hud.call(&"_desk") else "MASH!  TAP TAP TAP", c + Vector2(0, 62), 26 + int(4.0 * absf(sin(clock * 15.0))), BONE)


## The red panel's overlay: black bars, a bone star where the blades met, one slash through it.
static func panel(hud: Control, duel: Duel, s: Vector2) -> void:
	var p = duel.panel
	var k := clampf(float(p.age) / 0.12, 0.0, 1.0)
	var bars := s.y * 0.11
	hud.draw_rect(Rect2(0, 0, s.x, bars), INK)
	hud.draw_rect(Rect2(0, s.y - bars, s.x, bars), INK)
	var at: Vector2 = p.at
	var sl := Vector2(1.0, -0.42).normalized() * s.x * 0.75
	brush(hud, at - sl * k, at + sl * k, 16.0, BONE, 0.0)
	for i in 8:
		var ang := TAU * i / 8.0 + 0.2
		var ln := (130.0 if i % 2 == 0 else 70.0) * (0.4 + 0.6 * k)
		var dir := Vector2(cos(ang), sin(ang))
		hud.draw_colored_polygon(PackedVector2Array([at + dir.orthogonal() * 7.0, at + dir * ln, at - dir.orthogonal() * 7.0]), BONE)
	hud.draw_circle(at, 16.0, Color.WHITE)

