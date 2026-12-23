#!/usr/bin/env python3
"""Tailor Ashgrave's modular cast. Run with --check to verify the shipped GLBs."""
import argparse
import json
import math
from functools import lru_cache

import numpy as np

import tailor_import
import tailor_ninja
from tailor_modular import Head, Part, ROOT, embroidery, material, outputs, publish


@lru_cache(None)
def palette():
    inks = {}
    for name in ("torso_heir_harness", "head_guardian1_cage", "head_face_base",
                 "head_civ_face_beard_dark", "head_civ_face_beard_white",
                 "neck_civ_shawl_blood", "skirt_civ_apron_leather",
                 "head_ts_barbute", "torso_civ_tunic_bone", "torso_civ_tunic_navy",
                 "head_guardian5_skull", "head_civ_hat_brown", "neck_civ_shawl_ash", "head_brute_helm","torso_brute_slab", "head_guardian2_wraps", "head_pyre_helm", "head_tg_gravehelm"):
        for m in Part(name).mats:
            inks.setdefault(m["name"], m)
    inks["brass"] = material("brass", "E6B562")
    inks["verdigris"] = material("verdigris", "5FC1B1")
    inks.update(tailor_ninja.inks())
    return inks


class Cut(Head):
    """Small folded shapes, rigid to the existing head joint (or the one named by on()). Coordinates in mm."""
    def __init__(self, source):
        self.part = Part(source)
        self.done = []
        self.on("head")

    def on(self, joint):
        """The shapes cut from here on follow this joint."""
        if getattr(self, "faces", None):
            self.done.append((self.head, self.faces))
        self.head = next(j for j, i in enumerate(self.part.g["skins"][0]["joints"])
                         if self.part.g["nodes"][i]["name"] == joint)
        self.faces = {}

    def face(self, ink, *pts, flat=False):
        if not any(m["name"] == ink for m in self.part.mats):
            self.part.mats.append(palette()[ink])
        index = next(i for i, m in enumerate(self.part.mats) if m["name"] == ink)
        self.poly(index, pts, flat)

    def fold(self, ink, tip, *rim, edge=None):
        for i, (a, b) in enumerate(zip(rim, rim[1:] + rim[:1])):
            self.face(edge if i == 0 and edge else ink, a, b, tip)

    def stone(self, ink, x, y, z, w, h, depth=9):
        """A round boss: gem, stud, bead, buckle. (It was a kite until 23 Dec 2026; the owner wants no diamonds.)"""
        w, h = w*.86, min(h*.8, w*1.35)
        n = 12 if w > 24 else 8
        rim = [(x+w*math.cos(a), y+h*math.sin(a), z) for a in ((i+.5)*math.tau/n for i in range(n))]
        top = [(x+(i-x)*.72, y+(j-y)*.72, z+depth) for i, j, _ in rim]
        for i in range(n):
            self.face(ink, rim[i-1], rim[i], top[i], top[i-1], flat=True)
        self.face(ink, *top, flat=True)

    def rings(self, ink, *rows, n=12):
        last = None
        for x, y, z, w, d in rows:
            row = [(x+w*math.sin(a), y, z+d*math.cos(a))
                   for a in (i*math.tau/n for i in range(n))]
            if last:
                for i in range(n):
                    self.face(ink, last[i-1], last[i], row[i], row[i-1])
            last = row
        self.face(ink, *last)

    def arc(self, ink, x, y, z, r, width, start=0, end=360, steps=16):
        def point(a, radius):
            return (x+radius*math.cos(a), y+radius*math.sin(a), z)
        for i in range(steps):
            a, b = [math.radians(start+(end-start)*j/steps) for j in (i, i+1)]
            self.face(ink, point(a,r), point(b,r), point(b,r-width), point(a,r-width), flat=True)

    def plume(self, s, ink, edge, x, y, z, w, height, sweep):
        self.fold(ink, (x+s*w*.38,y+height*.44,z+12),
                  (x,y,z), (x+s*w*.12,y+height*.55,z-sweep*.6),
                  (x+s*w,y+height,z-sweep), (x+s*w*.64,y+height*.3,z-sweep*.2),
                  edge=edge)

    def finish(self, dst):
        for joint, faces in self.done + [(self.head, self.faces)]:
            for mat, geometry in faces.items():
                self.part.surface(mat, *geometry, joint)
        self.part.save(dst)


BONE, DARK, FIRE, RED = "bone_ivory", "iron_black", "ember", "blood_dark"
GOLD, SEA, INK = "brass", "verdigris", "eyes"
SIDES = (-1, 1)


