extends RefCounted
## The guides of a fight with more than one foe (docs/GROUP_FIGHTS.md, "The guides"): static drawing on the duel's HUD, in
## the ink of duel_read.gd, loaded by hud.gd `_gread()` in a group fight only. It reads the conductor (`Duel.group`):
## `beats()`, and from the roles, when they are there, `statuses()`, `mend()` and `veiled()`. Nothing here changes a fight.
##
## - A brush arrow at every flank that is winding up, smaller than the mark's own (duel_read.gd `tell`), and by each arrow a
##   brushed 1, 2, 3: the order the blows land.
## - The beat strip under the name panel: each blow slides to the strike line, its swipe an arrow in the colour of its
##   kind beside the glyph of who sends it. The parry window is the bone part before the line, its perfect part blood.
## - The hexer's seals as stamps under the hero's bars, the healer's thread and chant, a disc for each flank.
## The guide switch (`Run.data.assist`) takes the strip, the arrows and the numbers away; a veil does the same and says so.

const Read := preload("res://scripts/duel_read.gd")
const Look := preload("res://scripts/look.gd")

const BONE := Read.BONE
const EMBER := Read.EMBER
const BLOOD := Read.BLOOD
const INK := Read.INK
const VIOLET := Color(0.70, 0.46, 1.0)
## The healer's thread.
const JADE := Color(0.62, 0.95, 0.76)
## A flank's arrow beside the mark's own.
const SMALL := 0.56
## Seconds of the fight the strip shows before the strike line.
const SPAN := 2.3
## The strike line, from the strip's right end.
const LINE := 40.0

## Debug (duel_group_show.gd): fakes what the roles give, for pictures. Null in a player's fight.
static var show: Node


## A group fight's first frame.
static func begin(duel: Duel) -> void:
	show = null
	if Run.args_ask(["--groupshow", "--groupshot"]):
		show = (load("res://scripts/duel_group_show.gd") as GDScript).new(duel)
		duel.add_child(show)


# ---------------------------------------------------------------- what the roles tell

static func _ask(duel: Duel, what: StringName, none: Variant) -> Variant:
	if show != null and is_instance_valid(show):
		return show.call(what)
	return duel.group.call(what) if duel.group.has_method(what) else none


static func veiled(duel: Duel) -> bool:
	return _ask(duel, &"veiled", false)


## The strip, the arrows and the numbers show.
static func guided(duel: Duel) -> bool:
	return bool(Run.data.assist) and not veiled(duel)


## Small words are a size up on a phone, where the picture is a hand wide.
static func _px(size: int) -> int:
	return size + 4 if Look.touch() else size


## A swipe that a seal or a room's law forbids now: its guides are crossed out, and the blow is to be dodged.
static func sealed(duel: Duel, need: String, seals: Array) -> bool:
	return need != "" and (duel.group.banned(need) or seals.any(func(st): return st.id == "bind" and str(st.get("letter", "")) == need))


static func _cross(ci: CanvasItem, c: Vector2, r: float, a := 1.0) -> void:
	for x in [-1.0, 1.0]:
		var from := c + Vector2(-x, 0.8) * r
		var to := c + Vector2(x, -0.8) * r
		ci.draw_line(from, to, Color(INK, 0.9 * a), r * 0.3 + 4.0, true)
		ci.draw_line(from, to, Color(BLOOD, a), r * 0.3, true)


static func _pulse(clock: float, rate: float) -> float:
	return 0.5 if bool(Run.data.get("calm", false)) else 0.5 + 0.5 * sin(clock * rate)


static func tint(b: Dictionary) -> Color:
	if b.kind == "mend":
		return JADE
	if b.kind == "hex":
		return VIOLET
	if b.need == "":
		return BLOOD
	return EMBER if b.heavy else BONE


# ---------------------------------------------------------------- the frame

