extends RefCounted
## The Quiet Lot (docs/HIDDEN.md): twelve ninja who hid from a rent man one afternoon and were too good at it. One hideout in each
## region, each behind a trick of its own, on no map; a page of their story in each, in the order they are found; and at a table by
## Ballusbag's canal path twelve odd things standing about, which are them.
##
## One of play.gd's kinds. One hideout at a time is there, the one the hero is near; its frame has +z toward the nearest road, its den
## at the middle (hidden_parts.gd draws it, tools/region_more/hidden.py is where). The save's `hidden`: {"in": dens got into, "read":
## dens whose page is read, in order, "rent": 1}. `--hidden-at=<region>` (or `party`) puts the hero before one.

const Kit := preload("res://scripts/overworld_kit.gd")
const Toff := preload("res://scripts/toff_kit.gd")
const Mats := preload("res://scripts/mats.gd")
const Solids := preload("res://scripts/solids.gd")
const Parts := preload("res://land/hidden_parts.gd")
const REGIONS_GD := "res://land/regions.gd"

const SEEN := 70.0
const GONE := 88.0
const CLEAR := 9.0       # nothing grows this far round a site's middle, which is 2 m before its den
const STIR := 18.0       # the charm by an unfound one moves when the hero is this near
const PARTY := Vector2(-52, 50)
const RENT := 1200

## where, which way its front looks (degrees), garlic, what it teaches, what it says when it is found, how the other dens speak of it
const SITES := {
	"meadow": [Vector2(16, -110), 260, 150, "foraging", "The scarecrow goes round once more by itself, says 'Left a bit,' and falls over. Behind it a haystack opens.",
		"PALE ACRES, UP THE TOWER ROAD. HE LOOKS EVERYWHERE BUT AT THE HAY. THREE TIMES ROUND AND HE'S GIDDY."],
	"forest": [Vector2(-164, -2), 120, 180, "woodcutting", "The shadow holds its breath, with you in its lap. Then it sighs, and moves over, and the hump beside it has a door.",
		"GIBBET WOOD, BY THE ROAD'S END. A TREE THAT DRINKS TEA. SIT QUIET IN ITS LAP."],
	"marsh": [Vector2(-108, 134), 70, 220, "fishing", "The reeds part. They were on a rail.",
		"MIREFEN. DUCKS CAN FLOAT. ASK YOURSELF WHY THAT ONE'S STOOD UP."],
	"quarry": [Vector2(144, -106), 255, 200, "mining", "You go through the rock. The rock was forty yards of good canvas.",
		"THE DELF, UP THE NORTH ROAD. A ROCK WITH A HEM. GO AT IT LIKE YOU MEAN IT."],
	"ruins": [Vector2(104, -154), 95, 240, "agility", "The wall goes round, and you go round with it.",
		"KINGSRUBBLE. THREE CRANES ON A WALL. ONE'S A BAT. LEAN ON THE BAT."],
	"ashlands": [Vector2(-20, -190), 80, 300, "smithing", "The light stops on the black columns, and the black columns, caught, go back down.",
		"THE ASHLANDS. THE LANTERN SKIPS A PLACE. CATCH IT SKIPPING."],
	"moor": [Vector2(440, 162), 260, 300, "cooking", "You walk in through the screen. Three of them were there. None of them is now. The tea is still hot.",
		"BAHT'AT MOOR. NOBODY HOME BY DAY. GO STRAIGHT IN OF A NIGHT."],
	"strid": [Vector2(332, -134), 230, 280, "agility", "You have got behind it. The boulder stops. 'Fair enough,' says the boulder.",
		"STRID WOODS. IT NEVER SHOWS ITS BACK. YOU'VE LEGS. IT HASN'T."],
	"brim": [Vector2(480, 14), 155, 320, "mining", "Four times together, you and the echo. 'Oh, all right,' says the echo, and the rock sits down.",
		"BRIMSTONE. THE ECHO'S LATE BECAUSE IT'S HIM DOING IT. RING WHEN HE RINGS."],
	"cove": [Vector2(468, -186), 255, 340, "foraging", "The fox says 'Ow.' The other four look at it.",
		"MALHOLLOW, UP TOP. FIVE FOXES. STAND OFF AND WATCH THEIR EYES, THEN TAP THE ONE THAT'S ALIVE."],
	"edge": [Vector2(300, 222), 40, 360, "agility", "The well is three feet deep. The rungs go sideways.",
		"HOWARTH EDGE. NO WATER, NO BUCKET, AND SLIPPERS BY THE WELL. JUMP IN."],
	"nab": [Vector2(468, 306), 5, 400, "fletching", "The crow squeaks. Something under the cairn goes 'ding'.",
		"THE NABS. A CROW THAT'S NEVER FLOWN. IT'S THE DOORBELL. SHOOT IT."],
}
## What hides the den, how tall that is, and the den. An empty one has no such thing, or one of its own.
const COVER := {"meadow": ["hid_rick", 4.2, "hid_rick_open"], "forest": ["hid_mound", 2.4, "hid_turf"], "marsh": ["hid_reeds", 2.6, "hid_hut"], "quarry": ["hid_cloth", 3.2, "hid_cell"],
	"ruins": ["hid_rock", 2.0, ""], "ashlands": ["basalt", 6.0, ""], "moor": ["", 0.0, ""], "strid": ["", 0.0, ""], "brim": ["hid_rock", 3.2, "hid_cell"], "cove": ["hid_rock", 3.2, "hid_cell"],
	"edge": ["hid_mound", 2.4, "hid_turf"], "nab": ["hid_cairn", 2.8, "hid_cell"]}
