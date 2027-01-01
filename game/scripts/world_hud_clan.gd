extends RefCounted

## The clan's screens, drawn with the menu set (ink_ui.gd): founding one and its page on hung paper at one side, with the
## land in view and its banner beside them, and its vault laid out on cloth like a bank, the bag on a cloth of its own.
## The ring on the clan's page is its walls seen from above, north at the top: a stretch each, thicker as it is stronger,
## red where it is damaged, thin while it goes up, open where it is down.
## raid.gd's report borrows _paper, _title, _ink, _stroke and _seal.

const Clan := preload("res://scripts/clan.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const INK := InkUi.INK
const PAPER := InkUi.PAPER
const RED := InkUi.RED
const DIM := Color("#5A5348")
const RUST := Color("#A8341F")
const WALLS := [[6.0, Color("#9A7448")], [10.0, Color("#5A3B2A")], [14.0, Color("#69768F")], [18.0, Color("#2C3557")]]  # by tier: how thick, what colour
const NAMES := ["Night Herons", "Red Thread", "Quiet Lanterns", "Iron Foxes", "Paper Crows", "Low Moon", "Slate Wolves", "Nine Bells", "Fen Shadows", "Bent Pines"]
const AMOUNTS := [1, 5, 25, 0]  # 0 = all of it
const STRIPS := [["vault", "Vault"], ["log", "Log"], ["trust", "Trust"]]
const DID := {"put": "put in", "take": "took", "built": "built with", "robbed": "stole", "seized": "seized"}

var h: WorldHud
var name := ""
var mask := 0
var cord := 0
var amount := 0
var _sure := false
## The plan pressed once: pressed again it is let go.
var _letting := -1
var _full := ""  # why the clan can hold no more land, after CLAIM LAND was pressed
## The vault's open strip: what it holds, its log, or who may take from it.
var _tab := "vault"
## What the vault's slip is about: the thing last pointed at or moved.
var _shown := ""


func _init(hud: WorldHud) -> void:
	h = hud
	name = NAMES[randi() % NAMES.size()]


## The clan war of the story (feud.gd), or null: its slip stands where the shared war has the clan's people.
func feud() -> RefCounted:
	return h.world.raid.feud if h.world.get("raid") != null and not h._at_war() else null


func _clan() -> Variant:
	return h.world.clans()


## A realm looked in on, to read only (realm_page.gd, over realm_session.gd): its page while there is one to show, else null.
var _realm: RefCounted
func realm() -> RefCounted:
	var s: RefCounted = _clan().session() if h.world.is_land else null
	if s == null or not s.looking():
		return null
	if _realm == null:
		_realm = (load("res://scripts/realm_page.gd") as GDScript).new(self)
	return _realm


## The way in to it, on the slip about the realm: a small brush button where the slip says what this clan is kept in, or an empty one.
func look_in() -> Rect2:
	var s: RefCounted = _clan().session() if h.world.is_land and realm() == null else null
	return Rect2(_realm_slip(not _clan().state().is_empty()).position + Vector2(14, 36), Vector2(176, 26)) if s != null and s.offered() else Rect2()


## The map of the last raid (raid_scar_page.gd), looked at again.
func _scars() -> Rect2:
	var raid: Variant = h.world.get("raid")
	return Rect2(_quit().position + Vector2(204, 0), _quit().size) if raid != null and not raid.online and not raid.on() and raid.has_scar() else Rect2()


func _realm_slip(own: bool) -> Rect2:
	return Rect2((_power_slip() if own else _join_slip()).position.x, _scroll().position.y, 300, 232)


## ---- Founding and the clan's page (screen "clan")


func _scroll() -> Rect2:
	return Rect2(44, 30, 450, h.size.y - 58)


func _back() -> Vector2:
	return Vector2(_scroll().end.x - 36, _scroll().position.y + 42)


func _go() -> Rect2:
	return Rect2(_scroll().position.x + 60, _scroll().end.y - 100, 330, 64)


func _raise() -> Rect2:
	return Rect2(_scroll().position.x + 34, _scroll().position.y + 372, 232, 50)


func _mend() -> Rect2:
	return Rect2(_scroll().position.x + 280, _scroll().position.y + 372, 136, 50)


func _quit() -> Rect2:
	return Rect2(_scroll().position.x + 34, _scroll().end.y - 52, 172, 38)


func _plan_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 64 + i * 66, _scroll().position.y + 506)


func _mask_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 76 + i * 98, _scroll().position.y + 266)


func _cord_at(i: int) -> Vector2:
	return Vector2(_scroll().position.x + 64 + i * 78, _scroll().position.y + 392)


## In the shared war: join a friend's clan with its code, beside the page that founds one.
func _join() -> Rect2:
	return Rect2(_scroll().end.x + 60, _scroll().position.y + 420, 250, 56)


func _join_slip() -> Rect2:
	return Rect2(_scroll().end.x + 36, _scroll().position.y + 250, 300, 250)


## The people of the clan, in the shared war: a line each, and the leader's two choices about them.
func _people_slip() -> Rect2:
	return Rect2(_power_slip().end.x + 26, _scroll().position.y, minf(330.0, h.size.x - _power_slip().end.x - 46), 546)


