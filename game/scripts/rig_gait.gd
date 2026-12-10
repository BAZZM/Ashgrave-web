extends RefCounted
## The numbers and the sums of RigVisual's locomotion (walk, run, and what a figure does when it moves faster than its run
## clip can be played): which gait a ground speed takes, how fast the clip plays, and how much lean, bob and stride make
## up for the speed the clip no longer follows. Speeds are in the figure's own units per second (ground speed / its scale);
## a "rate" is clip seconds per second (AnimationPlayer.speed_scale).
##
## A figure's gaits are a table (`gaits()`): its locomotion loops from the slowest to the fastest, each with the speed at
## which its planted foot stands still on the ground (its natural speed). Each loop is played at speed / natural, so the
## feet follow the ground; the next loop takes over at its `up` speed and hands back at HYSTERESIS times that. Only the
## last loop has a top: up to it the loop follows the ground, above it the rate grows with the square root of the speed,
## to CADENCE_MAX times the top at most, and the rest is stride: the figure leans, bobs a little higher and swings its
## thighs a little wider, all by `over` (0 to 1).
##
## - KayKit's library (the default figures, `kaykit()`): walk and run. The run follows the ground exactly up to
##   Clips.RUN_TOP, the game's sprint speed before agility and the road bonus: the rig check's gait rows hold the feet
##   to the ground there. Only the speed above that (agility, roads) is treated here.
## - a motion-captured library (mj_figure.gd hands its own table to RigVisual.set_gaits): each loop is a real person's,
##   so it is kept between LOW_MOCAP and TOP_MOCAP of its natural speed where the next loop allows.

const Clips := preload("res://scripts/rig_clips.gd")

## A motion-captured loop is played between these shares of its natural speed where its neighbours allow.
const LOW_MOCAP := 0.8
const TOP_MOCAP := 1.25
## Where no speed suits two neighbouring loops (a slow walk, a fast run), the slower is sped up to this at most before the faster takes over.
const WALK_STRETCH := 2.0
## Coming down, a loop hands back to the slower one at this share of the speed at which it took over (so it does not flicker).
const HYSTERESIS := 0.85
## Above the top: rate = top x min(sqrt(speed / top speed), CADENCE_MAX).
const CADENCE_MAX := 1.45
## `over` is 1 (full lean, bob and stride) at this many times the top speed (agility 99 on a road at a sprint is 1.61
## times the game's sprint). A table may give its own.
const OVER_FULL := 2.0
## Degrees of forward lean at over = 1 (KayKit's run already leans some 35 degrees, so it gets little; a table may give
## its own), and the share of it taken at the hips (the rest at the spine: a lean at the hips alone swings the feet back
## and the front foot into the ground).
const LEAN_MAX := 5.0
const LEAN_HIPS := 0.4
## How much higher the hips' rise and fall is at over = 1 (0.25: a quarter more), for a longer time in the air.
const BOB := 0.25
## Stride: the thighs' swing about the hips (away from the rest pose) is this much wider at over = 1. STRIDE_ON false turns it off.
const STRIDE_ON := true
const STRIDE := 1.2
## Seconds: the cross-fade between two gaits, the easing of the speed that chooses the gait, and of `over`.
const XFADE := 0.18
const EASE := 0.12
const OVER_EASE := 0.15

static var _est := {}  # library instance id -> {&"axis": [component], clip -> where the left thigh leads most (0 to 1, or -1)}
static var _kaykit := {}


## A gait table. `rows`: [{clip, natural, touch (optional: the cycle time, 0 to 1, at which the left foot touches down),
## up (optional: the speed at which the next row takes over)}], slowest first, speeds in the figure's own units.
## `top`: the speed up to which the last row follows the ground (default TOP_MOCAP x its natural). `over_full`: `over`
## is 1 at this many times the top. `lean`: degrees of forward lean at over = 1.
## Where `up` is not given: if the two loops' ranges (LOW_MOCAP to TOP_MOCAP of natural) meet, half way through what
## they share (in ratio); if they do not, where the faster loop's range begins, but the slower loop is not sped up
## beyond WALK_STRETCH.
static func gaits(rows: Array, top := -1.0, over_full := OVER_FULL, lean := LEAN_MAX) -> Dictionary:
	var out: Array = []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var g := {"clip": StringName(r.clip), "natural": float(r.natural), "touch": float(r.get("touch", -1.0)), "up": INF}
		if i < rows.size() - 1:
			var lo: float = float(rows[i + 1].natural) * LOW_MOCAP
			var hi: float = g.natural * TOP_MOCAP
			g.up = float(r.up) if r.has("up") else (sqrt(lo * hi) if lo <= hi else minf(lo, g.natural * WALK_STRETCH))
		out.append(g)
	return {"rows": out, "top": top if top > 0.0 else float(out[-1].natural) * TOP_MOCAP, "over_full": over_full, "lean": lean}