## What is said to somebody who is going about it wrong: once a visit.
const WRONG := {
	"meadow": "The scarecrow finds its feet again. It had been getting a bit giddy.",
	"forest": "The shadow shifts along, to make room. There is more room in its lap.",
	"marsh": "Into the drink. The duck is not floating, you notice. The duck is standing.",
	"quarry": "You walk into the rock. It gives a bit, and somebody inside says 'Careful.' A walk won't do it.",
	"ruins": "You lean on the wall. It is a wall. Its crane is the right way up, too.",
	"ashlands": "It went past one. There are six ways it could look and it only ever stops at five.",
	"moor": "A paper screen in a field. You look behind it. Field. Whoever it is, they're on nights.",
	"strid": "The boulder turns to face you. It does it politely. It is not very quick.",
	"brim": "The echo is late. Then it coughs. Ring again just as it answers, and see how it likes that.",
	"cove": "You tap a stone fox on the nose. It is a stone fox. Along the row, somebody shuts their eyes and changes places.",
	"edge": "You look down the well. There's warm air coming up, and toast. It wants jumping in.",
	"nab": "A crow on a pole. You wave your arms. It nods, on a string.",
}
## The thing of their own in each den, by its front corner: what one does with it, what it is, what comes of that.
const OWN := {
	"meadow": ["TRY", "Three hats", "You try a hat on. Outside, the scarecrow's arm comes up, slowly, and waves. You put the hat back."],
	"forest": ["HOLD UP", "A cut-out on a stick", "You hold it to the lamp. Your shadow has a cup of tea. You can almost taste it."],
	"marsh": ["KNOCK ON", "A wooden duck", "You knock on the duck. Somewhere out on the water, something knocks back."],
	"quarry": ["STIR", "Pots of grey", "STONE, DARKER STONE, STONE IN THE WET, and MOSS (GO EASY). The moss is nearly all gone."],
	"ruins": ["TURN", "A picture on an easel", "You turn the crane the right way up. It looks wrong. You turn it back."],
	"ashlands": ["SPIN", "A potter's wheel", "You spin the wheel. It goes round six times and stops on five."],
	"moor": ["BORROW", "Three neighbours on sticks", "You waggle a neighbour. It is good company. It lets you win at cards."],
	"strid": ["PUSH", "A capstan", "You lean on the bar and the whole room thinks about it. 'I've only just sat down,' says the boulder."],
	"brim": ["LISTEN AT", "An ear trumpet", "You listen. It's you, saying nothing, about a second ago."],
	"cove": ["STROKE", "A stone fox's head", "You stroke its nose. On the wall, the face for Wednesday looks put out."],
	"edge": ["TRY", "Slippers for visitors", "You try a slipper. It's warm. They have all been kept warm."],
	"nab": ["WIND", "A winch and a string", "You wind it a turn. Up on its pole the crow nods twice, and says 'ding'."],
}
const PAGES := [
	"Page one. 'We are the Quiet Lot, twelve of us, and nobody hides better. Lord Clifford's man came about the rent. So we hid. It was only meant to be for the afternoon.'",
	"Page two. 'He went. Then there was the matter of who should come out first. It would have given the others away. So nobody did, out of manners.'",
	"Page three. 'For safety each of us dug a place and told nobody where. We had a meeting to arrange it. I have since thought of some questions for the next meeting.'",
	"Page four. 'We have a password, so as to know each other again. It is a very good one. I've been trying to guess it for years.'",
	"Page five. 'I think I saw Number Seven today. It was a bush. I nodded, in case. It is the best evening I have had since the spring.'",
	"Page six. 'We each write once a year to the next den along. Mine comes back every time, NOT KNOWN AT THIS ADDRESS. It's my own handwriting. I am very thorough.'",
	"Page seven. 'Word came that the town was hiring trackers to find the lost clan. Good money. So we took the job. We looked for a fortnight and found no trace of us. We were very proud.'",
	"Page eight. 'Every clan has a chief. Ours hid first, so nobody saw which one it was. I've a feeling it might be me. I've said nothing. It would only worry them.'",
	"Page nine. 'I worked it out. The rent was four garlic. Each. We could have had a whip-round.'",
	"Page ten. 'Stood in the market today next to a man who said we were all long gone. I was holding his coat. He thanked me and hung his hat on me.'",
	"Page eleven. 'We eat together every night, all twelve, by the canal path outside the town wall. Nobody knows that anybody else is there. I had to fetch my own chair. I think it was Number Four.'",
	"Page twelve. It is in a different hand. 'I came about the rent. They'd gone so well that I sat down to wait, and I got quite good at it. I'm Number Twelve. There's nobody left to hide from. Would somebody tell them? The password is TEA'S READY.'",
]
const TOLD := "You say it out loud. 'Tea's ready.' A long way off, by the canal path outside Ballusbag's west wall, twelve chairs scrape."
const TABLE := [  # before they have been told
	"A table laid for twelve, and a board: RESERVED. There is nobody here. There's a bush, and a bell, and some other things. The tea is hot.",
	"You have the feeling of being watched by a number of objects.",
	"One cup is a bit emptier than it was. The cairn is looking at the sky."]
const TALK := [
	"'Arrears,' says the rent man, and counts %d garlic into your hand. 'I can't very well give it to Lord Clifford. He's been dead since I sat down.'",
	"'We don't know which of us is the bush,' says the cook. 'Nobody likes to ask. It's had two helpings.'",
	"'Twelve,' says the rent man, counting heads. 'Twelve,' he says again. He does this all day. He looks very happy.",
	"The lantern has the sugar. It has had the sugar for some time. Nobody has said anything.",
	"'I said it was the chief,' says the cook, 'and all of them went quiet. So now we've twelve.'",
	"'You found me by the slippers?' says a voice. You look at the well. 'I'd just had that floor done,' says the well.",
	"'We thought we might try hiding again,' says the rent man. 'For old times' sake. Just the afternoon.' Everybody puts their cup down. 'No,' says the bush.",
]
## The ones at the table: what each is dressed as, its size, where it stood before, how high its eyes are, how far forward.
const LOT := [["scarecrow", 0.8, Vector2(-5.6, -3.0), 1.5, 0.2], ["hid_mound", 0.24, Vector2(-4.0, -4.3), 0.42, 0.55], ["hid_lantern", 0.6, Vector2(-2.3, -3.4), 1.16, 0.26], ["hid_cairn", 0.3, Vector2(-0.6, -4.6), 0.6, 0.48],
	["hid_bell", 0.46, Vector2(1.2, -3.5), 0.9, 0.22], ["hid_cloth", 0.25, Vector2(3.0, -4.4), 0.45, 0.66], ["fox", 0.6, Vector2(4.6, -3.1), 1.29, 0.19], ["hid_panel", 0.62, Vector2(5.9, -1.4), 0.95, 0.1],
	["hid_screen", 0.5, Vector2(-5.8, 1.6), 0.9, 0.12], ["hid_reeds", 0.3, Vector2(5.9, 1.5), 0.55, 0.7], ["hid_well", 0.34, Vector2(-4.5, 3.6), 0.0, 0.0], ["hid_rick", 0.25, Vector2(4.6, 3.7), 0.0, 0.0]]

const SEATS := [Vector3(-2.7, -1.45, 0), Vector3(-1.6, -1.6, 0), Vector3(-0.5, -1.45, 0), Vector3(0.6, -1.6, 0), Vector3(1.7, -1.45, 0), Vector3(2.8, -1.6, 0),
	Vector3(-4.1, -0.9, 1.0), Vector3(4.2, -0.9, -0.9), Vector3(-5.5, 1.3, 1.2), Vector3(5.5, 1.3, -1.2)]  # x, z, turn

const SCARE := Vector3(0, 0, 5.6)
const LAP := Vector3(-4.4, 0, 4.4)
const WALK := [Vector2(1.4, 8.4), Vector2(1.4, 6.3), Vector2(-1.5, 5.3), Vector2(-1.5, 3.6), Vector2(0.4, 2.9), Vector2(0.4, 1.8)]  # hidden.py WALK
const POND := Vector2(0, 1.5)
const PANELS := [-2.15, 0.0, 2.15]
const LANTERN := Vector3(-3.8, 0, 4.4)
const LAMP_SPEED := 0.85  # radians a second
const BOULDER_SPEED := 1.45
const BELL := Vector3(-4.0, 0, 4.2)
const LATE := 1.7        # seconds the echo takes, and how near to it a stroke counts as with it
const WITH := 0.42
const WELL := Vector3(0, 0, 4.8)
const CROW := Vector3(-3.3, 5.0, 4.4)

var ow: Overworld
var ents: Array = []
var here := ""           # the region whose site stands now, "party", or nothing
var open := false
var root: Node3D
var n := {}              # the site's moving things by name
var solids: Array = []
var t := 0.0
## What a trick is counting: laps, seconds, strokes, whichever it is.
var count := 0.0
var step := 0
var pick := 0
var turning := 0.0
var _last := 0.0
var _due := -9.0
var _rung := false
var _on := false
var _n := 0
var _told := false       # its WRONG line has been said this visit
var _stirred := false
var _fall := -1.0        # the cover, going
var _spin := -1.0
var _bits: Array = []    # [node, born, life, from, speed, size]
var _sink_was := Vector3.INF
var _line := 0
var _shy := 0.0
var _was_near := false


func _init(owner_world: Overworld) -> void:
	ow = owner_world
	_on = (load("res://land/play.gd") as GDScript).live(ow, "hidden")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hidden-at="):
			_on = true
			go_to.call_deferred(a.trim_prefix("--hidden-at="))