func _take_at(i: int) -> Rect2:
	return Rect2(_people_slip().position + Vector2(20, 158 + i * 47), Vector2(_people_slip().size.x - 96, 40))


func _out_at(i: int) -> Vector2:
	return Vector2(_people_slip().end.x - 38, _people_slip().position.y + 178 + i * 47)


func _ask_code() -> void:
	_type_code(func(typed: String) -> void:
		h.world.raid.join(typed)
		h._close())


## `told` gets what was typed, when anything was (realm_page.gd asks too).
func _type_code(told: Callable) -> void:
	var with := func(typed: String) -> void:
		if typed.strip_edges() != "":
			told.call(typed)
	if OS.has_feature("web"):
		var typed: Variant = JavaScriptBridge.eval("prompt('The clan\\'s code (its people see it on their clan page):') || ''", true)
		if typed is String:
			with.call(typed)
	elif DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_INPUT):
		DisplayServer.dialog_input_text("Join a clan", "The clan's code (its people see it on their clan page):", "", with)


func _another() -> Vector2:
	return Vector2(_scroll().end.x - 62, _scroll().position.y + 146)


## A key while the page is open. True when it was used: letters while a new clan is being named.
func key(event: InputEventKey) -> bool:
	if h.screen != "clan" or _clan().has() or event.keycode == KEY_ESCAPE or realm() != null:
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
	if realm() != null:
		realm().press(pos)
		return
	if look_in().has_area() and h._tap(look_in()).has_point(pos):
		_clan().session().look_in()
		Sfx.ui("ui_open")
		return
	var had := _sure
	var was := _letting
	_sure = false
	_letting = -1
	_full = ""
	if _clan().has() and _power_slip().has_point(pos):
		if h._tap(_more_land()).has_point(pos):
			_full = _clan().land.full()
			if _full != "":
				Sfx.ui("ui_close")
				return
			h._close()
			_clan().land.start()
		elif h._tap(_less_land()).has_point(pos):
			_did(_clan().land.let_go(), "The land is let go.")
		return
	if _clan().has() and _scars().has_area() and h._tap(_scars()).has_point(pos):
		h._close()
		h.world.raid.show_scar()
		return
	if h._at_war() and not _clan().has() and h._tap(_join()).has_point(pos):
		_ask_code()
		return
	if feud() != null and _clan().has() and _people_slip().has_point(pos):
		if feud().cast_at(_people_slip()).has_point(pos) and not _clan().state().get("gun") is Array:
			_did(feud().cast(), "Cast. It stands beside you: take its rope.")
		return
	if feud() != null and _clan().has() and feud().hire_slip(_people_slip(), _power_slip().position.x).has_point(pos):
		if feud().can_hire() and feud().hire_at(_people_slip(), _power_slip().position.x).has_point(pos):
			_did(feud().hire(), "Hired. They start now, after a sit down.")
		return
	if h._at_war() and _clan().has() and _people_slip().has_point(pos):
		var folk: Dictionary = _clan().state().members
		for i in folk.size():
			var who: String = folk.keys()[i]
			if _clan().leads() and who != _clan().me():
				if pos.distance_to(_out_at(i)) < 20.0:
					_did(_clan().ask({"do": "out", "by": _clan().me(), "who": who}), "Put out of the clan.")
					return
				if _take_at(i).has_point(pos):
					_did(_clan().trust(who, not folk[who].take), "Done.")
					return
		return
	if pos.distance_to(_back()) < 40.0 or not _scroll().grow(20.0).has_point(pos):
		h._close()
		return
	if _clan().has():
		if _raise().has_point(pos):
			_did(_clan().raise_all())
		elif _mend().has_point(pos):
			_did(_clan().mend_all())
		elif h._tap(_quit()).has_point(pos):
			if had:
				h._say(_clan().leave() if _clan().leads() else _clan().quit())
				h._close()
			_sure = not had
		else:
			for i in _clan().plans.count():
				if pos.distance_to(_plan_at(i)) < 31.0:
					if was == i:
						_did(_clan().plans.forget(i), "The plan is let go.")
					else:
						_letting = i
					return
		return
	if pos.distance_to(_another()) < 36.0:
		name = NAMES[(NAMES.find(name) + 1) % NAMES.size()]
	elif _go().has_point(pos):
		_choose_land()
	for i in Clan.MASKS.size():
		if pos.distance_to(_mask_at(i)) < 46.0:
			mask = i
	for i in Clan.CORDS.size():
		if pos.distance_to(_cord_at(i)) < 36.0:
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


func _note() -> String:
	return h._note if h._note_age < 2.5 else ""


func draw(s: Vector2) -> void:
	if h.screen == "vault":
		_draw_vault(s)
		return
	h.draw_rect(h._whole(), Color(INK, 0.25))
	if realm() != null:
		realm().draw()
		return
	var p := _scroll()
	_paper(p)
	var own: bool = _clan().has()
	var st: Dictionary = _clan().state()
	_draw_realm(st)
	if own:
		_draw_page(p, st)
		_draw_power(st)
		if h._at_war():
			_draw_people(st)
		elif feud() != null:
			feud().draw_slip(self, _people_slip())
			feud().draw_guards(self, _people_slip(), _power_slip().position.x)
	else:
		_draw_founding(p)
		if h._at_war():
			InkUi.slip(h, _join_slip(), 5)
			_lines("A friend has a clan? They see its code on this page. Join with it and you share the land, the vault and the fights.", _join_slip().position + Vector2(24, 40), 17, _join_slip().size.x - 48)
			_button(_join(), "JOIN WITH CODE", true, 19)
	InkUi.seal(h, _back(), 22.0, "close", false, RED)


