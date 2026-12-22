extends RefCounted

## The rules of a clan, its land and its vault, apart from the game that draws them: plain data in, a command, plain data
## changed. Nothing here reads the save, the hero or a node, so a server could hold the same dictionary and run the same
## commands one day. Today it is one player's own clan, in the save as Run.data.clan ({} = none).
## The drawing is overworld_clan.gd and world_hud_clan.gd. Plan: docs/DECISIONS.md, 22 Dec ("Claim first, then build").
##
## State: {"v": 1, "id", "name", "mask", "cord", "founded", "safe_until", "stage", "claims": [[x, z], ...] (20 m squares),
## "gate" (which side: 0 north, 1 east, 2 south, 3 west), "vault": {"at": [x, z], "items": {id: n}},
## "members": {player id: {"name", "rank", "take"}}, "log": [[time, player id, "put" or "take", id, n], ...]}. Times are unix seconds.

const SQUARE := 20.0  # metres; five of the building grid's cells
const CELLS := 5
const MASKS := ["fox", "helm", "reed", "crow"]
const CORDS := {"vermilion": Color("#D23A2A"), "indigo": Color("#4A5CA8"), "pine": Color("#4F8A5B"), "brass": Color("#D9A441"), "paper": Color("#EFE7D2")}
const STAGES := ["Camp", "Timber fort", "Stone fort", "Keep"]
const NAME_MAX := 18
const SAFE := 3 * 86400
const LOG_MAX := 40
## How much the camp's small vault holds, all kinds together.
const ROOM := [200, 600, 1500, 4000]


static func square_at(x: float, z: float) -> Array:
	return [floori(x / SQUARE), floori(z / SQUARE)]


static func holds(s: Dictionary, x: float, z: float, margin := 0.0) -> bool:
	for q in s.get("claims", []):
		if x > q[0] * SQUARE - margin and x < (q[0] + 1) * SQUARE + margin and z > q[1] * SQUARE - margin and z < (q[1] + 1) * SQUARE + margin:
			return true
	return false