def guards(c, who):
    # Five different negative spaces: furnace, crescent, ram, keyhole, broken sun.
    for s in SIDES:
        if who == "guardian1":
            c.fold(DARK, (s*208,244,66), (s*110,141,121), (s*136,286,46),
                   (s*241,367,-73), (s*210,160,28), edge="iron_pyre")
            c.face(FIRE, (s*151,204,119),(s*179,283,76),(s*202,310,39),(s*174,213,108))
            c.rings(DARK, (s*151,235,-10,42,45), (s*181,406,-50,30,34),
                    (s*181,427,-50,42,47), n=6)
            c.rings(FIRE, (s*180,378,-45,39,44), (s*181,390,-46,38,43), n=6)
            c.face("iron_pyre", (0,147,183),(s*132,194,158),(s*124,162,157),(0,125,183))
        elif who == "guardian2":
            c.plume(s, RED, BONE, s*78,105,26,148,171,142)
            c.plume(s, BONE, RED, s*90,78,14,100,77,125)
            c.face(DARK,(0,96,126),(s*35,125,119),(s*94,137,63),
                   (s*80,87,75),(s*47,72,113),(0,77,124))
            c.face(FIRE,(s*9,93,129),(s*60,113,110),(s*41,94,121),(s*16,86,129),flat=True)
            c.face(RED,(0,145,123),(s*56,169,103),(s*106,171,18),(s*39,139,114),(0,126,128))
        elif who == "guardian3":
            # Ridged horns turn back towards the cheek, clear of the pauldrons.
            c.rings(BONE,(s*165,67,93,17,18),(s*226,132,42,52,66),
                    (s*197,240,9,66,80),(s*105,261,0,65,72),n=7)
            c.rings(DARK,(s*217,167,32,65,79),(s*211,192,25,69,83),n=7)
            c.fold(BONE,(s*93,215,101),(s*15,151,135),(s*94,170,103),
                   (s*192,258,44),(s*68,278,38))
            c.face(FIRE,(s*15,134,151),(s*90,166,125),(s*75,139,131),(s*12,123,151))
        elif who == "guardian4":
            c.arc(BONE,0,178,-98,200,17,5 if s>0 else 102,78 if s>0 else 175,7)
            for i in range(3):
                c.plume(s,DARK,BONE,s*(89+28*i),118-i*26,-60,85,192-i*45,59)
            c.face(RED,(s*81,115,65),(s*112,126,28),(s*139,-113,24),(s*100,-55,50))
            c.stone(BONE,s*117,-45,53,12,25)
            c.face(BONE,(0,159,142),(s*80,197,81),(s*61,155,102),(0,136,144))
        elif who == "guardian5":
            c.arc(GOLD,0,109,-126,230,19,0 if s>0 else 100,80 if s>0 else 180,9)
            for i in range(3):
                a = math.radians(14 + i*26)
                def ray(u,v):
                    return (s*(u*math.cos(a)-v*math.sin(a)),109+u*math.sin(a)+v*math.cos(a),-126)
                c.fold(GOLD,ray(263,0)[:2]+(-95,),ray(211,-21),ray(211,21),ray(316-i*14,0),edge=BONE)
            c.face(DARK,(0,141,116),(s*103,182,49),(s*95,129,60),(0,111,117))
            c.face(GOLD,(0,138,121),(s*100,175,57),(s*88,152,72),(0,126,121))
            c.stone(FIRE,s*40,89,109,18,9,4)
    if who == "guardian1":
        c.stone(DARK,0,193,179,46,82,20)
        c.stone(FIRE,0,189,201,15,44)
    elif who == "guardian2":
        c.stone(RED,0,157,126,17,54)
    elif who == "guardian4":
        c.stone(BONE,0,190,133,24,64)
        c.stone(RED,0,193,145,12,32)
    elif who == "guardian5":
        c.stone(GOLD,0,192,106,33,97,23)
        c.stone(FIRE,0,178,131,11,42)


