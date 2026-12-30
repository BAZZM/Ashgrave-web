# Writes the halls noodle_house and test_noodle into game/data/dungeons.json (run from the repository root:
# python3 tools/halls/noodle_house_gen.py). The data file is the truth once edited by hand; this is how the first
# layout was made, kept for the next change of its plan.
import json, re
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
STEAM={"law":"steam"}

# ---------------- floor 1: The Kitchen
f1={"start":{"room":"nh1_rest","pos":[0,5],"yaw":0},
 "rooms":[
  {"id":"nh1_rest","name":"The Back Door","rect":[0,0,26,30],"lamps":[[-12,-14],[12,14]]},
  {"id":"nh1_prep","name":"The Prep Line","rect":[-30.5,0,24,18],"lamps":[[-11,-8]]},
  {"id":"nh1_pass","name":"The Pass","rect":[-60,0,24,18],"lamps":[[11,8]]},
  {"id":"nh1_pit","name":"The Dish Pit","rect":[-87.5,0,20,18],"lamps":[[-9,-8]]},
  {"id":"nh1_dry","name":"The Dry Store","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"nh1_cold","name":"No Blades at the Counter","rect":[60,0,24,18],"laws":[STEAM],"lamps":[[11,-8]]},
  {"id":"nh1_range","name":"The Range","rect":[0,-32.75,30,25.5],"laws":[STEAM],"lamps":[[14,11.75]]},
  {"id":"nh1_staff","name":"Staff Only","rect":[0,26,16,12],"lamps":[]}],
 "links":[
  xl("nh1_w1","nh1_rest","nh1_prep",-15.75),
  xl("nh1_w2","nh1_prep","nh1_pass",-45.25,door={"opens_on":["foe:nh1_pa","foe:nh1_pb"],"hint":"Not during prep. Chef's rule, and the cooks keep it."}),
  xl("nh1_w3","nh1_pass","nh1_pit",-74.75,door={"opens_on":["piece:nh1_pour"],"hint":"Nothing leaves the pass until two bowls are right."}),
  xl("nh1_e1","nh1_rest","nh1_dry",15.75),
  xl("nh1_e2","nh1_dry","nh1_cold",45.25,door={"opens_on":["piece:nh1_order"],"hint":"Cut shut. Somebody has pinned table four's order to it."}),
  zl("nh1_n1","nh1_rest","nh1_range",-17.5,door={"opens_on":["piece:nh1_fan","foe:nh1_ca","foe:nh1_cb"],"hint":"Two bars. One is worked from the dish pit, one is held at the counter."}),
  zl("nh1_s1","nh1_rest","nh1_staff",17.5,door={"opens_on":["piece:nh1_staffsign"],"hint":"STAFF ONLY. The stone waiters by it hold their swords four ways."})],
 "ents":[
  {"id":"nh1_back","type":"exit","clear":False,"room":"nh1_rest","pos":[-11.8,8],"yaw":90,"label":"The way back"},
  {"id":"nh1_shrine","type":"shrine","room":"nh1_rest","pos":[11.6,8],"yaw":-90},
  foe("nh1_pa","keeper","nh1_prep",[-3,-2],1.7,1.3,name="Line Cook"),
  foe("nh1_pb","brute","nh1_prep",[3,2],2.5,1.5,name="Pot Boy",role="striker"),
  foe("nh1_wash","brute","nh1_pit",[0,0],3.0,1.6,name="The Dishwasher",role="striker",alone=True),
  {"id":"nh1_pchest","type":"chest","gold":180,"room":"nh1_pit","pos":[-8,-6],"yaw":90,"opens_on":["foe:nh1_wash"],"hint":"Not while there is washing up.","mats":{"trout":2,"iron_ore":2}},
  foe("nh1_ca","keeper","nh1_cold",[-2,-3],1.7,1.3,name="Line Cook"),
  foe("nh1_cb","pyre","nh1_cold",[4,2],1.3,1.0,name="Noodle Puller",role="striker"),
  {"id":"nh1_cchest","type":"chest","gold":160,"room":"nh1_cold","pos":[9.8,6],"yaw":-90,"opens_on":["foe:nh1_ca","foe:nh1_cb"],"hint":"Not while the counter is manned.","mats":{"ember_ore":2}},
  foe("nh1_sous","pyre","nh1_range",[0,-3],2.9,1.05,rank="elite",name="The Sous Chef",role="striker"),
  {"id":"nh1_down","type":"stairs","to":2,"room":"nh1_range","pos":[0,-10.6],"opens_on":["foe:nh1_sous"],"hint":"The Sous Chef keeps the stair. Nobody goes front of house in that state."},
  {"id":"nh1_vchest","type":"chest","gold":320,"vault":True,"room":"nh1_staff","pos":[5.5,4.4],"yaw":180,"mats":{"trout":3,"ember_ore":3,"cinder":2}}],
 "pieces":[
  {"id":"nh1_pour","type":"pour","role":"taught","room":"nh1_pass","pos":[0,-6],"label":"The ladle","bowls":[[0.62,2.6],[0.74,2.2]]},
  {"id":"nh1_fan","type":"lever","role":"free","room":"nh1_pit","pos":[-8,2],"label":"The range bar"},
  {"id":"nh1_order","type":"sign_lock","role":"taught","room":"nh1_dry","pos":[11.6,0],"yaw":-90,"clue":"shown","order":"DLRU","label":"Table four's order"},
  {"id":"nh1_staffsign","type":"sign_lock","side":True,"secret":True,"role":"free","room":"nh1_rest","pos":[0,13.9],"yaw":180,"order":"LDRU","clue":"statues","statues":[[10,13.2],[6,13.2],[-6,13.2],[-10,13.2]],"label":"Staff only"},
  {"id":"nh1_pibb","type":"dweller","side":True,"role":"free","room":"nh1_rest","pos":[-11.3,-8],"yaw":90,"label":"Ogden Pibb","figure":"npc_elder","scale":0.95,"height":1.9,"things":"forms","board":"GRADE\nPENDING","lines":["Do not touch anything. Ogden Pibb, Board of Victuals. This is an inspection.","I came for a noodle house. Nobody told me it was under the square, or armed.","So far: one cat on the rice, nine knives a cook, and soup older than the town.","The soup passes. I do not know how. I have stopped asking the soup."],"ask":{"say":"The Dish Pit, far west, has a range bar. Pull it. I must see the fan turn to sign.","kind":"fact","facts":["piece:nh1_fan"]},"early":"I felt a draught. You pulled the range bar already. Irregular, but I will allow it.","wait":["The range bar, in the Dish Pit. Mind the Dishwasher. He is behind on everything.","No fan, no grade. No grade, and I have to come back. Please."],"after":["It turns. It even extracts. That is the first thing here that does what it says.","Grade: PASS, in pencil. Take my expenses. I am not claiming for this place."],"idle":"The cat outranks me. It is in the report.","again":"You again. I am still on page one. The page keeps getting steamed.","reward":{"gold":110}},
  {"id":"nh1_cat","type":"nap","side":True,"role":"free","room":"nh1_staff","pos":[-4.6,3.6],"yaw":180,"label":"The house cat",
   "note":"THE NOTE SAYS: DO NOT MOVE THE CAT. THE CAT WAS HERE BEFORE THE CLAN. RICE IS NOW KEPT ELSEWHERE.","stir":"IT OPENS ONE EYE. IT HAS SEEN BETTER NINJA. IT CLOSES IT."}]}

# ---------------- floor 2: The Dining Room
f2={"start":{"room":"nh2_rest","pos":[0,5],"yaw":0},"theme":{"tint":"dine"},
 "rooms":[
  {"id":"nh2_rest","name":"The Coat Check","rect":[0,0,26,30],"lamps":[[-12,-14],[12,14]]},
  {"id":"nh2_slurp","name":"The Slurping Gallery","rect":[-30.5,0,24,18],"lamps":[[11,8]]},
  {"id":"nh2_belt","name":"The Conveyor","rect":[-60,0,24,18],"lamps":[[-11,8]]},
  {"id":"nh2_one","name":"Table for One","rect":[-87.5,0,20,18],"laws":[STEAM],"lamps":[[-9,8]]},
  {"id":"nh2_bell","name":"The Order Bell","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"nh2_ticket","name":"The Ticket Rail","rect":[60,0,24,18],"lamps":[[11,-8]]},
  {"id":"nh2_hatch","name":"The Serving Hatch","rect":[87.5,0,20,18],"lamps":[]},
  {"id":"nh2_top","name":"The Top Table","rect":[0,-32.75,30,25.5],"laws":[STEAM],"lamps":[[14,11.75]]}],
 "links":[
  xl("nh2_w1","nh2_rest","nh2_slurp",-15.75),
  xl("nh2_w2","nh2_slurp","nh2_belt",-45.25,door={"opens_on":["foe:nh2_sa","foe:nh2_sb"],"hint":"Not while anyone is still slurping."}),
  xl("nh2_w3","nh2_belt","nh2_one",-74.75,door={"opens_on":["piece:nh2_pour"],"hint":"The belt runs through this wall. So do three bowls, when they are right."}),
  xl("nh2_e1","nh2_rest","nh2_bell",15.75),
  xl("nh2_e2","nh2_bell","nh2_ticket",45.25,door={"opens_on":["piece:nh2_bells"],"hint":"The order bell has not finished."}),
  xl("nh2_e3","nh2_ticket","nh2_hatch",74.75,door={"opens_on":["piece:nh2_order"],"hint":"Cut shut. The order is whatever the bells said, in the order they said it."}),
  zl("nh2_n1","nh2_rest","nh2_top",-17.5,door={"opens_on":["piece:nh2_board","piece:nh2_gong"],"hint":"Two bars. One is worked from the table for one, one answers to the dinner gong."})],
 "ents":[
  {"id":"nh2_shrine","type":"shrine","room":"nh2_rest","pos":[11.6,8],"yaw":-90},
  foe("nh2_sa","keeper","nh2_slurp",[-3,-2],1.8,1.3,name="Line Cook"),
  foe("nh2_sb","pyre","nh2_slurp",[3,2],1.4,1.0,name="Noodle Puller",role="striker"),
  foe("nh2_regular","brute","nh2_one",[0,0],3.3,1.6,name="The Regular",role="striker",alone=True),
  {"id":"nh2_ochest","type":"chest","gold":220,"room":"nh2_one","pos":[-8,-6],"yaw":90,"opens_on":["foe:nh2_regular"],"hint":"Not while the Regular is still eating.","mats":{"trout":3,"cinder":2}},
  foe("nh2_low","keeper","nh2_bell",[3,-4],1.5,1.2,name="Waiter",role="striker",yaw=-90),
  foe("nh2_high","seer","nh2_bell",[3.6,3],1.5,0.85,name="Spice Hand",role="hexer",yaw=-90),
  foe("nh2_ta","pyre","nh2_ticket",[2,-2],1.4,1.0,name="Noodle Puller",role="striker"),
  foe("nh2_tb","brute","nh2_ticket",[-2,2],2.7,1.5,name="Pot Boy",role="striker"),
  {"id":"nh2_hchest","type":"chest","gold":240,"room":"nh2_hatch","pos":[8,6],"yaw":-90,"mats":{"ember_ore":3,"oak_log":2}},
  foe("nh2_head","keeper","nh2_top",[0,-3],3.4,1.45,rank="elite",name="The Head Waiter"),
  {"id":"nh2_down","type":"stairs","to":3,"room":"nh2_top","pos":[0,-10.6],"opens_on":["foe:nh2_head"],"hint":"The Head Waiter will see you to the cellar when he is finished with you."}],
 "pieces":[
  {"id":"nh2_pour","type":"pour","role":"taught","room":"nh2_belt","pos":[0,-6],"label":"The ladle","bowls":[[0.6,2.2],[0.78,1.7],[0.5,1.4]],"slide":0.55},
  {"id":"nh2_board","type":"lever","role":"free","room":"nh2_one","pos":[-8,2],"label":"The top table bar"},
  {"id":"nh2_bells","type":"bells","role":"taught","room":"nh2_bell","pos":[0,0],"order":["nh2_high","nh2_low"],"signs":["UR","LD"]},
  {"id":"nh2_order","type":"sign_lock","role":"twist","room":"nh2_ticket","pos":[11.6,0],"yaw":-90,"clue":"bells","bells":"nh2_bells","order":"URLD","label":"Table nine's order"},
  {"id":"nh2_gong","type":"deflect","role":"taught","room":"nh2_hatch","pos":[-4,-7.6],"label":"The bowl thrower","spots":[[0,2.5]],"targets":[[5.5,-7.9,1.9]],"interval":1.2},
  {"id":"nh2_dot","type":"dweller","side":True,"role":"free","room":"nh2_rest","pos":[-11.3,-8],"yaw":90,"label":"Dot Hargle","figure":"npc_nan","scale":0.95,"height":1.9,"things":"lamp","lines":["Excuse me. Do you work here? No. Nobody who works here ever does.","Dot Hargle. I ordered the number nine at the last full moon. I have the ticket.","They said twenty minutes. I have knitted a scarf since. It is on its third owner."],"ask":{"say":"The Ticket Rail, east, has table nine's order on a lock. Cut it through for me?","kind":"fact","facts":["piece:nh2_order"]},"early":"Was that table nine I heard called? That was you. Oh, you are a good one.","wait":["Table nine, on the Ticket Rail, east. The bells say it first. Listen, then cut.","I would go myself, but I would lose my seat. It is not even a good seat."],"after":["Called at last. It came cold, in the wrong bowl, with a waiter still holding on.","Best meal I have had here. Take this. I was saving it for the tip."],"idle":"I have ordered pudding. I will see you in the spring.","again":"Still here. The pudding is on its way, they say. They said it very warmly.","reward":{"gold":130,"flask":1}}]}

# ---------------- floor 3: The Stock Cellar
f3={"start":{"room":"nh3_rest","pos":[0,5],"yaw":0},"theme":{"tint":"cellar"},
 "rooms":[
  {"id":"nh3_rest","name":"The Cellar Steps","rect":[0,0,26,30],"lamps":[[12,14]]},
  {"id":"nh3_salt","name":"The Salt Store","rect":[-30.5,10.5,24,18],"laws":[STEAM],"lamps":[[-11,-8]]},
  {"id":"nh3_vat","name":"The Stock That Never Stops","rect":[-60,0,24,39],"floor":False,"strips":[{"rect":[-60,15,24,9]},{"rect":[-60,0,0.9,21.6],"beam":True},{"rect":[-60,-15,24,9]}],"lamps":[[11,18.5]],"nav":[[0,15],[0,-15]]},
  {"id":"nh3_stock","name":"The Stockpot","rect":[-60,0,24,39],"y":-4,"wall":14.1,"water":0.1,"lamps":[]},
  {"id":"nh3_bones","name":"The Bone Room","rect":[-30.5,-10.5,24,18],"lamps":[]},
  {"id":"nh3_blind","name":"The Steam Hatch","rect":[30.5,0,24,18],"lamps":[[-11,8]]},
  {"id":"nh3_last","name":"Last Orders","rect":[60,0,24,18],"laws":[STEAM],"lamps":[[11,-8]]},
  {"id":"nh3_loft","name":"The Noodle Loft","rect":[0,-32.75,30,25.5],"laws":[STEAM],"lamps":[[14,11.75]]},
  {"id":"nh3_pot","name":"The Great Pot","wall":14,"rect":[0,-65.5,32,30],"lamps":[[-14,13],[14,13]],
   "laws":[{"law":"stands","guard":6.4,"order":["steam","dark",["steam","regrow"]],
    "say":["She puts the lanterns out with the ladle. \"I could cook this blind. I have.\"","She tastes the stock between blows. It does her good. \"Needs salt. So do you.\""]}]}],
 "links":[
  xl("nh3_a1","nh3_rest","nh3_salt",-15.75,z=10.5),
  xl("nh3_a2","nh3_salt","nh3_vat",-45.25,z=14.5,door={"opens_on":["foe:nh3_sa","foe:nh3_sb"],"hint":"Not while the salt is being counted."}),
  {"id":"nh3_f1","a":"nh3_vat","b":"nh3_stock","kind":"fall","at":[-55.5,0]},
  {"id":"nh3_c1","a":"nh3_stock","b":"nh3_salt","floors":[{"rect":[-54,21.5,6,6],"y":-4,"flat":True},{"rect":[-45.6,22.25,10.8,4.5],"y":-4,"y2":0,"axis":"x"},{"rect":[-36.7,21.5,7,6],"y":0,"flat":True}],
   "door":{"at":[-54,19.1],"axis":"z","opens_on":["foe:nh3_skim"],"hint":"It holds while something stirs the stock."}},
  xl("nh3_a3","nh3_vat","nh3_bones",-45.25,z=-14.5),
  xl("nh3_a4","nh3_rest","nh3_bones",-15.75,z=-10.5,door={"opens_on":["piece:nh3_bar"],"hint":"Barred from the other side. The lever is past the stock."}),
  xl("nh3_e1","nh3_rest","nh3_blind",15.75),
  xl("nh3_e2","nh3_blind","nh3_last",45.25,door={"opens_on":["piece:nh3_pour"],"hint":"The hatch is all steam. Two bowls go through it right, or nothing does."}),
  zl("nh3_n1","nh3_rest","nh3_loft",-17.5,door={"opens_on":["piece:nh3_bar","piece:nh3_final"],"hint":"Two bars. One is worked from the bone room, past the stock; one waits on last orders."}),
  zl("nh3_n3","nh3_loft","nh3_pot",-48,door={"opens_on":["foe:nh3_long"],"hint":"Old Longarm keeps this door. Auntie is not to be disturbed while the stock is on. The stock is always on."})],
 "ents":[
  {"id":"nh3_shrine","type":"shrine","room":"nh3_rest","pos":[11.6,8],"yaw":-90},
  foe("nh3_sa","keeper","nh3_salt",[-3,-2],1.9,1.3,name="Line Cook"),
  foe("nh3_sb","seer","nh3_salt",[3,2],1.5,0.85,name="Spice Hand",role="hexer"),
  foe("nh3_skim","keeper","nh3_stock",[-4,-5.4],1.8,1.3,name="The Skimmer",chase=True),
  foe("nh3_crack","brute","nh3_bones",[-3,0],2.9,1.55,name="The Bone Cracker",role="striker"),
  {"id":"nh3_bchest","type":"chest","gold":260,"room":"nh3_bones","pos":[9.8,6],"yaw":-90,"opens_on":["foe:nh3_crack"],"hint":"Not while there are bones to crack.","mats":{"trout":3,"cinder":3}},
  foe("nh3_la","pyre","nh3_last",[4,-3],1.5,1.0,name="Noodle Puller",role="striker"),
  foe("nh3_lb","keeper","nh3_last",[6,3],1.9,1.3,name="Line Cook"),
  {"id":"nh3_lchest","type":"chest","gold":280,"room":"nh3_last","pos":[9.8,6],"yaw":-90,"opens_on":["foe:nh3_la","foe:nh3_lb"],"hint":"Not before last orders are in.","mats":{"ember_ore":4,"cinder":2}},
  foe("nh3_long","pyre","nh3_loft",[0,-3],3.1,1.05,rank="elite",name="Old Longarm",role="striker"),
  foe("nh3_dashi","dashi","nh3_pot",[0,-2.7],4.6,1.1,rank="guardian",name="Auntie Dashi",notice=30),
  {"id":"nh3_out","type":"exit","room":"nh3_pot","pos":[0,-14.2],"opens_on":["foe:nh3_dashi"],"hint":"Not while Auntie has the ladle."}],
 "pieces":[
  {"id":"nh3_log","type":"balance","role":"taught","room":"nh3_vat","pos":[0,6],"gusts":3,"pattern":"LRL","tell":1.3,"tip":0.45,"drift":0.2},
  {"id":"nh3_bar","type":"lever","role":"free","room":"nh3_bones","pos":[8,-6],"label":"The loft bar"},
  {"id":"nh3_pour","type":"pour","role":"taught","room":"nh3_blind","pos":[0,-6],"label":"The ladle","bowls":[[0.6,1.8],[0.75,2.4]],"blind":True,"tick":0.3},
  {"id":"nh3_final","type":"pour","role":"test","room":"nh3_last","pos":[-5,-6],"label":"The last ladle","bowls":[[0.5,1.5],[0.8,2.4],[0.65,1.2]],"slide":0.5,"blind":True,"tick":0.3},
  {"id":"nh3_wilf","type":"dweller","side":True,"role":"free","room":"nh3_rest","pos":[11.3,-8],"yaw":-90,"label":"Wilf Tarn","figure":"npc_smith","scale":0.95,"height":1.9,"things":"desk","board":"SIGN\nHERE","lines":["Delivery for A. Dashi. Sign here. No? Worth a try. Wilf Tarn, carter.","Forty crates of bones, down three floors, and nobody will sign for them.","The Bone Cracker took the lot, and cracked my docket as well. Out of habit."],"ask":{"say":"He is in the Bone Room. Beat him without a scratch and he respects paperwork.","kind":"unhurt","foe":"nh3_crack"},"early":"I heard cracking, then nothing. Not a mark on you. He signed, then. In a way.","wait":["The Bone Room, west. Do not let him touch you. Or the docket.","I am paid by the delivery. So far today I am paid nothing."],"fail":"He caught you one. I saw. Win any other fight down here clean and I call it signed.","mercy":"Nobody left to fight. Then nobody left to argue. I am putting SIGNED.","after":["Signed for. In full. First time in this cellar. I may frame it.","Here. The carriage was paid in advance, by somebody who never came back up."],"idle":"Forty crates. She will want forty more by Thursday.","again":"Back again? So am I. Same crates, I think. They look familiar.","reward":{"gold":170}}]}

house={"name":"The Midnight Noodle House","level":28,"needs":{"blade":28,"guard":24,"agility":20},"strikes":"ember","par":1300,"fall_hurt":0.15,
 "entrance":{"at":[12,40],"yaw":0},"reward":{"gold":1500},"return":["steam","dark","oath"],"theme":{"kit":"noodle","wall":10.5},"floors":[f1,f2,f3]}

test={"name":"The Noodle Test Hall","level":28,"par":300,"entrance":{"test":True,"at":[-14,16],"yaw":0},"reward":{"gold":25},"theme":{"kit":"noodle","wall":7},
 "floors":[{"start":{"room":"tn_yard","pos":[0,2],"yaw":0},
  "rooms":[{"id":"tn_yard","name":"The Yard","rect":[0,0,12,12]},
   {"id":"tn_pass","name":"The Pass","rect":[0,-19,20,20]},
   {"id":"tn_end","name":"The Steam Room","rect":[0,-37,12,12],"laws":[{"law":"steam","every":4.0,"long":2.0}]}],
  "links":[{"id":"tn_a","a":"tn_yard","b":"tn_pass","rect":[0,-7.5,4,3.4],"axis":"z"},{"id":"tn_b","a":"tn_pass","b":"tn_end","rect":[0,-30,4,3.4],"axis":"z","door":{"opens_on":["piece:tn_plain","piece:tn_slide","piece:tn_blind"],"hint":"Three ladles.","axis":"z"}}],
  "ents":[{"id":"tn_back","type":"exit","clear":False,"room":"tn_yard","pos":[-4.8,1],"yaw":90,"label":"The way back"},
   foe("tn_guard","keeper","tn_end",[0,-1],0.8,1.0,name="Line Cook"),
   {"id":"tn_out","type":"exit","opens_on":["foe:tn_guard"],"room":"tn_end","pos":[0,-5.2]}],
  "pieces":[{"id":"tn_plain","type":"pour","room":"tn_pass","pos":[5.5,-7],"bowls":[[0.6,2.0],[0.75,1.5]]},
   {"id":"tn_slide","type":"pour","room":"tn_pass","pos":[-7,2],"yaw":90,"bowls":[[0.6,1.8],[0.7,1.4]],"slide":0.5},
   {"id":"tn_blind","type":"pour","room":"tn_pass","pos":[7,2],"yaw":-90,"bowls":[[0.6,1.8]],"blind":True}]}]}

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
# Ours is replaced where it stands. The first time: the hall for players goes in before test_glass, the test hall last.
for id,h in (('noodle_house',house),('test_noodle',test)):
    m=re.search(r'  "%s": \{\n.*?\n  \}(,?)\n'%id,s,flags=re.S)
    if m:
        s=s[:m.start()]+hall_text(id,h)+m.group(1)+'\n'+s[m.end():]
    elif id.startswith('test_'):
        i=s.rindex('\n  }\n }')
        s=s[:i]+'\n  },\n'+hall_text(id,h)[:-4]+s[i:]
    else:
        i=s.index('  "test_glass": {')
        s=s[:i]+hall_text(id,h)+',\n'+s[i:]
if "pour" not in json.loads(s)["lessons"]:
    k='"lessons": {\n'
    i=s.index(k)+len(k)
    j=s.index('\n }',i)
    s=s[:j]+',\n  "pour": "A pour is a held guard. Let go at the line, not after it."'+s[j:]
fl=s.split('\n')[1]
for k in ('bowls','slide','tick','long','warn','depth'):
    if '"%s"'%k not in fl: fl=fl[:fl.rindex(']')]+', "%s"]'%k+fl[fl.rindex(']')+1:]
s=s.replace(s.split('\n')[1],fl,1)
json.loads(s)
open(P,'w').write(s)
print('ok')
