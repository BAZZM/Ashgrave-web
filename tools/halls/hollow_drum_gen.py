import json,re
P='game/data/dungeons.json'
txt=open(P).read()
d=json.loads(txt)
h=d['halls']['hollow_drum']
def door(on,hint,axis,**k):
    o={"opens_on":on,"hint":hint,"axis":axis}; o.update(k); return o
# ---------------- floor 1: the drum yard (a dojo court with two terraces by the stair's ramp, a wing to each side)
f1={"start":{"room":"hd1_door","pos":[0,5],"yaw":0},
"rooms":[
 {"id":"hd1_door","name":"The Skin Door","rect":[0,29,20,18],"lamps":[[-9.2,7.8]]},
 {"id":"hd1_hub","name":"The Drum Yard","rect":[0,0,28,30],"lamps":[[13,14]],"strips":[
   {"rect":[-9,-11.5,10,7],"y":0.4},{"rect":[-9,-12,10,6],"y":0.8},{"rect":[-9,-12.5,10,5],"y":1.2},
   {"rect":[9,-11.5,10,7],"y":0.4},{"rect":[9,-12,10,6],"y":0.8},{"rect":[9,-12.5,10,5],"y":1.2}]},
 {"id":"hd1_loft","name":"The Stick Loft","rect":[-33.5,11,28,14],"lamps":[[-13,-6]]},
 {"id":"hd1_court","name":"The Gong Court","rect":[-64,0,24,39],"lamps":[[11,18.5]],"strips":[{"rect":[-58,-1,7,7.5],"y":0.4},{"rect":[-57,-1,5,5.4],"y":0.8}],"nav":[[8,14.5],[0,3],[8,-9],[8,-14.5]]},
 {"id":"hd1_range","name":"The Answering Room","rect":[-33.5,-9,28,18],"lamps":[]},
 {"id":"hd1_pit","name":"The Marching Floor","rect":[31.5,2,24,24],"lamps":[[11,11]],"laws":[{"law":"tempo","beat":1.1}]},
 {"id":"hd1_row","name":"The Bearers' Row","rect":[61,2,24,14],"lamps":[]},
 {"id":"hd1_mute","name":"The Slack Room","rect":[31.5,-23,24,16],"lamps":[]},
 {"id":"hd1_end","name":"The Tally Stair","rect":[0,-33.25,28,25.5],"y":1.2,"lamps":[[13,11.75]],"laws":[{"law":"tempo","beat":1.0}]},
 {"id":"hd1_vault","name":"The Hide Store","rect":[-33.5,29,16,12],"lamps":[]}],
"links":[
 {"id":"hd1_l1","a":"hd1_door","b":"hd1_hub","rect":[0,17.5,6,5.6],"axis":"z","door":door(["piece:hd1_first"],"Four drums stand round a mark on the floor. The door is listening.","z")},
 {"id":"hd1_a1","a":"hd1_hub","b":"hd1_loft","rect":[-16.75,10.5,6.1,6],"axis":"x"},
 {"id":"hd1_a2","a":"hd1_loft","b":"hd1_court","rect":[-49.75,14.5,6.1,6],"axis":"x","door":door(["piece:hd1_roll"],"The drums in the loft want it twice, and quicker the second time.","x")},
 {"id":"hd1_a3","a":"hd1_court","b":"hd1_range","rect":[-49.75,-14.5,6.1,6],"axis":"x","door":door(["piece:hd1_gong"],"A gong hangs in the court. A sword will not ring it.","x")},
 {"id":"hd1_a4","a":"hd1_hub","b":"hd1_range","rect":[-16.75,-4.5,6.1,6],"axis":"x","door":door(["piece:hd1_echo"],"Barred from the other side. Something in there is waiting to be answered.","x")},
 {"id":"hd1_b1","a":"hd1_hub","b":"hd1_pit","rect":[16.75,8,6.1,6],"axis":"x"},
 {"id":"hd1_b2","a":"hd1_pit","b":"hd1_row","rect":[46.25,2,6.1,6],"axis":"x","door":door(["foe:hd1_left","foe:hd1_right"],"Not while they march.","x")},
 {"id":"hd1_b3","a":"hd1_pit","b":"hd1_mute","rect":[31.5,-12.5,6,5.6],"axis":"z","door":door(["foe:hd1_left","foe:hd1_right"],"Not while they march.","z")},
 {"id":"hd1_l7","a":"hd1_hub","b":"hd1_end","floors":[{"rect":[0,-17.75,6,6.1],"y":1.2,"y2":0,"axis":"z"}],"door":door(["piece:hd1_echo","foe:hd1_sling"],"Two bars. One waits for an answer in the west, one is held in the slack room in the east.","z",at=[0,-15.3],y=0)},
 {"id":"hd1_l3","a":"hd1_loft","b":"hd1_vault","rect":[-33.5,20.5,6,5.6],"axis":"z","door":door(["piece:hd1_seam"],"The wall is cracked, and hollow behind. A pick would tell.","z")}],
"ents":[
 {"id":"hd1_back","type":"exit","clear":False,"room":"hd1_door","pos":[-9.8,3],"yaw":90,"label":"The way back"},
 {"id":"hd1_shrine","type":"shrine","room":"hd1_hub","pos":[-9,-13.4]},
 {"id":"hd1_chest","type":"chest","gold":70,"room":"hd1_hub","pos":[9,-13.4],"mats":{"iron_ore":2}},
 {"id":"hd1_left","type":"foe","kind":"brute","room":"hd1_pit","pos":[-3,-4],"name":"Left Stick","hp":1.1,"dmg":1.0},
 {"id":"hd1_right","type":"foe","kind":"hexer","room":"hd1_pit","pos":[4,-8],"name":"Right Stick","role":"hexer","hp":1.4,"dmg":1.1},
 {"id":"hd1_bearer","type":"foe","kind":"brute","room":"hd1_row","pos":[3,-1],"name":"Drum Bearer","hp":1.2,"dmg":1.05},
 {"id":"hd1_load","type":"chest","gold":60,"room":"hd1_row","pos":[10.4,0],"yaw":-90,"opens_on":["foe:hd1_bearer"],"hint":"Not while the bearer stands over it.","mats":{"oak_log":2}},
 {"id":"hd1_sling","type":"foe","kind":"slinger","room":"hd1_mute","pos":[3,-3],"name":"Slack Hand","role":"archer","hp":1.1,"dmg":1.0},
 {"id":"hd1_spoil","type":"chest","gold":80,"room":"hd1_mute","pos":[5,-6.8],"opens_on":["foe:hd1_sling"],"hint":"Not while the sling is loaded.","mats":{"iron_ore":2}},
 {"id":"hd1_tally","type":"foe","kind":"brute","room":"hd1_end","pos":[0,-3],"name":"The Tally Drummer","rank":"elite","hp":2.6,"dmg":1.1},
 {"id":"hd1_hides","type":"chest","gold":160,"room":"hd1_vault","pos":[-6.6,0],"vault":True,"yaw":90,"mats":{"iron_ore":4,"oak_log":3}},
 {"id":"hd1_down","type":"stairs","to":2,"room":"hd1_end","pos":[0,-11.6],"opens_on":["foe:hd1_tally"],"hint":"The Tally Drummer keeps the stair."}],
"pieces":[
 {"id":"hd1_first","type":"drum","role":"taught","room":"hd1_door","pos":[-5.5,-2],"label":"The door drums","phrase":"LRU","beat":1.1},
 {"id":"hd1_roll","type":"drum","role":"test","room":"hd1_loft","pos":[4,-3.4],"label":"The stick drums","phrase":"LRLR","beat":0.95,"bars":2,"tempo_up":0.12},
 {"id":"hd1_seam","type":"gather","side":True,"role":"free","kind":"mine","level":12,"work":6,"link":"hd1_l3","room":"hd1_loft","pos":[0,5.9],"label":"The cracked wall"},
 {"id":"hd1_gong","type":"deflect","role":"taught","room":"hd1_court","pos":[-7.2,-9.75],"label":"The statue","spots":[[1.2,0.9]],"targets":[[7.2,-10.15,1.9]],"interval":1.5,"dmg":0.6},
 {"id":"hd1_echo","type":"drum","role":"test","room":"hd1_range","pos":[4,-4.5],"label":"The answering drums","phrase":"RLU","beat":1.0,"echo":True}]}
