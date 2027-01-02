extends "res://scripts/dungeon_piece.gd"
## The terms of a return visit (docs/DUNGEONS.md, "The terms"): a paper by the way in of a hall cleared before. On it are the laws
## of the hall's `return`; the hero takes none, some or all of them, and each is paid for at the end. It opens by itself once; what
## is ticked is saved at once, and fixed when the hero leaves this room. dungeon.gd `_return_rows` puts it there.
## Prints HALL terms=<laws or none> sealed=<0|1>.

const InkUi := preload("res://scripts/ink_ui.gd")
const Look := preload("res://scripts/look.gd")
const Dress := preload("res://scripts/dungeon_dress.gd")
const Laws := preload("res://scripts/duel_laws.gd")

## What each law does, in one line.
const MEANS := {
	"wind": "Your guard mends slowly, and leaks while it is down. Do not wait about.",
	"no_dodge": "There is no room to dodge. Parry every blow, or block a thrust.",
	"oath": "No flask may be drunk in a fight. Every kill pays a little more.",
	"regrow": "A foe left in peace for three breaths begins to mend.",
	"dark": "No light on their blades. Listen for the blow, and watch the thin line.",
	"brittle": "Every blow that lands counts for two fifths more, yours and theirs.",
	"steam": "Steam hides a blow now and then. A lid rattles before it comes.",
}


func setup(_dungeon, _data: Dictionary) -> void:
	var l: RefCounted = dg.build._mesher()
	for x: float in [-0.42, 0.42]:
		l.box(Vector3(0.07, 1.7, 0.07), Vector3(x, 0.85, -0.05), Dress.INK)
	l.box(Vector3(1.1, 0.1, 0.12), Vector3(0, 1.72, -0.05), Dress.RED)
	l.box(Vector3(0.78, 0.98, 0.03), Vector3(0, 1.12, 0), Dress.PAPER, true, 0.1)
	for i in 3:
		l.box(Vector3(0.1, 0.1, 0.02), Vector3(-0.26, 1.38 - 0.26 * i, 0.025), Dress.RED, false)
		l.box(Vector3(0.36, 0.05, 0.02), Vector3(0.05, 1.38 - 0.26 * i, 0.025), Dress.INK, false)
	l.commit(self, dg.build._look_mats())
	dg.plan.solids.append({"id": id, "rect": Rect2(position.x - 0.5, position.z - 0.15, 1.0, 0.3), "y": position.y, "h": 1.6, "on": true})
	said()


func near_prompt() -> String:
	return "READ"


func interact() -> void:
	dg.run.asked = true
	dg.hud._parts["board"] = Page.new(dg)
	dg.hud.open("board")


func tick(_delta: float) -> void:
	if dg.bot == null and dg.started and dg._veil == null and dg.Save.unsealed(dg.run) and not dg.run.get("asked", false):
		interact()
		dg.save()


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name != "room" or args.id == room or not dg.Save.unsealed(dg.run):
		return
	dg.run.sealed = true
	dg.ui.laws_at = dg.ui._clock
	said()
	dg.save()


func said() -> void:
	print("HALL terms=%s sealed=%d" % ["+".join(PackedStringArray(dg.Save.terms(dg.id, dg.run))) if not dg.Save.terms(dg.id, dg.run).is_empty() else "none", int(not dg.Save.unsealed(dg.run))])


