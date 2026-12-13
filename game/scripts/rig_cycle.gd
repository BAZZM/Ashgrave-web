extends Node
## Debug only (--rigcycle=N, tools/check.js `rig-cycle`): enters and leaves the land and the tower N times each and prints the
## counts a leak would move after each arrival (at Full, at Safe, and in the classic look, which must not load the rig).

const RigCheck := preload("res://scripts/rig_check.gd")
static var n := 0
var total := 3
var _settled := true


func _ready() -> void:
	Run.no_save = true
	get_tree().create_timer(4.0).timeout.connect(_step)


## The default figures (mj_figure.gd) stream in and dress over some frames: the counts are taken once they have all
## settled (and a moment more), or a visit would be compared with one that was caught half dressed.
var _waited := 0.0
func _step() -> void:
	if ResourceLoader.has_cached("res://scripts/mj_figure.gd") and _waited < 40.0 \
			and bool((load("res://scripts/mj_figure.gd") as GDScript).call(&"busy")):
		_waited += 0.5
		_settled = false
		get_tree().create_timer(0.5).timeout.connect(_step)
		return
	if not _settled:
		_settled = true
		get_tree().create_timer(1.0).timeout.connect(_step)
		return
	var land := get_parent() is Overworld
	var s := RigCheck.snap()
	n += 1
	print("RIGCYCLE %d %s hero=%s rig_loaded=%s objects=%d resources=%d nodes=%d orphans=%d tex=%d vid=%d draws=%d" % [n, "land" if land else "tower",
		"primitive" if (get_parent().get("hero") is PlaceholderVisual) else "rig", FighterVisual._rig_script != null, s.obj, s.res, s.nodes, s.orph, s.tex, s.vid, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	if n >= total * 2:
		print("RIGCYCLE done")
		get_tree().quit()
		return
	Run.data.in_tower = land
	get_tree().change_scene_to_file("res://scenes/world.tscn" if land else "res://scenes/overworld.tscn")