# ---------------- floor 2: the ring about the pit
f2={"start":{"room":"hd2_hub","pos":[0,5],"yaw":0},
"rooms":[
 {"id":"hd2_hub","name":"The Rolling Floor","rect":[0,30.5,30,20],"lamps":[[14,9]]},
 {"id":"hd2_row","name":"The Belled Row","rect":[-32.5,30.5,24,20],"lamps":[[-11,9]]},
 {"id":"hd2_court","name":"The Calling Court","rect":[-32.5,0,24,30],"lamps":[[-11,-14]]},
 {"id":"hd2_range","name":"The Counterweight","rect":[-32.5,-30.5,24,20],"lamps":[[-11,-9]]},
 {"id":"hd2_north","name":"The Listening Gallery","rect":[0,-30.5,30,20],"lamps":[[14,-9]]},
 {"id":"hd2_loft","name":"The Echo Loft","rect":[32.5,30.5,24,20],"lamps":[[11,9]]},
 {"id":"hd2_pit","name":"The Stamping Ground","rect":[32.5,0,24,30],"lamps":[[11,14]],"laws":[{"law":"tempo","beat":0.95}]},
 {"id":"hd2_mute","name":"The Deaf Room","rect":[32.5,-30.5,24,20],"lamps":[],"dark":True,"laws":["dark",{"law":"tempo","beat":1.0}]},
 {"id":"hd2_end","name":"The Drum Pit","rect":[0,0,30,30],"lamps":[[14,14]],"pillars":False,"strips":[{"rect":[0,0,9,9],"y":0.4},{"rect":[0,0,6.5,6.5],"y":0.8}],"laws":["no_dodge",{"law":"tempo","beat":0.85}]},
 {"id":"hd2_vault","name":"The Rope Store","rect":[-32.5,52,16,12],"lamps":[]},
 {"id":"hd2_secret","name":"The Maker's Bench","rect":[0,-52,16,12],"lamps":[]}],
"links":[
 {"id":"hd2_a1","a":"hd2_hub","b":"hd2_row","rect":[-17.75,30.5,6.1,6],"axis":"x"},
 {"id":"hd2_a2","a":"hd2_row","b":"hd2_court","rect":[-32.5,17.75,6,6.1],"axis":"z","door":door(["piece:hd2_bells"],"Two of them, each under a bell. Bells are rung in an order.","z")},
 {"id":"hd2_a3","a":"hd2_court","b":"hd2_range","rect":[-32.5,-17.75,6,6.1],"axis":"z","door":door(["piece:hd2_call"],"The court's drums call. Miss them often and something else answers.","z")},
 {"id":"hd2_a4","a":"hd2_range","b":"hd2_north","rect":[-17.75,-30.5,6.1,6],"axis":"x","door":door(["piece:hd2_weight"],"A shutter on a weight. The chain hangs on the west side.","x",look="gate")},
 {"id":"hd2_b1","a":"hd2_hub","b":"hd2_loft","rect":[17.75,30.5,6.1,6],"axis":"x"},
 {"id":"hd2_b2","a":"hd2_loft","b":"hd2_pit","rect":[32.5,17.75,6,6.1],"axis":"z","door":door(["piece:hd2_echo"],"It plays four, then waits for four.","z")},
 {"id":"hd2_b3","a":"hd2_pit","b":"hd2_mute","rect":[32.5,-17.75,6,6.1],"axis":"z","door":door(["foe:hd2_stamp","foe:hd2_bone"],"Not while they stamp.","z")},
 {"id":"hd2_b4","a":"hd2_mute","b":"hd2_north","rect":[17.75,-30.5,6.1,6],"axis":"x","door":door(["foe:hd2_deaf"],"Barred from the east side. No lamp in there, only the beat.","x")},
 {"id":"hd2_l7","a":"hd2_hub","b":"hd2_end","rect":[0,17.75,6,6.1],"axis":"z","door":door(["piece:hd2_sign"],"Four blank charms. The drums in the Echo Loft, next door, call four, and will call again for anyone who asks.","z")},
 {"id":"hd2_l8","a":"hd2_north","b":"hd2_end","rect":[0,-17.75,6,6.1],"axis":"z","door":door(["piece:hd2_sign"],"Barred from the pit side.","z")},
 {"id":"hd2_l3","a":"hd2_row","b":"hd2_vault","rect":[-32.5,43.25,6,6.1],"axis":"z","door":door(["piece:hd2_ropes"],"Old drum ropes hold the shutter. An axe would clear them.","z")},
 {"id":"hd2_l9","a":"hd2_north","b":"hd2_secret","rect":[0,-43.25,6,6.1],"axis":"z","door":door(["piece:hd2_bench"],"A plain wall, but it hums when the dusty drums are touched.","z")}],
"ents":[
 {"id":"hd2_shrine","type":"shrine","room":"hd2_hub","pos":[-13.6,6.5],"yaw":90},
 {"id":"hd2_high","type":"foe","kind":"brute","room":"hd2_row","pos":[-4,-2],"name":"High Bell","hp":1.2,"dmg":1.05},
 {"id":"hd2_low","type":"foe","kind":"hatless","room":"hd2_row","pos":[3,-4],"name":"Low Bell","hp":1.1,"dmg":1.0},
 {"id":"hd2_woken","type":"foe","kind":"brute","room":"hd2_court","pos":[6,8],"name":"The One Who Answers","chase":True,"hp":1.3,"dmg":1.1},
 {"id":"hd2_stamp","type":"foe","kind":"hatless","room":"hd2_pit","pos":[-3,-2],"name":"Stamper","hp":1.3,"dmg":1.1},
 {"id":"hd2_bone","type":"foe","kind":"bonesetter","room":"hd2_pit","pos":[4,-6],"name":"Skin Mender","role":"healer","hp":1.2,"dmg":1.0},
 {"id":"hd2_deaf","type":"foe","kind":"hexer","room":"hd2_mute","pos":[4,-3],"name":"The Deaf Hand","role":"hexer","alone":True,"hp":1.5,"dmg":1.15},
 {"id":"hd2_second","type":"foe","kind":"hatless","room":"hd2_end","pos":[0,0],"name":"The Second Stick","rank":"elite","hp":2.8,"dmg":1.15},
 {"id":"hd2_chest","type":"chest","gold":90,"room":"hd2_range","pos":[-6,-7.8],"mats":{"iron_ore":3}},
 {"id":"hd2_coil","type":"chest","gold":190,"room":"hd2_vault","pos":[-6.6,0],"vault":True,"yaw":90,"mats":{"oak_log":4,"iron_ore":3}},
 {"id":"hd2_makers","type":"chest","gold":260,"room":"hd2_secret","pos":[0,-4.6],"vault":True,"mats":{"iron_ore":5,"oak_log":4}},
 {"id":"hd2_down","type":"stairs","to":3,"room":"hd2_end","pos":[-12.8,0],"yaw":90,"opens_on":["foe:hd2_second","piece:hd2_weight","foe:hd2_deaf"],"hint":"The Second Stick keeps the stair, and two bars with him: a weight to lift in the north-west, a hand in the dark in the north-east."}],
"pieces":[
 {"id":"hd2_bells","type":"bells","role":"taught","room":"hd2_row","pos":[0,0],"order":["hd2_high","hd2_low"]},
 {"id":"hd2_ropes","type":"gather","side":True,"role":"free","kind":"chop","level":12,"work":6,"link":"hd2_l3","room":"hd2_row","pos":[0,8.9],"label":"The drum ropes"},
 {"id":"hd2_call","type":"drum","role":"twist","room":"hd2_court","pos":[-5.6,0],"label":"The calling drums","phrase":"LURD","beat":0.9,"tries":2,"shown":False},
 {"id":"hd2_heard","type":"sleeper","room":"hd2_court","foes":["hd2_woken"],"wakes_on":["noise:hd2_call"]},
 {"id":"hd2_weight","type":"gate","role":"test","room":"hd2_range","pos":[10.8,4.6],"yaw":-90,"label":"The shutter","weight":1.0,"swing":2.4,"link":"hd2_a4"},
 {"id":"hd2_echo","type":"drum","role":"test","room":"hd2_loft","pos":[5.6,2],"label":"The echo drums","phrase":"ULRD","beat":0.9,"echo":True},
 {"id":"hd2_sign","type":"sign_lock","role":"test","room":"hd2_hub","pos":[0,-8.6],"clue":"drum","drum":"hd2_echo","order":"ULRD","label":"Blank charms, for the Echo Loft's drums"},
 {"id":"hd2_bench","type":"drum","side":True,"role":"free","room":"hd2_north","pos":[8.5,2],"label":"Dusty drums","phrase":"DRLU","beat":0.8,"echo":True}]}
