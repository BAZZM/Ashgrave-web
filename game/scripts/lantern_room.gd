extends Node3D

signal changed  # something the page draws has just been turned over

const POCKETS := [0,32,15,19,4,21,2,25,17,34,6,27,13,36,11,30,8,23,10,5,24,16,33,1,20,14,31,9,22,18,29,7,28,12,35,3,26]
const RED := [1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36]
const Mats := preload("res://scripts/mats.gd")
const Look := preload("res://scripts/look.gd")
const BRASS := "c88a42"
const DARK := "2d1920"
const PLANKS := ["6e4630", "5f3b2a"]
const INDIGO := "2c3557"  # the panels under the windows
const POST := "7c2820"
const MAT := "6f6b4c"  # the straw mat under the table: lighter than the clothes that sit on it
const WOOD := "7a3526"  # the table's rim
var mats := {}
var cam := Camera3D.new()
var poker := Node3D.new()
var wheel := Node3D.new()
var rotor := Node3D.new()
var ball: MeshInstance3D
const SPIN := 4.4  # seconds from the last bet to the ball at rest
const OVAL := 0.86  # where a ball lies, and TRACK where it runs
const TRACK := 1.13
var orbit := 0.0
var tilt := 0.0
var near := 0.0  # 0 behind the Heir's chair, 1 leaning over the table; `_near` follows it
var _near := 0.0
var _orbit := 0.0
var _tilt := 0.0
var play: Node3D  # lantern_play.gd: the cards and chips
var people := []  # seated.gd, by place
var angle := 0.0
var start_angle := 0.0
var spin_time := 0.0
var lamps := []
var opposite: Node3D
var visitor := false
var time := 0.0
var rich: Node3D  # land/lantern_rich.gd: what else a desktop shows of the room, or none

## Something of the house that only the desktop tier has (the land's pack), or null.
static func extra(part: String) -> Object:
	var path := "res://land/%s.gd" % part
	Run.Quality.land()
	return load(path).new() if not Look.lean() and ResourceLoader.exists(path) else null

## The room's own colours in the look's light (Mats), each written as drawn: the look's ramp would turn wood to slate.
func material(hex: String) -> StandardMaterial3D:
	if not mats.has(hex):
		var mat := Mats.fresh({"roughness": 1.0} if hex != BRASS else {"metallic": 0.6, "roughness": 0.35})
		if hex in ["ffbd62","ffe4ae","89acc2","fbe4b3","546f90"]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(hex)
		mats[hex] = mat
	return mats[hex]

