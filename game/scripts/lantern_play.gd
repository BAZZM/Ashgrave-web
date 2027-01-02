extends Node3D
## What lies on the hold'em table and moves there: cards dealt round and turned over, chips pushed out, swept into the pot and
## paid out of it, the dealer's button, and what the people sitting there make of it. It decides nothing: show_hand() is given
## the rules' state (holdem.gd) after every change and plays the difference. Places are the room's: 0 is this player, clockwise.

const TOP := 0.85
const RANKS := ["2","3","4","5","6","7","8","9","10","J","Q","K","A"]
const CHIP := [[25,"efe7be"],[5,"c13731"],[1,"c88a42"]]
const HOLE := Vector2(0.15,0.21)
const BOARD := Vector2(0.19,0.27)
var room: Node3D
var feel: Node3D  # land/lantern_feel.gd on a desktop: the tokens, and what they all make of it
var seats: Array = []  # by place, seated.gd
var hand := []  # [two cards] by place
var out := []  # the board's cards
var piles := []  # chips in front of each place: {node, n}
var bets := []
var pot: Dictionary
var button: MeshInstance3D
var light: MeshInstance3D
var turned := [false,false,false,false]  # whose cards are face up
var _suits: Array = []
var _was := {}
var _meshes := {}


func _ready() -> void:
	for i in 4:
		hand.append([])
		piles.append(_pile(_spot(i,0.96,0.42),-1))
		bets.append(_pile(_spot(i,0.60,0.06),0))
		_fill(piles[i],20)
	pot = _pile(Vector3(0,TOP,-0.4),0)
	button = room.disc(self,_spot(0,0.72,0.34),0.06,0.02,"fff5dc",20)
	light = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.225
	ring.outer_radius = 0.25
	ring.rings = 24
	ring.ring_segments = 4
	light.mesh = ring
	light.scale = Vector3(1,0.12,1)
	light.material_override = room.material("89acc2")
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.hide()
	add_child(light)


func _way(i: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP,i*PI/2)


## `near` from the middle towards place i, `side` to that person's right.
func _spot(i: int, near: float, side: float) -> Vector3:
	return _way(i)*near-_way(i).cross(Vector3.UP)*side+Vector3.UP*TOP


# ---- chips: one tall drum a colour, scaled to the number, so a stack of eighty costs three meshes

func _pile(at: Vector3, n: int) -> Dictionary:
	var p := {"node":Node3D.new(),"n":n,"home":at}
	p.node.position = at
	add_child(p.node)
	for k in 3:
		var c: MeshInstance3D = room.disc(p.node,Vector3.ZERO,0.05,1.0,CHIP[k][1],12)
		c.hide()
	return p


func _fill(p: Dictionary, n: int) -> void:
	if p.n==n:
		return
	p.n = n
	if feel:
		feel.stack(p)
		return
	var left := n
	for k in 3:
		var count: int = left/int(CHIP[k][0])
		if k<2 and count and left-count*CHIP[k][0]<2 and n>=CHIP[k][0]*2:
			count -= 1  # always some small ones to bet with
		left -= count*int(CHIP[k][0])
		var c: MeshInstance3D = p.node.get_child(k)
		c.visible = count>0
		var h := count*0.028
		c.scale.y = maxf(h,0.001)
		c.position = Vector3((k-1)*0.108,h/2,0.03 if k==1 else 0.0)


## `n` chips go from one pile to another: a small pile of their own on the way.
func _push(from: Dictionary, to: Dictionary, n: int, wait: float, then: Callable) -> void:
	if n<=0:
		return
	if feel:
		feel.throw(from,to,n,wait,then)
		return
	var p := _pile(from.node.position,0)
	_fill(p,n)
	p.node.hide()
	var t := create_tween()
	t.tween_interval(wait)
	t.tween_callback(func(): p.node.show(); Sfx.ui("coin",-16.0))
	t.tween_property(p.node,"position",to.node.position,0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func(): p.node.queue_free(); then.call())


# ---- cards

func _mesh(size: Vector2) -> BoxMesh:
	if not _meshes.has(size):
		var m := BoxMesh.new()
		m.size = Vector3(size.x,0.008,size.y)
		_meshes[size] = m
	return _meshes[size]


## A card lying face down. Its face is put on when it is turned (`_face`), and nobody's is known here before the rules show it.
func _card(size: Vector2, at: Vector3, yaw: float) -> Node3D:
	var c := Node3D.new()
	add_child(c)
	c.position = at
	c.rotation.y = yaw
	c.set_meta("size",size)
	room.obj(c,_mesh(size),Vector3.ZERO,"fbe4b3")
	var back: MeshInstance3D = room.obj(c,_mesh(size-Vector2(0.022,0.022)),Vector3.UP*0.003,"982d34")
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


