extends RefCounted

## The HUD's title and its screen while exploring (world_hud.gd): labels over figures, the place and the purse, the
## buttons, the thumb stick, the action prompt, gathering, xp pops, the banner, the quest tracker, the caption and the
## dash. Drawn every frame: the labels follow the camera and the prompt breathes.

const Look := preload("res://scripts/look.gd")
const LookUi := preload("res://scripts/look_ui.gd")
const Art := preload("res://scripts/art.gd")  # the title backdrop (ui_title_backdrop), read at run time; null when missing
## The title backdrop is kept at most this wide in memory (drawn at up to about 1180 px); 768 at Safe quality (the phone).
const BACKDROP_PX := 1024
const BACKDROP_PX_SAFE := 768
const InkUi := preload("res://scripts/ink_ui.gd")  # the cel look's seals and brush strokes
const GOLD := Color(1.0, 0.84, 0.55)
const KIND_COLORS := {"guardian": Color(1.0, 0.35, 0.25), "elite": Color(1.0, 0.65, 0.25), "lesser": Color(0.95, 0.9, 0.8)}
const KEYS := {"bag": "I", "map": "M", "skills": "K", "quests": "J"}

var h: WorldHud
## Cached layout (rebuilt when the state it comes from changes, never per frame).
var _trk: Array = []
## Where a tap rests or wakes the ember trail (set as its line is drawn).
var guide_rect := Rect2()
var job_rect := Rect2()
var _caption_rect := Rect2()
## The story's slip as it was last drawn, and its rows: [lines, width], [row, which line].
var _tale_rect := Rect2()
var _tale_of: Array = []
var _tale_rows: Array = []
var _trk_rev := -1
var _mk := {}
var _mk_rev := -1
## The layer of what stands still (`tend`), what it was last drawn from, and where the quests' lines go (`_layout`).
var _still: Control
var _still_key: Array = []
var _trk_at := Vector2(140, 520)
var _words := ""  # the ember trail's line, under them


func _init(hud: WorldHud) -> void:
	h = hud


func _moves() -> Rect2:
	if Look.cel():
		return Rect2(h.size.x - 114 - (6 if h.world.is_land else 3) * 86.0, 12, 80, 84)
	return Rect2(h.size.x - 176, 104, 126, 48)


## The clan's seal: at the end of the row beside MOVES, or under it in the fallback look.
func _clan_seal() -> Rect2:
	return Rect2(h.size.x - 114 - 7 * 86.0, 12, 80, 84) if Look.cel() else Rect2(h.size.x - 132, 160, 80, 80)


## A tap while exploring (no screen open).
func press(index: int, pos: Vector2) -> void:
	var world := h.world
	var size := h.size
	if world.get("war") != null and world.war.press(h, pos):
		return
	if (world is Overworld or Run.is_tower(world)) and h._part("mini").press(pos):
		return
	if world.get("war") == null and h._tap(_moves(), 6.0).has_point(pos):
		h.open("moves")
		return
	var bld: Variant = h._builder()
	if h._can_build():
		if world.get("war") == null and h._tap(_clan_seal()).has_point(pos) and (bld == null or not bld.active):
			h.open("clan")
			return
		if h._tap(h._buttons().build).has_point(pos):
			world.builder().toggle()
			return
		if bld != null and bld.active:
			var bar := h._build_bar()
			for i in bar.size() if Look.touch() or world.get("war") != null else 0:
				if h._tap(bar[i], 6.0).has_point(pos):
					bld.choose(bld.order()[i])
					return
			if Look.touch() and h._buttons().jump.has_point(pos):
				bld.remove()
				return
	if world.is_land and h._buttons().dash.has_point(pos):
		world.mover.try_dash()
		return
	if world.is_land and Look.touch() and h._buttons().jump.has_point(pos) and (bld == null or not bld.active):
		world.mover.press_jump()
		return
	var on_caption := pos.y > size.y * 0.72 and absf(pos.x - size.x * 0.5) < size.x * 0.3
	if _caption_rect.has_area() and not Look.touch() and Look.cel():
		on_caption = _caption_rect.has_point(pos)
	if _tale_rect.has_point(pos) and h._tale_age > 0.35:
		h.turn_tale()
		return
	if h._caption != "" and _tale_rect.size.y == 0.0 and on_caption:
		h._caption_age = 99.0
		return
	# The visible prompt is also a button while a caption is on screen.
	if not Look.touch() and world.gather_progress < 0.0 and world.prompt() != "" and LookUi.prompt_rect(size, h._font, world.prompt()).grow(12.0).has_point(pos):
		world.interact()
		return
	var b := h._buttons()
	if h._tap(b.skills).has_point(pos) and world.get("war") == null:
		h.open("skills")
	elif world.is_land and world.get("war") == null and h._tap(b.quests).has_point(pos):
		h.open("quests")
	elif world.is_land and world.get("war") == null and h._tap(b.online).has_point(pos):
		h.open("players")
	elif h._tap(b.bag).has_point(pos):
		h.open("bag")
	elif h._tap(b.map).has_point(pos):
		h.open("map")
	elif h._can_build() and bld != null and bld.active and not Look.touch() and bld.press(pos):
		return
	elif world.prompt() != "" and b.act.has_point(pos):
		world.interact()
	elif pos.x < size.x * 0.45 and h._stick_touch == -1:
		h._stick_touch = index
		h._stick_origin = pos
	elif h._look_touch == -1:
		h._look_touch = index