## Read the current profile only. me() and feud.book() can initialise a save.
func _draw_realm(st: Dictionary) -> void:
	var own := not st.is_empty()
	var shared := h._at_war()
	var raid: Variant = h.world.get("raid")
	var o := _realm_slip(own).position
	InkUi.slip(h, _realm_slip(own), 5)
	InkUi.banner(h, Rect2(o + Vector2(201, 2), Vector2(76, 111)), Clan.CORDS[st.cord if own else Clan.CORDS.keys()[cord]], st.mask if own else Clan.MASKS[mask])

	var link := "Story save only"
	var pending := false
	if shared:
		link = "Host connected"
		if raid.state == "full":
			link = "Host refused entry"
		elif not raid.on():
			link = "Reconnecting" if raid.id != "" else "Connecting"
		# The adapter keeps its last view on disconnect and predicts orders until acknowledged.
		pending = not raid.on() or not raid.sim.players.has(raid.id) or not raid._waiting.is_empty()
	var heir := String(Run.data.get("pname", "")).strip_edges()
	var crew := "Unknown clan" if pending else "No clan"
	if own:
		crew = "%d member%s" % [st.members.size(), "" if st.members.size() == 1 else "s"]
	_ink("SHARED TEST" if shared else "LOCAL REALM", o + Vector2(18, 30), 18, InkUi.NAVY, false, 166)
	if look_in().has_area():
		_button(look_in(), "LOOK IN ON A HOST", false, 13)
	else:
		_ink(link, o + Vector2(18, 52), 16, RUST if pending else DIM, false, 172)
	_ink("Heir  %s" % heir if heir != "" else "Unnamed Heir", o + Vector2(18, 81), 18, INK, false, 172)
	_ink("Combat %d  /  %s" % [Run.combat_level(), crew], o + Vector2(18, 104), 15, DIM, false, 172)
	InkUi.rule(h, o + Vector2(18, 118), 264, 0.5)

	var low := own and not pending and Clan.exposed(st)
	var values := ["-", "-", "-"]
	if own:
		values = [Clan.said_power(Clan.power(st)), str(st.claims.size()), "%d / %d" % [Clan.stored(st), Clan.room(st)]]
	for i in 3:
		var at := o + Vector2(53 + i * 91, 140)
		_ink(["POWER", "LAND", "VAULT"][i], at, 15, DIM)
		_ink(values[i], at + Vector2(0, 24), 20, RUST if low and i < 2 else INK, true, 86)

	var land := "No clan property at risk."
	var goods := "A new flag starts a local vault." if not shared else "Clan property stays on the host."
	var alarm := false
	if pending:
		land = "Clan status unconfirmed."
		goods = "Figures may change after sync." if raid.on() else "The host may have newer figures."
	elif own:
		alarm = raid != null and raid._hot() and (shared or not raid.away)
		land = "Power covers your land."
		if low:
			land = "Low power puts edges at risk." if st.claims.size() > 1 else "Low power, no outer land."
		if feud() != null and int(Run.data.get("feud", {}).get("raids", -1)) == 0:
			land = "The first raid spares your land."
		goods = "Vault empty." if Clan.stored(st) == 0 else "The keep guards your vault." if Clan.keep_stands(st) else "Raiders can steal vault goods."
		if alarm:
			goods = "Raiders at your camp!"
	_ink(land, o + Vector2(150, 194), 16, RUST if pending or low else INK, true, 268)
	_ink(goods, o + Vector2(150, 216), 16, RUST if alarm else DIM, true, 268)


## `here`: who of them is about, when it is only looked at and nothing on it can be pressed (realm_page.gd); null on the clan's own page.
func _draw_people(st: Dictionary, here: Variant = null) -> void:
	var leads: bool = here == null and _clan().leads()
	var r := _people_slip()
	var o := r.position
	InkUi.slip(h, r, 5)
	_ink("CODE FOR FRIENDS", o + Vector2(24, 36), 15, DIM, false)
	_ink(" ".join(String(st.get("code", "...")).split("")), o + Vector2(24, 80), 28, INK, false)
	_ink("PEOPLE", o + Vector2(24, 122), 15, DIM, false)
	if leads and st.members.size() > 1:
		_ink(Look.tap("Tap a name: may take from the vault"), o + Vector2(24, 144), 13, DIM, false, r.size.x - 44)
	var i := 0
	for who: String in st.members:
		var m: Dictionary = st.members[who]
		var at := _take_at(i).position
		_ink(String(m.name), at + Vector2(6, 18), 19, INK, false, _take_at(i).size.x - 12)
		_ink("%s, power %s, %s" % [("leads" if m.rank == "leader" else "member") + (", " + m.trade if m.has("trade") and m.trade != "" else ""), Clan.said_power(int(m.power)), "about now" if here != null and who in here else "may take" if m.take else "may only put in"], at + Vector2(6, 36), 13, DIM, false, _take_at(i).size.x - 6)
		if leads and who != _clan().me():
			InkUi.seal(h, _out_at(i), 15.0, "close", false, RED)
		i += 1


