extends RefCounted
## Per-region loading (docs/PERF_BUDGET.md, "Per-region loading"): what a region of the land (a biome, as Land.biome
## names it, or "land" for what every biome shares) needs is held here, by the users that need it, and let go when the
## last of them goes. A user is a chunk of the land ("chunk:x,z", built and freed around the hero, 5x5), the land itself
## ("scene:land") or anything else that names itself; it belongs to one region.
##
##   var t := Regions.texture(user, region, "res://assets/art/ruins/backdrop.png")   # loaded once, kept while held
##   var m := Regions.mesh(user, region, "ruins_arch", func(): return <make it>)        # made once, kept while held
##   var mat := Regions.material(user, region, "ruins_arch", func(): return <make it>)
##   Regions.release(user)                                                             # the user is gone
##
## An asset is kept while at least one user holds it and forgotten with its last user; Godot frees it once nothing else
## refers to it (a node that still draws it keeps it until the node goes). When a region loses its last user the
## sweepers run two frames later (after the freed nodes are gone); with no land left they drop the land's textures
## (TexKit). Static, like the other kits: preload it as `Regions`.

const TexKit := preload("res://scripts/tex_kit.gd")

## key -> {"res": Resource, "users": {user: true}}
static var _assets := {}
## user -> {"region": String, "keys": {key: true}, "on_release": Callable}
static var _users := {}
## region -> users in it
static var _count := {}
static var _sweepers: Array[Callable] = []
static var _sweep_in := -1
## Assets loaded or made (for the round-trip check: it must not grow on a return).
static var made := 0


## `user` now belongs to `region` (a chunk does this when it starts building). `on_release` runs when it is released.
static func hold(user: String, region: String, on_release := Callable()) -> void:
	if _users.has(user):
		return
	_users[user] = {"region": region, "keys": {}, "on_release": on_release}
	_count[region] = int(_count.get(region, 0)) + 1


## The texture at `path` (a res:// path), held for `user` in `region`. Null when the file is missing.
static func texture(user: String, region: String, path: String) -> Texture2D:
	return _get(user, region, "tex|" + path, func(): return load(path) if ResourceLoader.exists(path) else null) as Texture2D


## The mesh named `key`, made by `make` the first time, held for `user` in `region`.
static func mesh(user: String, region: String, key: String, make: Callable) -> Mesh:
	return _get(user, region, "mesh|" + key, make) as Mesh


## The material named `key`, made by `make` the first time, held for `user` in `region`. Make it through Mats as usual.
static func material(user: String, region: String, key: String, make: Callable) -> Material:
	return _get(user, region, "mat|" + key, make) as Material


static func _get(user: String, region: String, key: String, make: Callable) -> Resource:
	hold(user, region)
	if not _assets.has(key):
		made += 1
		_assets[key] = {"res": make.call(), "users": {}}
	(_assets[key].users as Dictionary)[user] = true
	(_users[user].keys as Dictionary)[key] = true
	return _assets[key].res


## `user` is gone: everything it held is let go, and an asset nobody holds now is forgotten.
static func release(user: String) -> void:
	if not _users.has(user):
		return
	var u: Dictionary = _users[user]
	_users.erase(user)
	for key in u.keys:
		var a: Dictionary = _assets[key]
		(a.users as Dictionary).erase(user)
		if (a.users as Dictionary).is_empty():
			_assets.erase(key)
	var left := int(_count.get(u.region, 1)) - 1
	if left > 0:
		_count[u.region] = left
	else:
		_count.erase(u.region)
		_sweep_soon()
	if (u.on_release as Callable).is_valid():
		(u.on_release as Callable).call()


## Every user whose name starts with `prefix` is released (the land going: "chunk:").
static func release_all(prefix: String) -> void:
	for user in _users.keys():
		if (user as String).begins_with(prefix):
			release(user)


## Run `f` (two frames) after a region loses its last user.
static func on_empty(f: Callable) -> void:
	if not _sweepers.has(f):
		_sweepers.append(f)


static func _sweep_soon() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	if _sweep_in < 0:
		tree.process_frame.connect(_sweep_tick)
	_sweep_in = 2


static func _sweep_tick() -> void:
	_sweep_in -= 1
	if _sweep_in > 0:
		return
	_sweep_in = -1
	(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_sweep_tick)
	_sweep_game()
	for f in _sweepers:
		if f.is_valid():
			f.call()


## The game's own caches: once no land is loaded (the tower), the land's textures and their materials (TexKit; the land
## loads them again when it comes back). The rig's gear cache is left alone: forgetting what no figure wears made the
## next foes of a region open the gear file again while their chunk builds (jump's lake search timed out on it).
static func _sweep_game() -> void:
	if users_in("land") == 0:
		TexKit.clear()


## How many users `region` has now.
static func users_in(region: String) -> int:
	return int(_count.get(region, 0))


## How many assets a user of `region` holds.
static func assets_in(region: String) -> int:
	var n := 0
	for key in _assets:
		for user in _assets[key].users:
			if _users[user].region == region:
				n += 1
				break
	return n


## "region:users" for every region with a user, sorted (the round-trip check reads it).
static func summary() -> String:
	var parts: PackedStringArray = []
	var names := _count.keys()
	names.sort()
	for r in names:
		parts.append("%s:%d" % [r, _count[r]])
	return ",".join(parts) if not parts.is_empty() else "-"


static func user_count() -> int:
	return _users.size()


static func asset_count() -> int:
	return _assets.size()
