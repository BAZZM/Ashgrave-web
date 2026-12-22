extends RefCounted
## Encounter-only presentation. Read boss ownership from the same source as
## the fitting room. No award, save or combat mutation belongs here.
const Lineage := preload("res://scripts/heir_lineage.gd")
const READS := {
	"guardian1": "Dodge the thrust. Cut after the last swing.",
	"guardian2": "Wait out the feint before you parry.",
	"guardian3": "Parry the heavy overhead or step aside.",
	"guardian4": "Watch for a thrust between cuts.",
	"guardian5": "Keep a second dodge for paired thrusts.",
	"usurper": "Keep a dodge ready for the thrust.",
	"abbess": "Swipe up late to send a spell back.",
	"gaz": "Dodge the slam. Strike as he lands.",
	"precentor": "Dodge the thrust between overheads.",
	"king": "Watch the feint. Dodge the ground slam.",
	"jamsheed": "Step clear of the slam, then cut.",
	"jamsheed_last": "Step clear of the slam, then cut.",
}


static func begin(enc: Dictionary, rw: Dictionary) -> void:
	rw.start_rank = Lineage.rank_for(Run.combat_level())
	rw.start_marks = Lineage.trophies(Run.data)
	var key := str(enc.get("wild", enc.get("kind", "")))
	if key == "guardian":
		key = Run.Loot.tower_table(key, int(Run.data.floor))
	for i in Lineage.TROPHIES.size():
		var row: Array = Lineage.TROPHIES[i]
		if key in row[2]:
			rw.brief = [i, READS[key], row[0], (rw.start_marks & (1 << i)) != 0]
			return


static func finish(rw: Dictionary) -> void:
	var fresh: int = Lineage.trophies(Run.data) & ~int(rw.start_marks)
	var rank := Lineage.rank_for(Run.combat_level())
	if rank > int(rw.start_rank):
		rw.new_rank = Lineage.NAMES[rank]
	# An older profile can prove several earlier stairs at once. Only the
	# keepsake advertised for this encounter belongs on this victory screen.
	if rw.has("brief"):
		var id := int(rw.brief[0])
		if fresh & (1 << id):
			rw.trophy = [id, Lineage.TROPHIES[id][0]]


# Six little cut-metal silhouettes. Reuse the same mark at the challenge
# and the reward, without keeping a texture or an extra viewport alive.
const SHAPES := [
	[[-11,-9],[0,-14],[11,-9],[6,3],[-6,15],[-3,2]],
	[[-14,-12],[-3,-6],[0,1],[3,-6],[14,-12],[8,4],[0,14],[-8,4]],
	[[-15,5],[-8,-12],[0,-5],[7,-11],[14,6],[7,1],[0,12],[-8,1]],
	[[-13,8],[-9,1],[-7,-8],[0,-13],[7,-8],[9,1],[13,8]],
	[[-12,-9],[0,-14],[12,-9],[9,6],[0,15],[-9,6]],
	[[-15,-9],[-6,-2],[0,-15],[5,-4],[15,-10],[10,9],[-10,9]],
]


static func seal(canvas: CanvasItem, idx: int, pos: Vector2, tint: Color, k := 1.0) -> void:
	var points := PackedVector2Array()
	for p in SHAPES[idx]:
		points.append(pos + Vector2(p[0], p[1]) * k)
	canvas.draw_colored_polygon(points, tint)
	var ink := Color(0.10, 0.06, 0.08, tint.a)
	if idx == 3:
		canvas.draw_circle(pos + Vector2(0, 12) * k, 3 * k, tint)
	if idx == 4:
		for side in [-1, 1]:
			canvas.draw_circle(pos + Vector2(side * 4, -2) * k, 2.7 * k, ink)
	else:
		canvas.draw_line(pos + Vector2(-4, -4) * k, pos + Vector2(3, 3) * k, ink, 2.0 * k)


static func label(brief: Array) -> String:
	return ("CLAIMED    /    " if brief[3] else "TROPHY    /    ") + str(brief[2]).to_upper()


static func draw_card(card: Control, brief: Array, rect: Rect2, fade: float) -> void:
	var ink := Color(0.07, 0.05, 0.06, 0.95 * fade)
	var gold := Color(0.98, 0.78, 0.46, fade)
	var bone := Color(0.96, 0.91, 0.83, fade)
	var unit := rect.size.y / 84.0
	var x := rect.position.x
	var cy := rect.get_center().y
	card.draw_rect(rect, ink)
	card.draw_rect(Rect2(rect.position, Vector2(4 * unit, rect.size.y)), gold)
	var at := Vector2(x + 42 * unit, cy)
	card.draw_colored_polygon(PackedVector2Array([at + Vector2(0,-29)*unit, at+Vector2(29,0)*unit, at+Vector2(0,29)*unit, at+Vector2(-29,0)*unit]), Color(0.40, 0.08, 0.10, fade))
	seal(card, brief[0], at, gold, unit * 1.12)
	var font := ThemeDB.fallback_font
	for i in 2:
		var line: String = label(brief) if i == 0 else brief[1]
		var px := maxi(13, roundi(unit * (18 if i == 0 else 23)))
		var w := rect.size.x - 94 * unit
		var scale := minf(1.0, w / maxf(1, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x))
		card.draw_set_transform(Vector2(x + 80 * unit, cy + (-7 if i == 0 else 23) * unit), 0, Vector2.ONE * scale)
		card.draw_string(font, Vector2.ZERO, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, gold if i == 0 else bone)
	card.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