func _power_slip() -> Rect2:
	return Rect2(_scroll().end.x + 46, _scroll().position.y + 250, 300, 296)


func _more_land() -> Rect2:
	return Rect2(_power_slip().position + Vector2(24, 170), Vector2(250, 50))


func _less_land() -> Rect2:
	return Rect2(_power_slip().position + Vector2(24, 232), Vector2(250, 38))


## The clan's power against the land it holds: a round for each square its power could hold, filled as far as it goes.
func _draw_power(st: Dictionary, look := false) -> void:
	var r := _power_slip()
	var o := r.position
	var open: bool = Clan.exposed(st)
	InkUi.slip(h, r, 5)
	_ink("POWER", o + Vector2(24, 34), 15, DIM, false)
	_ink("%s of %d" % [Clan.said_power(Clan.power(st)), Clan.most(st) * st.members.size() / 100], o + Vector2(92, 36), 22, RUST if open else INK, false)
	var said := 0
	var n: int = mini(Clan.most(st) * st.members.size() / int(Clan.POWER.square), 10)
	for i in n:
		var at := o + Vector2(38 + i * minf(50.0, 250.0 / n), 70)
		var full := clampf(Clan.power(st) / float(Clan.POWER.square) - i, 0.0, 1.0)
		h.draw_circle(at, 17.0, INK)
		h.draw_circle(at, 14.5, PAPER)
		if full > 0.0:
			h.draw_circle(at, 14.5 * sqrt(full), RUST if open else InkUi.NAVY)
	if _full != "":
		for line in h._wrap(_full + ".", 16, r.size.x - 44):
			_ink(line, o + Vector2(24, 112 + 22 * said), 16, RUST, false)
			said += 1
	else:
		_lines("Your land needs %d power. It grows back as you play." % st.claims.size() if open else "Each square needs 1. Falling to a raider costs 1. It grows back as you play.", o + Vector2(24, 112), 16, r.size.x - 44)
	if look:
		return
	_button(_more_land(), "CLAIM LAND", not open and _full == "", 19)
	_button(_less_land(), "LET THIS SQUARE GO", false, 15)


## A small heading with a brush line under it.
func _head(text: String, p: Rect2, y: float) -> void:
	_ink(text, Vector2(p.position.x + 34, p.position.y + y), 15, DIM, false)
	InkUi.rule(h, p.position + Vector2(32, y + 9), p.size.x - 64, 0.45)


func _button(r: Rect2, text: String, red: bool, px := 20) -> void:
	InkUi.stroke(h, r, RED if red else InkUi.NAVY, 4, 1.0, "bag ")
	InkUi.words(h, h._font, text, r.get_center() + Vector2(-4, px * 0.34), px, PAPER, r.size.x - 40, true)


func _draw_founding(p: Rect2) -> void:
	var x := p.position.x + 34
	var y := p.position.y
	_title("Found a clan", Vector2(x, y + 72), 40, p.size.x - 110, INK, false)
	_ink("NAME", Vector2(x, y + 116), 15, DIM, false)
	_ink(name + ("_" if fmod(h._clock, 1.0) < 0.5 and not Look.touch() else ""), Vector2(x, y + 154), 28, INK, false, 300)
	InkUi.rule(h, Vector2(x - 2, y + 167), 306, 0.7)
	InkUi.seal(h, _another(), 25.0, "next")
	_ink("another", _another() + Vector2(0, 42), 14, DIM)
	_ink("MASK", Vector2(x, y + 214), 15, DIM, false)
	for i in Clan.MASKS.size():
		InkUi.seal(h, _mask_at(i), 38.0, "", i == mask, Color("#D8CDB2"))
		InkUi.mask(h, _mask_at(i), 23.0, Clan.MASKS[i])
	_ink("CORD", Vector2(x, y + 346), 15, DIM, false)
	for i in Clan.CORDS.size():
		InkUi.seal(h, _cord_at(i), 24.0, "", i == cord, Clan.CORDS.values()[i])
	_lines(_note() if _note() != "" else "Free: one square of land, 20 metres a side, with a fence, a gate and a small vault.", Vector2(x, y + 460), 18, p.size.x - 72)
	_button(_go(), "CHOOSE LAND", true, 24)


