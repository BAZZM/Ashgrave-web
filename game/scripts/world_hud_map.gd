extends RefCounted

## The map on the HUD (world_hud.gd, screen "map"): the land's (tap a discovered place to travel, overworld_travel.gd)
## or the tower's (its tiers and the rooms of this one); on both, the close X at the top right like every full-panel
## screen, and Quality and Unstuck left of it with a clear gap (a missed X must not free the hero).

const Look := preload("res://scripts/look.gd")
const GOLD := Color(1.0, 0.84, 0.55)
const TOWER_COLORS := {"guardian": Color(1.0, 0.3, 0.2), "elite": Color(1.0, 0.6, 0.2), "lesser": Color(0.85, 0.8, 0.7)}

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


## The gap between Unstuck and the close X (WorldHud._close_rect): taps there close the map, like the X.
const X_GAP := 70.0


## The Unstuck entry: on the map screen, left of the close X with a clear gap, so it is two taps (MAP, then UNSTUCK)
## and never on the main HUD, and a tap meant for the X does not land on it.
func _unstuck_rect() -> Rect2:
	var x := h._close_rect()
	return Rect2(x.position.x - X_GAP - 170, x.position.y, 170, x.size.y)


## The Quality entry: left of Unstuck on the map screen (two taps: MAP, then QUALITY). One tap switches
## between Full and Safe: safe applies its cheap levers at once (resolution at the next launch), Full waits for the next launch. The button names the level chosen.
func _quality_rect() -> Rect2:
	var u := _unstuck_rect()
	return Rect2(u.position.x - 20 - 230, u.position.y, 230, u.size.y)


## The hint line ("Tap ... to close") between the title and the buttons: its centre and its widest.
func _hint(title_w: float) -> Array:
	var p := h._panel()
	var a := p.position.x + 28 + title_w + 20
	var b := _quality_rect().position.x - 20
	return [Vector2((a + b) * 0.5, p.position.y + 54), b - a]


## Debug readouts on the map (the GPU texture formats) only with --debug or ?debug on the page URL.
static var _debug := -1


static func debug() -> bool:
	if _debug < 0:
		_debug = 1 if "--debug" in OS.get_cmdline_user_args() else 0
		if _debug == 0 and OS.has_feature("web"):
			var q: Variant = JavaScriptBridge.eval("(function(){var v=new URLSearchParams(location.search).get('debug');return v===null||v==='0'?'':'1'})()", true)
			_debug = 1 if q is String and q == "1" else 0
	return _debug == 1


func toggle_quality() -> void:
	var next := "full" if Run.quality_choice() == "safe" else "safe"
	Run.set_quality(next)
	Run.quality_apply(h.get_viewport())
	# In the tower there is no terrain to follow the change: free the ground and water textures here (chunks keep their own references).
	if not Run.quality_allows("textures"):
		preload("res://scripts/tex_kit.gd").clear()
	# Safe applies its cheap levers at once and the lower resolution at the next launch; Full waits for the next launch.
	h._say("Safe quality on. Lower resolution from next launch." if next == "safe" else "Full quality from next launch.")


func _do_unstuck() -> void:
	var world := h.world
	var msg := ""
	if world.is_land:
		var r: Dictionary = world.mover.manual_unstuck()
		msg = String(r.msg)
	elif world.has_method("unstuck"):
		if h._unstuck_wait > 0.0:
			msg = "Unstuck again in %d seconds." % ceili(h._unstuck_wait)
		else:
			h._unstuck_wait = WorldHud.UNSTUCK_WAIT
			Callable(world, &"unstuck").call()
			msg = "You free yourself."
	h._close()
	if msg != "":
		Run.captions.append(msg)


