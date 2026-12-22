extends RefCounted

## The clan's screens (docs/DECISIONS.md, 22 Dec: Medieval Ninja Magic): founding one, its page, and its vault. No boxes:
## what someone tells you is on paper that hangs at one side with the land in view, what you own is laid out on cloth, and
## what you can do is a round stamped seal, red for the main one. What is chosen has a jade glow.

const Clan := preload("res://scripts/clan.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const Brush := preload("res://scripts/brush.gd")
const INK := Color("#0D0F1A")
const CLOTH := Color("#2C3557")
const PAPER := Color("#EFE7D2")
const RED := Color("#D23A2A")
const BRASS := Color("#D9A441")
const JADE := Color("#3FE0B0")
const NAMES := ["Night Herons", "Red Thread", "Quiet Lanterns", "Iron Foxes", "Paper Crows", "Low Moon", "Slate Wolves", "Nine Bells", "Fen Shadows", "Bent Pines"]
const AMOUNTS := [1, 5, 25, 0]  # 0 = all of it

var h: WorldHud
var name := ""
var mask := 0
var cord := 0
var amount := 0
var _sure := false
## The plan pressed once: pressed again it is let go.
var _letting := -1
var _tip := ""


func _init(hud: WorldHud) -> void:
	h = hud
	name = NAMES[randi() % NAMES.size()]


func _clan() -> Variant:
	return h.world.clans()


## ---- Founding and the clan's page (screen "clan")


func _scroll() -> Rect2:
	return Rect2(44, 26, 430, h.size.y - 52)


func _go() -> Vector2:
	return Vector2(_scroll().get_center().x + 60, _scroll().end.y - 92)


func _raise() -> Vector2:
	return Vector2(_scroll().position.x + 252, _scroll().end.y - 88)


func _mend() -> Vector2:
	return Vector2(_scroll().position.x + 152, _scroll().end.y - 78)


func _plan_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 72 + i * 74, _scroll().position.y + 378)


func _quit() -> Vector2:
	return Vector2(_scroll().end.x - 66, _scroll().end.y - 78)


func _back() -> Vector2:
	return Vector2(_scroll().position.x + (62 if _clan().has() else 88), _scroll().end.y - 80)


func _mask_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 74 + i * 94, _scroll().position.y + 268)


func _cord_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 63 + i * 76, _scroll().position.y + 392)


func _another() -> Vector2:
	return Vector2(_scroll().end.x - 62, _scroll().position.y + 152)


## A key while the page is open. True when it was used: letters while a new clan is being named.
func key(event: InputEventKey) -> bool:
	if h.screen != "clan" or _clan().has() or event.keycode == KEY_ESCAPE:
		return false
	if event.keycode == KEY_BACKSPACE:
		name = name.left(-1)
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_choose_land()
	elif event.unicode >= 32:
		var more := name + char(event.unicode)
		# A space is kept while typing on; the rules trim it when the clan is founded.
		if more.length() <= Clan.NAME_MAX and (Clan.tidy(more) == more or Clan.tidy(more + "a") == more + "a" or more.ends_with(" ") and Clan.tidy(more) + " " == more):
			name = more
	return true


func press(pos: Vector2) -> void:
	if h.screen == "vault":
		_press_vault(pos)
		return
	var had := _sure
	_sure = false
	if pos.distance_to(_back()) < 44.0 or not _scroll().grow(20.0).has_point(pos):
		h._close()
		return
	if _clan().has():
		if pos.distance_to(_raise()) < 54.0:
			_did(_clan().raise_all())
		elif pos.distance_to(_mend()) < 38.0:
			_did(_clan().mend_all())
		for i in _clan().plans.count():
			if pos.distance_to(_plan_at(i)) < 30.0:
				if _letting == i:
					_did(_clan().plans.forget(i), "The plan is let go.")
				_letting = -1 if _letting == i else i
				return
		_letting = -1
		if pos.distance_to(_quit()) < 38.0:
			if had:
				h._say(_clan().leave())
				h._close()
			_sure = not had
		return
	if pos.distance_to(_another()) < 38.0:
		name = NAMES[(NAMES.find(name) + 1) % NAMES.size()]
	elif pos.distance_to(_go()) < 62.0:
		_choose_land()
	for i in Clan.MASKS.size():
		if pos.distance_to(_mask_at(i)) < 44.0:
			mask = i
	for i in Clan.CORDS.size():
		if pos.distance_to(_cord_at(i)) < 34.0:
			cord = i


