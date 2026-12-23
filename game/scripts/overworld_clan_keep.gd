extends RefCounted

## A clan fort's last stage, drawn as boxes for overworld_build.gd: iron-bound walls and gate (clan.gd's tier "iron") and
## the keep, a tower on four legs over the vault. It is open below: people walk in to the vault and the camera sees under it.
## Loaded when a clan first has some of it.

const Solids := preload("res://scripts/solids.gd")
## The keep: how far its legs stand from its middle, where its floor is, and its two storeys as [width, foot, height].
const LEG := 2.35
const FLOOR := 3.9
const LOWER := [5.2, 4.1, 2.7]
const UPPER := [3.6, 7.3, 2.3]
const TOP := 11.6
## The floor of a watchtower.
const DECK := 3.6


## How much of the keep shows: 0 down, 1 legs, 2 the lower storey, 3 the upper one, 4 whole.
static func _grown(b: Variant, p: Array) -> int:
	var f: float = b.wear.get(b.slot(p), 1.0)
	return 0 if f <= 0.0 else clampi(floori(f * 4.0), 1, 4)


static func boxes(b: Variant, p: Array, add: Callable) -> void:
	match p[0]:
		"bastion": _wall(b, p, add)
		"keepgate": _gate(b, p, add)
		"tenshu": _tower(b, p, add)
		"watch": _watch(b, p, add)


## A leaning stone foot, plaster between iron-shod timbers, and a tiled cap.
static func _wall(b: Variant, p: Array, add: Callable) -> void:
	var c: Vector2 = b.centre(p)
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	var along := Vector2(1, 0) if int(p[3]) == 0 else Vector2(0, 1)
	var across := Vector2(along.y, along.x)
	var stand: float = b._whole(p)
	var base: float = b._base(p)
	var low: float = b._heights(p).x - 0.3
	if stand <= 0.0:
		for i in 4:
			var at: Vector2 = c + along * (-1.5 + i) + across * 0.25 * (i % 2)
			add.call("wallstone", Vector3(at.x, Land.height(at.x, at.y) + 0.05, at.y), Vector3(0.8, 0.45, 0.7), yaw + i * 0.7)
		return
	var body: float = base + b._high(p) * stand
	var foot := minf(base + 2.2, body)
	add.call("wallstone", Vector3(c.x, (low + base + 0.9) * 0.5, c.y), Vector3(4.6, base + 0.9 - low, 1.5), yaw)
	add.call("wallstone", Vector3(c.x, (low + foot) * 0.5, c.y), Vector3(4.5, foot - low, 1.25), yaw)
	if body > foot + 0.1:
		add.call("daub", Vector3(c.x, (foot + body) * 0.5, c.y), Vector3(4.3, body - foot, 0.9), yaw)
		for i in 3:
			var at: Vector2 = c + along * (-1.35 + i * 1.35)
			add.call("wood", Vector3(at.x, (foot + body) * 0.5, at.y), Vector3(0.24, body - foot, 1.02), yaw)
		add.call("iron", Vector3(c.x, foot + 0.12, c.y), Vector3(4.34, 0.24, 1.08), yaw)
	if stand >= 1.0:
		add.call("iron", Vector3(c.x, body - 0.15, c.y), Vector3(4.34, 0.2, 1.08), yaw)
		for side in [-1.0, 1.0]:
			var out: Vector2 = across * side * 0.42
			add.call("tile", Vector3(c.x + out.x, body + 0.2, c.y + out.y), Vector3(4.6, 0.18, 1.1), yaw, side * 0.45)


