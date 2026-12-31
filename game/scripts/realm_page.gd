extends RefCounted

## A war's server looked in on from the story, on the clan's own page and with its own pieces (world_hud_clan.gd draws them): the clan
## held there, its people and who of them is about, its power, its walls, vault and log, and the flags this player has met. Nothing on
## it can be asked for; the only buttons are for the line itself. What it shows is realm_session.gd's `view`, and it keeps nothing.

const Clan := preload("res://scripts/clan.gd")
const InkUi := preload("res://scripts/ink_ui.gd")

## The clan's page holds this one, so this one only knows of it: two that hold each other are never let go.
var page: RefCounted:
	get: return _page.get_ref()
var h: Node
var _page: WeakRef


func _init(owner_page: RefCounted) -> void:
	_page = weakref(owner_page)
	h = owner_page.h


func _s() -> RefCounted:
	return page._clan().session()


## What can be pressed, for the keyboard and the gamepad (desk_spots.gd).
func spots() -> Array:
	return [_end().get_center(), page._back()] + ([_again().get_center()] if _s().state in ["lost", "stranger", "shut"] else [])


func _end() -> Rect2:
	return Rect2(page._quit().position, Vector2(232, 42))


func _again() -> Rect2:
	return Rect2(_end().position + Vector2(246, 0), Vector2(140, 42))


func press(pos: Vector2) -> void:
	if pos.distance_to(page._back()) < 36.0:
		_s().hang_up()
		h._close()
	elif h._tap(_end()).has_point(pos):
		_s().hang_up()
		h._say("Back in your own story. Nothing there was changed.")
	elif _s().state in ["lost", "stranger", "shut"] and h._tap(_again()).has_point(pos):
		_s().hang_up()
		_s().look_in()


func draw() -> void:
	var s := _s()
	s.frame()
	page._full = ""
	var st: Dictionary = s.clan()
	var p: Rect2 = page._scroll()
	var o := p.position
	page._paper(p)
	_draw_line(s, st)
	if st.is_empty():
		_draw_none(s, p)
	else:
		page._title(st.name, o + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
		page._draw_stand(o, st)
		page._head("IN ITS VAULT", p, 318)
		var at := o + Vector2(34, 334)
		for id: String in st.vault.items.keys().slice(0, 5):
			page._picture(id, at + Vector2(16, 14), 34.0)
			at.x += 40.0 + page._ink(str(int(st.vault.items[id])), at + Vector2(38, 20), 17, page.INK, false) + 14.0
		if Clan.stored(st) == 0:
			page._ink("Nothing yet.", o + Vector2(34, 354), 17, page.DIM, false)
		_draw_flags(s, p, 394)
		page._head("VAULT LOG", p, 522)
		page._draw_log(st, o + Vector2(34, 552), 2, p.size.x - 68)
		page._draw_power(st, true)
		page._draw_people(st, s.view.get("here", []))
	page._button(_end(), "DISCONNECT", true, 17)
	if s.state in ["lost", "stranger", "shut"]:
		page._button(_again(), "TRY AGAIN", false, 15)
	InkUi.seal(h, page._back(), 22.0, "close", false, page.RED)


func _draw_flags(s: RefCounted, p: Rect2, y: float) -> void:
	page._head("FLAGS YOU HAVE MET THERE", p, y)
	var flags: Array = s.view.get("flags", [])
	if flags.is_empty():
		page._ink("None yet. A flag is known once you have seen it.", p.position + Vector2(34, y + 36), 16, page.DIM, false, p.size.x - 68)
	for i in mini(flags.size(), 5):
		var f: Dictionary = flags[i]
		var at := p.position + Vector2(36 + i * 78, y + 14)
		InkUi.banner(h, Rect2(at, Vector2(48, 70)), Clan.CORDS[f.cord], f.mask)
		page._ink(f.name, at + Vector2(24, 86), 13, page.INK, true, 76)


## Nothing to show of a clan: why, in plain words.
func _draw_none(s: RefCounted, p: Rect2) -> void:
	var said: Array = {
		"asking": ["Asking...", "The host at %s is being asked what it knows of you." % s.at],
		"lost": ["No answer", "Nobody answers at %s. It is tried again every two seconds. Your own story is as you left it." % s.at],
		"stranger": ["Not known there", "The host at %s has never met you. Come into the shared war once and it will know you." % s.at],
		"shut": ["Not from here", "%s is not on this machine. For now a host is only looked in on from the same computer." % s.at],
	}.get(s.state, ["No clan there", "The host knows you, but you are in no clan of its war."])
	page._title(said[0], p.position + Vector2(34, 72), 40, p.size.x - 110, page.INK, false)
	page._lines(said[1], p.position + Vector2(34, 122), 18, p.size.x - 72)
	if s.state == "in":
		_draw_flags(s, p, 240)


## The slip about the realm: whose word this is, how the line is, and who is looking. The Heir is the story's own, as they stand there.
func _draw_line(s: RefCounted, st: Dictionary) -> void:
	var r: Rect2 = page._realm_slip(true)
	var o := r.position
	InkUi.slip(h, r, 5)
	if not st.is_empty():
		InkUi.banner(h, Rect2(o + Vector2(201, 2), Vector2(76, 111)), Clan.CORDS[st.cord], st.mask)
	var bad: bool = s.state != "in"
	page._ink("HOSTED REALM", o + Vector2(18, 30), 18, InkUi.NAVY, false, 166)
	page._ink({"asking": "Asking", "in": "Connected, looking only", "lost": "Line lost, trying again", "stranger": "Not known there", "shut": "Not on this machine"}[s.state],
		o + Vector2(18, 52), 15, page.RUST if bad else page.DIM, false, 176)
	var heir := String(Run.data.get("pname", "")).strip_edges()
	page._ink("Heir  %s" % heir if heir != "" else "Unnamed Heir", o + Vector2(18, 81), 18, page.INK, false, 172)
	page._ink("Combat %d, your story's own" % Run.combat_level(), o + Vector2(18, 104), 15, page.DIM, false, 176)
	InkUi.rule(h, o + Vector2(18, 118), 264, 0.5)
	if not s.view.is_empty():
		var there := String(s.view.get("name", ""))
		page._ink("Known there as %s" % there if there != "" else "Known there by no name", o + Vector2(150, 146), 17, page.INK, true, 268)
		page._ink("%d about now" % int(s.view.get("on", 0)), o + Vector2(150, 168), 15, page.DIM, true, 268)
	page._ink("As it was when last heard." if bad and not st.is_empty() else "The host keeps this clan." if not st.is_empty() else "Nothing is known yet." if bad else "No clan of yours there.",
		o + Vector2(150, 194), 16, page.RUST if bad else page.INK, true, 268)
	page._ink("Your story waits, untouched.", o + Vector2(150, 216), 16, page.DIM, true, 268)
