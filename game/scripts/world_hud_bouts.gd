extends "res://scripts/world_hud_bag.gd"
## Old Sumi's page (bouts.gd): a hung scroll for every boss he can paint, with the face of one that has been beaten and its
## five seals, and a bare sheet for one that has not. The slip says what the picked one asks and pays; its two buttons turn
## the rank and pay for the fight. The HUD's screen "store" with the tab "bouts", so keys, gamepad and touch find it as
## they find the trader's.

##
## The second strip is the last bonsai (bonsai.gd): the tree's leaves, three of which make a spar. The HUD knows this page by
## the tab "bouts" alone, so the strip turns `_tree` here and leaves the tab as it was. The eighteenth cell is the tree
## itself: picked, the SPAR button asks for the whole of it. With no three leaves chosen COPY CODE is TODAY'S CUTTING, which
## chooses the day's three (bonsai_grow.gd).

const Loot := preload("res://scripts/loot.gd")
const Bonsai := preload("res://scripts/bonsai.gd")
const Grow := preload("res://scripts/bonsai_grow.gd")
const ACROSS := 6
const SLIP := 172.0

var _line := -1
var _rank := {}  # the rank turned to, by boss: else the next one to beat
var _pics := {}
var _tree := false
var _picked: Array = []  # the leaves chosen, by letter, in order


func _ring() -> Node3D:
	return h.world.duels.bouts


## Opened: he has something else to say each time.
func come_up() -> void:
	_line = (_line + 1 + (randi() % 5 if _line < 0 else 0)) % Content.list("bouts", "patter").size()
	_rank.clear()
	_tree = false
	h.pick = ""


func _group() -> String:
	return "bonsai" if _tree else "bouts"


func _strips() -> Array:
	return [["bouts", "The ring"], ["bonsai", "Bonsai"]]


func press(pos: Vector2) -> void:
	if _tree and pos.distance_to(_close_at()) >= (44.0 if Look.touch() else 30.0):
		for i in 3:
			if _act_rect(i).has_point(pos):
				_tree_act(i)
				return _again()
		var id := _at(pos)
		if id != "":
			_take(id)
			return _again()
	super(pos)
	if h.screen == "store" and h.tab in ["bouts", "bonsai"]:
		for i in 2:
			if h._tap(_strip_rect(i)).has_point(pos):
				_tree = i == 1
		h.tab = "bouts"
		_again()


## The page is drawn anew: what changed here is nothing the still screen watches (world_hud.gd `_still_key`).
func _again() -> void:
	h._drawn_key = []
	h.queue_redraw()


## A leaf tapped: on to the three, or off them again.
func _take(id: String) -> void:
	h.pick = id
	if id == "tree":
		return
	var l: String = Bonsai.leaf(id, "id").letter
	if _picked.has(l):
		_picked.erase(l)
	elif _picked.size() < 3:
		_picked.append(l)
	else:
		h._say("Three is a tree. Tap one of them to take it off.")
	Sfx.ui("ui_open")


func _tree_act(i: int) -> void:
	var code := Bonsai.code(_picked)
	if i == 0:
		if code == "":
			_picked = Bonsai.read(Grow.daily(Grow.today()))
			h.pick = ""
			return
		if OS.has_feature("web"):
			JavaScriptBridge.eval("try{navigator.clipboard.writeText('%s')}catch(e){}" % code, true)
		else:
			DisplayServer.clipboard_set(code)
		h._say("%s. Give it to a friend: they tap the same three." % code)
		return
	var no: String = _ring().spar("moon" if i == 2 else "tree" if h.pick == "tree" else code)
	if no != "":
		h._say(no)


func buttons(id: String) -> Array:
	return [_act_rect(0), _act_rect(1), _act_rect(2)] if _tree else super(id)


func _things() -> Array:
	if _tree:
		return Bonsai.leaves().map(func(l: Dictionary) -> String: return l.id) + ["tree"]
	return _ring().rows().map(func(r: Dictionary) -> String: return r.id)


func _shown() -> String:
	return h.pick


## Both buttons are there for a boss that can be painted (desk_spots.gd and press() ask this).
func _hones(id: String) -> bool:
	return not _tree and id != "" and _ring().beaten(id)


func _verb(_id: String) -> String:
	return ""


func rank_of(id: String) -> int:
	var top: int = mini(_ring().reached(id) + 1, 5)
	return clampi(int(_rank.get(id, top)), 1, top)


## The slip's buttons: turn the rank, or fight.
func _forge(id: String, second: bool) -> void:
	if not second:
		var top: int = mini(_ring().reached(id) + 1, 5)
		if top == 1:
			h._say("Beat it once in %s, and the next rank opens." % _ring().rank_row(1).name)
			return
		_rank[id] = rank_of(id) % top + 1
		Sfx.ui("ui_open")
		h._note_age = 9.0
		_again()
		return
	var no: String = _ring().fight(id, rank_of(id))
	if no != "":
		h._say(no)