## Everything but the discs. Drawn under the mark's own tell.
static func draw(hud: Control, duel: Duel, s: Vector2, clock: float) -> void:
	_mend(hud, duel, s, clock)
	var seals: Array = _ask(duel, &"statuses", [])
	if duel.result == "":
		_seals(hud, seals, clock)
	var frozen: bool = duel.group.frozen()
	if not Run.data.assist or frozen or duel.lock >= 0.0:
		return
	if veiled(duel):
		_veil(hud, seals, clock)
		return
	var beats: Array = duel.group.beats(true)
	_strip(hud, duel, beats, seals, clock)
	var n := 0
	for b in beats:
		if b.phase != "windup":
			continue
		n += 1
		if b.kind == "mend":
			continue
		var c: Vector2 = Read.anchor(duel, s) if b.mark else spot(duel, s, b.from)
		var shut := sealed(duel, b.need, seals)
		if not b.mark:
			_tell(hud, b, c, clock, shut)
		# Beside the stroke, clear of the word under it.
		var k := 1.0 if b.mark else SMALL
		var at := Vector2(-42.0 * k - 14.0, 0.0) if b.need in ["U", "D"] else Vector2(0.0, -26.0 * k - 18.0)
		number(hud, n, c + at, 17.0 if b.mark else 14.0, n == 1)
	if duel.e_state == Duel.EState.OPEN and duel.riposte == "":
		_open(hud, duel, s)


## Where a flank's guide is drawn: over its shoulders, on the screen, below the strip and above the buttons.
static func spot(duel: Duel, s: Vector2, of: FighterVisual) -> Vector2:
	var c := s * Vector2(0.5, 0.42)
	var w := of.get_clash_point() + Vector3(0.0, 0.75 * of.scale.y, 0.0)
	if not duel.cam.is_position_behind(w):
		c = duel.cam.unproject_position(w)
	var half := Read.LENGTH * SMALL * 0.5 + 12.0
	return Vector2(clampf(c.x, half, s.x - half), clampf(c.y, Hud.strip_rect(s).end.y + half, s.y - 260.0))


## Over the mark's own arrow (hud.gd draws it, then asks for this): crossed out when its swipe is sealed.
static func over_tell(hud: Control, duel: Duel, s: Vector2) -> void:
	if duel.e_state == Duel.EState.WINDUP and sealed(duel, duel.parry_need(), _ask(duel, &"statuses", [])):
		var c := Read.anchor(duel, s)
		_cross(hud, c, 52.0)
		hud._text("SEALED: DODGE", c + Vector2(0, 102), 24, BLOOD.lerp(Color.WHITE, 0.25))


static func _tell(hud: Control, b: Dictionary, c: Vector2, clock: float, shut: bool) -> void:
	var col := tint(b)
	var fill := clampf((b.windup - b.lands) / maxf(b.windup - b.window, 0.01), 0.0, 1.0)
	if b.need == "":
		for side in [-1.0, 1.0]:
			hud._chevrons(c + Vector2(side * (34.0 + 16.0 * fill), 0), side, Color(col, 0.55 + 0.45 * fill))
		hud._text("DODGE", c + Vector2(0, 52), _px(20), col)
		return
	# The moment the window opens, once and not as a flicker: a ring that grows from the stroke.
	var flash := 0.0 if bool(Run.data.get("calm", false)) else clampf(1.0 - (b.window - b.lands) / 0.12, 0.0, 1.0)
	if not b.open:
		# Its whole length from the start, thin, so that the way to swipe reads on a dark ground before it fills.
		var d: Vector2 = Read.DIRS[b.need] * Read.LENGTH * SMALL * 0.5
		Read.brush(hud, c - d, c + d, Read.WIDTH * SMALL, Color(col, 0.55), 0.0, 2.0)
	Read.arrow(hud, c, Read.DIRS[b.need], SMALL, col, fill, b.open, b.open and b.lands <= b.perfect, flash if b.open else 0.0, _pulse(clock, 30.0))
	if shut:
		_cross(hud, c, 30.0)
		hud._text("SEALED: DODGE", c + Vector2(0, Read.LENGTH * SMALL * 0.5 + 24.0 if b.need in ["U", "D"] else 50.0), _px(17), BLOOD.lerp(Color.WHITE, 0.25))
		return
	var word := "CUT THE SEAL" if b.kind == "hex" else ("DEFLECT" if b.kind == "shot" else ("NO BLOCK" if b.heavy else ""))
	if word != "":
		hud._text(word, c + Vector2(0, Read.LENGTH * SMALL * 0.5 + 24.0 if b.need in ["U", "D"] else 40.0), _px(17), col.lerp(Color.WHITE, 0.35) if b.kind == "hex" else col)


