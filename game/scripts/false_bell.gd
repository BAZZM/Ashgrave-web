extends Control
## The False Bell: six bells to break a wall, rob a vault and get home past a watch that learns.
## Everything the watch gives away is drawn and written. How it was measured is in docs/p09/lantern.md.
##   - The watch stands where it last went, and sees the crossing two away only dimly (FAR).
##   - It comes to know the crossings your crews use (`watch`, 2 to MOST).
##   - Before each bell it points its lantern (`shown`). Steady, that is where it looks. Half shuttered, it is bait: it waits at the
##     quietest of the other two, where a crew that runs from the light would go. After stopping a crew it is always steady.

signal finished

const FAR := 0.6
const LOOK := 8.0  # what the watch adds to the crossing it really looks at
const ALERT := 3.0  # what it keeps for your crew whatever you light
const BAIT := 0.6
const MOST := 9

const ROUTES := ["Pine ridge", "Old bridge", "Reed ford"]
const P := preload("res://scripts/lantern_page.gd")
const InkUi := preload("res://scripts/ink_ui.gd")
const MID := Vector2(422,355)  # the map's middle
const INK := Color("0b1922")
const PALE := Color("f7ecd0")
const GOLD := Color("f4c376")
const MINT := Color("88ebce")
const RED := Color("ff8970")
const SOFT := Color("a7c6c3")
const LINE := Color("41605d")

var rng := RandomNumberGenerator.new()
var watch := [4,4,4]
var stand := 1  # the crossing the watch stands at
var shown := 0
var looks := 0
var bait := false
var steady := true  # the next lantern is no bait
var odds := 0  # what the last order had, in a hundred
var before := [4,4,4]
var lamp := Control.new()  # the lantern, by itself: it sways, the map does not
var hits: Array[bool] = []
var stage := 0
var banner := false
var detour := false
var crew := -1
var decoy := -1
var guard := -1
var hot := -1
var streak := 0

func _ready() -> void:
	size = Vector2(1280,720)
	focus_mode = FOCUS_ALL
	grab_focus()
	lamp.mouse_filter = MOUSE_FILTER_IGNORE
	lamp.draw.connect(_lantern)
	add_child(lamp)
	restart()

func _process(_dt: float) -> void:
	lamp.queue_redraw()

func restart() -> void:
	hits.clear()
	stage = 0
	banner = false
	watch = [4,4,4]
	stand = rng.randi_range(0,2)
	watch[stand] = 6
	steady = true
	_next()

## What the watch makes of crossing i before it looks anywhere: how well it knows it, less when it is two away.
func _known(i: int) -> float:
	return watch[i]*(FAR if absi(stand-i)==2 else 1.0)

func _draw_lot(weights: Array) -> int:
	var x: float = rng.randf()*(weights[0]+weights[1]+weights[2])
	for i in 2:
		x -= weights[i]
		if x<0:
			return i
	return 2

func _trap(light: int) -> int:
	var a := (light+1)%3
	var b := (light+2)%3
	return a if _known(a)<=_known(b) else b

func _point() -> void:
	shown = _draw_lot([_known(0),_known(1),_known(2)])
	bait = not steady and rng.randf()<BAIT
	looks = _trap(shown) if bait else shown

func _next() -> void:
	crew = -1
	decoy = -1
	guard = -1
	detour = false
	hot = -1
	_point()
	Sfx.ui("bell",-17.0)
	queue_redraw()

## Over when the cargo is home, or when the bells left are fewer than what is still to be done.
func ended() -> bool:
	return stage == 3 or 6-hits.size() < 3-stage

func _options() -> Array:
	if guard >= 0:
		return [4,5]
	var ids := [0,1,2]
	if crew >= 0:
		ids.erase(crew)
	if crew >= 0 or (stage == 2 and not banner and hits.size() < 5):
		ids.append(3)
	ids.append(5)
	return ids