func _draw_page(p: Rect2, st: Dictionary) -> void:
	var o := p.position
	_title(st.name, o + Vector2(34, 72), 40, p.size.x - 110, INK, false)
	_draw_stand(o, st)

	var job: Dictionary = _clan().next_job()
	var mend: Dictionary = _clan().mending()
	var short: Dictionary = _clan().short_of()
	if job.left > 0:
		var what: String = Clan.TIERS[int(st.stage) + 1].name
		_head("NEXT: %s, %d TO GO" % [what.to_upper(), job.left], p, 318)
		var at := o + Vector2(34, 334)
		for id in job.cost:
			var have := int(st.vault.items.get(id, 0))
			_picture(id, at + Vector2(16, 14), 34.0)
			at.x += 40.0
			at.x += _ink("%d of %d %s" % [have, job.cost[id], _label(id)], at + Vector2(0, 20), 17, INK if have >= int(job.cost[id]) else RUST, false) + 18.0
	else:
		_head("WALLS", p, 318)
		_ink("Iron all round. The keep guards the vault.", o + Vector2(34, 354), 17, INK, false)
	if job.left > 0:
		_button(_raise(), "RAISE WALLS", short.is_empty())
	if mend.left > 0:
		_button(_mend(), "MEND", true)
	var pay: String = _clan().words(mend.cost)
	var tell := _note()
	if _sure:
		tell = "Give up the land? Your goods come back." if _clan().leads() or not h._at_war() else "Leave the clan? Its land and goods stay."
	elif _letting >= 0:
		tell = "Let plan %d go? Press it again." % (_letting + 1)
	elif tell == "" and mend.left > 0:
		tell = "%d to mend: %s" % [mend.left, pay if pay != "" else "free"]
	elif tell == "" and job.left > 0:
		tell = "Paid from the vault, a stretch at a time." if short.is_empty() else "One stretch needs %s in the vault." % _clan().words(short)
	_ink(tell, o + Vector2(34, 444), 16, RUST if _sure or _letting >= 0 or job.left > 0 and not short.is_empty() and _note() != "" else DIM, false, p.size.x - 68)

	if _clan().plans.count() > 0:
		_ink("PLANS", o + Vector2(34, 474), 15, DIM, false)
		for i in _clan().plans.count():
			InkUi.seal(h, _plan_at(i), 23.0, "close" if _letting == i else "build", false, RED if _letting == i else InkUi.NAVY)
			_ink(str(i + 1), _plan_at(i) + Vector2(30, 18), 15, INK)
	else:
		_head("PLANS", p, 474)
		_ink(Look.keyed("Hold {B} on something you built: TAKE, then PLAN."), o + Vector2(34, 506), 16, DIM, false, p.size.x - 68)
	_head("VAULT LOG", p, 550)
	_draw_log(st, o + Vector2(34, 580), 1, p.size.x - 68)
	if _scars().has_area():
		_button(_scars(), "LAST RAID", false, 16)
	_button(_quit(), "SURE?" if _sure else "LEAVE LAND" if _clan().leads() or not h._at_war() else "LEAVE CLAN", _sure, 16)


## The fort from above, and beside it how big and how whole it is.
func _draw_stand(o: Vector2, st: Dictionary) -> void:
	var hurt := 0
	var down := 0
	var rising := 0
	for k in Clan.edge(st):
		match _stands(Clan.wall(st, k)):
			"hurt": hurt += 1
			"down": down += 1
			"rising": rising += 1
	_fort(o + Vector2(122, 196), st)
	var x := o.x + 238
	_ink(Clan.STAGES[clampi(int(st.stage), 0, 3)], Vector2(x, o.y + 160), 26, INK, false)
	var n: int = st.claims.size()
	_ink("%d square%s of land" % [n, "" if n == 1 else "s"], Vector2(x, o.y + 188), 17, INK, false)
	_ink("Vault: %d of %d" % [Clan.stored(st), Clan.room(st)], Vector2(x, o.y + 212), 17, INK, false)
	var parts: Array = ["banner broken"] if Clan.post(st) <= 0 else []
	if int(st.stage) >= 3 and not Clan.keep_stands(st):
		var e: Array = st.harm.get(Clan.KEEP, ["", 0, 0])
		parts.append("keep going up" if e[1] < e[2] else "keep down")
	for k: Array in [[down, "down"], [hurt, "damaged"], [rising, "going up"]]:
		if k[0] > 0:
			parts.append("%d %s" % k)
	_ink("The walls are whole" if parts.is_empty() else ", ".join(parts), Vector2(x, o.y + 236), 17, RUST if hurt + down > 0 or Clan.post(st) <= 0 or "keep down" in parts else Color("#1B6B48"), false, 180)


## The log's last lines, newest first: who did what, theft in red.
func _draw_log(st: Dictionary, at: Vector2, most: int, width: float, when := false) -> void:
	if st.log.is_empty():
		_ink("Nothing has been put in or taken yet.", at, 17, DIM, false)
	for i in mini(st.log.size(), most):
		var l: Array = st.log[-1 - i]
		# A raider is not among the members: the line holds the name itself.
		var who: String = l[1] if l[2] in ["robbed", "seized"] else _who(st, l[1])
		var line := "%s joined" % who if l[2] == "joined" else "%s %s %d %s" % [who, DID.get(l[2], "took"), l[4], _label(l[3])]
		if l[2] == "trust":
			line = ("%s trusted %s with the vault" if l[4] > 0 else "%s no longer lets %s take from the vault") % [who, _who(st, l[3])]
		_ink(line, at, 17, RUST if l[2] in ["take", "robbed", "seized"] else INK, false, width - (110.0 if when else 0.0))
		if when:
			_ink(_ago(int(l[0])), at + Vector2(width - 96, 0), 15, DIM, false)
		at.y += 25


