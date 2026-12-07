extends RefCounted
## What the duel HUD draws to make the foe readable and the parry cinematic (7 Dec), in ink: a brush arrow over
## the foe for the swipe that parries the blow winding up, the riposte arrow after a perfect parry, and the
## overlay of the red panel (duel_panel.gd). Static; `const HudRead := preload("res://scripts/hud_read.gd")`.
## Palette (docs/ART_BIBLE.md, the cel direction): bone for a blow you can parry, ember for a heavy one (parry or
## dodge, no block), blood red for a thrust (dodge only), black ink round everything.

const BONE := Color(0.96, 0.92, 0.82)
const EMBER := Color(1.0, 0.48, 0.12)
const BLOOD := Color(0.82, 0.05, 0.04)
const INK := Color(0.02, 0.015, 0.015)
const LENGTH := 250.0
const WIDTH := 26.0


## A brush stroke from `a` to `b`: thin at the tail, full at two thirds, a point at the tip. Ink edge first.
static func brush(ci: CanvasItem, a: Vector2, b: Vector2, width: float, col: Color, ink := 0.9) -> void:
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
	if ink > 0.0:
		var edge := pts.duplicate()
		edge.append(pts[0])
		ci.draw_polyline(edge, Color(INK.r, INK.g, INK.b, ink * col.a), 7.0, true)
	ci.draw_colored_polygon(pts, col)


static func dir_of(a: AttackDef) -> Vector2:
	return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.ZERO][a.dir]


static func letter_dir(letter: String) -> Vector2:
	return {"L": Vector2.LEFT, "R": Vector2.RIGHT, "U": Vector2.UP, "D": Vector2.DOWN}.get(letter, Vector2.ZERO)


## Over the foe's body, kept on the screen.
static func anchor(duel: Duel, s: Vector2) -> Vector2:
	var c := s * Vector2(0.5, 0.42)
	if duel.cam != null and duel.enemy != null:
		var w := duel.enemy.get_clash_point()
		if not duel.cam.is_position_behind(w):
			c = duel.cam.unproject_position(w)
	return Vector2(clampf(c.x, LENGTH * 0.7, s.x - LENGTH * 0.7), clampf(c.y, 200.0, s.y - 260.0))


## The tell: the stroke fills while the foe winds up and is full, white and pulsing once the parry window is
## open; a blood core in the perfect part. `flash` (1 to 0) is the moment the window opened.
static func tell(hud: Control, duel: Duel, s: Vector2, clock: float, flash: float) -> void:
	if duel.e_state != Duel.EState.WINDUP or duel.cur_attack == null:
		return
	var a: AttackDef = duel.cur_attack
	var c := anchor(duel, s)
	var left: float = duel.e_timer
	var win: float = duel.window()
	var feint: bool = duel._feint_hold > 0.0
	if feint:
		c += Vector2(randf_range(-6, 6), randf_range(-6, 6))
	if a.dir == AttackDef.Dir.THRUST:
		var k := clampf(1.0 - left / maxf(duel.windup_total, 0.01), 0.0, 1.0)
		var red := Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.55 + 0.45 * k)
		for side in [-1.0, 1.0]:
			var p := c + Vector2(side * 70.0, 0)
			brush(hud, p, p + Vector2(side * 110.0 * (0.4 + 0.6 * k), 0), WIDTH * 0.8, red)
		_word(hud, "DODGE", c + Vector2(0, 74), BLOOD)
		return
	var d := dir_of(a)
	var tail := c - d * LENGTH * 0.5
	var tip := c + d * LENGTH * 0.5
	var open := left <= win and not feint
	var base := EMBER if a.heavy else BONE
	if not open:
		var fill := clampf((duel.windup_total - left) / maxf(duel.windup_total - win, 0.01), 0.0, 1.0)
		brush(hud, tail, tip, WIDTH, Color(INK.r, INK.g, INK.b, 0.35), 0.0)
		brush(hud, tail, tail.lerp(tip, maxf(fill, 0.08)), WIDTH * 0.8, Color(base.r, base.g, base.b, 0.45 + 0.4 * fill) if not feint else Color(base.r, base.g, base.b, 0.3))
	else:
		var pulse := 0.5 + 0.5 * sin(clock * 30.0)
		var col := BONE.lerp(Color.WHITE, 0.5 * pulse) if not a.heavy else EMBER.lerp(BONE, 0.4 * pulse)
		brush(hud, tail - d * 12.0 * flash, tip + d * 30.0 * flash, WIDTH * (1.15 + 0.25 * flash), col)
		if left <= duel.perfect_window():
			brush(hud, tail.lerp(tip, 0.15), tail.lerp(tip, 0.8), WIDTH * 0.35, BLOOD, 0.0)
		if flash > 0.0:
			hud.draw_arc(c, 40.0 + 140.0 * (1.0 - flash), 0, TAU, 48, Color(BONE.r, BONE.g, BONE.b, flash), 4.0, true)
	if a.heavy:
		_word(hud, "NO BLOCK", c + Vector2(0, 70), EMBER)


## After a perfect parry the foe is open, and the arrow shows the counter swipe.
static func riposte(hud: Control, duel: Duel, s: Vector2, clock: float) -> void:
	if duel.riposte == "" or duel.e_state != Duel.EState.OPEN:
		return
	var d := letter_dir(duel.riposte)
	var c := anchor(duel, s)
	var pulse := 0.5 + 0.5 * sin(clock * 18.0)
	var tail := c - d * LENGTH * 0.55
	var tip := c + d * LENGTH * (0.5 + 0.06 * pulse)
	brush(hud, tail, tip, WIDTH * 1.1, BONE)
	brush(hud, tail.lerp(tip, 0.1), tail.lerp(tip, 0.85), WIDTH * 0.4, BLOOD, 0.0)
	_word(hud, "RIPOSTE", c + Vector2(0, 78 if d.y >= 0.0 else -78), BONE)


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


static func _word(hud: Control, text: String, at: Vector2, col: Color) -> void:
	var f := ThemeDB.fallback_font
	var size := 26
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud.draw_string_outline(f, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, INK)
	hud.draw_string(f, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