func draw_title(s: Vector2) -> void:
	if Look.cinder():
		var dd: Dictionary = Run.data
		var stats := "Bloodline %d     Combat %d     Total level %d" % [dd.bloodline, Run.combat_level(), Run.total_level()]
		if int(dd.loop) > 0:
			stats += "     Ascension %d" % dd.loop
		h._art_title = true
		var build := ("Build %d" % h.build) + ("" if Run.test_start == "" else "     TEST SAVE: %s" % Run.test_script().call(&"title", Run.test_start))
		if Look.cel():
			_story_title(s, stats, build)
		else:
			LookUi.title(h, s, h._font, h._clock, stats, build, Art.tex("ui_title_backdrop", BACKDROP_PX_SAFE if Look.lean() else BACKDROP_PX))
		_draw_war_button()
		return
	h.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.3))
	h._art_title = true
	var bd: Texture2D = Art.tex("ui_title_backdrop", BACKDROP_PX_SAFE if Look.lean() else BACKDROP_PX)
	var cw := minf(s.x * 0.86, s.y * 1.5)
	var ch := cw * (bd.get_height() / float(bd.get_width()) if bd != null else 0.24)
	LookUi.name_card(h, s, s.y * 0.38 - ch, cw, bd)
	h.draw_line(Vector2(s.x * 0.5 - 260, s.y * 0.4), Vector2(s.x * 0.5 + 260, s.y * 0.4), Color(GOLD.r, GOLD.g, GOLD.b, 0.6), 2.0)
	h._diamond(Vector2(s.x * 0.5, s.y * 0.4), 8.0, GOLD)
	var d: Dictionary = Run.data
	var line := "Bloodline %d     Combat %d     Total level %d" % [d.bloodline, Run.combat_level(), Run.total_level()]
	if int(d.loop) > 0:
		line += "     Ascension %d" % d.loop
	h._text(line, Vector2(s.x * 0.5, s.y * 0.48), 24, Color(1, 1, 1, 0.8))
	h._text("TAP TO BEGIN", Vector2(s.x * 0.5, s.y * 0.74), 36, Color(1, 1, 1, 0.55 + 0.45 * sin(h._clock * 3.0)))
	h._text("Build %d" % h.build, Vector2(s.x - 110 - Look.side, s.y - 30), 18, Color(1, 1, 1, 0.6))
	_draw_war_button()


## Use the existing title illustration and controls. This is still the same single save.
func _story_title(s: Vector2, stats: String, build: String) -> void:
	var cx := s.x * 0.5
	var w := minf(s.x * 0.76, s.y * 1.35)
	var name_box := LookUi.name_card(h, s, s.y * 0.015, w, null)
	var y := name_box.position.y + name_box.size.y * 0.92
	var ribbon := minf(s.x - 64.0, 560.0 if int(Run.data.loop) > 0 else 458.0)
	InkUi.stroke(h, Rect2(cx - ribbon * 0.5, y - 22, ribbon, 40), InkUi.INK, 6, 0.84, "title ")
	h._text(stats, Vector2(cx, y + 5), 20, InkUi.PAPER, true, ribbon - 58)
	var resume: bool = "wake" in Run.data.flags.get("cuts", []) or not Run.data.quests.is_empty() or Run.data.bloodline > 1 or Run.data.kills > 0 or Run.test_start != ""
	var action := "CONTINUE" if resume else "BEGIN STORY"
	var key := "Tap" if Look.touch() else "Press A" if Look.pad() else "Click or press Enter"
	var bw := clampf(s.x - 486.0, 190.0, 346.0)
	var at := Vector2(cx, s.y - 72.0)
	InkUi.stroke(h, Rect2(at.x - bw * 0.5, at.y - 36, bw, 68), InkUi.INK, 3, 0.94, "title ")
	InkUi.stroke(h, Rect2(at.x - bw * 0.5, at.y - 40, bw, 66), InkUi.RED, 5, 1.0, "title ")
	h._text(action, at + Vector2(0, 5), 30, InkUi.PAPER, true, bw - 48)
	InkUi.stroke(h, Rect2(at.x - bw * 0.5, at.y + 29, bw, 33), InkUi.INK, 3, 0.9, "title key")
	h._text(key, at + Vector2(0, 51), 20, InkUi.PAPER, true, bw - 12)
	var space := maxf(104.0, minf(324.0, cx - bw * 0.5 - 32.0))
	InkUi.stroke(h, Rect2(s.x - space - 14, s.y - 36, space, 32), InkUi.INK, 3, 0.9, "title build")
	h._text(build, Vector2(s.x - space * 0.5 - 14.0, s.y - 14.0), 16, InkUi.PAPER, true, space)


func _draw_war_button() -> void:
	if h.world.has_method("war_pick"):
		if Look.cel():
			InkUi.stroke(h, h.war_button(), InkUi.NAVY, 5, 0.95, "title ")
		else:
			h._box(h.war_button())
		h._text("WAR", h.war_button().get_center() + Vector2(0, 9), 26, Color.WHITE)
	if h.desk() != null:
		if Look.cel():
			InkUi.stroke(h, h.settings_button(), InkUi.NAVY, 3, 0.95, "title ")
		else:
			h._box(h.settings_button())
		h._text("SETTINGS", h.settings_button().get_center() + Vector2(0, 9), 26, Color.WHITE)


