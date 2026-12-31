extends Node3D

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
var orbit := 0.0
var angle := 0.0
var start_angle := 0.0
var end_angle := 0.0
var spin_time := 0.0
var lamps := []
var opposite: Node3D
var visitor := false
var time := 0.0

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
		if i==2:
			opposite = player
		for j in [-1,1]:
			var card := box(poker,radial*1.02+radial.cross(Vector3.UP)*0.09*j+Vector3.UP*0.85,Vector3(0.16,0.012,0.23),"fbe4b3")
			card.rotation.y = i*PI/2+j*0.12
			box(card,Vector3.UP*0.009,Vector3(0.14,0.008,0.21),"982d34")
		for j in 3:
			var chips := radial*0.94+radial.cross(Vector3.UP)*(0.37+j*0.12)
			disc(poker,chips+Vector3.UP*(0.88+j*0.03),0.056,0.09+0.06*j,[BRASS,"c13731","efe7be"][j],10)
	_make_wheel()
	see(false)

func visitor_seat(gear: Dictionary) -> void:
	if visitor==bool(gear.size()):
		return
	visitor = not gear.is_empty()
	var point := opposite.position
	opposite.queue_free()
	opposite = load("res://scripts/seated.gd").seat(self,point,Vector3.ZERO,2,gear)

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
	var sphere := SphereMesh.new()
	sphere.radius = 0.061
	sphere.height = 0.122
	ball = obj(wheel,sphere,Vector3(0,1.13,0.86),"ffe4ae")

func see(is_wheel: bool) -> void:
	wheel.visible = is_wheel
	poker.visible = not is_wheel
	for seat in get_children():  # hands before the cards, or back on the rim, clear of the wheel
		if "rest_at" in seat:
			seat.rest_at = Vector3(0.2,0.75,-0.35) if is_wheel else Vector3(0.2,0.774,-0.41)
	orbit = 0
	_view()

func _view() -> void:
	cam.fov = 46
	cam.position = Vector3(2.04,5.65,1.9) if wheel.visible else Vector3(0,2.72,4.48).rotated(Vector3.UP,orbit)
	cam.look_at(Vector3(2.04,1.09,0) if wheel.visible else Vector3(0,1.22,0))

func spin(n: int) -> void:
	spin_time = 3.4
	start_angle = angle
	end_angle = TAU*(4.0+POCKETS.find(n)/37.0)

func _process(dt: float) -> void:
	time += dt
	lamps[0].light_energy = 2.6+0.19*sin(time*7)
	if spin_time>0:
		spin_time = maxf(0,spin_time-dt)
		var t := pow(spin_time/3.4,2)
		angle = lerpf(end_angle,start_angle,t)
		rotor.rotation.y = TAU*t*2
		ball.position = Vector3(sin(angle)*(0.86+0.25*t),1.135+0.1*t,cos(angle)*(0.86+0.25*t))
		if not spin_time:
			angle = fposmod(angle,TAU)