## A tap on the map screen. Returns false when it did nothing here, so the HUD closes the map.
func press(pos: Vector2) -> bool:
	var q := _quality_rect()
	var u := _unstuck_rect()
	if h._close_rect().has_point(pos):
		return false  # the X: the HUD closes the map
	if h._tap(q).has_point(pos):
		if h.desk() != null:
			h.desk().call("open_settings")  # the desktop build: the whole settings screen (desk_ui.gd)
		else:
			toggle_quality()
		return true
	if h._tap(u).has_point(pos):
		_do_unstuck()
		return true
	if Rect2(q.position, Vector2(u.end.x - q.position.x, q.size.y)).has_point(pos):
		return true  # the gap between the two buttons does nothing (a miss elsewhere closes the map)
	return h.world.is_land and _press_land(pos)


func _map_xform() -> Dictionary:
	var p := h._panel()
	var area := Rect2(p.position.x + 30, p.position.y + 84, p.size.x - 60, p.size.y - 110)
	var k := minf(area.size.x / (Land.X_MAX - Land.X_MIN), area.size.y / (Land.Z_MAX - Land.Z_MIN))
	var msize := Vector2(Land.X_MAX - Land.X_MIN, Land.Z_MAX - Land.Z_MIN) * k
	return {"k": k, "msize": msize, "origin": area.get_center() - msize * 0.5}


func _map_point(x: float, z: float) -> Vector2:
	var m := _map_xform()
	return m.origin + Vector2(x - Land.X_MIN, z - Land.Z_MIN) * float(m.k)


# A tap on the land map: on a discovered place it starts fast travel (or says why not).
# Returns false when the tap hit no marker, so the caller closes the map.
func _press_land(pos: Vector2) -> bool:
	var best := 34.0
	var hit := ""
	for m in h.world.travel.markers():
		var d := pos.distance_to(_map_point(m.pos.x, m.pos.y))
		if d < best:
			best = d
			hit = m.id
	if hit == "":
		return false
	var why: String = h.world.travel.request(hit)
	h._close()
	if why != "":
		Run.captions.append(why)
	return true


func _draw_unstuck() -> void:
	h._close_button(h._close_rect())
	var r := _unstuck_rect()
	h._box(r)
	h._text("UNSTUCK", r.get_center() + Vector2(0, 8), 22, Color.WHITE)
	var q := _quality_rect()
	h._box(q)
	h._text("SETTINGS" if h.desk() != null else "QUALITY: %s" % Run.quality_choice().to_upper(), q.get_center() + Vector2(0, 7), 20, Color.WHITE)
	# Which compressed texture formats this GPU has (web only; nothing elsewhere), for debugging only (--debug, ?debug).
	var gpu := Run.gpu_textures() if debug() else ""
	if gpu != "":
		# Two 18 px lines, right-aligned under the X (clear of the land map, which ends left of them).
		var pr := h._panel()
		var parts := gpu.split(": ")
		for i in parts.size():
			var line: String = parts[i] + (":" if i < parts.size() - 1 else "")
			var lw := h._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			h._text(line, Vector2(pr.end.x - 24.0 - lw, pr.position.y + 118.0 + 24.0 * i), 18, Color(1, 1, 1, 0.85), false)