func choose(i: int) -> void:
	if i not in _options():
		return
	hot = -1
	queue_redraw()
	match i:
		5: finished.emit()
		4:
			if ended():
				restart()
			else:
				_next()
		3:
			Sfx.ui("ui_click",-18.0)
			if crew >= 0:
				crew = -1
			else:
				detour = not detour
		_:
			if crew < 0:
				crew = i
				Sfx.ui("ui_click",-18.0)
				return
			decoy = i
			var mine: float = _known(crew)+(LOOK if looks==crew else 0.0)
			var other: float = _known(decoy)+(LOOK if looks==decoy else 0.0)
			var chance: float = other/(mine+other+ALERT)
			odds = roundi(100*chance)
			guard = decoy if rng.randf()<chance else crew
			before = watch.duplicate()
			watch[crew] = mini(MOST,watch[crew]+3)
			watch[decoy] = maxi(2,watch[decoy]-1)
			stand = guard
			steady = guard==crew
			hits.append(guard != crew)
			if guard != crew:
				if detour:
					banner = true
				else:
					stage += 1
			if ended():
				streak = streak+1 if stage == 3 else 0
			Sfx.ui("block" if guard == crew else ("quest" if stage == 3 else "pickup"),-14.0)

func _box(i: int) -> Rect2:
	if i == 5:
		return Rect2(1082,25,164,52)
	return Rect2(866,515,350,56) if i==4 else Rect2(866,250+66*i,350,56)

func spots() -> Array:
	var out := []
	for i in _options():
		out.append(get_global_transform()*_box(i).get_center())
	return out

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e is InputEventKey or e.keycode == KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if not e.pressed or e.echo:
		return
	var opts := _options()
	match e.keycode:
		KEY_1,KEY_2,KEY_3: choose(e.keycode-KEY_1)
		KEY_B: choose(3)
		KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_TAB:
			var step := -1 if e.keycode in [KEY_UP,KEY_LEFT] else 1
			hot = opts[wrapi(opts.find(hot)+step,0,opts.size())] if hot in opts else opts[0]
			queue_redraw()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E:
			choose(hot if hot in opts else opts[0])

func _gui_input(e: InputEvent) -> void:
	accept_event()
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var tap: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch
	if not (e is InputEventMouseMotion or (tap and e.pressed)):
		return
	var picked := -1
	for i in _options():
		if _box(i).has_point(e.position) or (i < 3 and Rect2(292,155+150*i,260,116).has_point(e.position)):
			picked = i
	if tap:
		choose(picked)
	elif picked != hot:
		hot = picked
		queue_redraw()

func _text(x,y,s,px := 18,c := PALE,w := -1) -> void:
	P.say(self,s,Vector2(x+maxf(w,0)/2,y),px,c,w > 0,w if w > 0 or x < 866 else 1226-x)  # what is on the slip stays on it

## The same on the map, whose places are counted from its middle. (P.say lets go of the transform.)
func _named(x,y,s,px,c,w) -> void:
	_text(x+MID.x,y+MID.y,s,px,c,w)
	draw_set_transform(MID)

func _button(i: int,s: String) -> void:
	P.brush(self,_box(i).grow_individual(0,-2,0,-2),s,i == 4,i == hot)

func _shape(x,y,points,c) -> void:
	var path := PackedVector2Array()
	for i in range(0,points.size(),2):
		path.append(Vector2(x+points[i],y+points[i+1]))
	draw_colored_polygon(path,c)