## regions.gd asks as each chunk's scatter is rolled: nothing grows or stands on a site.
static func build(world: Node3D, job: Dictionary) -> void:
	if not (load("res://land/play.gd") as GDScript).live(world, "hidden") and not Run.args_ask(["--hidden-at="]):
		return
	for id: String in SITES.keys() + ["party"]:
		var c := circle(id)
		if Rect2(job.origin, Vector2(Land.CHUNK, Land.CHUNK)).grow(c.z + 2.0).has_point(Vector2(c.x, c.y)):
			(load(REGIONS_GD) as GDScript)._clear(job, c)


static func circle(id: String) -> Vector3:
	if id == "party":
		return Vector3(PARTY.x, PARTY.y, 7.0)
	var at: Vector2 = SITES[id][0] + Vector2(0, 2).rotated(-deg_to_rad(SITES[id][1]))
	return Vector3(at.x, at.y, CLEAR)


static func store() -> Dictionary:
	if not (Run.data.get("hidden") is Dictionary):
		Run.data["hidden"] = {}
	var s: Dictionary = Run.data["hidden"]
	for k: String in ["in", "read"]:
		if not (s.get(k) is Array):
			s[k] = []
	return s


func all_read() -> bool:
	return SITES.keys().all(func(id: String) -> bool: return id in store().read or _held(id))  # a den under somebody's camp is let off


## Before a site, looking at it.
func go_to(id: String) -> void:
	if id != "party" and not SITES.has(id):
		return
	var yaw := 0.0 if id == "party" else deg_to_rad(SITES[id][1])
	var at: Vector2 = (PARTY if id == "party" else SITES[id][0]) + Vector2(0, 12.5 if id != "party" else 7.5).rotated(-yaw)
	_put(Vector3(at.x, 0, at.y), yaw)
	ow.cam_yaw = yaw


func _put(at: Vector3, yaw: float) -> void:
	at.y = ow.walk_y(at.x, at.z)
	ow.hero_pos = at
	ow.hero.position = at
	ow.hero_yaw = yaw
	ow._last_safe = at
	var m: Node = ow.mover
	m.reset_motion()
	m._on = false
	m._feet = at.y
	m._end_xz = Vector2(at.x, at.z)


# ---------------------------------------------------------------- once a frame

func frame(delta: float) -> void:
	if not _on:
		return
	t += delta
	_n += 1
	if _n % 20 == 1:
		_near()
	if here == "":
		return
	_float()
	if here == "party":
		_party(delta)
		return
	var h := _h()
	var far := Vector2(h.x, h.z).length()
	_cover(delta)
	if open:
		if here == "ruins":
			_lean(delta, h)
		elif here == "marsh":
			_wade(h)
		elif here == "moor":
			(n.night as Node3D).visible = _dark() > 0.5
		return
	_stir(far)
	match here:
		"meadow":
			_scarecrow(delta, h)
		"forest":
			_shadow(delta, h)
		"marsh":
			_wade(h)
		"quarry":
			var gust := maxf(sin(t * 0.9), 0.0) * sin(t * 7.0) * 0.022
			(n.cover as Node3D).scale = Vector3(1.0 + gust, 1.0 - gust * 1.6, 1.0 - gust)
			if _pushing(Vector3(-h.x, 0, -h.z)) and far < 4.0:
				_wrong()
		"ruins":
			_lean(delta, h)
		"ashlands":
			_lantern(delta)
		"moor":
			_screen(h)
		"strid":
			_boulder(delta, h)
		"brim":
			_echo()
		"cove":
			_foxes(h)
		"edge":
			if far < 9.0 and Vector2(h.x - WELL.x, h.z - WELL.z).length() < 2.3 and not ow.mover.airborne():
				count += delta
				if count > 2.0:
					_wrong()
		"nab":
			_crow(h)


## Puts up the site the hero has come near, and lets it go when they have gone.
func _near() -> void:
	var at := Vector2(ow.hero_pos.x, ow.hero_pos.z)
	if here != "":
		var c := circle(here)
		if at.distance_to(Vector2(c.x, c.y)) > GONE or _held(here):
			_down()
		return
	for id: String in SITES.keys() + ["party"]:
		var c := circle(id)
		if at.distance_to(Vector2(c.x, c.y)) < SEEN and not _held(id):
			_up(id)
			return


## Somebody has taken the ground: a home's or a clan's comes first.
func _held(id: String) -> bool:
	return (load(REGIONS_GD) as GDScript)._held(ow, circle(id))


func _h() -> Vector3:
	return root.transform.affine_inverse() * ow.hero_pos


## The ground at a spot of the site, in its own metres.
func _g(x: float, z: float) -> Vector3:
	var w := root.transform * Vector3(x, 0, z)
	return Vector3(x, Land.height(w.x, w.z) - root.position.y, z)


func _dark() -> float:
	return 1.0 if sin(float(ow.sky._day) * TAU) * 1.3 + 0.5 < 0.2 else 0.0


## The hero is walking at something in the direction `dir` of the site.
func _pushing(dir: Vector3) -> bool:
	var m: Node = ow.mover
	return m._amount > 0.4 and not m.airborne() and (root.basis * dir).normalized().dot(m._in_dir as Vector3) > 0.6


func _say(words: String) -> void:
	Run.captions.append(words)


func _wrong() -> void:
	if not _told:
		_told = true
		if here == "marsh" and not Run.captions.is_empty() and str(Run.captions[-1]).begins_with("Into the drink"):
			Run.captions.pop_back()
		_say(WRONG[here])


func _sound(name: String, db := -8.0, pitch := 1.0) -> void:
	if ow.sfx != null:
		ow.sfx.play(name, db, 0.03, pitch)


# ---------------------------------------------------------------- up and down

func _up(id: String) -> void:
	here = id
	open = id != "party" and id in store()["in"]
	root = Node3D.new()
	var at: Vector2 = PARTY if id == "party" else SITES[id][0]
	var y := Land.height(at.x, at.y)
	for i in 10:
		var q := at + Vector2.from_angle(TAU * i / 10.0) * 2.8
		y = maxf(y, Land.height(q.x, q.y))
	root.position = Vector3(at.x, y, at.y)
	root.rotation.y = 0.0 if id == "party" else deg_to_rad(SITES[id][1])
	ow.add_child(root)
	count = 0.0
	step = 0
	turning = 0.0
	_last = 0.0
	_due = -9.0
	_rung = false
	_told = false
	_stirred = false
	_fall = -1.0
	_spin = -1.0
	_was_near = false
	if id == "party":
		_lay()
		return
	if not open:
		_charm()
		if COVER[id][0] == "basalt":
			n["cover"] = _reg("basalt", Vector3.ZERO, 0.4, 0.95)
		elif COVER[id][0] != "":
			n["cover"] = Parts.put(COVER[id][0], root, Vector3(0, 0, -0.9 if id == "ruins" else 0.0), 0.0, 0.62 if id == "ruins" else 1.0)
	_trick()
	if open:
		_den()
	_walls()


func _down() -> void:
	if root != null:
		root.queue_free()
	root = null
	here = ""
	n.clear()
	_bits.clear()
	solids.clear()
	ents = []
	for k: String in _regs:
		(load(REGIONS_GD) as GDScript)._let_go(k)
	_regs.clear()
	Parts.let_go()


var _regs: Array = []


