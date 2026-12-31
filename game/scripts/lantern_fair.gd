extends RefCounted
## What the Lantern House promises, seals and checks. No state, no nodes. What it does and does not prove is in docs/p09/lantern.md.
##   A promise: the dealer makes up a secret, sends its fingerprint, and only then hears the other seat's number. Deck, villagers
##   and pocket all follow from the two together, so neither can choose them. The secret is shown at the end and checked.
##   A seal: the invitation's code has a part that never goes over the relay. It is the key: without it a message can be
##   neither read nor written. Whoever has the code has the key.

const LETTERS := "abcdefghjkmnpqrstuvwxyz23456789"
const SECRET := 10  # letters of the code that stay off the relay, about 49 bits


static func bytes(n: int) -> PackedByteArray:
	var c: Crypto = Crypto.new()
	var out := c.generate_random_bytes(n)
	if out.size() != n:  # a build without the crypto module
		out = PackedByteArray()
		while out.size() < n:
			out.append(randi() & 255)
	return out


static func word(n := 16) -> String:
	return bytes(n).hex_encode()


static func letters() -> String:
	var out := ""
	while out.length() < SECRET:
		for b in bytes(SECRET):
			if b < 248 and out.length() < SECRET:
				out += LETTERS[b % 31]
	return out


static func promise(secret: String) -> String:
	return ("lantern promise " + secret).sha256_text()


static func is_hex(v: Variant, size: int) -> bool:
	return v is String and v.length() == size and v.is_valid_hex_number()


## The number the whole hand follows from (the deck and the villagers' choices, holdem.gd `new`). Never 0.
static func dice(secret: String, answer: String) -> int:
	return ("lantern dice %s %s" % [secret, answer]).sha256_text().left(15).hex_to_int() + 1


static func pocket(secret: String, answer: String) -> int:
	return dice(secret, answer) % 37


# ---- the seal: a stream from SHA-256 in counter mode, and a keyed SHA-256 over what was written

static func key(code: String) -> String:
	return ("lantern key " + code).sha256_text()


## What a message is addressed by, in the open: it says nothing of the code's secret part that a listener could use before the round is over.
static func tag(k: String) -> String:
	return ("lantern tag " + k).sha256_text().left(16)


static func _mac(k: String, text: String) -> String:
	return (k + ("lantern mac " + k + text).sha256_text()).sha256_text().left(32)


static func _stream(k: String, x: String, data: PackedByteArray) -> PackedByteArray:
	var out := data.duplicate()
	var at := 0
	var n := 0
	while at < out.size():
		var pad := ("lantern ink %s %s %d" % [k, x, n]).sha256_buffer()
		for b in pad:
			if at == out.size():
				break
			out[at] ^= b
			at += 1
		n += 1
	return out


static func seal(k: String, body: Dictionary) -> Dictionary:
	var x := word(8)
	var ink := Marshalls.raw_to_base64(_stream(k, x, JSON.stringify(body).to_utf8_buffer()))
	return {"k": "house09", "t": tag(k), "x": x, "b": ink, "m": _mac(k, x + ink)}


## What was sealed, or nothing at all when it was not sealed with this key.
static func unseal(k: String, p: Dictionary) -> Dictionary:
	if not (p.get("x") is String and p.get("b") is String and p.get("m") is String) or p.x.length() != 16 or p.b.length() > 24000:
		return {}
	if _mac(k, p.x + p.b) != p.m:
		return {}
	var said: Variant = JSON.parse_string(_stream(k, p.x, Marshalls.base64_to_raw(p.b)).get_string_from_utf8())
	return said if said is Dictionary else {}


# ---- the check of a finished hand

## Plays a hand again from what the host shows at the end. `row` is what this seat wrote down when it sat (promise, answer,
## stake). {ok, why, stacks, fair}: `fair` is whether the villagers chose as the game's own villagers would have.
static func check_hand(row: Dictionary, shown: Dictionary, blind: int) -> Dictionary:
	if not is_hex(shown.get("secret"), 32) or promise(shown.secret) != row.get("promise", ""):
		return {"ok": false, "why": "The host's cards are not the ones promised."}
	if not shown.get("moves") is Array or shown.moves.size() > 200:
		return {"ok": false, "why": "The host's account of the hand cannot be read."}
	var start := {"stacks": [row.stake, row.stake, row.stake, row.stake], "dealer": -1, "bb": -1}
	var n := dice(shown.secret, row.answer)
	var rules: GDScript = load("res://scripts/holdem.gd")
	var g: Variant = rules.call(&"replay", n, start, blind, shown.moves)
	if g == null or g.street != 4:
		return {"ok": false, "why": "The host's account of the hand breaks the rules."}
	return {"ok": true, "why": "", "stacks": g.stacks, "game": g, "fair": bool(rules.call(&"villagers_true", n, start, blind, shown.moves))}
