#!/usr/bin/env python3
"""Build the heir's progression garments from Ashgrave's existing modular rig."""
import argparse
import json
import math

import numpy as np

from tailor_modular import ROOT, Part, embroidery, mend, material, outputs, publish
from tailor_cast import Cut
from tailor_gear import Gear, SIDES

INK, SLATE, DARK = "201E25", "47474F", "282934"
IVORY, BONE, IRON = "DAC89E", "B8AC8E", "76757A"
LEATHER, COPPER, GOLD = "533628", "906040", "B79452"
WINE, RUBY, MOSS = "56252E", "902E32", "27413F"


def tailor_cloak(cut, level):
    p = Part("cloak_heir_ragged")
    mend(p)
    # Keep the chains, bind matrices and six body targets. Tailor the length
    # in rest space so the original stride and cloth simulation still work.
    def hem(v):
        x,y,z = v.T
        fall = np.clip((1.36-y)/1.1,0,1)
        z -= .066*np.clip(1-abs(y-1.0)/.45,0,1)
        z -= .048*fall
        bias = {"ash":-.03,"foil":.23,"keep":.0}[cut]
        rise = {"rag":.32,"split":.10,"house":.038,"heir":-.018}[level]
        sweep = {"rag":.055,"split":.105,"house":.14,"heir":.15}[level]
        y += fall*(rise+bias+x*(.44 if cut=="foil" else .16))
        x *= 1+fall*({"rag":-.12,"split":.0,"house":.065,"heir":.1}[level])
        x -= sweep*fall**2
    p.deform(hem)
    body, lining = {"ash":("2E3039","242530"),"foil":("2E4942","1B3331"),
                    "keep":("652C34","432330")}[cut]
    if level in ("house","heir") and cut=="ash":
        body,lining = "422B36","292431"
    p.swatch("cloth_storm",material("cloth_storm",body))
    p.swatch("cloth_storm_b",material("cloth_storm_b",lining))
    motif = []
    # Two stilettos, a crenellated keep or the heir's hereditary twin spire.
    for side in SIDES:
        def stitch(*coords):
            motif.append([(side*x/1000,y/1000) for x,y in coords])
        if level=="rag":
            continue
        if cut=="foil":
            stitch((26,1168),(69,1071),(128,864),(35,1030))
            stitch((74,1105),(113,1082),(153,975),(95,1015))
        elif cut=="keep":
            stitch((24,1162),(63,1162),(63,921),(24,845))
            stitch((61,1050),(124,1100),(124,1068),(61,1012))
            stitch((109,1139),(141,1144),(141,1006),(109,967))
        else:
            stitch((22,1208),(52,1106),(52,957),(23,790))
            stitch((73,1083),(104,1030),(101,944),(74,901))
        if level in ("house","heir"):
            for i in range(9):
                a,b = np.deg2rad([-67+i*16,-51+i*16])
                stitch(*[(r*math.cos(t),1016+r*math.sin(t))
                         for t,r in ((a,181),(b,181),(b,163),(a,163))])
            stitch((27,806),(53,862),(41,773),(25,707))
            stitch((27,1232),(51,1205),(30,1179))
        if level=="heir":
            for i in range(5):
                x,y = 160-i*26,899-i*46
                stitch((x,y),(x+37,y+38),(x+22,y-23),(x-3,y-46))
            stitch((162,1095),(191,1170),(202,1138),(187,1077))
    if motif:
        embroidery(p,material("house_thread",{"split":"967451","house":"C4A66D","heir":"DFC589"}[level]),motif)
    p.save("mantle_"+cut+"_"+level)


def hood(noble):
    c = Cut("head_heir_hood_open")
    c.part.swatch("cloth_storm",material("cloth_storm","33252F" if noble else "2D2F34"))
    c.part.mats.extend([material("binding",GOLD if noble else "61483B"),
                        material("felt","45303D" if noble else "393941")])
    for s in SIDES:
        def panel(ink,*pts):
            c.face(ink,*[(s*x,y,z) for x,y,z in pts])
        # Fold the peak forward over the brow, leaving both eyes in light.
        panel("felt",(0,160,172),(51,174,157),(89,145,133),(53,220,136),(0,246,134))
        panel("binding",(0,157,174),(50,171,158),(89,142,135),(52,181,158),(0,167,174))
        panel("felt",(85,158,137),(101,129,124),(122,-19,84),(94,24,115))
        panel("binding",(85,150,139),(92,132,134),(101,9,118),(90,28,120))
        if noble:
            panel("binding",(9,194,168),(49,214,150),(82,182,137),(51,201,153))
            c.stone("binding",s*99,68,129,7,13)
    if noble:
        c.stone("binding",0,195,173,13,24)
        c.stone("shadow",0,195,183,6,11)
    c.finish("head_lineage_"+("noble" if noble else "ash"))


