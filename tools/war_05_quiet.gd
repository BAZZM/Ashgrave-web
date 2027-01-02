extends "res://scripts/war_online.gd"
func _alarm(_words: String, _more := "") -> void:
	pass
func _refresh_clan_land(_others: Array) -> void:
	pass
func _put(to: Vector3) -> void:
	ow.hero_pos = to
func _spot(cm: Vector2i) -> Vector3:
	return Vector3(cm.x*0.01,0,cm.y*0.01)
func _say(m: Dictionary) -> void:
	if m.k=="vault" and OS.get_cmdline_user_args()[-1]=="reserved":
		print("CUT05 reserved")
		for tick in 300:
			OS.delay_msec(50)
		return
	super(m)