func _bank(side: int) -> void:
	var coast := PackedVector2Array()
	for i in 17:
		var d := 183+36*sin(i*1.1)+13*cos(i*3.7)
		coast.append(Vector2(d*side,30*i-240))
	draw_polyline(coast,Color("488280"),28,true)
	draw_polyline(coast,INK,15,true)
	coast.append(Vector2(390*side,240))
	coast.append(Vector2(390*side,-240))
	draw_colored_polygon(coast,LINE)
	for i in 32:
		var tx := side*(240+(i*53)%135)
		var y := (110 if i >= 16 else -182)+i*47%89
		_shape(tx,y,[-14,0,0,-36,14,0],Color("173334"))
		_shape(tx,y,[-14,0,0,-36,-3,-8],Color("7a926f"))
	var x := 280*side
	var home := side < 0
	var dye := MINT if home else RED
	draw_circle(Vector2(x,0),70,INK)
	draw_circle(Vector2(x,0),70,dye,false,2,true)
	if home or not banner:
		draw_line(Vector2(x,-108),Vector2(x,-30),GOLD,3)
		_shape(x,-108,[0,0,43,3,34,16,46,28,0,24],dye)
		_shape(x,-96,[12,0,19,-7,26,0,19,7],PALE)
	for i in 3:
		var cx := x+(i-1)*36
		var cy := -22 if i == 1 else 10
		draw_rect(Rect2(cx-18,cy-9,36,36),Color("996344"))
		_shape(cx,cy,[-29,-4,-8,-27,10,-27,29,-4],Color("283e4a"))
		draw_line(Vector2(cx-29,cy-4),Vector2(cx-8,cy-27),GOLD,2,true)
		for k in 3:
			draw_rect(Rect2(cx-12+k*10,cy+1,5,11),GOLD)
	if not home:
		for k in 9:
			if stage and k in [3,4,5]:
				continue
			draw_rect(Rect2(x-58+k*13,22,11,22),Color("d2a379"))
	_named(x-110,93,"Night Herons" if home else "Ashen Kite",18,PALE,220)

func _map() -> void:
	draw_set_transform(MID)
	draw_rect(Rect2(-390,-240,780,480),Color("204650"))
	for i in 100:
		draw_rect(Rect2(i*137%730-365,i*83%450-225,19,2),Color("35606a"))
	for side in [-1,1]:
		_bank(side)
	for j in 13:
		draw_rect(Rect2(-360+j*60,-240,1,480),Color("fff7b911"))
	for j in 8:
		draw_rect(Rect2(-390,-210+j*60,780,1),Color("fff7b911"))
	for i in 3:
		var y := (i-1)*150
		if i == 1:
			draw_rect(Rect2(-204,-19,408,38),INK)
			for j in 34:
				draw_rect(Rect2(-203+j*12,-15,10,30),Color("976f51"))
			for side in [-1,1]:
				draw_rect(Rect2(-204,side*15,408,2),Color("cb995b"))
		else:
			_shape(0,y,[-97,-9,-20,-52,67,-38,102,14,34,54,-77,33],LINE)
			for side in [-1,1]:
				for j in 5:
					var p := Vector2((103+j*8)*side,y*0.8+24)
					if i == 0:
						_shape(p.x,p.y,[-10,0,0,-28-j%2*15,10,0],Color("152e30"))
					else:
						draw_line(p,p+Vector2(j*2-5,-16-j%2*15),Color("abb780"),3,true)
		var c := GOLD if i in [crew,decoy,hot] else Color("a5b59d")
		if guard >= 0 and i == crew:
			c = RED if guard == crew else MINT
		for j in range(-18,19):
			draw_circle(Vector2(j*12,y*cos(j*0.08)),4 if i in [crew,decoy] else 2.5,c)
		InkUi.stroke(self,Rect2(-100,y-60,200,36),P.INK,i+1,1.0,"house ")
		_named(-93,y-35,"%d   %s" % [i+1,ROUTES[i]],18,c,186)
		if guard<0 and absi(stand-i)==2:
			_named(-93,y+44,"half out of sight",16,SOFT,186)
		if i==stand:  # the watch, on its own bank
			var post := Vector2(214,y*0.8)
			draw_circle(post,17,INK)
			draw_circle(post,17,RED,false,2,true)
			_shape(post.x,post.y,[-8,9,0,-11,8,9],RED)
		if i in [crew,decoy]:
			for r in [36,26,16]:
				draw_circle(Vector2(0,y),r,Color("ff933733"))
			_shape(0,y,[-12,10,-10,-4,2,-23,5,-8,13,1,10,11],Color("fc793b"))
			_shape(0,y,[-7,11,2,-7,7,11],PALE)
			InkUi.stroke(self,Rect2(-100,y+21,200,33),P.INK,i+5,1.0,"house ")
			_named(-93,y+44,("Crew" if crew == i else "Decoy")+(" and the watch" if guard == i else ""),16,c,186)
	draw_set_transform(Vector2.ZERO)
	InkUi.rod(self,Vector2(42,108),756)

