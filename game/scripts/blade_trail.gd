extends MeshInstance3D
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there
## The streak a blade leaves in the air during a swing.
##
## A fighter feeds it the blade's two ends every frame. Between two frames the
## blade is swept in small angular steps, so the streak is a smooth arc at any
## frame rate. (Drawing one flat panel per frame, as before, made each panel as
## big as the blade's travel in that frame: huge diamonds on a fast swing near
## the camera or after a dropped frame.) Points age out by game time, so the
## streak also has the same length at 30 and at 144 frames a second, and holds
## still during a hit-stop.
##
## Vertices are in world space: the node is top-level and stays at the origin.

## Seconds of game time a point lives.
const LIFE := 0.11
## Largest turn of the blade, in degrees, between two points of the streak.
const STEP_DEG := 6.0
## Largest travel of the tip, in world units, between two points.
const STEP_DIST := 0.12
const MAX_STEPS := 24
const MAX_POINTS := 96
## The streak covers the blade from this fraction of its length out to the tip.
const INNER := 0.74
## Opacity at the tip of the newest point. It falls to nothing toward the hilt and with age.
const ALPHA := 0.6

var color := Color(1, 0.9, 0.7)

## Each point: [inner: Vector3, tip: Vector3, born: float, starts_new_streak: bool].
var _pts: Array = []
var _clock := 0.0
var _have_last := false
var _last_hilt := Vector3.ZERO
var _last_tip := Vector3.ZERO
var _im := ImmediateMesh.new()
var _drawn := false


func _init() -> void:
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# One material for every trail: the colour is in the vertices. In the cel look a crisp smear with an ink lip.
	if Mats.cel():
		material_override = Mats.shaded("fxtrail", {}, "fx|trail")
		return
	material_override = Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "vertex_color_use_as_albedo": true,
		"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "blend_mode": BaseMaterial3D.BLEND_MODE_ADD, "cull_mode": BaseMaterial3D.CULL_DISABLED})


func clear() -> void:
	_pts.clear()
	_have_last = false
	_redraw()


## Call once a frame with the blade's hilt and tip in world space. While `swinging`
## the streak grows; otherwise it only fades.
func feed(hilt: Vector3, tip: Vector3, swinging: bool, delta: float) -> void:
	_clock += delta
	if swinging:
		if _have_last:
			_sweep(_last_hilt, _last_tip, hilt, tip, delta)
		else:
			_pts.append([hilt.lerp(tip, INNER), tip, _clock, true])
		_last_hilt = hilt
		_last_tip = tip
		_have_last = true
	else:
		_have_last = false
	while not _pts.is_empty() and (_clock - float(_pts[0][2]) > LIFE or _pts.size() > MAX_POINTS):
		_pts.pop_front()
		if not _pts.is_empty():
			_pts[0][3] = true
	if _pts.is_empty() and not _drawn:
		return
	_redraw()


## Add the points between last frame's blade and this frame's, turning the blade
## about its hilt so the tip follows an arc, not a chord.
func _sweep(h0: Vector3, t0: Vector3, h1: Vector3, t1: Vector3, delta: float) -> void:
	var d0 := t0 - h0
	var d1 := t1 - h1
	var l0 := d0.length()
	var l1 := d1.length()
	if l0 < 0.001 or l1 < 0.001:
		return
	var n0 := d0 / l0
	var n1 := d1 / l1
	var turn := rad_to_deg(n0.angle_to(n1))
	var steps := clampi(ceili(maxf(turn / STEP_DEG, t0.distance_to(t1) / STEP_DIST)), 1, MAX_STEPS)
	# Opposite directions have no single arc between them; fall back to a straight blend.
	var arc := turn > 0.01 and turn < 179.0
	for k in range(1, steps + 1):
		var f := float(k) / float(steps)
		var h := h0.lerp(h1, f)
		var dir := n0.slerp(n1, f) if arc else n0.lerp(n1, f).normalized()
		var length := lerpf(l0, l1, f)
		_pts.append([h + dir * length * INNER, h + dir * length, _clock - delta * (1.0 - f), false])


func _redraw() -> void:
	_im.clear_surfaces()
	_drawn = false
	var i := 0
	var n := _pts.size()
	while i < n:
		# One strip per streak: a new swing must not join onto the end of the last one.
		var j := i + 1
		while j < n and not bool(_pts[j][3]):
			j += 1
		if j - i >= 2:
			var col := color
			var top := ALPHA
			if Mats.cel():
				col = Mats.cel_color(color)
				top = 1.0
			_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for p in range(i, j):
				var fresh := clampf(1.0 - (_clock - float(_pts[p][2])) / LIFE, 0.0, 1.0)
				_im.surface_set_color(Color(col.r, col.g, col.b, 0.0))
				_im.surface_add_vertex(_pts[p][0])
				_im.surface_set_color(Color(col.r, col.g, col.b, top * fresh))
				_im.surface_add_vertex(_pts[p][1])
			_im.surface_end()
			_drawn = true
		i = j