def face(c, who):
    # Re-cut the civilian eyes, retaining the source nose, jaw, beard and weights.
    c.part.parts[:] = [p for p in c.part.parts if c.part.mats[p["material"]]["name"] != INK]
    stern = who in ("smith","ranger","task","oswin","gaz","raider","precentor","tyler","ketch")
    aged = who in ("elder","nan","hobb","fisher")
    shine = FIRE if who in ("oswin","gaz") else BONE
    for s in SIDES:
        def trace(ink, depth, *points):
            c.face(ink, *((s*x,y,114-.006*x*x+depth) for x,y in points), flat=True)
        rise = 11 if stern else (-7 if aged else 3)
        trace(INK,2,(9,121-rise),(30,135-rise),(60,137),(71,126),(48,129),(27,122-rise))
        trace(INK,4,(9,94),(23,110),(56,115),(65,112),(49,86),(26,84))
        trace(shine,6,(15,95),(30,105),(56,109),(44,91),(25,89))
        if shine != FIRE:
            trace(INK,8,(24,105),(44,108),(41,91),(30,87),(24,92))
        if aged:
            trace(INK,1,(44,79),(67,90),(53,77))
        if who in ("kayleigh","nan","store","daz","villager2","alchemist"):
            c.stone(GOLD,s*106,34,34,12,27)
        if who in ("smith","elder","daz","hobb","fisher"):
            ink = {"elder":"hair_white","hobb":"hair_grey","fisher":"hair_grey"}.get(who,"hair")
            c.fold(ink,(s*29,27,141),(0,39,125),(s*55,30,105),(s*77,0,79),(s*19,16,134))
        elif who not in ("gaz","raider","tyler","precentor"):
            trace(INK,1,(0,11),(29,14 if not stern else 6),(12,5),(0,4))
    if who in ("ranger","raider","ketch","daz"):
        c.face(RED,(-65,144,96),(-47,130,110),(-21,39,113),(-39,77,115))
    if who in ("smith","alchemist","dunn","nan"):
        y = 169 if who == "smith" else 95
        z = 115 if who == "smith" else 126
        for s in SIDES:
            c.arc(INK,s*43,y,z,43,13,steps=10)
            c.arc(GOLD,s*43,y,z+3,39,7,steps=10)
            if who == "smith":
                c.arc(SEA,s*43,y,z,32,32-1,steps=9)
            c.face(INK,(s*77,y+7,z),(s*115,y+6,10),(s*115,y-7,10),(s*77,y-6,z))
        c.face(INK,(-12,y+7,z),(12,y+7,z),(12,y-2,z),(-12,y-2,z))
    if who in ("gaz","raider","ranger","ketch"):
        muzzle(c, DARK if who=="gaz" else RED, 129, who=="gaz")
    if who == "gaz":
        for s in SIDES:
            c.plume(s,DARK,FIRE,89*s,121,5,84,125,145)
            c.face(RED,(s*12,169,97),(s*46,194,57),(s*60,170,71),(s*42,130,110))


def muzzle(c, ink, z, bars=False):
    for s in SIDES:
        c.fold(ink,(s*44,23,z+9),(0,80,z),(s*94,54,z-66),
               (s*89,-10,z-64),(0,-75,z-26),(0,9,z+16),edge=DARK)
        c.face(ink,(0,81,z+1),(0,7,z+19),(s*44,23,z+11))
        if bars:
            for i in range(2):
                x = 9+i*23
                c.face(FIRE,(s*x,49,z+16),(s*(x+12),43,z+15),
                       (s*(x+10),-12,z+9),(s*x,-24,z+7))


def hair(c, who):
    ink = "hair_white" if who in ("fisher","hobb") else "hair"
    low = 83 if who in ("smith","ketch","hobb") else 138
    if low == 138:
        c.rings(ink,(0,121,-19,123,117),(0,181,-14,113,114),(-25,228,-38,62,65))
        for s in SIDES:
            c.fold(ink,(s*73,175,93),(0,192,91),(s*95,205,18),(s*95,68,66),(s*60,128,96))
        if who in ("kayleigh","villager0"):
            c.fold(ink,(-14,199,124),(-111,182,52),(-35,236,-23),(83,188,61),(-58,111,106))
    else:
        c.rings(ink,(0,22,-58,99,78),(0,136,-52,113,79),(0,180,-56,82,64))
    for s in SIDES:
        c.fold(ink,(s*114,108,18),(s*85,170,3),(s*125,122,-47),
               (s*104,14,32),(s*91,low,71))
        if who == "kayleigh":
            for i in range(3):
                c.rings(ink,(s*(128+i*9),48-i*70,-20,36,33),
                        (s*(132+i*9),-5-i*70,-11,29,32),(s*(137+i*9),-33-i*70,1,21,24),n=6)
            c.rings(RED,(s*150,-166,1,27,29),(s*150,-142,1,32,34),n=6)
        elif who == "fisher":
            c.fold(ink,(s*115,58,-7),(s*94,125,23),(s*127,86,-94),(s*118,-105,-82),(s*88,-52,24))


