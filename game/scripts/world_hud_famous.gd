extends RefCounted

## FAMOUS, a page of the scroll (world_hud_journal.gd) on the desktop tier: the best things there are to find, as prints to be
## filled in, and THE RACK, every weapon in the game by its family. In the land's pack, so the tab is there only once that has
## come. Cel look only: paper, ink and cloth (ink_ui.gd).
##
## THINGS are data/famous.json `things`: {id, name, land, quest, rumour, tale}. One not begun is a pale print with a rumour and no
## name; one under way or done has its colours, and one done is stamped and told as a tale. It is done when its quest is, or as
## `seen` says: "beaten:<foe>" or "flag!<flag>" (the flag has a value) or "way:<oddity>" (docs/WAYSIDE.md). Its picture is art/famous_<id>.webp, 240 by 142, a
## photograph of the thing in the game; without one, `face` names a picture of the tally's or `pic` any other in art/.
## HALL FOLK are who lives in the dungeon halls, each as the sign that stands by them, bare until they have been met. The list is
## data/hall_folk.json, which tools/build.py makes from the dwellers of dungeons.json: a new one hangs here by itself.
## THE RACK is read from items.json: a new weapon hangs there by itself, as a dark shape until it has once been held.

const Ink := preload("res://scripts/ink_ui.gd")
const Art := preload("res://scripts/art.gd")
const SECTIONS := ["THINGS", "THE RACK", "HALL FOLK"]
const ACROSS := 4  # prints
const DOWN := 3
const ROWS := 5  # of words on a thing's leaf
const HOOKS := 5  # weapons on one bar

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


# ---------------------------------------------------------------- what is on the page

static func things() -> Array:
	return Content.list("famous", "things")


## 2: seen it, 1: on the way to it, 0: only heard of.
static func state(t: Dictionary) -> int:
	var seen := str(t.get("seen", ""))
	var done := false
	if seen.begins_with("beaten:"):
		done = int((Run.data.tally.get("foe", {}) as Dictionary).get(seen.get_slice(":", 1), 0)) > 0
	elif seen.begins_with("flag!"):
		done = str(Run.data.flags.get(seen.get_slice("!", 1), "")) != ""
	elif seen.begins_with("way:"):
		done = seen.get_slice(":", 1) in (Run.data.get("way", {}) as Dictionary).get("done", [])
	else:
		done = bool(Quests.state(t.quest).get("done", false))
	return 2 if done else 1 if t.quest != "" and Quests.active(t.quest) else 0


static func seen() -> Array:
	return things().filter(func(t: Dictionary) -> bool: return state(t) == 2)


## The first quest to do for this one to be offered: its own, or, if that one still waits on another, that other.
static func first_quest(id: String) -> String:
	for i in 12:  # no strand of quests is longer
		if not Quests.QUESTS.has(id) or Quests.active(id) or Quests.offerable(id):
			break
		var on := id
		for c: Variant in Quests.QUESTS[id].get("requires", []):
			var one := str(c if c is String else c[0])  # a list asks for any of its own
			if one.begins_with("quest:") and not Quests.all(c, c is Array):
				on = one.get_slice(":", 1)
				break
		if on == id:
			break
		id = on
	return id


static func held(id: String) -> bool:
	return id in Run.data.inventory or (Run.data.tally.get("held", {}) as Dictionary).has(id)


## The weapons of one family, plainest first: ids.
static func rack(family: String) -> Array:
	var all: Dictionary = Items.WEAPONS if family != "ranged" else Items.RANGED
	var out: Array = all.keys().filter(func(id: String) -> bool: return family == "ranged" or all[id].family == family)
	out.sort_custom(func(a: String, b: String) -> bool: return Items.tier(a) * 100000 + int(all[a].price) < Items.tier(b) * 100000 + int(all[b].price))
	return out


static func families() -> Array:
	return Content.dict("famous", "families").keys()


static func folk() -> Array:
	return Content.list("hall_folk", "folk")