func obj(root, mesh: Mesh, at: Vector3, tint: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.material_override = material(tint)
	root.add_child(n)
	return n

func box(root, at: Vector3, dims: Vector3, tint: String) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = dims
	return obj(root,m,at,tint)

func disc(root, at: Vector3, r: float, h: float, tint: String, sides := 48) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = sides
	return obj(root,m,at,tint)

func stones() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/waystone.json"))
	var vertices := PackedVector3Array()
	for v in data.vertices:
		vertices.append(Vector3(v[0],v[1],v[2]))
	var m := ArrayMesh.new()
	for lit in [false,true]:  # the stone, then its light: one flat colour, as every fire of the look is
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f in data.faces:
			var tint := Color(data.palette[int(f[3])])
			if lit != (tint.r > 0.95):
				continue
			var a := vertices[int(f[0])]
			var b := vertices[int(f[1])]
			var c := vertices[int(f[2])]
			st.set_normal((c-a).cross(b-a).normalized())
			st.set_color(tint)
			for v in [a,b,c]:
				st.add_vertex(v)
		st.commit(m)
		m.surface_set_material(m.get_surface_count()-1,Mats.fresh({"vertex_color_use_as_albedo": true, "vertex_color_is_srgb": true, "cull_mode": BaseMaterial3D.CULL_DISABLED,
			"shading_mode": BaseMaterial3D.SHADING_MODE_UNSHADED if lit else BaseMaterial3D.SHADING_MODE_PER_PIXEL}))
	for side in [-1,1]:
		var n := MeshInstance3D.new()
		n.mesh = m
		n.position = Vector3(2.9*side,0,-2.8)
		add_child(n)

## In the cel look lamps light nothing (Look._ink), so without this the whole room was in its shadow tone. From the upper
## left and in front, as on the land, and it stays there when the view is turned.
func _key() -> void:
	var key := DirectionalLight3D.new()
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 12.0
	Run.quality_tune_light(key)
	key.light_color = Color("ffe8c5")
	key.light_energy = Look.CEL_KEY*(1.0 if key.shadow_enabled else Look.CEL_UNSHADOWED)
	key.shadow_blur = 0.0
	key.shadow_bias = 0.05
	key.shadow_normal_bias = 1.5
	add_child(key)
	key.look_at_from_position(Vector3(-0.75,1.24,0.58),Vector3.ZERO)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("142440")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1eafa")
	env.ambient_light_energy = 0.42 if Mats.cel() else 0.78
	cam.environment = env
	if Mats.cel():
		_key()
	add_child(cam)
	cam.current = true
	add_child(poker)
	add_child(wheel)
	wheel.add_child(rotor)
	for i in range(-12,13):
		box(self,Vector3(i*0.46,-0.065,0),Vector3(0.453,0.12,12),PLANKS[absi(i)%2])
	var ink = load("res://scripts/lantern_ink.gd").new()
	var screen: Mesh = ink.window()
	for i in range(-2,3):
		var wall := Node3D.new()
		add_child(wall)
		wall.rotation.y = i*PI/2.5
		wall.position = wall.transform.basis.z * -4.9
		box(wall,Vector3(0,2.5,0),Vector3(7.3,5,0.2),INDIGO)
		var landscape := MeshInstance3D.new()
		landscape.mesh = screen
		landscape.position.z = 0.13
		wall.add_child(landscape)
		for j in range(-11,12):
			if abs(j)<4 or j%2:
				continue
			box(wall,Vector3(j*0.3,2.25,0.18),Vector3(0.035,2.7,0.07),DARK)
		for y in [0.96,1.34,3.36,3.64]:
			box(wall,Vector3(0,y,0.22),Vector3(7.3,0.075,0.12),DARK)
		for x in [-3.25,-1.2,1.2,3.25]:
			box(wall,Vector3(x,2.4,0.27),Vector3(0.19,4.8,0.26),POST)
			box(wall,Vector3(x,1,0.28),Vector3(0.22,0.1,0.3),BRASS)
		for x in [-2.6,-1.95,1.95,2.6]:
			var y := 2.51 if absf(x)>2 else 2.88
			disc(wall,Vector3(x,y+1,0.7),0.015,2,DARK,6)
			disc(wall,Vector3(x,y,0.7),0.21,0.62,"ffbd62",12)
			for dy in [-0.31,-0.24,0.24,0.31]:
				disc(wall,Vector3(x,y+dy,0.7),0.224,0.044 if absf(dy)>0.3 else 0.012,"862a20",12)
			disc(wall,Vector3(x,y-0.5,0.7),0.05,0.35,"b32622",6)
		for part in wall.get_children():
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the key light comes from outside them
	var moon := disc(self,Vector3(0,2.58,-4.68),0.58,0.06,"ffe4ae")
	moon.rotation.x = PI/2
	stones()
	for p in [Vector3(-2.6,2.25,-2.2),Vector3(2.6,2.25,-2.2),Vector3(0,3.4,0.8)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color("ffc27a") if p.x else Color("ffe8c8")
		l.omni_range = 5
		l.light_energy = 2.6
		lamps.append(l)
		add_child(l)
	disc(self,Vector3.UP*0.02,2.75,0.025,"882b2b")
	disc(self,Vector3.UP*0.04,2.64,0.02,BRASS)
	disc(self,Vector3.UP*0.055,2.6,0.02,MAT)
	disc(self,Vector3.UP*0.41,0.6,0.73,DARK)
	disc(self,Vector3.UP*0.69,1.46,0.15,DARK)
	disc(self,Vector3.UP*0.76,1.47,0.04,BRASS)
	disc(self,Vector3.UP*0.79,1.45,0.04,WOOD)
	disc(self,Vector3.UP*0.816,1.31,0.02,BRASS)
	disc(self,Vector3.UP*0.824,1.29,0.02,"13504a")
	var inlay := MeshInstance3D.new()
	inlay.mesh = ink.felt()
	inlay.position.y = 0.837
	inlay.rotation.x = -PI/2
	inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poker.add_child(inlay)
	for i in 4:
		var radial := Vector3.BACK.rotated(Vector3.UP,i*PI/2)
		var seat := radial*1.79
		disc(self,seat+Vector3.UP*0.27,0.26,0.43,DARK,12)
		disc(self,seat+Vector3.UP*0.49,0.31,0.08,"862a20",16)
		var player = load("res://scripts/seated.gd").seat(self,seat+Vector3.UP*0.06,Vector3.ZERO,i)
		people.append(player)
		if i==2:
			opposite = player
	play = load("res://scripts/lantern_play.gd").new()
	play.room = self
	play.seats = people
	poker.add_child(play)
	_make_wheel()
	rich = extra("lantern_rich")
	if rich:
		rich.dress(self)
	see(false)

func visitor_seat(gear: Dictionary) -> void:
	if visitor==bool(gear.size()):
		return
	visitor = not gear.is_empty()
	var point := opposite.position
	opposite.queue_free()
	opposite = load("res://scripts/seated.gd").seat(self,point,Vector3.ZERO,2,gear)
	people[2] = opposite

func _make_wheel() -> void:
	disc(wheel,Vector3.UP*0.92,1.25,0.15,BRASS)
	disc(wheel,Vector3.UP,1.2,0.08,DARK)
	for i in 37:
		var pivot := Node3D.new()
		rotor.add_child(pivot)
		pivot.rotation.y = TAU*i/37
		var n: int = POCKETS[i]
		box(pivot,Vector3(0,1.05,0.93),Vector3(0.15,0.04,0.42),"138658" if not n else ("c53033" if n in RED else "111625"))
		var label := Label3D.new()
		label.text = str(n)
		label.font_size = 36
		label.pixel_size = 0.0026
		label.position = Vector3(0,1.08,1.015)
		label.rotation.x = -PI/2
		pivot.add_child(label)
	disc(wheel,Vector3.UP*1.07,0.77,0.08,BRASS)
	disc(wheel,Vector3.UP*1.11,0.71,0.08,"782b21")
	disc(wheel,Vector3.UP*1.18,0.28,0.18,BRASS)
	box(rotor,Vector3.UP*1.3,Vector3(0.85,0.05,0.07),BRASS)
	box(rotor,Vector3.UP*1.3,Vector3(0.07,0.05,0.85),BRASS)
	var track := TorusMesh.new()  # the raised edge the ball runs along
	track.inner_radius = 1.17
	track.outer_radius = 1.25
	track.rings = 48
	track.ring_segments = 6
	obj(wheel,track,Vector3.UP*1.1,BRASS)
	var sphere := SphereMesh.new()
	sphere.radius = 0.061
	sphere.height = 0.122
	ball = obj(wheel,sphere,Vector3(0,1.13,0.86),"ffe4ae")

func see(is_wheel: bool, lobby := false) -> void:
	wheel.visible = is_wheel
	poker.visible = not is_wheel
	for seat in get_children():  # hands before the cards, or back on the rim, clear of the wheel
		if "rest_at" in seat:
			seat.rest_at = Vector3(0.2,0.75,-0.35) if is_wheel else Vector3(0.2,0.774,-0.41)
	orbit = 0
	tilt = 0
	near = 0
	_near = 0
	if rich:
		rich.see("bets" if is_wheel else ("lobby" if lobby else "seat"))
		return
	_view()

## Drag: round the table and up or down. The wheel, or LEAN IN: from behind the Heir's shoulder to over the cards.
func turn(by: Vector2) -> void:
	orbit = clampf(orbit-by.x*0.005,-1.1,1.1)
	tilt = clampf(tilt+by.y*0.004,-0.35,0.45)

func zoom(by: float) -> void:
	near = clampf(near-by,0,1)

func lean(on: bool) -> void:
	near = 1.0 if on else 0.0
	orbit = 0
	tilt = 0

func leaning() -> bool:
	return near>0.5

func _view() -> void:
	if rich:
		return
	cam.fov = 46
	if wheel.visible:
		cam.position = Vector3(2.04,5.65,1.9)
		cam.look_at(Vector3(2.04,1.09,0))
		return
	_orbit = orbit
	_tilt = tilt
	_place()

## Sitting back, the eye is above the Heir's left shoulder, so that the hood hides neither the board nor the face opposite.
func _place() -> void:
	var t := smoothstep(0.0,1.0,_near)
	var from := Vector3(-0.85,3.15,4.0).lerp(Vector3(0,2.62,1.5),t)
	var at := Vector3(0.1,0.92,0.1).lerp(Vector3(0,0.93,-0.12),t)
	from.y += _tilt*2.6*(1.0-0.6*t)
	cam.position = from.rotated(Vector3.UP,_orbit)
	cam.look_at(at)

var _from := 0.0
var _turns := 0.0
var _home := 0.0  # the pocket's own angle on the rotor
var _contact := -1

func spin(n: int) -> void:
	spin_time = SPIN
	_contact = -1
	_home = TAU*POCKETS.find(n)/37.0
	_from = rotor.rotation.y
	_turns = TAU*(1.4+randf()*0.5)
	start_angle = angle
	Sfx.ui("whoosh",-17.0)
	if rich:
		rich.see("spin")
	for one in people:
		one.glance(Vector3(0,1.1,0),SPIN+1.5)

## The rotor turns one way and slows, the ball runs the other way on its track, drops at two thirds, hops between the
## pockets and lies in its own, turning with it. The pocket was settled before the first frame of this.
func _wheel_step(dt: float) -> void:
	if spin_time<=0:
		rotor.rotation.y += dt*0.25
		_lie()
		return
	spin_time = maxf(0,spin_time-dt)
	var t := 1.0-spin_time/SPIN
	var slow := 1.0-pow(1.0-t,2.2)
	rotor.rotation.y = _from+_turns*slow+dt*0.25
	var rest := rotor.rotation.y+_home
	if not spin_time:
		_lie()
		Sfx.ui("ui_click",-8.0)
		return
	# How far it still has to run, backwards, to the pocket: whole turns, gone at t = 0.88.
	var left := pow(maxf(1.0-t/0.88,0.0),1.7)
	angle = rest+left*(TAU*5.0+fposmod(start_angle-rest,TAU))
	var fall := smoothstep(0.58,0.80,t)
	var hop := 0.0
	if t>0.70 and t<0.92:
		var h := (t-0.70)/0.22
		hop = absf(sin(h*PI*3.0))*0.11*(1.0-h)
	# The drop and each low point of the three hops. Skip missed contacts after a stall.
	if t>=0.70:
		var contact := mini(3,int((t-0.70)*3.0/0.22))
		if contact>_contact:
			_contact = contact
			Sfx.ui("ui_click",-13.0-2.0*contact)
	var out := lerpf(TRACK,OVAL,fall)+hop*0.5
	ball.position = Vector3(sin(angle)*out,lerpf(1.24,1.135,fall)+hop,cos(angle)*out)

func _lie() -> void:
	angle = rotor.rotation.y+_home
	ball.position = Vector3(sin(angle)*OVAL,1.135,cos(angle)*OVAL)

func _process(dt: float) -> void:
	time += dt
	lamps[0].light_energy = 2.6+0.19*sin(time*7)
	if wheel.visible:
		_wheel_step(dt)
	elif not rich and absf(_near-near)+absf(_orbit-orbit)+absf(_tilt-tilt)>0.0005:
		var k := 1.0-exp(-dt*9.0)
		_near = lerpf(_near,near,k)
		_orbit = lerpf(_orbit,orbit,k)
		_tilt = lerpf(_tilt,tilt,k)
		_place()