def steel_mask():
    c = Cut("head_heir_veil")
    c.part.swatch("cloth_navy",material("cloth_navy",INK))
    c.part.mats.extend([material("gunmetal","44454B"),material("bronze",COPPER)])
    for s in SIDES:
        c.fold("gunmetal",(s*31,18,132),(0,48,137),(s*66,49,108),
               (s*55,-3,98),(0,-38,126))
        for i in range(3):
            x = 10+i*13
            z = 141-i*5
            c.face("shadow",(s*x,34,z),(s*(x+6),33,z-2),
                   (s*(x+9),4,z-4),(s*(x+5),-5,z-5))
        c.face("bronze",(0,-35,131),(s*56,-2,105),(s*50,4,110),(0,-25,134))
    c.finish("face_lineage_steel")


def scabbard(family):
    # Empty sheath at the left hip. The blade is already in the right hand.
    g = Gear()
    for side in (SIDES if family=="twin" else [-1]):
        end = {"twin":490,"longsword":286,"greatsword":194}[family]
        outer = {"twin":258,"longsword":335,"greatsword":352}[family]
        width = {"twin":21,"longsword":28,"greatsword":42}[family]
        def section(y,w,d):
            t = (995-y)/(995-end)
            return (side*(181+(outer-181)*t),y,15-179*t,w,d)
        g.rings(LEATHER,section(end,width*.65,22),section(990,width,35),n=7)
        g.rings(IRON,section(end-12,6,9),section(end+31,width*.85,27),n=7)
        for y in (904,972):
            g.rings(COPPER,section(y,width+5,39),section(y+19,width+5,39),n=7)
        g.rings(INK,section(989,width,34),section(994,width,34),n=7)
    g.save("carry_"+family)


def rank_garb(rank):
    g = Gear()
    # A row of steel knives carried at the sash, moving with the pelvis.
    for i in range(3):
        x,z,y = -78-36*i,211-i*8,990-i*10
        g.box(INK,x,y,z,16,70,39)
        g.box(LEATHER,x,y+73,z+2,13,44,36)
        g.box(COPPER,x,y+47,z+6,17,9)
        g.stone(IRON,x,y+113,z,13,16)
    if rank==2:
        g.strap(LEATHER,1,184)
    if rank>=3:
        # The blackened demi-mantle sits outside the collar. Layer overlapping
        # leaves onto one side, keeping the sword arm free.
        for i in range(3):
            x,y,z = 128+i*23,1426-i*25,193-i*12
            g.fold(DARK,(x+13,y+17,z),(x-61,y+4,z-1),(x+40,y+84,z-95),
                   (x+108,y+32,z-131),(x+61,y-39,z-66),(x-4,y-71,z-1),
                   edge=IRON if rank==3 else GOLD)
            g.face(IRON if rank==3 else GOLD,(x-4,y-65,z+3),(x+64,y-35,z-63),
                   (x+37,y-64,z-44),(x-3,y-75,z+1))
        g.pendant(IRON if rank==3 else GOLD,RUBY,118,1404,208,27)
        for i in range(3):
            y = 1091+i*48
            g.face(DARK,(-104,y+48,156),(41,y-4,186),(147,y+68,132),
                   (112,y+76,166),(30,y+51,189),(-82,y+89,165))
            g.face(COPPER,(-103,y+47,161),(42,y-6,192),(142,y+65,140),
                   (42,y+5,196))
    if rank>=4:
        g.chain(GOLD,WINE,232,span=128,y=1292)
        g.pendant(GOLD,RUBY,0,996,237,34)
    if rank==5:
        # The house colours come back as a second wine-red mantle, with
        # a raised ivory border and a single ember set in the house seal.
        for s in SIDES:
            g.fold(WINE,(s*107,1442,204),(s*39,1444,189),(s*130,1540,100),
                   (s*246,1490,37),(s*183,1388,154),(s*84,1362,218),edge=GOLD)
            g.face(IVORY,(s*47,1441,203),(s*80,1355,220),(s*172,1374,173),
                   (s*82,1378,225))
            g.face(GOLD,(s*44,1461,207),(s*90,1410,225),(s*116,1419,211),
                   (s*90,1397,226))
        g.pendant(GOLD,"ember",0,1266,248,49)
    g.save("rank_"+str(rank))