## 2: helped, 1: met (they have asked their favour), 0: not yet. dungeon_piece_dweller.gd writes both.
static func known(who: Dictionary) -> int:
	var halls: Dictionary = Run.halls()
	return 2 if (halls.get("paid", {}) as Dictionary).has(who.id) else 1 if (halls.get("met", {}) as Dictionary).has(who.id) else 0


func section() -> String:
	for s: String in SECTIONS:
		if h.pick.begins_with(s):
			return s
	return SECTIONS[0]


func _shown() -> Array:
	if section() == SECTIONS[1]:
		return rack(families()[h.page])
	return (folk() if section() == SECTIONS[2] else things()).slice(h.page * ACROSS * DOWN, (h.page + 1) * ACROSS * DOWN)


func _pages() -> int:
	return families().size() if section() == SECTIONS[1] else ceili((folk() if section() == SECTIONS[2] else things()).size() / float(ACROSS * DOWN))


## Which of those on show is pointed at.
func _at(on: Array) -> int:
	var want := h.pick.get_slice(":", 1) if h.pick.contains(":") else ""
	for i in on.size():
		if (on[i] if on[i] is String else on[i].id) == want:
			return i
	return 0


# ---------------------------------------------------------------- where it is on the page

func _sec_rect(i: int) -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 28 + i * 150, p.position.y + 88, 140, 40)


func _cell(i: int) -> Rect2:
	var p := h._panel()
	if section() == SECTIONS[1]:
		return Rect2(p.position.x + 28 + (i % HOOKS) * 148.0, p.position.y + 146 + (i / HOOKS) * 144.0, 140, 138)
	return Rect2(p.position.x + 28 + (i % ACROSS) * 186.0, p.position.y + 142 + (i / ACROSS) * 144.0, 176, 136)


func _leaf_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 372, p.position.y + 140, 340, 426)


func _button() -> Rect2:
	var r := _leaf_rect()
	return Rect2(r.position.x + 90, r.end.y - 66, 160, 42)


func press(pos: Vector2) -> void:
	for i in SECTIONS.size():
		if h._tap(_sec_rect(i), 6.0).has_point(pos):
			h.pick = SECTIONS[i]
			h.page = 0
			return
	if h._tap(h.journal._prev_rect()).has_point(pos):
		h.page = maxi(h.page - 1, 0)
		return
	if h._tap(h.journal._next_rect()).has_point(pos):
		h.page = mini(h.page + 1, _pages() - 1)
		return
	var on := _shown()
	if section() == SECTIONS[0] and h._tap(_button(), 6.0).has_point(pos):
		var to := _follow(on[_at(on)])
		if to != "":
			h.journal._guide.call(&"choose", to, h.world.get("guide"))
			return
	for i in on.size():
		if _cell(i).has_point(pos):
			h.pick = "%s:%s" % [section(), on[i] if on[i] is String else on[i].id]


func spots() -> Array:
	var out: Array = range(SECTIONS.size()).map(func(i: int) -> Vector2: return _sec_rect(i).get_center())
	var on := _shown()
	for i in on.size():
		out.append(_cell(i).get_center())
	if section() == SECTIONS[0] and _follow(on[_at(on)]) != "":
		out.append(_button().get_center())
	if h.page < _pages() - 1:
		out.append(h.journal._next_rect().get_center())
	if h.page > 0:
		out.append(h.journal._prev_rect().get_center())
	return out


## The quest the embers can lead to for this thing now, or "".
func _follow(t: Dictionary) -> String:
	if state(t) == 2 or t.quest == "":
		return ""
	var id := first_quest(t.quest)
	return id if Quests.QUESTS.has(id) and (Quests.active(id) or Quests.offerable(id)) else ""


# ---------------------------------------------------------------- drawing

