extends RefCounted

## The quest journal on the HUD (world_hud.gd, screen "quests"): every act's quests as cards (under way, offered,
## done), then the lore found, in pages that fit the panel. The page on show is the HUD's `_jr_page`.

const Cutscene := preload("res://scripts/cutscene.gd")
const GOLD := Color(1.0, 0.84, 0.55)
const GAP := 10.0

var h: WorldHud
## The journal as a flat list of headers and cards, and the pages (lists of indices into it). Built when the quest state
## or the screen size changes, never per frame.
var _entries: Array = []
var _pages: Array = []
var _rev := -1
var _size := Vector2.ZERO
var _cuts := 0


func _init(hud: WorldHud) -> void:
	h = hud


func _close_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 170, p.position.y + 18, 146, 56)


func _prev_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.position.x + 24, p.end.y - 76, 170, 56)


func _next_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 194, p.end.y - 76, 170, 56)


func press(pos: Vector2) -> void:
	_refresh()
	if h._tap(_close_rect()).has_point(pos) or not h._panel().has_point(pos):
		h._close()
	elif h._tap(_prev_rect()).has_point(pos):
		h._jr_page = maxi(h._jr_page - 1, 0)
	elif h._tap(_next_rect()).has_point(pos):
		h._jr_page = mini(h._jr_page + 1, _pages.size() - 1)
	else:
		# A seen cutscene's card (the CUTSCENES list): watch it again.
		for i in _pages[h._jr_page]:
			var e: Dictionary = _entries[i]
			if e.has("cut") and _card_rect(i).has_point(pos):
				h._close()
				Cutscene.play(h.world, e.cut)
				return


## Where entry `i` of the page on show is drawn (the same walk as draw()).
func _card_rect(index: int) -> Rect2:
	var p := h._panel()
	var y := p.position.y + 100.0
	for i in _pages[h._jr_page]:
		var e: Dictionary = _entries[i]
		if i == index:
			return Rect2(p.position.x + 24, y, p.size.x - 48, e.h)
		y += e.h + GAP
	return Rect2()


func _refresh() -> void:
	var cuts := Cutscene.seen_list().size()
	if _rev == Quests.rev and _size == h.size and _cuts == cuts and not _entries.is_empty():
		return
	_rev = Quests.rev
	_cuts = cuts
	_size = h.size
	var p := h._panel()
	var w := p.size.x - 48.0 - 40.0
	_entries = []
	var acts: Array = []
	for id in Quests.ids():
		var a := int(Quests.QUESTS[id].get("act", 1))
		if not acts.has(a):
			acts.append(a)
	acts.sort()
	for a in acts:
		_entries.append({"head": ("ACT %d: %s" % [a, Quests.ACT_NAMES.get(a, "")]) if a < 4 else str(Quests.ACT_NAMES.get(a, "")), "h": 44.0})
		for rank in 3:
			for id in Quests.ids():
				var q: Dictionary = Quests.QUESTS[id]
				if int(q.get("act", 1)) != a:
					continue
				var done: bool = Quests.state(id).get("done", false)
				var open: bool = Quests.started(id) and not done
				var detail := ""
				var status := ""
				if rank == 0 and open:
					status = "In progress"
					detail = Quests.progress(id)
				elif rank == 1 and Quests.offerable(id):
					status = "Not started"
					detail = "Speak to %s." % Quests.NPCS[q.giver]
				elif rank == 2 and done:
					status = "Complete"
					detail = Quests.journal_text(id)
				else:
					continue
				_entries.append(_card(q.name, status, detail, w, rank != 1, open))
	if not Run.data.lore.is_empty():
		_entries.append({"head": "FOUND", "h": 44.0})
		for lid in Run.data.lore:
			var le := Story.lore_entry(lid)
			_entries.append(_card(le.name, "", le.text, w, true, false))
	if cuts > 0:
		_entries.append({"head": "CUTSCENES", "h": 44.0})
		for cid in Cutscene.seen_list():
			var sq := Cutscene.sequence(str(cid))
			if not sq.is_empty():
				var e := _card(str(sq.get("title", cid)), "", "Tap to watch it again.", w, true, false)
				e.cut = str(cid)
				e.h = 76.0
				_entries.append(e)
	_pages = [[]]
	var room := p.size.y - 100.0 - 80.0
	var used := 0.0
	for i in _entries.size():
		var eh: float = _entries[i].h + GAP
		if used + eh > room and not (_pages[-1] as Array).is_empty():
			_pages.append([])
			used = 0.0
		(_pages[-1] as Array).append(i)
		used += eh
	h._jr_page = clampi(h._jr_page, 0, _pages.size() - 1)


func _card(title: String, status: String, detail: String, w: float, lit_title: bool, lit: bool) -> Dictionary:
	var rows := h._wrap(detail, 17, w)
	return {"title": title, "status": status, "rows": rows.slice(0, 3), "over": rows.size() > 3, "h": 54.0 + minf(rows.size(), 3) * 22.0, "gold": lit_title, "lit": lit}


## Journal cards whose text would not fit (the quest bot fails on any).
func check() -> Array:
	_refresh()
	var bad: Array = []
	for e in _entries:
		if e.get("over", false):
			bad.append(e.title)
	return bad


func pages() -> int:
	_refresh()
	return _pages.size()


func draw(s: Vector2) -> void:
	_refresh()
	var p := h._shade(s)
	var page := h._jr_page
	h._text("QUESTS", p.position + Vector2(28, 60), 38, GOLD, false)
	if h._paper:
		h._close_button(_close_rect())
	else:
		h._box(_close_rect())
		h._text("CLOSE", _close_rect().get_center() + Vector2(0, 7), 19, Color.WHITE)
	var y := p.position.y + 100.0
	for i in _pages[page]:
		var e: Dictionary = _entries[i]
		if e.has("head"):
			h._text(e.head, Vector2(p.position.x + 28, y + 28), 21, Color(1, 1, 1, 0.55), false)
		else:
			var r := Rect2(p.position.x + 24, y, p.size.x - 48, e.h)
			h._box(r, e.lit)
			h._text(e.title, r.position + Vector2(18, 34), 24, GOLD if e.gold else Color(1, 1, 1, 0.6), false)
			if e.status != "":
				h._text(e.status, Vector2(r.end.x - 110, r.position.y + 34), 17, Color(0.5, 1.0, 0.6) if e.status == "Complete" else Color(1, 1, 1, 0.7))
			var wy := r.position.y + 62.0
			for row in e.rows:
				h._text(row, Vector2(r.position.x + 18, wy), 17, Color(1, 1, 1, 0.85), false)
				wy += 22.0
		y += e.h + GAP
	if _pages.size() > 1:
		h._text("Page %d of %d" % [page + 1, _pages.size()], Vector2(p.get_center().x, p.end.y - 40), 20, Color(1, 1, 1, 0.7))
		var more := page < _pages.size() - 1
		if page > 0 or not h._paper:
			h._box(_prev_rect(), page > 0)
			h._text("PREV", _prev_rect().get_center() + Vector2(0, 7), 19, Color.WHITE if page > 0 else Color(1, 1, 1, 0.35))
		if more or not h._paper:
			h._box(_next_rect(), more)
			h._text("NEXT", _next_rect().get_center() + Vector2(0, 7), 19, Color.WHITE if more else Color(1, 1, 1, 0.35))