func _did(no: String, done := "Paid. The walls go up while you are here.") -> void:
	h._say(no if no != "" else done)
	Sfx.ui("ui_close" if no != "" else "craft")


func _choose_land() -> void:
	if Clan.tidy(name).length() < 3:
		h._say("A name needs three letters or more")
		return
	h._close()
	_clan().start(Clan.tidy(name), Clan.MASKS[mask], Clan.CORDS.keys()[cord])


func draw(s: Vector2) -> void:
	if h.screen == "vault":
		_draw_vault(s)
		return
	h.draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.25))
	var p := _scroll()
	_paper(p)
	var mid := p.get_center().x
	if _clan().has():
		_draw_page(p, mid)
	else:
		_draw_founding(p, mid)
	_seal(_back(), 36, "BACK", 14, false)


func _draw_founding(p: Rect2, mid: float) -> void:
	_title("Found a clan", Vector2(mid, p.position.y + 78), 40, p.size.x - 70)
	var y := p.position.y
	_ink("NAME", Vector2(p.position.x + 38, y + 122), 14, Color(INK, 0.6), false)
	_ink(name + ("_" if fmod(h._clock, 1.0) < 0.5 and not Look.touch() else ""), Vector2(p.position.x + 38, y + 160), 27, INK, false, 280)
	_stroke(Vector2(p.position.x + 36, y + 172), Vector2(p.end.x - 112, y + 172), 3.0)
	_seal(_another(), 30, "OTHER", 12, false)
	_ink("MASK", Vector2(p.position.x + 38, y + 214), 14, Color(INK, 0.6), false)
	for i in Clan.MASKS.size():
		var c := _mask_at(i)
		if i == mask:
			_glow(c, 43)
		h.draw_circle(c, 39, INK)
		h.draw_circle(c, 36, Color("#D8CDB2"))
		draw_mask(Clan.MASKS[i], c, 25.0)
	_ink("CORD", Vector2(p.position.x + 38, y + 344), 14, Color(INK, 0.6), false)
	for i in Clan.CORDS.size():
		var c := _cord_at(i)
		if i == cord:
			_glow(c, 28)
		h.draw_circle(c, 25, INK)
		h.draw_circle(c, 22, Clan.CORDS.values()[i])
	var note: String = h._note if h._note_age < 2.5 and h._note != "" else "Free: one square of land, 20 metres a side, with a fence, a gate and a small vault."
	_lines(note, Vector2(p.position.x + 38, y + 450), 17, p.size.x - 76)
	_seal(_go(), 58, "CHOOSE LAND", 17, true)