func draw(p: Rect2) -> void:
	h.page = clampi(h.page, 0, _pages() - 1)
	var racks := section() == SECTIONS[1]
	for i in SECTIONS.size():
		h._box(_sec_rect(i), SECTIONS[i] == section())
		h._text(SECTIONS[i], _sec_rect(i).get_center() + Vector2(0, 6), 17, Color.WHITE)
	var on := _shown()
	var at := _at(on)
	var words := "%d of %d seen" % [seen().size(), things().size()]
	if racks:
		words = "%d of %d held" % [on.filter(func(id: String) -> bool: return held(id)).size(), on.size()]
		h._text(Content.dict("famous", "families")[families()[h.page]], Vector2(p.position.x + 500, p.position.y + 116), 22, Color.WHITE, false)
		for row in ceili(on.size() / float(HOOKS)):
			_bar(p.position + Vector2(24, 160 + row * 144.0), HOOKS * 148.0)
	var halls := section() == SECTIONS[2]
	if halls:
		words = "%d of %d met" % [folk().filter(func(w: Dictionary) -> bool: return known(w) > 0).size(), folk().size()]
	h._text(words, Vector2(p.end.x - 370, p.position.y + 116), 19, Color(1, 1, 1, 0.8), false)
	for i in on.size():
		if racks:
			_hang(on[i], _cell(i), i == at)
		elif halls:
			_post(on[i], _cell(i), i == at)
		else:
			_print(on[i], _cell(i), i == at)
	if racks:
		_weapon(on[at], _leaf_rect())
	elif halls:
		_who(on[at], _leaf_rect())
	else:
		_thing(on[at], _leaf_rect())
	h.journal.turner(h.page, _pages())


func _picture(t: Dictionary) -> Texture2D:
	if t.has("face"):
		return h.journal.picture("face_" + str(t.face), 96, true)
	return h.journal.picture(str(t.get("pic", "famous_" + str(t.id))), 240, true)


## A picture cut to fill `r`; a face stands in the middle of it on indigo.
func _show(t: Dictionary, r: Rect2, col: Color) -> void:
	h.draw_rect(r, Color("#CFC4A6"))
	var tex := _picture(t)
	if tex == null:
		Ink.mark(h, r.get_center(), 0.8, "build", Color("#8E866F"))
	elif t.has("face"):
		h.draw_rect(r, Color(Ink.NAVY, col.a))
		var side := r.size.y
		h.draw_texture_rect(tex, Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false, col)
	else:
		var tall := r.size.y / r.size.x * tex.get_width()
		h.draw_texture_rect_region(tex, r, Rect2(0, maxf(0.0, (tex.get_height() - tall) * 0.5), tex.get_width(), minf(tall, tex.get_height())), col)
	h.draw_rect(r, Ink.INK, false, 2.0)


func _print(t: Dictionary, c: Rect2, chosen: bool) -> void:
	var st := state(t)
	var pic := Rect2(c.position + Vector2(4, 4), Vector2(c.size.x - 8, 100))
	if chosen:
		h.draw_rect(pic.grow(5.0), Ink.RED)
	h.draw_rect(pic.grow(3.0), Color("#EFE7D2"))
	_show(t, pic, Color(1, 1, 1, [0.3, 0.85, 1.0][st]))
	h._text(str(t.name) if st > 0 else str(Land.BIOMES[t.land].name), Vector2(c.get_center().x, c.end.y - 8), 16, Color(1, 1, 1, 0.95 if st > 0 else 0.55), true, c.size.x)
	if st == 2:
		_tick(pic.end - Vector2(12, 12))
	elif st == 1:
		Ink.seal(h, pic.end - Vector2(12, 12), 9.0, "", false, Ink.BRASS)


func _tick(at: Vector2) -> void:
	Ink.seal(h, at, 15.0, "", false, Ink.RED)
	h.draw_polyline(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-2, 5), at + Vector2(7, -5)]), Color("#EFE7D2"), 3.0, true)


## A thing's words in rows as wide as the leaf: at most ROWS of them (tally_bot.gd holds every rumour and tale to it).
func lines(words: String) -> Array:
	return h._wrap(words, 16, _leaf_rect().size.x - 48.0)


