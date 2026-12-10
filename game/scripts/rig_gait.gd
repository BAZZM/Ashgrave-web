extends RefCounted
## The numbers and the sums of RigVisual's locomotion (walk, run, and what a figure does when it moves faster than its run
## clip can be played): which gait a ground speed takes, how fast the clip plays, and how much lean, bob and stride make
## up for the speed the clip no longer follows. Speeds are in the figure's own units per second (ground speed / its scale);
## a "rate" is clip seconds per second (AnimationPlayer.speed_scale).
##
## Two kinds of clip library:
## - KayKit's (the default figures). The run clip follows the ground exactly up to Clips.RUN_TOP, the game's sprint speed
##   before agility and the road bonus: the rig check's gait rows hold the feet to the ground there, and the figure looks
##   as it did. Only the speed above that (agility, roads) is treated here.
## - a motion-captured one (mj_figure.gd gives its own walk_natural and run_natural). Its run is a real person's, so it
##   is kept within TOP_MOCAP of its natural speed and everything above is treated here.
##
## Above the top the rate grows with the square root of the speed, to CADENCE_MAX times the top at most; the rest is
## stride: the figure leans, bobs a little higher and swings its thighs a little wider, all by `over` (0 to 1).

const Clips := preload("res://scripts/rig_clips.gd")

## A motion-captured clip is played between these shares of its natural speed (walk below, run above).
const LOW_MOCAP := 0.8
const TOP_MOCAP := 1.25
## Where no speed suits both clips (a slow walk clip, a fast run clip), the walk is sped up to this at most before the run takes over.
const WALK_STRETCH := 2.0
## Coming down, the run hands back to the walk at this share of the speed at which it took over (so it does not flicker).
const HYSTERESIS := 0.85
## Above the top: rate = top x min(sqrt(speed / top speed), CADENCE_MAX).
const CADENCE_MAX := 1.45
## `over` is 1 (full lean, bob and stride) at this many times the top speed: OVER_FULL for KayKit's clips (agility 99 on
## a road at a sprint is 1.61 times), OVER_FULL_MOCAP for a motion-captured run (the game's walk is 2.2 times its top,
## its sprint 5, so the lean is spread over the game's whole range).
const OVER_FULL := 2.0
const OVER_FULL_MOCAP := 6.0
## Degrees of forward lean at over = 1 (KayKit's run already leans some 35 degrees, so it gets less), and the share of it
## taken at the hips (the rest at the spine: a lean at the hips alone swings the feet back and the front foot into the ground).
const LEAN_MAX := 5.0
const LEAN_MAX_MOCAP := 12.0
const LEAN_HIPS := 0.4
## How much higher the hips' rise and fall is at over = 1 (0.25: a quarter more), for a longer time in the air.
const BOB := 0.25
## Stride: the thighs' swing about the hips (away from the rest pose) is this much wider at over = 1. STRIDE_ON false turns it off.
const STRIDE_ON := true
const STRIDE := 1.2
## Seconds: the cross-fade between walk and run, the easing of the speed that chooses the gait, and of `over`.
const XFADE := 0.18
const EASE := 0.12
const OVER_EASE := 0.15

static var _shift := {}  # library instance id -> where the run clip's cycle is when the walk clip's is at 0 (0 to 1)


## The speed at which the walk hands over to the run.
static func run_at(walk_natural: float, run_natural: float, mocap: bool) -> float:
	if not mocap:
		return Clips.RUN_AT
	return clampf(run_natural * LOW_MOCAP, walk_natural * TOP_MOCAP, walk_natural * WALK_STRETCH)


## The speed up to which the run clip follows the ground exactly.
static func run_top(run_natural: float, mocap: bool) -> float:
	return run_natural * TOP_MOCAP if mocap else Clips.RUN_TOP


## [rate, over wanted] of the run clip at speed `vs`.
static func run_rate(vs: float, run_natural: float, mocap: bool) -> Array:
	var top := run_top(run_natural, mocap)
	if vs <= top:
		return [vs / run_natural, 0.0]
	var x := vs / top
	var full := OVER_FULL_MOCAP if mocap else OVER_FULL
	return [top / run_natural * minf(sqrt(x), CADENCE_MAX), clampf((x - 1.0) / (full - 1.0), 0.0, 1.0)]


## How far the run clip's cycle is ahead of the walk clip's (0 to 1): a walk at cycle time p matches the run at p + this,
## so the same foot is forward in both when one fades into the other. Read from the clips themselves (the first
## harmonic of the difference between the two thighs' rotations), once for each library.
static func phase_shift(lib: AnimationLibrary) -> float:
	if lib == null:
		return 0.0
	var id := lib.get_instance_id()
	if not _shift.has(id):
		var axis := [-1]
		var run := _phase(lib.get_animation(Clips.RUN) if lib.has_animation(Clips.RUN) else null, axis)
		var walk := _phase(lib.get_animation(Clips.WALK) if lib.has_animation(Clips.WALK) else null, axis)
		_shift[id] = fposmod(run - walk, 1.0) if run >= 0.0 and walk >= 0.0 else 0.0
	return _shift[id]


static func forget() -> void:
	_shift.clear()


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
