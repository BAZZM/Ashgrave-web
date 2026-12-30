extends Node3D
## Harry the tradesman (docs/HARRY.md): he stands by a handcart on the Delf road and sells the things every apprentice is
## sent out for and never finds. They all work. This stands him and his cart, keeps his stock and does what the things do;
## world_hud_harry.gd is his page, data/harry.json his prices and words, crafting.json `materials` the things themselves (a
## row's `use` is what the bag's button says). In the east's pack (tools/build.py EAST_FILES); overworld.gd `tradesman()`
## makes it, asked by overworld_duels.gd when the hero comes near and by the bag when a thing is used elsewhere.
##
## The save's `harry`: day and bought (id -> how many that day), wait (seconds of a long weight still to come), nowt (boxes
## opened), tartan (weapon id -> 1), tight (the day the left-handed screwdriver was last used).

const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Gear := preload("res://scripts/world_hud_gear.gd")
const SPOT := Vector2(62.0, -8.0)
const NEAR := 62.0
const FAR := 78.0
const WAIT := 20.0  # a long weight, in seconds beside the cart
const WAIT_REACH := 9.0
const STEAM := 45.0
const HOIST := 9.0  # metres a skyhook lifts
const BOXES := 10  # one box in so many has summat in it
const CLOTH := Color("#2F7A5B")
const WOOD := Color("#8A6440")
const DARK := Color("#4A3226")

var ow: Overworld
var bot: RefCounted
var _here: Node3D  # Harry and the cart while the hero is near
var _ent := {}
var _look_t := 0.0
var _steam := 0.0
var _puffs: Array = []
var _hook: Node3D
var _hook_t := 0.0
var _lift := 0
var _greeting := false
var _asked := false  # he has had his say about the errand since the hero came up
var _said := -1


