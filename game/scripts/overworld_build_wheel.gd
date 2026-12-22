extends RefCounted

## The build wheel (home building, overworld_build.gd, which loads it with itself): hold B, the right mouse button or a
## pad's right stick, push toward a slice, let go. Its four slices never move, so the hand learns them: BUILD up, SWAP
## right, UNDO down, TAKE left. BUILD and SWAP fan out into a second ring. A tap of B still turns building on and off.
## It chooses; overworld_build.gd decides what may be done.

const SLICES := ["BUILD", "SWAP", "UNDO", "TAKE"]
const SWAPS := ["wall", "stone", "door", "fence"]
const R := 236.0  # the outer edge, in the HUD's 1280x720
const HUB := 0.27  # of R: inside it nothing is chosen
const RING := 0.6  # of R: beyond it a slice's own choices are
const FAN := {"BUILD": 0.37, "SWAP": 0.42}  # radians a choice takes
const TAP_MS := 220
const INK := Color("#0E0C0B")
const DEEP := Color("#2A2624")
const BONE := Color("#E8E0CF")
const BLOOD := Color("#B3121B")

var b: RefCounted  # overworld_build.gd
var on := false
var at := Vector2.ZERO
## The slice and the choice in it that letting go takes, or -1.
var slice := -1
var choice := -1
## The placed piece the wheel was opened on (its index in Run.data.builds), or -1.
var target := -1
var _by_tap := false
var _since := 0
var _rest := true


func _init(builder: RefCounted) -> void:
	b = builder


func kids(i: int) -> Array:
	return b.ORDER if i == 0 else SWAPS if i == 1 else []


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
	if slice < 0:
		if _by_tap and Time.get_ticks_msec() - _since < TAP_MS:
			b.toggle()
		return
	match SLICES[slice]:
		"BUILD":
			if choice >= 0:
				b.choose(b.ORDER[choice])
		"SWAP":
			if choice >= 0:
				b.tell(b.swap(target, SWAPS[choice]))
		"UNDO":
			b.tell(b.undo())
		"TAKE":
			b.tell(b.take(target) if target >= 0 else "Point at something you built to take it down")


func cancel() -> void:
	on = false


func draw(h: WorldHud) -> void:
	# A quick tap shows no wheel.
	if not on or (_by_tap and slice < 0 and Time.get_ticks_msec() - _since < TAP_MS):
		return
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0, 0, 0, 0.45))
	for i in 4:
		var mid := i * PI * 0.5 - PI * 0.5
		var idle: bool = (i == 1 and not b.can_swap(target)) or (i == 2 and not b.can_undo()) or (i == 3 and target < 0)
		_seg(h, HUB, RING, mid, PI * 0.5, BLOOD if i == slice else INK)
		h._text(SLICES[i], at + Vector2.from_angle(mid) * R * 0.435 + Vector2(0, 7), 19, Color(BONE, 0.4 if idle and i != slice else 1.0))
	if slice >= 0:
		var list := kids(slice)
		for j in list.size():
			var fan: float = FAN[SLICES[slice]]
			var mid := slice * PI * 0.5 - PI * 0.5 + (j - (list.size() - 1) * 0.5) * fan
			_seg(h, RING + 0.02, 1.0, mid, fan, BLOOD if j == choice else DEEP)
			var can: bool = b.afford(list[j]) if slice == 0 else b.can_swap(target)
			h._text(String(b.PIECES[list[j]].short), at + Vector2.from_angle(mid) * R * 0.81 + Vector2(0, 5), 14, Color(BONE, 1.0 if can else 0.45), true, R * fan * 0.76)
	h.draw_circle(at, R * (HUB - 0.015), INK)
	var top := ""
	var sub := ""
	if slice == 0 and choice >= 0:
		top = b.PIECES[b.ORDER[choice]].label
		sub = b.cost_text(b.ORDER[choice])
	elif target >= 0:
		top = b.PIECES[Run.data.builds[target][0]].label
	if top != "":
		h._text(top, at + Vector2(0, 0 if sub != "" else 6), 14, BONE, true, R * HUB * 1.7)
	if sub != "":
		h._text(sub, at + Vector2(0, 19), 12, Color(BONE, 0.8), true, R * HUB * 1.6)


func _seg(h: WorldHud, r0: float, r1: float, mid: float, wide: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(at + Vector2.from_angle(mid - wide * 0.5 + wide * i / 12.0) * r1 * R)
	for i in 13:
		pts.append(at + Vector2.from_angle(mid + wide * 0.5 - wide * i / 12.0) * r0 * R)
	h.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	h.draw_polyline(pts, BONE, 1.5, true)