## Stone posts bound with iron, the clan's cords, and two tiled roofs one over the other.
static func _gate(b: Variant, p: Array, add: Callable) -> void:
	var c: Vector2 = b.centre(p)
	var yaw := 0.0 if int(p[3]) == 0 else PI * 0.5
	var along := Vector2(1, 0) if int(p[3]) == 0 else Vector2(0, 1)
	var across := Vector2(along.y, along.x)
	var stand: float = b._whole(p)
	var base: float = b._base(p)
	var tall := base + maxf(b._high(p) * stand, 0.4)
	for side in [-1.7, 1.7]:
		var at: Vector2 = c + along * side
		var foot: float = Land.height(at.x, at.y) - 0.3
		add.call("wallstone", Vector3(at.x, (foot + tall) * 0.5, at.y), Vector3(0.75, tall - foot, 1.3), yaw)
		if stand >= 1.0:
			for y in [1.0, 2.2, 3.4]:
				add.call("iron", Vector3(at.x, base + y, at.y), Vector3(0.83, 0.16, 1.38), yaw)
			add.call("cord", Vector3(at.x, base + 2.8, at.y), Vector3(0.87, 0.3, 1.42), yaw)
	if stand < 1.0:
		return
	add.call("wood", Vector3(c.x, base + 3.8, c.y), Vector3(4.2, 0.35, 0.7), yaw)
	add.call("daub", Vector3(c.x, base + 4.6, c.y), Vector3(3.6, 1.2, 0.8), yaw)
	add.call("iron", Vector3(c.x, base + 4.6, c.y), Vector3(0.7, 0.7, 0.9), yaw)
	for r in [[4.35, 5.0, 1.2, 0.75], [tall - base + 0.1, 5.8, 1.35, 0.5]]:
		for side in [-1.0, 1.0]:
			var out: Vector2 = across * side * float(r[3])
			add.call("tile", Vector3(c.x + out.x, base + r[0], c.y + out.y), Vector3(r[1], 0.2, r[2]), yaw, side * 0.4)


static func _tower(b: Variant, p: Array, add: Callable) -> void:
	var c: Vector2 = b.centre(p)
	var base: float = b._base(p)
	var grown := _grown(b, p)
	for x in [-LEG, LEG]:
		for z in [-LEG, LEG]:
			var foot := Land.height(c.x + x, c.y + z) - 0.3
			if grown == 0:
				# Down: its legs' stumps and fallen beams round the vault.
				add.call("wallstone", Vector3(c.x + x, foot + 0.5, c.y + z), Vector3(0.95, 1.0, 0.95), x)
				add.call("wood", Vector3(c.x + x * 1.05, foot + 0.45, c.y + z * 0.4), Vector3(0.3, 0.3, 2.4), x + z)
				continue
			add.call("wallstone", Vector3(c.x + x, (foot + base + 0.9) * 0.5, c.y + z), Vector3(0.85, base + 0.9 - foot, 0.85))
			add.call("wood", Vector3(c.x + x, base + (0.9 + FLOOR) * 0.5, c.y + z), Vector3(0.42, FLOOR - 0.9, 0.42))
			add.call("cord", Vector3(c.x + x, base + 3.0, c.y + z), Vector3(0.52, 0.26, 0.52))
	if grown < 1:
		return
	add.call("plank", Vector3(c.x, base + FLOOR + 0.1, c.y), Vector3(5.7, 0.3, 5.7))
	if grown < 2:
		return
	_storey(c, base, LOWER, add)
	if grown < 3:
		return
	add.call("skirt", Vector3(c.x, base + LOWER[1] + LOWER[2], c.y), Vector3(5.3, 1.7, 5.3))
	_storey(c, base, UPPER, add)
	if grown < 4:
		return
	add.call("hip", Vector3(c.x, base + UPPER[1] + UPPER[2], c.y), Vector3(3.8, 2.1, 3.8))
	# The clan's banner hangs on the side of the gate.
	var turn := int(p[3]) * PI * 0.5
	var out := Vector2(0, -1).rotated(int(p[3]) * PI * 0.5) * (float(LOWER[0]) * 0.5 + 0.16)
	add.call("cord", Vector3(c.x + out.x, base + 5.35, c.y + out.y), Vector3(1.3, 2.2, 0.08), turn)
	add.call("crest_" + b._crest if b._crest != "" else "crest_" + String(Run.data.clan.mask) if not (Run.data.clan as Dictionary).is_empty() else "paper", Vector3(c.x + out.x, base + 5.6, c.y + out.y), Vector3(0.9, 0.9, 0.14), turn)


