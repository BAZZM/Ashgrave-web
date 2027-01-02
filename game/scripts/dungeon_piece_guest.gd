extends "res://scripts/dungeon_piece_dweller.gd"
## An uninvited guest (docs/DUNGEONS.md, "Uninvited guests"): somebody who has let themselves into a hall cleared before, stands
## off the way, and will fight the hero if asked. Nothing in the hall waits for it. It yields and is never killed. dungeon.gd
## `_return_rows` stands it in this visit's place. Data, the hall's `guest`:
##   label, figure, scale, cloth, trim   as a dweller's
##   kind, hp, dmg, name    its fighter, as a foe's of the hall; `name` is the short one, over its health
##   laws     the fight's only laws: `guest` (dungeon_guest_law.gd: {"rule", ...}) and any others of duel_laws.gd beside it
##   lines    what it says first; the last is the offer. `no` when the hero walks off; `lost` after it has won; `after` when beaten;
##            `again` instead of `lines` on a visit after that
##   reward   the first time it is beaten, as a dweller's; later a share (LATER) of the hall's first garlic
## The save's halls.guests counts the times. Prints HALL guest=<hall> state=<asked|refused|lost|won> times=<n>, and at=<room> as it is stood there.

const LATER := 0.12
## After its last words a press starts no fight for this long: the same key turned the page.
const PAUSE := 0.7

var _lock := 0.0


func setup(_dungeon, _data: Dictionary) -> void:
	var look := {"style": "duelist", "body": Color(str(data.get("cloth", "#5A5048"))), "accent": Color(str(data.get("trim", "#D9A441"))), "over": {"plume": false, "half_cape": false}, "scale": float(data.get("scale", 1.1))}
	_fig = FighterVisual.add_foe(dg, str(data.figure), look)
	_fig.position = position
	_fig.rotation.y = PI
	print("HALL guest=%s at=%s" % [dg.id, room])


func _times() -> int:
	var g: Variant = Run.halls().get("guests")
	return int(g.get(dg.id, 0)) if g is Dictionary else 0


## Nobody talks while the room's own foes stand.
func _busy() -> bool:
	return (dg.ents as Array).any(func(e): return e.type == "foe" and e.room == room)


func near_prompt() -> String:
	if _busy():
		return ""
	return "NEXT" if not _queue.is_empty() else "FIGHT" if _state == "asked" else "TALK"


func interact() -> void:
	if not _queue.is_empty():
		_next()
		return
	if _state == "asked":
		if _lock <= 0.0:
			_fight()
		return
	match _state:
		"won":
			_queue = [data.after[-1]]
		"refused":
			_queue = [data.lines[-1]]
		"lost":
			_queue = [data.lost]
		_:
			_queue = [data.again, data.lines[-1]] if _times() > 0 else (data.lines as Array).duplicate()
	_then = "asked" if _state != "won" else ""
	_fig.play(&"taunt")
	_next()


func _become(state: String) -> void:
	_state = state
	_lock = PAUSE
	if state == "asked":
		dg.ui.help(id, "FIGHT, or walk away. Nothing in the hall waits for this.")
	else:
		dg.ui.clear(id)
	print("HALL guest=%s state=%s times=%d" % [dg.id, state, _times()])
	store()


func tick(dt: float) -> void:
	super(dt)
	_lock -= dt
	if _state == "asked" and dg.hero_pos.distance_to(position) > HEAR:
		_queue = []
		dg.ui.lesson(str(data.no), "", str(data.label))
		_become("refused")


func _fight() -> void:
	dg.ui.clear(id)
	var e := {"id": id, "type": "foe", "room": room, "data": {"kind": data.kind, "rank": "elite", "hp": data.hp, "dmg": data.dmg, "name": data.name, "alone": true,
		"laws": data.laws}, "label": data.name, "height": 2.1, "pos": _fig.position, "node": _fig, "kind": "elite"}
	dg.ents.append(e)
	dg._start_duel(e)


func on_event(event_name: String, args: Dictionary) -> void:
	if event_name == "duel_lost" and args.foes == [id]:
		_become("lost")
	elif event_name == "foe_spared" and args.id == id:
		var e: Dictionary = dg.ents.filter(func(o): return o.id == id and o.type == "spared")[0]
		dg.ents.erase(e)
		position = e.pos
		ent.pos = e.pos
		var n := _times() + 1
		if not (Run.halls().get("guests") is Dictionary):
			Run.halls()["guests"] = {}
		Run.halls().guests[dg.id] = n
		_become("won")
		if n > 1:
			data = data.merged({"reward": {"gold": roundi(LATER * float(dg.hall.reward.gold))}}, true)
		print("HALL guest=%s gift=%s" % [dg.id, _pay()])
		_queue = (data.after as Array).duplicate()
		_then = ""
		_next()


func save_state() -> Variant:
	return {"state": _state}


func load_state(state: Variant) -> void:
	if state is Dictionary:
		_state = str(state.get("state", "new"))
		if _state == "asked":
			_state = "refused"
		print("HALL guest=%s state=%s from=save" % [dg.id, _state])


## A robot leaves it alone unless told (`--hall-guest=fight`, hall_guest_bot.gd).
func bot_hint() -> Dictionary:
	return {"do": "use"} if dg.bot != null and dg.bot.guest != null and dg.bot.guest.wants(self) else {}
