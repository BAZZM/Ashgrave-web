extends RefCounted

## The build wheel (home building, overworld_build.gd, which loads it with itself): hold B, the right mouse button or a
## pad's right stick, push toward a slice, let go. Its four slices never move, so the hand learns them: BUILD up, SWAP
## right, UNDO down, TAKE left. BUILD and SWAP fan out into a second ring. A tap of B still turns building on and off.
## It chooses; overworld_build.gd decides what may be done.

const SLICES := ["BUILD", "SWAP", "UNDO", "TAKE"]
const SWAPS := ["wall", "stone", "door", "fence"]
## On a stretch of the clan's own wall SWAP is RAISE, and these are its choices (clan.gd TIERS, then mending).
const RAISES := ["timber", "stone", "iron", "mend"]
const R := 236.0  # the outer edge, in the HUD's 1280x720
const HUB := 0.27  # of R: inside it nothing is chosen
const RING := 0.6  # of R: beyond it a slice's own choices are
const FAN := {"BUILD": 0.37, "SWAP": 0.42, "TAKE": 0.42}  # radians a choice takes
const TAP_MS := 220
const SEAL := 43.0  # how big a slice's round seal is
const SLIP := 32.0  # and one of its choices
# Medieval Ninja Magic: paper and brush ink, vermilion for what is chosen.
const INK := Color("#0D0F1A")
const PAPER := Color("#EFE7D2")
const RED := Color("#D23A2A")

var b: RefCounted  # overworld_build.gd
var on := false
var at := Vector2.ZERO
## The slice and the choice in it that letting go takes, or -1.
var slice := -1
var choice := -1
## The placed piece the wheel was opened on (its index in Run.data.builds), or -1.
var target := -1
## The stretch of the clan's wall it was opened on (its index in the builder's camp), or -1.
var stretch := -1
var _aimed: Array = []  # the piece itself: in the shared war others build meanwhile
var _by_tap := false
var _since := 0
var _rest := true


func _init(builder: RefCounted) -> void:
	b = builder


func kids(i: int) -> Array:
	if i == 0:
		return b.order() + range(_plans())  # the clan's plans after the pieces
	if i == 3:
		# A plain flick left still takes; keeping a plan is below it, and nothing is above.
		return ["plan", "take", ""] if target >= 0 and b.ow.clan != null and b.ow.clan.has() else []
	if i == 1 and stretch < 0 and b.hurt(target):
		return ["mend"]
	return (SWAPS if stretch < 0 else RAISES) if i == 1 else []


func _plans() -> int:
	return b.ow.clan.plans.count() if b.ow.clan != null else 0


## Open round `pos`, moved in from the screen's edges. tap: whether a quick press and release turns building on or off.
func open(pos: Vector2, size: Vector2, tap: bool) -> void:
	at = pos.clamp(Vector2(R, R) + Vector2(8, 8), size - Vector2(R, R) - Vector2(8, 8))
	b.release()
	on = true
	slice = -1
	choice = -1
	_by_tap = tap
	_since = Time.get_ticks_msec()
	_rest = true
	target = b.pointed()
	stretch = b.pointed_camp()
	if stretch >= 0:
		target = -1
	_aimed = Run.data.builds[target] if target >= 0 else []


func _aim() -> void:
	if target >= 0 and (target >= Run.data.builds.size() or Run.data.builds[target] != _aimed):
		target = (Run.data.builds as Array).find(_aimed)


## The mouse is at `pos`.
func point(pos: Vector2) -> void:
	var v := (pos - at) / R
	if v.length() < HUB:
		slice = -1
		choice = -1
		return
	if v.length() < RING or slice < 0:
		slice = _slice_at(v)
		choice = -1
	if v.length() >= RING:
		choice = _choice_at(v)


## A pad's stick is pushed `v`. The first push picks the slice and turning the stick then runs along its choices; a stick
## let go keeps what it chose, since it springs back as the thumb leaves it.
func stick(v: Vector2) -> void:
	if v.length() < 0.35:
		_rest = true
		return
	if v.length() < 0.6:
		return
	if _rest:
		_rest = false
		slice = _slice_at(v)
	choice = _choice_at(v)


func _slice_at(v: Vector2) -> int:
	return posmod(roundi((v.angle() + PI * 0.5) / (PI * 0.5)), 4)


func _choice_at(v: Vector2) -> int:
	var n := kids(slice).size()
	if n == 0:
		return -1
	var off := angle_difference(slice * PI * 0.5 - PI * 0.5, v.angle())
	return clampi(floori(off / float(FAN[SLICES[slice]]) + n * 0.5), 0, n - 1)


## Let go: do what is chosen.
func close() -> void:
	if not on:
		return
	on = false
	_aim()
	if slice < 0:
		if _by_tap and Time.get_ticks_msec() - _since < TAP_MS:
			b.toggle()
		return
	match SLICES[slice]:
		"BUILD":
			if choice >= b.order().size():
				b.choose_plan(choice - b.order().size())
			elif choice >= 0:
				b.choose(b.order()[choice])
		"SWAP":
			if choice >= 0:
				b.tell(b.ow.clan.harm.mend(target) if stretch < 0 and b.hurt(target) else b.swap(target, SWAPS[choice]) if stretch < 0 else b.ow.clan.raise_one(b.camp[stretch], choice))
		"UNDO":
			b.tell(b.undo())
		"TAKE":
			b.tell(b.ow.clan.plans.keep(target) if choice == 0 and kids(3).size() > 0 else b.take(target) if target >= 0 else "The camp comes with the land" if stretch >= 0 else "Point at something you built to take it down")