def hat(c, who):
    if who in ("dunn","fisher"):
        cloth = "cloth_navy" if who == "dunn" else "leather_brown"
        r = 182 if who == "dunn" else 235
        c.rings(cloth,(0,155,-10,r,173),(0,174,-10,r-9,163),
                (0,183,-10,125,126),(0,245,-12,93,82),(0,258,-23,53,57))
        c.rings("leather",(0,180,-10,133,135),(0,205,-11,122,122))
        if who == "dunn":
            c.plume(1,BONE,GOLD,92,187,74,121,184,144)
        else:
            c.face("leather",(-191,163,85),(-184,163,85),(-179,-1,85),(-187,-1,85))
            c.stone(GOLD,-183,3,85,16,39)
    else:
        ink = {"store":RED,"daz":"leather_brown","villager1":"leather_brown"}[who]
        c.rings(ink,(0,151,-5,134,136),(0,184,-6,142,144),
                (35,243,-40,117,108),(54,270,-61,68,56))
        c.rings("leather",(0,141,-6,136,142),(0,164,-6,143,146))
        c.stone(GOLD,54,163,133,20,23)
        if who == "store":
            c.plume(-1,BONE,RED,-82,172,72,89,154,119)


def hood(c, who):
    if who == "elder":
        for s in SIDES:
            c.face(GOLD,(0,192,114),(s*95,193,62),(s*123,134,27),(s*83,164,84),(0,172,118))
        c.stone(RED,0,199,121,31,54)
        c.stone(GOLD,0,199,133,14,26)
    elif who == "ranger":
        for i in range(2):
            c.plume(1,"cloth_bone",SEA,99,133-i*16,32,80+24*i,212-72*i,134)
    elif who in ("task","tyler"):
        for i in range(3 if who=="task" else 1):
            c.stone(BONE,69-i*26,177+i*10,100,10,24)
    elif who in ("alchemist","nan","villager2"):
        c.rings(RED,(85,139,-45,57,59),(109,212,-84,62,55),(117,239,-88,28,34),n=7)
        c.stone(GOLD,110,187,9,20,29)
    elif who == "oswin":
        c.plume(-1,RED,GOLD,0,218,-35,42,119,232)
        for s in SIDES:
            c.face(GOLD,(0,149,144),(s*89,157,88),(s*107,131,65),(0,132,146))