func _thing(t: Dictionary, box: Rect2) -> void:
	var st := state(t)
	Ink.slip(h, box, 11)
	var x := box.position.x + 24.0
	var w := box.size.x - 48.0
	_show(t, Rect2(x, box.position.y + 20, w, 164), Color(1, 1, 1, [0.3, 0.85, 1.0][st]))
	var y := box.position.y + 214.0
	h._text(str(t.name) if st > 0 else "Only a rumour", Vector2(x, y), 24, Color.WHITE, false, w)
	y += 22.0
	h._text(str(t.get("where", Land.BIOMES[t.land].name)), Vector2(x, y), 15, Color(1, 1, 1, 0.6), false, w)
	y += 26.0
	for row: String in lines(str(t.tale if st == 2 else t.rumour)):
		h._text(row, Vector2(x, y), 16, Color(1, 1, 1, 0.92), false, w)
		y += 20.0
	var to := _follow(t)
	if st == 2:
		h._text("SEEN", Vector2(box.get_center().x, box.end.y - 32), 20, Color(1, 1, 1, 0.8))
	elif to != "":
		var on: bool = str(Run.data.settings.get("follow", "")) == to
		if to != t.quest:
			h._text("First: %s" % Quests.QUESTS[to].name, Vector2(box.get_center().x, box.end.y - 76), 15, Color(1, 1, 1, 0.65), true, w)
		h._box(_button(), on)
		h._text("ON IT" if on else "FOLLOW", _button().get_center() + Vector2(0, 6), 17, Color.WHITE)
	else:
		h._text("Nobody can take you there. Keep walking." if t.quest == "" else "Not yet. It will still be there.", Vector2(box.get_center().x, box.end.y - 32), 15, Color(1, 1, 1, 0.65), true, w)


## The sign that stands by somebody of a hall, on its two posts: bare while they have not been met.
func _sign(who: Dictionary, r: Rect2) -> void:
	var met := known(who) > 0
	var wood := Color("#6B4630") if met else Color("#B9AC8C")
	var line := Ink.INK if met else Color("#8E866F")
	for x: float in [0.2, 0.8]:
		h.draw_rect(Rect2(r.position.x + r.size.x * x - 5, r.position.y, 10, r.size.y), line)
		h.draw_rect(Rect2(r.position.x + r.size.x * x - 2.5, r.position.y + 3, 5, r.size.y - 5), wood)
	var board := Rect2(r.position + Vector2(0, r.size.y * 0.08), Vector2(r.size.x, r.size.y * 0.7))
	h.draw_rect(board, line)
	h.draw_rect(board.grow(-3), wood)
	h.draw_rect(board.grow(-8), Color("#EFE7D2") if met else Color("#CFC4A6"))
	if not met:
		h._text("?", board.get_center() + Vector2(0, 10), 28, Color("#8E866F"))
		return
	var rows := str(who.board if who.board != "" else who.name).split("\n" if who.board != "" else " ")
	var tall := minf((board.size.y - 20) / rows.size(), r.size.y * 0.24)
	for i in rows.size():
		h._text(rows[i], Vector2(board.get_center().x, board.get_center().y + (i - (rows.size() - 1) * 0.5) * tall + tall * 0.33), int(tall * 0.86), Color.WHITE, true, board.size.x - 24)


func _post(who: Dictionary, c: Rect2, chosen: bool) -> void:
	var st := known(who)
	var r := Rect2(c.position + Vector2(26, 4), Vector2(c.size.x - 52, 100))
	if chosen:
		Ink.glow(h, r.get_center(), 78.0)
	_sign(who, r)
	h._text(str(who.name if st > 0 else who.hall), Vector2(c.get_center().x, c.end.y - 8), 16, Color(1, 1, 1, 0.95 if st > 0 else 0.55), true, c.size.x)
	if st == 2:
		_tick(r.end - Vector2(4, 26))


