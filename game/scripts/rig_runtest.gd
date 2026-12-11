extends Node
## Debug only (`--runtest=N`, loaded by rig_visual.gd when the argument is there): the first hero runs on the spot at N
## times the game's run speed (overworld_hero.gd RUN_SPEED, before agility and roads), and the gait, the clip's rate and
## the lean are printed twice a second, so pictures can be taken (check.js --probe --shots). `--runview=side` (or
## `quarter`, `front`) puts a camera there; without it the view is whatever the scene has (`--mjstage`: from the front).
## `--runsweep`: the speed goes from a slow walk up to N and back, over and over.

const RUN_SPEED := 9.5

var _rv: Node3D
var _cam: Camera3D
var _t := 0.0
var _mult := 1.0
var _said := false
var _clock := 3.0
var _sweep := "--runsweep" in OS.get_cmdline_user_args()
var _n := false  # whether the figure's own clip library has arrived (the list is printed again then)
var _measured := -1.0  # when the feet were last measured (_clock), or -1
## `--runsweep`: the gait last frame, how far the left foot was ahead of the right then, and a hand-over being followed
## ([text, seconds since, readings]).
var _was := &""
var _ahead := 0.0
var _hand: Array = []


func setup(rv: Node3D) -> void:
	_rv = rv
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runtest="):
			_mult = a.trim_prefix("--runtest=").to_float()
	var view := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runview="):
			view = a.trim_prefix("--runview=")
	if view != "":
		_cam = Camera3D.new()
		_cam.name = "RunTest"
		_cam.fov = 40.0
		_rv.add_child(_cam)
		var from: Vector3 = {"side": Vector3(6.5, 1.2, 0), "quarter": Vector3(4.6, 1.4, -4.6), "front": Vector3(0, 1.3, -6.5)}.get(view, Vector3(6.5, 1.2, 0))
		_cam.position = from
		_cam.look_at(_rv.to_global(Vector3(0, 1.0, 0)))
	print("RUNTEST x%.2f = %.2f u/s" % [_mult, _mult * RUN_SPEED])


func _process(delta: float) -> void:
	if not is_instance_valid(_rv):
		return
	_clock += delta
	var m := _mult
	if _sweep:  # up from a slow walk to N and back, every 6 s, to see the gaits hand over
		m = lerpf(0.05, _mult, absf(fposmod(_clock / 3.0, 2.0) - 1.0))
	_rv.set(&"_test_v", m * RUN_SPEED)
	if _cam != null:
		_cam.make_current()
	if _sweep:
		_handover(delta)
	_t += delta
	if _t >= 0.5:
		_t = 0.0
		var g: Dictionary = _rv.call(&"debug_gait")
		_said = _said and _n == bool(g.own_table)
		_n = bool(g.own_table)
		var steps: float = 2.0 * float(g.rate) / maxf(float(g.clip_len), 0.01)
		if not _said:
			_said = true
			var ap: AnimationPlayer = _rv.get(&"_ap")
			var lib := ap.get_animation_library(&"")
			var names := lib.get_animation_list()
			print("RUNTEST clips (%d): %s" % [names.size(), ", ".join(names)])
			var rows: Array = g.table.rows
			for i in rows.size():
				print("RUNTEST gait %d %s natural=%.2f own u/s, takes over from the one before at %.2f, hands on at %.2f%s" % [i, rows[i].clip, rows[i].natural,
					rows[i - 1].up if i > 0 else 0.0, rows[i].up, "" if i == 0 else " (leads it by %.2f of a cycle)" % (load("res://scripts/rig_gait.gd") as GDScript).call(&"shift", lib, g.table, i - 1, i)])
			if _sweep:
				_sync_check(ap, g.table)
			print("RUNTEST top=%.2f own u/s, over full at x%.1f, lean %.0f deg" % [g.table.top, g.table.over_full, g.table.lean])
		if not _sweep and _clock > 4.5 and (_measured < 0.0 or _clock - _measured > 4.0):
			_measured = _clock
			_feet(m * RUN_SPEED)
		print("RUNTEST gait=%s rate=%.2f (%.1f steps/s) lean=%.1f deg over=%.2f own_speed=%.2f natural=%.2f follows=%.0f%%" % [
			g.gait, g.rate, steps, g.lean, g.over, g.own, g.natural, 100.0 * float(g.rate) * float(g.natural) / maxf(float(g.own), 0.01)])