## One of the regions' own pieces (tools/region_parts.py), which the land may have up elsewhere too.
func _reg(kind: String, at: Vector3, yaw := 0.0, size := 1.0, on: Node3D = null) -> MeshInstance3D:
	var regions: GDScript = load(REGIONS_GD)
	var mi := MeshInstance3D.new()
	mi.mesh = regions._mesh("reg_" + kind)
	regions._used[kind] = int(regions._used.get(kind, 0)) + 1
	_regs.append(kind)
	if kind == "scarecrow":
		Kit.dress()._trees[mi.mesh] = 0.01
	mi.material_overlay = Kit.tree_hull(mi.mesh)
	mi.position = at
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * size
	(root if on == null else on).add_child(mi)
	return mi


## The things that are there whether it has been found or not.
func _trick() -> void:
	match here:
		"meadow":
			n["man"] = _reg("scarecrow", _g(SCARE.x, SCARE.z), 0.6)
			if open:
				(n.man as Node3D).rotation = Vector3(-1.35, 2.6, 0)
				(n.man as Node3D).position.y += 0.15
		"forest":
			var tree := _reg("cedar", _g(-5.4, 1.2), 0.3, 0.8)
			tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it has its own
			if not open:
				_lay_shadow()
		"marsh":
			Parts.put("hid_pond", root)
			for k in 3:
				var p := Vector2(1.4, 6.5) if k == 0 else Vector2(-1.5, 4.4) if k == 1 else Vector2(3.9, 2.4)
				var d := Node3D.new()
				d.position = Vector3(p.x, 0.0 if k == 2 else 0.24, p.y)
				d.rotation.y = 1.9 * k + 0.5
				root.add_child(d)
				Parts.put("own_marsh", d, Vector3(-1.5, 0.05, -0.5))
				if k < 2:  # on its feet
					var o := Toff._new()
					for s: float in [-0.08, 0.08]:
						Toff._bar(o, Vector3(s, -0.1, 0.02), Vector3(s, 0.2, 0), 0.035, Toff.BRASS)
					Toff._commit({"root": d}, o, Kit.baked_mat(), false)
				n["duck%d" % k] = d
		"ruins":
			Parts.put("hid_wall", root)
			n["panel"] = Parts.put("hid_panel", root, Vector3(PANELS[2], 0, 1.9), 0.07)
		"ashlands":
			var l := Node3D.new()
			l.position = _g(LANTERN.x, LANTERN.z)
			root.add_child(l)
			n["lantern"] = Parts.put("hid_lantern", l)
			pick = 2
			l.rotation.y = _lamp_at(0 if open else pick)
			var o := Toff._new()
			Toff._quad(o, Vector3(-0.3, 0.16, 0.9), Vector3(0.3, 0.16, 0.9), Vector3(1.7, 0.22, 7.0), Vector3(-1.7, 0.22, 7.0), Vector3.UP, Color.WHITE, Vector3.ZERO)
			Toff._commit({"root": l}, o, _glass("beam", Color(1.0, 0.72, 0.3, 0.34)), false)
			if not open:
				_button("hidden_lantern", "TURN", "A stone lantern", l.position, turn)
		"moor":
			Parts.put("hid_screen", root, Vector3(0, 0, 2.3))
			var night := Node3D.new()
			night.position = Vector3(0, 0, 2.3)
			root.add_child(night)
			for q: Array in [[-1.4, 0.3, 17], [0.0, 0.07, 0], [1.4, 0.3, -17]]:
				var b := QuadMesh.new()
				b.size = Vector2(1.24, 1.78)
				var lit := MeshInstance3D.new()
				lit.mesh = b
				lit.material_override = Kit.mat("hidden_paper", Color("#FFEBC0"), 0.6, 0.55)
				lit.position = Vector3(q[0], 1.02, q[1])
				lit.rotation_degrees.y = q[2]
				night.add_child(lit)
			if not open:
				n["shades"] = Parts.put("hid_shades", night, Vector3(0, 0, 0.06))
				_ball(Vector3(1.9, 0.12, 2.9), 0.09, Toff.PAPER)  # somebody's cup, in the day
			night.visible = _dark() > 0.5
			n["night"] = night
		"strid":
			var b := Parts.put("hid_boulder", root)
			n["boulder"] = b
			if not open:
				b.rotation.y = PI
				var o := Toff._new()
				for i in 40:  # the ground it has worn
					var a := TAU * i / 40.0
					var c := TAU * (i + 1) / 40.0
					var q: Array = []
					for e: Vector2 in [Vector2(a, 3.0), Vector2(c, 3.0), Vector2(c, 3.75), Vector2(a, 3.75)]:
						q.append(_g(sin(e.x) * e.y, cos(e.x) * e.y) + Vector3.UP * 0.06)
					Toff._quad(o, q[0], q[1], q[2], q[3], Vector3.UP, Color("#4A3D30"), Vector3.ZERO)
				Toff._commit({"root": root}, o, Kit.baked_mat(), false)
		"brim":
			n["bell"] = Parts.put("hid_bell", root, _g(BELL.x, BELL.z), 0.5)
			_button("hidden_bell", "RING", "A bell", _g(BELL.x, BELL.z), ring)
		"cove":
			pick = (_n * 7 + 3) % 5
			for k in 5:
				if open and k == 4:
					break  # that one has gone in
				var at := _g(-3.6 + 1.8 * k, 4.6)
				var f := _reg("fox", at, 0.0, 0.8)
				var eyes := Node3D.new()
				f.add_child(eyes)
				for s: float in [-0.13, 0.13]:
					var e := _ball(Vector3(s, 2.15, 0.3), 0.055, Color("#FFCB7A"), eyes)
					e.material_override = Kit.mat("hidden_lamp", Color("#FFCB7A"), 0.5, 1.6)
				n["fox%d" % k] = f
				n["eyes%d" % k] = eyes
				if not open:
					_button("hidden_fox%d" % k, "TAP", "A stone fox", at + Vector3(0, 0, 0.5), tap.bind(k))
		"edge":
			Parts.put("hid_well", root, _g(WELL.x, WELL.z))
			Parts.put("own_edge", root, _g(0.6, 5.2) + Vector3.DOWN * 0.07, 0.0)
		"nab":
			var foot := _g(CROW.x, CROW.z)
			var o := Toff._new()
			Toff._bar(o, foot - Vector3(0, 0.3, 0), Vector3(CROW.x, CROW.y, CROW.z), 0.11, Color("#8C6C4C"))
			Toff._bar(o, CROW + Vector3(-0.35, -0.03, 0), CROW + Vector3(0.35, -0.03, 0), 0.07, Color("#8C6C4C"))
			Toff._bar(o, CROW, Vector3(-0.9, 1.9, 1.2), 0.025, Color("#C9B27C"))
			Toff._commit({"root": root}, o, Kit.baked_mat(), true)
			n["crow"] = Parts.put("hid_crow", root, CROW, 0.4)


func _button(id: String, verb: String, label: String, at: Vector3, use: Callable) -> void:
	ents = ents + [{"id": id, "type": "spot", "verb": verb, "pos": root.transform * at, "label": label, "height": 2.4, "node": null, "use": use}]


## The room, each ninja's own (hidden.py room_*), with its chest always in the same corner and one thing to try.
func _den() -> void:
	var on: Node3D = n.boulder if here == "strid" else root
	var turned := PI if here == "ruins" else 0.0
	if COVER[here][2] != "":
		Parts.put(COVER[here][2], root)
	elif here == "ashlands":
		for k in 5:
			var a := deg_to_rad(108.0 + 36.0 * k)
			_reg("basalt", Vector3(sin(a) * 3.1, -0.2, cos(a) * 2.9), k * 1.3, 0.3 + 0.06 * (k % 2))
	elif here == "moor":
		Parts.put("hid_screen", root, Vector3(0, 0, -2.1))
		Parts.put("hid_screen", root, Vector3(-2.5, 0, -0.5), PI * 0.5, 0.8)
		Parts.put("hid_screen", root, Vector3(2.5, 0, -0.5), -PI * 0.5, 0.8)
	Parts.put("room_" + here, on, Vector3.ZERO, turned)
	n.own = Parts.put("own_" + here, on, Vector3.ZERO, turned)
	ents = []
	if here == "brim":
		_button("hidden_bell", "RING", "A bell", _g(BELL.x, BELL.z), ring)
	var spot := Basis(Vector3.UP, turned) * Vector3(-0.9, 0.1, -0.2)
	if here == "strid":
		spot = on.basis * spot
	_button("hidden_den", "READ" if here in store().read else "OPEN", "Somebody's chest", spot, read)
	if here in store().read:
		_toy()


