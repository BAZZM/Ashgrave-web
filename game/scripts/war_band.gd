extends "res://scripts/camp_sim.gd"

## A game-run clan's camp in the shared war (war_realm.gd): camp_sim.gd's guards on the realm's own tick. The realm has
## the walls, the robbing and the cannons of everyone, so only the guards' part of the camp is used here.


func _theirs() -> String:
	return clan.id


func _side() -> String:
	return clan.id


func _stranger(o: Dictionary) -> bool:
	return o.clan != clan.id and not o.get("away", false)


## The guards' part of a tick, before the realm steps the rules. Those downed come back one by one.
func think() -> void:
	_watch()
	for id: String in crew.keys():
		_think(id)
	_out = []


## A wall changed: the ring and the ways through it are read again.
func walls() -> void:
	_walls()
	_chart_ring()


func guards(n: int, now: int) -> void:
	for id: String in crew.keys():
		_drop_now(id)
	_muster(n, now)


func _drop_now(id: String) -> void:
	crew.erase(id)
	if sim.players.has(id):
		sim.players[id].clan = ""  # war_sim.gd's own clans know nothing of the realm's
		sim._run({"c": "leave", "p": id}, [])