func cancel() -> void:
	on = false


## No panel: a brushed ring over the world, a paper seal for each slice, and its choices as smaller ones outside it.
func draw(h: WorldHud) -> void:
	# A quick tap shows no wheel.
	if not on or (_by_tap and slice < 0 and Time.get_ticks_msec() - _since < TAP_MS):
		return
	_aim()
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(INK, 0.3))
	_ring(h, R * 0.46)
	for i in 4:
		var idle: bool = (i == 1 and stretch < 0 and not b.can_swap(target) and not b.hurt(target)) or (i == 2 and not b.can_undo()) or (i == 3 and target < 0)
		_seal(h, at + Vector2.from_angle(i * PI * 0.5 - PI * 0.5) * R * 0.46, SEAL, "RAISE" if i == 1 and stretch >= 0 else "MEND" if i == 1 and b.hurt(target) else SLICES[i], 18, i == slice, idle)
	if slice >= 0:
		var list := kids(slice)
		for j in list.size():
			if list[j] is String and list[j] == "":
				continue
			var mid := slice * PI * 0.5 - PI * 0.5 + (j - (list.size() - 1) * 0.5) * float(FAN[SLICES[slice]])
			var on_wall := slice == 1 and stretch >= 0
			var is_plan := list[j] is int
			var can: bool = is_plan or slice == 3 or b.afford(list[j]) if slice == 0 or slice == 3 else b.ow.clan.harm.why_not(target) == "" if slice == 1 and not on_wall and b.hurt(target) else b.can_swap(target) if not on_wall else b.ow.clan.why_not_raise(b.camp[stretch], j) == ""
			_seal(h, at + Vector2.from_angle(mid) * R * 0.86, SLIP, "PLAN %d" % (list[j] + 1) if is_plan else String(b.PIECES[list[j]].short) if not on_wall and slice != 3 and list[j] != "mend" else String(list[j]).to_upper(), 14, j == choice, not can)
	var top := ""
	var sub := ""
	if slice == 0 and choice >= b.order().size():
		var pl: Dictionary = b.ow.clan.state().plans[choice - b.order().size()]
		top = "%d pieces" % pl.pieces.size()
		sub = b.ow.clan.words(b.ow.clan.plans.bill(pl.pieces))
	elif slice == 3 and choice == 0:
		top = "Keep its plan"
		sub = "%d pieces" % b.ow.clan.plans.joined(target).size()
	elif slice == 0 and choice >= 0:
		top = b.PIECES[b.order()[choice]].label
		sub = b.cost_text(b.order()[choice])
	elif stretch >= 0:
		top = b.PIECES[b.camp[stretch][0]].label
		sub = b.ow.clan.wall_text(b.camp[stretch], choice if slice == 1 else -1)
	elif target >= 0:
		top = b.PIECES[Run.data.builds[target][0]].label
		if b.hurt(target):
			sub = b.ow.clan.harm.text(target, slice == 1 and choice >= 0)
	if top != "":
		h._text(top, at + Vector2(0, 0 if sub != "" else 6), 16, PAPER, true, R * 0.5)
	if sub != "":
		h._text(sub, at + Vector2(0, 20), 13, PAPER, true, R * 0.5)


## One brush stroke round the hub: it starts thick, thins as the ink runs out and stops short of closing.
func _ring(h: WorldHud, r: float) -> void:
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 49:
		var t := i / 48.0
		var dir := Vector2.from_angle(-2.0 + t * 5.9)
		var w := lerpf(11.0, 2.0, t) * minf(1.0, t * 12.0 + 0.3) + sin(t * 37.0) * 0.9
		pts.append(at + dir * (r + w))
		inner.append(at + dir * (r - w * 0.7))
	inner.reverse()
	pts.append_array(inner)
	h.draw_colored_polygon(pts, Color(INK, 0.9))


## A round paper seal with an uneven edge, stamped red when it is the chosen one and faint when it can do nothing.
func _seal(h: WorldHud, c: Vector2, r: float, word: String, font_size: int, chosen: bool, idle: bool) -> void:
	var edge := PackedVector2Array()
	var ink := PackedVector2Array()
	for i in 32:
		var a := i * TAU / 32.0
		var wob := sin(a * 3.0 + c.x) * 0.018 + sin(a * 7.0 + c.y) * 0.012
		edge.append(c + Vector2.from_angle(a) * r * (1.0 + wob))
		ink.append(c + Vector2.from_angle(a) * (r * (1.0 + wob * 2.0) + 3.0))
	h.draw_colored_polygon(ink, INK)
	h.draw_colored_polygon(edge, RED if chosen else PAPER.lerp(INK, 0.45) if idle else PAPER)
	var w: float = h._font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var zoom := minf(1.0, (r * 2.0 - 10.0) / w)
	h.draw_set_transform(c + Vector2(0, font_size * 0.36 * zoom), 0.0, Vector2(zoom, zoom))
	h.draw_string(h._font, Vector2(-w * 0.5, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER if chosen else Color(INK, 0.75 if idle else 1.0))
	h.draw_set_transform(Vector2.ZERO)
