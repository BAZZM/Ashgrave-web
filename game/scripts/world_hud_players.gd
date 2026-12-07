extends RefCounted

## The players online on the HUD (world_hud.gd, screen "players"): this player's name and record, RENAME, ONLINE on
## and off, and who else is in the shared world (online.gd).

const Look := preload("res://scripts/look.gd")
const GOLD := Color(1.0, 0.84, 0.55)

var h: WorldHud


func _init(hud: WorldHud) -> void:
	h = hud


func _rename_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 430, p.position.y + 16, 180, 56)


func _toggle_rect() -> Rect2:
	var p := h._panel()
	return Rect2(p.end.x - 236, p.position.y + 16, 150, 56)


func press(pos: Vector2) -> void:
	if _toggle_rect().has_point(pos):
		Online.set_enabled(not Online.enabled)
	elif _rename_rect().has_point(pos):
		if OS.has_feature("web"):
			var typed: Variant = JavaScriptBridge.eval("prompt('Your name in the world (up to 16 letters):', %s) || ''" % JSON.stringify(Online.my_name), true)
			if typed is String:
				Online.rename(typed)
		else:
			Online.rename("Wanderer-%d" % (randi() % 900 + 100))
	else:
		h._close()


func draw(s: Vector2) -> void:
	var p := h._shade(s)
	h._text("PLAYERS", p.position + Vector2(28, 60), 38, GOLD, false)
	h._box(_rename_rect())
	h._text("RENAME", _rename_rect().get_center() + Vector2(0, 7), 18, Color.WHITE)
	h._box(_toggle_rect(), Online.enabled)
	h._text("ONLINE: ON" if Online.enabled else "ONLINE: OFF", _toggle_rect().get_center() + Vector2(0, 7), 17, Color.WHITE)
	var status := "Not connected."
	if Online.connected:
		status = Look.tap("You are %s.  Record %d wins, %d losses.  Walk up to a player and tap DUEL. In the Ashlands anyone may attack, and the loser pays.") % [Online.my_name, Run.data.pvp_w, Run.data.pvp_l]
	elif Online.enabled:
		status = "Joining the shared world through %s ... If this never connects, your network may be blocking the relay." % Online.relay.get_slice("/", 2)
	var y := p.position.y + 104.0
	for row in h._wrap(status, 18, p.size.x - 60.0):
		h._text(row, Vector2(p.position.x + 28, y), 18, Color(1, 1, 1, 0.85), false)
		y += 24.0
	y += 10.0
	var ids: Array = Online.players.keys()
	if ids.is_empty() and Online.connected:
		h._text("Nobody else is in the world right now.", Vector2(p.get_center().x, y + 60), 22, Color(1, 1, 1, 0.6))
	var hero: Vector3 = h.world.hero_pos
	for i in mini(ids.size(), 8):
		var q: Dictionary = Online.players[ids[i]]
		var r := Rect2(p.position.x + 24, y + i * 58.0, p.size.x - 48, 50)
		h._box(r)
		h._text(String(q.get("n", "?")).left(16), r.position + Vector2(16, 33), 21, Color(0.55, 0.9, 1.0), false)
		h._text("Combat %d" % int(q.get("cl", 1)), r.position + Vector2(300, 33), 18, Color.WHITE, false)
		h._text("%d-%d" % [int(q.get("w", 0)), int(q.get("l", 0))], r.position + Vector2(470, 33), 18, Color.WHITE, false)
		var where := "In the tower"
		if not q.get("tw", false) and q.has("x"):
			where = "%s, %d m away%s" % [Land.BIOMES[Land.biome(float(q.x), float(q.z))].name, int(Vector2(float(q.x) - hero.x, float(q.z) - hero.z).length()),
				", fighting" if q.get("d", false) else ""]
		h._text(where, r.position + Vector2(590, 33), 18, Color(1, 1, 1, 0.8), false, r.size.x - 610)
	var foot := Look.tap("Shared through a public relay: names and positions are visible to anyone on it.  Tap outside the buttons to close.")
	if Look.big_text():
		# Raised text (touch) does not fit on one line: two, the last where the one line stands.
		var rows := h._wrap(foot, 15, p.size.x - 60.0)
		for i in rows.size():
			h._text(rows[i], Vector2(p.get_center().x, p.end.y - 18 - (rows.size() - 1 - i) * 26.0), 15, Color(1, 1, 1, 0.55), true, p.size.x - 60)
	else:
		h._text(foot, Vector2(p.get_center().x, p.end.y - 18), 15, Color(1, 1, 1, 0.55), true, p.size.x - 60)