func _slip_rect() -> Rect2:
	var c := _cloth()
	return Rect2(c.position.x + 22, c.end.y - SLIP - 18, c.size.x - 44, SLIP)


func _act_rect(which := 0) -> Rect2:
	var r := _slip_rect()
	if _tree:
		return Rect2(r.end.x - 216, r.position.y + 9 + which * 53.0, 202, 47)
	return Rect2(r.end.x - 216, r.position.y + 34 + which * 62.0, 202, 52)


func _across() -> int:
	return ACROSS


func _down() -> int:
	return 3 if _tree else 2


func _cell(i: int) -> Rect2:
	var c := _cloth()
	var w := (c.size.x - 36.0) / ACROSS
	var top := c.position.y + 80
	var high := (_slip_rect().position.y - 14.0 - top) / _down()
	return Rect2(c.position.x + 18 + (i % ACROSS) * w, top + (i / ACROSS) * high, w, high)


func _draw_thing(id: String, r: Rect2) -> void:
	if _tree:
		_draw_leaf(id, r)
		return
	var known: bool = _ring().beaten(id)
	var paper := r.grow_individual(-9, -9, -9, -8)
	var at := paper.get_center()
	if id == h.pick:
		InkUi.glow(h, at, paper.size.y * 0.72)
	InkUi.slip(h, paper)
	InkUi.rod(h, paper.position, paper.size.x)
	var mid := Vector2(at.x, paper.position.y + paper.size.y * 0.41)
	var wide := minf(paper.size.x - 14.0, paper.size.y * 0.56)
	if not known:
		InkUi.words(h, h._font, "?", mid + Vector2(0, 17), 46, Color(DIM_INK, 0.35), -1.0, true)
		InkUi.words(h, h._font, "a bare sheet", Vector2(at.x, paper.end.y - 17), 14, Color(DIM_INK, 0.8), paper.size.x - 14, true)
		return
	var t := _picture(str(_ring().row(id).face))
	if t != null:
		h.draw_texture_rect(t, Rect2(mid - Vector2(wide, wide) * 0.5, Vector2(wide, wide * t.get_height() / t.get_width())), false)
	else:
		InkUi.mask(h, mid, wide * 0.3, "reed")
	InkUi.words(h, h._font, Bonsai.leaf(id, "id").short, Vector2(at.x, paper.end.y - 29), 15, InkUi.INK, paper.size.x - 8, true)
	for i in 5:
		var p := Vector2(at.x + (i - 2) * 16.0, paper.end.y - 13)
		h._diamond(p, 6.5, InkUi.INK if i < _ring().reached(id) else Color(DIM_INK, 0.45))
		h._diamond(p, 4.6, InkUi.RED if i < _ring().reached(id) else InkUi.PAPER)


## The tree in its pot: a leaf for every boss, hollow, green, or gold.
func _draw_bonsai(r: Rect2) -> void:
	var paper := r.grow_individual(-7, -6, -7, -6)
	var k := paper.size.y / 100.0
	var mid := paper.get_center()
	if h.pick == "tree":
		InkUi.glow(h, mid, paper.size.y * 0.8)
	InkUi.slip(h, paper)
	h.draw_line(mid + Vector2(7, -5) * k, mid + Vector2(-4, 7) * k, InkUi.INK, 5.0 * k, true)
	h.draw_line(mid + Vector2(-4, 5) * k, mid + Vector2(2, 19) * k, InkUi.INK, 6.0 * k, true)
	var book: Dictionary = _ring().book()
	h.draw_line(mid + Vector2(-15, 20) * k, mid + Vector2(15, 20) * k, InkUi.BRASS if book.has("leaf") else InkUi.NAVY, 7.0 * k)
	var all := Bonsai.leaves()
	for i in all.size():
		var at := mid + (Vector2(0, -20) + Vector2.from_angle(i * 2.4) * Vector2(9.3, 4.6) * sqrt(i + 0.5)) * k
		h.draw_circle(at, 4.6 * k, InkUi.INK)
		h.draw_circle(at, 3.4 * k, InkUi.BRASS if Grow.gold(book).has(all[i].letter) else Color("#4B7F45") if _ring().grown(all[i].id) else InkUi.PAPER)
	InkUi.words(h, h._font, "%d of %d gold" % [Grow.gold(book).size(), all.size()], Vector2(mid.x, paper.end.y - 10), 14, InkUi.INK, paper.size.x - 10, true)