func _init(world: Overworld) -> void:
	ow = world
	name = "Harry"
	ow.add_child(self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--harry-bot="):
			bot = (load("res://scripts/harry_bot.gd") as GDScript).new(self, a.trim_prefix("--harry-bot="))


static func book() -> Dictionary:
	if not Run.data.get("harry") is Dictionary:
		Run.data["harry"] = {}
	return Run.data.harry


static func rows() -> Array:
	return Content.list("harry", "stock")


static func row(id: String) -> Dictionary:
	for r: Dictionary in rows():
		if r.id == id:
			return r
	return {}


## How many of a thing are on the cart today (days turn at midnight, UTC, as the smith's do).
static func left(id: String) -> int:
	var b := book()
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	if int(b.get("day", -1)) != day:
		b["day"] = day
		b["bought"] = {}
	return maxi(int(row(id).day) - int((b.bought as Dictionary).get(id, 0)), 0)


## What he asks: a quarter off for anyone in the trade (his quest done, data/quests_harry.json).
static func price(id: String) -> int:
	var full := int(row(id).price)
	return full - full / 4 if Quests.cond("quest:harry_screw") else full


## Buys one. What the slip then says.
func buy(id: String) -> String:
	var cost := price(id)
	if left(id) <= 0:
		return str(Content.file("harry").sold)
	if int(Run.data.gold) < cost:
		return "Needs %d more garlic." % (cost - int(Run.data.gold))
	Run.data.gold -= cost
	book().bought[id] = int(book().bought.get(id, 0)) + 1
	Sfx.ui("coin")
	if id == "long_weight":
		book()["wait"] = WAIT
		_said = -1
		ow.hud._close()
	else:
		Run.add_mat(id, 1)
	Run.save()
	return "Bought for %d garlic. It is in your bag." % cost


# ---------------------------------------------------------------- what the things do

## The bag's button. What a thing says goes on the slip, or, when it closes the bag, in a caption.
func use(id: String) -> void:
	if Run.mat(id) <= 0:
		return
	var hud: Variant = ow.hud
	var weapon := str(Run.data.equipped.weapon)
	var called := str(Items.info(weapon).name)
	match id:
		"elbow_grease":
			if not Gear._can_hone(weapon):
				hud._say("%s is as keen as it goes." % called)
				return
			Run.set_edge(weapon, Run.edge(weapon) + 1)
			ow.refresh_hero()
			hud._say("You put your back into it. %s: edge %d of 5." % [called, Run.edge(weapon)])
		"left_screwdriver":
			var day := int(Time.get_unix_time_from_system() / 86400.0)
			if int(book().get("tight", -1)) == day:
				hud._say(str(Content.file("harry").tight))
				return
			if not Gear._can_hone(weapon):
				hud._say("%s is as keen as it goes." % called)
				return
			book()["tight"] = day
			Run.set_edge(weapon, Run.edge(weapon) + 1)
			Run.add_mat(id, 1)  # it is not used up
			ow.refresh_hero()
			hud._say("Lefty-tighty. %s: edge %d of 5." % [called, Run.edge(weapon)])
		"tartan_paint":
			var worn: Dictionary = book().get_or_add("tartan", {})
			if int(worn.get(weapon, 0)) == 1:
				worn.erase(weapon)
				hud._say("%s is its own colour again. It misses the tartan." % called)
			else:
				worn[weapon] = 1
				hud._say("%s is tartan now. Lovely even stripes." % called)
			ow.refresh_hero()
		"box_of_nowt":
			var n := int(book().get("nowt", 0)) + 1
			book()["nowt"] = n
			var says: Array = Content.list("harry", "nowt")
			if n % BOXES == 0:
				Run.add_whetstones(1)
				Run.data.gold += 100
				Sfx.ui("quest")
				hud._say(str(Content.file("harry").summat))
			else:
				hud._say(str(says[(n - 1) % BOXES % says.size()]))
		"steam_bucket":
			hud._close()
			_steam = STEAM
			Run.captions.append("The steam goes everywhere. Nobody can see you. You cannot see your feet.")
		"skyhook":
			hud._close()
			if ow.get_meta("racing", false):
				Run.captions.append("Not in a race. The stewards have seen that one before.")
				return
			if ow.mover._air or _lift > 0:
				Run.captions.append("Both feet on the ground first.")
				return
			_lift = 2  # the mover starts afresh on its first frame after a page: the hook takes hold on the next
	Run.add_mat(id, -1)
	Sfx.ui("ui_open")
	Run.save()


## Foes that hunt by sight do not see the hero (overworld_interact.gd): the steam is still about.
func hidden() -> bool:
	return _steam > 0.0


## A jump of HOIST metres, counted as a fall from its top, so coming down on a foe opens the fight as any drop does.
func hoist() -> bool:
	var m: Variant = ow.mover
	if not m.try_jump():
		return false
	m._vy = sqrt(2.0 * float(m.JUMP_GRAVITY) * HOIST)
	m._from_y = float(m._air_y) + HOIST
	m._air_spd = maxf(m._air_spd, 6.0)
	_hook_t = 1.7
	if _hook == null:
		_hook = Node3D.new()
		add_child(_hook)
		var o := Toff._new()
		_hook_shape(o, Vector3.ZERO, 40.0)
		Toff._commit({"root": _hook}, o, Kit.baked_mat(), true)
	return true


## A brass hook, point up into a loop, on a rope that goes up and up.
static func _hook_shape(o: Array, at: Vector3, rope: float) -> void:
	var last := at + Vector3(-0.2, 0.12, 0)
	for i in range(1, 8):
		var a := PI + 0.2 + i * 0.6
		var p := at + Vector3(cos(a) * 0.2, 0.16 + sin(a) * 0.2, 0)
		Toff._bar(o, last, p, 0.07, Toff.BRASS)
		last = p
	Toff._bar(o, last, at + Vector3(0, 0.62, 0), 0.07, Toff.BRASS)
	Toff._box(o, at + Vector3(0, 0.6, 0), Vector3(0.16, 0.14, 0.16), Toff.INK)
	Toff._bar(o, at + Vector3(0, 0.7, 0), at + Vector3(0, 0.7 + rope, 0), 0.045, Toff.PAPER)


func _process(delta: float) -> void:
	if ow.duel != null and (_steam > 0.0 or _hook_t > 0.0):  # a fight clears the air
		_steam = 0.0
		_hook_t = 0.0
		_clear()
	if ow.duel != null or ow.war != null or not ow.started:
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		_stand()
		if bot != null:
			bot.tick()
	if _greeting and ow.hud.screen == "":
		_greeting = false
		open_cart()
	if ow.hud.screen != "":
		return
	if _lift > 0:
		_lift -= 1
		if _lift == 0 and not hoist():
			Run.add_mat("skyhook", 1)
			Run.captions.append("The hook slips off. Try it standing still.")
	_waiting(delta)
	_smoke(delta)
	if _hook != null:
		_hook_t -= delta
		_hook.visible = _hook_t > 0.0
		# It lets go at the top and goes on up without the hero.
		var gone := maxf(0.95 - _hook_t, 0.0)
		_hook.position = ow.hero_pos + Vector3(0, 1.9 + gone * 5.0 + gone * gone * 22.0, 0)


func _smoke(delta: float) -> void:
	if _steam <= 0.0:
		return
	_steam -= delta
	if _puffs.is_empty():
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 10
		ball.rings = 5
		for i in 16:
			var mi := MeshInstance3D.new()
			mi.mesh = ball
			mi.material_override = Mats.std({"albedo_color": Color(0.95, 0.95, 0.97, 0.5), "roughness": 1.0, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED})
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_puffs.append(mi)
	for i in _puffs.size():
		var k := fmod(ow._t * 0.45 + i / float(_puffs.size()), 1.0)
		var a := i * 2.4
		var mi: MeshInstance3D = _puffs[i]
		mi.visible = _steam > 0.0
		mi.position = ow.hero_pos + Vector3(cos(a) * (0.55 + k * 0.7), 0.1 + k * 1.9, sin(a) * (0.55 + k * 0.7))
		mi.scale = Vector3(1.15, 0.8, 1.15) * maxf((0.6 + 0.35 * fmod(i * 0.37, 1.0)) * sin(k * PI) * minf(_steam * 0.5, 1.0), 0.01)
	if _steam <= 0.0:
		_clear()
		Run.captions.append(str(Content.file("harry").steam_out))


func _clear() -> void:
	for p: Node in _puffs:
		p.queue_free()
	_puffs = []
	if _hook != null:
		_hook.visible = false


## A long weight is a long wait, beside the cart. Walking off only stops the clock.
func _waiting(delta: float) -> void:
	var to_go := float(book().get("wait", 0.0))
	if to_go <= 0.0 or _here == null:
		return
	if Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(SPOT) > WAIT_REACH:
		if _said >= 0:
			_said = -2
			Run.captions.append(str(Content.file("harry").wander))
		return
	to_go -= delta
	book()["wait"] = maxf(to_go, 0.0)
	var says: Array = Content.list("harry", "wait")
	var at := clampi(int((WAIT - to_go) / WAIT * (says.size() - 1)), 0, says.size() - 1)
	if at != _said:
		_said = at
		Run.captions.append(str(says[at]))
	if to_go <= 0.0:
		book().erase("wait")
		_said = -1
		Run.add_mat("long_weight", 1)
		Run.train("guard", 12)
		Sfx.ui("quest")
		Run.captions.append("You have one long weight. Waiting has made you steadier.")
		Run.save()


# ---------------------------------------------------------------- the cart by the road

func _stand() -> void:
	var off := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(SPOT)
	if _here != null and off > FAR:
		_here.queue_free()
		_here = null
		ow.halls.erase(_ent)
		ow._collect_ents()
	elif _here == null and off < NEAR and _room():
		_build()
	if _here == null:
		return
	for k: Vector2i in ow._chunks:
		var ch: Dictionary = ow._chunks[k]
		if not ch.has("harry") and Rect2(ch.origin, Vector2(Land.CHUNK, Land.CHUNK)).has_point(SPOT):
			ch.harry = true
			var g := _here.position.y
			ch.solids.append(Solids.box(SPOT.x + 0.3, SPOT.y - 1.9, 0.0, 3.1, 1.5, g - 1.0, g + 1.2))
			ch.obstacles.append(Vector3(SPOT.x, SPOT.y, 0.45))
	if off < 26.0 and not Run.data.flags.has("harry_seen"):
		Run.data.flags["harry_seen"] = 1
		Run.captions.append(str(Content.file("harry").seen))


## Not where the player's camp or homestead stands (survey.gd `_stands`).
func _room() -> bool:
	if ow.clan != null and ow.clan.home(Vector3(SPOT.x, 0, SPOT.y)):
		return false
	return ow.build == null or (ow.build.solids_near(SPOT.x, SPOT.y) as Array).is_empty()


func _build() -> void:
	_asked = false
	_here = Node3D.new()
	_here.position = Vector3(SPOT.x, Land.walk_height(SPOT.x, SPOT.y), SPOT.y)
	add_child(_here)
	var man := FighterVisual.add_foe(_here, "npc_harry", Look.npc(ow.places.NPC_LOOKS["harry"], "harry"))
	man.rotation.y = PI - 0.15  # to the road
	_cart()
	_ent = {"id": "harry", "type": "npc", "pos": _here.position, "label": "Harry the tradesman", "height": 2.5, "node": _here, "verb": "TRADE", "use": _greet}
	ow.halls.append(_ent)
	ow._collect_ents()


func _greet() -> void:
	if Run.data.flags.has("harry_met"):
		if not _asked and Quests.marker("harry") != "":
			_asked = true  # the next time it is the cart
			ow.hud.talk(Quests.talk("harry"))
			_asked = Quests.marker("harry") != ""
			return
		open_cart()
		return
	Run.data.flags["harry_met"] = 1
	_greeting = true
	ow.hud.talk({"name": "Harry", "lines": Content.list("harry", "hello"), "choices": []})


func open_cart() -> void:
	if not Look.cel():
		Run.captions.append("Harry: \"Cart's shut in this light. Try the other look.\"")
		return
	ow.hud.open("store")
	ow.hud.tab = "harry"
	ow.hud.gear.come_up()


## The handcart, its long side to the road, in its own frame: Harry stands at the middle, the road is toward +z.
func _cart() -> void:
	var o := Toff._new()
	var c := Vector3(0.3, 0, -1.9)
	var top := c + Vector3(0, 0.86, 0)
	var hand: Object = Kit.hand(ow.terrain)
	if hand.has_method(&"tor"):
		hand.into = o  # the modelled cart (land/climb_parts.gd), into this one mesh
		hand.put("cart", c, Kit.mat("harry_cart", Color.WHITE, 0.9, 0.0, true))
	else:
		_boxes(o, c, top)
	# The steam in its bucket, and the skyhook: a hook on a rope that goes up to nothing.
	for i in 3:
		Toff._lathe(o, top + Vector3(-0.55 + i * 0.07, 0.36 + i * 0.2, 0.32 - i * 0.04), [[0.0, 0.0], [0.15 - i * 0.03, 0.09], [0.12 - i * 0.03, 0.2], [0.0, 0.25]], 7, [Toff.PAPER])
	_hook_shape(o, Vector3(-2.3, 1.25, -1.0), 15.0)
	Toff._commit({"root": _here}, o, Kit.baked_mat(), true)
	var lamp := Toff._new()
	Toff._lathe(lamp, c + Vector3(1.3, 2.02, 0.95), [[0.0, 0.0], [0.1, 0.02], [0.15, 0.16], [0.1, 0.32], [0.0, 0.34]], 8, [Color("#FFB347")])
	Toff._commit({"root": _here}, lamp, Kit.mat("harry_lamp", Color("#FFB347"), 0.5, 2.2), false)
	_words("HARRY\nTRADESMAN", c + Vector3(-0.0, 3.22, 1.27), 0.0042, Toff.PAPER)
	_words("NO JOB\nTOO ODD", Vector3(2.35, 1.05, 0.45), 0.003, Toff.INK)


## The cart as the phone tier has it.
static func _boxes(o: Array, c: Vector3, top: Vector3) -> void:
	# Bed, sides, legs and shafts.
	Toff._box(o, c + Vector3(0, 0.72, 0), Vector3(3.0, 0.14, 1.3), WOOD)
	for z: float in [-0.62, 0.62]:
		Toff._box(o, c + Vector3(0, 0.86, z), Vector3(3.0, 0.24, 0.08), WOOD.darkened(0.12))
		Toff._bar(o, c + Vector3(-1.5, 0.78, z * 0.8), c + Vector3(-2.5, 0.62, z * 0.8), 0.1, DARK)
	Toff._bar(o, c + Vector3(-2.45, 0.62, -0.5), c + Vector3(-2.45, 0.62, 0.5), 0.09, DARK)
	Toff._box(o, c + Vector3(-1.25, 0, 0.5), Vector3(0.12, 0.74, 0.12), DARK)
	Toff._box(o, c + Vector3(-1.25, 0, -0.5), Vector3(0.12, 0.74, 0.12), DARK)
	for z: float in [-0.78, 0.78]:
		_wheel(o, c + Vector3(0.75, 0.62, z))
	# Four posts and a roof of tiles, its fringe red and paper.
	for x: float in [-1.35, 1.35]:
		for z: float in [-0.55, 0.55]:
			Toff._box(o, c + Vector3(x, 0.8, z), Vector3(0.1, 1.95, 0.1), DARK)
	for i in 4:
		var k := i / 4.0
		Toff._block(o, Transform3D(Basis.IDENTITY, c + Vector3(0, 2.72 + i * 0.13, 0)), 3.9 - k * 1.5, 0.15, 2.3 - k * 2.0, Toff.TILE.lightened(0.05 * (i % 2)), 0.9)
	Toff._bar(o, c + Vector3(-1.35, 3.3, 0), c + Vector3(1.35, 3.3, 0), 0.16, Toff.INDIGO)
	for i in 9:
		Toff._box(o, c + Vector3(-1.6 + i * 0.4, 2.44, 1.08), Vector3(0.39, 0.3, 0.04), Toff.RED if i % 2 == 0 else Toff.PAPER)
	# What is laid out: a tin of tartan paint, a bucket of steam, a glass hammer in its case, boxes of nowt, a long weight.
	Toff._lathe(o, top + Vector3(-1.05, 0, 0.3), [[0.0, 0.0], [0.17, 0.0], [0.17, 0.32], [0.0, 0.33]], 10, [Toff.RED, Toff.RED, Toff.BRASS])
	Toff._lathe(o, top + Vector3(-1.05, 0.1, 0.3), [[0.178, 0.0], [0.178, 0.05]], 10, [Toff.INDIGO])
	Toff._lathe(o, top + Vector3(-1.05, 0.2, 0.3), [[0.178, 0.0], [0.178, 0.03]], 10, [Toff.BRASS])
	Toff._lathe(o, top + Vector3(-0.55, 0, 0.32), [[0.0, 0.0], [0.17, 0.0], [0.24, 0.36], [0.2, 0.36], [0.0, 0.3]], 10, [Toff.SLATE, Toff.GRIT_LIT, Toff.GRIT_LIT, Toff.PAPER])
	Toff._box(o, top + Vector3(0.1, 0, 0.3), Vector3(0.62, 0.07, 0.4), Toff.INDIGO)
	Toff._bar(o, top + Vector3(-0.12, 0.13, 0.36), top + Vector3(0.24, 0.13, 0.26), 0.06, Color("#BFE8EE"))
	Toff._box(o, top + Vector3(0.27, 0.07, 0.25), Vector3(0.12, 0.13, 0.28), Color("#BFE8EE"))
	for i in 3:
		Toff._box(o, top + Vector3([0.72, 1.06, 0.88][i], [0.0, 0.0, 0.28][i], 0.28), Vector3(0.3, 0.27, 0.3), Color("#C89A63"), [0.1, -0.12, 0.3][i], Color("#E0B982"))
	Toff._lathe(o, top + Vector3(0.0, 0, -0.3), [[0.0, 0.0], [0.24, 0.0], [0.24, 0.55], [0.08, 0.62], [0.08, 0.76], [0.0, 0.78]], 8, [Toff.GRIT])
	# A ladder against the cart's end, longer than anyone needs.
	for z: float in [-0.2, 0.2]:
		Toff._bar(o, c + Vector3(2.7, 0, z), c + Vector3(1.75, 4.6, z), 0.08, WOOD)
	for i in 9:
		var k := (i + 0.7) / 9.6
		Toff._bar(o, c + Vector3(2.7 - 0.95 * k, 4.6 * k, -0.2), c + Vector3(2.7 - 0.95 * k, 4.6 * k, 0.2), 0.06, WOOD)
	Toff._box(o, Vector3(-2.3, 0.62, -1.0), Vector3(0.62, 0.52, 0.62), Color("#C89A63"), 0.3, Color("#E0B982"))
	for s: float in [-0.24, 0.24]:
		Toff._bar(o, Vector3(-2.3 + s, 1.12, -1.0), Vector3(-2.3, 1.36, -1.0), 0.03, Toff.PAPER)
	# The sign over the fringe, and the small one on a post that is always out.
	Toff._box(o, c + Vector3(0, 2.86, 1.2), Vector3(2.7, 0.72, 0.08), Toff.INK)
	Toff._box(o, c + Vector3(0, 2.91, 1.22), Vector3(2.58, 0.62, 0.08), CLOTH)
	Toff._box(o, Vector3(2.35, 0, 0.35), Vector3(0.09, 1.15, 0.09), DARK)
	Toff._box(o, Vector3(2.35, 0.8, 0.41), Vector3(0.9, 0.5, 0.06), Toff.PAPER)


static func _wheel(o: Array, at: Vector3) -> void:
	for i in 10:
		var a := Vector3(cos(TAU * i / 10.0), sin(TAU * i / 10.0), 0) * 0.56
		var b := Vector3(cos(TAU * (i + 1) / 10.0), sin(TAU * (i + 1) / 10.0), 0) * 0.56
		Toff._bar(o, at + a, at + b, 0.1, DARK)
		if i % 2 == 0:
			Toff._bar(o, at, at + a, 0.06, WOOD)
	Toff._box(o, at - Vector3(0, 0.09, 0), Vector3(0.18, 0.18, 0.18), Toff.BRASS)


func _words(text: String, at: Vector3, size: float, col: Color) -> void:
	var l := Label3D.new()
	l.font = (load("res://scripts/brush.gd") as GDScript).call(&"font")
	l.font_size = 48
	l.pixel_size = size
	l.line_spacing = -10.0
	l.text = text
	l.modulate = col
	l.outline_size = 0
	l.position = at
	l.visibility_range_end = 45.0
	_here.add_child(l)
