extends RefCounted
## The cel look's drawn-on town on the desktop tier: the houses and the lines on the big stone pieces. Loaded by
## overworld_places.gd only when that look and tier ask (the phone tier never loads it: its memory limits have no
## room for the script or the instances).

const Kit := preload("res://scripts/overworld_kit.gd")

## The cel look's lines on them (rows as TOWN_BLOCKS): feet, string courses with an ink line beneath, slits, buttresses,
## frames round the church's glass, the warehouses' loft windows. A row whose batch its chunk lacks is left out on the phone.
const TRIM := [
	[Vector2(10.5, -14.5), Vector3(4.9, 1.0, 4.9), -0.3, "s"], [Vector2(10.5, -14.5), Vector3(4.62, 0.2, 4.62), 4.0, "s"],
	[Vector2(10.5, -14.5), Vector3(4.62, 0.2, 4.62), 8.4, "s"], [Vector2(10.5, -14.5), Vector3(4.66, 0.07, 4.66), 3.92, "w"],
	[Vector2(10.5, -14.5), Vector3(4.66, 0.07, 4.66), 8.32, "w"], [Vector2(10.5, -14.5), Vector3(4.96, 0.08, 4.96), 12.42, "w"],
	[Vector2(10.5, -14.5), Vector3(0.22, 1.7, 4.46), 5.4, "w"], [Vector2(10.5, -14.5), Vector3(4.46, 1.7, 0.22), 5.4, "w"],
	[Vector2(16.7, -14.5), Vector3(8.3, 0.8, 6.8), -0.3, "s"], [Vector2(16.7, -14.5), Vector3(8.5, 0.16, 0.26), 8.62, "s"],
	[Vector2(12.95, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"], [Vector2(15.45, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"],
	[Vector2(17.95, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"], [Vector2(20.45, -11.0), Vector3(0.5, 4.8, 0.7), -0.3, "s"],
	[Vector2(14.2, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"], [Vector2(16.7, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"],
	[Vector2(19.2, -11.24), Vector3(1.1, 2.6, 0.1), 1.6, "w"], [Vector2(14.2, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"],
	[Vector2(16.7, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"], [Vector2(19.2, -11.16), Vector3(0.07, 2.2, 0.04), 1.8, "w"],
	[Vector2(16.7, -14.5), Vector3(8.04, 0.07, 6.54), 5.1, "w"], [Vector2(24.12, -14.5), Vector3(0.1, 2.4, 1.3), 1.4, "w"],
	[Vector2(22.4, -14.5), Vector3(3.6, 0.7, 5.2), -0.3, "s"],
	[Vector2(21, 95), Vector3(9.3, 1.0, 7.3), 0.4, "sa"], [Vector2(31.5, 95), Vector3(7.3, 1.0, 7.3), 0.4, "sa"],
	[Vector2(21, 95), Vector3(9.2, 0.2, 7.2), 3.95, "sa"], [Vector2(31.5, 95), Vector3(7.2, 0.2, 7.2), 4.15, "sa"],
	[Vector2(21, 95), Vector3(9.24, 0.07, 7.24), 3.87, "wa"], [Vector2(31.5, 95), Vector3(7.24, 0.07, 7.24), 4.07, "wa"],
	[Vector2(21, 95), Vector3(9.06, 0.1, 7.06), 6.9, "wa"], [Vector2(31.5, 95), Vector3(7.06, 0.1, 7.06), 7.7, "wa"],
	[Vector2(17.3, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"], [Vector2(21.6, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"],
	[Vector2(23.2, 91.47), Vector3(0.7, 1.0, 0.1), 4.7, "wa"], [Vector2(24.6, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
	[Vector2(22.4, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"], [Vector2(29.3, 91.47), Vector3(0.7, 1.0, 0.1), 5.0, "wa"],
	[Vector2(33.7, 91.47), Vector3(0.7, 1.0, 0.1), 5.0, "wa"], [Vector2(29.3, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
	[Vector2(33.7, 91.47), Vector3(0.7, 1.0, 0.1), 1.9, "wa"],
]


## The same house in the cel look, drawn on: every line inside its outline is a thin piece of a batch its chunk draws
## anyway (the hull line only follows the outline). Rendered houses: dark walls and near-black timber (posts, a jettied
## upper storey, studs or braces) under an ash-white roof and gable. Stone houses (north of z 0): ash stone, crow-stepped
## gables, black slates. Dark panes; a few ember windows, red shutters, doors and banners. `v` is the house's own number,
## from where it stands: it picks the details, so a row varies and is the same every time. A rendered house's upper
## walls are pale daub, so the timber reads as drawn lines; a stone house has pale dressed quoins, lintels and sills. `sides`: which gable
## walls stand free and are drawn on (1 the one at -x, 2 at +x).
static func home(t: Node, at: Transform3D, w: float, h: float, d: float, rise: float, door_x: float, chimney: bool, stone: bool, sides: int) -> void:
	var blk := Kit.mesh("block")
	var ink := Kit.mat("wood", Color(0.34, 0.22, 0.12))
	# What a piece is made of: 0 the walls' batch, 1 ink (timber and every drawn line), 2 red cloth, 3 an ember pane,
	# 4 pale daub and dressed stone. Each is [mesh, material, the mesh's size, casts a shadow]. The last four are the
	# window's mesh, which is under a metre and so takes no hull line (look.gd _inkable): a draw each. The ink pieces are
	# the lines themselves, in the palette's black, and cast no shadow: a hull and a shadow pass on them cost 65,000
	# triangles in the town's pin scene for lines a little heavier.
	var pane := Kit.mesh("window")
	var kinds := [[blk, Kit.mat("wallstone", Color("#6E6A62")), Vector3.ONE, true] if stone else [Kit.mesh("house"), Kit.mat("plaster", Color(0.62, 0.56, 0.45)), Vector3(7.0, 3.2, 6.0), true],
		[pane, Kit.mat("inkline", Color(0.02, 0.02, 0.02)), Vector3(0.9, 0.8, 0.1), false], [pane, Kit.mat("cloth_red", Color("#8E2A22")), Vector3(0.9, 0.8, 0.1), false],
		[pane, Kit.mat("window", Color(1.0, 0.8, 0.4), 0.5, 2.0), Vector3(0.9, 0.8, 0.1), false],
		[pane, Kit.mat("daub", Color("#B0AA9E")), Vector3(0.9, 0.8, 0.1), true]]
	var fr := [at]  # the frame the pieces stand in: the house, or a gable wall turned to face +z
	var q := func(p: Vector3, s: Vector3, kind := 1, rot := Vector3.ZERO) -> void:
		t._inst(kinds[kind][0], kinds[kind][1], t.part_xf(fr[0], p, rot, s / kinds[kind][2]), kinds[kind][3])
	# A window on the face at z (o 1 the front, -1 the back): frame, glazing bars (the wall's colour on a dark pane, ink
	# on a lit one), sill, and shutters (shut 1 ink, 2 red).
	var win := func(x: float, y: float, z: float, s: Vector2, lit: bool, shut := 0, o := 1.0) -> void:
		q.call(Vector3(x, y, z + 0.03 * o), Vector3(s.x + 0.16, s.y + 0.16, 0.06))
		if lit:
			q.call(Vector3(x, y, z + 0.05 * o), Vector3(s.x, s.y, 0.06), 3)
		q.call(Vector3(x, y, z + 0.08 * o), Vector3(0.06, s.y, 0.04), 1 if lit else 0)
		q.call(Vector3(x, y + s.y * 0.15, z + 0.08 * o), Vector3(s.x, 0.06, 0.04), 1 if lit else 0)
		q.call(Vector3(x, y - s.y * 0.5 - 0.13, z + 0.09 * o), Vector3(s.x + 0.34, 0.1, 0.18), 4 if stone else 1)
		if stone:
			q.call(Vector3(x, y + s.y * 0.5 + 0.2, z + 0.03 * o), Vector3(s.x + 0.44, 0.24, 0.1), 4)
		for sx in ([-1.0, 1.0] if shut > 0 else []):
			q.call(Vector3(x + sx * (s.x * 0.75 + 0.13), y, z + 0.04 * o), Vector3(s.x * 0.5, s.y + 0.12, 0.06), shut)
	var v := int(absf(at.origin.x * 13.0 + at.origin.z * 7.0))
	var tall := h > 4.0
	var f := d * 0.5
	var ys := 2.7 if tall else h  # where the upper storey starts
	var j := 0.35 if tall and not stone and v % 3 != 2 else 0.0  # the jetty
	var fu := f + j
	var base := 0.75 if tall else 0.45  # a terrace stands 0.3 m in the ground
	var run := (d + 0.6 + j) * 0.5
	var wr := w + (0.02 if tall else 0.4)
	var roof: Material = ink if stone else Kit.mat("thatch", Color(0.4, 0.22, 0.14))
	var trim := 0 if stone else 1
	var pale := not stone and (tall or v % 3 != 0)
	var pat := v % 3  # the upper storey's timber: studs, braces, or a rail with studs beneath
	if pale and tall:
		q.call(Vector3(0, ys * 0.5, 0), Vector3(w, ys, d), 0)
		q.call(Vector3(0, (ys + h) * 0.5, j * 0.5), Vector3(w, h - ys, d + j), 4)
	else:
		q.call(Vector3(0, h * 0.5, 0), Vector3(w, h, d), 4 if pale else 0)
		if pale:
			q.call(Vector3(0, 0.5, 0), Vector3(w + 0.06, 1.0, d + 0.06), 0)
	q.call(Vector3(0, base * 0.5, 0), Vector3(w + (0.0 if tall else 0.12), base, d + 0.12))
	t._inst(Kit.mesh("gable"), roof, t.part_xf(at, Vector3(0, h + rise * 0.5, j * 0.5), Vector3(0, 90, 0), Vector3(run * 2.0, rise, wr)))
	q.call(Vector3(0, h + rise, j * 0.5), Vector3(wr + 0.1, 0.16, 0.22), trim)
	var pitch := rad_to_deg(atan2(rise, run))
	for sx in [-1.0, 1.0]:
		var ex: float = sx * wr * 0.5
		if stone:
			for i in 4:
				q.call(Vector3(ex, h + rise * (i + 0.5) * 0.25 + 0.1, 0), Vector3(0.3, rise * 0.25 + 0.2, run * 2.0 * (1.0 - i * 0.25) - 0.3), 0)
			continue
		for sz in [-1.0, 1.0]:
			q.call(Vector3(ex, h + rise * 0.5 + 0.06, j * 0.5 + sz * run * 0.5), Vector3(0.14, 0.2, sqrt(run * run + rise * rise)), 1, Vector3(sz * pitch, 0, 0))
			q.call(Vector3(0, h - 0.02, j * 0.5 + sz * (run - 0.06)), Vector3(wr, 0.14, 0.1))
			for c in ([0.36, 0.68] if sx > 0.0 else []):
				q.call(Vector3(0, h + rise * (1.0 - c) + 0.03, j * 0.5 + sz * run * c), Vector3(wr - 0.2, 0.03, 0.05), 1, Vector3(sz * pitch, 0, 0))
		q.call(Vector3(ex, h + rise * 0.45, j * 0.5), Vector3(0.1, rise * 0.9, 0.16))
		q.call(Vector3(ex, h + 0.06, j * 0.5), Vector3(0.1, 0.18, run * 2.0 - 0.2))
		q.call(Vector3(sx * (w * 0.5 - 0.09), ys * 0.5, f + 0.03), Vector3(0.18, ys, 0.08))
		if tall:
			q.call(Vector3(sx * (w * 0.5 - 0.09), (ys + h) * 0.5, fu + 0.03), Vector3(0.18, h - ys, 0.08))
			if v % 3 == 1:
				q.call(Vector3(sx * (w * 0.5 - 0.6), ys + 0.65, fu + 0.02), Vector3(0.1, 1.5, 0.05), 1, Vector3(0, 0, sx * 35.0))
	if chimney or v % 4 == 1:
		var cx := (w * 0.5 - 0.5) * (1.0 if v % 2 == 1 else -1.0)
		q.call(Vector3(cx, h + rise * 0.8, 0), Vector3(0.63, 2.0, 0.72), 0)
		q.call(Vector3(cx, h + rise * 0.8 + 1.05, 0), Vector3(0.8, 0.12, 0.9))
		for sz in [-0.18, 0.18]:
			q.call(Vector3(cx, h + rise * 0.8 + 1.25, sz), Vector3(0.2, 0.3, 0.2))
	if stone:
		q.call(Vector3(0, ys, f + 0.04), Vector3(w, 0.16, 0.1), 0)
		q.call(Vector3(0, ys - 0.11, f + 0.02), Vector3(w, 0.05, 0.05))
		# Dressed quoins, pale on the rubble, up the corners that stand free; a downpipe where the next house joins.
		for sx in [-1.0, 1.0]:
			if sides & (1 if sx < 0.0 else 2) == 0:
				if sx < 0.0:
					q.call(Vector3(-w * 0.5, (base + h) * 0.5, f + 0.06), Vector3(0.1, h - base, 0.1))
				continue
			for i in int((h - base) / 0.45):
				var long := 0.5 if i % 2 == 0 else 0.3
				q.call(Vector3(sx * (w * 0.5 - long * 0.5 + 0.03), base + 0.225 + i * 0.45, f - 0.12), Vector3(long, 0.41, 0.3), 4)
				q.call(Vector3(sx * (w * 0.5 - 0.12), base + 0.225 + i * 0.45, f - 0.4 + long * 0.5), Vector3(0.3, 0.41, 0.8 - long), 4)
	elif tall:
		if j > 0.0 and not pale:
			q.call(Vector3(0, (ys + h) * 0.5, f + j * 0.5), Vector3(w, h - ys, j), 0)
		q.call(Vector3(0, ys - 0.1, f + j * 0.5 + 0.03), Vector3(w, 0.22, j + 0.08))
		q.call(Vector3(0, h - 0.2, fu + 0.03), Vector3(w, 0.14, 0.08))
		var n := int(w / 0.75) if pat != 1 else 0
		var low := ys + (0.3 if h > 5.3 else (h - ys) * 0.5 - 0.7)  # the rail under the windows
		if pat == 2:
			q.call(Vector3(0, low, fu + 0.03), Vector3(w, 0.12, 0.07))
		for i in range(1, n):
			if pat == 0:
				q.call(Vector3(-w * 0.5 + w * i / n, (ys + h) * 0.5, fu + 0.02), Vector3(0.1, h - ys, 0.05))
			else:
				q.call(Vector3(-w * 0.5 + w * i / n, (ys + low) * 0.5, fu + 0.02), Vector3(0.08, low - ys, 0.05))
	elif pale:
		q.call(Vector3(0, 1.14, f + 0.02), Vector3(w, 0.12, 0.05))
		for sx in [-1.0, 1.0]:
			if v % 2 == 0:
				q.call(Vector3(sx * (w * 0.5 - 0.62), 1.75, f + 0.02), Vector3(0.1, 1.7, 0.05), 1, Vector3(0, 0, sx * 38.0))
			q.call(Vector3(sx * 1.1 + door_x, h * 0.5, f + 0.02), Vector3(0.12, h, 0.05))
	# The door: frame, leaf (red on one house in five) with two panels, a hood and a step.
	var leaf := 2 if v % 5 == 3 else 1
	q.call(Vector3(door_x, 1.05, f + 0.03), Vector3(1.34, 2.2, 0.08))
	q.call(Vector3(door_x, 1.0, f + 0.05), Vector3(1.0, 2.0, 0.08), leaf)
	for py in [base + 0.3, base + 0.95]:
		q.call(Vector3(door_x, py, f + 0.1), Vector3(0.6, 0.45, 0.03), 3 - leaf if leaf == 2 else 0)
	q.call(Vector3(door_x, 2.3, f + 0.2), Vector3(1.7, 0.12, 0.44), trim)
	q.call(Vector3(door_x, base * 0.5, f + 0.3), Vector3(1.5, base - 0.25, 0.5), 0)
	var shut := 2 if v % 4 == 2 else 1 if v % 4 == 0 else 0
	if tall:
		var uy := ys + 1.0 if h > 5.3 else (ys + h) * 0.5
		var xs: Array = [-w * 0.22, w * 0.22] if w > 3.8 else [0.0]
		for i in xs.size():
			win.call(xs[i], uy, fu, Vector2(0.7 if w > 3.8 else 0.9, 1.0), v % 3 == 0 and (v / 3 + i) % 2 == 0, shut)
			if h > 5.3:
				win.call(xs[i], h - 0.75, fu, Vector2(0.55, 0.55), v % 8 == i)
		win.call(w * 0.3, 1.8, f, Vector2(0.9, 0.9), v % 6 == 0)
		win.call(w * 0.2, uy, -f, Vector2(0.7, 0.9), v % 5 == 0, 0, -1.0)
		if v % 4 == 0:
			q.call(Vector3(w * 0.5 - 0.3, ys + 1.75, fu + 0.5), Vector3(0.07, 0.07, 1.0))
			q.call(Vector3(w * 0.5 - 0.3, ys + 1.05, fu + 0.62), Vector3(0.04, 1.3, 0.6), 2)
	else:
		for sx in [-1.0, 1.0]:
			win.call(sx * w * 0.3, 1.75, f, Vector2(1.0, 0.9), sx > 0.0 and v % 3 == 0, shut)
		win.call(-w * 0.2, 1.75, -f, Vector2(0.9, 0.8), false, 0, -1.0)
	if v % 5 == 4 or not tall:
		var dx := w * (0.15 if tall else -0.2)
		q.call(Vector3(dx, h + rise * 0.5, j * 0.5 + run * 0.5), Vector3(0.9, 1.0, 1.0), 0)
		t._inst(Kit.mesh("gable"), roof, t.part_xf(at, Vector3(dx, h + rise * 0.5 + 0.75, j * 0.5 + run * 0.5 + 0.05), Vector3.ZERO, Vector3(1.2, 0.5, 1.2)))
		win.call(dx, h + rise * 0.5 + 0.1, j * 0.5 + run * 0.5 + 0.5, Vector2(0.45, 0.5), v % 4 == 0)
	# The gable walls that stand free, each drawn in a frame turned to face it: the storey's band, posts and studs up
	# into the gable, one window.
	for sx in [-1.0, 1.0]:
		fr[0] = at
		if sides & (1 if sx < 0.0 else 2) == 0:
			# A joined wall shows above a lower neighbour: its corners take a post, the pale wall having no line.
			for e in ([-1.0, 1.0] if pale and tall else []):
				q.call(Vector3(sx * (w * 0.5 + 0.02), (ys + h) * 0.5, j * 0.5 + e * ((d + j) * 0.5 - 0.07)), Vector3(0.08, h - ys, 0.18))
			continue
		fr[0] = at * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO)
		var sf := w * 0.5
		var jx: float = -sx * j * 0.5
		var sy := (ys + h) * 0.5 if tall else 1.75
		if stone:
			q.call(Vector3(0, ys, sf + 0.04), Vector3(d, 0.16, 0.1), 0)
			q.call(Vector3(0, ys - 0.11, sf + 0.02), Vector3(d, 0.05, 0.05))
			win.call(0.0, sy, sf, Vector2(0.7, 1.0), v % 7 == 0, shut if v % 2 == 0 else 0)
			if tall:
				q.call(Vector3(0, h + rise * 0.45, sf + 0.16), Vector3(0.14, 0.7, 0.04))
			continue
		for e in [-1.0, 1.0]:
			q.call(Vector3(e * (f - 0.09), ys * 0.5, sf + 0.03), Vector3(0.18, ys, 0.08))
			q.call(Vector3(jx + e * run * 0.5, h + rise * 0.25, wr * 0.5 + 0.01), Vector3(0.1, rise * 0.5, 0.06))
			if tall:
				q.call(Vector3(jx + e * ((d + j) * 0.5 - 0.09), sy, sf + 0.03), Vector3(0.18, h - ys, 0.08))
				q.call(Vector3(jx + e * ((d + j) * 0.5 - 0.7), ys + 0.7, sf + 0.02), Vector3(0.1, 1.6, 0.05), 1, Vector3(0, 0, e * 35.0))
			q.call(Vector3(jx + e * (d + j) * 0.2, sy if tall else h * 0.5, sf + 0.02), Vector3(0.1, h - ys if tall else h, 0.05))
		if tall:
			q.call(Vector3(jx, ys - 0.1, sf + 0.03), Vector3(d + j, 0.22, 0.08))
		elif pale:
			q.call(Vector3(0, 1.14, sf + 0.02), Vector3(d, 0.12, 0.05))
		win.call(jx, sy, sf, Vector2(0.7, 0.9), v % 7 == 0, 0 if tall else shut)


## One block of the town's trim, standing on `bottom`: "s" the wall's stone, "w" ink (the timber's batch), "r" red cloth
## (the window's mesh, under a metre: no hull line, and no shadow).
static func put(t: Node, p: Vector2, yaw: float, size: Vector3, bottom: float, k := "s") -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size / Vector3(0.9, 0.8, 0.1) if k == "r" else size), Vector3(p.x, bottom + size.y * 0.5, p.y))
	if k == "r":
		t._inst(Kit.mesh("window"), Kit.mat("cloth_red", Color("#8E2A22")), xf, false)
	else:
		t._inst(Kit.mesh("block"), Kit.mat("wallstone", Color("#6E6A62")) if k == "s" else Kit.mat("wood", Color(0.34, 0.22, 0.12)), xf)


## On a length of the town wall (the j-th of its run): a battered foot, a string course with its line, a buttress or a slit.
static func wall(t: Node, p: Vector2, yaw: float, length: float, y: float, j: int) -> void:
	put(t, p, yaw, Vector3(length, 0.6, 1.6), y)
	put(t, p, yaw, Vector3(length, 0.16, 1.4), y + 2.9)
	if j % 2 == 0:
		put(t, p, yaw, Vector3(1.0, 2.9, 2.0), y)
	else:
		put(t, p, yaw, Vector3(0.14, 1.1, 1.24), y + 1.3, "w")
	put(t, p, yaw, Vector3(length, 0.06, 1.44), y + 2.84, "w")
	put(t, p, yaw, Vector3(length, 0.05, 1.24), y + 3.57, "w")


## The keep's black spire, a slit of red between the battlements and a torn hem.
## Use the same two batches on both sides of the gate and at the keep.
static func _standard(t: Node, p: Vector2, yaw: float, y: float, height: float) -> void:
	var across := Vector2(cos(yaw), -sin(yaw))
	put(t, p, yaw, Vector3(1.04, height, 0.06), y, "r")
	put(t, p, yaw, Vector3(1.22, 0.09, 0.14), y + height - 0.05, "w")
	put(t, p, yaw, Vector3(1.04, 0.07, 0.106), y + 0.21, "w")
	var base := y + height * 0.32
	put(t, p, yaw, Vector3(0.56, 0.16, 0.12), base, "w")
	for side in [-1.0, 1.0]:
		put(t, p + across * (0.18 * side), yaw, Vector3(0.13, height * 0.31, 0.12), base, "w")
		put(t, p + across * (0.32 * side), yaw, Vector3(0.4, 0.27 + 0.1 * side, 0.06), y - 0.27 - 0.1 * side, "r")
	put(t, p, yaw, Vector3(0.14, height * 0.32, 0.12), base + height * 0.12, "w")


## On a gate tower at angle `a` of the ring: a foot, corner merlons, a line under the cap, slits and two red banners.
static func tower(t: Node, q: Vector2, a: float, qy: float) -> void:
	var out := Vector2(cos(a), sin(a))
	put(t, q, -a, Vector3(3.4, 0.8, 3.4), qy)
	for c in [Vector2(1.4, 1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(-1.4, -1.4)]:
		put(t, q + out * c.x + out.orthogonal() * c.y, -a, Vector3(0.8, 0.8, 0.8), qy + 7.1)
	put(t, q, -a, Vector3(3.66, 0.08, 3.66), qy + 6.42, "w")
	put(t, q, -a, Vector3(0.16, 1.3, 3.06), qy + 3.6, "w")
	for side in [-1.52, 1.52]:
		_standard(t, q + out * side, -a + PI * 0.5, qy + 3.0, 2.8)


## On the keep: foot, string course, merlons along the curtain and on the towers, slits, the gate's head and banners.
static func keep(t: Node, k: Vector2, ky: float) -> void:
	put(t, k, 0.0, Vector3(11.5, 0.9, 11.5), ky)
	put(t, k, 0.0, Vector3(11.3, 0.3, 11.3), ky + 7.1)
	put(t, k + Vector2(0, 5.6), 0.0, Vector3(3.0, 0.5, 0.5), ky + 3.7)
	put(t, k, 0.0, Vector3(11.34, 0.08, 11.34), ky + 7.02, "w")
	for x in [-3.0, -1.0, 1.0, 3.0]:
		for side in [-5.2, 5.2]:
			put(t, k + Vector2(x, side), 0.0, Vector3(1.0, 0.9, 0.6), ky + 8.0)
			put(t, k + Vector2(side, x), 0.0, Vector3(0.6, 0.9, 1.0), ky + 8.0)
	for x in [-2.7, 2.7]:
		put(t, k + Vector2(x, 5.5), 0.0, Vector3(0.3, 1.7, 0.1), ky + 4.4, "w")
		_standard(t, k + Vector2(x * 2.04, 7.12), 0.0, ky + 4.6, 4.6)
	for c in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		put(t, k + c * 5.5, 0.0, Vector3(3.6, 1.1, 3.6), ky)
		put(t, k + c * 5.5, 0.0, Vector3(3.86, 0.08, 3.86), ky + 10.42, "w")
		put(t, k + c * 5.5, 0.0, Vector3(0.16, 1.4, 3.26), ky + 6.3 + c.x, "w")
		put(t, k + c * 5.5, 0.0, Vector3(3.26, 1.4, 0.16), ky + 6.3 - c.y, "w")
		for m in [Vector2(1.45, 1.45), Vector2(1.45, -1.45), Vector2(-1.45, 1.45), Vector2(-1.45, -1.45)]:
			put(t, k + c * 5.5 + m, 0.0, Vector3(0.9, 0.9, 0.9), ky + 11.1)


## TRIM's rows in the chunk `rect`, placed as overworld_places.gd places TOWN_BLOCKS.
static func trim(t: Node, rect: Rect2) -> void:
	for b in TRIM:
		var p: Vector2 = b[0]
		var k: String = b[3]
		if rect.has_point(Land.BASIN if "a" in k else p):
			put(t, p, 0.0, b[1], float(b[2]) + (0.0 if "a" in k else Land.walk_height(p.x, p.y)), k[0])