## How well the feet follow the ground at ground speed `v`: the figure is stepped by hand (4 s at 120 steps a second,
## after 1 s to settle) and the ball of the lower foot is followed on the skeleton that is drawn (the worn figure's when
## there is one). While it is on the ground it should move back at `v`: 100% is a foot that stands still on the ground,
## less is a foot that slides forward over it, more one that slips back.
func _feet(v: float) -> void:
	var sk: Skeleton3D = _rv.get(&"_sk")
	var mj: Node = _rv.get(&"_mj")
	if mj != null and mj.get(&"_msk") != null:
		sk = mj.get(&"_msk")
	var bl := sk.find_bone("toes.l")
	var br := sk.find_bone("toes.r")
	if bl < 0 or br < 0:
		return
	_rv.set(&"manual_clock", true)
	var dt := 1.0 / 120.0
	var back: Vector3 = _rv.global_transform.basis.z.normalized()
	var pts: Array = []
	var ymin := INF
	for i in 120 + 480:
		_rv.call(&"tick", dt)
		if i < 120:
			continue
		var l := sk.global_transform * sk.get_bone_global_pose(bl).origin
		var r := sk.global_transform * sk.get_bone_global_pose(br).origin
		pts.append([l, r])
		ymin = minf(ymin, minf(l.y, r.y))
	_rv.set(&"manual_clock", false)
	var vs: Array = []
	var sum := 0.0
	for i in pts.size() - 1:
		var side := 0 if pts[i][0].y < pts[i][1].y else 1
		if pts[i][side].y < ymin + 0.04 and pts[i + 1][side].y < ymin + 0.04:
			var d: float = ((pts[i + 1][side] - pts[i][side]) as Vector3).dot(back) / dt
			vs.append(d)
			sum += d
	if vs.is_empty():
		return
	vs.sort()
	var g: Dictionary = _rv.call(&"debug_gait")
	print("RUNTEST feet follow %.0f%% (mean %.0f%%) at %.2f u/s: planted foot %.2f u/s, on the ground %.0f%% of the time, gait=%s rate=%.2f" % [
		100.0 * float(vs[vs.size() / 2]) / v, 100.0 * sum / vs.size() / v, v, vs[vs.size() / 2], 100.0 * vs.size() / pts.size(), g.gait, g.rate])


## `--runsweep`: when one gait hands over to another, how far the left foot is ahead of the right (own units) on the
## frame before and for the next 0.3 s. A hand-over at the same point of the step carries on smoothly; one half a step
## out swaps the feet within the cross-fade.
func _handover(delta: float) -> void:
	var sk: Skeleton3D = _rv.get(&"_sk")
	var mj: Node = _rv.get(&"_mj")
	if mj != null and mj.get(&"_msk") != null:
		sk = mj.get(&"_msk")
	var bl := sk.find_bone("toes.l")
	var br := sk.find_bone("toes.r")
	if bl < 0 or br < 0:
		return
	var inv: Transform3D = _rv.global_transform.affine_inverse() * sk.global_transform
	var ahead := (inv * sk.get_bone_global_pose(br).origin).z - (inv * sk.get_bone_global_pose(bl).origin).z
	var now: StringName = _rv.get(&"_loco")
	if now != _was and _was != &"" and now != &"":
		_hand = ["%s -> %s" % [_was, now], 0.0, ["%.2f" % _ahead]]
	elif not _hand.is_empty():
		_hand[1] += delta
		(_hand[2] as Array).append("%.2f" % ahead)
		if _hand[1] >= 0.3:
			print("RUNTEST handover %s: left foot ahead by %s" % [_hand[0], " ".join(_hand[2])])
			_hand = []
	_was = now
	_ahead = ahead


## `--runsweep`: is each hand-over at the same point of the step? Each gait's clip is posed at 48 times through its
## cycle and the time at which the left foot is furthest ahead of the right is read (first harmonic); the difference
## between two neighbours is what the cross-fade should shift by, printed beside what it does shift by (Gait.shift).
func _sync_check(ap: AnimationPlayer, table: Dictionary) -> void:
	var sk: Skeleton3D = _rv.get(&"_sk")
	var mj: Node = _rv.get(&"_mj")
	if mj != null and mj.get(&"_msk") != null:
		sk = mj.get(&"_msk")
	var bl := sk.find_bone("toes.l")
	var br := sk.find_bone("toes.r")
	var rows: Array = table.rows
	var peak: Array = []
	for r in rows:
		var a := ap.get_animation(r.clip) if ap.has_animation(r.clip) else null
		if a == null or bl < 0 or br < 0:
			return
		var sn := 0.0
		var cs := 0.0
		for i in 48:
			ap.play(r.clip, 0.0, 0.0)
			ap.seek(a.length * i / 48.0, true)
			if mj != null:
				mj.call(&"sync")
			var d := (sk.get_bone_global_pose(br).origin - sk.get_bone_global_pose(bl).origin).dot(sk.global_transform.basis.inverse() * _rv.global_transform.basis.z)
			sn += d * sin(TAU * i / 48.0)
			cs += d * cos(TAU * i / 48.0)
		peak.append(fposmod(atan2(sn, cs) / TAU, 1.0))
	_rv.set(&"_loco", &"")
	var Gait: GDScript = load("res://scripts/rig_gait.gd")
	for i in range(1, rows.size()):
		var used: float = Gait.call(&"shift", ap.get_animation_library(&""), table, i - 1, i)
		var seen := fposmod(peak[i] - peak[i - 1], 1.0)
		print("RUNTEST sync %s -> %s: shift used %.3f, feet say %.3f (out by %.3f of a cycle)" % [rows[i - 1].clip, rows[i].clip, used, seen, fposmod(used - seen + 0.5, 1.0) - 0.5])