## Plaster walls in a timber frame, with paper windows lit from inside.
static func _storey(c: Vector2, base: float, st: Array, add: Callable) -> void:
	var w: float = st[0]
	var mid: float = base + st[1] + st[2] * 0.5
	add.call("daub", Vector3(c.x, mid, c.y), Vector3(w, st[2], w))
	for y in [0.12, st[2] - 0.14]:
		add.call("wood", Vector3(c.x, base + st[1] + y, c.y), Vector3(w + 0.14, 0.26, w + 0.14))
	for s in 4:
		var dir := Vector2.from_angle(s * PI * 0.5)
		var yaw := 0.0 if s % 2 == 1 else PI * 0.5
		for e in [-0.5, -0.17, 0.17, 0.5]:
			var at: Vector2 = c + dir * w * 0.5 + dir.orthogonal() * e * (w - 0.1)
			add.call("wood", Vector3(at.x, mid, at.y), Vector3(0.22, st[2], 0.22), yaw)
		for e in [-0.335, 0.335]:
			var at: Vector2 = c + dir * w * 0.5 + dir.orthogonal() * e * w
			add.call("fire", Vector3(at.x, mid + 0.15, at.y), Vector3(w * 0.17, st[2] * 0.34, 0.1), yaw)


## A clan's watchtower: crossed legs, a railed floor above the timber wall's top, and a tiled hat. Broken, it loses the hat first.
static func _watch(b: Variant, p: Array, add: Callable) -> void:
	var c: Vector2 = b.centre(p)
	var base: float = b._base(p)
	var stand: float = b._whole(p)
	var deck := DECK * stand
	for x in [-0.95, 0.95]:
		for z in [-0.95, 0.95]:
			var foot := Land.height(c.x + x, c.y + z) - 0.3
			var top := base + (deck if stand < 1.0 else DECK + 1.9)
			add.call("wood", Vector3(c.x + x, (foot + top) * 0.5, c.y + z), Vector3(0.24, top - foot, 0.24))
	for side in [-1.0, 1.0]:
		add.call("wood", Vector3(c.x, base + deck * 0.45, c.y + side * 0.95), Vector3(0.14, 0.14, 2.3), PI * 0.5, side * 0.6)
		add.call("wood", Vector3(c.x + side * 0.95, base + deck * 0.45, c.y), Vector3(0.14, 0.14, 2.3), 0.0, side * 0.6)
	add.call("plank", Vector3(c.x, base + deck, c.y), Vector3(2.5, 0.2, 2.5))
	if stand < 0.7:
		return
	for side in [-1.0, 1.0]:
		add.call("plank", Vector3(c.x, base + deck + 0.5, c.y + side * 1.15), Vector3(2.4, 0.75, 0.1))
		add.call("plank", Vector3(c.x + side * 1.15, base + deck + 0.5, c.y), Vector3(0.1, 0.75, 2.4))
		if stand >= 1.0:
			add.call("cord", Vector3(c.x + side * 1.22, base + deck + 0.35, c.y), Vector3(0.06, 1.2, 0.7))
	if stand >= 1.0:
		add.call("hip", Vector3(c.x, base + DECK + 1.9, c.y), Vector3(2.3, 1.2, 2.3))


static func solids(b: Variant, p: Array) -> Array:
	var c: Vector2 = b.centre(p)
	var base: float = b._base(p)
	if p[0] == "watch":
		return [Solids.box(c.x, c.y, 0.0, 2.1, 2.1, -INF, base + DECK * b._whole(p) + 0.1)]
	var out: Array = []
	for x in [-LEG, LEG]:
		for z in [-LEG, LEG]:
			out.append(Solids.box(c.x + x, c.y + z, 0.0, 0.6, 0.6, -INF, base + FLOOR))
	var grown := _grown(b, p)
	out.append(Solids.box(c.x, c.y, 0.0, 5.7, 5.7, base + FLOOR, base + FLOOR + 0.25))
	if grown >= 2:
		out.append(Solids.box(c.x, c.y, 0.0, LOWER[0], LOWER[0], base + FLOOR, base + LOWER[1] + LOWER[2]))
	if grown >= 3:
		out.append(Solids.box(c.x, c.y, 0.0, UPPER[0], UPPER[0], base + FLOOR, base + UPPER[1] + UPPER[2]))
	return out


## How far a shot landing at `at` is from the keep: from its nearest leg below the floor, from its walls above.
static func off(b: Variant, p: Array, at: Vector3) -> float:
	var c: Vector2 = b.centre(p)
	var y: float = at.y - b._base(p)
	var d := Vector2(absf(at.x - c.x), absf(at.z - c.y))
	if y < -1.0 or y > TOP:
		return INF
	if y < FLOOR:
		return (d - Vector2.ONE * LEG).length()
	return maxf(maxf(d.x, d.y) - float(LOWER[0]) * 0.5, 0.0)