# ---------------------------------------------------------------- strokes

const DIGITS := [
	[[[-0.4, -0.5], [0.08, -1.0], [0.02, 1.0]]],
	[[[-0.6, -0.55], [-0.25, -1.0], [0.35, -0.9], [0.5, -0.4], [0.0, 0.3], [-0.65, 0.95], [0.7, 0.82]]],
	[[[-0.55, -0.85], [0.25, -1.0], [0.48, -0.55], [-0.05, -0.12], [0.55, 0.3], [0.3, 0.88], [-0.6, 0.8]]],
	[[[-0.1, -1.0], [-0.65, 0.3], [0.7, 0.25]], [[0.25, -0.3], [0.2, 1.0]]],
	[[[0.55, -0.95], [-0.35, -0.92], [-0.45, -0.15], [0.3, -0.2], [0.55, 0.35], [0.2, 0.92], [-0.6, 0.8]]],
]


## A brushed figure on a blot of ink; the next to land is ink on bone.
static func number(ci: CanvasItem, n: int, c: Vector2, r: float, first: bool) -> void:
	blot(ci, c, r + 3.0, Color(INK, 0.92))
	if first:
		blot(ci, c, r, BONE)
	for line in DIGITS[clampi(n, 1, DIGITS.size()) - 1]:
		_line(ci, line, c, r * 0.58, INK if first else BONE, r * 0.26)


## An uneven ink spot.
static func blot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		pts.append(c + Vector2.from_angle(TAU * i / 14.0) * r * (1.0 + 0.09 * sin(i * 2.4) - 0.05 * cos(i * 4.1)))
	ci.draw_colored_polygon(pts, col)


static func _line(ci: CanvasItem, pts: Array, c: Vector2, k: float, col: Color, width: float) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + Vector2(p[0], p[1]) * k)
	ci.draw_polyline(out, col, width, true)


## Who sends a blow, in a few strokes: a blade, a bow, a string of prayer beads, a seal.
static func glyph(ci: CanvasItem, role: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.2, 1.6)
	match role:
		"archer":
			var arc := PackedVector2Array()
			for i in 9:
				arc.append(c + Vector2(cos(lerpf(-1.25, 1.25, i / 8.0)) * 1.15 - 0.45, sin(lerpf(-1.25, 1.25, i / 8.0))) * r)
			ci.draw_polyline(arc, col, w, true)
			ci.draw_line(arc[0], arc[8], col, w * 0.5, true)
			ci.draw_line(c + Vector2(-0.95, 0) * r, c + Vector2(0.95, 0) * r, col, w * 0.8, true)
			_line(ci, [[0.6, -0.3], [1.05, 0.0], [0.6, 0.3]], c, r, col, w * 0.8)
		"healer":
			for i in 9:
				var a := TAU * i / 9.0 + PI * 0.5
				ci.draw_circle(c + Vector2(cos(a), sin(a) * 0.95 - 0.2) * r * 0.75, r * (0.24 if i == 0 else 0.17), col)
			_line(ci, [[0.0, 0.6], [0.0, 1.1]], c, r, col, w)
		"hexer":
			var q := 0.82 * r
			ci.draw_rect(Rect2(c - Vector2(q, q), Vector2(q, q) * 2.0), col, false, w)
			_line(ci, [[-0.45, -0.38], [0.45, -0.38]], c, r, col, w)
			_line(ci, [[0.0, -0.38], [0.0, 0.5]], c, r, col, w)
			_line(ci, [[-0.42, 0.12], [0.42, 0.12]], c, r, col, w)
		_:
			# A blade point up, its guard across.
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.82, -0.95) * r, c + Vector2(0.72, -0.5) * r, c + Vector2(-0.28, 0.5) * r, c + Vector2(-0.5, 0.28) * r]), col)
			_line(ci, [[-0.75, 0.02], [-0.02, 0.75]], c, r, col, w)
			_line(ci, [[-0.4, 0.4], [-0.85, 0.85]], c, r, col, w)