def hollow():
    # No slot replacement. Each trophy has a separate anchor so all can be
    # worn together, including over a hood or the closed Watcher cheek plates.
    g = Gear()
    g.stone(IRON,-111,1394,211,38,27)
    g.stone("ember",-111,1397,222,13,16)
    g.fold(BONE,(-108,1341,224),(-139,1385,208),(-88,1385,222),
           (-92,1339,227),(-129,1273,210))
    g.save("hollow_cinder")
    c = Cut("head_heir_veil")
    c.part.parts.clear()
    c.part.mats[:] = [material("ivory",IVORY),material("black",INK)]
    for s in SIDES:
        for i in range(2):
            x,y,z = 69-i*13,58-i*23,119+i*13
            c.fold("ivory",(s*(x-4),y-17,z+9),(s*(x+13),y+9,z-14),
                   (s*(x-10),y,z+6),(s*(x-30),y-49,z+19),
                   (s*(x+1),y-26,z+5),edge="black")
    c.finish("hollow_edge")
    g = Gear()
    for i in range(3):
        x,y,z = -129-28*i,1461-22*i,204-12*i
        g.fold(BONE,(x,y,z),(x+45,y+18,z-11),(x-71,y+30,z-64),
               (x-99,y-83,z-67),(x-34,y-20,z),edge=INK)
    g.save("hollow_ribs")
    g = Gear()
    for i in range(5):
        g.stone(COPPER,120+i*4,949-i*20,211,10,14)
    g.rings(GOLD,(142,766,205,44,41),(142,787,205,41,38),(142,856,205,23,22),n=8)
    g.rings(INK,(142,791,205,39,38),(142,802,205,37,36),n=8)
    g.stone(IVORY,142,752,204,12,24)
    g.save("hollow_bell")
    g = Gear()
    g.fold(INK,(0,912,243),(-62,952,213),(60,952,213),(52,839,206),(0,790,225),(-48,841,208))
    for s in SIDES:
        g.face(BONE,(0,929,250),(s*41,925,244),(s*29,868,244),(0,835,251))
        g.stone(INK,s*16,903,254,10,12)
        g.stone("ember",s*15,901,263,4,4)
    g.save("hollow_seal")
    g = Gear()
    for i in range(3):
        x = 91+37*i
        g.fold(IRON,(x,1118,208),(x-19,1034,206),(x+19,1063,201),
               (x+25,1214-i*32,173),(x-13,1147,192),edge=GOLD)
    g.save("hollow_shard")


def build(check):
    for cut in ("ash","keep","foil"):
        for phase in ("rag","split","house","heir"):
            tailor_cloak(cut,phase)
    hood(False)
    hood(True)
    steel_mask()
    for family in ("longsword","twin","greatsword"):
        scabbard(family)
    for rank in range(2,6):
        rank_garb(rank)
    hollow()
    path = ROOT/"mod_manifest.json"
    manifest = json.loads(path.read_bytes())
    rows = {r["file"]:r for r in manifest["pieces"]}
    for dest,blob in outputs.items():
        publish(dest,blob,check)
        name = dest.stem[4:]
        row = dict(file=name+".glb",slot="lineage",hides_slots=[],hides_regions=[])
        if name.startswith("head_lineage_"):
            row = dict(rows["head_heir_hood_open.glb"],file=name+".glb",hides_slots=["hair"])
        elif name.startswith("face_lineage_"):
            row = dict(rows["head_heir_veil.glb"],file=name+".glb")
        elif name.startswith("mantle_"):
            row["slot"] = "cloak"
        if row["file"] in rows:
            assert rows[row["file"]] == row, name
        else:
            manifest["pieces"].append(row)
        p = Part(name)
        for a in p.parts:
            attrs = a["attributes"]
            v = p.array(attrs["POSITION"])
            assert np.isfinite(v).all() and np.isfinite(p.array(attrs["NORMAL"])).all(), name
            assert p.array(a["indices"]).max() < len(v) and len(a["targets"])==6, name
            assert np.allclose(p.array(attrs["WEIGHTS_0"]).sum(1),1,atol=.002), name
    if json.loads(path.read_bytes()) != manifest:
        publish(path,(json.dumps(manifest,ensure_ascii=False,separators=(",",":"))+"\n").encode(),check)
    print(f"{len(outputs)} lineage pieces {'verified' if check else 'built'}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    build(parser.parse_args().check)