## A name as it is kept: one line of plain letters, figures and a little punctuation.
static func tidy(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == " " and (out == "" or out.ends_with(" ")):
			continue
		if c == " " or c == "'" or c == "-" or (c >= "0" and c <= "9") or (c.to_lower() >= "a" and c.to_lower() <= "z"):
			out += c
	return out.left(NAME_MAX).strip_edges()


## Do command c to state s at time t. Returns "" or why not; s is changed only when it returns "".
##   {"do": "found", "by", "by_name", "name", "mask", "cord", "square": [x, z], "gate", "vault_at": [x, z]}   s must be {}
##   {"do": "put" | "take", "by", "id", "n"}   the caller moves the same amount out of or into the player's own bag
##   {"do": "leave", "by"}   gives the land up; the caller returns what the vault held
static func act(s: Dictionary, c: Dictionary, t: int) -> String:
	if c.get("do", "") == "found":
		return _found(s, c, t)
	if s.is_empty():
		return "You have no clan yet"
	var who: Dictionary = s.members.get(c.get("by", ""), {})
	if who.is_empty():
		return "You are not of this clan"
	match c.get("do", ""):
		"put":
			var n := int(c.get("n", 0))
			if n < 1:
				return "Nothing to put in"
			if stored(s) + n > room(s):
				return "The vault is full: it holds %d" % room(s)
			s.vault.items[c.id] = int(s.vault.items.get(c.id, 0)) + n
			_note(s, [t, c.by, "put", c.id, n])
			return ""
		"take":
			var n := int(c.get("n", 0))
			if not who.take:
				return "The leader has not given you leave to take"
			if n < 1 or int(s.vault.items.get(c.id, 0)) < n:
				return "The vault does not hold that much"
			s.vault.items[c.id] = int(s.vault.items[c.id]) - n
			if int(s.vault.items[c.id]) == 0:
				s.vault.items.erase(c.id)
			_note(s, [t, c.by, "take", c.id, n])
			return ""
		"leave":
			if who.rank != "leader":
				return "Only the leader can give up the land"
			s.clear()
			return ""
	return "Unknown command"


static func _found(s: Dictionary, c: Dictionary, t: int) -> String:
	if not s.is_empty():
		return "You have a clan already"
	var name := tidy(String(c.get("name", "")))
	if name.length() < 3:
		return "A clan's name needs three letters or more"
	if not c.get("mask", "") in MASKS or not CORDS.has(c.get("cord", "")):
		return "Pick a mask and a cord"
	if String(c.get("by", "")) == "":
		return "A clan needs a leader"
	s.merge({"v": 1, "id": "%s-%d" % [c.by, t], "name": name, "mask": c.mask, "cord": c.cord, "founded": t, "safe_until": t + SAFE, "stage": 0,
		"claims": [[int(c.square[0]), int(c.square[1])]], "gate": int(c.gate), "vault": {"at": [int(c.vault_at[0]), int(c.vault_at[1])], "items": {}},
		"members": {c.by: {"name": String(c.get("by_name", "")), "rank": "leader", "take": true}}, "log": []}, true)
	return ""


static func _note(s: Dictionary, line: Array) -> void:
	s.log.append(line)
	if s.log.size() > LOG_MAX:
		s.log = s.log.slice(-LOG_MAX)


static func stored(s: Dictionary) -> int:
	var n := 0
	for id in s.vault.items:
		n += int(s.vault.items[id])
	return n


static func room(s: Dictionary) -> int:
	return ROOM[clampi(int(s.stage), 0, ROOM.size() - 1)]


## A saved state made whole again: JSON turns whole numbers into floats. {} when it is not a clan this build can read.
static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw as Dictionary).has_all(["v", "name", "mask", "cord", "claims", "vault", "members", "log"]):
		return {}
	var s: Dictionary = (raw as Dictionary).duplicate(true)
	if not s.claims is Array or not s.vault is Dictionary or not s.members is Dictionary or not s.log is Array or not s.vault.get("items") is Dictionary \
			or not s.vault.get("at") is Array or s.claims.is_empty():
		return {}
	for k in ["v", "founded", "safe_until", "stage", "gate"]:
		s[k] = int(s.get(k, 0))
	s.claims = s.claims.map(func(q): return [int(q[0]), int(q[1])])
	s.vault.at = [int(s.vault.at[0]), int(s.vault.at[1])]
	for id in s.vault.items:
		s.vault.items[id] = int(s.vault.items[id])
	s.log = s.log.map(func(l): return [int(l[0]), l[1], l[2], l[3], int(l[4])])
	if not s.mask in MASKS:
		s.mask = MASKS[0]
	if not CORDS.has(s.cord):
		s.cord = CORDS.keys()[0]
	return s


## The camp that stands on the claim, as pieces of the building grid (overworld_build.gd): a fence round the square with a
## gate in the middle of one side, the clan's standard and its vault. Worked out from the state, so nothing of it is saved.
static func camp(s: Dictionary) -> Array:
	var x0: int = s.claims[0][0] * CELLS
	var z0: int = s.claims[0][1] * CELLS
	var out: Array = []
	for i in CELLS:
		for side in 4:
			var id := "campgate" if i == 2 and side == int(s.gate) else "pale"
			out.append([[id, x0 + i, z0, 0], [id, x0 + CELLS, z0 + i, 1], [id, x0 + i, z0 + CELLS, 0], [id, x0, z0 + i, 1]][side])
	var mid := [int((s.claims[0][0] + 0.5) * SQUARE), int((s.claims[0][1] + 0.5) * SQUARE)]
	out.append(["standard", mid[0], mid[1], int(s.gate)])
	out.append(["vault", s.vault.at[0], s.vault.at[1], int(s.gate)])
	return out