# ---------------------------------------------------------------- the beat strip

static func _band(ci: CanvasItem, r: Rect2, col: Color) -> void:
	# A stroke of a wide brush: ragged at both ends, not quite level.
	ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(10, 3), r.position + Vector2(r.size.x * 0.4, 0), Vector2(r.end.x - 4, r.position.y + 2),
		Vector2(r.end.x + 9, r.position.y + 9), Vector2(r.end.x - 1, r.get_center().y), Vector2(r.end.x + 5, r.end.y - 6), Vector2(r.end.x - 14, r.end.y),
		r.position + Vector2(r.size.x * 0.5, r.size.y - 2), r.position + Vector2(6, r.size.y), r.position + Vector2(-8, r.size.y - 10), r.position + Vector2(2, r.size.y * 0.5),
		r.position + Vector2(-11, 9)]), col)


static func _strip(hud: Control, duel: Duel, beats: Array, seals: Array, clock: float) -> void:
	var r: Rect2 = Hud.strip_rect(hud.size)
	var up := beats.filter(func(b): return b.phase == "windup")
	_band(hud, r, Color(INK, 0.86 if not up.is_empty() else 0.6))
	var y := r.position.y + 24.0
	var line := r.end.x - LINE
	var pps := (line - r.position.x - 14.0) / SPAN
	hud.draw_line(Vector2(r.position.x + 8.0, y), Vector2(r.end.x - 8.0, y), Color(BONE, 0.22), 2.0)
	# The window of the blow that lands next.
	var next := {}
	for b in up:
		if b.need != "" and not b.feint:
			next = b
			break
	if not next.is_empty():
		var win: float = next.window * pps
		var perf: float = next.perfect * pps
		var lit: bool = next.open
		hud.draw_rect(Rect2(line - win, r.position.y + 7.0, win, 34.0), Color(BONE, 0.42 if lit else 0.2))
		hud.draw_rect(Rect2(line - perf, r.position.y + 7.0, perf, 34.0), Color(BLOOD, 0.95 if lit else 0.65))
	Read.brush(hud, Vector2(line, r.position.y - 5.0), Vector2(line, r.end.y + 7.0), 5.0, BONE, 0.0)
	# Furthest first, so that the next blow is on top.
	for i in range(beats.size() - 1, -1, -1):
		var b: Dictionary = beats[i]
		if b.lands > SPAN:
			continue
		var x := line - float(b.lands) * pps
		var sure: bool = b.phase == "windup"
		var a := (1.0 if sure else 0.34) * clampf((x - r.position.x) / 50.0, 0.0, 1.0)
		var col := Color(tint(b), a)
		var c := Vector2(x, y)
		var who := c - Vector2(32.0, 0)
		if b.kind == "mend":
			hud.draw_arc(c, 9.0, 0, TAU, 20, col, 3.0, true)
		elif b.need == "":
			_line(hud, [[-0.3, -0.7], [-1.0, 0.0], [-0.3, 0.7]], c, 11.0, col, 4.0)
			_line(hud, [[0.3, -0.7], [1.0, 0.0], [0.3, 0.7]], c, 11.0, col, 4.0)
		else:
			var d: Vector2 = Read.DIRS[b.need]
			var half := 17.0 + (2.0 * _pulse(clock, 30.0) if b.open else 0.0)
			Read.brush(hud, c - d * half, c + d * half, 14.0, col, 0.0)
			if sealed(duel, b.need, seals):
				_cross(hud, c, 13.0, a)
		glyph(hud, b.role, who, 10.0, Color(BONE, a * 0.9))


