extends RefCounted
## The check of Neil the Seal's places and his clock (tools/check.js scenario `neil`): `--neil-bot`, loaded by neil.gd only
## with the argument, beside boss_bot.gd, which fights him. First it asks 144 slots (two days) where they have him. Once he
## has been beaten it lets the same slot run on, to see that he stays away, then turns the clock to the next slot and goes
## there, to see him lie down somewhere else. Prints "NEILBOT ..." lines and, last, "NEILBOT end".

const SLOTS := 144

var neil: RefCounted
var _state := "ask"
var _t := 0
var _was := Vector2.ZERO


func _init(owner_neil: RefCounted) -> void:
	neil = owner_neil
	neil.clock = 1000  # so that the real clock cannot turn in the middle of the check


## Once a second of the land's own time, from neil.gd.
func tick() -> void:
	_t += 1
	match _state:
		"ask":
			_survey()
			_state = "fight"
		"fight":
			if neil._beaten():
				_was = neil.at
				_state = "away"
				_t = 0
		"away":
			if _t >= 6:
				print("NEILBOT away standing=%d" % _standing())
				neil.ask = "slot"
				neil.clock += 1
				_state = "next"
				_t = 0
		"next":
			if _t < 2:
				return
			if not neil._down:
				# The land is built round the hero, so he has to be near the new spot before Neil can lie down on it.
				_go(neil.at + Vector2(0.0, 12.0))
				if _t > 40:
					print("NEILBOT next never lay down")
					_end()
			elif _standing() > 0 or _t > 50:
				print("NEILBOT next standing=%d moved=%.0f" % [_standing(), _was.distance_to(neil.at)])
				_end()


func _end() -> void:
	_state = "over"
	print("NEILBOT end")


func _standing() -> int:
	return neil.ow.duels.qfoes.ents.filter(func(e: Dictionary) -> bool: return e.quest == neil.ID and is_instance_valid(e.node)).size()


func _go(p: Vector2) -> void:
	var ow: Overworld = neil.ow
	var v := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	ow.hero_pos = v
	ow.hero.position = v
	ow._last_safe = v
	ow.mover.reset_motion()
	ow.terrain._update_chunks(true)


func _survey() -> void:
	var t0 := Time.get_ticks_msec()
	var bad := 0
	var same := 0
	var places := {}
	var last := Vector2.INF
	for i in SLOTS:
		var p: Vector2 = neil.spot(1000 + i)
		bad += int(not neil.fits(p) or p != neil.spot(1000 + i))
		same += int(p.distance_to(last) < 20.0)
		last = p
		var b := Land.biome(p.x, p.y)
		places[b] = int(places.get(b, 0)) + 1
	print("NEILBOT survey slots=%d bad=%d same=%d regions=%d ms=%d %s" % [SLOTS, bad, same, places.size(), Time.get_ticks_msec() - t0, JSON.stringify(places).replace(" ", "")])