## The paper itself, on the HUD's screen "board" (world_hud.gd), so the keyboard, the gamepad, the mouse and a finger all press it
## as they press a notice board.
class Page extends RefCounted:
	var dg
	var h: Control

	func _init(dungeon) -> void:
		dg = dungeon
		h = dg.hud

	func _sheet() -> Rect2:
		var w := minf(h.size.x - 40.0, 940.0)
		return Rect2((h.size.x - w) * 0.5, maxf((h.size.y - 664.0) * 0.5, 12.0), w, minf(h.size.y - 24.0, 664.0))

	func _row(i: int) -> Rect2:
		var p := _sheet()
		return Rect2(p.position.x + 34.0, p.position.y + 128.0 + 92.0 * i, p.size.x - 68.0, 84.0)

	func _done() -> Rect2:
		var p := _sheet()
		return Rect2(p.get_center().x - 110.0, p.end.y - 72.0, 220.0, 48.0)

	func _close_at() -> Vector2:
		var p := _sheet()
		return Vector2(p.end.x - 44.0, p.position.y + 46.0)

	func _all() -> Array:
		return dg.hall["return"]

	func spots() -> Array:
		return range(_all().size() if dg.Save.unsealed(dg.run) else 0).map(func(i: int) -> Vector2: return _row(i).position + Vector2(34, 42)) + [_done().get_center(), _close_at()]

	func turn(_step: int) -> void:
		pass

	func press(pos: Vector2) -> void:
		for i in _all().size():
			if _row(i).has_point(pos):
				if dg.Save.unsealed(dg.run):
					_turn_law(_all()[i])
				return
		if h._tap(_done()).has_point(pos) or pos.distance_to(_close_at()) < 44.0 or not _sheet().has_point(pos):
			h._close()

	func _turn_law(law: String) -> void:
		var t: Array = dg.run.terms
		if t.has(law):
			t.erase(law)
		else:
			t.append(law)
		dg.lay_terms()
		Sfx.ui("door" if t.has(law) else "ui_close")
		dg.pieces.terms.said()
		dg.save()

	func draw(s: Vector2) -> void:
		var p := _sheet()
		var f: Font = h._font
		var soft := Color(InkUi.INK, 0.78)
		var open: bool = dg.Save.unsealed(dg.run)
		var kept: Array = dg.Save.terms(dg.id, dg.run)
		h.draw_rect(h._whole(), Color(InkUi.INK, 0.5))
		h._sheet(p, true)
		InkUi.words(h, f, "THE TERMS", p.position + Vector2(40, 64), 38, InkUi.INK, p.size.x - 150.0)
		InkUi.words(h, f, "You have cleared this hall. Take none of its laws, or as many as you like." if open else "Settled, for this visit. The hall keeps what you took.", p.position + Vector2(42, 102), 20, soft, p.size.x - 84.0)
		InkUi.seal(h, _close_at(), 26.0, "close", false, InkUi.RED)
		for i in _all().size():
			var law: String = _all()[i]
			var r := _row(i)
			var on := kept.has(law)
			if on:
				InkUi.stroke(h, r.grow_individual(4, -2, 4, -2), InkUi.BRASS, 4 + i, 0.5, "bag ")
			h.draw_rect(Rect2(r.position + Vector2(16, 24), Vector2(36, 36)), InkUi.INK if open else soft, false, 3.0)
			if on:
				h.draw_polyline(PackedVector2Array([r.position + Vector2(22, 42), r.position + Vector2(32, 53), r.position + Vector2(54, 18)]), InkUi.RED, 6.0, true)
			InkUi.words(h, f, Laws.LAWS[law][0], r.position + Vector2(74, 36), 28, InkUi.INK, r.size.x - 90.0)
			InkUi.words(h, f, MEANS.get(law, Laws.LAWS[law][1]), r.position + Vector2(74, 66), 20, soft, r.size.x - 90.0)
			InkUi.rule(h, Vector2(r.position.x + 70.0, r.end.y + 3.0), r.size.x - 76.0)
		var y := _row(_all().size()).position.y + 24.0
		var x := p.position.x + 42.0
		for n in _all().size() + 1:  # what so many pay, the line that holds now in red
			var wide := (p.size.x - 84.0) / (_all().size() + 1)
			InkUi.words(h, f, "%s: %d garlic" % [["None", "One", "Two", "Three"][n], dg.Save.pay(dg.id, n)], Vector2(x + wide * n, y), 21, InkUi.RED if n == kept.size() else soft, wide - 8.0)
		InkUi.words(h, f, "All three pay a second piece of the hall's own gear too, and a whetstone.", Vector2(x, y + 32.0), 20, soft, p.size.x - 84.0)
		if dg.hall.has("guest"):
			var at: Array = dg.guest_at()
			var where := ""
			for q: Dictionary in dg.hall.floors[int(at[0]) - 1].rooms:
				if q.id == at[1]:
					where = q.name
			InkUi.words(h, f, "Somebody has let themselves in: %s, floor %d. Nobody asked them." % [where, int(at[0])], Vector2(x, y + 62.0), 20, soft, p.size.x - 84.0)
		var most := int(dg.Save.done(dg.id).get("terms", 0))
		if most > 0:
			InkUi.words(h, f, "The most you have kept to the end here: %d." % most, Vector2(x, y + 92.0), 20, soft, p.size.x - 84.0)
		if open:
			InkUi.words(h, f, "Fixed once you leave this room.", Vector2(x, _done().position.y + 32.0), 18, soft, _done().position.x - x - 10.0)
		InkUi.stroke(h, _done(), InkUi.INK, 5, 1.0, "bag ")
		InkUi.words(h, f, "GO ON", _done().get_center() + Vector2(0, 9), 24, InkUi.PAPER, -1.0, true)