func _ago(t: int) -> String:
	var s := maxi(_clan().now() - t, 0)
	return "just now" if s < 60 else "%d min ago" % (s / 60) if s < 3600 else "%d h ago" % (s / 3600) if s < 86400 else "%d d ago" % (s / 86400)


## How a stretch stands: "whole", "hurt", "down", or "rising" when all it lacks is paid for.
func _stands(w: Array) -> String:
	var full := int(Clan.TIERS[w[0]].health)
	if w[1] >= full:
		return "whole"
	return "rising" if w[2] >= full else "down" if w[1] == 0 else "hurt"


## The camp's walls from above, round the clan's mask.
func _fort(at: Vector2, st: Dictionary, on_cloth := false) -> void:
	if on_cloth:
		InkUi.seal(h, at, 104.0, "", false, PAPER)
	var parts: Array = []
	for side in 4:
		for i in Clan.CELLS:
			var w := Clan.wall(st, Clan.key_of(Clan._edge_at(st, side, i)))
			# North and east run clockwise, south and west the other way.
			var turn: float = [-135 + i * 18, -45 + i * 18, 117 - i * 18, 207 - i * 18][side]
			parts.append([turn, w[0], _stands(w), side == int(st.gate) and i == 2])
	h.draw_mesh(InkUi._keep("bag fort %s" % hash(parts), func(pen: InkUi.Pen) -> void:
		for part: Array in parts:
			var wide: float = WALLS[part[1]][0] * (0.5 if part[2] == "rising" else 1.0)
			if part[2] == "down":
				for d: float in [4.0, 9.0, 14.0]:
					pen.poly(Transform2D(0.0, Vector2.from_angle(deg_to_rad(part[0] + d)) * 80.0) * InkUi._blob(2.2, 1), Color(RED, 0.8))
				continue
			var gate: bool = part[3]
			_arc(pen, part[0] + 0.4, 17.2, 80.0, wide + 5.0, INK)
			_arc(pen, part[0] + 1.4, 15.2, 80.0, wide, RED if part[2] == "hurt" else InkUi.BRASS if gate else WALLS[part[1]][1])
			if gate:
				for d: float in [0.5, 17.5]:
					pen.poly(Transform2D(0.0, Vector2.from_angle(deg_to_rad(part[0] + d)) * 80.0) * InkUi._blob(9.0, 2), INK)), null, Transform2D(0.0, at))
	InkUi.ring(h, at, 52.0, Clan.CORDS[st.cord])
	InkUi.mask(h, at, 29.0, st.mask)


func _arc(pen: InkUi.Pen, from: float, span: float, r: float, w: float, col: Color) -> void:
	var out := PackedVector2Array()
	var inn := PackedVector2Array()
	for i in 6:
		var d := Vector2.from_angle(deg_to_rad(from + span * i / 5.0))
		out.append(d * (r + w * 0.5))
		inn.append(d * (r - w * 0.5))
	inn.reverse()
	out.append_array(inn)
	pen.poly(out, col)


## ---- The vault (screen "vault"): a bank. What the clan holds on one cloth, the bag on another, how much moves at a
## click under it, and a slip of paper about the thing pointed at.


func _cloth() -> Rect2:
	return Rect2(40, 24, h.size.x * 0.6 - 34, h.size.y - 46)


func _bag() -> Rect2:
	return Rect2(h.size.x * 0.6 + 62, 24, h.size.x * 0.4 - 102, h.size.y - 176)


func _slip() -> Rect2:
	var c := _cloth()
	return Rect2(c.position.x + 26, c.end.y - 106, c.size.x - 52, 84)


func _strip_rect(i: int) -> Rect2:
	return Rect2(_cloth().position.x + 24 + i * 91.0, _cloth().position.y + 6, 84, 60 if _tab == STRIPS[i][0] else 48)


func _shut() -> Vector2:
	return Vector2(_bag().end.x - 34, _bag().position.y + 42)


func _amount_at(i: int) -> Vector2:
	return Vector2(_bag().position.x + 26 + i * 62, h.size.y - 84)


func _all_in() -> Rect2:
	return Rect2(_bag().position.x + 246, h.size.y - 112, _bag().size.x - 240, 56)


## Where thing i of n lies. The cells draw together when there would be no room for them all.
func _spot(vault: bool, i: int, n: int) -> Rect2:
	var r := _cloth() if vault else _bag()
	var foot := _slip().position.y - 8.0 if vault else r.end.y - 14.0
	var top := r.position.y + 82.0
	var cell := 78.0
	while cell > 40.0 and int((r.size.x - 30.0) / cell) * int((foot - top) / cell) < n:
		cell -= 3.0
	var across := int((r.size.x - 30.0) / cell)
	return Rect2(r.position.x + (r.size.x - across * cell) * 0.5 + (i % across) * cell, top + (i / across) * cell, cell, cell)


func _held(vault: bool) -> Array:
	return Craft.MATS.keys().filter(func(id: String) -> bool: return _many(id, vault) > 0)


func _many(id: String, vault: bool) -> int:
	return int(_clan().state().vault.items.get(id, 0)) if vault else Run.mat(id)


func _label(id: String) -> String:
	return Craft.MATS[id].name if Craft.MATS.has(id) else id


