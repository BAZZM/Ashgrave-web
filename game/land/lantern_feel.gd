extends Node3D
## How a round in the Lantern House is felt on a desktop: garlic as stamped tokens that are thrown, heaped and counted, what the people
## at the table do with their hands and say, and the chips on the roulette mat. In the land's pack beside lantern_rich.gd, asked for with
## lantern_room.gd `extra`; without it the house plays as plainly as on a phone.
## It is told only what every seat can see (stakes, folds, hands turned over), so nothing here can give a hidden card away, and it
## throws its own dice (`_dice`), never the table's.

const Rich := preload("res://land/lantern_rich.gd")
const P := preload("res://scripts/lantern_page.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const INK := Color("0d0f1a")
const CLOVE := Color("f3ead6")
const TOP := 0.85
const R := 0.062
const H := 0.027
## A token by what it is worth: its body, the marks on its edge.
const TOKEN := {1: [Color("efe3c8"), Color("43654c")], 5: [Color("c0392c"), Color("efe7d2")], 10: [Color("36477a"), Color("d9a441")], 25: [Color("d9a441"), Color("2c3557")]}
const COLUMN := 8  # tokens in a pile before the next one is begun

## What they say, by what just happened. `*`: anybody.
const LINES := {
	"Moss": {"raise": ["I'll put a bit more muck on it.", "That's the good field, that is.", "Dig a bit deeper, then."], "call": ["Go on, then.", "I've paid more for turnips.", "Aye, I'll look."],
		"check": ["I'm in no rush.", "Nowt to add."], "fold": ["Not in this soil.", "I'll leave it to seed."], "allin": ["That's the farm, that.", "Every last clove."],
		"win": ["Good harvest, that.", "That's the roof paid for."], "lose": ["Frost got it.", "Don't tell our lass."]},
	"Pip": {"raise": ["Up it goes!", "I've a feeling. Don't ask.", "More! No? More."], "call": ["I'm coming too!", "Wait for me.", "All right, all right."],
		"check": ["Pass. Is it pass?", "I'll just sit here."], "fold": ["I wasn't even looking.", "Rubbish. Lovely rubbish."], "allin": ["ALL of it!", "Mum said not to."],
		"win": ["Did you SEE that?", "I've never done that before!"], "lose": ["Best of three?", "I was winning in my head."]},
	"Flint": {"raise": ["Pay up or push off.", "Dearer now, isn't it?", "I've scared bigger than you."], "call": ["I don't believe you.", "Show me, then.", "Seen that face before."],
		"check": ["Hm.", "Get on with it."], "fold": ["Daylight robbery.", "I've boots older than this hand."], "allin": ["Bury me with it.", "Now you'll sweat."],
		"win": ["About time.", "Put that in your hood."], "lose": ["Who shuffled this?", "I want a word with the cat."]},
}
const WHEEL := {"win": ["It likes you!", "Jammy, that.", "Drinks on the hood!"], "lose": ["Ooh. Close.", "It does that.", "The house thanks you."], "zero": ["Nowt! It's landed on nowt!"]}

var house: Control
var room: Node3D
var under := Control.new()  # over the picture, beneath the page
var over := Control.new()
var poses: Array = []
var words: Array = []  # by place: {text, until, from}
var t := 0.0
var past: Array = []  # what the wheel has landed on, newest first
var _dice := RandomNumberGenerator.new()
var _columns := {}
var _table: Control
var _was_spinning := false
var _net := 0
var _seen := {}


func join(h: Control) -> void:
	house = h
	room = h.room
	_dice.randomize()
	for i in 4:
		words.append({"text": "", "until": 0.0, "from": 0.0})
	for layer: Control in [under, over]:
		layer.size = h.size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(layer)
	under.show_behind_parent = true
	under.draw.connect(_draw_under)
	over.draw.connect(_draw_over)
	room.add_child(self)
	room.play.feel = self
	for k in 4:
		for p: Dictionary in [room.play.piles[k], room.play.bets[k]]:
			stack(p)
	stack(room.play.pot)
	sit()


## Gives everybody at the table their own way of sitting: again when somebody else takes the far seat.
func sit() -> void:
	for i in 4:
		var s: Node3D = room.people[i]
		if s.art == null:
			var pose := Pose.new()
			pose.who = i
			s.art = pose
			if poses.size() > i:
				pose.out = poses[i].out
				poses[i] = pose
			else:
				poses.append(pose)


# ---------------------------------------------------------------- tokens

static func counts(n: int) -> Array:
	var out: Array = []
	var left := n
	for v: int in [25, 5, 1]:
		var c := left / v
		if v > 1 and c and left - c * v < 2 and n >= v * 2:
			c -= 1  # always some small ones to bet with
		left -= c * v
		for k in range(0, c, COLUMN):
			out.append([v, mini(COLUMN, c - k)])
	return out


## `n` tokens of one worth on top of each other, each turned a little from the one below.
func _column(v: int, n: int) -> Mesh:
	var key := v * 100 + n
	if not _columns.has(key):
		var pen := Rich.Pen.new()
		pen.line = 0.0
		for i in n:
			var y := i * H
			pen.at = Transform3D(Basis(Vector3.UP, fmod(i * 2.4 + v, TAU)), Vector3(sin(i * 5.1 + v) * 0.004, 0, cos(i * 3.7) * 0.004))
			for k in 16:
				var a := TAU * k / 16
				var b := TAU * (k + 1) / 16
				var q := [Vector3(sin(a) * R, y + 0.003, cos(a) * R), Vector3(sin(a) * R, y + H, cos(a) * R), Vector3(sin(b) * R, y + H, cos(b) * R), Vector3(sin(b) * R, y + 0.003, cos(b) * R)]
				pen.face(q, TOKEN[v][1] if k % 4 == 0 else TOKEN[v][0])
			pen.turned(Vector3(0, y, 0), [[R * 0.93, 0], [R * 0.93, 0.004]], INK, 12, "flat", false)
		var top := n * H
		pen._cap(range(16).map(func(k: int) -> Vector3: return Vector3(sin(TAU * k / 16) * R, top, cos(TAU * k / 16) * R)), TOKEN[v][0], "lit", false, true)
		pen._cap(range(12).map(func(k: int) -> Vector3: return Vector3(sin(TAU * k / 12) * R * 0.74, top + 0.0012, cos(TAU * k / 12) * R * 0.74)), TOKEN[v][1], "lit", false, true)
		# The bulb stamped on it.
		var c := R * 0.5
		var bulb := [Vector2(-0.45, 0.7), Vector2(-0.95, 0.2), Vector2(-0.6, -0.35), Vector2(-0.15, -0.6), Vector2(0, -1.1), Vector2(0.15, -0.6), Vector2(0.6, -0.35), Vector2(0.95, 0.2), Vector2(0.45, 0.7)]
		pen._cap(bulb.map(func(q: Vector2) -> Vector3: return Vector3(q.x * c, top + 0.0024, q.y * c)), TOKEN[v][0].lightened(0.12), "lit", false, false)
		pen.at = Transform3D.IDENTITY
		pen._turn(Vector3.ZERO, [[R, 0], [R, top]], INK, 14, "ink", 0.0075)
		var holder := Node3D.new()
		var made: MeshInstance3D = pen.done(holder)
		_columns[key] = made.mesh
		holder.free()
	return _columns[key]


## Puts the tokens of a pile (lantern_play.gd `_pile`) as its number says.
func stack(p: Dictionary) -> void:
	var node: Node3D = p.node
	for c in node.get_children():
		c.queue_free()
	var cols := counts(maxi(int(p.n), 0))
	for i in cols.size():
		var m := MeshInstance3D.new()
		m.mesh = _column(cols[i][0], cols[i][1])
		m.position = Vector3((i % 3 - minf(cols.size() - 1, 2) * 0.5) * 0.135, 0, -0.125 * (i / 3) + 0.03 * (i % 2))
		m.rotation.y = i * 1.3 + node.position.x * 7.0
		node.add_child(m)


## `n` garlic thrown from one pile to another: some tokens, one after the other, in an arc. `then` when the last is down.
func throw(from: Dictionary, to: Dictionary, n: int, wait: float, then: Callable) -> void:
	if n <= 0:
		return
	var won: bool = from == room.play.pot
	var secs := 0.34 if not won else 0.72
	var each: Array = []
	for c: Array in counts(n):
		for k in c[1]:
			each.append(c[0])
	var shown := mini(each.size(), 9 if won else 6)
	for i in shown:
		var m := MeshInstance3D.new()
		m.mesh = _column(each[i * each.size() / shown], 1)
		m.hide()
		add_child(m)
		var a: Vector3 = from.node.global_position + Vector3(_dice.randf_range(-0.05, 0.05), 0.05, _dice.randf_range(-0.05, 0.05))
		var b: Vector3 = to.node.global_position + Vector3(_dice.randf_range(-0.07, 0.07), 0.012 * i, _dice.randf_range(-0.07, 0.07))
		var flight := secs * 0.62
		var high := 0.10 + a.distance_to(b) * 0.16
		var turn := _dice.randf_range(-5.0, 5.0)
		var tw := m.create_tween()
		tw.tween_interval(wait + (secs - flight) * i / maxf(shown - 1, 1))
		tw.tween_callback(m.show)
		tw.tween_method(func(u: float) -> void:
			m.position = a.lerp(b, 1.0 - pow(1.0 - u, 1.6)) + Vector3.UP * high * sin(PI * u)
			m.rotation = Vector3(sin(PI * u) * 0.7, turn * u, 0), 0.0, 1.0, flight)
		if i % 2 == 0:
			tw.tween_callback(func() -> void: Sfx.ui("coin", -19.0))
		tw.tween_interval(maxf(wait + secs - (wait + (secs - flight) * i / maxf(shown - 1, 1) + flight), 0.0))
		tw.tween_callback(m.queue_free)
	var end := create_tween()
	end.tween_interval(wait + secs)
	end.tween_callback(then)


# ---------------------------------------------------------------- what they make of it

## After every change of the hand, with what the table looked like before it.
func told(g, seat: int, before: Dictionary, fresh: bool) -> void:
	sit()
	for i in 4:
		var p := posmod(i - seat, 4)
		poses[p].think = g.actor == i
		poses[p].out = g.folded[i]
		if fresh:
			poses[p].peek = 1.0
			words[p].until = 0.0
	if fresh:
		return
	var high := 0
	for b in before.bets:
		high = maxi(high, int(b))
	for i in 4:
		var p := posmod(i - seat, 4)
		var added: int = int(g.paid[i]) - int(before.paid[i])
		if g.folded[i] and not before.folded[i]:
			speak(p, g.names[i], "fold", 0.45)
		elif added > 0:
			var all: bool = g.stacks[i] == 0 and g.street != 4
			if all:
				poses[p].push = 1.0
			speak(p, g.names[i], "allin" if all else ("raise" if int(before.bets[i]) + added > high else "call"), 1.0 if all else 0.6)
	if g.street == 4:
		for i in 4:
			if g.awards[i] > g.paid[i]:
				speak(posmod(i - seat, 4), g.names[i], "win", 1.0, 2.2)
			elif not g.folded[i] and g.paid[i] >= 6:
				speak(posmod(i - seat, 4), g.names[i], "lose", 0.5, 3.4)


func speak(p: int, who: String, what: String, chance: float, wait := 0.15) -> void:
	if LINES.has(who) and _dice.randf() < chance:
		_say(p, LINES[who][what][_dice.randi() % LINES[who][what].size()], wait)


func _say(p: int, text: String, wait: float) -> void:
	for w in words:  # one at a time
		w.until = minf(w.until, t + 0.2)
	words[p] = {"text": text, "from": t + wait, "until": t + wait + 2.6}


## How one of them sits. seated.gd asks where each wrist goes (`hand`) and how far the back bends (`bend`), every frame.
class Pose:
	var who := 0
	var think := false  # it is their turn
	var out := false  # they have thrown their cards in
	var push := 0.0  # both hands behind everything they have
	var peek := 0.0  # a look under their own cards
	var _w := {"think": 0.0, "out": 0.0, "idle": 0.0}
	var _last := 0.0

	func _step(s: Node3D) -> void:
		var dt: float = clampf(s._t - _last, 0.0, 0.1)
		if dt <= 0.0:
			return
		_last = s._t
		push = maxf(push - dt * 0.9, 0.0)
		peek = maxf(peek - dt * 0.42, 0.0)
		var busy: bool = s._felt > 0.0 or s._reach > 0.0 or push > 0.0 or peek > 0.0
		_to("think", 1.0 if think and not busy and who != 0 else 0.0, dt)
		_to("out", 1.0 if out and not busy else 0.0, dt)
		_to("idle", 1.0 if not out and not think and not busy and fposmod(s._t * 0.045 + who * 0.31, 1.0) < 0.35 else 0.0, dt)

	func _to(k: String, want: float, dt: float) -> void:
		_w[k] = lerpf(_w[k], want, 1.0 - exp(-dt * 5.5))

	func bend(s: Node3D) -> float:
		_step(s)
		return 5.0 * _w.think - 9.0 * _w.out + 4.0 * _w.idle * float(who != 3) + 9.0 * sin(push * PI) + 4.0 * sin(peek * PI) + 8.0 * s._feel("lose")

	## [where the wrist is, which way the hand points], in the seat's space; the table is towards -z, `side` is 1 or -1.
	func hand(s: Node3D, left: bool, side: float, wrist: Vector3, palm: Vector3, head: Vector3) -> Array:
		var lay := wrist
		var point := palm
		var chin := head + Vector3(side * 0.045, -0.045, -0.15)
		var up := Vector3(-side * 0.35, 1.0, -0.25)
		if left == (who != 2):  # the hand that thinks
			var tap := 0.012 * sin(s._t * 5.0) * float(fposmod(s._t * 0.3, 1.0) < 0.5)
			lay = lay.lerp(chin + Vector3(0, tap, 0), _w.think)
			point = point.lerp(up, _w.think)
			if who == 1:  # Moss waits with his chin in it, too
				lay = lay.lerp(chin, _w.idle)
				point = point.lerp(up, _w.idle)
		var folded := Vector3(-side * 0.11, wrist.y + (0.055 if left else 0.0), -0.33)
		var arms: float = maxf(_w.out, _w.idle if who == 3 else 0.0)
		lay = lay.lerp(folded, arms)
		point = point.lerp(Vector3(-side, 0.0, -0.12), arms)
		var shove := sin(push * PI)
		lay = lay.lerp(Vector3(side * 0.15, wrist.y + 0.05, -0.80), shove)
		point = point.lerp(Vector3(-side * 0.1, 0.35, -1), shove)
		var look := smoothstep(0.0, 0.25, sin(peek * PI))
		lay = lay.lerp(Vector3(side * 0.13, wrist.y + 0.02, -0.60), look)
		var joy: float = s._feel("win")
		if joy > 0.0:  # both arms up, then round the pot
			var late := smoothstep(1.5, 0.9, s._felt)
			var cheer := head + Vector3(side * 0.30, 0.20 + 0.05 * sin(s._t * 13.0 + side), -0.08)
			var rake := Vector3(side * 0.26, wrist.y + 0.02, -0.72 + 0.3 * smoothstep(0.9, 0.3, s._felt))
			lay = lay.lerp(cheer.lerp(rake, late), smoothstep(0.0, 0.5, joy))
			point = point.lerp(Vector3(-side * 0.1, 1, -0.1).lerp(Vector3(-side * 0.8, 0, -0.6), late), smoothstep(0.0, 0.5, joy))
		var woe: float = s._feel("lose")
		if woe > 0.0 and (left or who == 2):  # a hand over the eyes, or both
			lay = lay.lerp(head + Vector3(side * 0.07, 0.03, -0.19), smoothstep(0.0, 0.6, woe))
			point = point.lerp(Vector3(-side * 0.55, 0.8, 0.1), smoothstep(0.0, 0.6, woe))
		return [lay, point]


# ---------------------------------------------------------------- the wheel's table

## The wheel's page is up: the mat's chips are drawn here (roulette.gd `art`).
func mat(table: Control) -> void:
	_table = table
	_was_spinning = false
	_seen = {"n": 0, "fly": [], "glow": -1, "at": 0.0}
	var top := Control.new()
	top.size = table.size
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(top)
	for w in words:  # what was said over the cards
		w.until = 0.0
	_seen["top"] = top
	top.draw.connect(_draw_mat.bind(top))
	table.art = self


func _where(i: int, b: Dictionary) -> Vector2:
	return b.at if b.has("at") else _table.spot_of(i)


## One token as drawn on a page.
static func token(on: CanvasItem, at: Vector2, r: float, v: int, lit := false, alpha := 1.0) -> void:
	var col: Color = TOKEN[v][0]
	var edge: Color = TOKEN[v][1]
	if lit:
		on.draw_circle(at, r + 5, Color(P.JADE, 0.85 * alpha), true, -1, true)
	on.draw_circle(at, r + 1.6, Color(INK, alpha), true, -1, true)
	on.draw_circle(at, r, Color(col, alpha), true, -1, true)
	for k in 6:
		var a := TAU * k / 6 + 0.3
		on.draw_arc(at, r * 0.89, a - 0.17, a + 0.17, 4, Color(edge, alpha), r * 0.22, true)
	on.draw_arc(at, r * 0.72, 0, TAU, 24, Color(INK, 0.5 * alpha), 1.0, true)


static func worth(n: int) -> int:
	return 25 if n >= 25 else 10 if n >= 10 else 5 if n >= 5 else 1


## The chips lying on the mat: a token of the largest worth in it, higher the more there are, with the sum on it.
func placed(on: Control, sums: Dictionary) -> void:
	for k in sums:
		var at: Vector2 = _table.spot_of(k)
		var high := mini(counts(sums[k]).reduce(func(a: int, c: Array) -> int: return a + c[1], 0), 5)
		for i in high:
			token(on, at - Vector2(0, i * 2.6), 12.5, worth(sums[k]))
		_sum(on, at - Vector2(0, (high - 1) * 2.6), sums[k])


func _sum(on: CanvasItem, at: Vector2, n: int) -> void:
	on.draw_circle(at, 8.6, CLOVE, true, -1, true)
	P.say(on, str(n), at + Vector2(0, 5.5), 16 if n < 100 else 12, P.INK, true)


func _watch_wheel(dt: float) -> void:
	if not is_instance_valid(_table):
		_table = null
		return
	var bets: Array = _table.bets
	var fly: Array = _seen.fly
	if bets.size() > _seen.n and not _table.spinning:
		for i in range(maxi(_seen.n, bets.size() - 12), bets.size()):
			var b: Dictionary = bets[i]
			fly.append({"v": worth(b.amount), "a": _table._chip_center(_table.CHIPS.find(b.amount)), "b": _table.spot_of(b.index), "u": -0.06 * (i - _seen.n), "s": 0.2})
	if _table.spinning and not _was_spinning:
		_seen["slips"] = bets.duplicate(true)
	elif _was_spinning and not _table.spinning and _table.result >= 0:
		_landed(_table.result)
	if bets.size() > _seen.n and not _table.spinning and room.rich.page == "spin" and room.spin_time <= 0.0:
		room.rich.see("bets")  # the next round is being laid: the eye sits back
	_was_spinning = _table.spinning
	_seen.n = bets.size()
	_seen.at += dt
	for f: Dictionary in fly:
		f.u += dt / f.s
	_seen.fly = fly.filter(func(f: Dictionary) -> bool: return f.u < 1.0)
	_seen.top.queue_redraw()


## The ball lies. Lost chips go to the house, over the mat's left edge; won ones come to the purse with what they earned.
func _landed(n: int) -> void:
	past.push_front(n)
	past.resize(mini(past.size(), 9))
	_seen.glow = n
	_seen.at = 0.0
	var won := 0
	var staked := 0
	var i := 0
	for b: Dictionary in _seen.get("slips", []):
		staked += b.amount
		var numbers: Array = _table.cells[b.index].numbers
		var at: Vector2 = _table.spot_of(b.index)
		if n in numbers:
			var paid: int = 36 / numbers.size() * int(b.amount)
			won += paid
			for c: Array in counts(paid).slice(0, 3):
				for k in mini(c[1], 4):
					_seen.fly.append({"v": c[0], "a": at, "b": Vector2(116, 46), "u": -0.5 - 0.09 * i, "s": 0.5})
					i += 1
		else:
			_seen.fly.append({"v": worth(b.amount), "a": at, "b": Vector2(-60, 200), "u": -0.2, "s": 0.45})
	_net = won - staked
	var mood := "win" if _net > 0 else ("even" if _net == 0 else "lose")
	room.people[0].react(mood)
	for k in [1, 2, 3]:
		if mood == "win" and _dice.randf() < 0.6:
			room.people[k].react("win")
	if won:
		create_tween().tween_callback(func() -> void: Sfx.ui("coin", -12.0)).set_delay(0.5)
	var say: Array = WHEEL.zero if n == 0 else WHEEL.win if _net > 0 else WHEEL.lose
	if not house.online_round and (_net > 0 or _dice.randf() < 0.5):
		_say(1 + _dice.randi() % 3, say[_dice.randi() % say.size()], 0.5)


func _draw_mat(top: Control) -> void:
	if _seen.glow >= 0 and not _table.spinning and _seen.at < 4.0:  # the number, and every place that paid
		for c: Dictionary in _table.cells:
			if c.title != "" and _seen.glow in c.numbers:
				var fade := clampf(4.0 - _seen.at, 0.0, 1.0)
				var wide := 3.0 + 1.5 * sin(_seen.at * 7.0)
				top.draw_rect(c.rect.grow(-2), Color(P.BRASS, fade), false, wide if c.numbers.size() == 1 else 2.0)
	for f: Dictionary in _seen.fly:
		if f.u >= 0.0:
			var u := 1.0 - pow(1.0 - f.u, 2.0)
			token(top, f.a.lerp(f.b, u) - Vector2(0, 34 * sin(PI * f.u)), 13.0, f.v, false, clampf((1.0 - f.u) * 5.0, 0.0, 1.0))


# ---------------------------------------------------------------- written on the picture

func _tag(at: Vector2, n: int, px: int) -> void:
	var w := 34.0 + str(n).length() * px * 0.62
	var r := Rect2(at - Vector2(w * 0.5, 14), Vector2(w, 27))
	var pts := PackedVector2Array([r.position + Vector2(3, 0), r.position + Vector2(w, 2), r.end - Vector2(2, 0), r.position + Vector2(0, 26)])
	under.draw_colored_polygon(Transform2D(0.0, Vector2(2, 3)) * pts, Color(0, 0, 0, 0.35))
	under.draw_colored_polygon(pts, P.PAPER)
	pts.append(pts[0])
	under.draw_polyline(pts, INK, 1.6, true)
	var c := r.position + Vector2(15, 15)  # a bulb of garlic
	under.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 7), c + Vector2(-7, 2), c + Vector2(-4.5, -3), c + Vector2(-1.2, -5), c + Vector2(0, -10), c + Vector2(1.2, -5), c + Vector2(4.5, -3), c + Vector2(7, 2), c + Vector2(3, 7)]), P.DIM)
	P.say(under, str(n), r.position + Vector2(26, 13 + px * 0.37), px, P.INK)