func _draw_page(p: Rect2, mid: float) -> void:
	var st: Dictionary = _clan().state()
	_title(st.name, Vector2(mid, p.position.y + 78), 40, p.size.x - 70)
	var c := Vector2(p.position.x + 92, p.position.y + 160)
	h.draw_circle(c, 52, INK)
	h.draw_circle(c, 49, Clan.CORDS[st.cord])
	h.draw_circle(c, 40, PAPER)
	draw_mask(st.mask, c, 27.0)
	var x := p.position.x + 168
	_ink(Clan.STAGES[clampi(int(st.stage), 0, 3)], Vector2(x, p.position.y + 146), 25, INK, false)
	var n: int = st.claims.size()
	_ink("%d square%s of land" % [n, "" if n == 1 else "s"], Vector2(x, p.position.y + 174), 17, Color(INK, 0.8), false)
	_ink("Vault: %d of %d" % [Clan.stored(st), Clan.room(st)], Vector2(x, p.position.y + 198), 17, Color(INK, 0.8), false)
	var top := p.position.y + 246
	_ink("WALLS", Vector2(p.position.x + 38, top), 14, Color(INK, 0.6), false)
	_stroke(Vector2(p.position.x + 36, top + 10), Vector2(p.end.x - 40, top + 10), 2.0)
	var job: Dictionary = _clan().next_job()
	var mend: Dictionary = _clan().mending()
	var stage := int(st.stage)
	var told: Array = []
	if job.left > 0:
		told.append("%s next, %d to go: %s" % [String(Clan.TIERS[stage + 1].name).capitalize(), job.left, _clan().words(job.cost)])
		var held: Array = []
		for id in Clan.TIERS[stage + 1].cost:
			held.append("%d %s" % [int(st.vault.items.get(id, 0)), _label(id)])
		told.append("In the vault: " + ", ".join(held))
	else:
		told.append("Stone all round. Nothing stronger is known yet.")
	if mend.left > 0:
		var pay: String = _clan().words(mend.cost)
		told.append("%d damaged: %s to mend" % [mend.left, pay if pay != "" else "free"])
	for line in told:
		top += 26
		_ink(line, Vector2(p.position.x + 38, top + 10), 16, INK, false, p.size.x - 76)
	if _clan().plans.count() > 0:
		for i in _clan().plans.count():
			_seal(_plan_at(i), 27, "GO?" if _letting == i else "PLAN %d" % (i + 1), 12, _letting == i)
	else:
		_lines("No plans yet. Hold B on something you built: TAKE, then PLAN.", Vector2(p.position.x + 38, p.position.y + 378), 15, p.size.x - 76)
	var y := p.position.y + 456
	_ink("VAULT LOG", Vector2(p.position.x + 38, y - 24), 14, Color(INK, 0.6), false)
	_stroke(Vector2(p.position.x + 36, y - 14), Vector2(p.end.x - 40, y - 14), 2.0)
	y += 10
	if st.log.is_empty():
		_ink("Nothing has been put in or taken yet.", Vector2(p.position.x + 38, y), 16, Color(INK, 0.7), false)
	for i in mini(st.log.size(), 2):
		var l: Array = st.log[-1 - i]
		var who: String = l[1] if l[2] == "robbed" else st.members.get(l[1], {}).get("name", "Someone")
		_ink("%s %s %d %s" % [who, {"put": "put in", "built": "built with", "robbed": "stole"}.get(l[2], "took"), l[4], _label(l[3])], Vector2(p.position.x + 38, y), 16, Color(INK, 0.85) if l[2] not in ["take", "robbed"] else Color("#9A2418"), false, p.size.x - 76)
		y += 24
	_seal(_raise(), 50, "RAISE WALLS", 16, job.left > 0)
	_seal(_mend(), 34, "MEND", 14, false)
	_seal(_quit(), 34, "SURE?" if _sure else "LEAVE", 13, _sure)
	var note := "Give up the land? Your goods come back." if _sure else "Let plan %d go? Press it again." % (_letting + 1) if _letting >= 0 else h._note if h._note_age < 2.5 else ""
	if note != "":
		_ink(note, Vector2(mid, _raise().y - 64), 15, INK, true, p.size.x - 60)


## ---- The vault (screen "vault"): goods and how many, laid out on cloth, and the bag on paper beside it


func _cloth() -> Rect2:
	return Rect2(48, 40, h.size.x * 0.56, h.size.y - 80)


func _bag() -> Rect2:
	return Rect2(h.size.x * 0.56 + 84, 60, h.size.x * 0.44 - 130, h.size.y - 222)


func _spots(r: Rect2, cell: float) -> int:
	return maxi(int((r.size.x - 50.0) / cell), 1)


func _spot(r: Rect2, cell: float, i: int) -> Vector2:
	var cols := _spots(r, cell)
	var pad := (r.size.x - cols * cell) * 0.5
	return r.position + Vector2(pad + (i % cols + 0.5) * cell, 104 + (floorf(float(i) / cols) + 0.5) * cell)


func _amount_at(i: int) -> Vector2:
	return Vector2(_bag().position.x + 40 + i * 78, h.size.y - 78)