## A leaf: its letter, its boss, and the strokes of its tell. One not grown yet is a bare twig with a letter on it, and a
## gilded one has a gold edge.
func _draw_leaf(id: String, r: Rect2) -> void:
	if id == "tree":
		_draw_bonsai(r)
		return
	var l := Bonsai.leaf(id, "id")
	var grown: bool = _ring().grown(id)
	var at := _picked.find(l.letter)
	var paper := r.grow_individual(-7, -6, -7, -6)
	var mid := paper.get_center()
	if at >= 0:
		InkUi.glow(h, mid, paper.size.y * 0.8)
	InkUi.slip(h, paper)
	if Grow.gold(_ring().book()).has(l.letter):
		h.draw_rect(paper.grow(-3), InkUi.BRASS, false, 5.0)
	InkUi.words(h, h._font, l.letter, paper.position + Vector2(12, 29), 26, InkUi.RED if at >= 0 else InkUi.INK if grown else Color(DIM_INK, 0.7))
	if at >= 0:
		InkUi.words(h, h._font, ["1st", "2nd", "3rd"][at], Vector2(paper.end.x - 34, paper.position.y + 24), 14, InkUi.RED)
	if grown:
		_strokes(l.combo, Vector2(mid.x, mid.y - 1), 11.0)
	else:
		h.draw_line(mid + Vector2(-24, 7), mid + Vector2(22, -5), Color(DIM_INK, 0.55), 3.0, true)
	InkUi.words(h, h._font, l.short if grown else "not grown", Vector2(mid.x, paper.end.y - 10), 14, InkUi.INK if grown else Color(DIM_INK, 0.8), paper.size.x - 10, true)


## A tell as the fight's own signs: a stroke the way each blow goes, a ring for a thrust, red for a heavy one, hollow for a feint.
func _strokes(combo: Array, mid: Vector2, k: float) -> void:
	for i in combo.size():
		var a: Array = combo[i]
		var c := mid + Vector2((i - (combo.size() - 1) * 0.5) * k * 2.9, 0)
		var flags: String = a[3] if a.size() > 3 else ""
		var col := InkUi.RED if "h" in flags else InkUi.INK
		if a[0] == "T":
			h.draw_arc(c, k * (1.0 if "s" in flags else 0.7), 0, TAU, 20, col, 3.0, true)
			continue
		var v: Vector2 = {"L": Vector2(1, 0.25), "R": Vector2(-1, 0.25), "O": Vector2(0.12, 1)}[a[0]] * k
		if "f" in flags:
			h.draw_line(c - v, c - v * 0.2, col, 4.0, true)
			h.draw_line(c + v * 0.3, c + v, col, 4.0, true)
		else:
			h.draw_line(c - v, c + v, col, 4.0, true)
		h.draw_circle(c + v, 4.0, col)


func _draw_tree_slip(id: String) -> void:
	var r := _slip_rect()
	InkUi.slip(h, r)
	var x := r.position.x + 20
	var y := r.position.y
	var room := r.size.x - 252.0
	var words := Grow.words()
	var code := Bonsai.code(_picked)
	var tree: bool = h.pick == "tree"
	var day: bool = code != "" and code == Grow.daily(Grow.today())
	var book: Dictionary = _ring().book()
	InkUi.words(h, h._font, "The whole tree" if tree else code if code != "" else "The last bonsai" if _picked.is_empty() else " ".join(_picked), Vector2(x, y + 38), 28, InkUi.INK, room)
	var note: String = h._note if h._note_age < 2.5 else ""
	var l := Bonsai.leaf(id, "id")
	if note != "":
		InkUi.words(h, h._font, note, Vector2(x, y + 66), 17, Color("#A8341F"), room)
	else:
		InkUi.words(h, h._font, words.tree if tree else words.hello if l.is_empty() else "%s: %s" % [l.short, l.tell] if _ring().grown(id) else "Not grown yet.", Vector2(x, y + 66), 17, InkUi.INK, room)
	InkUi.words(h, h._font, ("Sumi calls you %s." % words.name if book.has("leaf") else _ring().no_tree()) if tree else (words.done if int(book.get("cut", -1)) >= Grow.today() else words.today) if day else words.rule, Vector2(x, y + 96), 16, DIM_INK, room)
	var best: Array = Grow.best(book, "tree" if tree else code)
	if int(best[0]) >= 0:
		InkUi.words(h, h._font, "Your best: %d of %d" % best, Vector2(x, y + 126), 17, Color("#1B6B48"), room)
	else:
		InkUi.words(h, h._font, words.lend if code == "" and l.is_empty() and not tree else words.how, Vector2(x, y + 126), 16, DIM_INK, room)
	var trial := _act_rect(2)
	InkUi.stroke(h, trial, Color("#205358"), 7, 1.0, "bag ")
	h._text("CUT THE MOON", trial.get_center() + Vector2(-4, 7), 18, Color.WHITE, true, 181)
	_pair_of(["COPY CODE" if code != "" else "TODAY'S CUTTING", "WHOLE TREE" if tree else "SPAR"], [true, (_ring().no_tree() if tree else _ring().no_spar(_picked)) == ""])