## The watch's lantern over the crossing it points at. Steady: an open lamp, a long beam, a slow swing. Bait: one shutter closed, a
## short broken beam, a swing that catches twice. The two differ in shape and in words, never in movement alone.
func _lantern() -> void:
	if guard>=0 or ended():
		return
	var t := Time.get_ticks_msec()/1000.0
	var swing := sin(t*2.0)*0.16
	if bait:
		swing = signf(sin(t*2.0))*minf(absf(sin(t*2.0)),0.45)*0.3
	var from := Vector2(422+214,355+(stand-1)*120-34)
	var to := Vector2(422+64,355+(shown-1)*150)
	lamp.draw_set_transform(from)
	var way := (to-from).rotated(swing*0.3)
	var side := way.orthogonal().normalized()
	for k in 2 if bait else 1:
		var a := way*(0.12+0.27*k)
		var b := way*(0.3+0.27*k) if bait else way
		lamp.draw_colored_polygon(PackedVector2Array([a+side*4,b+side*(14 if bait else 34),b-side*(14 if bait else 34),a-side*4]),Color(GOLD,0.42 if bait else 0.3))
	lamp.draw_set_transform(from,swing)
	lamp.draw_rect(Rect2(-15,-17,30,34),INK)
	lamp.draw_rect(Rect2(-11,-12,22,24),GOLD)
	if bait:
		lamp.draw_rect(Rect2(-11,-12,12,24),Color("5a3a2c"))
		for k in 4:
			lamp.draw_line(Vector2(-11,-9+k*6),Vector2(1,-9+k*6),INK,2)
	lamp.draw_line(Vector2(-17,-17),Vector2(17,-17),RED,4)
	lamp.draw_line(Vector2(-17,17),Vector2(17,17),RED,4)
	lamp.draw_set_transform(Vector2.ZERO)

