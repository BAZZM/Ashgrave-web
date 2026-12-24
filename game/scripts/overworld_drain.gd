extends RefCounted
## BOOOKINESS drains the colour (owner, 23 Dec 2026: "the bookier the less saturation there should be"): the whole view of
## the land is graded by the level of the region the hero stands in, from ink wash at WELL BOOKY to full colour at FUCKING
## CHILLINGGGGG. It eases over a border, and when a region's level changes under the hero the colour floods in (or out) past
## its new value and settles, so the change is seen as it happens.
## What is vivid keeps its colour in the greyest region: lanterns, a foe's red mask, spells and wind-up cues, the tower's
## flame. So the fights read the same everywhere. One 16-step colour table, rewritten only while the grade moves.
## The grade costs the browser a second screen buffer (4 MB of video on a phone), so the phone tier has a plain grey wash
## over the picture instead: one quad laid on the screen, its strength following the same number. It keeps nothing vivid.
## Loaded by overworld_sky.gd, for the land alone (halls, tower and title have their own environments).

const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")

const SAT := [0.14, 0.45, 0.78, 1.15]  # by level 0-3
const EASE := 1.6  # the grade closes this share of what is left each second
const FLOOD := 0.55  # how far past its new value a change of level swings...
const FLOOD_S := 3.0  # ...and for how long
const VIVID := Vector2(0.45, 0.72)  # chroma from which a colour starts to keep itself, and keeps itself most
const RED := Vector2(0.14, 0.32)  # and the same for a true red (red over the larger of green and blue): scarf, gates, ropes
const KEEP := 0.85
## The grey is an ink wash, not a neutral grey: indigo ink in the darks, warm paper in the lights (a sumi-e painting's two
## tones). A neutral grey made the pale stone of the Priory and Kingsrubble look like unpainted blocks.
const INK := Vector3(0.84, 0.93, 1.26)
const PAPER := Vector3(1.07, 1.0, 0.84)
const WASH := Color(0.27, 0.28, 0.32)  # the phone tier's grey, and how much of the picture it takes at no colour at all
const WASH_MOST := 0.6
const N := 16
const STEP := 1.0 / 32.0

var now := 1.0
var _shown := -1.0
var _region := ""
var _level := 0
var _flood := 0.0
var _way := 1.0
var _tex: ImageTexture3D
var _wash: MeshInstance3D
var _base := PackedVector3Array()
var _keep := PackedFloat32Array()


## `dt` seconds on; a `snap` goes straight to the region's grade (the land just loaded, a photograph).
func tick(ow: Node3D, env: Environment, biome: String, dt: float, snap := false) -> void:
	var graded := Land.HEAL.has(biome)
	var level := clampi(int(Land.booky.get(biome, 0)), 0, 3)
	var want: float = SAT[level] if graded else 1.0
	if graded and biome == _region and level != _level:
		_flood = FLOOD_S
		_way = signf(level - _level)
	_region = biome
	_level = level
	_flood = maxf(_flood - dt, 0.0)
	if _flood > 0.0:
		want = maxf(want + _way * FLOOD * _flood / FLOOD_S, 0.0)
	now = want if snap else lerpf(now, want, 1.0 - exp(-EASE * dt * (2.0 if _flood > 0.0 else 1.0)))
	if absf(now - want) < STEP * 0.5 and _flood <= 0.0:
		now = want
	var step := snappedf(now, STEP)
	var lean: bool = Look.lean()
	if step == _shown and lean == (_wash != null):
		return
	_shown = step
	if lean != (_wash != null):
		if lean:
			_wash = MeshInstance3D.new()
			_wash.mesh = QuadMesh.new()
			_wash.material_override = Mats.fresh_shaded("wash")
			_wash.material_override.render_priority = 127
			_wash.extra_cull_margin = 16384.0  # wherever the camera looks
			_wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ow.add_child(_wash)
		else:
			_wash.queue_free()
			_wash = null
	if lean:
		env.adjustment_enabled = false
		_wash.visible = step < 1.0
		(_wash.material_override as ShaderMaterial).set_shader_parameter("col", Color(WASH, (1.0 - minf(step, 1.0)) * WASH_MOST))
		return
	env.adjustment_enabled = step != 1.0
	if env.adjustment_enabled:
		_table(step)
		env.adjustment_color_correction = _tex


func _table(sat: float) -> void:
	if _base.is_empty():
		for b in N:
			for g in N:
				for r in N:
					var c := Vector3(r, g, b) / (N - 1.0)
					_base.append(c)
					var vivid := smoothstep(VIVID.x, VIVID.y, maxf(c.x, maxf(c.y, c.z)) - minf(c.x, minf(c.y, c.z)))
					_keep.append(maxf(vivid, smoothstep(RED.x, RED.y, c.x - maxf(c.y, c.z))) * KEEP)
	var layers: Array[Image] = []
	var i := 0
	for b in N:
		var px := PackedByteArray()
		px.resize(N * N * 3)
		for p in N * N:
			var c := _base[i]
			var s := lerpf(sat, 1.0, _keep[i]) if sat < 1.0 else sat
			var grey := c.x * 0.299 + c.y * 0.587 + c.z * 0.114
			var ink := INK.lerp(PAPER, smoothstep(0.22, 0.7, grey)) * grey if sat < 1.0 else Vector3(grey, grey, grey)
			var o := ink + (c - ink) * s
			px[p * 3] = clampi(roundi(o.x * 255.0), 0, 255)
			px[p * 3 + 1] = clampi(roundi(o.y * 255.0), 0, 255)
			px[p * 3 + 2] = clampi(roundi(o.z * 255.0), 0, 255)
			i += 1
		layers.append(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, px))
	if _tex == null:
		_tex = ImageTexture3D.new()
		_tex.create(Image.FORMAT_RGB8, N, N, N, false, layers)
	else:
		_tex.update(layers)
