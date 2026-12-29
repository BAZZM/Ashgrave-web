extends RefCounted
## The Tally Post's page (hunts.gd; docs/HUNTS.md): three slips to choose a hunt from, or the one in hand, and under them the
## three marked foes of the day with their contracts. The HUD's screen "board" with the tab "tally" (world_hud.gd `_part`), so the
## keyboard and the gamepad ask its `spots` as they ask a notice board's. In the east's pack.

const InkUi := preload("res://scripts/ink_ui.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const PALE := Color("#EFE7D2")

var h: Control
var _made := {}  # a slip's weapon in words: forging it again every frame would be daft


func _init(hud: Control) -> void:
	h = hud


func _hunts() -> Variant:
	return h.world.hunting()


# ---------------------------------------------------------------- where it all is

func _page() -> Rect2:
	var w := minf(h.size.x - 60.0, 1240.0)
	return Rect2((h.size.x - w) * 0.5, 16, w, h.size.y - 32.0)


func _close_at() -> Vector2:
	var p := _page()
	return Vector2(p.end.x - 34, p.position.y + 34)


func _slip(i: int) -> Rect2:
	var p := _page()
	var w := (p.size.x - 32.0) / 3.0
	return Rect2(p.position.x + i * (w + 16.0), p.position.y + 74, w, 278)


func _bill(i: int) -> Rect2:
	var s := _slip(i)
	var y := s.end.y + 48.0
	return Rect2(s.position.x, y, s.size.x, _page().end.y - y)


## The buttons of a paper: one, or two side by side.
func _button(paper: Rect2, i: int, n: int) -> Rect2:
	var w := 168.0 if n == 1 else (paper.size.x - 60.0) * 0.5
	return Rect2(paper.get_center().x - (w * n + 12.0 * (n - 1)) * 0.5 + i * (w + 12.0), paper.end.y - 58.0, w, 42)


## [words, what it does, lit]
func _slip_acts(i: int) -> Array:
	var task: Dictionary = Run.data.task
	if task.is_empty():
		return [["TAKE IT", "take", false]]
	if i != int(task.get("tier", 1)):
		return []
	if int(task.have) >= int(task.need):
		return [["HAND IT IN", "pay", true]]
	return [["DROP IT", "drop", false], ["LEAD ON", "hunt", true]]


func _bill_acts(key: String) -> Array:
	var hn: Variant = _hunts()
	if hn.held() == key:
		return [["HAND BACK", "back", false], ["LEAD ON", "marked", true]]
	if hn.down(key, hn.today()):
		return []
	return [["SIGN FOR IT", "sign", false]]


func _bills() -> Array:
	var hn: Variant = _hunts()
	var out: Array = hn.out_on(hn.today())
	if hn.held() != "" and not hn.held() in out:  # signed on another day, still to be done: it takes its own five's place
		for i in 3:
			if hn.marked().find(hn.row(hn.held())) / 5 == i:
				out[i] = hn.held()
	return out


## Every button on the page: [rect, what, which].
func _acts() -> Array:
	var out: Array = []
	for i in 3:
		var a := _slip_acts(i)
		for k in a.size():
			out.append([_button(_slip(i), k, a.size()), a[k][1], i])
	var bills := _bills()
	for i in bills.size():
		var a := _bill_acts(bills[i])
		for k in a.size():
			out.append([_button(_bill(i), k, a.size()), a[k][1], bills[i]])
	return out


func spots() -> Array:
	return _acts().map(func(a: Array) -> Vector2: return a[0].get_center()) + [_close_at()]


func turn(_step: int) -> void:
	pass


func press(pos: Vector2) -> void:
	if pos.distance_to(_close_at()) < (44.0 if Look.touch() else 30.0) or not _page().has_point(pos):
		h._close()
		return
	for a: Array in _acts():
		if h._tap(a[0], 6.0).has_point(pos):
			_do(a[1], a[2])
			return


func _do(what: String, which: Variant) -> void:
	var hn: Variant = _hunts()
	match what:
		"take":
			hn.take(which)
			h._close()
		"drop":
			hn.drop()
			h._say(hn.words("dropped"))
		"pay":
			h.world.interaction._task_talk()
			h._say("Paid. %s" % (Run.captions[-1] if not Run.captions.is_empty() else ""))
		"hunt", "marked":
			hn.lead(what)
			h._close()
		"sign":
			var no: String = hn.sign_for(which)
			if no != "":
				h._say(no)
			else:
				h._close()
		"back":
			hn.hand_back()
			h._say("Tallyman: \"Second thoughts. They're the cheaper sort.\"")
	Run.save()


# ---------------------------------------------------------------- drawing

func draw(s: Vector2) -> void:
	var p := _page()
	var hn: Variant = _hunts()
	h.draw_rect(h._whole(), Color(InkUi.INK, 0.72))
	h._text("The Tally Post", p.position + Vector2(8, 46), 38, PALE, false)
	var streak: int = hn.streak()
	var right := "%d in a row   ·   " % streak if streak > 0 else ""
	h._text("%shunts pay +%d%%" % [right, hn.extra()] if hn.extra() > 0 else "Finish what you start and the pay goes up", Vector2(p.end.x - 390.0, p.position.y + 42), 18, Color("#F2B33D"), false, 310.0)
	if h._note_age < 2.5 and h._note != "":
		h._text(h._note, Vector2(p.position.x + 398.0, p.position.y + 42), 17, PALE, false, p.size.x - 812.0)
	InkUi.seal(h, _close_at(), 24.0, "close", false, InkUi.RED)
	var y := _bill(0).position.y - 16.0
	h._text("The marked", Vector2(p.position.x + 8, y), 27, PALE, false)
	h._text("One of each sort is out today, with a lantern on its back. New faces at midnight.  %d of %d crossed off." % [hn.marked().filter(func(m: Dictionary) -> bool: return hn.beaten(m.id) > 0).size(), hn.marked().size()],
		Vector2(p.position.x + 186.0, y), 17, Color(PALE, 0.8), false, p.size.x - 200.0)
	h._paper = true
	var slips: Array = hn.slips()
	var bills := _bills()
	for i in 3:
		_draw_slip(i, slips[i])
		_draw_bill(_bill(i), bills[i])


func _draw_slip(i: int, slip: Dictionary) -> void:
	var r := _slip(i)
	var task: Dictionary = Run.data.task
	var mine: bool = not task.is_empty() and i == int(task.get("tier", 1))
	var row: Dictionary = task if mine else slip
	InkUi.slip(h, r)
	var a := 1.0 if mine or task.is_empty() else 0.4
	var ink := Color(InkUi.INK, a)
	var x := r.position.x + 22.0
	var w := r.size.x - 44.0
	var f: Dictionary = Land.FOES[row.foe]
	_face(str(row.foe), Vector2(x + 44, r.position.y + 66), 40.0, a)
	var tx := x + 102.0
	InkUi.words(h, h._font, ["EASY", "FAIR", "HARD"][i], Vector2(tx, r.position.y + 38), 17, Color(Color("#A8341F"), a))
	InkUi.words(h, h._font, str(f.name), Vector2(tx, r.position.y + 68), 26, ink, w - 102.0)
	InkUi.words(h, h._font, "Level %d,  %s" % [int(f.level), Land.region_of(row.foe)], Vector2(tx, r.position.y + 92), 17, Color(ink, 0.75 * a), w - 102.0)
	InkUi.rule(h, Vector2(x, r.position.y + 116), w)
	InkUi.words(h, h._font, "%d of %d down" % [int(task.have), int(task.need)] if mine else "Bring down %d" % int(row.need), Vector2(x, r.position.y + 146), 22, ink)
	var hn: Variant = _hunts()
	InkUi.words(h, h._font, "%d garlic,  %d Slaying XP" % [int(row.gold) if mine else hn.pay(int(row.gold)), int(int(row.xp) * Craft.XP_RATE)], Vector2(x, r.position.y + 172), 18, ink, w)
	var prize: Dictionary = row.get("prize", {})
	if not prize.is_empty():
		_prize(prize, Vector2(x, r.position.y + 196), w, a)
	var acts := _slip_acts(i)
	for k in acts.size():
		_draw_button(_button(r, k, acts.size()), acts[k])


## And what comes with the garlic: its picture and its name.
func _prize(prize: Dictionary, at: Vector2, w: float, a: float) -> void:
	var said := ""
	var col := Color(InkUi.INK, a)
	if prize.has("arms"):
		var key := "%d %d" % [int(prize.arms), int(prize.level)]
		if not _made.has(key):
			_made[key] = [_hunts().prize_text(prize), _hunts().weapon(prize).rarity]
		said = _made[key][0]
		col = Color({"uncommon": Color("#3E5B3A"), "rare": Color("#A8341F"), "epic": Color("#5E3BA8"), "legend": Color("#8A5A00")}.get(_made[key][1], InkUi.INK), a)
		InkUi.mark(h, at + Vector2(13, -1), 0.42, "moves", col)
	else:
		said = _hunts().prize_text(prize)
		var icon: Texture2D = Art.icon((prize.mats as Dictionary).keys()[0]) if prize.has("mats") else null
		if icon != null:
			h.draw_texture_rect(icon, Rect2(at + Vector2(-3, -17), Vector2(32, 32)), false, Color(1, 1, 1, a))
		else:
			InkUi.mark(h, at + Vector2(13, -1), 0.42, "build", col)
	InkUi.words(h, h._font, "and " + said, at + Vector2(36, 5), 18, col, w - 36.0)


func _draw_bill(r: Rect2, key: String) -> void:
	var hn: Variant = _hunts()
	var m: Dictionary = hn.row(key)
	var held: bool = hn.held() == key
	var done: bool = hn.down(key, hn.today()) and not held
	var shut: bool = Run.skill("slaying") < int(m.slay)
	var a := 0.45 if done else 1.0
	InkUi.slip(h, r)
	var x := r.position.x + 22.0
	var w := r.size.x - 44.0
	_face(str(m.like), Vector2(x + 44, r.position.y + 58), 40.0, a)
	InkUi.ring(h, Vector2(x + 44, r.position.y + 58), 42.0, InkUi.RED)
	var tx := x + 102.0
	InkUi.words(h, h._font, str(m.name), Vector2(tx, r.position.y + 40), 25, Color(InkUi.INK, a), w - 102.0)
	InkUi.words(h, h._font, str(m.title), Vector2(tx, r.position.y + 62), 16, Color(Color("#A8341F"), a), w - 102.0)
	InkUi.words(h, h._font, "Level %d,  %s" % [int(m.level), Land.BIOMES[hn.land_of(key)].name], Vector2(tx, r.position.y + 84), 16, Color(InkUi.INK, 0.75 * a), w - 102.0)
	var y := r.position.y + 122.0
	for line: String in h._wrap(m.did, 16, w):
		InkUi.words(h, h._font, line, Vector2(x, y), 16, Color(InkUi.INK, 0.9 * a), w)
		y += 20.0
	var foot := r.end.y - 72.0
	if done:
		InkUi.words(h, h._font, "CROSSED OFF", Vector2(r.get_center().x, r.end.y - 34.0), 26, InkUi.RED, -1.0, true)
		return
	InkUi.words(h, h._font, "%d garlic%s, a whetstone and a weapon" % [hn.bounty(key), " the first time" if hn.beaten(key) == 0 else ""], Vector2(x, foot), 17, Color("#6E4600"), w)
	if shut:
		InkUi.words(h, h._font, "Not under Slaying %d.  Yours is %d." % [int(m.slay), Run.skill("slaying")], Vector2(r.get_center().x, r.end.y - 30.0), 19, Color("#A8341F"), w, true)
		return
	var acts := _bill_acts(key)
	for k in acts.size():
		_draw_button(_button(r, k, acts.size()), acts[k])


func _draw_button(r: Rect2, act: Array) -> void:
	h._box(r, act[2])
	h._text(act[0], r.get_center() + Vector2(0, 7), 18, Color.WHITE)


## A foe's head and shoulders out of the top of a round of paper, as the tally shows them (world_hud_tally.gd `_picture`).
func _face(id: String, at: Vector2, rad: float, a: float) -> void:
	InkUi.seal(h, at, rad * 1.08, "", false, Color("#D9CDAE"), a)
	var tex: Texture2D = h.journal.picture("face_" + id, 96, true)
	if tex == null:
		InkUi.mask(h, at, rad * 0.62, "reed")
		return
	var uv := PackedVector2Array()
	var on := PackedVector2Array()
	for q: Vector2 in [Vector2(-1, -1.2), Vector2(1, -1.2)] + range(13).map(func(i: int) -> Vector2: return Vector2.from_angle(PI * i / 12.0)):
		uv.append(Vector2(q.x * 0.5 + 0.5, (q.y + 1.2) / 2.2 * 0.98))
		on.append(at + q * rad * Vector2(1.06, 1.0))
	h.draw_colored_polygon(on, Color(1, 1, 1, a), uv, tex)