def foe(c, who, src):
    if src.endswith("_face") or src in ("head_ts_eyes","head_ts_mask"):
        return
    if who in tailor_ninja.FOES:
        tailor_ninja.FOES[who](c)
    elif who in ("thrall","lesser1"):
        for s in SIDES:
            c.fold("leather",(s*73,54,86),(s*77,92,64),(s*91,16,1),
                   (0,-63,93),(0,56,133))
            c.face(FIRE,(s*7,48,135),(s*46,59,109),(s*30,32,129),(s*14,17,133))
        if who == "thrall":
            for i in range(3):
                c.plume(-1,"leather",FIRE,-55,76+i*42,21,74+i*7,81+i*38,104)
        else:
            c.rings(DARK,(0,142,0,102,121),(0,176,0,107,114),n=8)
            c.stone(FIRE,0,157,120,13,32)
    elif who in ("wight","lesser2"):
        for s in SIDES:
            for i in range(3):
                c.plume(s,"skin_dusk",SEA,s*81,94-i*47,23,
                        (97 if who=="wight" else 54)-i*15,158-i*43,112)
            c.stone(SEA,39*s,97,126,23,9)
        if who == "lesser2":
            muzzle(c,DARK,150)
    elif who == "brute":
        for s in SIDES:
            c.rings("stone_pale",(s*83,16,3,47,74),(s*143,129,-27,71,86),
                    (s*153,294,-42,37,53),n=5)
            c.face(FIRE,(s*103,105,76),(s*160,161,58),(s*158,122,69),(s*131,77,79))
            c.face("stone_grey",(0,150,137),(s*123,198,81),(s*111,116,84),(0,117,143))
    elif who in ("hexer","keeper","seer","abbess","precentor"):
        ink = {"hexer":SEA,"keeper":GOLD,"seer":BONE,"abbess":SEA,"precentor":RED}[who]
        for s in SIDES:
            if who == "hexer":
                c.plume(s,"cloth_indigo",SEA,101*s,128,-23,116,244,64)
                c.arc(SEA,0,212,-135,173,12,0 if s>0 else 119,61 if s>0 else 180,6)
            elif who=="keeper":
                c.fold(GOLD,(s*101,150,97),(s*64,124,127),(s*116,281,15),
                       (s*152,143,-15),(s*109,-16,61),edge=DARK)
            elif who=="seer":
                c.arc(BONE,0,139,-97,183,17,0 if s>0 else 110,70 if s>0 else 180,7)
                c.stone(GOLD,s*172,106,-95,13,44)
            elif who=="abbess":
                c.face(BONE,(s*76,173,81),(s*132,221,-4),(s*162,-145,-7),(s*107,-83,54))
                c.rings(GOLD,(s*137,-37,37,51,49),(s*137,30,37,22,24),n=7)
                c.stone(SEA,s*137,-52,37,13,22)
            else:
                c.plume(s,RED,GOLD,s*84,159,65,63,192,66)
                c.face(GOLD,(s*81,117,89),(s*89,108,86),(s*96,-113,47),(s*78,-134,58))
            c.face(ink,(0,167,173),(s*109,196,83),(s*102,164,94),(0,145,174))
        c.stone(ink,0,217,155,33,81)
        c.stone(DARK,0,219,168,17,44)
        c.stone(FIRE,0,214,178,9,25)
    elif who in ("pyre","lesser5","lesser3"):
        for s in SIDES:
            if who=="pyre":
                for i in range(2):
                    c.plume(s,"iron_pyre",FIRE,s*(75+i*17),143-i*55,47,109,223-i*102,156)
            elif who=="lesser3":
                c.rings("iron_pyre",(s*103,119,0,42,52),(s*140,253,0,34,44),n=6)
                c.rings(FIRE,(s*140,252,0,34,44),(s*144,273,0,26,36),n=6)
            else:
                c.plume(s,DARK,"iron_pyre",s*59,142,-24,80,161,94)
            c.face(FIRE,(0,98,143),(s*94,116,89),(s*77,99,109),(0,83,145))
        muzzle(c,DARK,147,True)
    elif who=="lesser4":
        for s in SIDES:
            for i in range(3):
                c.plume(s,DARK,BONE,s*87,153-i*48,-17,71+i*19,127-i*32,146)
    elif who.startswith("elite"):
        tier = int(who[-1])
        for s in SIDES:
            for i in range((1,2,1,2,3)[tier-1]):
                c.plume(s,RED if tier in (1,5) else DARK,BONE,s*91,151-i*49,29,
                        (69,113,54,91,143)[tier-1]+i*14,(147,99,213,214,198)[tier-1]-i*55,116)
        if tier in (2,3,5):
            c.stone(BONE,0,190,185,24,43)
            c.stone(RED,0,190,197,12,26)
        if tier in (1,5):
            muzzle(c,DARK,158)
    elif who == "jamsheed":
        for s in SIDES:
            c.plume(s,"iron_dark","blood_red",s*89,90,-36,126,193,109)
            c.face("blood_red",(0,148,144),(s*108,142,69),(s*123,95,53),(0,119,155))
        c.stone("iron_dark",0,139,154,23,36)
    elif who == "raider":
        c.plume(1,RED,DARK,40,187,-56,167,74,174)
        c.rings(RED,(0,125,1,117,121),(0,149,1,119,119))
    elif who == "king":
        for s in SIDES:
            for i in range(3):
                c.plume(s,DARK,SEA,s*(47+28*i),151-i*48,59-i*23,57+i*37,279-i*58,99)
            c.face(DARK,(0,173,111),(s*143,201,39),(s*93,123,71),(0,119,117))
            c.stone(FIRE,39*s,89,110,19,10)
        c.stone(SEA,0,202,113,25,93)


# Panel number, thread, motif, vertical position and size. Stitch onto moving
# cloth rather than adding floating plaques or another skinned attachment.
TAILOR = {
    ("guardian1","torso_guardian1_surcoat"): (2, DARK, "furnace", 1260, 105),
    ("guardian4","skirt_tg_widowgown"): (0, BONE, "gate", 568, 134),
    ("guardian5","skirt_guardian5_tassets"): (1, GOLD, "sun", 640, 124),
    ("king","skirt_guardian5_tassets"): (1, SEA, "gate", 650, 122),
    ("abbess","skirt_civ_gown_charcoal"): (0, SEA, "bell", 596, 132),
    ("pyre","skirt_pyre_tabard"): (1, "iron_pyre", "border", 658, 159),
    ("lesser5","skirt_pyre_tabard"): (1, "iron_pyre", "border", 658, 159),
    ("gaz","torso_civ_tunic_soot"): (1, DARK, "fang", 1210, 100),
    ("npc_elder","skirt_civ_gown_charcoal"): (0, "hair_white", "gate", 489, 110),
    ("npc_smith","skirt_civ_apron_leather"): (0, GOLD, "hammer", 1220, 92),
    ("npc_alchemist","torso_civ_tunic_bone"): (0, BONE, "flask", 1290, 79),
    ("npc_task","torso_civ_tunic_ash"): (1, "cloth_navy", "tally", 1210, 80),
    ("npc_fisher","torso_civ_tunic_slate"): (0, "hair_white", "fish", 1270, 89),
}