func _draw_land(s: Vector2) -> void:
	var p := h._shade(s)
	h._text("THE LAND", p.position + Vector2(28, 60), 38, GOLD, false)
	var hint := _hint(238.0 if h._paper else 200.0)
	h._text(Look.tap("Tap a place to travel. Tap elsewhere to close."), hint[0], 18, Color(1, 1, 1, 0.6), true, hint[1])
	_draw_unstuck()
	var tex: ImageTexture = Overworld.build_map()
	var xf := _map_xform()
	var k: float = xf.k
	var msize: Vector2 = xf.msize
	var origin: Vector2 = xf.origin
	if h._paper:
		h.draw_rect(Rect2(origin, msize).grow(4.0), Color("#0D0F1A"))
		h._dark.append(Rect2(origin, msize))
	h.draw_texture_rect(tex, Rect2(origin, msize), false, Color(0.78, 0.72, 0.66) if Look.cinder() else Color.WHITE)
	if not h._paper:
		h.draw_rect(Rect2(origin, msize), Look.ui_text(Color(GOLD.r, GOLD.g, GOLD.b, 0.6)) if Look.cinder() else Color(GOLD.r, GOLD.g, GOLD.b, 0.6), false, 2.0)
	var at := func(x: float, z: float) -> Vector2: return origin + Vector2(x - Land.X_MIN, z - Land.Z_MIN) * k
	for label in [["Ballusbag", 0, 20, ""], ["Gibbet Wood", -140, 0, "forest"], ["Mirefen", -110, 140, "marsh"], ["The Delf", 150, 20, "quarry"],
			["Lake Aren", 126, 132, ""], ["Kingsrubble", 150, -190, "ruins"], ["Ashlands", -40, -170, "ashlands"], ["Pale Acres", 30, 110, "meadow"],
			["Toffley", 330, 62, "spa"], ["Wharrdale", 270, 10, "dale"], ["Baht'at Moor", 340, 160, "moor"]]:
		h._text(label[0], at.call(float(label[1]), float(label[2])), 15, Color(1, 1, 1, 0.9))
		if Land.HEAL.has(label[3]) and h.world.get("booky") != null:
			# BOOOKINESS under the name: blood red when booky, green when calm.
			var lv := int(Land.booky.get(label[3], 0))
			h._text(Land.BOOKY_NAMES[lv], at.call(float(label[1]), float(label[2])) + Vector2(0, 16), 11,
					Color(0.85, 0.25, 0.2).lerp(Color(0.5, 0.9, 0.45), lv / 3.0))
	var gates: Array = Land.GATES.duplicate()
	gates.sort()
	for i in gates.size():
		var a1: float = float(gates[i + 1]) if i + 1 < gates.size() else float(gates[0]) + TAU
		h.draw_arc(at.call(Land.VILLAGE.x, Land.VILLAGE.y), Land.WALL_R * k, float(gates[i]) + Land.GATE_HALF, a1 - Land.GATE_HALF, 16, Color(0.85, 0.8, 0.7, 0.8), 2.0)
	for d in Land.DISTRICTS:
		h._text(d[0], at.call(float(d[1]), float(d[2])), 11, Color(1, 1, 1, 0.6))
	h._diamond(at.call(Land.TOWER.x, Land.TOWER.y), 9.0, Color(1.0, 0.4, 0.15))
	h._text("The Ashgrave", at.call(Land.TOWER.x, Land.TOWER.y - 16.0), 15, Color(1.0, 0.6, 0.3))
	for m in h.world.travel.markers():
		var c: Vector2 = at.call(m.pos.x, m.pos.y)
		var col := GOLD if m.ok else Color(0.7, 0.7, 0.7, 0.8)
		h.draw_circle(c, 11.0, Color(0, 0, 0, 0.7))
		h.draw_arc(c, 11.0, 0.0, TAU, 20, col, 3.0)
		h.draw_circle(c, 4.5, col)
		h._text(m.label, c + Vector2(0, 28), 15, col)
	# The ember trail (overworld_guide.gd): dots along the way and a ring on the spot the story leans toward.
	var gd: Variant = h.world.get("guide")
	if gd != null:
		var pts: PackedVector2Array = gd.map_route()
		var ember := Color(1.0, 0.42, 0.1)
		var carry := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			var d := 12.0 - carry
			while d < seg:
				var q := pts[i].lerp(pts[i + 1], d / seg)
				h.draw_circle(at.call(q.x, q.y), 3.6, Color(0, 0, 0, 0.75))
				h.draw_circle(at.call(q.x, q.y), 2.4, ember)
				d += 12.0
			carry = fmod(carry + seg, 12.0)
		if pts.size() > 1:
			var g: Dictionary = gd.current()
			var gc: Vector2 = at.call(pts[pts.size() - 1].x, pts[pts.size() - 1].y)
			h.draw_arc(gc, 9.0 + 2.0 * sin(h._clock * 3.0), 0.0, TAU, 20, ember, 2.5)
			h._diamond(gc, 4.0, ember)
			h._text(str(g.label), gc + Vector2(0, -16), 14, ember)
	if h.world.get("war") != null:
		h.world.war.draw_map(h, at)
	var cl: Variant = h.world.get("clan")
	if cl != null and (cl.has() or not cl.land.rival().is_empty()):
		cl.draw_mark(h, at)
	h.draw_circle(at.call(h.world.hero_pos.x, h.world.hero_pos.z), 6.0 + sin(h._clock * 5.0), Color.WHITE)


