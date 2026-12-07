extends RefCounted
## ---- Jamsheed test (tools/check.js scenario `jamsheed`): `--autoplay=gather --jamsheed=now --jam-bot=MODE`, MODE one of
## `dodge-win` (run out of the warning circle, then win the duel: his health is cut to a fifth so it ends quickly) and
## `stand-lose` (stand in it, take the slam, then stand idle in the duel and lose). Loaded by overworld_bot.gd only with the
## argument. Turns the camera to him while he is perched, and frames each beat for `--jam-hold` pictures. After the duel it
## walks a few steps and prints "JAM done ..." (did the land come back: the hero moves, the HUD is up, he is gone), then quits.

var bots
var ow
var mode := ""
var _dir := Vector3.ZERO
var _seen_duel := false
var _after := -1.0
var _start := Vector3.ZERO


func _init(owner_bots, owner_world, m: String) -> void:
	bots = owner_bots
	ow = owner_world
	mode = m


## The direction the gather bot's old movement takes this frame.
func dir(delta: float) -> Vector3:
	var j: RefCounted = ow.jam
	if ow.duel != null:
		return Vector3.ZERO
	if _seen_duel:
		if _after < 0.0:
			_after = 0.0
			_start = ow.hero_pos
			_dir = Vector3.ZERO
		_after += delta
		if _after > 4.0:
			var moved := Vector2(ow.hero_pos.x - _start.x, ow.hero_pos.z - _start.z).length()
			print("JAM done moved=%.1f hud=%s jam=%s screen=%s" % [moved, ow.hud.visible, "none" if ow.jam == null else str(ow.jam.get("state")), ow.hud.screen])
			ow.get_tree().quit()
			_after = -INF
			return Vector3.ZERO
		if _after > 1.5:
			if _dir == Vector3.ZERO:
				_dir = _free_dir()
			return _dir
		return Vector3.ZERO
	if j == null:
		return Vector3.ZERO
	var st := str(j.get("state"))
	if st == "perched" and j.get("fig") != null:
		var to: Vector3 = (j.get("fig") as Node3D).position - ow.hero_pos
		ow.cam_yaw = atan2(-to.x, -to.z)
		ow.hero_yaw = ow.cam_yaw
		_dir = Vector3.ZERO
	elif st == "air" and mode.begins_with("dodge"):
		if _dir == Vector3.ZERO:
			_dir = _free_dir()
		return _dir
	return Vector3.ZERO


## jamsheed.gd, as his duel starts.
func on_duel(d: Duel) -> void:
	_seen_duel = true
	if mode.ends_with("lose"):
		d._bot = "idle"
	else:
		d.e_hp = d.def.max_hp * 0.2


## A direction with 7 u of free ground ahead (the forest is thick), or any.
func _free_dir() -> Vector3:
	for k in 16:
		var a: float = ow.hero_yaw + PI * 0.5 + k * TAU / 16.0
		var d := Vector3(-sin(a), 0, -cos(a))
		var ok := true
		for s in range(1, 8):
			if ow.terrain._blocked(ow.hero_pos + d * float(s)):
				ok = false
				break
		if ok:
			return d
	return Vector3(1, 0, 0)