func _held(vault: bool) -> Array:
	var out: Array = []
	for id in Craft.MATS:
		if (int(_clan().state().vault.items.get(id, 0)) if vault else Run.mat(id)) > 0:
			out.append(id)
	return out


func _label(id: String) -> String:
	return Craft.MATS[id].name if Craft.MATS.has(id) else id


func _press_vault(pos: Vector2) -> void:
	if not _clan().has() or pos.distance_to(_shut()) < 40.0:
		h._close()
		return
	for i in AMOUNTS.size():
		if pos.distance_to(_amount_at(i)) < 36.0:
			amount = i
			return
	for vault in [true, false]:
		var hit := _under(pos, vault)
		if hit != "":
			var n: int = AMOUNTS[amount] if AMOUNTS[amount] > 0 else 1 << 30
			var no: String = _clan().move(hit, n, not vault)
			h._say(no)
			Sfx.ui("ui_close" if no != "" else "coin")
			return


func _under(pos: Vector2, vault: bool) -> String:
	var r := _cloth() if vault else _bag()
	var list := _held(vault)
	for i in list.size():
		if Rect2(_spot(r, 78.0, i) - Vector2(36, 36), Vector2(72, 72)).has_point(pos):
			return list[i]
	return ""


func _shut() -> Vector2:
	return Vector2(h.size.x - 92, h.size.y - 78)


func _draw_vault(s: Vector2) -> void:
	h.draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.45))
	if not _clan().has():
		return
	var st: Dictionary = _clan().state()
	var cl := _cloth()
	_hang(cl, CLOTH, Clan.CORDS[st.cord])
	_title("Clan vault", cl.position + Vector2(cl.size.x * 0.5, 62), 34, cl.size.x - 80, PAPER)
	_ink("%d of %d" % [Clan.stored(st), Clan.room(st)], cl.position + Vector2(cl.size.x * 0.5, 88), 16, Color(PAPER, 0.75), true)
	var bag := _bag()
	_paper(bag)
	_title("Your bag", bag.position + Vector2(bag.size.x * 0.5, 66), 28, bag.size.x - 60)
	var mouse := h.get_viewport().get_mouse_position()
	_tip = ""
	for vault in [true, false]:
		var r := cl if vault else bag
		var list := _held(vault)
		var on := "" if Look.touch() else _under(mouse, vault)
		for i in list.size():
			var c := _spot(r, 78.0, i)
			var n: int = int(st.vault.items[list[i]]) if vault else Run.mat(list[i])
			if list[i] == on:
				_glow(c, 30)
				_tip = "%s  x%d     Click to %s" % [_label(on), n, "take" if vault else "put in"]
			# The thing alone, without the frame other screens give it: nothing here sits in a box.
			var pic: Texture2D = Art.icon(list[i])
			if pic != null:
				h.draw_texture_rect(pic, Rect2(c - Vector2(29, 29), Vector2(58, 58)), false)
			else:
				_ink(_label(list[i]), c + Vector2(0, 8), 13, PAPER if vault else INK, true, 70)
			# The count sits on the thing itself, top left.
			h._text(str(n), c + Vector2(-32, -20), 17, BRASS if vault else PAPER, false)
		if list.is_empty():
			_ink("Empty. Click things in your bag to put them in." if vault else "Nothing to put in.", r.get_center(), 17, Color(PAPER, 0.7) if vault else Color(INK, 0.7), true, r.size.x - 60)
	for i in AMOUNTS.size():
		_seal(_amount_at(i), 31, str(AMOUNTS[i]) if AMOUNTS[i] > 0 else "ALL", 17, i == amount)
	_seal(_shut(), 34, "CLOSE", 14, false)
	var foot: String = h._note if h._note_age < 2.5 and h._note != "" else _tip
	if foot != "":
		h._text(foot, Vector2(bag.get_center().x, h.size.y - 124), 17, PAPER, true, bag.size.x + 60)


## ---- Paper, cloth, ink and seals


