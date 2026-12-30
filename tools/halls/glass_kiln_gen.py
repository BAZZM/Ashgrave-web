# Writes the halls glass_kiln and test_glass into game/data/dungeons.json (run from the repository root: python3 tools/halls/glass_kiln_gen.py).
# The data file is the truth once edited by hand; this is how the first layout was made, kept for the next change of its plan.
import json, re, sys
P='game/data/dungeons.json'
def xl(id,a,b,x,z=0,door=None):
    l={"id":id,"a":a,"b":b,"rect":[x,z,6.1,6],"axis":"x"}
    if door: l["door"]=dict(door,axis="x")
    return l
def zl(id,a,b,z,x=0,door=None):
    l={"id":id,"a":a,"b":b,"rect":[x,z,6,5.6],"axis":"z"}
    if door: l["door"]=dict(door,axis="z")
    return l
def foe(id,kind,room,pos,hp,dmg,**k):
    return dict({"id":id,"type":"foe","kind":kind,"room":room,"pos":pos,"hp":hp,"dmg":dmg},**k)
T=[1.5,4.1,6.7,9.3,11.9,14.5,17.1]

# ---------------- floor 1: The Cooling Sheds
f1={"start":{"room":"gk1_rest","pos":[0,5],"yaw":0},
 "rooms":[
  {"id":"gk1_rest","name":"The Annealing Room","rect":[0,0,26,30],"lamps":[[-12,-14],[12,14]]},
  {"id":"gk1_cull","name":"The Cullet Heap","rect":[-30.5,0,24,18],"lamps":[[-11,-8]]},
  {"id":"gk1_first","name":"The First Pipes","rect":[-60,0,24,8],"pillars":False,"no_jump":True,"lamps":[[11,-3]]},
  {"id":"gk1_tally","name":"The Tally Shelf","rect":[-87.5,0,20,18],"lamps":[[-9,-8]]},
  {"id":"gk1_lamp","name":"The Lampworkers","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"gk1_bench","name":"The Long Bench","rect":[60,0,24,18],"laws":["brittle"],"lamps":[[11,-8]]},
  {"id":"gk1_yard","name":"The Gaffer's Yard","rect":[0,-32.75,30,25.5],"lamps":[[14,11.75]]},
  {"id":"gk1_vault","name":"The Seconds Room","rect":[0,26,16,12],"lamps":[]}],
 "links":[
  xl("gk1_w1","gk1_rest","gk1_cull",-15.75),
  xl("gk1_w2","gk1_cull","gk1_first",-45.25,door={"opens_on":["foe:gk1_ca","foe:gk1_cb"],"hint":"Not while the heap is picked over."}),
  xl("gk1_w3","gk1_first","gk1_tally",-74.75),
  xl("gk1_e1","gk1_rest","gk1_lamp",15.75),
  xl("gk1_e2","gk1_lamp","gk1_bench",45.25,door={"opens_on":["piece:gk1_flame"],"hint":"A cold lantern hangs by it. The lit one is across the room."}),
  zl("gk1_n1","gk1_rest","gk1_yard",-17.5,door={"opens_on":["piece:gk1_lever","foe:gk1_ba","foe:gk1_bb"],"hint":"Two bars. One is worked from the tally shelf, one is held at the long bench."}),
  zl("gk1_s1","gk1_rest","gk1_vault",17.5,door={"opens_on":["piece:gk1_seam"],"hint":"Slag has run over this door and set. A pick would shift it."})],
 "ents":[
  {"id":"gk1_back","type":"exit","clear":False,"room":"gk1_rest","pos":[-11.8,8],"yaw":90,"label":"The way back"},
  {"id":"gk1_shrine","type":"shrine","room":"gk1_rest","pos":[11.6,8],"yaw":-90},
  foe("gk1_ca","pyre","gk1_cull",[-3,-2],1.2,1.0,name="Kiln Hand",role="striker"),
  foe("gk1_cb","keeper","gk1_cull",[3,2],1.6,1.3,name="Cullet Picker"),
  {"id":"gk1_tchest","type":"chest","gold":160,"room":"gk1_tally","pos":[-8,-6],"yaw":90,"mats":{"cinder":2}},
  foe("gk1_ba","pyre","gk1_bench",[-2,-3],1.2,0.9,name="Kiln Hand",role="striker"),
  foe("gk1_bb","seer","gk1_bench",[4,2],1.3,0.8,name="Glass Seer",role="hexer"),
  {"id":"gk1_bchest","type":"chest","gold":140,"room":"gk1_bench","pos":[9.8,6],"yaw":-90,"opens_on":["foe:gk1_ba","foe:gk1_bb"],"hint":"Not while the bench is worked.","mats":{"ember_ore":2}},
  foe("gk1_gaffer","brute","gk1_yard",[0,-3],3.6,1.7,rank="elite",name="The Gaffer",role="striker"),
  {"id":"gk1_down","type":"stairs","to":2,"room":"gk1_yard","pos":[0,-10.6],"opens_on":["foe:gk1_gaffer"],"hint":"The Gaffer keeps the stair."},
  {"id":"gk1_vchest","type":"chest","gold":260,"vault":True,"room":"gk1_vault","pos":[0,4.6],"yaw":180,"mats":{"ember_ore":3,"cinder":2}}],
 "pieces":[
  {"id":"gk1_shards","type":"shards","role":"taught","room":"gk1_first","pos":[9,0],"rect":[-60,0,20,8],"lines":[10.0],"thick":7.0,"period":2.4,"tell":1.1,"calm":True},
  {"id":"gk1_lever","type":"lever","role":"free","room":"gk1_tally","pos":[-8,2],"label":"The yard bar"},
  {"id":"gk1_flame","type":"lantern","role":"taught","room":"gk1_lamp","pos":[-8.6,-4.5],"label":"The lit lantern","dark":[[10.2,-4]],"burn":14},
  {"id":"gk1_seam","type":"gather","side":True,"role":"free","kind":"mine","level":12,"work":8,"link":"gk1_s1","room":"gk1_rest","pos":[0,13.9],"label":"The set slag"}]}

# ---------------- floor 2: The Blowing Floor
f2={"start":{"room":"gk2_rest","pos":[0,5],"yaw":0},"theme":{"tint":"cool"},
 "rooms":[
  {"id":"gk2_rest","name":"The Glory Hole","rect":[0,0,26,30],"lamps":[[-12,-14]]},
  {"id":"gk2_marver","name":"The Marver Table","rect":[-30.5,0,24,18],"lamps":[[11,8]]},
  {"id":"gk2_long","name":"The Long Pipes","rect":[-66,0,36,8],"pillars":False,"no_jump":True,"lamps":[[17,-3]]},
  {"id":"gk2_crown","name":"The Crown Glass","rect":[-99.5,0,20,18],"laws":["brittle"],"lamps":[[-9,8]]},
  {"id":"gk2_bolt","name":"The Shot Tower","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"gk2_mid","name":"The Pipe Walk","rect":[60,0,24,8],"pillars":False,"no_jump":True,"lamps":[[-11,-3]]},
  {"id":"gk2_seconds","name":"The Seconds","rect":[87.5,0,20,18],"lamps":[[9,-8]]},
  {"id":"gk2_floor","name":"The Blowing Floor","rect":[0,-32.75,30,25.5],"laws":["brittle"],"lamps":[[14,11.75]]},
  {"id":"gk2_vault","name":"The Pattern Room","rect":[0,26,16,12],"lamps":[]}],
 "links":[
  xl("gk2_w1","gk2_rest","gk2_marver",-15.75),
  xl("gk2_w2","gk2_marver","gk2_long",-45.25,door={"opens_on":["piece:gk2_sign"],"hint":"Cut shut. The strokes are on it."}),
  xl("gk2_w3","gk2_long","gk2_crown",-86.75),
  xl("gk2_e1","gk2_rest","gk2_bolt",15.75),
  xl("gk2_e2","gk2_bolt","gk2_mid",45.25,door={"opens_on":["piece:gk2_gong"],"hint":"It answers to the gong, and the gong is out of a blade's reach."}),
  xl("gk2_e3","gk2_mid","gk2_seconds",74.75),
  zl("gk2_n1","gk2_rest","gk2_floor",-17.5,door={"opens_on":["piece:gk2_lever","foe:gk2_crowner"],"hint":"Two bars. One is worked from the middle of the pipe walk, one is held under the crown glass."}),
  zl("gk2_s1","gk2_rest","gk2_vault",17.5,door={"opens_on":["piece:gk2_logs"],"hint":"Kiln wood is stacked across it to the lintel. An axe would clear it."})],
 "ents":[
  {"id":"gk2_shrine","type":"shrine","room":"gk2_rest","pos":[11.6,8],"yaw":-90},
  foe("gk2_ma","pyre","gk2_marver",[-2,-3],1.3,1.0,name="Kiln Hand",role="striker"),
  foe("gk2_mb","keeper","gk2_marver",[3,3],1.7,1.3,name="Marver Hand"),
  foe("gk2_crowner","pyre","gk2_crown",[0,0],1.9,1.0,name="The Crown Spinner",role="striker",alone=True),
  {"id":"gk2_cchest","type":"chest","gold":200,"room":"gk2_crown","pos":[-8,-6],"yaw":90,"opens_on":["foe:gk2_crowner"],"hint":"Not while the crown is spun.","mats":{"cinder":2,"ember_ore":1}},
  foe("gk2_sa","seer","gk2_seconds",[2,-2],1.4,0.8,name="Glass Seer",role="hexer"),
  foe("gk2_sb","brute","gk2_seconds",[-2,2],2.6,1.6,name="Batch Carrier",role="striker"),
  {"id":"gk2_schest","type":"chest","gold":220,"room":"gk2_seconds","pos":[8,6],"yaw":-90,"opens_on":["foe:gk2_sa","foe:gk2_sb"],"hint":"Not while the seconds are sorted.","mats":{"ember_ore":3}},
  foe("gk2_blower","pyre","gk2_floor",[0,-3],2.6,1.05,rank="elite",name="The Journeyman",role="striker"),
  {"id":"gk2_down","type":"stairs","to":3,"room":"gk2_floor","pos":[0,-10.6],"opens_on":["foe:gk2_blower"],"hint":"The Journeyman keeps the stair."},
  {"id":"gk2_vchest","type":"chest","gold":300,"vault":True,"room":"gk2_vault","pos":[0,4.6],"yaw":180,"mats":{"ember_ore":4,"cinder":2}}],
 "pieces":[
  {"id":"gk2_sign","type":"sign_lock","role":"taught","room":"gk2_marver","pos":[-11.6,0],"yaw":90,"clue":"shown","order":"LURD"},
  {"id":"gk2_shards","type":"shards","role":"test","room":"gk2_long","pos":[15,0],"rect":[-66,0,32,8],"lines":[1.7,4.7,7.7,10.7,17.5,20.5,23.5,26.5,29.5],"pattern":[0,0,0,0,0,1,2,3,4],"stagger":0.3,"calm":True},
  {"id":"gk2_gong","type":"deflect","role":"taught","room":"gk2_bolt","pos":[-5,-7.6],"label":"The statue","spots":[[0,2.5]],"targets":[[7.5,-7.9,1.9]],"interval":1.2},
  {"id":"gk2_walk","type":"shards","role":"twist","room":"gk2_mid","pos":[-9,0],"rect":[60,0,20,8],"lines":[1.7,4.7,15.3,18.3]},
  {"id":"gk2_lever","type":"lever","role":"free","room":"gk2_mid","pos":[0,-1.5],"label":"The floor bar"},
  {"id":"gk2_logs","type":"gather","side":True,"role":"free","kind":"chop","level":12,"work":6,"link":"gk2_s1","room":"gk2_rest","pos":[0,13.9],"label":"The stacked kiln wood"}]}

# ---------------- floor 3: The Kiln
f3={"start":{"room":"gk3_rest","pos":[0,5],"yaw":0},"theme":{"tint":"deep"},
 "rooms":[
  {"id":"gk3_rest","name":"The Stoke Hole","rect":[0,0,26,30],"lamps":[[-12,-14]]},
  {"id":"gk3_smoke","name":"The Smoke Loft","rect":[-30.5,0,24,18],"dark":True,"laws":["dark"],"lamps":[]},
  {"id":"gk3_fast","name":"The Quick Pipes","rect":[-60,0,24,8],"pillars":False,"no_jump":True,"lamps":[[11,-3]]},
  {"id":"gk3_west","name":"The Damper","rect":[-87.5,0,20,18],"lamps":[]},
  {"id":"gk3_wicks","name":"The Pilot Lights","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"gk3_slag","name":"The Slag Pit","rect":[60,0,24,18],"laws":["brittle"],"lamps":[[11,-8]]},
  {"id":"gk3_throat","name":"The Throat","rect":[0,-32,8,24],"pillars":False,"no_jump":True,"lamps":[]},
  {"id":"gk3_ring","name":"The Annealer's Ring","rect":[0,-61.75,30,25.5],"laws":["brittle"],"lamps":[[14,11.75]]},
  {"id":"gk3_kiln","name":"The Kiln","wall":14,"rect":[0,-94.5,32,30],"lamps":[[-14,13],[14,13]],
   "laws":[{"law":"stands","guard":4.2,"order":["brittle","dark",["brittle","dark"]],"say":["The fires are banked. It works by feel now.","It opens every damper. Nothing here will hold."]}]},
  {"id":"gk3_vault","name":"The Master's Shelf","rect":[0,26,16,12],"lamps":[]}],
 "links":[
  xl("gk3_w1","gk3_rest","gk3_smoke",-15.75),
  xl("gk3_w2","gk3_smoke","gk3_fast",-45.25,door={"opens_on":["foe:gk3_sa","foe:gk3_sb"],"hint":"Not while something breathes in the smoke."}),
  xl("gk3_w3","gk3_fast","gk3_west",-74.75),
  xl("gk3_e1","gk3_rest","gk3_wicks",15.75),
  xl("gk3_e2","gk3_wicks","gk3_slag",45.25,door={"opens_on":["piece:gk3_pilot"],"hint":"It waits for two pilot lights."}),
  zl("gk3_n1","gk3_rest","gk3_throat",-17.5,door={"opens_on":["piece:gk3_damper","foe:gk3_ga","foe:gk3_gb"],"hint":"Two bars. One is the damper's, one is held at the slag pit."}),
  zl("gk3_n2","gk3_throat","gk3_ring",-46.5),
  zl("gk3_n3","gk3_ring","gk3_kiln",-77,door={"opens_on":["foe:gk3_annealer"],"hint":"The Annealer keeps this door."}),
  zl("gk3_s1","gk3_rest","gk3_vault",17.5,door={"opens_on":["piece:gk3_seam"],"hint":"Bricked up in a hurry, and badly. A pick would have it down."})],
 "ents":[
  {"id":"gk3_shrine","type":"shrine","room":"gk3_rest","pos":[11.6,8],"yaw":-90},
  foe("gk3_sa","keeper","gk3_smoke",[-3,-2],1.8,1.3,name="Smoke Walker"),
  foe("gk3_sb","pyre","gk3_smoke",[3,2],1.3,1.0,name="Kiln Hand",role="striker"),
  {"id":"gk3_wchest","type":"chest","gold":240,"room":"gk3_west","pos":[-8,-6],"yaw":90,"mats":{"cinder":3}},
  foe("gk3_ga","pyre","gk3_slag",[-3,-3],1.4,0.95,name="Kiln Hand",role="striker"),
  foe("gk3_gb","brute","gk3_slag",[3,1],2.8,1.5,name="Slag Raker",role="striker"),
  {"id":"gk3_gchest","type":"chest","gold":260,"room":"gk3_slag","pos":[9.8,6],"yaw":-90,"opens_on":["foe:gk3_ga","foe:gk3_gb"],"hint":"Not while the pit is raked.","mats":{"ember_ore":3,"cinder":1}},
  foe("gk3_annealer","pyre","gk3_ring",[0,-3],2.9,1.0,rank="elite",name="The Annealer",role="striker"),
  foe("gk3_blower","glassblower","gk3_kiln",[0,-2.7],4.2,1.1,rank="guardian",name="The Glassblower",notice=30),
  {"id":"gk3_out","type":"exit","room":"gk3_kiln","pos":[0,-14.2],"opens_on":["foe:gk3_blower"],"hint":"Not while the Glassblower has breath."},
  {"id":"gk3_vchest","type":"chest","gold":380,"vault":True,"room":"gk3_vault","pos":[0,4.6],"yaw":180,"mats":{"ember_ore":5,"cinder":3}}],
 "pieces":[
  {"id":"gk3_shards","type":"shards","role":"test","room":"gk3_fast","pos":[9,0],"rect":[-60,0,20,8],"lines":[1.7,4.7,7.7,10.7,13.7,16.7],"pattern":[0,1,2,3,4,5],"stagger":0.3,"calm":True},
  {"id":"gk3_damper","type":"lever","role":"free","room":"gk3_west","pos":[-8,2],"label":"The damper"},
  {"id":"gk3_pilot","type":"lantern","role":"twist","room":"gk3_wicks","pos":[-9.8,6.5],"label":"The lit lantern","dark":[[9.5,-5],[9.5,6.5]],"burn":14},
  {"id":"gk3_gullet","type":"shards","role":"twist","room":"gk3_throat","pos":[0,9],"rect":[0,-32,8,20],"lines":[1.7,4.7,7.7,12.3,15.3,18.3],"period":1.1},
  {"id":"gk3_seam","type":"gather","side":True,"role":"free","kind":"mine","level":12,"work":8,"link":"gk3_s1","room":"gk3_rest","pos":[0,13.9],"label":"The hasty brickwork"}]}


# ================ second pass (23 Dec): each west wing goes on north and comes back to the hub's side by a barred door
def room(f,r): f["rooms"].append(r)
def link(f,l): f["links"].append(l)
def ent(f,e): f["ents"].append(e)
def piece(f,p): f["pieces"].append(p)
def drop(f,k,id): f[k][:]=[x for x in f[k] if x["id"]!=id]
def get(f,k,id): return [x for x in f[k] if x["id"]==id][0]
PIT=["##x###x","#.##.##","x####xx","###.###"]

get(f1,"rooms","gk1_rest")["lamps"]=[[-12,-14]]
get(f2,"rooms","gk2_long")["lamps"]=[]
get(f2,"rooms","gk2_mid")["lamps"]=[]
# ---- floor 1: the pot stacks, the rack pipes with something waiting at their end, the kick wheel
room(f1,{"id":"gk1_stack","name":"The Pot Stacks","rect":[-87.5,-23,20,18],"laws":["brittle"],"lamps":[]})
room(f1,{"id":"gk1_rack","name":"The Rack Pipes","rect":[-60,-23,24,8],"pillars":False,"no_jump":True,"lamps":[]})
room(f1,{"id":"gk1_kick","name":"The Kick Wheel","rect":[-31.5,-23,22,18],"lamps":[[10,-8]]})
link(f1,zl("gk1_w4","gk1_tally","gk1_stack",-11.5,x=-87.5))
link(f1,xl("gk1_w5","gk1_stack","gk1_rack",-74.75,z=-23,door={"opens_on":["foe:gk1_pa","foe:gk1_pb"],"hint":"Not while the stacks are minded."}))
link(f1,xl("gk1_w6","gk1_rack","gk1_kick",-45.25,z=-23))
link(f1,zl("gk1_cut","gk1_kick","gk1_cull",-11.5,x=-31.5,door={"opens_on":["room:gk1_kick"],"hint":"Barred from the far side."}))
ent(f1,foe("gk1_pa","brute","gk1_stack",[-3,-2],2.4,1.5,name="Pot Carrier",role="striker"))
ent(f1,foe("gk1_pb","pyre","gk1_stack",[3,2],1.2,0.95,name="Kiln Hand",role="striker"))
ent(f1,foe("gk1_hound","keeper","gk1_kick",[-5,0],1.7,1.3,name="The Wheel Minder",chase=True))
ent(f1,{"id":"gk1_kchest","type":"chest","gold":180,"room":"gk1_kick","pos":[8.6,6],"yaw":-90,"mats":{"cinder":2,"ember_ore":1}})
drop(f1,"pieces","gk1_lever")
piece(f1,{"id":"gk1_rackp","type":"shards","role":"test","room":"gk1_rack","pos":[-9,0],"rect":[-60,-23,20,8],"lines":[1.7,4.7,7.7,13.5,16.5]})
piece(f1,{"id":"gk1_lever","type":"lever","role":"free","room":"gk1_kick","pos":[8,-6],"label":"The yard bar"})
get(f1,"links","gk1_n1")["door"]["hint"]="Two bars. One is worked from the kick wheel, past both runs of pipes; one is held at the long bench."

# ---- floor 2: the cane racks, a gong that hangs in the middle of the pipes, the lehr and what is behind it
room(f2,{"id":"gk2_cane","name":"The Cane Racks","rect":[-99.5,-23,20,18],"lamps":[[-9,-8]]})
room(f2,{"id":"gk2_gap","name":"The Gong Pipes","rect":[-66,-23,36,18],"pillars":False,"no_jump":True,"lamps":[]})
room(f2,{"id":"gk2_lehr","name":"The Lehr","rect":[-31.5,-23,22,18],"lamps":[[10,7.5]]})
room(f2,{"id":"gk2_hid","name":"The Master's Colours","rect":[-31.5,-43,16,12],"lamps":[]})
link(f2,zl("gk2_w4","gk2_crown","gk2_cane",-11.5,x=-99.5,door={"opens_on":["foe:gk2_crowner"],"hint":"Not while the crown is spun."}))
link(f2,xl("gk2_w5","gk2_cane","gk2_gap",-86.75,z=-23,door={"opens_on":["foe:gk2_ka","foe:gk2_kb"],"hint":"Not while the canes are pulled."}))
link(f2,xl("gk2_w6","gk2_gap","gk2_lehr",-45.25,z=-23,door={"opens_on":["piece:gk2_gong2"],"hint":"It answers to the gong among the pipes."}))
link(f2,zl("gk2_cut","gk2_lehr","gk2_marver",-11.5,x=-31.5,door={"opens_on":["room:gk2_lehr"],"hint":"Barred from the far side."}))
link(f2,zl("gk2_hide","gk2_lehr","gk2_hid",-34.5,x=-31.5,door={"opens_on":["piece:gk2_other"],"hint":"A door nobody uses. The glass men by it hold their rods four ways."}))
ent(f2,foe("gk2_ka","keeper","gk2_cane",[-3,-2],1.7,1.3,name="Cane Puller"))
ent(f2,foe("gk2_kb","seer","gk2_cane",[3,2],1.4,0.8,name="Glass Seer",role="hexer"))
ent(f2,{"id":"gk2_lchest","type":"chest","gold":210,"room":"gk2_lehr","pos":[8.6,6],"yaw":-90,"mats":{"ember_ore":2,"cinder":1}})
ent(f2,{"id":"gk2_hchest","type":"chest","gold":420,"vault":True,"room":"gk2_hid","pos":[0,-4.6],"mats":{"ember_ore":5,"cinder":4}})
piece(f2,{"id":"gk2_cross","type":"shards","role":"twist","room":"gk2_gap","pos":[-17,0],"rect":[-66,-23,32,18],"lines":[1.7,4.7,7.7,24.3,27.3,30.3]})
piece(f2,{"id":"gk2_gong2","type":"deflect","role":"twist","room":"gk2_gap","pos":[-4,-7.6],"label":"The statue","spots":[[0,2.5]],"targets":[[5.5,-7.9,1.9]],"interval":1.2})
piece(f2,{"id":"gk2_bar","type":"lever","role":"free","room":"gk2_lehr","pos":[8,-6],"label":"The lehr bar"})
piece(f2,{"id":"gk2_other","type":"sign_lock","role":"free","side":True,"secret":True,"room":"gk2_lehr","pos":[0,-8.6],"clue":"statues","order":"RDLU","statues":[[-7,-7.8],[-4.3,-7.8],[4.3,-7.8],[7,-7.8]]})
n=get(f2,"links","gk2_n1")["door"]
n["opens_on"]=["piece:gk2_lever","piece:gk2_bar"]
n["hint"]="Two bars. One is worked from the middle of the pipe walk, one from the lehr, past the crown glass and the gong."

# ---- floor 3: the flue, a paper walk over the kiln pit straight after it, the damper
get(f3,"rooms","gk3_west")["name"]="The Flue Foot"
room(f3,{"id":"gk3_flue","name":"The Flue","rect":[-87.5,-25.5,8,23],"pillars":False,"no_jump":True,"lamps":[]})
room(f3,{"id":"gk3_walk","name":"The Pit Walk","rect":[-65,-29,26,20],"floor":False,"strips":[{"rect":[-75.75,-29,4.5,20]},{"rect":[-54.25,-29,4.5,20]}],"nav":[[-10.75,-2],[10.75,-2]],"lamps":[[-12,9]]})
room(f3,{"id":"gk3_pit","name":"The Kiln Pit","rect":[-65,-29,26,20],"y":-4,"wall":14.1,"lamps":[]})
room(f3,{"id":"gk3_damp","name":"The Damper","rect":[-34.5,-24.5,24,21],"laws":["brittle"],"lamps":[]})
link(f3,zl("gk3_w4","gk3_west","gk3_flue",-11.5,x=-87.5))
link(f3,xl("gk3_w5","gk3_flue","gk3_walk",-80.75,z=-31))
link(f3,{"id":"gk3_f1","a":"gk3_walk","b":"gk3_pit","kind":"fall","at":[-65,-23.05]})
link(f3,{"id":"gk3_c1","a":"gk3_pit","b":"gk3_walk","floors":[{"rect":[-66,-20.95,15,3.74],"y":0,"y2":-4,"axis":"x"},{"rect":[-74.6,-20.95,0.5,0.5],"y":0,"flat":True},{"rect":[-76.5,-31,0.5,0.5],"y":0,"flat":True}]})
link(f3,xl("gk3_w6","gk3_walk","gk3_damp",-49.25,z=-31))
link(f3,zl("gk3_cut","gk3_damp","gk3_smoke",-11.5,x=-32,door={"opens_on":["room:gk3_damp"],"hint":"Barred from the far side."}))
ent(f3,foe("gk3_stoker","brute","gk3_pit",[4,-4],2.6,1.5,name="The Pit Stoker",role="striker",chase=True))
ent(f3,{"id":"gk3_pchest","type":"chest","gold":230,"room":"gk3_pit","pos":[11.5,-8],"mats":{"cinder":3}})
ent(f3,foe("gk3_da","keeper","gk3_damp",[-3,-2],1.9,1.3,name="Damper Hand"))
ent(f3,foe("gk3_db","seer","gk3_damp",[4,3],1.5,0.85,name="Glass Seer",role="hexer"))
drop(f3,"pieces","gk3_damper")
piece(f3,{"id":"gk3_fluep","type":"shards","role":"test","room":"gk3_flue","pos":[0,9.5],"rect":[-87.5,-23.5,8,13],"lines":[1.7,4.7,7.7,10.7],"pattern":[0,1,2,3],"stagger":0.3})
piece(f3,{"id":"gk3_paper","type":"falling_floor","role":"test","room":"gk3_walk","pos":[-10.75,-2],"rect":[-65,-31,17,12],"tear":0.48,"map":PIT})
piece(f3,{"id":"gk3_damper","type":"lever","role":"free","room":"gk3_damp","pos":[9,-7],"label":"The damper"})
get(f3,"links","gk3_n1")["door"]["hint"]="Two bars. One is the damper's, past the flue and the pit walk; one is held at the slag pit."
get(f3,"rooms","gk3_wicks")["pillars"]=False
piece(f3,{"id":"gk3_veil","type":"shards","role":"twist","room":"gk3_wicks","pos":[-9,0],"rect":[30.5,0,20,18],"lines":[10.0]})
b=get(f3,"rooms","gk3_kiln")["laws"][0]
b["guard"]=6.8
get(f3,"ents","gk3_blower")["hp"]=4.8

kiln={"name":"The Glass Kiln","level":24,"needs":{"blade":24,"guard":20,"agility":16},"strikes":"ember","par":1300,"fall_hurt":0.15,
 "entrance":{"quest":"hall_glass","at":[-33,-160],"yaw":0},"reward":{"gold":1200,"item":"kiln_edge"},"return":["brittle","dark","oath"],"theme":{"kit":"glass","wall":10.5},"floors":[f1,f2,f3]}

test={"name":"The Glass Test Hall","level":24,"par":300,"entrance":{"test":True,"at":[-10,16],"yaw":0},"reward":{"gold":25},"theme":{"kit":"glass","wall":7},
 "floors":[{"start":{"room":"tg_yard","pos":[0,2],"yaw":0},
  "rooms":[{"id":"tg_yard","name":"The Yard","rect":[0,0,12,12]},
   {"id":"tg_pipes","name":"The Pipes","rect":[0,-19,8,20],"pillars":False,"no_jump":True},
   {"id":"tg_end","name":"The Glass Room","rect":[0,-37,12,12],"laws":[{"law":"brittle","cut":1.4,"hurt":1.4}]}],
  "links":[{"id":"tg_a","a":"tg_yard","b":"tg_pipes","rect":[0,-7.5,4,3.4],"axis":"z"},{"id":"tg_b","a":"tg_pipes","b":"tg_end","rect":[0,-30,4,3.4],"axis":"z"}],
  "ents":[{"id":"tg_back","type":"exit","clear":False,"room":"tg_yard","pos":[-4.8,1],"yaw":90,"label":"The way back"},
   foe("tg_guard","keeper","tg_end",[0,-1],0.8,1.0,name="Glass Guard"),
   {"id":"tg_out","type":"exit","opens_on":["foe:tg_guard","piece:tg_shards"],"room":"tg_end","pos":[0,-5.2]}],
  "pieces":[{"id":"tg_shards","type":"shards","room":"tg_pipes","pos":[0,8.6],"rect":[0,-19,8,16],"lines":[1.7,4.7,7.7,13.5]}]}]}

def c(o): return json.dumps(o, ensure_ascii=False)
def hall_text(id,h):
    out=['  "%s": {'%id]
    for k,v in h.items():
        if k!='floors': out.append('   %s: %s,'%(c(k),c(v)))
    out.append('   "floors": [')
    for n,f in enumerate(h['floors']):
        out.append('    {')
        out.append('     "start": %s,'%c(f['start']))
        if 'theme' in f: out.append('     "theme": %s,'%c(f['theme']))
        for i,k in enumerate(('rooms','links','ents','pieces')):
            out.append('     "%s": ['%k)
            out+= ['      %s%s'%(c(x),',' if j<len(f[k])-1 else '') for j,x in enumerate(f[k])]
            out.append('     ]'+(',' if k!='pieces' else ''))
        out.append('    }'+(',' if n<len(h['floors'])-1 else ''))
    out.append('   ]')
    out.append('  }')
    return '\n'.join(out)

s=open(P).read()
# each of ours is replaced where it stands (the joined file keeps the halls for players before the test halls)
for id,h in (('glass_kiln',kiln),('test_glass',test)):
    m=re.search(r'  "%s": \{\n.*?\n  \}(,?)\n'%id,s,flags=re.S)
    assert m, id
    s=s[:m.start()]+hall_text(id,h)+m.group(1)+'\n'+s[m.end():]
fl=s.split('\n')[1]
for k in ('lines','thick','stagger','dash','cut'):
    if '"%s"'%k not in fl: fl=fl[:fl.rindex(']')]+', "%s"]'%k+fl[fl.rindex(']')+1:]
s=s.replace(s.split('\n')[1],fl,1)
json.loads(s)
open(P,'w').write(s)
print('ok')

import subprocess
subprocess.run(['python3', 'tools/halls/dwellers.py'], check=True)  # the hall's dwellers back in