## The slip's two brushed buttons: what each says, and whether it can be pressed to any use.
func _pair_of(says: Array, can: Array) -> void:
	for i in 2:
		var a := _act_rect(i)
		InkUi.stroke(h, a, (InkUi.NAVY if i == 0 else InkUi.RED) if can[i] else DIM_INK, 5 + i, 1.0, "bag ")
		h._text(says[i], a.get_center() + Vector2(-6, 7), 19 if i == 0 else 22, Color.WHITE, true, 150)


func _draw_slip(id: String) -> void:
	if _tree:
		_draw_tree_slip(id)
		return
	var r := _slip_rect()
	InkUi.slip(h, r)
	var x := r.position.x + 20
	var y := r.position.y
	var ring := _ring()
	var full := r.size.x - 40
	if id == "":
		var n: int = ring.seals()
		var who: Dictionary = ring.standing()
		var w := InkUi.words(h, h._font, "Old Sumi", Vector2(x, y + 42), 30)
		InkUi.words(h, h._font, "%d of %d seals%s" % [n, ring.rows().size() * 5, "" if who.is_empty() else "  •  he calls you %s" % who.name], Vector2(x + w + 16, y + 41), 17, Color("#A8341F") if n > 0 else DIM_INK, full - w - 16)
		InkUi.words(h, h._font, "\"%s\"" % Content.list("bouts", "patter")[maxi(_line, 0)], Vector2(x, y + 76), 17, InkUi.INK, full)
		InkUi.words(h, h._font, "%s a scroll. He paints a boss you have beaten, and the ink fights you again." % ("Tap" if Look.touch() else "Pick"), Vector2(x, y + 112), 17, DIM_INK, full)
		InkUi.words(h, h._font, "Five ranks each: harder, dearer, better paid. You pay first.", Vector2(x, y + 138), 17, DIM_INK, full)
		return
	var note: String = h._note if h._note_age < 2.5 else ""
	var row: Dictionary = ring.row(id)
	if not ring.beaten(id):
		InkUi.words(h, h._font, "A bare sheet", Vector2(x, y + 42), 30)
		InkUi.words(h, h._font, str(row.hint), Vector2(x, y + 76), 17, InkUi.INK, full)
		InkUi.words(h, h._font, "He paints only what you have had down. Beat it where it stands first.", Vector2(x, y + 112), 17, DIM_INK, full)
		return
	var room := full - 212.0
	var rank := rank_of(id)
	var k: Dictionary = ring.rank_row(rank)
	var skill: String = Craft.SKILLS[str(row.skill)].name
	var asks: int = ring.door(id, rank)
	var open: bool = Run.skill(str(row.skill)) >= asks
	InkUi.words(h, h._font, ring.called(id), Vector2(x, y + 38), 26, InkUi.INK, room)
	InkUi.words(h, h._font, "%s.  %s" % [k.name, k.note], Vector2(x, y + 63), 16, Color("#A8341F"), room)
	InkUi.words(h, h._font, "%s %d%s  %s" % [skill, asks, "." if open else " (you have %d)." % Run.skill(str(row.skill)), row.why], Vector2(x, y + 88), 16, Color("#1B6B48") if open else Color("#A8341F"), room)
	if note != "":
		InkUi.words(h, h._font, note, Vector2(x, y + 113), 17, Color("#A8341F"), room)
		return
	var pays: Array = ring.prizes(id, rank)
	for i in pays.size():
		InkUi.words(h, h._font, pays[i] + ".", Vector2(x, y + 113 + i * 24), 16, DIM_INK if i == 0 else Color("#6B3FA8"), room)
	_pair_of(["RANK  %d of 5" % rank, "FIGHT  %d" % ring.fee(id, rank)], [ring.reached(id) > 0, ring.refusal(id, rank) == ""])


## A boss's face, as the scroll's tally shows it (art/face_*.webp), fetched the first time it is wanted.
func _picture(face: String) -> Texture2D:
	if face == "":
		return null
	if _pics.has(face):
		return _pics[face]
	_pics[face] = Art.tex("face_" + face, 128)
	if _pics[face] == null and OS.has_feature("web"):
		var http := HTTPRequest.new()
		h.add_child(http)
		http.request_completed.connect(func(_result: int, code: int, _head: PackedStringArray, body: PackedByteArray) -> void:
			http.queue_free()
			var img := Image.new()
			if code == 200 and img.load_webp_from_buffer(body) == OK:
				img.resize(128, 128 * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
				img.fix_alpha_edges()
				_pics[face] = ImageTexture.create_from_image(img)
				_again())
		if http.request(str(JavaScriptBridge.eval("new URL('art/face_%s.webp', document.baseURI).href" % face, true))) != OK:
			http.queue_free()
	return _pics[face]