## Their own thing can be tried once the page is read: until then the chest has the prompt to itself.
func _toy() -> void:
	var at := Vector3(1.3, 0.1, 0.6)
	if here == "ruins":
		at = Vector3(-1.3, 0.1, -0.6)
	elif here == "strid":
		at = (n.boulder as Node3D).basis * at
	_button("hidden_own", OWN[here][0], OWN[here][1], at, try_it)


## What stops a body and what it can stand on, as things are now.
func _walls() -> void:
	solids.clear()
	var y := root.position.y
	var turned := (n.boulder as Node3D).rotation.y if here == "strid" else 0.0
	if here == "ruins":
		_wall(0, 1.9, 8.2, 0.7, 2.2)
		for s: float in [-2.55, 2.55]:
			_wall(s, -0.1, 0.4, 3.7, 1.5)
	if not open:
		if here == "strid" or COVER[here][0] != "":
			var c := root.transform * Vector3(0, 0, -0.9 if here == "ruins" else 0.0)
			solids.append(Solids.boulder(c.x, c.z, 1.9 if here == "ruins" else 2.5 if here == "marsh" else 3.1, y, 3.0 if here == "strid" else COVER[here][1]))
		elif _dark() < 0.5:
			_wall(0, 2.3, 4.2, 0.3, 2.0)
	else:
		_wall(0, 0, 4.1, 3.2, 0.1)
		if here == "marsh":
			_wall(0, 0, 5.4, 4.6, 0.16)
		if here != "ruins":
			_wall(0, -2.65, 5.4, 0.7, 2.0, turned)
			for s: float in [-2.7, 2.7]:
				_wall(s, -0.9, 0.7, 3.4, 2.0, turned)
	match here:
		"meadow":
			if not open:
				_round(SCARE, 0.25, 1.9)
		"forest":
			_round(Vector3(-5.4, 0, 1.2), 1.15, 7.0)
		"marsh":
			for i in 22:
				var a := TAU * i / 22.0
				_wall(POND.x + sin(a) * 7.25, POND.y + cos(a) * 7.25, 2.1, 0.8, 0.33, a)
		"ashlands":
			_round(LANTERN, 0.6, 2.6)
		"brim":
			for s: float in [-1.15, 1.15]:
				_round(BELL + Vector3(s, 0, 0).rotated(Vector3.UP, 0.5), 0.3, 3.0)
		"cove":
			for k in 5:
				if n.has("fox%d" % k):
					_round(Vector3(-3.6 + 1.8 * k, 0, 4.6), 0.5, 1.8)
		"edge":
			var g := _g(WELL.x, WELL.z).y
			for i in 10:
				var a := TAU * i / 10.0
				_wall(WELL.x + sin(a) * 1.38, WELL.z + cos(a) * 1.38, 0.9, 0.2, g + 0.8, a)
		"nab":
			_round(Vector3(CROW.x, 0, CROW.z), 0.1, 5.0)


## A box of the site's: where, how wide and deep, its top, its turn.
func _wall(x: float, z: float, w: float, d: float, top: float, yaw := 0.0) -> void:
	var p := Basis(Vector3.UP, yaw) * Vector3(x, 0, z) if here == "strid" else Vector3(x, 0, z)
	p = root.transform * p
	solids.append(Solids.box(p.x, p.z, root.rotation.y + yaw, w, d, -INF, root.position.y + top))


func _round(at: Vector3, r: float, h: float) -> void:
	var p := root.transform * at
	var reach := r + Solids.BODY
	solids.append([p.x, p.z, 1.0, 0.0, reach, 0.0, -INF, Land.height(p.x, p.z) + h, 0.0, reach])


func solids_near(x: float, z: float) -> Array:
	if solids.is_empty() or Vector2(x - root.position.x, z - root.position.z).length() > 13.0:
		return []
	return solids.filter(func(s: Array) -> bool: return absf(x - s[0]) < s[9] + 0.5 and absf(z - s[1]) < s[9] + 0.5)


# ---------------------------------------------------------------- found

func found() -> void:
	if open or here == "" or here == "party":
		return
	open = true
	store()["in"].append(here)
	Run.save()
	_say(SITES[here][4])
	Sfx.ui("quest")
	_sound("door", -4.0, 0.8)
	_fall = 0.0
	if n.has("charm"):
		(n.charm as Node).queue_free()
		n.erase("charm")
	for i in 12:
		var a := TAU * i / 12.0
		_puff(Vector3(sin(a) * 2.9, 0.4, cos(a) * 2.9), Vector3(sin(a), 0.9, cos(a)) * 1.1, 0.5, 0.9)
	_den()
	_walls()


## What hid it goes down into the ground, or falls in a heap if it was only cloth.
func _cover(delta: float) -> void:
	if _fall < 0.0:
		return
	_fall += delta / 0.8
	if n.has("cover"):
		var c: Node3D = n.cover
		c.scale.y = maxf(1.0 - _fall * _fall, 0.02)
		if here != "quarry":
			c.position.y = -1.2 * _fall
		if _fall >= 1.0:
			c.queue_free()
			n.erase("cover")
	if n.has("shadow"):
		(n.shadow as Node3D).position += Vector3(delta * 3.0, 0, 0)
		if _fall >= 1.0:
			(n.shadow as Node).queue_free()
			n.erase("shadow")
	if n.has("shades"):
		(n.shades as Node).queue_free()
		n.erase("shades")
	if here == "meadow":
		var man: Node3D = n.man
		man.rotation = Vector3(-1.35 * smoothstep(0.5, 1.0, _fall), 2.6 + 9.0 * (1.0 - minf(_fall, 1.0)), 0)
	if here == "cove" and n.has("fox%d" % pick):
		(n["fox%d" % pick] as Node3D).position.y -= delta * 3.0
		if _fall >= 1.0:
			(n["fox%d" % pick] as Node).queue_free()
			n.erase("fox%d" % pick)
			_walls()
	if _fall >= 1.0:
		_fall = -1.0


## Their own thing: it gives a hop, and says what came of it.
func try_it() -> void:
	_say(OWN[here][2])
	_sound("bell" if here == "nab" else "block", -16.0, 1.3)
	var own: Node3D = n.own
	var t := own.create_tween()
	t.tween_property(own, "position:y", 0.09, 0.09)
	t.tween_property(own, "position:y", 0.0, 0.16)


## The chest: its garlic and its page once, and the page again for whoever asks.
func read() -> void:
	var s := store()
	var was: int = s.read.find(here)
	if was >= 0:
		_say(PAGES[was])
		if not all_read():
			_say("On the back: '%s'" % clue())
		return
	s.read.append(here)
	var k: int = s.read.size()
	Run.data.gold = int(Run.data.gold) + int(SITES[here][2])
	Run.train(SITES[here][3], int(SITES[here][2]))
	Sfx.ui("coin")
	_say("%d garlic in the chest, and a page of somebody's diary. (The Quiet Lot: %d of %d.)" % [SITES[here][2], k, SITES.size()])
	_say(PAGES[k - 1])
	_say(TOLD if all_read() else "On the back: '%s'" % clue())
	Run.save()
	for e: Dictionary in ents:
		if e.id == "hidden_den":
			e.verb = "READ"
	_toy()


