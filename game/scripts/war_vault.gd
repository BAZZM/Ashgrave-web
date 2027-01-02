extends RefCounted
## Single outstanding open-War receipt per profile. The bag and the intent
## share one save. Until receipt, a put is held and a take is not spendable.
var realm := ""
var member := ""
var sequence := -1
var warn := ""

static func pending() -> Dictionary:
	return Run.data.settings.get("war_transfer", {})


static func _durable() -> bool:
	if Run.no_save:
		return false
	Run.save()
	var raw: Variant
	if OS.has_feature("web"):
		raw = JavaScriptBridge.eval("localStorage.getItem('%s')" % Run._key(), true)
	elif FileAccess.file_exists(Run._path(Run.SAVE_PATH)):
		raw = FileAccess.get_file_as_string(Run._path(Run.SAVE_PATH))
	return raw is String and raw == JSON.stringify(Run.data)


func begin(item: String, n: int, inward: bool) -> Dictionary:
	warn = ""
	if sequence < 0 or realm == "" or member == "" or not pending().is_empty():
		warn = "Reconnect to your war and finish the last transfer first"
	elif n < 1 or n > 5000 or (inward and Run.mat(item) < n):
		warn = "Check the amount"
	else:
		var row := {"k": "vault", "realm": realm, "member": member, "seq": sequence + 1,
			"tx": Crypto.new().generate_random_bytes(16).hex_encode(),
			"do": "put" if inward else "take", "id": item, "n": n}
		if inward:
			Run.add_mat(item, -n)
		Run.data.settings["war_transfer"] = row
		if _durable():
			return row
		Run.data.settings.erase("war_transfer")
		if inward:
			Run.add_mat(item, n)
		warn = "Cannot save your transfer"
	return {}


func resume(hello: Dictionary) -> Dictionary:
	realm = hello.get("realm", "")
	member = hello.id
	sequence = -1
	warn = ""
	if not hello.has("receipt"):
		return {}
	var last: Dictionary = hello.receipt
	sequence = int(last.get("seq", 0))
	var row := pending()
	if row.is_empty():
		return {}
	if row.realm != realm or row.member != member:
		warn = "You have a transfer in another war"
	elif int(row.seq) == sequence + 1 and _durable():
		return row
	else:
		finish(last)
	return {}


func finish(receipt: Dictionary) -> void:
	var row := pending()
	if row.is_empty():
		return
	if row.realm != realm or row.member != member or not receipt.get("why") is String:
		warn = "Your transfer needs the original host"
		return
	for key in ["tx", "seq", "do", "n", "id"]:
		if row[key] != receipt.get(key):
			warn = "Waiting for the matching vault receipt"
			return
	var credit: bool = (row.do == "take") == (receipt.why == "")
	if credit:
		Run.add_mat(row.id, int(row.n))
	Run.data.settings.erase("war_transfer")
	if not _durable():
		if credit:
			Run.add_mat(row.id, -int(row.n))
		Run.data.settings["war_transfer"] = row
		warn = "Cannot save receipt. Reconnect when storage is available"
		return
	sequence = int(row.seq)
	warn = receipt.why