func _face(c: Node3D, id: int) -> void:
	if c.has_meta("id"):
		return
	c.set_meta("id",id)
	var size: Vector2 = c.get_meta("size")
	var red := floori(id/13.0) in [1,2]
	var side := Node3D.new()  # the under side, seen once the card is over
	side.rotation.z = PI
	side.position.y = -0.0048
	c.add_child(side)
	var label := Label3D.new()
	label.text = RANKS[id%13]
	label.font_size = 36  # the wheel's: a new size is a new atlas
	label.outline_size = 0
	label.pixel_size = size.x*0.0155
	label.modulate = Color("bf243f") if red else Color("182837")
	label.position = Vector3(0,0.0012,-size.y*0.19)
	label.rotation.x = -PI/2
	side.add_child(label)
	var mark: MeshInstance3D = room.obj(side,_suit(floori(id/13.0)),Vector3(0,0.0012,size.y*0.24),"bf243f" if red else "182837")
	mark.scale = Vector3.ONE*size.x*0.24
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The suit's shape, one unit across, flat.
func _suit(n: int) -> Mesh:
	if _suits.is_empty():
		_suits = [null,null,null,null]
	if _suits[n]:
		return _suits[n]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var tri := func(a: Vector2, b: Vector2, c: Vector2) -> void:
		if (b-a).cross(c-a)<0:
			var t := b
			b = c
			c = t
		for v: Vector2 in [a,b,c]:
			st.add_vertex(Vector3(v.x,0,v.y))
	var dot := func(at: Vector2, r: float) -> void:
		for i in 14:
			tri.call(at,at+Vector2.from_angle(TAU*i/14)*r,at+Vector2.from_angle(TAU*(i+1)/14)*r)
	match n:
		0:
			for p in [Vector2(0,-0.55),Vector2(-0.6,0.25),Vector2(0.6,0.25)]:
				dot.call(p,0.52)
		1:
			tri.call(Vector2(0,-1.15),Vector2(0.85,0),Vector2(-0.85,0))
			tri.call(Vector2(0,1.15),Vector2(0.85,0),Vector2(-0.85,0))
		_:
			var up := 1.0 if n==2 else -1.0
			for side in [-1,1]:
				dot.call(Vector2(0.47*side,-0.38*up),0.54)
			tri.call(Vector2(-0.97,-0.1*up),Vector2(0.97,-0.1*up),Vector2(0,1.12*up))
	if n in [0,3]:
		tri.call(Vector2(0,0.1),Vector2(0.4,1.2),Vector2(-0.4,1.2))
	_suits[n] = st.commit()
	return _suits[n]


func _turn(c: Node3D, id: int, wait: float) -> void:
	if c.has_meta("id"):
		return
	_face(c,id)
	var y := c.position.y
	var t: Tween = c.create_tween()  # goes with the card if the table is cleared first
	t.tween_interval(wait)
	t.tween_callback(func(): Sfx.ui("ui_click",-18.0))
	t.tween_property(c,"position:y",y+0.16,0.13).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(c,"rotation:z",PI,0.26)
	t.tween_property(c,"position:y",y+0.004,0.12).set_ease(Tween.EASE_IN)