func draw(s: Vector2) -> void:
	var world := h.world
	if world.get("raid") != null and not world.raid.report.is_empty():
		world.raid.draw(h)  # the report stands alone
		return
	var war: Variant = world.get("war")
	var reach := 22.0 if world.is_land else 11.0
	var labels: Array[Rect2] = []
	var foes: Array[Vector3] = []  # the foes' names written so far: where, and half how wide
	var raided: bool = world.get("raid") != null and world.raid.on()  # its slip and its lines stand under the buttons
	for e in world.ents:
		var wp: Vector3 = e.pos + Vector3(0, float(e.get("height", 2.0)), 0)
		var d: float = (e.pos as Vector3).distance_to(world.hero_pos)
		if d > reach or world.cam.is_position_behind(wp):
			continue
		var deadly := false
		var col := Color(1, 1, 1, 0.8)
		if e.type == "player":
			col = Color(0.55, 0.9, 1.0)
		if e.type == "foe":
			col = KIND_COLORS.get(e.kind, Color(0.95, 0.9, 0.8))
			if e.kind == "wild":
				var told: bool = "  Lv " in e.label  # the level its name says: a sworn party's is over its kind's own
				var gap: int = (int(str(e.label).get_slice("  Lv ", 1)) if told else int(Land.FOES[e.wild].level)) - Run.combat_level()
				col = Color(1.0, 0.35, 0.3) if gap > 4 else Color(1.0, 0.6, 0.35) if told and gap > 2 else (Color(1.0, 0.85, 0.4) if gap > -3 else Color(0.5, 1.0, 0.55))
				deadly = told and gap > 4
		col.a = clampf((reach - d) / (1.5 if deadly else 4.0), 0.0, 1.0)
		var xy: Vector2 = world.cam.unproject_position(wp)
		if xy.y < 112.0 or raided and xy.y < 240.0 and xy.x > 300.0 or xy.x < 420.0 and xy.y < (190.0 if war != null else 130.0):
			continue  # never over the buttons or the lines in the corner
		if e.type == "node" and d > 3.0:
			var zone := Rect2(xy - Vector2(60, 19), Vector2(120, 24))
			var covered := false
			for taken in labels:
				if taken.intersects(zone):
					covered = true
					break
			if covered:
				continue
			labels.append(zone)
		if e.type in ["foe", "qfoe"]:
			# The names of a pair stand one over the other, not one on the other.
			var half: float = (h.text_width(e.label, 20) if Look.lean() else LookUi.font(h._font, 20).get_string_size(e.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) * 0.5
			# One that has seen the hero and is on its way shows crossed blades after its name.
			var comes: bool = e.get("seen", false)  # overworld_shots.gd
			var wide := half
			half += 22.0 if deadly or comes else 2.0
			var i := 0
			while i < foes.size():
				i += 1
				if absf(xy.x - foes[i - 1].x) < half + foes[i - 1].z and absf(xy.y - foes[i - 1].y) < 20.5:
					xy.y = foes[i - 1].y - 21.0
					i = 0  # up, and past all the others again: it only ever goes up, so this ends
			if xy.y < 112.0:
				continue
			foes.append(Vector3(xy.x, xy.y, half))
			if comes:
				InkUi.mark(h, xy + Vector2(wide + 14.0, -7.0), 0.42, "moves", Color("#FF5A4C"))
			if deadly:
				h.draw_mesh(InkUi._keep("deadly", _skull), null, Transform2D(0.0, xy - Vector2(wide + 13.0, 8.0)), Color(1, 1, 1, col.a))
		h._text(e.label, xy, 20, col)
		if e.type in ["npc", "smith"] and _marked(e.id):
			h._text("!", world.cam.unproject_position(wp) + Vector2(0, -26), 38, Color(1.0, 0.85, 0.3, col.a))

	var b := h._buttons()
	var bld: Variant = h._builder()
	if _still == null or not _still.visible:
		_layout()
		draw_still(s)

	var base := h._stick_origin if h._stick_touch != -1 else Vector2(170, s.y - 170)
	var alpha := 0.75 if h._stick_touch != -1 else 0.3
	if Look.touch():
		h.draw_arc(base, 80.0, 0, TAU, 48, Color(1, 1, 1, alpha), 3.0, true)
		h.draw_circle(base + world.stick * 80.0, 34.0, Color(1, 1, 1, alpha * 0.6))

	if world is Overworld or Run.is_tower(world):
		h._part("mini").draw()

	var prompt: String = world.prompt()
	if not Look.touch():
		# Mouse and keyboard: no thumb buttons; the key and the word, low and centred.
		if world.gather_progress >= 0.0:
			LookUi.gather(h, s, h._font, world.gather_label, world.gather_progress)
		elif prompt != "":
			LookUi.prompt(h, s, h._font, prompt, prompt == "SEALED", h._clock)
	elif prompt != "":
		var c: Vector2 = (b.act as Rect2).get_center()
		var sealed: bool = prompt == "SEALED"
		var tint := Color(1.0, 0.3, 0.25) if sealed else GOLD
		h.draw_circle(c, 85.0, Color(0, 0, 0, 0.4))
		h.draw_circle(c, 85.0, Color(tint.r, tint.g, tint.b, 0.2 + 0.1 * sin(h._clock * 5.0)))
		h.draw_arc(c, 85.0, 0, TAU, 48, tint, 4.0, true)
		h._text(prompt, c + Vector2(0, 10), 28, Color.WHITE)

	if world.gather_progress >= 0.0 and Look.touch():
		var gc: Vector2 = (b.act as Rect2).get_center()
		h.draw_circle(gc, 85.0, Color(0, 0, 0, 0.4))
		h.draw_arc(gc, 85.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(world.gather_progress, 0.0, 1.0), 48, GOLD, 8.0, true)
		h._text(world.gather_label, gc + Vector2(0, 10), 26, Color.WHITE)
	if world.get("raid") != null:
		world.raid.draw(h)
	for i in h._pops.size():
		var pp: Dictionary = h._pops[i]
		if pp.age < 0.0:
			continue
		# A loss (an arrow's "-12 health") is red: in the green of a gain it read as a reward.
		var pc := Color(1.0, 0.45, 0.4) if ": -" in str(pp.text) else Color(0.6, 1.0, 0.65)
		h._text(pp.text, Vector2(s.x * 0.5, s.y * 0.4 - pp.age * 70.0), 26, Color(pc.r, pc.g, pc.b, clampf(1.6 - pp.age, 0.0, 1.0)))
	if h._banner_age < 3.0 and h._banner != "":
		var ba := clampf(minf(h._banner_age * 2.0, 3.0 - h._banner_age), 0.0, 1.0)
		h._text(h._banner, Vector2(s.x * 0.5, s.y * 0.24), 60, Color(GOLD.r, GOLD.g, GOLD.b, ba))
	var gd: Variant = _guide()
	var detour: bool = gd != null and gd.job != ""
	var guide_w := _trk_at.y
	# A race on the fells (nab_race.gd): its clock and what is left, above the quests' lines.
	var race: Array = world.get_meta("race_lines", []) if war == null else []
	var qy := _trk_at.x - 26.0 * race.size()
	for line: String in race:
		h._text(line, Vector2(58, qy), 19, Color(1.0, 0.96, 0.82, 0.97), false, guide_w)
		qy += 26.0
	if war == null:
		if _still == null or not _still.visible:
			_draw_tracker()
		qy += _row() * _trk.size()
	# The ember trail's line (overworld_guide.gd): where the story leans, and the tap that rests or wakes the trail.
	guide_rect = Rect2()
	if gd != null and war == null:
		var gl := _words
		if gl != "":
			h._diamond(Vector2(48, qy - 5.0), 5.0, Color(1.0, 0.42, 0.1, 0.95 if gd.on else 0.4))
			h._text(gl, Vector2(58, qy), _px(15) if Look.lean() else 17 if Look.touch() else 15, Color(1.0, 0.62, 0.3, 0.95 if gd.on else 0.55), false, guide_w)
			guide_rect = h._tap(Rect2(40, qy - 18.0, 420, 24), 8.0)
	job_rect = Rect2()
	if world.is_land and (detour or not Run.data.task.is_empty()):
		var tk: Dictionary = Run.data.task
		var label := "Visit the Tally Post" if gd == null or gd.job != "smith" else "Return to the smith"
		if detour and gd.job == "marked":
			label = "Marked: %s" % gd.current().get("label", "")
		elif not tk.is_empty():
			label = "Hunt: %s %d of %d" % [Land.FOES[tk.foe].name, tk.have, tk.need]
			if gd != null:
				label = ("Collect %d garlic" % tk.gold) if int(tk.have) >= int(tk.need) else ("%s  ·  %d garlic" % [label, tk.gold])
		if gd != null:
			var action := "Story" if detour else "Track job"
			label += "     " + (action if Look.touch() else Look.keyed("[{T}] ") + action)
			job_rect = Rect2(38, 120, 426, 31)
			if detour:
				h.draw_rect(job_rect, Color(0.13, 0.055, 0.06, 0.9))
		h._text(label, Vector2(58, 141 if detour else 140), 17, GOLD if detour else Color(1, 1, 1, 0.75), false, 392 if gd != null else 518)

	if world.is_land and war == null and world.get("loot") != null:
		world.loot.draw_finds(h, qy + 22.0)
	var cap := _caption_place(s, b)
	_tale_rect = Rect2()
	_caption_rect = Rect2()
	if not Run.tale.is_empty():
		var busy: bool = prompt != "" or world.gather_progress >= 0.0
		# With a prompt under it the slip stands higher, over the hero: wider there, so that it is lower.
		_draw_tale(s, cap if Look.touch() else {"pos": Vector2(s.x * 0.5, s.y * 0.84), "width": minf(s.x * 0.8, 1040.0) if busy else minf(s.x * 0.56, 760.0)}, busy)
	if h._caption != "":
		var col := Color(1, 0.95, 0.85, clampf(h._caption_age * 3.0, 0.0, 1.0))
		if Run.tale.is_empty():
			# Leave the complete interaction target or gathering progress visible.
			var reserve: bool = Look.cel() and not Look.touch() and (prompt != "" or world.gather_progress >= 0.0)
			var box := h._wrapped(h._caption, cap.pos, 22, col, cap.width, s.y - 140.0 if reserve else INF)
			_caption_rect = box if reserve else Rect2()
		else:  # a notice beside the story: small, under the buttons
			h._wrapped(h._caption, Vector2(s.x * 0.56, 124.0 + h._wrap(h._caption, 17, 480.0).size() * 11.5), 17, col, 480.0)
	if world.is_land and war == null:
		_draw_dash(b.dash)
	# The trail runs off the screen (behind the camera, or to a side): an ember arrowhead at the edge, toward it.
	var cue: Variant = gd.cue() if gd != null and war == null else null
	if cue != null and world.get("cam") != null:
		var cam: Camera3D = world.cam
		var behind := cam.is_position_behind(cue)
		var sp := cam.unproject_position(cue)
		var mid := s * 0.5
		if behind:
			sp = mid - (sp - mid)
		if behind or not Rect2(s * 0.08, s * 0.84).has_point(sp):
			var dir := (sp - mid).normalized() if sp.distance_to(mid) > 1.0 else Vector2.DOWN
			if behind and absf(dir.y) > 0.8:
				dir = Vector2(signf(dir.x) if dir.x != 0.0 else 1.0, 0.35).normalized()
			var at := mid + Vector2(dir.x * s.x * 0.4, dir.y * s.y * 0.36)
			if Look.touch():  # clear of the stick and of JUMP and DASH, and large enough beside them
				var pads: Rect2 = b.jump
				if at.y > pads.position.y - 40.0:
					at.x = clampf(at.x, 320.0, pads.position.x - 44.0)
			var side := Vector2(-dir.y, dir.x)
			var k := (1.35 if Look.touch() else 1.0) + 0.12 * sin(h._clock * 4.0)
			for o in [[Color(0, 0, 0, 0.6), 1.25], [Color(1.0, 0.42, 0.1, 0.95), 1.0]]:
				var r: float = 17.0 * k * float(o[1])
				h.draw_colored_polygon(PackedVector2Array([at + dir * r, at - dir * r * 0.6 + side * r * 0.8, at - dir * r * 0.15,
						at - dir * r * 0.6 - side * r * 0.8]), o[0])
	if world.get("elflamps") != null:
		world.elflamps.draw(h)
	if world.get("hints") != null:
		world.hints.draw(h)
	if h._shots() != null:
		h._shots().draw(h)
	if bld != null and h._can_build() and war == null:
		bld.wheel.draw(h)


## The sign before the name of a foe far over the hero's level (told by its shape as well as by the name's red).
static func _skull(pen: InkUi.Pen) -> void:
	for coat: Array in [[1.6, InkUi.INK], [0.0, Color("#FF5A4C")]]:
		pen.poly(InkUi._circle(Vector2(0, -2), 7.0 + coat[0]), coat[1])
		pen.poly(PackedVector2Array([Vector2(-4.0 - coat[0], 2), Vector2(4.0 + coat[0], 2), Vector2(3.4 + coat[0], 8.0 + coat[0]), Vector2(-3.4 - coat[0], 8.0 + coat[0])]), coat[1])
	for x in [-2.8, 2.8]:
		pen.poly(InkUi._circle(Vector2(x, -1.5), 2.0), InkUi.INK)
	pen.poly(PackedVector2Array([Vector2(-0.6, 4), Vector2(0.6, 4), Vector2(0.6, 8), Vector2(-0.6, 8)]), InkUi.INK)


## The part of the screen that stands still: the place and the purse, the seals along the top, the keys along the foot, the
## quests' lines. In the cel look on the desktop tier it lies on a layer of its own (`tend`); else it is drawn with the rest.
func draw_still(s: Vector2) -> void:
	var world := h.world
	var war: Variant = world.get("war")
	if Look.cel() and war == null:
		InkUi.stroke(h._on, Rect2(24, 14, 372, 48), InkUi.NAVY, 3)
		InkUi.stroke(h._on, Rect2(34, 62, 330 if _row() == 22.0 else 386, 58), InkUi.INK, 8, 0.72)
	elif Look.cel():
		InkUi.stroke(h._on, Rect2(24, 14, 372, 48), InkUi.NAVY, 3)
		InkUi.stroke(h._on, Rect2(34, 60, 600, 30), InkUi.INK, 8, 0.78)
	h._text(world.place_name(), Vector2(52, 52), 30, GOLD, false, 295)
	var sub := "Combat %d     Total level %d" % [Run.combat_level(), Run.total_level()]
	if not world.is_land:
		sub = "Stair %d of %d     Combat %d" % [world.tier, Run.FLOORS, Run.combat_level()] if not world.has_method("hud_sub") else world.hud_sub()
	if war != null:
		h._text(war.hud_line(), Vector2(58, 80), 18, Color.WHITE, false, 545.0)
		war.draw_hud(h)
	else:
		h._text(sub, Vector2(58, 80), _px(18), Color(1, 1, 1, 0.75), false)
		h._garlic(Vector2(68, 106), 11.0)
		h._text("%d garlic     %d %s" % [Run.data.gold, Run.data.potions, "flask" if Run.data.potions == 1 else "flasks"], Vector2(86, 110), _px(19), Color.WHITE, false, 254)
		var mr := _moves()
		if Look.cel():
			_seal(mr, "moves", "Moves", "H")
		else:
			h._box(mr)
			h._text("MOVES" if Look.touch() else "H   MOVES", mr.get_center() + Vector2(0, 7), 19, GOLD)

	var b := h._buttons()
	# War has no quests, and its J and K are blows.
	for key in (["bag", "map"] if war != null else ["bag", "map", "skills", "quests"] if world.is_land else ["bag", "map", "skills"]):
		if Look.cel():
			_seal(b[key], key, (key as String).capitalize(), KEYS[key])
			continue
		h._box(b[key])
		h._text(key.to_upper(), (b[key] as Rect2).get_center() + Vector2(0, 8), 22, Color.WHITE)
		if not Look.touch():
			h._text(KEYS[key], Vector2((b[key] as Rect2).end.x - 12, (b[key] as Rect2).position.y + 18), 13, Color(1, 1, 1, 0.55))
	if world.is_land and war == null:
		var net := "OFFLINE"
		if Online.enabled:
			net = "ONLINE %d" % (Online.count() + 1) if Online.connected else "JOINING"
		elif h._at_war():
			net = "NAME" if world.raid.on() else "JOINING"
		if Look.cel():
			_seal(b.online, "online", net.capitalize(), "", Online.connected and Online.count() > 0, 1.0 if Online.connected or h._at_war() else 0.65)
		else:
			h._box(b.online, Online.connected and Online.count() > 0)
			h._text(net, (b.online as Rect2).get_center() + Vector2(0, 8), 20, Color(0.6, 0.95, 1.0) if Online.connected else Color(1, 1, 1, 0.6))

	var bld: Variant = h._builder()
	if h._can_build():
		var on: bool = bld != null and bld.active
		if Look.cel():
			_seal(b.build, "build", "Done" if on else "Build", "B", on)
		else:
			h._box(b.build, on)
			h._text("DONE" if on else "BUILD", (b.build as Rect2).get_center() + Vector2(0, 8), 22, Color.WHITE)
			if not Look.touch():
				h._text("B", Vector2((b.build as Rect2).end.x - 12, (b.build as Rect2).position.y + 18), 13, Color(1, 1, 1, 0.55))
		if on:
			_draw_build(s, bld, b)
		elif world.get("war") == null:
			_draw_clan()


## A size of the corner's writing. A phone's screen is a third of a desktop's high, so there it is three steps larger, drawn from the same glyph
## pictures (LookUi.atlas_size): no video memory.
func _px(px: int) -> int:
	return px + 3 if Look.touch() and Look.lean() else px


func _row() -> float:
	return 25.0 if Look.touch() and Look.lean() else 22.0


## The quests' lines (tracker), on the still layer or, without one, in their turn in `draw`.
func _draw_tracker() -> void:
	var qy := _trk_at.x
	var rows_n: int = _trk.size() + int(_words != "")
	if Look.cel() and rows_n > 0:
		var wide := 480.0
		if _row() > 22.0:  # a phone's larger lines: the plate is as long as the longest, in steps (each length is a shape kept)
			for line: String in _trk + [_words]:
				wide = maxf(wide, ceilf((minf(h.text_width(line, _px(15)), _trk_at.y) + 96.0) / 40.0) * 40.0)
		InkUi.stroke(h._on, Rect2(34, qy - 21.0, wide, 12.0 + _row() * rows_n), InkUi.INK, 5, 0.6)
	for line in _trk:
		h._text(line, Vector2(58, qy), _px(15), Color(1.0, 0.9, 0.6, 0.85), false, _trk_at.y)
		qy += _row()


## Every frame, before the HUD draws: the still layer is up while the play screen is, and is drawn again only when something
## it says has changed. Drawing it afresh each frame was a third of the HUD's time (docs/PERF_BUDGET.md, "What a desktop frame costs").
func tend() -> void:
	var world := h.world
	var bld: Variant = h._builder()
	var on: bool = Look.cel() and not Look.lean() and h.screen == "" and world.started and world is Overworld and world.war == null \
			and (world.raid == null or world.raid.report.is_empty()) and (bld == null or not bld.active) and (world.clan == null or not world.clan.planting)
	if on and _still == null:
		_still = Control.new()
		_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_still.show_behind_parent = true
		_still.draw.connect(func() -> void:
			h._paper = false  # a page of paper may have been the last thing drawn, and its writing is dark
			h._on = _still
			draw_still(h.size)
			if not Look.touch():
				_draw_keys(h.size)
			_draw_tracker()
			h._on = h)
		h.add_child(_still)
	if _still == null:
		return
	if _still.visible != on:
		_still.visible = on
	if not on:
		return
	_layout()
	var key := [h.size, h.get_viewport_transform().get_scale(), world.place_name(), Run.combat_level(), Run.total_level(), Run.data.gold, Run.data.potions, Online.enabled, Online.connected, Online.count(), h._at_war(),
		world.raid != null and world.raid.on(), h._can_build(), world.clan != null, Look.touch(), Look.pad(), world.mover.dash_pip_max(), _trk_rev, _trk_at, _words != "", Run.quality_rev]
	if key != _still_key:
		_still_key = key
		_still.queue_redraw()


## The letters it was drawn with have been let go (world_hud.gd forget_glyphs): draw it again, or it would show blanks.
func stale() -> void:
	_still_key = []


## The quests' lines and where they begin: x is the first one's height, y how wide they may be.
func _layout() -> void:
	var world := h.world
	if _trk_rev != Quests.rev:
		_trk_rev = Quests.rev
		_trk = h.tracker_lines()
	var gd: Variant = _guide()
	var qy := 166.0 if world.is_land and (gd != null and gd.job != "" or not Run.data.task.is_empty()) else 140.0
	_trk_at = Vector2(qy + 26.0 * (world.get_meta("race_lines", []) as Array).size(),
		520.0 if world.get("raid") == null or not world.raid.online and world.raid.due() < 0.0 else 410.0)  # clear of what the raid says beside them
	_words = "" if gd == null or world.get("war") != null else str(gd.line())


## The ember trail; its lines step aside while raiders are about (raid.gd).
func _guide() -> Variant:
	return h.world.get("guide") if h.world.get("raid") == null or not h.world.raid.on() else null


## The names over villagers near the hero, behind an open conversation.
func draw_near_names() -> void:
	var world := h.world
	for e in world.ents:
		if e.type in ["npc", "smith"] and (e.pos as Vector3).distance_to(world.hero_pos) < 6.0:
			var wp: Vector3 = e.pos + Vector3(0, float(e.get("height", 2.0)), 0)
			if not world.cam.is_position_behind(wp):
				h._text(e.label, world.cam.unproject_position(wp), 20, Color(1, 1, 1, 0.8))


## Whether an NPC carries the "!" (cached; rebuilt when quest state changes).
func _marked(npc: String) -> bool:
	if _mk_rev != Quests.rev:
		_mk_rev = Quests.rev
		_mk.clear()
	if not _mk.has(npc):
		_mk[npc] = Quests.marker(npc) != ""
	return _mk[npc]


## Whether E turns the story's slip: there is one, and nothing stands near to act on.
func turns() -> bool:
	return not Run.tale.is_empty() and h._tale_age > 0.35 and h.screen == "" and h.world.started and h.world.prompt() == "" and h.world.gather_progress < 0.0


## The story's slip: what is said, up to three lines at once, the one to read first at the top and the brightest. Its foot stays
## where it is as they come and go.
func _draw_tale(s: Vector2, cap: Dictionary, busy: bool) -> void:
	var told: Array = h.told()
	var px := 22 if Look.touch() else 19
	var lh := px * 1.35
	if _tale_of != [told, cap.width]:
		_tale_of = [told, cap.width]
		_tale_rows.clear()
		for i in told.size():
			for row: String in h._wrap(told[i], px, cap.width):
				_tale_rows.append([row, i])
	var a := clampf(0.72 + h._tale_age, 0.0, 1.0)
	var tall := _tale_rows.size() * lh + told.size() * 6.0 + 14.0
	var foot: float = minf(cap.pos.y + 62.0, s.y - 140.0 if busy and not Look.touch() else INF)
	_tale_rect = Rect2(cap.pos.x - cap.width * 0.5 - 24.0, foot - tall, cap.width + 48.0, tall)
	if Look.cel():
		InkUi.stroke(h, _tale_rect.grow_individual(22, 0, 34, 4), InkUi.INK, 7, 0.8, "say ")
	else:
		h.draw_rect(_tale_rect, Color(0, 0, 0, 0.62))
	for i in _tale_rows.size():
		var row: Array = _tale_rows[i]
		h._text(row[0], Vector2(cap.pos.x, _tale_rect.position.y + lh * (i + 1) + 6.0 * int(row[1])), px, Color(1, 0.95, 0.85, a if int(row[1]) == 0 else 0.72))
	if Look.touch() or h.world.prompt() == "" and h.world.gather_progress < 0.0:
		h._text("go on" if Look.touch() else "%s  go on" % Look.key("E"), Vector2(_tale_rect.end.x + 8.0, foot + 4.0), 17, Color(GOLD.r, GOLD.g, GOLD.b, 0.9))


## Where the caption goes: the bottom centre, but never over the DASH button (land). It takes the
## space between the stick and DASH if that is wide enough, else it sits above DASH and its pips.
func _caption_place(s: Vector2, b: Dictionary) -> Dictionary:
	var width := minf(s.x * 0.56, 760.0)
	var pos := Vector2(s.x * 0.5, s.y * 0.84)
	if not h.world.is_land:
		return {"pos": pos, "width": width}
	var dash: Rect2 = b.dash
	var left := 270.0
	var right := dash.position.x - 16.0
	if absf(pos.x - dash.get_center().x) - width * 0.5 - 24.0 >= dash.size.x * 0.5:
		return {"pos": pos, "width": width}
	if right - left >= 360.0:
		return {"pos": Vector2((left + right) * 0.5 + 12.0, pos.y), "width": minf(width, right - left - 48.0)}
	return {"pos": Vector2(pos.x, dash.position.y - 70.0), "width": width}


## The dash button and its pips (one diamond per pip, the next one filling as it recharges).
## While building: the piece bar (its key on a keyboard), what the picked piece needs or why it cannot go there, and TAKE.
## Ink on a seal, with no outline. Drawn from a size the HUD holds already: a size of its own costs a phone 0.7 MB.
func _seal_word(word: String, at: Vector2, font_size: int, color: Color) -> void:
	var px := LookUi.atlas_size(font_size)
	var w: float = h._font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	h._on.draw_set_transform(at, 0.0, Vector2.ONE * (float(font_size) / px))
	h._on.draw_string(h._font, Vector2(-w * 0.5, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	h._on.draw_set_transform(Vector2.ZERO)


## The clan's seal. While land is being chosen, what stands in the way, or that nothing does.
func _draw_clan() -> void:
	var cl: Variant = h.world.get("clan")
	if Look.cel():
		_seal(_clan_seal(), "clan", "Clan", "C", cl != null and cl.planting)
	else:
		var c := _clan_seal().get_center()
		h._on.draw_circle(c, 35.0, Color("#0D0F1A"))
		h._on.draw_circle(c, 32.0, Color("#EFE7D2"))
		_seal_word("CLAN", c + Vector2(0, 6), 17, Color("#0D0F1A"))
		if not Look.touch():
			_seal_word("C", c + Vector2(0, 22), 12, Color("#0D0F1A", 0.6))
	if cl != null and cl.planting and Look.cel():
		var tip: String = cl.hint() + ("" if Look.touch() else Look.keyed("     {C}: back"))
		var r := Rect2(maxf(h.size.x * 0.5 - 260.0, 480.0), 104, 520, 74)
		InkUi.slip(h._on, r)
		InkUi.seal(h._on, r.position + Vector2(8, 37), 32.0, "clan", false, Color("#1B6B48") if cl.good() else InkUi.RED)
		InkUi.words(h._on, h._font, cl.status(), Vector2(r.get_center().x + 16, r.position.y + 32), 21, Color("#1B6B48") if cl.good() else Color("#A8341F"), 430, true)
		InkUi.words(h._on, h._font, tip, Vector2(r.get_center().x + 16, r.position.y + 58), 15, Color("#5A5348"), 430, true)
	elif cl != null and cl.planting:
		h._text(cl.status(), Vector2(h.size.x * 0.6, 124), 20, Color(0.6, 1.0, 0.65) if cl.good() else Color(1.0, 0.6, 0.5), true, 700.0)
		h._text(cl.hint() + ("" if Look.touch() else Look.keyed("     {C}: back")), Vector2(h.size.x * 0.6, 150), 14, Color(1, 1, 1, 0.75), true, 560.0)


func _draw_build(s: Vector2, bld: Variant, b: Dictionary) -> void:
	var bar := h._build_bar()
	var mid: float = (bar[0].position.x + bar[-1].end.x) * 0.5
	var hue := Color(0.6, 1.0, 0.65) if bld.prompt() == "PLACE" else Color(1.0, 0.6, 0.5)
	if not Look.touch() and bld.get("wheel") != null:
		# Mouse, keys and pad choose on the wheel, so the row of boxes is for fingers only.
		# Left of the MOVES card; the wheel says the same itself while it is open.
		if not bld.wheel.on:
			h._text(bld.status(), Vector2(mid - 60.0, 124), 20, hue)
			h._text("X: place     LT: take down     Hold R3, right stick: wheel     Tap R3: done" if Look.pad() else "Click: place     Drag: lay a run     Hold B or right mouse: wheel     Tap B: done", Vector2(mid - 60.0, 150), 14, Color(1, 1, 1, 0.75), true, 620.0)
	else:
		for i in bar.size():
			var id: String = bld.order()[i]
			h._box(bar[i], id == bld.pick)
			h._text(String(bld.PIECES[id].short), bar[i].get_center() + Vector2(0, 6), 15, Color.WHITE if id == bld.pick else Color(1, 1, 1, 0.7))
		if not Look.touch():
			h.world.war.fight._line(h, bld.status(), 188.0, hue)
			h.world.war.fight._line(h, Look.keyed("{E}: place     {X}: take down     1 to %d: choose     {B}: done") % bar.size(), 222.0)
			return
		h._text(bld.status(), Vector2(mid, 180), 17, hue)
		var tr: Rect2 = b.jump
		h.draw_circle(tr.get_center(), 62.0, Color(0, 0, 0, 0.4))
		h.draw_arc(tr.get_center(), 62.0, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0, true)
		h._text("TAKE", tr.get_center() + Vector2(0, 8), 22, Color.WHITE)


func _draw_dash(r: Rect2) -> void:
	var mover: Variant = h.world.mover
	if not Look.touch():
		# Mouse and keyboard: the dash pips and the key, bottom left, no button.
		var px: float = mover.dash_pips()
		var n: int = int(mover.dash_pip_max())
		for i in n:
			var pc := Vector2(52.0 + i * 22.0, h.size.y - 44.0)
			h._diamond(pc, 7.0, Color(0.25, 0.22, 0.2, 0.8))
			var fl := clampf(px - i, 0.0, 1.0)
			if fl > 0.0:
				h._diamond(pc, 7.0 * (0.4 + 0.6 * fl), Color(GOLD.r, GOLD.g, GOLD.b, 0.35 + 0.65 * fl))
		if _still == null or not _still.visible:
			_draw_keys(h.size)
		return
	if h._builder() == null or not h._builder().active:
		_draw_jump(h._buttons().jump)
	var can: bool = mover.dash_ready()
	_thumb(r, mover.dashing(), can)
	if not Look.cel() and not can and not mover.dashing():
		h.draw_rect(r, Color(0, 0, 0, 0.45))
	h._text("DASH", r.get_center() + Vector2(0, 8), 22, Color(1, 1, 1, 1.0 if can else 0.5))
	var pips: float = mover.dash_pips()
	var pmax: int = int(mover.dash_pip_max())
	for i in pmax:
		var c := Vector2(r.get_center().x + (i - (pmax - 1) * 0.5) * 22.0, r.position.y - 16.0)
		h._diamond(c, 7.0, Color(0.25, 0.22, 0.2, 0.8))
		var fill := clampf(pips - i, 0.0, 1.0)
		if fill > 0.0:
			h._diamond(c, 7.0 * (0.4 + 0.6 * fill), Color(GOLD.r, GOLD.g, GOLD.b, 0.35 + 0.65 * fill))


## The keys in words, bottom left, after the dash's pips (mouse and keyboard, or a gamepad).
func _draw_keys(s: Vector2) -> void:
	var x := 52.0 + int(h.world.mover.dash_pip_max()) * 22.0 + 4.0
	if Look.cel():
		InkUi.stroke(h._on, Rect2(x - 22, s.y - 66, 440, 42), InkUi.INK, 6, 0.78)
	else:
		h._on.draw_rect(Rect2(x - 8, s.y - 63, 400, 36), Color(0.055, 0.04, 0.05, 0.78))
	h._text("X  interact    B  dash    A  jump    START  menus" if Look.pad() else "WASD  move    E  interact    SHIFT  dash    SPACE  jump", Vector2(x, s.y - 39.0), 16, Color.WHITE, false, 384)


## The jump button (touch), above DASH. Lit in the air; dim while a jump (or the double jump) cannot start.
func _draw_jump(r: Rect2) -> void:
	var mover: Variant = h.world.mover
	var can: bool = mover.jump_ready() or mover.air_jump_ready()
	_thumb(r, mover.airborne(), can)
	if not Look.cel() and not can and not mover.airborne():
		h.draw_rect(r, Color(0, 0, 0, 0.45))
	h._text("JUMP", r.get_center() + Vector2(0, 8), 22, Color(1, 1, 1, 1.0 if can else 0.5))


## One of the round seals along the top: its sign, its name under it and, with a keyboard, its key on a scrap of paper.
func _seal(r: Rect2, sign_: String, label: String, key: String, lit := false, alpha := 1.0) -> void:
	var at := Vector2(r.get_center().x, r.position.y + 32)
	InkUi.seal(h._on, at, 30.0, sign_, lit, InkUi.NAVY, alpha)
	h._text(label, Vector2(at.x, r.end.y - 4), _px(15), Color(1, 1, 1, alpha), true, r.size.x)
	if key != "" and not Look.touch():
		InkUi.seal(h._on, at + Vector2(23, 20), 10.0, "", false, InkUi.PAPER)
		if Look.pad():
			_pad_key(key, at + Vector2(23, 20))
		else:
			InkUi.words(h._on, h._font, key, at + Vector2(19 if key != "I" else 21, 25), 13)


## The pad's button for a key, on its scrap of paper: its letters, or an arrow for the d-pad.
func _pad_key(key: String, at: Vector2) -> void:
	var name := Look.key(key)
	var way: Variant = {"D-pad up": Vector2.UP, "D-pad left": Vector2.LEFT, "D-pad right": Vector2.RIGHT, "D-pad down": Vector2.DOWN}.get(name)
	if way == null:
		InkUi.words(h._on, h._font, name, at + Vector2(0, 4 if name.length() > 1 else 5), 11 if name.length() > 1 else 13, InkUi.INK, -1.0, true)
		return
	var d: Vector2 = way
	var side := Vector2(-d.y, d.x)
	h._on.draw_colored_polygon(PackedVector2Array([at + d * 6.0, at - d * 4.0 + side * 5.5, at - d * 4.0 - side * 5.5]), InkUi.INK)


## A thumb button (DASH, JUMP): a seal in the cel look, a box before it.
func _thumb(r: Rect2, lit: bool, can: bool) -> void:
	if Look.cel():
		InkUi.seal(h, r.get_center(), r.size.x * 0.46, "", lit, InkUi.NAVY, 0.9 if can or lit else 0.45)
	else:
		h._box(r, lit)