func _press_vault(pos: Vector2) -> void:
	if not _clan().has() or pos.distance_to(_shut()) < (44.0 if Look.touch() else 30.0):
		h._close()
		return
	for i in STRIPS.size():
		if h._tap(_strip_rect(i)).has_point(pos):
			_tab = STRIPS[i][0]
			return
	if _tab == "trust":
		var who: Array = _clan().state().members.keys()
		for i in who.size():
			if _member_rect(i, who.size()).has_point(pos):
				var on: bool = not _clan().state().members[who[i]].take
				var no: String = _clan().trust(who[i], on)
				h._say(no)
				Sfx.ui("ui_close" if no != "" else "quest")
				return
	for i in AMOUNTS.size():
		if pos.distance_to(_amount_at(i)) < 31.0:
			amount = i
			return
	if _all_in().has_point(pos):
		_put_all()
		return
	for vault: bool in [true, false]:
		var hit := _under(pos, vault)
		if hit != "":
			_shown = hit
			_moved(_clan().move(hit, AMOUNTS[amount] if AMOUNTS[amount] > 0 else 1 << 30, not vault))
			return


func _moved(no: String) -> void:
	h._say(no)
	Sfx.ui("ui_close" if no != "" else "coin")


func _put_all() -> void:
	var no := "Nothing to put in"
	for id in _held(false):
		no = _clan().move(id, 1 << 30, true)
		if no != "":
			break
	_moved(no)


func _under(pos: Vector2, vault: bool) -> String:
	var list := _held(vault)
	for i in list.size() if not vault or _tab == "vault" else 0:
		if _spot(vault, i, list.size()).has_point(pos):
			return list[i]
	return ""


func _draw_vault(s: Vector2) -> void:
	h.draw_rect(h._whole(), Color(INK, 0.25))
	if not _clan().has():
		return
	var st: Dictionary = _clan().state()
	var c := _cloth()
	var bag := _bag()
	InkUi.cloth(h, c, Look.lean())
	InkUi.cloth(h, bag, Look.lean())
	for i in STRIPS.size():
		InkUi.strip(h, _strip_rect(i), _tab == STRIPS[i][0])
		InkUi.words(h, h._font, STRIPS[i][1], _strip_rect(i).position + Vector2(42, 28), 17, PAPER, 74, true)
	_title(st.name, Vector2(c.position.x + 312, c.position.y + 54), 32, c.size.x - 480, PAPER, false)
	var full := Clan.stored(st) >= Clan.room(st)
	_ink("%d / %d" % [Clan.stored(st), Clan.room(st)], Vector2(c.end.x - 84, c.position.y + 52), 20, InkUi.COUNT if not full else Color("#FFB09A"))
	_title("Your bag", bag.position + Vector2(28, 54), 32, bag.size.x - 110, PAPER, false)
	InkUi.seal(h, _shut(), 24.0, "close", false, RED)
	var on := ""
	if not Look.touch():
		var mouse := h.get_viewport().get_mouse_position()
		for vault: bool in [true, false]:
			var under := _under(mouse, vault)
			if under != "":
				_shown = under
				on = under + str(vault)
	for vault: bool in [true, false]:
		if vault and _tab != "vault":
			continue
		var list := _held(vault)
		for i in list.size():
			var r := _spot(vault, i, list.size())
			var at := r.get_center()
			if on == list[i] + str(vault):
				InkUi.glow(h, at, r.size.x * 0.55)
			_picture(list[i], at, r.size.x * 0.82, 0.45 if vault and not _clan().may_take() else 1.0)
			InkUi.tally(h, h._font, _many(list[i], vault), r.position + Vector2(5, 19))
		if list.is_empty():
			var room := c if vault else bag
			_ink(Look.tap("Nothing in it yet. Tap things in your bag.") if vault else "Your bag holds no goods.", room.get_center() - Vector2(0, 40), 19, Color(PAPER, 0.75), true, room.size.x - 60)
	var sheet := _sheet()
	if _tab != "vault":
		InkUi.slip(h, sheet)
	if _tab == "trust":
		_draw_members(st)
	if _tab == "log":
		_draw_log(st, sheet.position + Vector2(24, 40), int((sheet.size.y - 40.0) / 25.0), sheet.size.x - 48, true)
	for i in AMOUNTS.size():
		InkUi.seal(h, _amount_at(i), 27.0, "", i == amount, RED if i == amount else InkUi.NAVY)
		InkUi.words(h, h._font, str(AMOUNTS[i]) if AMOUNTS[i] > 0 else "All", _amount_at(i) + Vector2(0, 7), 19, PAPER, 44, true)
	_button(_all_in(), "PUT ALL IN", false, 19)
	_draw_slip(st)


func _sheet() -> Rect2:
	var c := _cloth()
	return Rect2(c.position.x + 26, c.position.y + 86, c.size.x - 52, _slip().position.y - c.position.y - 98)


## Member i of n, in two columns; the rows draw together in a big clan.
func _member_rect(i: int, n: int) -> Rect2:
	var s := _sheet()
	var tall := clampf((s.size.y - 40.0) / ceilf(n / 2.0), 26.0, 64.0)
	return Rect2(s.position.x + 20 + (i % 2) * (s.size.x - 40.0) * 0.5, s.position.y + 20 + (i / 2) * tall, (s.size.x - 40.0) * 0.5 - 12.0, tall)


