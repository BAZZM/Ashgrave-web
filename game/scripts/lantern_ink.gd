extends RefCounted
## One unlit print for each window, one for the inlaid table.
## Artwork is generated once on entry. No texture downloads or per-frame work.
var st := SurfaceTool.new()

func _begin() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish() -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	st.set_material(mat)
	return st.commit()

func _point(v: Vector2, z: float, ink: String) -> void:
	st.set_color(Color(ink).lerp(Color(ink).srgb_to_linear(),0.52))
	st.add_vertex(Vector3(v.x,v.y,z))

func _poly(a: Vector2,b: Vector2,c: Vector2,z: float,ink: String) -> void:
	for pt in [a,b,c]:
		_point(pt,z,ink)

func _line(a: Vector2,b: Vector2,width: float,z: float,ink: String) -> void:
	var normal := (b-a).orthogonal().normalized()*width*0.5
	_poly(a+normal,b+normal,b-normal,z,ink)
	_poly(a+normal,b-normal,a-normal,z,ink)

func _ring(p: Vector2, r: float, width: float, z: float, ink: String, count := 80) -> void:
	for i in count:
		_line(p+Vector2.from_angle(i*TAU/count)*r,p+Vector2.from_angle((i+1)*TAU/count)*r,width,z,ink)

func _pine(p: Vector2,s: float,z: float,ink: String) -> void:
	var top := p+Vector2(0.04,s)
	_poly(p-Vector2(0.026,0),top,p+Vector2(0.026,0),z,ink)
	for i in 5:
		var t := top.lerp(p,0.13*i)
		var w := s*(0.084+i*0.031)
		_poly(t,t+Vector2(-w,-s*0.25),t+Vector2(w,-s*0.21),z,ink)

func window() -> Mesh:
	_begin()
	for v in [Vector2(-3.5,1),Vector2(3.5,1),Vector2(3.5,3.65),Vector2(-3.5,1),Vector2(3.5,3.65),Vector2(-3.5,3.65)]:
		_point(v,0.0,"c79477" if v.y<2 else "203454")
	# A passing flight of cranes and two receding mountain ranges.
	for k in 2:
		var prev := Vector2(-3.5,2.2)
		for j in range(1,81):
			var x := -3.5+j*7.0/80.0
			var y := 2.26-0.46*k+0.24*cos(3.6*x+1.4*k)+0.18*sin(7*x+2*k)+0.075*sin(31*x)
			var v := Vector2(x,y)
			var ink := "465670" if k==0 else "263851"
			_poly(Vector2(prev.x,0.98),prev,v,0.01+k*0.01,ink)
			_poly(Vector2(prev.x,0.98),Vector2(x,0.98),v,0.01+k*0.01,ink)
			prev = v
	for j in 39:
		var x := -3.4+j*0.18
		_pine(Vector2(x,0.99),0.55+0.8*absf(sin(j*0.94))+0.32*cos(x*4),0.03,"172c3b")
	for i in 5:
		var p := Vector2((i-2)*0.27,2.54+0.12*sin(i*1.6))
		for s in [-1,1]:
			_poly(p,p+Vector2(0.08*s,0.056),p+Vector2(0.16*s,0.05),0.042,"172337")
	return _finish()

func felt() -> Mesh:
	_begin()
	_ring(Vector2.ZERO,1.224,0.012,0,"bda066")
	_ring(Vector2.ZERO,1.193,0.005,0,"d4b678")
	_ring(Vector2.ZERO,0.64,0.008,0,"8d966c")
	# Paired currents circle a waxing moon. Follow the wrist line at each seat.
	for q in 4:
		for i in 6:
			var prev := Vector2.ZERO
			for j in 26:
				var a := PI*0.5*(q+j/26.0)
				var v := Vector2.from_angle(a)*(0.84+0.022*i+0.103*sin((j+i*0.6)*0.25))
				if j:
					_line(prev,v,0.009,0,"408275")
				prev = v
		for i in 8:
			var a := TAU*(8*q+i)/32
			var d := Vector2.from_angle(a)
			_poly(1.126*d,1.18*d.rotated(-0.032),1.145*d.rotated(0.044),0.001,"c6aa6a")
	for i in 48:
		var t := TAU*i/48
		var d := Vector2.from_angle(t)
		var b := Vector2.from_angle(t+TAU/48)
		var u := Vector2(0.081,0.026)
		_poly(0.45*d,0.45*b,0.353*b+u,0,"9fa46e")
		_poly(0.45*d,0.353*d+u,0.353*b+u,0,"9fa46e")
	return _finish()
