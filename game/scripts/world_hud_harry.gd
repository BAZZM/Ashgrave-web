extends "res://scripts/world_hud_bag.gd"
## Harry's cart (harry.gd): the trader's cloth with his odd things on it, each at its price with how many are left today.
## The HUD's screen "store" with the tab "harry" (world_hud.gd `gear`), so the keyboard, the gamepad and touch find it as
## they find the trader's. A thing is bought by the button on the slip alone.

var _line := -1


func _cart() -> Node3D:
	return h.world.tradesman()


## Opened: he has something else to say each time.
func come_up() -> void:
	_line = (_line + 1 + (randi() % 3 if _line < 0 else 0)) % Content.list("harry", "patter").size()


func _group() -> String:
	return "harry"


func _strips() -> Array:
	return [["harry", "Oddments"]]


func _things() -> Array:
	return _cart().rows().map(func(r: Dictionary) -> String: return r.id)


func _many(id: String) -> int:
	return _cart().left(id)


func _worth(id: String) -> int:
	return int(_cart().row(id).price)


func _verb(id: String) -> String:
	return "BUY  %d" % _worth(id) if _many(id) > 0 else ""


func _act(id: String) -> void:
	h._say(_cart().buy(id))


func _uses(id: String) -> String:
	var held := "You have %d.  " % Run.mat(id) if Run.mat(id) > 0 else ""
	return held + ("%d left today." % _many(id) if _many(id) > 0 else str(Content.file("harry").sold))


func _draw_thing(id: String, r: Rect2) -> void:
	var at := r.get_center()
	if id == h.pick:
		InkUi.glow(h, at, 43.0)
	var n := _many(id)
	var t: Texture2D = Art.icon(id)
	if t != null:
		h.draw_texture_rect(t, Rect2(at - Vector2(27, 34), Vector2(54, 54)), false, Color.WHITE if n > 0 else Color(0.55, 0.5, 0.55, 0.6))
	InkUi.tally(h, h._font, n, r.position + Vector2(5, 19))
	h._text("gone" if n == 0 else InkUi.count(_worth(id)), at + Vector2(0, 35), 15, Color(1.0, 0.62, 0.55) if n > 0 and int(Run.data.gold) < _worth(id) else Color.WHITE)


func _draw_slip(id: String) -> void:
	if id != "":
		super(id)
		return
	var r := _slip_rect()
	InkUi.slip(h, r)
	InkUi.words(h, h._font, "Harry, tradesman", r.position + Vector2(20, 42), 30)
	InkUi.words(h, h._font, "\"%s\"" % Content.list("harry", "patter")[maxi(_line, 0)], r.position + Vector2(20, 70), 17, InkUi.INK, r.size.x - 40)
	InkUi.words(h, h._font, "%s a thing to read about it. The button buys it." % ("Tap" if Look.touch() else "Point at"), r.position + Vector2(20, 98), 17, DIM_INK, r.size.x - 40)