def embroider(source, recipe):
    panel, ink, motif, y, size = recipe
    art = []
    def stitch(*points):
        art.append([(x*size/1000,(y+v*size)/1000) for x,v in points])
    def kite(u,v,w,h):
        stitch(*[(u+w*math.cos(a),v+h*math.sin(a)) for a in (i*math.tau/10 for i in range(10))])
    if motif == "hammer":
        stitch((-.18,-1),(.02,-1),(.38,.68),(.13,.72))
        stitch((-.9,.5),(-.21,.98),(.84,.78),(.74,.2),(-.14,.44))
        kite(-.74,-.22,.12,.27)
    elif motif == "tally":
        for x in [-.75,-.31,.13,.57]:
            stitch((x,-.66),(x+.19,-.56),(x+.19,.72),(x,.63))
        stitch((-.99,-.42),(.99,.38),(.99,.55),(-.99,-.2))
    elif motif == "fish":
        kite(.23,0,.72,.47)
        stitch((-.95,.48),(-.4,0),(-.95,-.48))
        stitch((-.25,.59),(.46,.61),(.13,.92))
    elif motif == "flask":
        stitch((-.65,-.78),(.65,-.78),(.32,-.19),(-.32,-.19))
        stitch((-.4,.84),(.4,.84),(.4,1.04),(-.4,1.04))
        for s in SIDES:
            stitch((s*.12,.86),(s*.27,.86),(s*.27,.23),(s*.12,.04))
            stitch((s*.27,.26),(s*.95,-.88),(s*.73,-.9),(s*.12,.08))
    else:
        for s in SIDES:
            def side(*points):
                stitch(*[(s*x,v) for x,v in points])
            if motif == "border":
                side((.65,.94),(.89,.87),(.79,-.8),(.66,-.6))
                side((.68,-.51),(.78,-.78),(.06,-1.27),(.16,-1.01))
            elif motif in ("fang","sun"):
                side((.19,.79),(.46,.36),(.29,-.75),(.09,-1.53))
                side((.53,.59),(.92,.89),(.49,-.45))
                if motif == "sun":
                    for i in range(6):
                        a,b = np.deg2rad([-50+i*26,-24+i*26])
                        side(*[(r*np.cos(t),r*np.sin(t)) for t,r in
                               [(a,.97),(b,.97),(b,.82),(a,.82)]])
            elif motif in ("gate","bell"):
                side((.08,1.4),(.65,.76),(.63,.49),(.08,1.12))
                side((.65,.78),(.47,.5),(.54,-.69),(.81,-.83))
                side((.12,.66),(.29,.35),(.15,-.85))
                if motif=="bell":
                    side((0,-.65),(.72,-.63),(.99,-.92),(0,-.92))
            else:
                side((.04,-1.32),(.21,-.94),(.21,.39),(.04,.98))
                side((.39,-.76),(.6,-.47),(.6,.69),(.39,.29))
                side((.72,-.32),(.89,.13),(.89,.93),(.72,.58))
        if motif=="bell":
            kite(0,-1.12,.19,.21)
    p = Part(source)
    thread = next((m for m in p.mats if m["name"] == ink),None) or palette()[ink]
    embroidery(p,thread,art,front=panel)
    assert len(p.array(p.parts[-1]["indices"])) >= 3
    return p