# ---------------- floor 3: the processional
f3={"start":{"room":"hd3_hub","pos":[0,5],"yaw":0},
"rooms":[
 {"id":"hd3_hub","name":"The Drumhead","rect":[0,0,26,30],"lamps":[[12,14]]},
 {"id":"hd3_row","name":"The Hide Row","rect":[0,-32.5,28,24],"lamps":[[13,-11]],"laws":[{"law":"tempo","beat":0.9}]},
 {"id":"hd3_court","name":"The Long Roll","rect":[-31.5,-32.5,24,24],"lamps":[[-11,-11]]},
 {"id":"hd3_loft","name":"The Memory Loft","rect":[31.5,-32.5,24,24],"lamps":[[11,-11]]},
 {"id":"hd3_pit","name":"The Three Bells","rect":[0,-62,28,24],"lamps":[[-13,-11]],"laws":[{"law":"tempo","beat":0.9}]},
 {"id":"hd3_range","name":"The Thunder Range","rect":[-31.5,-62,24,24],"lamps":[]},
 {"id":"hd3_mute","name":"The Dead Skin","rect":[31.5,-62,24,24],"lamps":[],"laws":["oath",{"law":"tempo","beat":0.8}]},
 {"id":"hd3_end","name":"The Last Bar","rect":[0,-91.5,28,24],"y":1.2,"lamps":[[13,-11]]},
 {"id":"hd3_vault","name":"The Brass Store","rect":[-31.5,-9,16,12],"lamps":[]},
 {"id":"hd3_drum","wall":14,"name":"The Hollow Drum","rect":[0,-124,34,30],"y":2.4,"lamps":[[-15,13],[15,13]],"pillars":False,"laws":h['floors'][2]['rooms'][-1]['laws']}],
"links":[
 {"id":"hd3_a1","a":"hd3_hub","b":"hd3_row","rect":[0,-17.75,6,6.1],"axis":"z"},
 {"id":"hd3_c1","a":"hd3_row","b":"hd3_court","rect":[-16.75,-27.5,6.1,6],"axis":"x"},
 {"id":"hd3_d1","a":"hd3_row","b":"hd3_loft","rect":[16.75,-27.5,6.1,6],"axis":"x"},
 {"id":"hd3_a2","a":"hd3_row","b":"hd3_pit","rect":[0,-47.25,6,6.1],"axis":"z","door":door(["foe:hd3_hide"],"Not while the Hide Keeper holds the avenue.","z")},
 {"id":"hd3_c2","a":"hd3_court","b":"hd3_range","rect":[-31.5,-47.25,6,6.1],"axis":"z","door":door(["piece:hd3_long"],"Six beats, twice over, and the second time does not wait.","z")},
 {"id":"hd3_c3","a":"hd3_range","b":"hd3_pit","rect":[-16.75,-57,6.1,6],"axis":"x","door":door(["piece:hd3_gong"],"Barred from the west side. A gong hangs over it.","x")},
 {"id":"hd3_d2","a":"hd3_loft","b":"hd3_mute","rect":[31.5,-47.25,6,6.1],"axis":"z","door":door(["piece:hd3_echo"],"Five beats, played once. It will not play them twice for nothing.","z")},
 {"id":"hd3_d3","a":"hd3_mute","b":"hd3_pit","rect":[16.75,-57,6.1,6],"axis":"x","door":door(["foe:hd3_dead"],"Barred from the east side. It has sworn something in there.","x")},
 {"id":"hd3_l7","a":"hd3_pit","b":"hd3_end","floors":[{"rect":[0,-76.75,6,6.1],"y":1.2,"y2":0,"axis":"z"}],"door":door(["piece:hd3_gong","foe:hd3_dead","piece:hd3_bells"],"Three bars: the bells in this room, a gong to the west, an oath to the east.","z",at=[0,-74.3],y=0)},
 {"id":"hd3_l8","a":"hd3_end","b":"hd3_drum","floors":[{"rect":[0,-106.25,6,6.1],"y":2.4,"y2":1.2,"axis":"z"}],"door":door(["piece:hd3_last"],"Eight beats with no breath in them. Old Thunderhide is listening for every one.","z",at=[0,-103.8],y=1.2)},
 {"id":"hd3_l3","a":"hd3_court","b":"hd3_vault","rect":[-31.5,-17.75,6,6.1],"axis":"z","door":door(["piece:hd3_seam"],"The wall is cracked, and hollow behind. A pick would tell.","z")}],
"ents":[
 {"id":"hd3_shrine","type":"shrine","room":"hd3_hub","pos":[-11.6,0],"yaw":90},
 {"id":"hd3_hide","type":"foe","kind":"keeper","room":"hd3_row","pos":[0,-6],"name":"Hide Keeper","rank":"elite","hp":2.2,"dmg":1.05},
 {"id":"hd3_one","type":"foe","kind":"hatless","room":"hd3_pit","pos":[0,1],"name":"First Bell","hp":1.2,"dmg":1.05},
 {"id":"hd3_two","type":"foe","kind":"brute","room":"hd3_pit","pos":[-3,-1.5],"name":"Second Bell","hp":1.2,"dmg":1.05},
 {"id":"hd3_three","type":"foe","kind":"slinger","room":"hd3_pit","pos":[3,-1.5],"name":"Third Bell","role":"archer","hp":1.2,"dmg":1.0},
 {"id":"hd3_dead","type":"foe","kind":"keeper","room":"hd3_mute","pos":[3,-4],"name":"The Sworn Stick","hp":1.6,"dmg":1.15},
 {"id":"hd3_hide_chest","type":"chest","gold":110,"room":"hd3_range","pos":[-9,9.6],"yaw":180,"mats":{"iron_ore":3}},
 {"id":"hd3_brass","type":"chest","gold":240,"room":"hd3_vault","pos":[-6.6,0],"vault":True,"yaw":90,"mats":{"iron_ore":6,"oak_log":3}},
 {"id":"hd3_thunder","type":"foe","kind":"thunderhide","room":"hd3_drum","pos":[0,-2.7],"name":"Old Thunderhide","notice":30,"rank":"guardian","hp":5.4,"dmg":1.0},
 {"id":"hd3_out","type":"exit","room":"hd3_drum","pos":[0,-14.2],"opens_on":["foe:hd3_thunder"],"hint":"Not while Old Thunderhide keeps the beat."}],
"pieces":[
 {"id":"hd3_seam","type":"gather","side":True,"role":"free","kind":"mine","level":12,"work":7,"link":"hd3_l3","room":"hd3_court","pos":[0,10.9],"label":"The cracked wall"},
 {"id":"hd3_long","type":"drum","role":"test","room":"hd3_court","pos":[-5.6,-1],"label":"The long roll","phrase":"LRLURD","beat":0.85,"bars":2,"tempo_up":0.12},
 {"id":"hd3_gong","type":"deflect","role":"test","room":"hd3_range","pos":[-3,-7.6],"label":"The statue","spots":[[1.5,2.6]],"targets":[[9,-6.5,1.8]],"volley":2,"interval":1.3,"dmg":0.7},
 {"id":"hd3_echo","type":"drum","role":"test","room":"hd3_loft","pos":[5.6,-1],"label":"The memory drums","phrase":"RULDL","beat":0.85,"echo":True},
 {"id":"hd3_bells","type":"bells","role":"test","room":"hd3_pit","pos":[0,0],"order":["hd3_two","hd3_three","hd3_one"]},
 {"id":"hd3_last","type":"drum","role":"twist","room":"hd3_end","pos":[-8,0],"label":"The last bar","phrase":"LRUDRLUD","beat":0.66,"shown":False}]}
