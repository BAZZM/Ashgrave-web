extends "res://realm_trial.gd"

## Pack next to tools/realm_trial.gd. Only this trial's _initialize runs.
func _initialize() -> void:
	r = _make()
	_ok("seal", r.seal_off())
	r.enter("a", "A", "", "", [])
	r.enter("b", "B", "", "", [])
	r.folk.a.x = -15000
	r.folk.a.z = 13000
	var found := {"do": "found", "name": "Herons", "mask": "crow", "cord": "vermilion", "square": [-8, 6], "gate": 1, "vault_at": [-153, 133]}
	_ok("numbered founding", r.deal("a", 1, found).ok)
	var cid: String = r.folk.a.clan
	_ok("no unnumbered deposits", r.order("a", {"do": "put", "id": "oak_log", "n": 9}) != "" and Clan.stored(r.clans[cid]) == 0)
	var trade := {"do": "trade", "trade": "woodcutter"}
	var denied: Dictionary = r.deal("a", 2, trade)
	_ok("no self-awarded discount", not denied.ok and denied.bag.is_empty())
	var put := {"do": "put", "id": "copper_ore", "n": 2}
	var paid: Dictionary = r.deal("a", 3, put)
	_ok("deposit debited", paid.ok and paid.bag == {"copper_ore": -2})
	_ok("join without vault access", r.deal("b", 1, {"do": "join", "code": r.clans[cid].code}).ok and not r.clans[cid].members.b.take)
	r.sim.tick = 500
	var build := {"do": "build", "p": ["wall", -39, 31, 0], "goods": {"oak_log": 1000}, "cost": {}}
	var receipt: Dictionary = r.deal("b", 2, build)
	_ok("server charges its wall price", receipt.ok and receipt.bag == {"oak_log": -3})
	receipt.bag.clear()
	r.ledger.recall("b", 2).bag.clear()
	r.settle_bands()
	var band: String = r._bands.keys()[0]
	r._raid_at[band] = now + 42
	r._pile(0, 4000, {"oak_log": 5})
	r.sim.tick += 4
	var saved: Dictionary = JSON.parse_string(JSON.stringify(r.to_dict()))
	var expired := _make()
	_ok("reload for expiry", expired.from_dict(saved.duplicate(true)))
	expired.enter("b", "B", "", "", [])
	expired.sim.tick = Realm.O.undo - 4
	_ok("downtime grants no extra undo time", not expired.deal("b", 3, {"do": "down", "p": build.p}).ok and expired.ledger.row("b").bag.oak_log == 57)
	now += 12
	r = _make()
	_ok("reload", r.from_dict(saved))
	r.settle_bands()
	_ok("same deadline despite downtime", r._raid_at[band] == now + 30)
	r.clock = now + 29
	r._raids()
	_ok("raid not early", r._raid_at[band] == now + 30)
	r.clock += 1
	r._raids()
	_ok("raid checks empty targets at deadline", r._raid_at[band] == now + 60)
	r.enter("a", "A", "", "", [])
	_ok("trade refusal replays", r.deal("a", 2, trade) == denied and not Clan.has_trade(r.clans[cid], "woodcutter"))
	_ok("deposit replays once", r.deal("a", 3, put) == paid and r.ledger.row("a").bag.copper_ore == 10 and r.clans[cid].vault.items.copper_ore == 2)
	r.enter("b", "B", "", "", [])
	_ok("replay original receipt", r.deal("b", 2, build).bag == {"oak_log": -3} and r.ledger.row("b").bag.oak_log == 57 and r.clans[cid].built.size() == 1)
	var down := {"do": "down", "p": build.p}
	_ok("builder can undo once", r.deal("b", 3, down).ok and r.deal("b", 3, down).ok and r.ledger.row("b").bag.oak_log == 60 and r.clans[cid].built.is_empty())
	r.sim.tick = 5
	r._goods_tick()
	_ok("pickup still locked", r.piles.size() == 1 and r.folk.b.carry.is_empty())
	r.sim.tick += 1
	r._goods_tick()
	_ok("pickup in town exactly once", r.piles.is_empty() and r.ledger.row("b").bag.oak_log == 65)
	var cargo: Array = r.ledger.impacts("b")
	_ok("pickup and delivery receipts", cargo.size() == 2 and cargo[0].event == "o_got" and cargo[1].event == "o_home" and cargo[1].to == "bag" and cargo[1].goods == {"oak_log": 5})
	_again_sealed()
	r.enter("b", "B", "", "", [])
	r._goods_tick()
	_ok("no second delivery", r.piles.is_empty() and r.ledger.row("b").bag.oak_log == 65)
	_ok("no duplicate receipts", r.ledger.impacts("b") == cargo and r.ledger.impacts("a").is_empty())
	r.leave("b")
	r.enter("d", "D", "", "", [])
	r.enter("c", "C", "", "", [])
	r._pile(0, 4000, {"oak_log": 2})
	r.sim.tick += 10
	r._goods_tick()
	_ok("pickup tie uses stable identity order", r.ledger.row("c").bag.oak_log == 62 and r.ledger.row("d").bag.oak_log == 60)
	saved.ledger.erase("b")
	_ok("no reissue from incomplete save", not _make().from_dict(saved))
	_raid_history(found)
	_exchange()
	_cut(found)
	print("sealed restart failures ", bad)
	quit(1 if bad else 0)