## What the page's back says of another den: the next one on, going round, that has not been read.
func clue() -> String:
	var ids := SITES.keys()
	for i in range(5, 5 + ids.size() * 5, 5):  # by fives: no two together are neighbours
		var id: String = ids[(ids.find(here) + i) % ids.size()]
		if id != here and not id in store().read and not _held(id):
			return SITES[id][5]
	return ""


# ---------------------------------------------------------------- what the hero's feet and arrows do

func landed(_at: Vector3, fell: float, _speed: float) -> void:
	if here != "edge":
		return
	var h := _h()
	if fell > 0.4 and Vector2(h.x - WELL.x, h.z - WELL.z).length() < 0.95:
		found()
		_sound("land_heavy", -6.0)
		_put(root.transform * Vector3(0.3, 0, 1.2), root.rotation.y)


func dashed(at: Vector3, dir: Vector3) -> void:
	if here != "quarry" or open:
		return
	var a := Vector2(at.x, at.z)
	var b := a + Vector2(dir.x, dir.z).normalized() * 4.5
	var mid := Vector2(root.position.x, root.position.z)
	if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) < 2.9:
		found()


func struck(at: Vector3, _dir: Vector3, _power := 1.0) -> bool:
	if here == "" or here == "party":
		return false
	var p := root.transform.affine_inverse() * at
	if here == "nab" and p.distance_to(CROW + Vector3.UP * 0.4) < 0.9:
		if open:
			_sound("tell", -8.0, 2.0)
		found()
		return true
	if here == "brim" and p.distance_to(_g(BELL.x, BELL.z) + Vector3.UP * 1.6) < 0.9:
		ring()
		return true
	if here == "cove" and not open:
		for k in 5:
			if p.distance_to(_g(-3.6 + 1.8 * k, 4.6) + Vector3.UP * 1.1) < 0.9:
				tap(k)
				return true
	return false


# ---------------------------------------------------------------- the tricks

## The scarecrow looks another way whenever nobody is looking at it, and never at the hay. Three times round it and it is giddy.
func _scarecrow(delta: float, h: Vector3) -> void:
	var man: Node3D = n.man
	var off := Vector2(h.x - SCARE.x, h.z - SCARE.z)
	var laps := int(absf(count) / TAU)
	if off.length() < 5.5:
		var a := atan2(off.x, off.y)
		if step == 1:
			count += angle_difference(_last, a)
		step = 1
		_last = a
		if int(absf(count) / TAU) > laps:
			_sound("step_grass", -6.0, 1.3)
		if laps > 0:  # it has given up pretending: it watches, and leans
			man.rotation.y = rotate_toward(man.rotation.y, a, delta * 5.0)
			man.rotation.z = 0.12 * laps * sin(t * 6.0)
		if absf(count) >= TAU * 3.0:
			found()
		return
	if laps > 0:
		_wrong()
	count = 0.0
	step = 0
	man.rotation.z = 0.0
	var seen: bool = ow.cam.is_position_in_frustum(man.global_position + Vector3.UP) and off.length() < 45.0
	if _rung and not seen:
		pick += 1
		man.rotation.y = [0.3, -1.4, 1.9, -0.5, -2.2, 1.1][pick % 6]
	_rung = seen


## The tree's shadow on the ground: somebody sitting, with a cup. It drinks.
func _lay_shadow() -> void:
	var s := Node3D.new()
	root.add_child(s)
	n["shadow"] = s
	var along := Vector2(0.62, 0.9).normalized()
	var from := Vector2(-5.2, 3.2)
	var wide := [[0.0, 2.0], [0.9, 2.15], [2.3, 1.5], [3.6, 1.35], [4.1, 0.5], [4.5, 0.85], [5.3, 1.0], [6.0, 0.75], [6.35, 0.2], [6.8, 0.42], [7.2, 0.15]]
	var body := Toff._new()
	_strip(body, from, along, wide)
	var mat := _glass("shadow", Color(Toff.INK, 0.5))
	Toff._commit({"root": s}, body, mat, false)
	var arm := Node3D.new()
	arm.position = _g(from.x + along.x * 3.4 - along.y * 1.2, from.y + along.y * 3.4 + along.x * 1.2)
	s.add_child(arm)
	var cup := Toff._new()
	_strip(cup, Vector2.ZERO, Vector2(-0.1, 1.0).normalized(), [[0.0, 0.22], [1.3, 0.18], [1.32, 0.5], [2.0, 0.62]], arm.position)
	Toff._commit({"root": arm}, cup, mat, false)
	n["arm"] = arm


## A flat shape on the ground about a line: rows [how far along, half its width].
func _strip(o: Array, from: Vector2, along: Vector2, wide: Array, base := Vector3.ZERO) -> void:
	var over := Vector2(-along.y, along.x)
	for i in wide.size() - 1:
		var q: Array = []
		for e: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			var p := from + along * float(wide[e[0]][0]) + over * float(wide[e[0]][1]) * float(e[1])
			q.append(Vector3(p.x, _g(p.x + base.x, p.y + base.z).y - base.y + 0.07, p.y))
		for k in 4:
			Toff._quad(o, (q[0] as Vector3).lerp(q[1], k / 4.0), (q[0] as Vector3).lerp(q[1], (k + 1) / 4.0), (q[3] as Vector3).lerp(q[2], (k + 1) / 4.0), (q[3] as Vector3).lerp(q[2], k / 4.0), Vector3.UP, Color.WHITE, Vector3.ZERO)


func _shadow(delta: float, h: Vector3) -> void:
	var still: bool = ow.mover.speed() < 0.3 and not ow.mover.airborne()
	var lap := Vector2(h.x - LAP.x, h.z - LAP.z).length()
	(n.arm as Node3D).rotation.y = -0.75 * smoothstep(0.3, 0.9, sin(t * 0.9)) if lap > 6.0 else 0.0
	if not still or lap > 5.0:
		count = 0.0
		return
	count += delta
	if count > 3.0:
		if lap < 1.5:
			found()
		elif h.z > 3.0:
			_wrong()


## Under a hand of water there are boards, and everywhere else there is pond.
func _wade(h: Vector3) -> void:
	if n.has("duck2"):
		(n.duck2 as Node3D).position = Vector3(3.9 + 0.5 * sin(t * 0.3), 0.02 + 0.03 * sin(t * 2.0), 2.4 + 0.7 * cos(t * 0.23))
	var m: Node = ow.mover
	if m.airborne():
		if step < 9:
			step = 0
		return
	var at := Vector2(h.x, h.z)
	if at.distance_to(POND) > 6.85:
		step = 0
		return
	if at.length() < 3.15:
		if not open:
			if step >= 2:
				found()
			else:
				_wrong()
		return
	for i in WALK.size() - 1:
		if Geometry2D.get_closest_point_to_segment(at, WALK[i], WALK[i + 1]).distance_to(at) < 0.72:
			if i <= step + 1:
				step = maxi(step, i)
			if _n % 24 == 0 and m.speed() > 0.5:
				_puff(Vector3(h.x, 0.25, h.z), Vector3(0, 0.5, 0), 0.16, 0.5)
				_sound("step_dirt", -12.0, 1.5)
			return
	# Off the boards.
	step = 0
	var out := (at - POND).normalized() * 8.5 + POND
	var bank := root.transform * Vector3(out.x, 0, out.y)
	m._bank = Vector3(bank.x, ow.walk_y(bank.x, bank.z), bank.z)
	m._air = true
	m._air_y = m._feet
	m._splash()
	_wrong()
	for i in 8:
		_puff(Vector3(h.x, 0.2, h.z), Vector3(sin(i * 0.8), 2.0, cos(i * 0.8)), 0.22, 0.6)


