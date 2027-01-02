extends "res://scripts/lantern_table.gd"
## Sealed keeper adapter. The realm's one atomic save is the journal. Only
## its authenticated caller can ask to charge their own server balance.
const TIMEOUT := 90
var due := 0
var changed := false


func _commit(next: Dictionary) -> bool:
	next.revision = int(data.get("revision", 0)) + 1
	data = next
	return true


func _balance(ledger, id: String) -> int:
	return int(ledger.row(id).bag.get("garlic",0))


func panel(id: String, ledger, now: int) -> Dictionary:
	if data.is_empty() or id not in data.ids:
		return {}
	var v := snapshot(data.ids.find(id))
	v.available = _balance(ledger,id)
	v["expires"] = due
	v["server_time"] = now
	return v


func _reject(reason: String) -> Array:
	return [reason,{}]


func request(id: String, c: Dictionary, ledger, folk: Dictionary, now: int) -> Array:
	if not folk.get(id,{}).get("on",false):
		return _reject("Reconnect to the realm")
	var old := data
	var action: String = c.get("key","")
	if c.do == "open_house":
		if data.get("phase") in ["betting","playing"]:
			return _reject("The table is occupied")
		if action not in ["poker","roulette"] or not c.get("keys") is Array or c.keys.size() not in [1,2,3]:
			return _reject("Choose one to three friends")
		var ids := [id]
		for peer in c.keys:
			if peer in ids or not folk.get(peer,{}).get("on",false):
				return _reject("Choose distinct connected players")
			ids.append(peer)
		data = {"ids":ids,"phase":"idle","button":old.get("button",-1),"revision":old.get("revision",0)}
		if not start(action):
			data = old
			return _reject("Cannot open table")
		action = "ready"
	elif data.is_empty() or id not in data.ids or c.get("id") != data.round or c.get("i") != data.revision:
		return _reject("Refresh the table")
	elif data.phase == "settled" or now >= due:
		return _reject("That turn has ended")
	return _apply(id,action,c,ledger,now,old)


# One mutation per successful command. Ledger.ask applies the caller's change
# itself. Other players' credits and their history land in that same commit.
func _apply(id: String, action: String, c: Dictionary, ledger, now: int, old: Dictionary, automatic := false) -> Array:
	data = data.duplicate(true)
	var seat: int = data.ids.find(id)
	var before := []
	for peer in data.ids:
		before.append(_balance(ledger,peer))
	data.wallet = before.duplicate()
	var ok := false
	if action == "cancel":
		ok = cancel()
	else:
		var m := {"round":data.round,"revision":data.revision,"seq":int(data.serial[seat])+1,
			"action":action,"to":c.get("to",0),"bets":c.get("bets",[])}
		ok = command(bind(id),m)
	if not ok:
		data = old
		return _reject("Check your turn, stake and available garlic")
	for n in data.wallet:
		if n < 0 or n > ledger.MOST:
			data = old
			return _reject("No room for this payout")
	var delta := {}
	for i in data.ids.size():
		var peer: String = data.ids[i]
		var change := int(data.wallet[i])-int(before[i])
		if change == 0:
			continue
		if peer == id and not automatic:
			delta["garlic"] = change
		else:
			ledger.give(peer,{"garlic":change})
		ledger.record([peer],"house",now,{"round":data.round,"goods":{"garlic":change},"phase":data.phase})
	# An inactive wallet copy must never become a second source of funds.
	data.erase("wallet")
	due = 0 if data.phase == "settled" else now+TIMEOUT
	changed = true
	ledger.dirty = true
	return ["",delta]


func expire(ledger, now: int) -> void:
	if data.is_empty() or due == 0 or now < due:
		return
	if data.phase == "betting":
		_apply(data.ids[0],"cancel",{},ledger,now,data,true)
	elif data.phase == "playing":
		var game = _hand(data)
		if game != null and game.actor >= 0:
			_apply(data.ids[game.actor],"fold",{},ledger,now,data,true)


func kept() -> Dictionary:
	if data.is_empty():
		return {}
	var out := data.duplicate(true)
	# JSON otherwise rounds the high bits of the shuffle seed.
	out.seed = str(data.seed)
	out.erase("wallet")
	return out


func restore(saved: Dictionary, ledger, now: int) -> bool:
	if not saved.get("ids") is Array or saved.ids.size() not in [2,3,4] or saved.get("kind") not in ["poker","roulette"]:
		return false
	if not saved.get("seed") is String or not saved.seed.is_valid_int() or int(saved.seed) < 1:
		return false
	if saved.get("phase") not in ["betting","playing","settled"] or not saved.get("round") is String:
		return false
	for k in ["holds","paid","serial","slips"]:
		if not saved.get(k) is Array or saved[k].size()!=saved.ids.size():
			return false
	for i in saved.ids.size():
		if saved.ids.find(saved.ids[i])!=i or not ledger.book.has(saved.ids[i]):
			return false
		if not _whole(saved.holds[i],0,64000) or not _whole(saved.paid[i],0,2304000) or not _whole(saved.serial[i],0,512):
			return false
		if not saved.slips[i] is Array or saved.slips[i].size()>64:
			return false
	if not saved.get("moves") is Array or saved.moves.size()>512 or not _whole(saved.get("revision"),1,1000000000):
		return false
	if not _whole(saved.get("button"),-1,3) or not _whole(saved.get("pocket"),-1,36):
		return false
	data = saved.duplicate(true)
	for k in ["seed","revision","button","pocket"]:
		data[k] = int(data[k])
	for k in ["holds","serial","paid"]:
		data[k] = data[k].map(func(n): return int(n))
	for move in data.moves:
		if not move is Array or move.size()!=3 or not _whole(move[0],0,data.ids.size()-1) or not move[1] is String or not _whole(move[2],0,BUY):
			return false
		move[0] = int(move[0])
		move[2] = int(move[2])
	if data.kind=="poker" and data.phase=="playing":
		var game = _hand(data)
		if game==null or game.actor<0 or data.holds.count(BUY)!=data.ids.size():
			return false
	due = 0 if data.phase=="settled" else now+TIMEOUT
	return true