func _raid_history(found: Dictionary) -> void:
	r = _make()
	r.seal_off()
	r.raid_in = 5
	r.settle_bands()
	r.enter("a", "A", "", "", [])
	_ok("reach camp", _walk("a", _mid(found.square)))
	_ok("fund camp with issued logs", r.deal("a", 1, found).ok and r.deal("a", 2, {"do": "put", "id": "oak_log", "n": 60}).ok)
	var cid: String = r.folk.a.clan
	r.sim.players.a.hp = 100000
	for i in 4400:
		r.sim.players.a.prot = r.sim.tick + 10
		_step()
		if not r.clans.has(cid) and r._parties.is_empty():
			break
	var entries: Array = r.ledger.impacts("a")
	_ok("wall impact", entries.any(func(e): return e.event == "o_wall" and e.down))
	_ok("banner fell", entries.any(func(e): return e.event == "o_fallen"))
	var reports := entries.filter(func(e): return e.event == "o_raid")
	_ok("one raid report of actual losses", reports.size() == 1 and reports[0].goods == {"oak_log": 60}, entries)
	_ok("no locations", entries.all(func(e): return not e.has("x") and not e.has("z") and not e.has("key") and not e.has("from")))
	_again_sealed()
	_ok("replay after clan loss", r.ledger.impacts("a") == entries and r.ledger.impacts("nobody").is_empty())
	r.ledger.impacts("a").clear()
	_ok("reading receipts is inert", not r.ledger.dirty and r.ledger.impacts("a") == entries and not r.ledger.row("a").bag.has("oak_log"))
	var last := entries.size()
	for i in 70:
		r.ledger.record(["a"], "o_seized", now)
	_again_sealed()
	_ok("bounded monotonic history", r.ledger.impacts("a").size() == 64 and r.ledger.impacts("a", last + 69).size() == 1 and r.ledger.impacts("a").back().n == last + 70)