## Walked at, two of the panels are wall. The third goes round, either way, as often as anybody likes.
func _lean(delta: float, h: Vector3) -> void:
	var panel: Node3D = n.panel
	if _spin >= 0.0:
		_spin = minf(_spin + delta / 0.45, 1.0)
		panel.rotation.y = 0.07 + PI * (1.0 - pow(1.0 - _spin, 2.0))
		if _spin >= 1.0:
			_spin = -1.0
	var front := h.z > 2.2 and h.z < 3.3 and _pushing(Vector3.FORWARD)
	var behind := open and h.z > 0.6 and h.z < 1.6 and _pushing(Vector3.BACK)
	if not front and not behind:
		count = 0.0
		return
	count += delta
	for k in 3:
		if absf(h.x - PANELS[k]) < 0.85 and count > 0.6:
			if k < 2:
				if count > 1.0 and front and not open:
					_wrong()
				return
			count = 0.0
			_spin = 0.0
			_sound("door", -5.0, 1.2)
			found()
			_put(root.transform * Vector3(PANELS[2] - (0.5 if front else 0.0), 0, 0.9 if front else 3.0), ow.hero_yaw)
			return


## The lantern's yaw with its light at place k of six; 0 is the one on the columns.
func _lamp_at(k: int) -> float:
	return atan2(-LANTERN.x, -LANTERN.z) + TAU * k / 6.0


## Turned, it goes on a place, and past the one it would rather not. A hand on it as it passes stops it there.
func turn() -> void:
	if open:
		return
	if turning > 0.0:
		if absf(angle_difference((n.lantern as Node3D).get_parent_node_3d().rotation.y, _lamp_at(0))) < 0.42:
			turning = 0.0
			found()
		return
	turning = TAU / 6.0
	pick = (pick + 1) % 6
	if pick == 0:
		pick = 1
		turning *= 2.0
		step = 1
	_sound("step_stone", -4.0, 0.6)


func _lantern(delta: float) -> void:
	if turning <= 0.0:
		return
	turning = maxf(turning - delta * LAMP_SPEED, 0.0)
	(n.lantern as Node3D).get_parent_node_3d().rotation.y = _lamp_at(pick) - turning
	if _n % 20 == 0:
		_sound("step_stone", -12.0, 0.5)
	if turning <= 0.0 and step == 1:
		step = 0
		_wrong()


func _screen(h: Vector3) -> void:
	var night := _dark() > 0.5
	if (n.night as Node3D).visible != night:
		(n.night as Node3D).visible = night
		_walls()
	if _n % 50 == 0 and not night:
		_puff(Vector3(1.9, 0.3, 2.9), Vector3(0.05, 0.4, 0), 0.09, 1.4)
	if absf(h.x) > 2.3 or absf(h.z - 2.3) > 0.95:
		return
	if night and absf(h.z - 2.3) < 0.4 and ow.mover.lift() < 1.5:
		found()
	elif not night and _pushing(Vector3(0, 0, 2.3 - h.z)):
		_wrong()


## It keeps its face to whoever is near, at its own pace. Run round it faster than that and there is its front door.
func _boulder(delta: float, h: Vector3) -> void:
	var b: Node3D = n.boulder
	var a := atan2(h.x, h.z)
	var far := Vector2(h.x, h.z).length()
	if far > 26.0:
		b.rotation.y = a + PI
		return
	var was := b.rotation.y
	b.rotation.y = rotate_toward(was, a + PI, BOULDER_SPEED * delta)
	var moved := absf(angle_difference(was, b.rotation.y))
	if moved > 0.001 and far < 15.0:
		count += moved
		if _n % 16 == 0:
			_sound("step_stone", -11.0, 0.5)
			_puff(Vector3(h.x, 0, h.z).normalized() * 3.3 + Vector3.UP * 0.1, Vector3(0, 0.6, 0), 0.18, 0.5)
		if count > 2.2:
			_wrong()
	if far < 6.5 and ow.mover.lift() < 1.5 and absf(angle_difference(b.rotation.y, a)) < 0.9:
		found()


## A stroke of the bell. The echo answers LATE seconds on; a stroke that falls with it counts, and four in time have him out.
func ring() -> void:
	_sound("bell", -5.0)
	turning = t
	if open:
		return
	if absf(t - _due) < WITH:
		step += 1
		if step >= 3:
			found()
			return
	else:
		if step > 0:
			_told = false
		step = 0
	_due = t + LATE
	_rung = false


func _echo() -> void:
	(n.bell as Node3D).rotation.x = 0.05 * sin((t - turning) * 9.0) * exp(-(t - turning) * 1.5) if turning > 0.0 else 0.0
	if _rung or _due < 0.0 or t < _due:
		return
	_rung = true
	_sound("bell", -11.0, 0.8)
	(n.cover as Node3D).scale.y = 0.96
	_puff(Vector3(0, 3.1, 0), Vector3(0, 0.8, 0.3), 0.3, 0.8)
	_due_cough()


func _due_cough() -> void:
	(n.cover as Node3D).create_tween().tween_property(n.cover, "scale:y", 1.0, 0.25)
	if step == 0:
		_wrong()


## Five foxes. One shuts its eyes now and then, when nobody is close enough to catch it at it.
func _foxes(h: Vector3) -> void:
	var far := Vector2(h.x, h.z - 4.6).length()
	for k in 5:
		var shut := t < _due or k == pick and far > 3.2 and fmod(t, 2.3) < 0.28
		(n["eyes%d" % k] as Node3D).visible = not shut


func tap(k: int) -> void:
	if open or t < _due:
		return
	_sound("step_stone", -4.0, 1.5)
	if k == pick:
		found()
		return
	_due = t + 3.0
	pick = (pick + 1 + randi() % 4) % 5
	_wrong()


## The crow is a bell-pull. Every so often somebody tries the string.
func _crow(h: Vector3) -> void:
	var c: Node3D = n.crow
	var u := fmod(t, 5.0)
	c.rotation.x = 0.35 * absf(sin(u * TAU)) if u < 1.0 else 0.0
	if h.distance_to(CROW - Vector3.UP * 0.6) < 1.3 and ow.mover.airborne():
		found()
	elif Vector2(h.x - CROW.x, h.z - CROW.z).length() < 2.2 and not ow.mover.airborne():
		count += 1.0
		if count > 90.0:
			_wrong()


# ---------------------------------------------------------------- what stirs

## A paper charm on a cane by every one that has not been found. It hangs still in any wind, and stirs when somebody comes near.
func _charm() -> void:
	var c := Node3D.new()
	c.position = _g(4.3, 2.4)
	root.add_child(c)
	var o := Toff._new()
	Toff._bar(o, Vector3(0, -0.2, 0), Vector3(0.1, 1.9, 0), 0.04, Color("#8C6C4C"))
	Toff._bar(o, Vector3(0.1, 1.86, 0), Vector3(-0.3, 1.94, 0), 0.03, Color("#8C6C4C"))
	Toff._commit({"root": c}, o, Kit.baked_mat(), true)
	var p := Node3D.new()
	p.position = Vector3(-0.27, 1.9, 0)
	c.add_child(p)
	var q := Toff._new()
	Toff._box(q, Vector3(0, -0.28, 0), Vector3(0.13, 0.26, 0.012), Toff.PAPER)
	Toff._box(q, Vector3(0.06, -0.52, 0), Vector3(0.13, 0.26, 0.012), Toff.PAPER)
	Toff._commit({"root": p}, q, Kit.baked_mat(), false)
	var glint := _ball(Vector3(0, -0.3, 0), 0.07, Toff.JADE, p)
	glint.material_override = Kit.mat("hidden_jade", Toff.JADE, 0.5, 2.4)
	glint.visible = false
	n["charm"] = c
	n["paper"] = p
	n["glint"] = glint


