extends Control
## Cut the Moon. The real sword still uses DuelEnemy's timing and the usual
## read. This reflection lives below the fight, has no collision or input and
## never changes a hit window. It is owned by the spar's HUD, never cached.

const WAVES := Color("#669898")
const INK := Color("#09171F")
const IVORY := Color("#FFE8AE")
const ROUNDS := 6
var duel: Duel
var round_no := 0
var side := 1
var lie := false
var clean := 0
var elapsed := 0.0
var flash := 0.0
var caught := false


func setup(owner_duel: Duel) -> void:
	duel = owner_duel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	duel.hud.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Challenge a clean read by crossing sides. If the last answer failed,
## repeat that shoulder at teaching pace. Holding guard from round two draws a heavy next.
func exchange(index: int, missed: bool, guarded: bool) -> AttackDef:
	if index == 0:
		side = -1
		clean = 0
		caught = false
		flash = 0.0
	else:
		caught = missed
		flash = 0.62
		clean = 0 if missed else clean + 1
		if not missed or index == 1:
			side *= -1
	round_no = index + 1
	lie = index == 1 or index >= 3 and (index == 5 or clean > 0)
	var duration := 1.38 if index < 2 or missed else maxf(0.86, 1.25 - clean * 0.10)
	return AttackDef.make(AttackDef.Dir.LEFT if side < 0 else AttackDef.Dir.RIGHT, duration, 10.0, "h" if index >= 2 and guarded else "")


func hint(heavy: bool) -> String:
	if round_no == 1:
		return "Watch the shoulder, then the water."
	if round_no == 2:
		return "The water lies. Trust the shoulder."
	if heavy:
		return "Heavy cut. Parry or dodge."
	if caught:
		return "Same shoulder. Wait for the flash."
	return "Keep the moon whole."


func _process(delta: float) -> void:
	visible = not duel.paused and duel.result == "" and duel.e_state != Duel.EState.INTRO and duel.cinematic < 0.1
	if visible:
		elapsed += delta
		flash = maxf(0.0, flash - delta)
		queue_redraw()


func _oval(at: Vector2, axes: Vector2, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 48:
		points.append(at + Vector2.from_angle(TAU * i / 48.0) * axes)
	draw_colored_polygon(points, tint)


func _draw() -> void:
	if not visible or round_no < 1:
		return
	var k := minf(size.x / 960.0, size.y / 720.0)
	var centre := Vector2(size.x * 0.5, size.y * 0.855)
	draw_set_transform(centre, 0.0, Vector2.ONE * k)
	_oval(Vector2.ZERO, Vector2(149, 55), Color(INK, 0.83))
	_oval(Vector2.ZERO, Vector2(139, 49), Color("#143338"))
	var accent := Color("#E99671") if caught else IVORY
	for i in 6:
		var y := -32.0 + i * 13.0
		var edge := sqrt(1.0 - y * y / 2401.0) * 130.0
		var shift := sin(elapsed * 2.5 + i * 1.6) * 6.0
		for sign_ in [-1.0, 1.0]:
			draw_line(Vector2(sign_ * (edge - 30) + shift, y), Vector2(sign_ * edge + shift, y), Color(WAVES, 0.54), 1.5)
	var cut := flash / 0.62
	var bob := sin(elapsed * 3.0) * 1.4
	var moon := Vector2(0, bob - 2)
	draw_circle(moon, 41, Color(IVORY, 0.12))
	draw_circle(moon, 36, IVORY)
	draw_circle(moon + Vector2(6, -4), 31, Color("#BCA271"))
	# The inverted hood, collar and the arm of the reflection.
	var reading := duel.e_state == Duel.EState.WINDUP
	var time := duel.e_left() if reading else 0.0
	var show_side := -side if lie and reading and time > duel.window() else side
	var lift := clampf(time / maxf(0.01, duel.windup_total), 0.0, 1.0)
	draw_set_transform(centre + moon * k, 0.0, Vector2(show_side, 1.0) * k)
	draw_colored_polygon(PackedVector2Array([Vector2(-28,-18), Vector2(-12,-27), Vector2(13,-26), Vector2(31,-12), Vector2(8,1), Vector2(-8,1)]), INK)
	draw_circle(Vector2(0, 6), 12, INK)
	draw_line(Vector2(-6, 7), Vector2(5, 7), IVORY, 1.8)
	var grip := Vector2(34, -10 + 23 * lift)
	var blade := Vector2(55, 27 * lift - 5)
	draw_line(Vector2(19, -15), grip, INK, 10.0)
	draw_line(grip - blade * 0.20, grip, Color("#905535"), 5.0)
	draw_line(grip, grip + blade, INK, 7.0)
	draw_line(grip, grip + blade, Color.WHITE if reading else WAVES, 3.0)
	draw_set_transform(centre, 0.0, Vector2.ONE * k)
	if cut > 0.0:
		draw_arc(Vector2.ZERO, 42 + (1.0 - cut) * 15, 0, TAU, 48, Color(accent, cut), 2.0)
		if caught:
			draw_line(Vector2(-38, 30), Vector2(38, -30), Color(accent, cut), 4.0)
	for i in ROUNDS:
		draw_circle(Vector2((i - 2.5) * 14.0, 44), 4 if i == round_no - 1 else 2.5, IVORY if i < round_no else WAVES)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