# Fixed fabric dyes in sRGB. Keep the source swatches and lighting bands. Ink, indigo, slate, bone and earth carry a
# figure; one accent each, about a tenth of it; spirit jade only where there is magic (the owner, 23 Dec: not too colourful).
DYES = {
    "guardian1": "cloth_linen:7E2F2A iron_grey:343D54 iron_pyre:8A6238 cloak_slate:232A3E cloth_ash:3A3440",
    "guardian2": "cloth_navy:39455F cloth_slate:3A3448 blood_dark:B53A30 cloth_bone:C9C0AA cloth_white:C9C0AA",
    "guardian4": "cloth_navy:2E2A45 blood_dark:8E2C44 iron_black:1F2030",
    "guardian5": "cloth_slate:2E2A40 cloth_navy:4A2436 iron_black:232636 cloak_slate:4A2436",
    "thrall": "cloth_navy:2C3557 cloth_linen:A89E86 cloth_bone:2C3557 cloth_soot:3C4560 skin:8490A2 ember:3FE0B0",
    "bandit": "cloth_indigo:252C4A cloth_white:3A4568 cloth_ash:20263F cloth_navy:343E60 cloth_bone:252C4A blood_dark:8E2C27",
    "poacher": "cloth_white:8C6E44 cloth_slate:2E463F cloth_navy:23332F cloth_ash:8C6E44 cloth_bone:2A3B36",
    "wight": "cloth_navy:2C4048 cloth_linen:7E9498 skin:74868E cloth_bone:2C4048",
    "hexer": "cloth_indigo:29263F cloth_white:77749A robe_charcoal:4A4766 cloak_slate:29263F ember:3FE0B0",
    "brute": "stone_pale:7C7A78 stone_grey:3A3D48 blood_dark:A83A2E",
    "keeper": "cloth_white:A08658 cloth_navy:233A44 cloak_slate:2E434E cloth_bone:C8BEA6",
    "seer": "cloth_slate:2E3A58 cloth_navy:293050 cloak_slate:67648C paper_bone:B9B0C0",
    "pyre": "cloth_linen:7C2E2A iron_grey:33333F iron_pyre:8A5638",
    "jamsheed": "robe_charcoal:38303C iron_dark:2A2836 iron_grey:5E5C68 cloth_soot:38303C cloth_bone:2A2633",
    "abbess": "cloth_bone:8FA39E cloth_ash:3B5458 robe_charcoal:26343E ember:64E3CE",
    "raider": "cloth_ash:93382C cloth_white:8F7C5C cloth_soot:2F2E3A cloth_bone:8F7C5C",
    "gaz": "cloth_soot:4A2E34 iron_dark:33303C robe_charcoal:34303E",
    "precentor": "blood_dark:842A34 cloth_bone:A8977A cloth_white:A8977A",
    "king": "cloth_slate:213944 robe_charcoal:2F454C bone_ivory:9FA09A ember:6FDEBF",
    "lesser1": "cloth_ash:844636 cloth_linen:8A7F6E cloth_soot:37363A",
    "lesser2": "cloth_slate:2E4A4A cloth_white:62787A cloth_soot:25323A cloth_bone:2E4A4A",
    "lesser3": "cloth_soot:54302C iron_grey:4A4448",
    "lesser4": "robe_charcoal:302E46 bone_ivory:A39A86",
    "lesser5": "cloth_linen:94442E cloth_soot:342B30",
    "elite1": "robe_charcoal:343F56 blood_dark:9C352E",
    "elite2": "robe_charcoal:46302E blood_dark:94643A",
    "elite3": "robe_charcoal:28403F blood_dark:7E6C46",
    "elite4": "robe_charcoal:392F46 blood_dark:813A4A",
    "elite5": "robe_charcoal:3A2430 blood_dark:946236",
    "npc_elder": "robe_charcoal:3B3040 blood_dark:97352E",
    "npc_alchemist": "cloth_bone:58807C leather_brown:5C4236",
    "npc_smith": "cloth_ash:8E523A leather:3E2E2E skin:BA805B",
    "npc_store": "cloth_linen:B5A27E leather_brown:2F4F4E blood_dark:9C372D",
    "npc_ranger": "cloak_slate:304A46 leather_brown:6E4C38",
    "npc_fisher": "cloth_slate:3D5B70 leather_brown:8A6240 skin:BC8565",
    "npc_nan": "cloth_ash:85586A cloth_soot:44364A",
    "npc_oswin": "cloth_navy:2F405F cloak_slate:2F405F steel:9098A4",
    "npc_task": "cloth_navy:4C3138 cloak_slate:4C3138 cloth_ash:9A7B4A",
    "npc_hobb": "cloth_ash:76866E grave_mud:4F3C32",
    "npc_kayleigh": "blood_dark:A5402F robe_charcoal:2F3E4C cloth_ash:94795A",
    "npc_ketch": "cloth_ash:44605F cloak_slate:44605F robe_charcoal:32333E",
    "npc_dunn": "cloth_navy:343F60 leather_brown:80583E",
    "npc_tyler": "cloth_navy:3C3148 cloak_slate:463A54 cloth_bone:A39A98",
    "npc_daz": "cloth_slate:425F64 cloth_bone:A08A62",
    "npc_villager0": "cloth_bone:865646",
    "npc_villager1": "leather_brown:5C4636 cloth_soot:3B4A55",
    "npc_villager2": "cloth_linen:A07E4C blood_dark:7D3640",
}
DYES["npc_gaz_npc"] = DYES["gaz"]