func _ink(text: String, pos: Vector2, font_size: int, col: Color, centred := true, max_w := -1.0) -> void:
	_letters(h._font, text, pos, font_size, col, centred, max_w)


## Brush lettering is for titles; the phone tier keeps the face it already has in memory.
func _title(text: String, pos: Vector2, font_size: int, max_w: float, col := INK) -> void:
	_letters(h._font if Look.lean() else Brush.font(), text, pos, font_size, col, true, max_w)


func _letters(f: Font, text: String, pos: Vector2, font_size: int, col: Color, centred: bool, max_w: float) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var zoom := minf(1.0, max_w / w) if max_w > 0.0 and w > 0.0 else 1.0
	h.draw_set_transform(pos, 0.0, Vector2(zoom, zoom))
	h.draw_string(f, Vector2(-w * 0.5 if centred else 0.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
	h.draw_set_transform(Vector2.ZERO)


func _lines(text: String, pos: Vector2, font_size: int, width: float) -> void:
	for line in h._wrap(text, font_size, width):
		_ink(line, pos, font_size, Color(INK, 0.85), false)
		pos.y += font_size * 1.4


## A sheet with worn sides, hanging between two rods.
func _paper(r: Rect2) -> void:
	h.draw_colored_polygon(_worn(r.grow(3.0)), INK)
	h.draw_colored_polygon(_worn(r), PAPER)
	for y in [r.position.y, r.end.y]:
		h.draw_line(Vector2(r.position.x - 16, y), Vector2(r.end.x + 16, y), INK, 17.0)
		h.draw_line(Vector2(r.position.x - 13, y - 1), Vector2(r.end.x + 13, y - 1), Color("#5A3B2A"), 11.0)
		for x in [r.position.x - 18, r.end.x + 18]:
			h.draw_circle(Vector2(x, y), 10.0, INK)
			h.draw_circle(Vector2(x, y), 7.0, BRASS)


## A cloth on a rod, its foot cut in long tails and hemmed with the clan's cord.
func _hang(r: Rect2, col: Color, hem: Color) -> void:
	for pass_no in 2:
		var g := 4.0 if pass_no == 0 else 0.0
		var pts := PackedVector2Array([r.position + Vector2(-g, 0), Vector2(r.end.x + g, r.position.y)])
		var tails := 7
		for i in range(tails, -1, -1):
			var x := r.position.x + r.size.x * i / tails
			pts.append(Vector2(clampf(x, r.position.x - g, r.end.x + g) + (g if i == tails else -g if i == 0 else 0.0), r.end.y + g))
			if i > 0:
				pts.append(Vector2(x - r.size.x / tails * 0.5, r.end.y - 14.0 + g))
		h.draw_colored_polygon(pts, INK if pass_no == 0 else col)
	for x in [r.position.x + 10, r.end.x - 10]:
		h.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y - 6), hem, 4.0)
	h.draw_line(r.position + Vector2(-18, 0), Vector2(r.end.x + 18, r.position.y), INK, 17.0)
	h.draw_line(r.position + Vector2(-15, -1), Vector2(r.end.x + 15, r.position.y - 1), Color("#5A3B2A"), 11.0)


