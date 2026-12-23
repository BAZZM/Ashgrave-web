extends SceneTree
## War fighting measured without the game: does a blow land on a foe who walks off, can a runner be caught, does a bow
## beat a sword. Needs a Godot 4.5.2 editor binary. Copy war_sim.gd, war_rules.gd, combat_tick.gd and combat_tune.gd from
## game/scripts/ into scripts/ of an empty project, this file beside it, and run
## `godot --headless --path <project> -s res://war_trial.gd`. The numbers are bots', not people's.
const Sim := preload("res://scripts/war_sim.gd")
const Rules := preload("res://scripts/war_rules.gd")
func mk(d: int, aw := "s", ar := "") -> RefCounted:
	var s = Sim.new()
	s.gear = {"s": {"dmg":100,"heavy":false},"g":{"dmg":130,"heavy":true},"bow":{"power":320}}
	s.setup({"seed":1,"bank":{"x":-90000,"z":0,"r":100},"nodes":[]})
	s.zone_at = func(_x,_z): return "meadow"
	s.apply({"c":"join","p":"a","x":0,"z":0,"w":aw,"r":ar})
	s.apply({"c":"join","p":"b","x":d,"z":0,"w":"s"})
	s.step()
	return s
# one swing at distance d; target moves by vector function
func one(k: String, d: int, way: Vector2i) -> String:
	var s = mk(d, "g")
	s.apply({"c":"move","p":"b","dx":way.x,"dz":way.y})
	s.apply({"c":"swing","p":"a","k":k,"at":"b"})
	for i in 25:
		for e in s.step():
			if e.e in ["struck","whiffed"] : return e.e + (":" + e.why if e.has("why") else "")
	return "?"
# melee chaser v someone running straight away; swing when within 'from'
func chase(d: int, from: int) -> String:
	var s = mk(d)
	s.apply({"c":"move","p":"b","dx":1000,"dz":0})
	var hits := 0; var sw := 0
	for i in 600:
		var a = s.players.a; var b = s.players.b
		var dd: int = s._dist(a,b)
		if s.can_act(a) and dd <= from: s.apply({"c":"swing","p":"a","at":"b"}); sw += 1
		elif a.act == "": s.apply({"c":"goto","p":"a","x":b.x,"z":b.z})
		for e in s.step():
			if e.e == "struck": hits += 1
			if e.e == "downed": return "downed at %.1fs swings=%d hits=%d" % [i*.1, sw, hits]
	return "ESCAPED swings=%d hits=%d gap=%d" % [sw, hits, s._dist(s.players.a,s.players.b)]
# archer a v swordsman b closing; archer steps back when it can (kite), or stands. juke: b zigzags
func bow(d: int, kite: bool, juke: bool) -> String:
	var s = mk(d, "s", "bow")
	var n := [0,0,0]
	for i in 900:
		var a = s.players.a; var b = s.players.b
		var dd: int = s._dist(a,b)
		if s.can_act(a) and a.quiver > 0: s.apply({"c":"shoot","p":"a","at":"b"}); n[0]+=1
		elif a.quiver <= 0 and s.can_act(a) and dd < 300: s.apply({"c":"swing","p":"a","at":"b"})
		elif kite and a.act == "": s.apply({"c":"move","p":"a","dx":-1000,"dz":0})
		if s.can_act(b) and dd <= 280: s.apply({"c":"swing","p":"b","at":"a"}); n[1]+=1
		elif b.act == "":
			if juke and dd > 400:
				var side := 1 if (i/7)%2==0 else -1
				s.apply({"c":"move","p":"b","dx":-700,"dz":714*side})
			else: s.apply({"c":"goto","p":"b","x":a.x,"z":a.z})
		for e in s.step():
			if e.e == "downed": return "%s wins at %.1fs hp_left=%d shots=%d" % ["bow" if e.p=="b" else "sword", i*.1, s.players["a" if e.p=="b" else "b"].hp, n[0]]
	return "draw hp a=%d b=%d shots=%d" % [s.players.a.hp, s.players.b.hp, n[0]]
func flee(slow: float) -> String:
	var s = mk(250)
	s.apply({"c":"move","p":"b","dx":1000,"dz":0})
	var hits := 0
	for i in 600:
		var a = s.players.a; var b = s.players.b
		if s.can_act(a) and s._dist(a,b) <= 300: s.apply({"c":"swing","p":"a","at":"b"})
		elif a.act == "": s.apply({"c":"goto","p":"a","x":b.x,"z":b.z})
		if a.act == "light" and a.a1 - s.tick <= 2: s.apply({"c":"dodge","p":"b","dx":1000,"dz":0})
		for e in s.step():
			if e.e == "struck": hits += 1
			if e.e == "downed": return "downed at %.1fs hits=%d" % [i*.1, hits]
	return "escaped hits=%d gap=%d" % [hits, s._dist(s.players.a,s.players.b)]
# n attackers on one who parries / one who only stands
func gang(n: int) -> String:
	var s = mk(200)
	for i in n-1: s.apply({"c":"join","p":"c%d"%i,"x":200,"z":200+i*50,"w":"s"})
	s.step()
	s.players.b.clan = "k"
	for q in s.players:
		if q != "b": s.players[q].clan = "r"
	for i in 300:
		for q in s.players:
			if q != "b" and s.can_act(s.players[q]): s.apply({"c":"swing","p":q,"at":"b"})
		for e in s.step():
			if e.e == "downed": return "%d on 1: downed at %.1fs" % [n, i*.1]
	return "?"
func _init():
	print("flee with dodges: ", flee(0))
	for n in [1,2,3,4]: print(gang(n))

	for k in ["light","heavy","slam"]:
		for w in [["still",Vector2i.ZERO],["away",Vector2i(1000,0)],["side",Vector2i(0,1000)],["diag away",Vector2i(700,700)]]:
			var o := ""
			for d in [100,150,200,250,300,350,400,500,650]: o += "%d=%s " % [d, one(k,d,w[1])]
			print(k," ",w[0],": ",o)
	for f in [200,260,300,340]: print("chase from<=",f,": ",chase(250,f)," | start 600: ",chase(600,f))
	for k in [false,true]:
		for j in [false,true]: print("bow kite=",k," juke=",j,": ",bow(1300,k,j))
	quit()