def build(check=False):
    path = ROOT / "mod_manifest.json"
    manifest = json.loads(path.read_bytes())
    pieces = manifest["pieces"]
    index = {r["file"][:-4]: r for r in pieces}
    done = set()

    def register(src, dst):
        row = dict(index[src], file=dst+".glb")
        if dst not in index:
            index[dst] = row
            pieces.append(row)
        assert index[dst] == row, f"Slot or coverage changed for {dst}"
        done.add(dst)

    def register_row(row):
        if row["file"][:-4] in index:
            index[row["file"][:-4]].update(row)
        else:
            index[row["file"][:-4]] = row
            pieces.append(row)

    for kind, dyes in DYES.items():
        o = manifest["outfits"][kind]
        if kind == "npc_gaz_npc":
            o["pieces"] = list(manifest["outfits"]["gaz"]["pieces"])
        o["dyes"] = dict(pair.split(":") for pair in dyes.split())
        o["pieces"] = [q for q in (tailor_ninja.WEAR.get(kind,{}).get(p.split("__")[0], p) for p in o["pieces"]) if q]
        who = kind.removeprefix("npc_")
        if kind=="npc_gaz_npc":
            continue
        for i, old in enumerate(o["pieces"]):
            src = old.split("__")[0]
            recipe = TAILOR.get((kind,src))
            if recipe:
                dst = src + "__" + recipe[2] + "_" + recipe[1]
                if dst not in done:
                    embroider(src, recipe).save(dst)
                    register(src, dst)
                o["pieces"][i] = dst
                continue
            if old != src and not src.startswith(("head_", "hair_")):
                o["pieces"][i] = src  # it was stitched once and is not now
            if not src.startswith(("head_", "hair_")):
                continue
            c = Cut(src)
            if kind.startswith("guardian"):
                guards(c, who)
            elif src in ("head_face_base","head_town_face_embereye") or src.startswith("head_civ_face_"):
                face(c,who)
            elif src.startswith("hair_civ_") or src == "hair_cast_plaits":
                # These exports had shrunken vertices at ankle height. Replace
                # them rather than drawing a second wig over the first.
                if who == "kayleigh":
                    c.part.parts[:] = [p for p in c.part.parts
                                      if c.part.array(p["attributes"]["POSITION"])[:,1].min()>1]
                else:
                    c.part.parts.clear()
                hair(c,who)
            elif src.startswith(("head_civ_hat","head_civ_cap")):
                c.part.parts.clear()
                hat(c,who)
            elif kind.startswith("npc_"):
                hood(c,who)
            else:
                foe(c, who, src)
            if not c.faces:
                continue
            dst = src + "__" + who
            if dst not in done:
                c.finish(dst)
                register(src, dst)
            o["pieces"][i] = dst
    src, dst = tailor_ninja.HEALER_HAT
    c = Cut(src)
    tailor_ninja.healer(c)
    c.finish(dst)
    register(src, dst)
    manifest["outfits"].update(tailor_ninja.HEALERS)
    for row in tailor_import.rows():
        register_row(row)
    manifest["outfits"].update(tailor_import.WEAR)
    data = (json.dumps(manifest,ensure_ascii=False,separators=(",",":"))+"\n").encode()
    if json.loads(path.read_bytes()) != manifest:
        publish(path,data,check)
    for f,blob in outputs.items():
        publish(f,blob,check)
    # Check the actual bytes on disk, including the results of clipping and
    # weight interpolation. All six build shapes remain usable on every part.
    for name in done:
        part = Part(name)
        assert part.parts, name
        for primitive in part.parts:
            attrs = primitive["attributes"]
            positions = part.array(attrs["POSITION"])
            assert np.isfinite(positions).all(), name
            assert np.isfinite(part.array(attrs["NORMAL"])).all(), name
            assert part.array(primitive["indices"]).max() < len(positions), name
            assert len(primitive["targets"]) == 6, name
            weights = part.array(attrs["WEIGHTS_0"])
            assert np.allclose(weights.sum(1), 1, atol=.002), name
    for kind in DYES:
        names = manifest["outfits"][kind]["pieces"]
        assert any(n in done for n in names), f"No tailored part for {kind}"
        assert all(n in index and (ROOT / f"mod_{n}.glb").exists() for n in names), kind
    print(f"{len(done)} pieces for {len(DYES)} outfits {'verified' if check else 'built'}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true")
    build(parser.parse_args().check)