func _exchange() -> void:
	r = _make()
	r.seal_off()
	for id in ["a", "b", "c"]:
		r.enter(id, id, "", "", [])
	var offer := {"do": "offer_exchange", "who": "b", "id": "oak_log", "n": 5, "key": "copper_ore", "to": 3}
	var accept := offer.merged({"do": "accept_exchange", "who": "a", "i": 4}, true)
	_ok("no self exchange", not r.deal("a", 1, offer.merged({"who": "a"}, true)).ok)
	_ok("no negative price", not r.deal("a", 2, offer.merged({"to": -1}, true)).ok)
	_ok("no invented goods", not r.deal("a", 3, offer.merged({"id": "fantasy"}, true)).ok)
	_ok("offer only", r.deal("a", 4, offer).ok and r.ledger.row("a").bag == r.ledger.SUPPLIES)
	_ok("only named taker", not r.deal("c", 1, accept).ok)
	_ok("exact terms required", not r.deal("b", 1, accept.merged({"n": 7}, true)).ok)
	var cancel := {"do": "cancel_exchange", "i": 4}
	_ok("cancel and replay", r.deal("a", 5, cancel).ok and r.deal("a", 4, offer).ok and not r.deal("b", 2, accept).ok)
	var first: Dictionary = r.deal("a", 6, offer)
	_ok("old acceptance cannot match a new offer", first.ok and not r.deal("b", 3, accept).ok)
	_ok("rejections settled nothing", r.ledger.row("a").bag == r.ledger.SUPPLIES and r.ledger.row("b").bag == r.ledger.SUPPLIES and r.ledger.impacts("a").is_empty())
	accept.i = 6
	var paid: Dictionary = r.deal("b", 4, accept)
	_ok("single settlement", paid.ok and paid.bag == {"oak_log": 5, "copper_ore": -3} and r.deal("b", 4, accept) == paid and not r.deal("b", 5, accept).ok)
	var a: Array = r.ledger.impacts("a")
	var b: Array = r.ledger.impacts("b")
	_ok("paired signed receipts", a.size() == 1 and b.size() == 1 and a[0].pair == b[0].pair and a[0].order == 6 and b[0].order == 4 and a[0].goods == {"oak_log": -5, "copper_ore": 3} and b[0].goods == paid.bag)
	_again_sealed()
	for id in ["a", "b"]:
		r.enter(id, id, "", "", [])
	_ok("both numbered receipts replay after restart", r.deal("a", 6, offer) == first and r.deal("b", 4, accept) == paid)
	_ok("pair persists once", r.ledger.impacts("a") == a and r.ledger.impacts("b") == b and r.ledger.impacts("c").is_empty())
	_ok("new live offer", r.deal("a", 7, offer).ok)
	r.leave("b")
	r.enter("b", "b", "", "", [])
	accept.i = 7
	_ok("disconnect clears offer", not r.deal("b", 6, accept).ok)
	_ok("new offer before restart", r.deal("a", 8, offer).ok)
	_again_sealed()
	for id in ["a", "b"]:
		r.enter(id, id, "", "", [])
	accept.i = 8
	_ok("restart and replay cannot revive the offer", r.deal("a", 8, offer).ok and not r.deal("b", 7, accept).ok)
	_ok("insufficient payment refused", r.deal("a", 9, offer.merged({"to": 10}, true)).ok and not r.deal("b", 8, accept.merged({"i": 9, "to": 10}, true)).ok)
	_ok("declined only by whom it was made to, at its number", not r.deal("c", 2, {"do": "decline_exchange", "who": "a", "i": 9}).ok and not r.deal("b", 9, {"do": "decline_exchange", "who": "a", "i": 8}).ok
		and not r.deal("a", 10, {"do": "decline_exchange", "who": "a", "i": 9}).ok and r.ledger.offers_for("b").size() == 1)
	var no := {"do": "decline_exchange", "who": "a", "i": 9}
	_ok("declined once, and nothing moves", r.deal("b", 10, no).ok and r.deal("b", 10, no).ok and not r.deal("b", 11, no).ok and r.ledger.offers_for("a").is_empty() and not r.deal("a", 11, {"do": "cancel_exchange", "i": 9}).ok)
	_ok("balances conserved", r.ledger.row("a").bag == r.ledger.SUPPLIES.merged({"oak_log": 55, "copper_ore": 15}, true) and r.ledger.row("b").bag == r.ledger.SUPPLIES.merged({"oak_log": 65, "copper_ore": 9}, true) and r.ledger.row("c").bag == r.ledger.SUPPLIES)


## Who was carrying when the realm stopped: inside another clan's walls it stays there, outside it is theirs if they are back in time.
func _cut(found: Dictionary) -> void:
	r = _make()
	r.seal_off()
	for id in ["a", "b"]:
		r.enter(id, id, "", "", [])
	_ok("to raid: a camp", _walk("a", _mid(found.square)) and r.deal("a", 1, found).ok)
	var mid := _mid(found.square)
	var all := func() -> int:
		var n: int = r.ledger.row("a").bag.oak_log + r.ledger.row("b").bag.oak_log + Clan.stored(r.clans[r.folk.a.clan])
		for id: String in r.folk:
			n += int(r.folk[id].carry.get("oak_log", 0))
		for pl: Dictionary in r.piles:
			n += int(pl.goods.oak_log)
		return n
	r.ledger.give("b", {"oak_log": -12})
	r.folk.b.carry = {"oak_log": 12}
	r.folk.b.x = mid.x - 300
	r.folk.b.z = mid.y
	_again_sealed()
	r.enter("b", "b", "", "", [])
	_ok("not carried out through the walls by a stop", r.folk.b.carry.is_empty() and r.piles.size() == 1 and r.piles[0].x == mid.x - 300 and r.piles[0].goods == {"oak_log": 12} and not Rect2i(mid - Vector2i(1000, 1000), Vector2i(2000, 2000)).has_point(Vector2i(r.folk.b.x, r.folk.b.z)) and all.call() == 120)
	r.piles.clear()
	r.folk.b.carry = {"oak_log": 12}
	r.folk.b.x = mid.x + 6000
	_again_sealed()
	r.enter("b", "b", "", "", [])
	_step(200)
	_ok("outside them they still have it", r.folk.b.carry == {"oak_log": 12} and r.piles.is_empty())
	_again_sealed()
	_step(149)
	_ok("who is not back yet has a while", r.folk.b.carry == {"oak_log": 12})
	_step(3)
	_ok("and then it lies where they stood", r.folk.b.carry.is_empty() and r.piles.size() == 1 and r.piles[0].x == mid.x + 6000 and all.call() == 120, [r.folk.b.carry, r.piles])