func _fly(c: Node3D, to: Vector3, wait: float) -> void:
	c.hide()
	var spin := c.rotation.y
	c.rotation.y = spin-2.4
	var t: Tween = c.create_tween()  # goes with the card if the table is cleared first
	t.tween_interval(wait)
	t.tween_callback(func(): c.show(); Sfx.ui("whoosh",-26.0))
	t.tween_property(c,"position",to,0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(c,"rotation:y",spin,0.26)


func _clear() -> void:
	for pair in hand:
		for c in pair:
			c.queue_free()
		pair.clear()
	for c in out:
		c.queue_free()
	out.clear()
	turned.fill(false)


## Whether place i's cards have been turned over: the page draws them only then.
func shown(i: int) -> bool:
	return turned[i]


func show_hand(g, seat: int) -> void:
	var place := func(i: int) -> int: return posmod(i-seat,4)
	var fresh: bool = _was.is_empty() or _was.street==4 or g.street<_was.street
	var before := {"bets":[0,0,0,0],"street":0,"folded":[false,false,false,false],"stacks":[],"board":0} if fresh else _was
	var deck := _spot(place.call(g.dealer),0.55,0.0)+Vector3.UP*0.06
	var wait := 0.0
	if fresh:
		_clear()
		_fill(pot,0)
		for i in 4:
			_fill(bets[i],0)
			_fill(piles[i],int(g.stacks[(i+seat)%4])+int(g.paid[(i+seat)%4]) if g.street!=4 else int(g.stacks[(i+seat)%4]))
		var move := create_tween()
		move.tween_property(button,"position",_spot(place.call(g.dealer),0.74,0.33)+Vector3.UP*0.01,0.4).set_trans(Tween.TRANS_CUBIC)
		for round_index in 2:
			for n in range(1,5):
				var p: int = place.call((g.dealer+n)%4)
				if g.folded[(g.dealer+n)%4]:
					continue
				var side := -0.09+0.18*round_index
				var c := _card(HOLE,deck,p*PI/2+side*1.2)
				_fly(c,_spot(p,1.03,side),wait)
				hand[p].append(c)
				wait += 0.075
	# Chips: what each seat added goes out in front of it; at the end of a street all of it goes to the middle.
	var swept: bool = g.street!=before.street
	for i in 4:
		var p: int = place.call(i)
		var paid_before: int = 0 if fresh else _was.paid[i]
		var added: int = g.paid[i]-paid_before
		if added>0:
			_fill(piles[p],maxi(piles[p].n-added,0))
			var had: int = bets[p].n
			_push(piles[p],bets[p],added,wait,func(): _fill(bets[p],had+added) if bets[p].n==had else null)
			seats[p].reach()
		if g.folded[i] and not before.folded[i] and hand[p]:
			for c in hand[p]:
				var t: Tween = c.create_tween()
				t.tween_property(c,"position",Vector3(-0.45,TOP,-0.12)+_way(p)*0.1,0.32).set_ease(Tween.EASE_IN)
				t.tween_callback(c.hide)
			seats[p].react("fold")
	if swept and not fresh:
		wait += 0.42
		var total := 0
		for i in 4:
			total += g.paid[i]
			var p: int = place.call(i)
			var n: int = int(_was.bets[i])+int(g.paid[i])-int(_was.paid[i])
			_push(bets[p],pot,n,wait,func(): pass)
			create_tween().tween_callback(_fill.bind(bets[p],0)).set_delay(wait)
		create_tween().tween_callback(_fill.bind(pot,total)).set_delay(wait+0.34)
		wait += 0.4
	for i in range(out.size(),g.board.size()):
		var at := Vector3((i-2)*0.215,TOP,-0.1)
		var c := _card(BOARD,deck,0.0)
		_fly(c,at,wait)
		_turn(c,g.board[i],wait+0.3)
		out.append(c)
		wait += 0.16
	if out.size()>before.get("board",0):
		for s in seats:
			s.glance(Vector3(0,TOP,0),1.6)
		wait += 0.3
	light.visible = g.actor>=0
	if g.actor>=0:
		var p: int = place.call(g.actor)
		light.position = _spot(p,1.03,0)-Vector3.UP*0.004
		for i in 4:
			if i!=p:
				seats[i].glance(seats[p].position+Vector3.UP*0.95,2.4)
	if g.street==4 and not fresh:
		_finish(g,seat,wait,place)
	if feel:
		feel.told(g,seat,before,fresh)
	_was = {"bets":g.bets.duplicate(),"street":g.street,"folded":g.folded.duplicate(),"paid":g.paid.duplicate(),"board":g.board.size()}


## Hands are shown in their order, then the pot goes to whoever won it.
func _finish(g, seat: int, wait: float, place: Callable) -> void:
	if g.showdown:
		for i in g.order if g.order else range(4).filter(func(i): return not g.folded[i]):
			var p: int = place.call(i)
			for k in hand[p].size():
				_turn(hand[p][k],g.holes[i][k],wait+k*0.08)
			create_tween().tween_callback(func(): turned[p] = true; room.changed.emit()).set_delay(wait+0.2)
			wait += 0.38
	for i in 4:
		var p: int = place.call(i)
		var got: int = g.stacks[i]-piles[p].n
		if got>0:
			_push(pot,piles[p],got,wait+0.2,func(): _fill(piles[p],int(g.stacks[i])))
			# Its own unmatched chips coming back are no win.
			create_tween().tween_callback(seats[p].react.bind("win" if got>g.paid[i] else "even")).set_delay(wait+0.3)
		elif not g.folded[i] and g.paid[i]>0:
			create_tween().tween_callback(seats[p].react.bind("lose")).set_delay(wait+0.3)
	create_tween().tween_callback(_fill.bind(pot,0)).set_delay(wait+0.2)