## Everyone in the clan, a red stamp by those who may take from the vault. The leader presses one to change it.
func _draw_members(st: Dictionary) -> void:
	var ids: Array = st.members.keys()
	for i in ids.size():
		var m: Dictionary = st.members[ids[i]]
		var r := _member_rect(i, ids.size())
		var big := r.size.y > 44.0
		var at := Vector2(r.position.x + 26, r.get_center().y)
		InkUi.seal(h, at, 21.0 if big else 12.0, "pouch" if m.take else "", false, RED if m.take else Color("#D8CDB2"))
		var said: String = "leads the clan" if m.rank == "leader" else "may take and spend" if m.take else "may only put in"
		_ink(_who(st, ids[i]), Vector2(r.position.x + 58, at.y - 3 if big else at.y + 6), 19 if big else 16, INK, false, r.size.x - 66)
		if big:
			_ink(said, Vector2(r.position.x + 58, at.y + 17), 15, DIM, false)
			InkUi.rule(h, Vector2(r.position.x + 4, r.end.y - 2), r.size.x - 8, 0.25)


func _who(st: Dictionary, id: String) -> String:
	var n: String = st.members.get(id, {}).get("name", "")
	return n if n != "" else "Someone"


## The slip under the vault: the thing pointed at, or who may take things out.
func _draw_slip(st: Dictionary) -> void:
	var r := _slip()
	InkUi.slip(h, r)
	var x := r.position.x + 22
	var y := r.position.y
	if _tab == "log" or _tab == "trust":
		var some: Array = st.members.values().filter(func(m: Dictionary) -> bool: return m.take)
		_ink("%d of %d may take from the vault" % [some.size(), st.members.size()], Vector2(x, y + 36), 21, INK, false, r.size.x - 44)
		var told := "Press a member to trust them, or to stop." if _tab == "trust" and _clan().leads() else "Anyone in the clan may put things in. The leader decides who takes."
		_ink(_note() if _note() != "" else told, Vector2(x, y + 64), 17, RUST if _note() != "" else DIM, false, r.size.x - 44)
		return
	if _shown != "" and _many(_shown, true) + _many(_shown, false) == 0:
		_shown = ""
	var tip := "%s a thing to move it. The seals under your bag say how many at a time." % Look.tap("Tap")
	if _shown != "":
		_ink(_label(_shown), Vector2(x, y + 38), 26, INK, false, r.size.x - 44)
		tip = "%d in the vault, %d in your bag" % [_many(_shown, true), _many(_shown, false)]
	else:
		_ink("The clan's vault", Vector2(x, y + 38), 26, INK, false)
	if not _clan().may_take():
		tip = "You may put things in. The leader has not given you leave to take."
	var note := _note()
	_ink(note if note != "" else tip, Vector2(x, y + 64), 17, RUST if note != "" else DIM, false, r.size.x - 44)


## A thing alone, `px` across, or its name on a pouch while it has no picture.
func _picture(id: String, at: Vector2, px: float, alpha := 1.0) -> void:
	var t: Texture2D = Art.icon(id)
	if t != null:
		h.draw_texture_rect(t, Rect2(at - Vector2(px, px) * 0.5, Vector2(px, px)), false, Color(1, 1, 1, alpha))
		return
	if px < 50.0:
		InkUi.mark(h, at, px / 70.0, "pouch", PAPER)
		return
	InkUi.mark(h, at + Vector2(3, -11), 0.62, "pouch", PAPER)
	var rows := h._wrap(_label(id), 13, px + 4.0).slice(-2)
	for i in rows.size():
		h._text(rows[i], at + Vector2(0, 19 + i * 13), 13, Color.WHITE, true, px + 8.0)


## ---- Paper and ink


func _ink(text: String, pos: Vector2, font_size: int, col := INK, centred := true, max_w := -1.0) -> float:
	return InkUi.words(h, h._font, text, pos, font_size, col, max_w, centred)


func _title(text: String, pos: Vector2, font_size: int, max_w: float, col := INK, centred := true) -> void:
	InkUi.words(h, h._font, text, pos, font_size, col, max_w, centred)


func _lines(text: String, pos: Vector2, font_size: int, width: float) -> void:
	for line in h._wrap(text, font_size, width):
		_ink(line, pos, font_size, INK, false)
		pos.y += font_size * 1.4


func _paper(r: Rect2) -> void:
	InkUi.slip(h, r)
	InkUi.rod(h, r.position + Vector2(0, 2), r.size.x)


func _stroke(a: Vector2, b: Vector2, _w: float) -> void:
	InkUi.rule(h, a, b.x - a.x, 0.7)


## A seal with words on it, for when no sign says it.
func _seal(c: Vector2, r: float, words: String, font_size: int, main: bool) -> void:
	InkUi.seal(h, c, r, "", false, RED if main else InkUi.NAVY)
	var rows := words.split(" ")
	for i in rows.size():
		_ink(rows[i], c + Vector2(0, font_size * 0.36 + (i - (rows.size() - 1) * 0.5) * font_size * 1.15), font_size, PAPER, true, r * 1.6)