# ---------------------------------------------------------------- the mark stands open

static func _open(hud: Control, duel: Duel, s: Vector2) -> void:
	if duel.open_reason == "posture" or duel.tutorial_hint != "":
		return
	var c := Read.anchor(duel, s) + Vector2(0, 60)
	var w := 150.0
	_band(hud, Rect2(c.x - w * 0.5, c.y - 25.0, w, 36.0), Color(INK, 0.8))
	hud._text("STRIKE", c, 22, Hud.GOLD)
	var left := clampf(duel.e_left() / maxf(float(duel.reward.get("open_span", 1.0)), 0.01), 0.0, 1.0)
	hud.draw_rect(Rect2(c.x - w * 0.4, c.y + 13.0, w * 0.8 * left, 3.0), Hud.GOLD)


# ---------------------------------------------------------------- seals on the hero

const NAMES := {"bind": "BOUND", "mire": "MIRED", "veil": "VEILED"}


## Under the hero's bars (below the tower's floor marks): a stamp for each seal, its time running out under it.
static func _seals(hud: Control, seals: Array, clock: float) -> void:
	var x := 52.0
	var y := 150.0 + (22.0 if Run.data.in_tower else 0.0)
	for st in seals:
		var c := Vector2(x, y)
		var left := clampf(float(st.left) / maxf(float(st.total), 0.01), 0.0, 1.0)
		# Its last second trembles.
		var a := 1.0 if st.left > 1.0 else 0.6 + 0.4 * _pulse(clock, 14.0)
		var ink := Color(INK, 0.92 * a)
		var bone := Color(BONE, a)
		var h := 22.0
		hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-h - 3, -h), c + Vector2(h, -h - 3), c + Vector2(h + 3, h), c + Vector2(-h, h + 3)]), ink)
		hud.draw_colored_polygon(PackedVector2Array([c + Vector2(-h + 1, -h + 3), c + Vector2(h - 3, -h + 1), c + Vector2(h - 1, h - 3), c + Vector2(-h + 3, h - 1)]), Color(VIOLET.darkened(0.42), a))
		match st.id:
			"bind":
				var d: Vector2 = Read.DIRS.get(str(st.get("letter", "")), Vector2.ZERO)
				Read.brush(hud, c - d * 19.0, c + d * 19.0, 15.0, bone, 0.0)
				Read.brush(hud, c + Vector2(-17, 15), c + Vector2(18, -16), 4.0, Color(BLOOD, a), 0.0)
				Read.brush(hud, c + Vector2(17, 15), c + Vector2(-18, -16), 4.0, Color(BLOOD, a), 0.0)
			"mire":
				for i in 3:
					var pts := PackedVector2Array()
					for k in 9:
						pts.append(c + Vector2(lerpf(-15, 15, k / 8.0), -8.0 + 9.0 * i + 3.0 * sin(k * 1.55 + i)))
					hud.draw_polyline(pts, bone, 3.5 - 0.6 * i, true)
			"veil":
				_eye(hud, c, 15.0, bone)
		hud.draw_rect(Rect2(c + Vector2(-h, h + 5), Vector2(h * 2.0, 5)), ink)
		hud.draw_rect(Rect2(c + Vector2(-h, h + 6), Vector2(h * 2.0 * left, 3)), Color(VIOLET, a))
		hud._text(NAMES.get(st.id, ""), c + Vector2(0, h + 25), _px(15), bone)
		x += 84.0