func _stir(far: float) -> void:
	if here == "edge" and _n % 45 == 0:
		_puff(_g(WELL.x, WELL.z) + Vector3(0.3, 0.9, 0), Vector3(0.1, 0.6, 0), 0.2, 1.6)
	if not n.has("paper"):
		return
	var near := far < STIR
	(n.paper as Node3D).rotation = Vector3(0.5 * sin(t * 9.0), 0.4 * sin(t * 5.3), 0.45 * sin(t * 7.1)) if near else Vector3.ZERO
	(n.glint as Node3D).visible = near and _dark() > 0.5 and fmod(t, 4.0) < 0.3
	if near and not _stirred:
		_stirred = true
		_sound("step_grass", -14.0, 1.9)


func _glass(key: String, col: Color) -> Material:
	return Mats.std({"albedo_color": col, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED}, "kit|hidden_" + key)


func _ball(at: Vector3, r: float, col: Color, on: Node3D = null) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 5
	var m := MeshInstance3D.new()
	m.mesh = s
	m.material_override = Kit.mat("hid_" + col.to_html(false), col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	(root if on == null else on).add_child(m)
	return m


func _puff(at: Vector3, speed: Vector3, size: float, life: float) -> void:
	_bits.append([_ball(at, 1.0, Color("#D9CDB4")), t, life, at, speed, size])
	(_bits[-1][0] as Node3D).scale = Vector3.ONE * 0.01


func _float() -> void:
	for b: Array in _bits.duplicate():
		var u := (t - float(b[1])) / float(b[2])
		if u >= 1.0:
			(b[0] as Node).queue_free()
			_bits.erase(b)
			continue
		(b[0] as Node3D).position = (b[3] as Vector3) + (b[4] as Vector3) * (t - float(b[1]))
		(b[0] as Node3D).scale = Vector3.ONE * maxf(float(b[5]) * sin(PI * sqrt(u)), 0.01)


# ---------------------------------------------------------------- the table by the canal path

## Before they are told: a laid table and twelve things standing about it. After: ten of them sat down at it, as they were, with
## their eyes open, and the two who have taken it off.
func _lay() -> void:
	open = all_read()
	Parts.put("hid_table", root)
	_wall(0, 0, 6.4, 1.3, 0.42)
	for k in LOT.size():
		var l: Array = LOT[k]
		var d := Node3D.new()
		var at: Vector2 = l[2]
		if open and k < 10:
			at = Vector2(SEATS[k].x, SEATS[k].y)
		d.position = _g(at.x, at.y)
		d.rotation.y = SEATS[k].z if open and k < 10 else 0.4 * sin(k * 2.7)
		root.add_child(d)
		if str(l[0]).begins_with("hid_"):
			Parts.put(l[0], d, Vector3.ZERO, 0.0, l[1])
		else:
			_reg(l[0], Vector3.ZERO, 0.0, l[1], d)
		_round(Vector3(at.x, 0, at.y), 0.35, 1.0)
		if not open or k >= 10:
			continue
		var eyes := Node3D.new()
		d.add_child(eyes)
		if float(l[3]) < 0.8:  # the small ones have something to sit on
			d.position.y += 0.42
			var o := Toff._new()
			Toff._box(o, Vector3(0, -0.6, 0), Vector3(1.0, 0.62, 0.9), Color("#8C6C4C"), 0.0, Toff.RED)
			Toff._commit({"root": d}, o, Kit.baked_mat(), true)
		if float(l[3]) > 0.0:
			for s: float in [-0.13, 0.13]:
				_ball(Vector3(s, l[3], l[4]), 0.095, Toff.PAPER, eyes)
				_ball(Vector3(s * 0.9, l[3], float(l[4]) + 0.07), 0.045, Toff.INK, eyes)
			for s: float in [-0.14, 0.14]:  # and what it has been standing on
				_ball(Vector3(s, 0.05, float(l[4]) + 0.16), 0.1, Color("#D8A77C"), d).scale = Vector3(0.9, 0.55, 1.5)
		n["lot%d" % k] = d
		n["eyes%d" % k] = eyes
	if open:
		var looks: Dictionary = ow.places.NPC_LOOKS
		for q: Array in [["ketch", -4.1, PI * 0.5], ["nan", 4.1, -PI * 0.5]]:  # the rent man, and the cook
			var f: Node3D = FighterVisual.add_foe(root, "npc_" + str(q[0]), ow.places.Look.npc(looks.get(q[0], looks.values()[0]), q[0]))
			f.position = _g(q[1], 0.5)
			f.rotation.y = float(q[2]) + PI
			_round(Vector3(q[1], 0, 0.5), 0.35, 1.8)
	var board := Node3D.new()
	board.position = _g(-2.1, 3.6)
	root.add_child(board)
	var o := Toff._new()
	Toff._bar(o, Vector3(0, -0.3, 0), Vector3(0, 1.0, 0), 0.08, Color("#6E5440"))
	Toff._box(o, Vector3(0, 0.75, 0.03), Vector3(1.5, 0.46, 0.06), Toff.PAPER)
	Toff._commit({"root": board}, o, Kit.baked_mat(), true)
	var w := Label3D.new()
	w.text = "TEA'S READY" if open else "RESERVED"
	w.font = load("res://fonts/cinzel-700.woff2")
	w.font_size = 30
	w.pixel_size = 0.0062
	w.outline_size = 0
	w.modulate = Toff.INK
	w.shaded = false
	w.double_sided = false
	w.position = Vector3(0, 0.98, 0.064)
	board.add_child(w)
	_button("hidden_table", "TALK" if open else "LOOK", "The Quiet Lot, at tea" if open else "A table, laid", Vector3(0, 0.1, 1.4), talk)


func talk() -> void:
	if not open:
		_say(TABLE[_line % TABLE.size()])
		_line += 1
		return
	var s := store()
	if int(s.get("rent", 0)) == 0:
		s["rent"] = 1
		Run.data.gold = int(Run.data.gold) + RENT
		Sfx.ui("coin")
		_say(TALK[0] % RENT)
		Run.save()
		return
	_say(TALK[1 + _line % (TALK.size() - 1)])
	_line += 1


## They rock a little over their tea. When somebody comes up they all stop dead with their eyes shut, from habit, and then remember.
func _party(delta: float) -> void:
	if not open:
		if all_read():  # told while the table was in sight
			_down()
			_up("party")
		return
	var near := _h().length() < 9.0
	if near and not _was_near:
		_shy = 2.6
	_was_near = near
	_shy -= delta
	for k in 10:
		var d: Node3D = n["lot%d" % k]
		(n["eyes%d" % k] as Node3D).visible = _shy <= 0.0 and fmod(t + k * 1.7, 4.0) > 0.16
		if _shy <= 0.0:
			d.rotation.z = 0.07 * sin(t * 1.7 + k * 1.3)
			d.rotation.x = 0.1 * maxf(sin(t * 0.8 + k * 2.1), 0.0)
	if _n % 40 == 0:
		_puff(Vector3(-1.6, 0.8, 0), Vector3(0.05, 0.5, 0), 0.07, 1.5)