## Who they are: a line of theirs, what they asked for, and their thanks once they have had it.
func _who(who: Dictionary, box: Rect2) -> void:
	var st := known(who)
	Ink.slip(h, box, 11)
	var x := box.position.x + 24.0
	var w := box.size.x - 48.0
	_sign(who, Rect2(box.get_center().x - 90, box.position.y + 18, 180, 136))
	var y := box.position.y + 186.0
	h._text(str(who.name) if st > 0 else "Not met yet", Vector2(x, y), 24, Color.WHITE, false, w)
	y += 22.0
	h._text(str(who.hall), Vector2(x, y), 15, Color(1, 1, 1, 0.6), false, w)
	y += 28.0
	for words: String in folk_words(who):
		for row: String in lines(words):
			h._text(row, Vector2(x, y), 16, Color(1, 1, 1, 0.92), false, w)
			y += 20.0
		y += 8.0
	h._text(["", "They asked you a favour", "HELPED"][st], Vector2(box.get_center().x, box.end.y - 22), 20 if st == 2 else 15, Color(1, 1, 1, 0.8 if st == 2 else 0.65))


static func folk_words(who: Dictionary) -> Array:
	return [["Somebody lives in there, and has a favour to ask. The hall can be cleared without them. They would rather it was not."], ["\"%s\"" % who.say, "\"%s\"" % who.ask], ["\"%s\"" % who.say, "\"%s\"" % who.after]][known(who)]


## One bar of the rack: a dark beam between two posts' ends.
func _bar(at: Vector2, wide: float) -> void:
	h.draw_rect(Rect2(at + Vector2(0, -7), Vector2(wide, 15)), Ink.INK)
	h.draw_rect(Rect2(at + Vector2(3, -4), Vector2(wide - 6, 9)), Color("#6B4630"))
	h.draw_rect(Rect2(at + Vector2(3, -4), Vector2(wide - 6, 3)), Color("#8A5E3E"))
	for x: float in [10.0, wide - 10.0]:
		h.draw_rect(Rect2(at + Vector2(x - 8, -13), Vector2(16, 27)), Ink.INK)
		h.draw_rect(Rect2(at + Vector2(x - 5, -10), Vector2(10, 21)), Color("#B08A3E"))


func _hang(id: String, c: Rect2, chosen: bool) -> void:
	var has := held(id)
	var at := Vector2(c.get_center().x, c.position.y + 64)
	if chosen:
		Ink.glow(h, at, 62.0)
	h.draw_line(Vector2(at.x, c.position.y + 16), at - Vector2(0, 30), Ink.RED if has else Color("#8E866F"), 3.0)
	_weapon_icon(id, Rect2(at - Vector2(42, 42), Vector2(84, 84)), has)
	h._text(str(Items.info(id).name) if has else "?", Vector2(at.x, c.end.y - 10), 15, Color(1, 1, 1, 0.95 if has else 0.5), true, c.size.x)


func _weapon_icon(id: String, r: Rect2, has: bool) -> void:
	var icon := Art.icon(id)
	if icon != null:
		h.draw_texture_rect(icon, r, false, Color.WHITE if has else Color(0.09, 0.1, 0.17, 0.8))
	else:
		Ink.mark(h, r.get_center(), 1.0, "build", Ink.BRASS if has else Color("#8E866F"))


func _weapon(id: String, box: Rect2) -> void:
	var has := held(id)
	var d := Items.info(id)
	Ink.slip(h, box, 11)
	var x := box.position.x + 24.0
	var w := box.size.x - 48.0
	_weapon_icon(id, Rect2(box.get_center().x - 72, box.position.y + 20, 144, 144), has)
	var y := box.position.y + 196.0
	h._text(str(d.name) if has else "An empty hook", Vector2(x, y), 24, Color.WHITE, false, w)
	y += 28.0
	var say: Array = []
	if d.has("tier"):
		say.append("Tier %s" % Items.tier_name(id))
	if has:
		say.append(Items.describe(id))
	else:
		say.append("Where: %s" % d.drops if d.has("drops") else "Brannoc the Smith sells one for %d garlic." % int(d.price))
	for line: String in say:
		for row: String in h._wrap(line, 17, w).slice(0, 5):
			h._text(row, Vector2(x, y), 17, Color(1, 1, 1, 0.9), false, w)
			y += 22.0
		y += 4.0
	h._text("In your bag" if id in Run.data.inventory else "Held once, and let go" if has else "Never held", Vector2(x, box.end.y - 30), 16, Color(1, 1, 1, 0.65), false, w)