## A closed eye.
static func _eye(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var lid := PackedVector2Array()
	for k in 9:
		var t := lerpf(-1.0, 1.0, k / 8.0)
		lid.append(c + Vector2(t, 0.42 * (1.0 - t * t) - 0.15) * r)
	ci.draw_polyline(lid, col, r * 0.2, true)
	for k in [1, 3, 5, 7]:
		var t := lerpf(-1.0, 1.0, k / 8.0)
		ci.draw_line(lid[k], lid[k] + Vector2(t * 0.4, 0.42) * r, col, r * 0.15, true)


## The veil: the strip painted over, and ink run in from the edges of the picture.
static func _veil(hud: Control, seals: Array, clock: float) -> void:
	var s: Vector2 = hud.size
	hud.draw_texture_rect(hud._edge_tex, Rect2(Vector2.ZERO, s), false, Color(0.05, 0.02, 0.09, 0.85))
	var r: Rect2 = Hud.strip_rect(s)
	for i in 3:
		_band(hud, Rect2(r.position + Vector2(-14.0 + 22.0 * i, -3.0 + 4.0 * i), r.size + Vector2(4.0 - 14.0 * i, 0.0)), Color(INK, 0.75))
	# Runs of ink down from the stroke.
	for i in 9:
		var x := r.position.x + r.size.x * (0.05 + 0.112 * i) + 9.0 * sin(i * 5.0)
		var drop := 9.0 + 13.0 * absf(sin(i * 2.3 + 0.6))
		hud.draw_line(Vector2(x, r.end.y - 6.0), Vector2(x, r.end.y + drop), Color(INK, 0.9), 3.0)
		hud.draw_circle(Vector2(x, r.end.y + drop), 3.5, Color(INK, 0.9))
	var c := r.get_center()
	_eye(hud, c + Vector2(-86, -2), 15.0, VIOLET)
	_eye(hud, c + Vector2(86, -2), 15.0, VIOLET)
	hud._text("VEILED", c + Vector2(0, 9), 26, BONE)
	for st in seals:
		if st.id == "veil":
			hud.draw_rect(Rect2(c.x - 60.0, r.end.y - 9.0, 120.0 * clampf(float(st.left) / maxf(float(st.total), 0.01), 0.0, 1.0), 3.0), VIOLET)


# ---------------------------------------------------------------- the mend

## A thread of light from the healer to the ally it chants for, beads running along it, and on the healer the string of
## beads the chant tells: full when the mend lands.
static func _mend(hud: Control, duel: Duel, s: Vector2, clock: float) -> void:
	var m: Dictionary = _ask(duel, &"mend", {})
	if m.is_empty() or not is_instance_valid(m.from.node) or not is_instance_valid(m.to.node):
		return
	var from: Vector3 = (m.from.node as FighterVisual).get_clash_point() + Vector3(0, 0.35, 0)
	var to: Vector3 = (m.to.node as FighterVisual).get_clash_point() + Vector3(0, 0.2, 0)
	if duel.cam.is_position_behind(from) or duel.cam.is_position_behind(to):
		return
	var a := duel.cam.unproject_position(from)
	var b := duel.cam.unproject_position(to)
	var done := clampf(1.0 - float(m.left) / maxf(float(m.total), 0.01), 0.0, 1.0)
	var top := a.lerp(b, 0.5) - Vector2(0, 40.0 + a.distance_to(b) * 0.16)
	var pts := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		pts.append(a.lerp(top, t).lerp(top.lerp(b, t), t) + Vector2(0, 3.0 * sin(t * 14.0 - clock * 4.0)))
	hud.draw_polyline(pts, Color(INK, 0.6), 11.0, true)
	hud.draw_polyline(pts, Color(JADE, 0.35), 8.0, true)
	hud.draw_polyline(pts, JADE.lerp(Color.WHITE, 0.55), 2.5, true)
	for i in 4:
		var t := fmod(clock * 0.45 + i * 0.25, 1.0) * 20.0
		var p := pts[int(t)].lerp(pts[mini(int(t) + 1, 20)], fmod(t, 1.0))
		hud.draw_circle(p, 7.0, Color(INK, 0.7))
		hud.draw_circle(p, 5.0, JADE.lerp(Color.WHITE, 0.4))
	var n := 12
	var tall := 58.0
	for i in n:
		var ang := -PI * 0.5 + TAU * i / n
		var p := a + Vector2(cos(ang), sin(ang)) * tall
		var lit := done * n >= i + 1
		hud.draw_circle(p, 8.5, Color(INK, 0.85))
		hud.draw_circle(p, 6.0, JADE.lerp(Color.WHITE, 0.25) if lit else Color(JADE.darkened(0.55), 0.9))
	hud.draw_arc(a, tall + 14.0, -PI * 0.5, -PI * 0.5 + TAU * done, 40, JADE, 3.0, true)
	hud._text("CHANT: STRIKE THE HEALER", Vector2(clampf(a.x, 130.0, s.x - 130.0), a.y + tall + 38.0), _px(17), JADE)


# ---------------------------------------------------------------- the discs

## The flanks' discs stand in the top right corner between the name panel and the pause button, in the order the foes
## stand from left to right; a tap makes that foe the mark.
static func disc_rect(duel: Duel, i: int, s: Vector2) -> Rect2:
	var n: int = duel.others.size()
	var mine: float = _x(duel.others[i])
	var place := 0
	for k in n:
		var x := _x(duel.others[k])
		place += 1 if x < mine or (x == mine and k < i) else 0
	var from: float = Hud.strip_rect(s).end.x + 22.0
	var to := s.x - 132.0
	var pitch := minf((to - from) / maxf(n, 3), 112.0)
	var d := minf(pitch - 8.0, 92.0)
	return Rect2(to - pitch * (n - place) + 4.0, 24.0, d, d)


static func _x(o: Dictionary) -> float:
	return (o.at as Vector3).x if o.has("at") else float(o.side)


static func disc(hud: Control, duel: Duel, i: int, clock: float) -> void:
	var o: Dictionary = duel.others[i]
	var r := disc_rect(duel, i, hud.size)
	var c := r.get_center()
	var rad := r.size.x * 0.5
	var b: Dictionary = o.get("beat", {})
	var warn := float(o.tell) > 0.0
	var hp := clampf(float(o.hp) / (o.def as EnemyDef).max_hp, 0.0, 1.0)
	hud.draw_circle(c, rad, Color(INK, 0.82))
	var ring := BLOOD.lerp(EMBER, 0.45)
	hud.draw_arc(c, rad - 3.0, 0, TAU, 40, Color(0.24, 0.19, 0.19), 5.0, true)
	if hp > 0.0:
		hud.draw_arc(c, rad - 3.0, -PI * 0.5, -PI * 0.5 + TAU * hp, 40, ring, 5.0, true)
	if warn and guided(duel) and str(b.get("need", "")) != "":
		var col := tint(b)
		var now: bool = b.left <= duel.group.window_of(b)
		hud.draw_circle(c, rad - 7.0, Color(col, 0.28 if now else 0.1))
		var d: Vector2 = Read.DIRS[b.need]
		var half := rad * (0.5 + (0.08 * _pulse(clock, 30.0) if now else 0.0))
		Read.brush(hud, c - d * half, c + d * half, rad * 0.32, col if now else Color(col, 0.75), 0.0)
	else:
		if warn:
			# No guide: only that a blow is coming.
			hud.draw_circle(c, rad - 7.0, Color(BLOOD, 0.35 + 0.25 * _pulse(clock, 16.0)))
		glyph(hud, str(o.get("role", "")), c, rad * 0.46, BONE)
	var full: String = (o.def as EnemyDef).display_name
	var name := full.get_slice(" ", full.get_slice_count(" ") - 1).get_slice("-", 0).to_upper()  # "Ruin Sutra-Keeper": SUTRA
	var px := _px(13) if r.size.x > 80.0 else 13
	# A long name draws in to its own disc's width, clear of the next one's.
	var wide: float = hud._face(name, px).get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	hud._text(name, Vector2(c.x, r.end.y + 17.0), px, Color(1, 1, 1, 0.85), true, minf((r.size.x + 2.0) / maxf(wide, 1.0), 1.0))