## KayKit's walk and run (rig_clips.gd), as the default figures have always moved.
static func kaykit() -> Dictionary:
	if _kaykit.is_empty():
		_kaykit = gaits([{"clip": Clips.WALK, "natural": Clips.WALK_NATURAL, "up": Clips.RUN_AT}, {"clip": Clips.RUN, "natural": Clips.RUN_NATURAL}],
			Clips.RUN_TOP, OVER_FULL, LEAN_MAX)
	return _kaykit


## The row for speed `gv`, coming from row `now` (-1: from none, so without hysteresis).
static func pick(g: Dictionary, now: int, gv: float) -> int:
	var rows: Array = g.rows
	var i := maxi(now, 0)
	while i < rows.size() - 1 and gv >= float(rows[i].up):
		i += 1
	while now >= 0 and i > 0 and gv < float(rows[i - 1].up) * HYSTERESIS:
		i -= 1
	return i


## [rate, over wanted] of row `i` at speed `vs`.
static func rate(g: Dictionary, i: int, vs: float) -> Array:
	var rows: Array = g.rows
	var natural: float = rows[i].natural
	var top: float = g.top
	if i < rows.size() - 1 or vs <= top:
		return [vs / natural, 0.0]
	var x := vs / top
	return [top / natural * minf(sqrt(x), CADENCE_MAX), clampf((x - 1.0) / (float(g.over_full) - 1.0), 0.0, 1.0)]


## How far row `to`'s cycle is ahead of row `from`'s (0 to 1): `from` at cycle time p matches `to` at p + this, so the
## same foot is forward in both when one fades into the other. From the two loops' touchdown times when both give one;
## otherwise read from the clips themselves (the first harmonic of the difference between the two thighs' rotations),
## once for each library.
static func shift(lib: AnimationLibrary, g: Dictionary, from: int, to: int) -> float:
	var rows: Array = g.rows
	var a: Dictionary = rows[from]
	var b: Dictionary = rows[to]
	if float(a.touch) >= 0.0 and float(b.touch) >= 0.0:
		return fposmod(float(b.touch) - float(a.touch), 1.0)
	if lib == null:
		return 0.0
	var id := lib.get_instance_id()
	if not _est.has(id):
		_est[id] = {&"axis": [-1]}
	var e: Dictionary = _est[id]
	# The fastest loop first: the axis read is chosen on it (it moves most).
	for i in range(rows.size() - 1, -1, -1):
		var c: StringName = rows[i].clip
		if not e.has(c):
			e[c] = _phase(lib.get_animation(c) if lib.has_animation(c) else null, e[&"axis"])
	var pa: float = e[a.clip]
	var pb: float = e[b.clip]
	return fposmod(pb - pa, 1.0) if pa >= 0.0 and pb >= 0.0 else 0.0


static func forget() -> void:
	_est.clear()


## The cycle time (0 to 1) at which the left thigh is furthest from the right one, or -1 (no thigh tracks). `axis` holds
## the quaternion component read, chosen on the first clip asked (the one that moves most) and used for the next.
static func _phase(a: Animation, axis: Array) -> float:
	if a == null or a.length <= 0.0:
		return -1.0
	var tl := -1
	var tr := -1
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var p := String(a.track_get_path(t))
		if p.ends_with(":upperleg.l"):
			tl = t
		elif p.ends_with(":upperleg.r"):
			tr = t
	if tl < 0 or tr < 0:
		return -1.0
	var n := 32
	var d: Array = []
	for i in n:
		var t := a.length * float(i) / n
		var l := a.rotation_track_interpolate(tl, t)
		var r := a.rotation_track_interpolate(tr, t)
		if l.w < 0.0:
			l = -l
		if r.w < 0.0:
			r = -r
		d.append(Vector3(l.x - r.x, l.y - r.y, l.z - r.z))
	if axis[0] < 0:
		var lo := Vector3.ONE * 9.0
		var hi := Vector3.ONE * -9.0
		for v in d:
			lo = lo.min(v)
			hi = hi.max(v)
		axis[0] = (hi - lo).max_axis_index()
	var s := 0.0
	var c := 0.0
	for i in n:
		var w := TAU * float(i) / n
		s += d[i][axis[0]] * sin(w)
		c += d[i][axis[0]] * cos(w)
	return fposmod(atan2(s, c) / TAU, 1.0)
