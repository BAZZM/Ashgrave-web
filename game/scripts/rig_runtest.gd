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
	_t += delta
	if _t >= 0.5:
		_t = 0.0
		_said = _said and _n == (_rv.get(&"_mj") != null and _rv.get(&"run_natural") != 3.2)
		_n = _rv.get(&"_mj") != null and _rv.get(&"run_natural") != 3.2
		var g: Dictionary = _rv.call(&"debug_gait")
		var steps: float = 2.0 * float(g.rate) / maxf(float(g.clip_len), 0.01)
		if not _said:
			_said = true
			var ap: AnimationPlayer = _rv.get(&"_ap")
			var lib := ap.get_animation_library(&"")
			var names := lib.get_animation_list()
			print("RUNTEST clips (%d): %s" % [names.size(), ", ".join(names)])
			print("RUNTEST run clip leads walk clip by %.2f of a cycle" % (load("res://scripts/rig_gait.gd") as GDScript).call(&"phase_shift", lib))
		print("RUNTEST gait=%s rate=%.2f (%.1f steps/s) lean=%.1f deg over=%.2f own_speed=%.2f natural walk=%.2f run=%.2f follows=%.0f%%" % [
			g.gait, g.rate, steps, g.lean, g.over, g.own, g.walk_natural, g.run_natural,
			100.0 * float(g.rate) * float(g.run_natural if g.gait == &"Running_A" else g.walk_natural) / maxf(float(g.own), 0.01)])
