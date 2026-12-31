extends Control

signal finished

const ROUTES := ["Pine ridge", "Old bridge", "Reed ford"]
const INK := Color("0b1922")
const PALE := Color("f7ecd0")
const GOLD := Color("f4c376")
const MINT := Color("88ebce")
const RED := Color("ff8970")
const SOFT := Color("a7c6c3")
const LINE := Color("41605d")

var rng := RandomNumberGenerator.new()
var watch := [4,4,4]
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
	restart()

func restart() -> void:
	hits.clear()
	stage = 0
	banner = false
	watch = [4,4,4]
	watch[rng.randi_range(0,2)] = 7
	_next()

func _next() -> void:
	crew = -1
	decoy = -1
	guard = -1
	detour = false
	hot = -1
	queue_redraw()

func ended() -> bool:
	return stage == 3 or hits.size() == 6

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
			if crew >= 0:
				crew = -1
			else:
				detour = not detour
		_:
			if crew < 0:
				crew = i
				return
			decoy = i
			# Only the two lit crossings and earlier orders inform the watch.
			var a := mini(crew,decoy)
			var b := maxi(crew,decoy)
			guard = a if rng.randi_range(1,watch[a]+watch[b]) <= watch[a] else b
			watch[crew] = mini(12,watch[crew]+4)
			watch[decoy] = maxi(2,watch[decoy]-2)
			hits.append(guard != crew)
			if guard != crew:
				if detour:
					banner = true
				else:
					stage += 1
			if ended():
				streak = streak+1 if stage == 3 else 0

func _box(i: int) -> Rect2:
	if i == 5:
		return Rect2(1082,25,164,52)
	return Rect2(866,254+68*i,350,56)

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
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT,w,px,c)

func _button(i: int,s: String) -> void:
	var r := _box(i)
	var lit := i == hot or i == 4
	draw_rect(r,GOLD if lit else Color("1e363d"))
	draw_rect(r,PALE if i == hot else LINE,false,2)
	_text(r.position.x,r.position.y+34,s,19,INK if lit else PALE,int(r.size.x))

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
	_text(x-110,93,"NIGHT HERONS" if home else "ASHEN KITE",17,PALE,220)

func _map() -> void:
	draw_set_transform(Vector2(422,355))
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
		draw_rect(Rect2(-93,y-59,186,34),INK)
		_text(-93,y-35,"%d   %s" % [i+1,ROUTES[i]],18,c,186)
		if i in [crew,decoy]:
			for r in [36,26,16]:
				draw_circle(Vector2(0,y),r,Color("ff933733"))
			_shape(0,y,[-12,10,-10,-4,2,-23,5,-8,13,1,10,11],Color("fc793b"))
			_shape(0,y,[-7,11,2,-7,7,11],PALE)
			draw_rect(Rect2(-93,y+22,186,31),INK)
			_text(-93,y+44,("CREW" if crew == i else "DECOY")+(" + WATCH" if guard == i else ""),16,c,186)
	draw_rect(Rect2(-390,-240,780,480),LINE,false,2)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),INK)
	_text(32,33,"L A N T E R N   H O U S E     /     SOLO PRACTICE",14,MINT)
	_text(30,82,"The False Bell",41,GOLD)
	_text(505,60,"BELL   %d  /  6" % (hits.size()+int(guard < 0)),20)
	for i in 6:
		var c := LINE
		if i < hits.size():
			c = MINT if hits[i] else RED
		elif guard < 0 and i == hits.size():
			c = GOLD
		draw_rect(Rect2(670+52*i,46,44,10),c)
	_button(5,"Esc    Tables")
	_map()
	var status := ["Wall breached" if stage else "Wall intact",["Vault locked","Vault open","Carrying cargo","Cargo home"][stage],"Banner taken" if banner else "Banner flying"]
	for i in 3:
		_text(32+260*i,640,status[i],21,MINT if [stage>0,stage>1,banner][i] else SOFT,260)
	_text(32,691,"Break the wall, steal the cargo and get home in six bells. A guard on your route costs a bell.",17,SOFT)
	draw_rect(Rect2(836,115,410,548),Color("122731"))
	var title: String = "Take the banner" if detour else ["Breach the wall","Rob the vault","Run for home","Cargo secured"][stage]
	var sub := "Choose a crossing for your crew."
	if guard >= 0:
		title = "Intercepted" if crew == guard else ("Banner seized" if detour else ["","Wall breached","Vault emptied","Cargo secured"][stage])
		if ended():
			title = ("Perfect heist" if banner else "Cargo secured") if stage == 3 else "The watch holds"
		sub = "The watch took "+ROUTES[guard]+"."
		_text(866,305,"Crew     /     "+ROUTES[crew],21,PALE)
		_text(866,347,"Decoy   /     "+ROUTES[decoy],21,GOLD)
		_text(866,402,"Order stopped" if guard == crew else "The watch chased smoke.",21,RED if guard == crew else MINT)
		_text(866,467,"Win streak     %d" % streak if ended() else ("Last bell ahead" if hits.size()==5 else "%d bells left" % (6-hits.size())),19,SOFT)
		_button(4,"Enter    Raid again" if ended() else "Enter    Next order")
	else:
		if crew >= 0:
			sub = "Pick a second fire to lure the watch."
		for i in 3:
			var info := "Watch  %d" % watch[i]
			if crew >= 0:
				info = "Crew" if crew == i else "%d%% clear" % roundi(100.0*watch[i]/(watch[i]+watch[crew]))
			_button(i,"%d    %s      /      %s" % [i+1,ROUTES[i],info])
		if 3 in _options():
			_button(3,"B    Change crossing" if crew >= 0 else ("B    Run for home" if detour else "B    Risk a bell for the banner"))
	_text(866,155,"RAID REPORT" if guard >= 0 else ("02    /    DECOY" if crew >= 0 else "01    /    CREW"),16,MINT)
	_text(866,198,title,30,GOLD)
	_text(866,231,sub)
	if stage == 2 and not ended():
		_text(866,609,"Only the cargo needs to get home.",18,SOFT)
		_text(866,636,"Bring both back for a perfect heist.",18,SOFT)
	else:
		_text(866,609,"The watch favors your past routes.",18,SOFT)
		_text(866,636,"Use high watch scores as decoys.",18,SOFT)