func draw(s: Vector2) -> void:
	var world := h.world
	if world.is_land:
		_draw_land(s)
		return
	var p := h._shade(s)
	h._text("THE TOWER", p.position + Vector2(28, 60), 38, GOLD, false)
	var hint := _hint(262.0 if h._paper else 220.0)
	h._text(Look.tap("Tap to close"), hint[0], 18, Color(1, 1, 1, 0.6), true, hint[1])
	_draw_unstuck()

	for t in range(1, Run.FLOORS + 1):
		var r := Rect2(p.position.x + 28, p.end.y - 40 - t * 92.0, 250, 80)
		var open_tier := t <= int(Run.data.unlocked)
		h._box(r, t == world.tier)
		h._text(Tiers.THEMES[t].name if open_tier else "Sealed", r.position + Vector2(16, 34), 20, GOLD if open_tier else Color(1, 1, 1, 0.4), false)
		var note := "Guardian slain" if Run.data.slain.has("t%d_guardian" % t) else ("You are here" if t == world.tier else "")
		if Run.data.relics.has(t) or Run.data.relics.has(float(t)):
			note += "   Relic found"
		h._text(note.strip_edges(), r.position + Vector2(16, 62), 14, Color(1, 1, 1, 0.7), false)

	var area := Rect2(p.position.x + 320, p.position.y + 90, p.size.x - 360, p.size.y - 130)
	var bounds: Rect2 = world.rects[0]
	for r2 in world.rects:
		bounds = bounds.merge(r2)
	var k := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var off := area.get_center() - bounds.get_center() * k
	for r2 in world.rects:
		h.draw_rect(Rect2((r2 as Rect2).position * k + off, (r2 as Rect2).size * k), Color(0.35, 0.32, 0.3))
	for e in world.ents:
		var c := Vector2(e.pos.x, e.pos.z) * k + off
		match e.type:
			"foe": h._diamond(c, 9.0 if e.kind == "guardian" else 6.0, TOWER_COLORS[e.kind])
			"smith": h.draw_circle(c, 7.0, Color(1.0, 0.8, 0.3))
			"chest": h.draw_rect(Rect2(c - Vector2(6, 5), Vector2(12, 10)), Color(0.9, 0.7, 0.2))
			"relic": h._diamond(c, 6.0, Color(0.6, 0.9, 1.0))
			"brazier": h.draw_circle(c, 5.0, Color(1.0, 0.5, 0.15))
			"exit", "entry": h.draw_rect(Rect2(c - Vector2(12, 3), Vector2(24, 6)), GOLD)
	var hp := Vector2(world.hero_pos.x, world.hero_pos.z) * k + off
	if h._paper:
		h.draw_circle(hp, 11.0, Color("#0D0F1A"))
	h.draw_circle(hp, 7.0 + sin(h._clock * 5.0), Color.WHITE)
	var ly := p.end.y - 26
	h._text("Red: guardian    Orange: elite    Gold dot: smith    Blue: relic    White: you", Vector2(area.get_center().x, ly), 15, Color(1, 1, 1, 0.65), true, area.size.x)