func _draw_under() -> void:
	if house.mode != "poker" or house.game == null:
		return
	var play: Node3D = room.play
	for i in 4:
		if play.bets[i].n > 0:
			_tag(room.cam.unproject_position(play.bets[i].node.global_position + Vector3.UP * 0.12) - Vector2(0, 20), play.bets[i].n, 18)
	if play.pot.n > 0:
		_tag(room.cam.unproject_position(play.pot.node.global_position + Vector3.UP * 0.2) - Vector2(0, 22), play.pot.n, 22)


func _draw_over() -> void:
	if house.bell or house.mode not in ["poker", "wheel"]:
		return
	for i in 4:
		var w: Dictionary = words[i]
		if t < w.from or t > w.until or w.text == "":
			continue
		var head: Vector2 = room.cam.unproject_position(room.people[i].global_position + Vector3.UP * 1.05)
		var wide := InkUi.LookUi.font(P.title(w.text, 18), 18).get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 34.0
		var right := 1262.0 if house.mode == "poker" else 628.0
		var at := Vector2(clampf(head.x - wide * 0.5, 18, maxf(right - wide, 18)), clampf(head.y + 26, 110, 470))
		if house.mode == "poker" and i > 0:  # under their own slip, or under the cards they have shown
			at = house.slip_at(i) + Vector2(4, 126 if room.play.shown(i) else 72)
			if i == 2:  # clear of the slip on their left
				at = house.slip_at(i) + Vector2(minf(4, 136 - wide), 72)
			at.x = minf(at.x, right - wide)
		var k := clampf((t - w.from) * 8.0, 0.0, 1.0)
		at.y += 8.0 * (1.0 - k)
		InkUi.stroke(over, Rect2(at.x - 6, at.y, int(wide / 8.0) * 8 + 16, 34), INK, 3, k * clampf((w.until - t) * 5.0, 0.0, 1.0), "house ")
		P.say(over, w.text, at + Vector2(wide * 0.5, 23), 18, P.PAPER, true)
	if house.mode == "wheel" and past:
		for i in past.size():
			var at := Vector2(58 + i * 40, 590)
			var n: int = past[i]
			InkUi.seal(over, at, 17, "", i == 0, P.DEEP if n == 0 else (P.RED if n in _table.RED else INK) if _table else INK)
			P.say(over, str(n), at + Vector2(0, 6), 16, P.PAPER, true)


func _process(dt: float) -> void:
	t += dt
	if house.table != _table and is_instance_valid(house.table):
		mat(house.table)
	_watch_wheel(dt)
	under.queue_redraw()
	over.queue_redraw()
