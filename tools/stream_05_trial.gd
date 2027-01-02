extends SceneTree
class EmptyClan:
	extends RefCounted
	var land = {"others":[]}
	func _show():
		pass

func _initialize():
	call_deferred("test")

func check(ok,label):
	if not ok:
		push_error(label)

func original(w,far,material):
	var best = ""
	for k in w.s.spots:
		if (material=="" or w.s.spots[k].mat==material) and w._off_by(k)<far and w.s.bare_for(k)==0:
			best=k
			far=w._off_by(k)
	return best

func test():
	Run.data = Run.defaults()
	var world = load("res://scripts/overworld.gd").new()
	world.clan = EmptyClan.new()
	var session = load("res://scripts/realm_session.gd").new(world)
	var w = load("res://scripts/realm_walk.gd").new(world,session)
	session.walk = w
	var i := 0
	for x in range(-48,48):
		for z in range(-32,32):
			session.spots[str(i)] = {"x":x*1500,"z":z*1500,"mat":"oak_log" if i%5 else "hide","kind":"test"}
			i += 1
	w._nearby.index(session.spots)
	var slow := []
	var fast := []
	var maximum := 0
	for t in 160:
		world.hero_pos = Vector3(t*5.4-370.0,0,400*sin(t*0.07))
		var far = [2.6,70.0,140.0,8.0][t%4]
		var mat = "hide" if t%3==0 else ""
		var since = Time.get_ticks_usec()
		var prior = original(w,far,mat)
		slow.append(Time.get_ticks_usec()-since)
		since = Time.get_ticks_usec()
		var current = w.spot_near(far,mat)
		fast.append(Time.get_ticks_usec()-since)
		check(current==prior,"ordering "+str(t))
		maximum = maxi(maximum,w._near_spots(140.0).size())
	slow.sort()
	fast.sort()
	world.hero_pos = Vector3.ZERO
	w._show_props()
	var count = w._stream.size()
	check(count>4 and w._props.is_empty(),"defer")
	var frames := 0
	while not w._stream.is_empty() and frames<200:
		var old = w._props.size()
		w._stream_props()
		check(w._props.size()-old<=4,"bounded")
		frames+=1
	check(w._props.size()==count,"streamed")
	world.hero_pos=Vector3(2000,0,2000)
	w._show_props()
	check(w._props.is_empty(),"eviction")
	session.spots={}
	w._nearby.index(session.spots)
	check(w._near_spots(140).is_empty(),"old manifest")
	w.let_go()
	world.free()
	print("PASS05 stream spots=6144 matched=160 peak_candidates=",maximum," p95_us=",slow[151],"/",fast[151]," props=",count," slices=",frames)
	quit()