func _worn(r: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 25:
		var y := r.size.y * i / 24.0
		pts.append(r.position + Vector2(sin(y * 0.11) * 1.6 + sin(y * 0.037) * 2.4, y))
	for i in 25:
		var y := r.size.y * (1.0 - i / 24.0)
		pts.append(r.position + Vector2(r.size.x + sin(y * 0.09 + 2.0) * 1.6 + sin(y * 0.031) * 2.4, y))
	return pts


## A brush line: thick where it starts, thin where the ink runs out.
func _stroke(a: Vector2, b: Vector2, w: float) -> void:
	h.draw_colored_polygon(PackedVector2Array([a + Vector2(0, -w * 0.6), a.lerp(b, 0.3) + Vector2(0, -w * 0.5), b, a.lerp(b, 0.4) + Vector2(0, w * 0.5), a + Vector2(-3, w * 0.4)]), Color(INK, 0.8))


func _glow(c: Vector2, r: float) -> void:
	for i in 3:
		h.draw_circle(c, r + 10.0 - i * 3.0, Color(JADE, 0.18 + i * 0.1))


func _seal(c: Vector2, r: float, words: String, font_size: int, main: bool) -> void:
	var pts := PackedVector2Array()
	var rim := PackedVector2Array()
	for i in 36:
		var a := i * TAU / 36.0
		var d := Vector2.from_angle(a) * r * (1.0 + sin(a * 3.0 + c.x) * 0.018 + sin(a * 7.0 + c.y) * 0.012)
		pts.append(c + d)
		rim.append(c + d + Vector2.from_angle(a) * 3.0)
	h.draw_colored_polygon(rim, INK)
	h.draw_colored_polygon(pts, RED if main else Color("#D8CDB2"))
	h.draw_arc(c, r - 5.0, 0, TAU, 36, Color(PAPER, 0.7) if main else Color(INK, 0.35), 1.5, true)
	var rows := words.split(" ") if words.length() > 7 else PackedStringArray([words])
	if rows.size() == 3:
		rows = PackedStringArray([rows[0] + " " + rows[1], rows[2]])
	for i in rows.size():
		_ink(rows[i], c + Vector2(0, font_size * 0.36 + (i - (rows.size() - 1) * 0.5) * font_size * 1.15), font_size, PAPER if main else INK, true, r * 1.6)


## A clan's mask, in ink on whatever it is drawn on. r: half its height, about.
func draw_mask(which: String, c: Vector2, r: float) -> void:
	var at := func(list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in list:
			out.append(c + Vector2(p[0], p[1]) * r)
		return out
	match which:
		"fox":
			h.draw_colored_polygon(at.call([[-0.95, -1.05], [-0.4, -0.55], [0.4, -0.55], [0.95, -1.05], [0.85, 0.1], [0.3, 0.6], [0.0, 1.0], [-0.3, 0.6], [-0.85, 0.1]]), INK)
			for k in [-1.0, 1.0]:
				h.draw_colored_polygon(at.call([[0.15 * k, 0.12], [0.62 * k, -0.22], [0.5 * k, 0.1]]), PAPER)
				h.draw_colored_polygon(at.call([[0.78 * k, -0.75], [0.52 * k, -0.42], [0.76 * k, -0.35]]), RED)
		"helm":
			h.draw_colored_polygon(at.call([[-0.75, -0.75], [-0.4, -1.0], [0.4, -1.0], [0.75, -0.75], [0.8, 0.55], [0.0, 1.0], [-0.8, 0.55]]), INK)
			h.draw_colored_polygon(at.call([[-0.62, -0.28], [0.62, -0.28], [0.62, -0.1], [-0.62, -0.1]]), PAPER)
			h.draw_colored_polygon(at.call([[-0.07, -0.85], [0.07, -0.85], [0.07, 0.8], [-0.07, 0.8]]), BRASS)
		"reed":
			h.draw_colored_polygon(at.call([[-0.55, -0.95], [0.55, -0.95], [0.85, 0.85], [-0.85, 0.85]]), INK)
			for i in 5:
				var y := -0.62 + i * 0.32
				h.draw_line(c + Vector2(-0.6 - i * 0.05, y) * r, c + Vector2(0.6 + i * 0.05, y) * r, BRASS, 2.0)
			h.draw_colored_polygon(at.call([[-0.45, -0.14], [0.45, -0.14], [0.45, 0.02], [-0.45, 0.02]]), PAPER)
		_:
			h.draw_colored_polygon(at.call([[-0.7, -0.8], [0.0, -1.05], [0.7, -0.8], [0.78, 0.0], [0.28, 0.35], [0.0, 1.15], [-0.28, 0.35], [-0.78, 0.0]]), INK)
			for k in [-1.0, 1.0]:
				h.draw_circle(c + Vector2(0.36 * k, -0.25) * r, 0.17 * r, PAPER)
			h.draw_colored_polygon(at.call([[-0.13, 0.25], [0.13, 0.25], [0.0, 0.95]]), BRASS)
