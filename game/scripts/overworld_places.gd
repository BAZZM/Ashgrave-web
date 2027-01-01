extends Node

const Solids := preload("res://scripts/solids.gd")
const Kit := preload("res://scripts/overworld_kit.gd")
const Look := preload("res://scripts/look.gd")  # art-direction looks (--look=a Cinderlight); off without the argument
const Mats := preload("res://scripts/mats.gd")  # every material and shader is made and kept there
const NPC_LOOKS := {
	"elder": {"style": "sentinel", "scale": 0.95, "body": Color(0.5, 0.48, 0.52), "accent": Color(0.75, 0.75, 0.9), "over": {"cape": 1.1, "wings": false}},
	"alchemist": {"style": "duelist", "scale": 0.95, "body": Color(0.3, 0.4, 0.32), "accent": Color(0.4, 0.9, 0.5), "over": {"focus": Color(0.4, 1.0, 0.5), "cape": 0.9}},
	"fisher": {"style": "duelist", "scale": 0.95, "body": Color(0.4, 0.42, 0.46), "accent": Color(0.3, 0.5, 0.7), "over": {"plume": false}},
	"ranger": {"style": "duelist", "scale": 1.05, "body": Color(0.26, 0.34, 0.22), "accent": Color(0.6, 0.45, 0.2), "over": {"back_bow": true, "cape": 0.9}},
	"nan": {"style": "duelist", "scale": 0.94, "body": Color(0.36, 0.4, 0.22), "accent": Color(0.8, 0.66, 0.2), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"oswin": {"style": "knight", "scale": 1.12, "body": Color("#A89F8A"), "accent": Color("#C9A24B"), "over": {"fin": false, "cape": 0.7}},
	"hobb": {"style": "duelist", "scale": 0.88, "body": Color("#4A4238"), "accent": Color("#B8622A"), "over": {"plume": false, "half_cape": false, "cape": 0.5}},
	"kayleigh": {"style": "duelist", "scale": 0.72, "body": Color("#5A5048"), "accent": Color("#D9742B"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"ketch": {"style": "duelist", "scale": 0.96, "body": Color("#8A8478"), "accent": Color("#B08A3E"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"dunn": {"style": "duelist", "scale": 1.04, "body": Color("#2E2A28"), "accent": Color("#9E1F1F"), "over": {"plume": false, "half_cape": false, "cape": 1.1}},
	"tyler": {"style": "duelist", "scale": 0.9, "body": Color("#5C2626"), "accent": Color("#C9B79A"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"daz": {"style": "duelist", "scale": 1.0, "body": Color("#5E5236"), "accent": Color("#C9A24B"), "over": {"plume": false, "half_cape": false}},
	"gaz_npc": {"style": "brute", "scale": 1.3, "body": Color("#141211"), "accent": Color("#FF731A"), "over": {"plume": false, "half_cape": false}},
	"hetty": {"style": "duelist", "scale": 0.95, "body": Color("#D9CDB4"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"maryjane": {"style": "duelist", "scale": 0.9, "body": Color("#3A4675"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"butterfield": {"style": "duelist", "scale": 1.0, "body": Color("#EFE7D2"), "accent": Color("#3FE0B0"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"wesley": {"style": "duelist", "scale": 0.96, "body": Color("#43654C"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false}},
	"missus": {"style": "brute", "scale": 1.45, "body": Color("#69768F"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false}},
	"prior": {"style": "duelist", "scale": 1.02, "body": Color("#2C3557"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 1.1}},
	"agnes": {"style": "knight", "scale": 1.05, "body": Color("#69768F"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"kyle": {"style": "duelist", "scale": 0.92, "body": Color("#43654C"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.5}},
	"titus": {"style": "duelist", "scale": 1.08, "body": Color("#2C3557"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 1.0}},
	"nell": {"style": "duelist", "scale": 0.95, "body": Color("#43654C"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.4}},
	"baz": {"style": "duelist", "scale": 0.97, "body": Color("#69768F"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.5}},
	"scrawl": {"style": "duelist", "scale": 0.98, "body": Color("#EFE7D2"), "accent": Color("#2C3557"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"nipper": {"style": "duelist", "scale": 0.8, "body": Color("#43654C"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"shipton": {"style": "duelist", "scale": 0.92, "body": Color("#2C3557"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"shep": {"style": "duelist", "scale": 1.0, "body": Color("#74644C"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.7}},
	"jenny": {"style": "duelist", "scale": 0.95, "body": Color("#43654C"), "accent": Color("#3FE0B0"), "over": {"plume": false, "half_cape": false, "cape": 1.1}},
	"tup": {"style": "duelist", "scale": 0.96, "body": Color("#4A4458"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"currer": {"style": "duelist", "scale": 1.0, "body": Color("#2C3557"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"ellis": {"style": "duelist", "scale": 1.02, "body": Color("#43654C"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 1.1}},
	"acton": {"style": "duelist", "scale": 0.93, "body": Color("#69768F"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"branwell": {"style": "duelist", "scale": 1.0, "body": Color("#74644C"), "accent": Color("#D9742B"), "over": {"plume": false, "half_cape": false, "cape": 0.4}},
	"cath": {"style": "duelist", "scale": 0.95, "body": Color("#C9D3DC"), "accent": Color("#9FD8E8"), "over": {"plume": false, "half_cape": false, "cape": 1.1}},
	"tick": {"style": "duelist", "scale": 0.96, "body": Color("#74644C"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 0.7}},
	"dot": {"style": "duelist", "scale": 0.93, "body": Color("#43654C"), "accent": Color("#D9742B"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"bob": {"style": "duelist", "scale": 1.1, "body": Color("#2C3557"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"joss": {"style": "duelist", "scale": 1.02, "body": Color("#4A4458"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.4}},
	"ada": {"style": "duelist", "scale": 0.98, "body": Color("#C9D3DC"), "accent": Color("#2C3557"), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"sensei": {"style": "duelist", "scale": 0.9, "body": Color("#43654C"), "accent": Color("#B08A3E"), "over": {"plume": false, "half_cape": false, "cape": 0.7}},
	"winnie": {"style": "duelist", "scale": 0.93, "body": Color("#4A4458"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"gideon": {"style": "duelist", "scale": 1.1, "body": Color("#5C2626"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 1.0}},
	"enoch": {"style": "duelist", "scale": 1.04, "body": Color("#2C3557"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"pegg": {"style": "duelist", "scale": 0.95, "body": Color("#43654C"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.5}},
	"silas": {"style": "duelist", "scale": 1.02, "body": Color("#2C3557"), "accent": Color("#69768F"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"ottoline": {"style": "duelist", "scale": 0.96, "body": Color("#EFE7D2"), "accent": Color("#D23A2A"), "over": {"plume": false, "half_cape": false, "cape": 0.9}},
	"eddie": {"style": "duelist", "scale": 0.99, "body": Color("#3A4150"), "accent": Color("#B08A3E"), "over": {"plume": false, "half_cape": false, "cape": 0.4}},
	"tupp": {"style": "duelist", "scale": 1.06, "body": Color("#4E5A4C"), "accent": Color("#B3342A"), "over": {"plume": false, "half_cape": false, "cape": 0.8}},
	"inkpen": {"style": "duelist", "scale": 0.94, "body": Color("#5A5C66"), "accent": Color("#B3342A"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"bran": {"style": "duelist", "scale": 0.97, "body": Color("#B9B09A"), "accent": Color("#7A302A"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"olive": {"style": "duelist", "scale": 1.02, "body": Color("#B3342A"), "accent": Color("#EFE7D2"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"horace": {"style": "duelist", "scale": 1.04, "body": Color("#2F4A3C"), "accent": Color("#D9A441"), "over": {"plume": false, "half_cape": false, "cape": 0.6}},
	"mordant": {"style": "duelist", "scale": 1.0, "body": Color("#2C3557"), "accent": Color("#A08C3C"), "over": {"plume": false, "half_cape": false, "cape": 0.3}},
	"bywater": {"style": "duelist", "scale": 0.96, "body": Color("#5F6E7A"), "accent": Color("#8F7A50"), "over": {"plume": false, "half_cape": false, "cape": 0.7}},
	"harry": {"style": "duelist", "scale": 1.0, "body": Color("#5E8F62"), "accent": Color("#1E2233"), "over": {"plume": false, "half_cape": false, "cape": 0.0}},
	"villager": {"style": "duelist", "scale": 0.92, "body": Color(0.5, 0.42, 0.34), "accent": Color(0.55, 0.3, 0.2), "over": {"plume": false, "half_cape": false}},
}
const WALK_LOOPS := [
	[Vector2(-10, 14), Vector2(8, 12), Vector2(16, 30), Vector2(0, 44), Vector2(-18, 34)],
	[Vector2(20, 14), Vector2(26, 40), Vector2(4, 46), Vector2(-6, 30)],
	[Vector2(-24, 14), Vector2(-28, 30), Vector2(-12, 46), Vector2(-4, 20)],
]
## Ballusbag's stone pieces (lane town), each one block of the chunk's batches: [where, size, bottom, kind]. kind: s stone,
## t thatch, w wood, r red cloth (the church's glass too: the stalls' batch, not a window batch of its own); with ^ a gable
## roof (size: length, rise, width); with a the bottom is a height and the piece is canal-side, built with the basin's
## chunk, which draws the town's stone, wood and thatch already (the wharf's own chunk would draw three batches more),
## otherwise it is over the ground. The church and its tower, the market's tall stone lantern, the wharf, warehouses and narrowboats.
const TOWN_BLOCKS := [
	[Vector2(10.5, -14.5), Vector3(4.4, 13, 4.4), -0.3, "s"], [Vector2(10.5, -14.5), Vector3(4.9, 0.5, 4.9), 12.5, "s"],
	[Vector2(8.5, -16.5), Vector3(0.7, 2.2, 0.7), 13.0, "s"], [Vector2(12.5, -16.5), Vector3(0.7, 2.2, 0.7), 13.0, "s"],
	[Vector2(8.5, -12.5), Vector3(0.7, 2.2, 0.7), 13.0, "s"], [Vector2(12.5, -12.5), Vector3(0.7, 2.2, 0.7), 13.0, "s"],
	[Vector2(10.5, -16.6), Vector3(1.0, 0.9, 0.5), 13.0, "s"], [Vector2(10.5, -12.4), Vector3(1.0, 0.9, 0.5), 13.0, "s"],
	[Vector2(8.4, -14.5), Vector3(0.5, 0.9, 1.0), 13.0, "s"], [Vector2(12.6, -14.5), Vector3(0.5, 0.9, 1.0), 13.0, "s"],
	[Vector2(8.25, -14.5), Vector3(0.2, 2.6, 1.4), 0.0, "w"], [Vector2(8.25, -14.5), Vector3(0.2, 1.8, 0.9), 9.0, "w"],
	[Vector2(12.75, -14.5), Vector3(0.2, 1.8, 0.9), 9.0, "w"], [Vector2(10.5, -16.75), Vector3(0.9, 1.8, 0.2), 9.0, "w"],
	[Vector2(10.5, -12.25), Vector3(0.9, 1.8, 0.2), 9.0, "w"],
	[Vector2(16.7, -14.5), Vector3(8, 6, 6.5), -0.3, "s"], [Vector2(16.7, -14.5), Vector3(8.4, 3.0, 7.1), 5.7, "s^"],
	[Vector2(14.2, -11.22), Vector3(0.8, 2.2, 0.1), 1.8, "r"], [Vector2(16.7, -11.22), Vector3(0.8, 2.2, 0.1), 1.8, "r"],
	[Vector2(19.2, -11.22), Vector3(0.8, 2.2, 0.1), 1.8, "r"],
	[Vector2(22.4, -14.5), Vector3(3.4, 5, 5), -0.3, "s"], [Vector2(22.4, -14.5), Vector3(3.6, 2.3, 5.6), 4.7, "s^"],
	[Vector2(24.13, -14.5), Vector3(0.1, 2.0, 1.0), 1.6, "r"],
	[Vector2(-3.6, -6), Vector3(3.0, 0.4, 3.0), -0.2, "s"], [Vector2(-3.6, -6), Vector3(2.2, 0.4, 2.2), 0.2, "s"],
	[Vector2(-3.6, -6), Vector3(1.4, 0.4, 1.4), 0.6, "s"], [Vector2(-3.6, -6), Vector3(0.45, 3.4, 0.45), 1.0, "s"],
	[Vector2(-3.6, -6), Vector3(0.9, 0.6, 0.9), 4.4, "s"], [Vector2(-3.6, -6), Vector3(1.5, 0.22, 1.5), 5.0, "s"],
	[Vector2(-3.6, -6), Vector3(0.7, 0.4, 0.7), 5.22, "s"],
	[Vector2(16, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"], [Vector2(20, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"],
	[Vector2(24, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"], [Vector2(28, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"],
	[Vector2(32, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"], [Vector2(36, 82.9), Vector3(4, 3, 3.4), -1.9, "sa"],
	[Vector2(18, 81.6), Vector3(0.3, 0.6, 0.3), 1.1, "wa"], [Vector2(25, 81.6), Vector3(0.3, 0.6, 0.3), 1.1, "wa"],
	[Vector2(31, 81.6), Vector3(0.3, 0.6, 0.3), 1.1, "wa"], [Vector2(35, 81.6), Vector3(0.3, 0.6, 0.3), 1.1, "wa"],
	[Vector2(21, 95), Vector3(9, 6.6, 7), 0.4, "sa"], [Vector2(21, 95), Vector3(9.4, 2.6, 7.6), 7.0, "ta^"],
	[Vector2(31.5, 95), Vector3(7, 7.4, 7), 0.4, "sa"], [Vector2(31.5, 95), Vector3(7.4, 2.6, 7.6), 7.8, "ta^"],
	[Vector2(19, 91.45), Vector3(2.0, 3.0, 0.2), 0.9, "wa"], [Vector2(19, 91.45), Vector3(1.6, 1.8, 0.2), 4.4, "wa"],
	[Vector2(19, 90.9), Vector3(0.3, 0.3, 1.3), 6.5, "wa"], [Vector2(31.5, 91.45), Vector3(2.0, 3.0, 0.2), 0.9, "wa"],
	[Vector2(31.5, 91.45), Vector3(1.6, 1.8, 0.2), 4.6, "wa"], [Vector2(31.5, 90.9), Vector3(0.3, 0.3, 1.3), 6.9, "wa"],
	[Vector2(27.2, 92.5), Vector3(1.1, 1.1, 1.1), 0.9, "wa"], [Vector2(27.4, 93.8), Vector3(1.0, 1.0, 1.0), 0.9, "wa"],
	[Vector2(27.3, 93.1), Vector3(0.9, 0.9, 0.9), 2.0, "wa"],
	# The gate where the Pale Acres begin: on the desktop tier overworld_spots.gd GATES draws it.
	[Vector2(-2.72, -40), Vector3(0.45, 5.0, 0.45), -0.3, "r"], [Vector2(2.72, -40), Vector3(0.45, 5.0, 0.45), -0.3, "r"],
	[Vector2(0, -40), Vector3(6.6, 0.3, 0.3), 3.6, "r"], [Vector2(0, -40), Vector3(8.0, 0.4, 0.6), 4.6, "w"],
	[Vector2(21, 79.4), Vector3(10.5, 0.95, 1.8), -1.0, "wa"], [Vector2(21.8, 79.4), Vector3(7.0, 0.85, 1.5), -0.05, "ra"],
	[Vector2(24.6, 79.4), Vector3(0.2, 0.5, 0.2), 0.8, "wa"], [Vector2(32.5, 79.2), Vector3(9, 0.95, 1.8), -1.0, "wa"],
	[Vector2(33.2, 79.2), Vector3(5.8, 0.85, 1.5), -0.05, "ra"], [Vector2(35.5, 79.2), Vector3(0.2, 0.5, 0.2), 0.8, "wa"],
	[Vector2(30, 68.3), Vector3(10, 0.95, 1.8), -1.0, "wa"], [Vector2(29.3, 68.3), Vector3(6.4, 0.85, 1.5), -0.05, "ra"],
	[Vector2(26.9, 68.3), Vector3(0.2, 0.5, 0.2), 0.8, "wa"],
]
## What of them blocks walking: Vector3(x, z, radius), like chunk.obstacles. The low wharf edge stays under 2 m so the
## camera does not stop at it (overworld_terrain.gd clear_line).
const TOWN_SOLID := [Vector3(-2.72, -40, 0.5), Vector3(2.72, -40, 0.5), Vector3(-3.6, -6, 1.7), Vector3(15, 82, 1.95), Vector3(17.5, 82, 1.95), Vector3(20, 82, 1.95), Vector3(22.5, 82, 1.95),
	Vector3(25, 82, 1.95), Vector3(27.5, 82, 1.95), Vector3(30, 82, 1.95), Vector3(32.5, 82, 1.95), Vector3(35, 82, 1.95),
	Vector3(37.5, 82, 1.95), Vector3(27.3, 93.1, 1.0)]
## The big ones have their true shape and a roof to stand on (solids.gd): [middle, width, depth, eaves, rise, whether the
## eaves are a world height (else over the ground)]. The church tower, nave and chancel; the two warehouses.
const TOWN_ROOFS := [[Vector2(10.5, -14.5), 4.9, 4.9, 13.0, 0.0, false], [Vector2(16.7, -14.5), 8.0, 6.5, 5.7, 3.0, false],
	[Vector2(22.4, -14.5), 3.4, 5.0, 4.7, 2.3, false], [Vector2(21, 95), 9.0, 7.0, 7.0, 2.6, true], [Vector2(31.5, 95), 7.0, 7.0, 7.8, 2.6, true]]

var ow: Overworld


func _init(owner_world: Overworld) -> void:
	ow = owner_world


func _build_tower() -> void:
	var dark := Kit.mat("tower", Color(0.11, 0.1, 0.12), 0.85)
	var base := Vector3(Land.TOWER.x, 0.8, Land.TOWER.y)
	if Kit.dressed():
		Kit.dress().spire(ow, base)
	Kit._part(ow, MeshKit.lathe([[17.0, -2.0], [15.0, 6.0], [12.5, 40.0], [11.5, 95.0], [14.0, 104.0], [14.0, 110.0], [9.0, 112.0], [0.0, 126.0]], 14), base, dark)
	var fire := SphereMesh.new()
	fire.radius = 5.0
	fire.height = 9.0
	fire.radial_segments = 20  # a far glow at the tower's top: the stock 64 by 32 held 118 KB of video on every stop of the land
	fire.rings = 10
	Kit._part(ow, fire, base + Vector3(0, 116, 0), Kit.mat("pyre", Color(1.0, 0.45, 0.1), 0.5, 5.0))
	var beacon := OmniLight3D.new()
	beacon.position = base + Vector3(0, 60, 16)
	beacon.light_color = Color(1.0, 0.5, 0.2)
	beacon.light_energy = 4.0
	beacon.omni_range = 70.0
	ow.add_child(beacon)
	var g := Vector3(Land.TOWER_GATE.x, 0.8, Land.TOWER_GATE.y)
	if Kit.dressed():
		var door := []  # the roads' gate at twice its size, stone lamps and flags beside it
		for it in [["gate_torii", 0.0, -5.0, 2.0], ["toro", -5.6, -3.4, 1.5], ["toro", 5.6, -3.4, 1.5], ["standard", -7.4, -5.6, 1.5], ["standard", 7.4, -5.6, 1.5]]:
			door.append([it[0], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * it[3]), Vector3(g.x + it[1], Land.height(g.x + it[1], g.z + it[2]), g.z + it[2]))])
		Kit.spots().add(ow, door)
	else:
		var post := BoxMesh.new()
		post.size = Vector3(1.4, 8.0, 1.4)
		Kit._part(ow, post, g + Vector3(-3.4, 4, -5), dark)
		Kit._part(ow, post, g + Vector3(3.4, 4, -5), dark)
		var lintel := BoxMesh.new()
		lintel.size = Vector3(9.0, 1.4, 1.8)
		Kit._part(ow, lintel, g + Vector3(0, 8.4, -5), dark)
	var veil := Mats.std({"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED, "transparency": BaseMaterial3D.TRANSPARENCY_ALPHA,
		"albedo_color": Color(0.25, 0.88, 0.69, 0.3) if Kit.dressed() else Color(1.0, 0.45, 0.15, 0.4), "cull_mode": BaseMaterial3D.CULL_DISABLED})
	var q := QuadMesh.new()
	q.size = Vector2(5.4, 7.6)
	Kit._part(ow, q, g + Vector3(0, 3.8, -5), veil)


func _spawn_walkers() -> void:
	for i in WALK_LOOPS.size():
		var start: Vector2 = WALK_LOOPS[i][0]
		ow._walkers.append({"id": "villager", "type": "npc", "pos": Vector3(start.x, Land.walk_height(start.x, start.y), start.y), "label": "Villager",
			"height": 2.2, "node": _walker(i), "loop": WALK_LOOPS[i], "at": 0, "pause": 0.0})


func _walker(i: int) -> FighterVisual:
	var look: Dictionary = NPC_LOOKS.villager.duplicate()
	look.body = [Color(0.5, 0.42, 0.34), Color(0.36, 0.4, 0.5), Color(0.45, 0.5, 0.36)][i]
	return FighterVisual.add_foe(ow, "npc_villager%d" % i, Look.npc(look, "villager", i))


## A house is instances of the chunk's batches (lane O1: ow.terrain._inst), placed as the parts of one turned node were.
func _add_house(chunk: Dictionary, h: Vector2) -> void:
	_home(Transform3D(Basis(Vector3.UP, atan2(Land.VILLAGE.x - h.x, Land.VILLAGE.y - h.y)), Vector3(h.x, Land.height(h.x, h.y), h.y)), 7.0, 3.2, 6.0, 2.6, 0.0, false, h.y < 0.0)
	var foot := Land.height(h.x, h.y)
	chunk.solids.append(Solids.box(h.x, h.y, atan2(Land.VILLAGE.x - h.x, Land.VILLAGE.y - h.y), 7.0, 6.0, -INF, foot + 3.2, 2.6))


## One house standing on `at` (its +z the street): walls w x h x d, a gable roof rising `rise` (a closed prism: the old
## open pyramid showed the sky through its eaves from below), a door, lit windows and maybe a chimney. Plaster walls, or
## with `stone` the town wall's stone, roof slates too (the upper town, where that batch is already drawn). Every piece joins a batch the
## town already has: the door is a block of the stalls' and keep's wood, not a mesh of its own.
## The cel look's drawn-on houses and town trim (overworld_cel_town.gd): the desktop tier's alone, so loaded when first
## wanted and never on the phone, whose houses stay as below.
func _cel_town() -> Variant:
	return Kit.town()


func _home(at: Transform3D, w: float, h: float, d: float, rise: float, door_x: float, chimney: bool, stone := false) -> void:
	if Kit.dressed():
		_cel_town().home(ow.terrain, at, w, h, d, rise, stone)
		return
	var t: Node = ow.terrain
	var walls := Kit.mesh("block" if stone else "house")
	var wmat := Kit.mat("wallstone", Color("#6E6A62")) if stone else Kit.mat("plaster", Color(0.62, 0.56, 0.45))
	var unit := Vector3.ONE if stone else Vector3(7.0, 3.2, 6.0)
	# Lit windows on plaster; on stone, shut wooden shutters (the door's batch: the upper town draws no window batch of its own).
	var win_mesh := Kit.mesh("block" if stone else "window")
	var win := Kit.mat("wood", Color(0.34, 0.22, 0.12)) if stone else Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0)
	var win_size := Vector3(0.9, 0.8, 0.1) if stone else Vector3.ONE
	t._inst(walls, wmat, t.part_xf(at, Vector3(0, h * 0.5, 0), Vector3.ZERO, Vector3(w, h, d) / unit))
	# Stone slates on stone (one gable batch a chunk all the same: the upper town has no thatch), thatch on plaster.
	var roof := wmat if stone else Kit.mat("thatch", Color(0.4, 0.22, 0.14))
	t._inst(Kit.mesh("gable"), roof, t.part_xf(at, Vector3(0, h + rise * 0.5, 0), Vector3(0, 90, 0), Vector3(d + 0.6, rise, w + (0.02 if h > 4.0 else 0.4))))
	t._inst(Kit.mesh("block"), Kit.mat("wood", Color(0.34, 0.22, 0.12)), t.part_xf(at, Vector3(door_x, 1.0, d * 0.5 + 0.02), Vector3.ZERO, Vector3(1.1, 2.0, 0.1)))
	t._inst(win_mesh, win, t.part_xf(at, Vector3(w * 0.3, 1.8, d * 0.5 + 0.02), Vector3.ZERO, win_size))
	if h > 4.0:
		for x in ([-w * 0.22, w * 0.22] if w > 3.8 else [0.0]):
			t._inst(win_mesh, win, t.part_xf(at, Vector3(x, h - 1.3, d * 0.5 + 0.02), Vector3.ZERO, win_size))
	if chimney:
		t._inst(walls, wmat, t.part_xf(at, Vector3(-w * 0.5 + 0.35, h + rise * 0.8, 0), Vector3.ZERO, Vector3(0.63, 2.0, 0.72) / unit))


## A row of Land.TERRACES: its houses whose middles are in `rect`, of a few heights and pitches, joined wall to wall;
## stone-built north of z 0 (the market and Castle Ward, as _add_house's houses), rendered south of it.
func _terrace(chunk: Dictionary, rect: Rect2, row: Array) -> void:
	var a: Vector2 = row[0]
	var dir: Vector2 = (row[1] - a).normalized()
	var back := Vector2(-dir.y, dir.x) * signf(row[2])
	var d := absf(row[2])
	var w: float = a.distance_to(row[1]) / int(row[3])
	for i in int(row[3]):
		var c := a + dir * w * (i + 0.5) + back * d * 0.5
		if not rect.has_point(c):
			continue
		var k := int(absf(c.x * 7.0 + c.y * 3.0)) % 5
		_home(Transform3D(Basis(Vector3.UP, atan2(-back.x, -back.y)), Vector3(c.x, Land.height(c.x, c.y) - 0.3, c.y)), w + 0.02, 4.5 + 0.45 * k, d, 1.8 + 0.3 * ((k * 3) % 5), -w * 0.22, k % 2 == 0, c.y < 0.0)
		chunk.solids.append(Solids.box(c.x, c.y, atan2(-back.x, -back.y), w, d, -INF, Land.height(c.x, c.y) - 0.3 + 4.5 + 0.45 * k, 1.8 + 0.3 * ((k * 3) % 5)))


func _add_place(chunk: Dictionary, pl: Dictionary) -> void:
	for c: String in pl.get("when", []):
		if not Quests.cond(c):
			return
	if pl.type == "stones" and Run.Quality.land() and ResourceLoader.exists("res://land/play_stones.gd"):
		return  # the desktop tier has stones to jump on there and an otter with a clock (game/land/play_stones.gd)
	var p: Vector2 = pl.pos
	var pos := Vector3(p.x, Land.walk_height(p.x, p.y), p.y)
	var n := Node3D.new()
	n.position = pos
	chunk.root.add_child(n)
	var e := {"id": pl.id, "type": pl.type, "pos": pos, "label": pl.label, "height": 2.4, "node": n}
	if pl.type == "station":
		e.skill = pl.skill  # before the match below, which the desktop tier's clean shapes skip
	var stone := Kit.mat("stone_solo", Color(0.4, 0.38, 0.36))
	var wood := Kit.mat("wood", Color(0.34, 0.22, 0.12))
	# The desktop tier's cel look draws the marked places in clean shapes of their own (overworld_spots.gd).
	var clean: bool = Kit.dressed() and pl.type in ["station", "brazier", "spot"] and Kit.spots().place(n, pl, e, chunk.obstacles)
	if clean:
		if pl.id == "watch":
			chunk.obstacles.append(Vector3(p.x, p.y - 3.0, 2.8))
		if pl.type == "brazier" or pl.get("skill", "") == "cooking":
			_fire_light(n)
	match pl.type if not clean else "":
		"smith", "store", "task":
			var look: Dictionary = {
				"smith": {"style": "knight", "scale": 1.0, "body": Color(0.45, 0.32, 0.2), "accent": Color(0.9, 0.7, 0.3)},
				"store": {"style": "duelist", "scale": 1.0, "body": Color(0.5, 0.42, 0.3), "accent": Color(0.3, 0.6, 0.3)},
				"task": {"style": "sentinel", "scale": 1.05, "body": Color(0.3, 0.3, 0.36), "accent": Color(0.8, 0.25, 0.2)},
			} [pl.type]
			var v := FighterVisual.add_foe(n, "npc_" + String(pl.type), look)
			n.set_meta("speaker", v)
			v.rotation.y = atan2(- (Land.VILLAGE.x - p.x), - (Land.VILLAGE.y - p.y))
			var stall := BoxMesh.new()
			stall.size = Vector3(2.6, 1.0, 0.9)
			Kit._part(n, stall, Vector3(0, 0.5, 0).rotated(Vector3.UP, 0) + Vector3(sin(v.rotation.y) * -1.2, 0, cos(v.rotation.y) * -1.2), wood, Vector3(0, rad_to_deg(v.rotation.y), 0))
		"station":
			match pl.skill:
				"smithing":
					var blk := BoxMesh.new()
					blk.size = Vector3(0.7, 0.7, 0.7)
					Kit._part(n, blk, Vector3(0, 0.35, 0), wood)
					Kit._part(n, MeshKit.lathe([[0.3, 0.0], [0.2, 0.12], [0.2, 0.3], [0.5, 0.42], [0.5, 0.55], [0.0, 0.56]], 4, 1.7, 0.8), Vector3(0, 0.7, 0), Kit.mat("anvil", Color(0.2, 0.2, 0.23), 0.4))
				"cooking":
					Kit._part(n, MeshKit.lathe([[0.9, 0.0], [0.8, 0.25], [0.0, 0.3]], 8), Vector3.ZERO, stone)
					var fire := SphereMesh.new()
					fire.radius = 0.4
					fire.height = 0.9
					fire.radial_segments = 14
					fire.rings = 7
					Kit._part(n, fire, Vector3(0, 0.6, 0), Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0))
					_fire_light(n)
				"alchemy":
					var tbl := BoxMesh.new()
					tbl.size = Vector3(1.8, 0.9, 0.9)
					Kit._part(n, tbl, Vector3(0, 0.45, 0), wood)
					for i in 3:
						Kit._part(n, MeshKit.lathe([[0.0, 0.0], [0.12, 0.02], [0.14, 0.16], [0.05, 0.26], [0.05, 0.36], [0.0, 0.37]], 8), Vector3(-0.5 + i * 0.5, 0.9, 0),
							Kit.mat("vial%d" % i, [Color(0.3, 1.0, 0.5), Color(0.8, 0.4, 1.0), Color(1.0, 0.6, 0.2)][i], 0.2, 2.0))
				"fletching":
					var bench := BoxMesh.new()
					bench.size = Vector3(2.0, 0.8, 0.8)
					Kit._part(n, bench, Vector3(0, 0.4, 0), wood)
					Kit._part(n, MeshKit.horn(Vector3(0, -0.6, 0), Vector3(0, 0.6, 0), Vector3(0, 0, 0.25), 0.03, 9), Vector3(0, 1.0, 0), wood, Vector3(0, 0, 80))
		"brazier":
			Kit._part(n, MeshKit.lathe([[1.2, 0.0], [1.1, 0.3], [0.0, 0.35]], 10), Vector3.ZERO, stone)
			var f2 := SphereMesh.new()
			f2.radius = 0.55
			f2.height = 1.3
			f2.radial_segments = 14  # a flame a metre across: the stock 64 by 32 held 118 KB of video a brazier
			f2.rings = 7
			Kit._part(n, f2, Vector3(0, 0.8, 0), Kit.mat("fire", Color(1.0, 0.55, 0.15), 0.5, 4.0))
			_fire_light(n)
		"stones":
			e.height = 1.5
			for i in 5:
				ow.terrain._inst(Kit.mesh("rock"), stone, ow.terrain.part_xf(n.transform, Vector3(4.0 + i * 3.4, Land.WATER_Y - 0.35 - pos.y, sin(i * 1.7) * 0.8), Vector3.ZERO, Vector3(0.9, 0.5, 0.9)))

			var far := Vector3(Land.river_x(Land.STONES_Z) + 9.0, 0, Land.STONES_Z)
			far.y = Land.walk_height(far.x, far.z)
			chunk.ents.append({"id": "stones_east", "type": "stones", "pos": far, "label": pl.label, "height": 1.5, "node": n})
		"tower":
			e.height = 4.0
		"npc":
			# An NPC the story keeps away for now (quests.json npc_show) gets no figure until Quests.npc_seen first
			# finds it shown: nothing of it is drawn or held in memory before then.
			var make := func() -> void:
				var nv := FighterVisual.add_foe(n, "npc_" + String(pl.id), Look.npc(NPC_LOOKS[pl.id], pl.id))
				var town := Land.HAWTON if p.y > Land.Z_MAX and p.x > Land.EDGE_X else Land.HOWARTH if p.y > Land.Z_MAX else Vector2(444, -132) if p.x > 350.0 and p.y < -76.0 else Land.BRIM if p.x > Land.BRIM_X else Land.SALT if p.distance_to(Land.SALT) < Land.SALT_R else Land.PRIORY if p.y < Land.EAST_Z else Land.SPA if p.x > Land.EAST_X else Land.VILLAGE  # they look toward their own town
				if pl.has("face"):
					town = pl.face
				n.set_meta("speaker", nv)
				nv.rotation.y = atan2(- (town.x - p.x), - (town.y - p.y))
			if Quests.npc_shown(String(pl.id)):
				make.call()
			else:
				e["build"] = make
				e["hidden"] = true
				e["label_kept"] = e.label
				e["label"] = ""
		"spot":
			match pl.id:
				"shrine", "altar":
					Kit._part(n, MeshKit.lathe([[1.3, 0.0], [1.2, 0.35], [0.5, 0.5], [0.45, 1.5], [0.7, 1.7], [0.0, 1.75]], 6), Vector3.ZERO, stone)
					var glow_c := Color(0.4, 1.0, 0.7) if pl.id == "shrine" else Color(1.0, 0.5, 0.2)
					Kit._part(n, Kit.mesh("ore"), Vector3(0, 1.9, 0), Kit.mat("glow_" + pl.id, glow_c, 0.4, 4.0), Vector3.ZERO, Vector3(1.6, 1.8, 1.6))
					var sl := OmniLight3D.new()
					sl.position = Vector3(0, 2.4, 0)
					sl.light_color = glow_c
					sl.light_energy = 2.0
					sl.omni_range = 9.0
					n.add_child(sl)
				"bell":
					# The Drowned Bell: a chapel bell as tall as a house, sunk to the shoulder in the fen and split down one side.
					var bronze := Kit.mat("bell_bronze", Color("#39453D"), 0.6)
					Kit._part(n, MeshKit.lathe([[2.3, 0.0], [2.2, 0.12], [1.9, 0.3], [1.3, 1.0], [1.0, 2.0], [0.8, 2.9], [0.5, 3.25], [0.0, 3.3]], 10), Vector3(0, -1.0, 0), bronze, Vector3(16, 30, -11))
					Kit._part(n, Kit.mesh("block"), Vector3(1.05, 0.7, 0.95), Kit.mat("void", Color(0.02, 0.02, 0.02)), Vector3(10, 48, -24), Vector3(0.16, 2.3, 0.3))
					e.height = 3.0
					chunk.obstacles.append(Vector3(p.x, p.y, 1.9))
				"glass":
					# The Glass Fields: ground the Cinderfall melted. A ring of standing shards with the ember still in them.
					var glass := Kit.mat("glass_ember", Color(1.0, 0.42, 0.12), 0.25, 1.6)
					for i in 9:
						var a := TAU * i / 9.0 + 0.3
						var r := 9.5 + 0.9 * sin(i * 2.4)
						ow.terrain._inst(Kit.mesh("ore"), glass, ow.terrain.part_xf(n.transform, Vector3(cos(a) * r, -0.2, sin(a) * r),
							Vector3(12.0 * sin(i * 1.9), rad_to_deg(a) + 40.0 * i, 14.0 * cos(i * 1.3)), Vector3(2.4, 7.0 + 4.0 * (i % 3), 1.6)), false)
						if i % 2 == 0:
							chunk.obstacles.append(Vector3(p.x + cos(a) * r, p.y + sin(a) * r, 0.6))
				"throne":
					# Crown's Ruin: the old king's throne, tipped back and half under the rubble.
					var tilt := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-9.0), deg_to_rad(18.0), deg_to_rad(5.0))), Vector3.ZERO)
					for b in [[Vector3(0, 0.35, 0), Vector3(2.6, 1.3, 2.2)], [Vector3(0, 2.6, -0.95), Vector3(2.6, 5.0, 0.5)],
							[Vector3(-1.15, 1.35, 0.1), Vector3(0.4, 0.9, 1.9)], [Vector3(1.15, 1.35, 0.1), Vector3(0.4, 0.9, 1.9)],
							[Vector3(-0.95, 5.5, -0.95), Vector3(0.4, 1.0, 0.4)], [Vector3(0.95, 5.3, -0.95), Vector3(0.4, 0.6, 0.4)]]:
						ow.terrain._inst(Kit.mesh("block"), stone, ow.terrain.part_xf(n.transform * tilt, b[0], Vector3.ZERO, b[1]))
					e.height = 3.0
					chunk.obstacles.append(Vector3(p.x, p.y, 1.8))
				"circle":
					for i in 9:
						var a := TAU * i / 9.0
						ow.terrain._inst(Kit.mesh("rock"), stone, ow.terrain.part_xf(n.transform, Vector3(cos(a) * 5.0, 0, sin(a) * 5.0), Vector3(0, rad_to_deg(a), 0), Vector3(0.7, 2.6 + (i % 3) * 0.5, 0.5)))
				"watch":
					var tw := BoxMesh.new()
					tw.size = Vector3(4.0, 7.0, 4.0)
					Kit._part(n, tw, Vector3(0, 3.2, -3.0), stone, Vector3(0, 12, 8))
					Kit._part(n, Kit.mesh("wall"), Vector3(3.0, 1.0, 0.5), stone, Vector3(0, 40, 70))
					chunk.solids.append(Solids.box(p.x, p.y - 3.0, deg_to_rad(12), 4.0, 4.0, -INF, pos.y + 6.7))
	chunk.ents.append(e)
	if pl.type in ["station", "brazier", "npc"] and not e.has("build"):
		chunk.obstacles.append(Vector3(p.x, p.y, 0.9))


## Phase 1 of the Ballusbag plan (plans/SKIPTON_PLAN.md): the town wall and its gate towers, the keep, the market
## stalls and the canal lock, as instances of the chunk's batches. A piece belongs to the chunk holding its centre.
func _add_town(chunk: Dictionary, rect: Rect2) -> void:
	var t: Node = ow.terrain
	var blk := Kit.mesh("block")
	var stone := Kit.mat("wallstone", Color("#6E6A62"))
	var dark := stone  # one stone batch per chunk: every extra material is another draw call (village limit 240)
	var wood := Kit.mat("wood", Color(0.34, 0.22, 0.12))
	var red := Kit.mat("cloth_red", Color("#8E2A22"))
	var put := func(p: Vector2, yaw: float, size: Vector3, bottom: float, m: Material) -> void:
		t._inst(blk, m, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), Vector3(p.x, bottom + size.y * 0.5, p.y)))
	# The cel look on the desktop tier draws on the stone (overworld_cel_town.gd): relief, ink lines, slits, banners.
	var cel: Variant = _cel_town() if Kit.dressed() else null
	var gates: Array = Land.GATES.duplicate()
	gates.sort()
	for i in gates.size():
		var a0: float = float(gates[i]) + Land.GATE_HALF
		var a1: float = (float(gates[i + 1]) if i + 1 < gates.size() else float(gates[0]) + TAU) - Land.GATE_HALF
		var n := maxi(1, ceili((a1 - a0) * Land.WALL_R / 4.0))
		var step := (a1 - a0) / n
		for j in n:
			var a := a0 + step * (j + 0.5)
			var p := Land.VILLAGE + Vector2(cos(a), sin(a)) * Land.WALL_R
			if not rect.has_point(p):
				continue
			var tng := Vector2(-sin(a), cos(a))
			var yaw := -a - PI * 0.5
			var y := Land.height(p.x, p.y) - 0.5
			var length := step * Land.WALL_R + 0.3
			if cel:
				cel.wall(t, p, yaw, length, y)
				continue
			put.call(p, yaw, Vector3(length, 3.6, 1.2), y, stone)
			for side in [-0.25, 0.25]:
				put.call(p + tng * length * side, yaw, Vector3(0.9, 0.8, 1.3), y + 3.6, stone)
		for a in [a0, a1]:
			var q := Land.VILLAGE + Vector2(cos(a), sin(a)) * Land.WALL_R
			if not rect.has_point(q):
				continue
			var qy := Land.height(q.x, q.y) - 0.5
			if cel:
				cel.tower(t, q, a, qy)
			else:
				put.call(q, -a, Vector3(3.0, 6.5, 3.0), qy, stone)
				put.call(q, -a, Vector3(3.6, 0.6, 3.6), qy + 6.5, dark)
			chunk.solids.append(Solids.box(q.x, q.y, -a, 3.0, 3.0, -INF, qy + 7.1, 2.3 if cel else 0.0))
	if rect.has_point(Land.KEEP):
		var k := Land.KEEP
		var ky := Land.height(k.x, k.y) - 0.5
		if cel:
			cel.keep(t, k, ky)
		else:
			put.call(k, 0.0, Vector3(11, 8, 11), ky, dark)
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					put.call(k + Vector2(cx, cz) * 5.5, 0.0, Vector3(3.2, 10.5, 3.2), ky, dark)
					put.call(k + Vector2(cx, cz) * 5.5, 0.0, Vector3(3.8, 0.6, 3.8), ky + 10.5, stone)
			put.call(k + Vector2(0, 5.6), 0.0, Vector3(2.2, 3.2, 0.3), ky + 0.5, wood)
			put.call(k + Vector2(0, 5.65), 0.0, Vector3(1.6, 3.4, 0.1), ky + 4.2, red)
		chunk.solids.append(Solids.box(k.x, k.y, 0.0, 11.0, 11.0, -INF, ky + 8.0))
		for cx in [-5.5, 5.5]:
			for cz in [-5.5, 5.5]:
				chunk.solids.append(Solids.box(k.x + cx, k.y + cz, 0.0, 3.2, 3.2, -INF, ky + 11.1, 2.6 if cel else 0.0))
		if cel:
			# The two storeys and their roofs that overworld_cel_town.gd's keep() stacks on it.
			chunk.solids.append(Solids.box(k.x, k.y, 0.0, 6.8, 6.8, -INF, ky + 13.2, 2.0))
			chunk.solids.append(Solids.box(k.x, k.y, 0.0, 4.3, 4.3, -INF, ky + 16.8, 3.2))
	for i in Land.STALLS.size():
		var sp: Vector2 = Land.STALLS[i]
		if not rect.has_point(sp):
			continue
		var sy := Land.height(sp.x, sp.y)
		chunk.obstacles.append(Vector3(sp.x, sp.y, 1.4))
		if cel:
			continue
		var back := 1.0 if sp.x < 0.0 else -1.0
		put.call(sp, 0.0, Vector3(1.2, 0.9, 2.6), sy, wood)
		for pz in [-1.3, 1.3]:
			put.call(sp + Vector2(-back * 0.8, pz), 0.0, Vector3(0.2, 2.6, 0.2), sy, wood)
			put.call(sp + Vector2(back * 0.6, pz), 0.0, Vector3(0.2, 2.2, 0.2), sy, wood)
		put.call(sp, 0.0, Vector3(1.9, 0.15, 3.0), sy + 2.4, red)
		chunk.solids.append(Solids.box(sp.x, sp.y, 0.0, 1.9, 3.0, -INF, sy + 2.55))
	var lock := Vector2(Land.LOCK_X, 72)
	if not cel and rect.has_point(lock):
		for gx in [-5.0, 5.0]:
			put.call(lock + Vector2(gx, 0), 0.0, Vector3(0.5, 2.6, 9.0), Land.WATER_Y - 1.4, wood)
			put.call(lock + Vector2(gx, -7.0), 0.0, Vector3(0.3, 0.3, 5.0), 1.1, wood)
		for gz in [-4.6, 4.6]:
			put.call(lock + Vector2(0, gz), 0.0, Vector3(12.0, 2.6, 0.8), -1.6, stone)
	for row in Land.TERRACES:
		_terrace(chunk, rect, row)
	var mats := {"s": stone, "t": Kit.mat("thatch", Color(0.4, 0.22, 0.14)), "w": wood, "r": red}
	for b in TOWN_BLOCKS:
		var p: Vector2 = b[0]
		var k: String = b[3]
		if not rect.has_point(Land.BASIN if "a" in k else p) or (cel and cel.replaces(p)):
			continue
		var size: Vector3 = b[1]
		var y: float = float(b[2]) + (0.0 if "a" in k else Land.walk_height(p.x, p.y))
		if "^" in k:
			var turn := Basis(Vector3.UP, PI / 2)
			var mid := Vector3(p.x, y + size.y * 0.5, p.y)
			t._inst(Kit.mesh("gable"), mats[k[0]], Transform3D(turn * Basis.from_scale(Vector3(size.z, size.y, size.x)), mid))
		else:
			put.call(p, 0.0, size, y, mats[k[0]])
	for o in TOWN_SOLID:
		if rect.has_point(Vector2(o.x, o.y)):
			chunk.obstacles.append(o)
	for b in TOWN_ROOFS:
		var m: Vector2 = b[0]
		if rect.has_point(m):
			chunk.solids.append(Solids.box(m.x, m.y, 0.0, b[1], b[2], -INF, float(b[3]) + (0.0 if b[5] else Land.walk_height(m.x, m.y)), b[4]))
	if cel:
		cel.street(t, rect)
	_add_props(chunk, rect)


func _fire_light(n: Node3D) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(0, 1.6, 0)
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 2.5
	l.omni_range = 10.0
	n.add_child(l)


## The phone tier has no video memory for villagers nobody can see: they leave with the town and are back before it is in view.
func _tick_walkers(delta: float) -> void:
	const GO := 130.0  # units from the town's middle
	const BACK := 105.0
	var off := Vector2(ow.hero_pos.x, ow.hero_pos.z).distance_to(Land.VILLAGE) if Run.quality_level() == "safe" else 0.0
	for i in ow._walkers.size():
		var w: Dictionary = ow._walkers[i]
		if w.node == null:
			if off > BACK:
				continue
			w.node = _walker(i)
			(w.node as Node3D).position = w.pos
		elif off > GO:
			(w.node as Node).queue_free()
			w.node = null
			continue
		var v: FighterVisual = w.node
		if float(w.pause) > 0.0 or ow.hud.screen == "talk":
			w.pause = float(w.pause) - delta
			v.set_walk(0.0)
			continue
		var goal: Vector2 = w.loop[int(w.at)]
		var to := Vector3(goal.x - w.pos.x, 0, goal.y - w.pos.z)
		if to.length() < 0.6:
			w.at = (int(w.at) + 1) % (w.loop as Array).size()
			w.pause = randf_range(1.0, 5.0)
			continue
		w.pos += to.normalized() * 1.5 * delta
		w.pos.y = Land.walk_height(w.pos.x, w.pos.z)
		v.position = w.pos
		v.rotation.y = lerp_angle(v.rotation.y, atan2(-to.x, -to.z), clampf(delta * 6.0, 0.0, 1.0))
		v.set_walk(0.45)


## Ballusbag's street and yard props (lane props; overworld_dress.gd): the cel look on the desktop tier. They block nothing.
func _add_props(chunk: Dictionary, rect: Rect2) -> void:
	if Kit.dressed():
		Kit.dress().add_props(chunk.root, rect)