import sys
flat='--flat' in sys.argv
if flat:
    for r in f3['rooms']: r.pop('y',None)
    for l in f3['links']:
        if 'floors' in l:
            l['rect']=l.pop('floors')[0]['rect']; l['axis']='z'; l['door'].pop('at'); l['door'].pop('y')
            door_=l.pop('door'); l['door']=door_
# keep the boss's laws from the file the first time; afterwards they are already there
old3=h['floors'][2]
boss=[r for r in old3['rooms'] if r['id']=='hd3_drum'][0]
f3['rooms'][-1]['laws']=boss['laws']
h['floors']=[f1,f2,f3]
# ---- write the hall's block back, a row a line
j=lambda o: json.dumps(o,ensure_ascii=False)
L=['  "hollow_drum": {']
for k,v in h.items():
    if k!='floors': L.append('   %s: %s,'%(j(k),j(v)))
L.append('   "floors": [')
for n,f in enumerate(h['floors']):
    L.append('    {')
    L.append('     "start": %s,'%j(f['start']))
    keys=['rooms','links','ents','pieces']
    for kk in keys:
        L.append('     "%s": ['%kk)
        rows=f[kk]
        for i,r in enumerate(rows): L.append('      %s%s'%(j(r),',' if i<len(rows)-1 else ''))
        L.append('     ]'+(',' if kk!='pieces' else ''))
    L.append('    }'+(',' if n<2 else ''))
L.append('   ]')
lines=txt.split('\n')
a=lines.index('  "hollow_drum": {'); b=a
while not re.match(r'^  \},?$',lines[b]): b+=1
lines[a:b]=L
out='\n'.join(lines)
assert json.loads(out)['halls']['hollow_drum']==h
open(P,'w').write(out)
print('ok',[len(f['rooms']) for f in h['floors']])

import subprocess
subprocess.run(['python3', 'tools/halls/dwellers.py'], check=True)  # the hall's dwellers back in