## How well the watch knows each crossing, and what this bell taught it.
func _habits(y: int) -> void:
	for i in 3:
		var now: int = watch[i]
		var was: int = before[i] if guard>=0 else now
		_text(866,y+i*27,ROUTES[i],16,P.INK)
		for k in MOST:
			var c := Color(P.INK,0.16)
			if k<mini(now,was):
				c = P.INK
			elif k<now:
				c = P.RED
			elif k<was:
				c = Color("#2E9A7C")
			draw_circle(Vector2(980+k*20,y-6+i*27),7.5,c,true,-1,true)
		if now!=was:
			_text(1164,y+i*27,"%+d" % (now-was),16,P.RUST if now>was else P.DEEP)

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),P.INK)
	_text(32,60,"The False Bell",36,P.PAPER)
	_text(32,86,"Solo practice, free. Nothing is staked.",16,SOFT)
	_text(520,60,"Bell %d of 6" % (hits.size()+int(guard < 0)),22,P.PAPER)
	for i in 6:  # a stamp a bell: jade got past, red was stopped, brass is this one
		var c := Color("#2C3557")
		if i < hits.size():
			c = Color("#2E9A7C") if hits[i] else P.RED
		elif guard < 0 and i == hits.size():
			c = P.BRASS
		InkUi.seal(self,Vector2(688+50*i,52),17,"",false,c)
		if i < hits.size():
			if hits[i]:
				draw_polyline(PackedVector2Array([Vector2(680+50*i,52),Vector2(686+50*i,59),Vector2(697+50*i,45)]),P.PAPER,3.5,true)
			else:
				InkUi.mark(self,Vector2(688+50*i,52),0.5,"close",P.PAPER)
	_button(5,"%s   Tables" % P.Look.key("ESC").capitalize() if not P.Look.touch() else "Tables")
	InkUi.slip(self,Rect2(20,106,802,560),3)
	_map()
	var status := ["Wall breached" if stage else "Wall intact",["Vault locked","Vault open","Carrying cargo","Cargo home"][stage],"Banner taken" if banner else "Banner flying"]
	for i in 3:
		_text(32+260*i,625,status[i],22,P.DEEP if [stage>0,stage>1,banner][i] else P.INK,260)
	_text(32,653,"Break the wall, steal the cargo and get home in six bells. A guard on your route costs a bell.",16,P.DIM,780)
	InkUi.slip(self,Rect2(846,106,400,560))
	InkUi.rod(self,Vector2(868,108),358)
	var title: String = "Take the banner" if detour else ["Breach the wall","Rob the vault","Run for home","Cargo secured"][stage]
	var sub := "Choose a crossing for your crew."
	if guard >= 0:
		title = "Intercepted" if crew == guard else ("Banner seized" if detour else ["","Wall breached","Vault emptied","Cargo secured"][stage])
		if ended():
			title = ("Perfect heist" if banner else "Cargo secured") if stage == 3 else "The watch holds"
		sub = "The watch went to the "+ROUTES[guard]+"."
		_text(866,268,"Lantern: %s, %s" % [ROUTES[shown],"half shuttered" if bait else "steady"],18,P.INK)
		_text(866,297,"They looked first at the %s." % ROUTES[looks],18,P.INK)
		_text(866,332,"%d in 100 to get past. %s" % [odds,"Stopped." if guard == crew else "You did."],18,P.RUST if guard == crew else P.DEEP)
		_text(866,373,"What they know now",16,P.DIM)
		_habits(398)
		var last := "Win streak     %d" % streak
		if not ended():
			last = "Last bell ahead" if hits.size()==5 else "%d bells left" % (6-hits.size())
			if guard == crew:
				last += ". Their next lantern is steady."
		elif stage<3:
			last = "Too few bells left to get home."
		_text(866,492,last,18,P.INK)
		_button(4,("Raid again" if ended() else "Next order") if P.Look.touch() else ("Enter   Raid again" if ended() else "Enter   Next order"))
	else:
		sub = "Pick a second fire to lure the watch." if crew >= 0 else "Choose a crossing for your crew."
		for i in 3:
			_button(i,"%d   %s%s" % [i+1,ROUTES[i],"   •   crew" if crew==i else ("   •   half seen" if absi(stand-i)==2 else "")])
		if 3 in _options():
			_button(3,"B   Change crossing" if crew >= 0 else ("B   Run for home" if detour else "B   Risk a bell for the banner"))
		_text(866,539,"Their lantern: %s, %s" % [ROUTES[shown],"half shuttered" if bait else "steady"],18,P.RUST)
		_habits(565)
	_text(866,150,"Raid report" if guard >= 0 else ("Second, the decoy" if crew >= 0 else "First, the crew"),16,P.DIM)
	_text(866,196,title,36,P.INK)
	_text(866,231,sub,18,P.INK)
	if guard >= 0:
		_text(866,609,"Steady: they look where it points.",17,P.DIM)
		_text(866,636,"Shuttered: they wait at the quieter other.",17,P.DIM)
	else:
		_text(866,645,"Only the cargo needs to get home." if stage==2 else ("Shuttered is bait: they wait elsewhere." if bait else "A steady lantern means what it shows."),16,P.DIM)
