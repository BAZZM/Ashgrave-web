#!/usr/bin/env python3
"""Generate fitted equipment for the existing modular cast. Python 3 + NumPy."""
import argparse
import json
import math
import numpy as np

from tailor_modular import Part, ROOT, material, mend, outputs, publish
from tailor_cast import Cut

INK = "241E2A"
HIDE = "633A2A"
EDGE = "835638"
GILT = "937552"
BONE = "E7D9BA"
IRON = "354257"
STEEL = "91A7AF"
RED = "9E2931"
JADE = "31423E"
MINT = "798E82"
VELVET = "422445"
SIDES = (-1, 1)


# What the heir may have on under a chest piece: the neck and torso of the starting set, the Foil set and the Keep set.
HERO_CHEST = {"pilgrim": ["neck_pilgrim","torso_heir_harness"], "foil": ["neck_foil","torso_foil"],
              "keep": ["neck_keep","torso_keep"]}
CELL = 8  # mm, the grid the chest's front is read on


def chest_front(names):
    """How far the front of these pieces reaches (metres), on a grid of x and y: one sheet for the body at rest and one
    for each of the six build shapes."""
    xs, ys = np.arange(-280,281,CELL)/1000, np.arange(1050,1521,CELL)/1000
    sheets = np.full((7,len(ys),len(xs)),-1.0)
    for name in names:
        p = Part(name)
        for a in p.parts:
            v = p.array(a["attributes"]["POSITION"]).astype(float)
            tris = p.array(a["indices"]).reshape(-1,3).astype(int)
            for k in range(7):
                w = v
                if k:
                    acc = p.g["accessors"][a["targets"][k-1]["POSITION"]]
                    w = v + (p.array(a["targets"][k-1]["POSITION"]) if "bufferView" in acc else 0)
                for t in w[tris]:
                    lo,hi = t.min(0),t.max(0)
                    if hi[2] < 0 or hi[1] < ys[0] or lo[1] > ys[-1]:
                        continue
                    i = np.flatnonzero((xs>=lo[0]-1e-6)&(xs<=hi[0]+1e-6))
                    j = np.flatnonzero((ys>=lo[1]-1e-6)&(ys<=hi[1]+1e-6))
                    (ax,ay,az),(bx,by,bz),(cx,cy,cz) = t
                    d = (bx-ax)*(cy-ay)-(cx-ax)*(by-ay)
                    if not len(i) or not len(j) or abs(d) < 1e-10:
                        continue
                    gx,gy = np.meshgrid(xs[i],ys[j])
                    u = ((gx-ax)*(cy-ay)-(cx-ax)*(gy-ay))/d
                    q = ((bx-ax)*(gy-ay)-(gx-ax)*(by-ay))/d
                    z = np.where((u>=-.02)&(q>=-.02)&(u+q<=1.02), az+u*(bz-az)+q*(cz-az), -1)
                    at = np.ix_([k],j,i)
                    sheets[at] = np.maximum(sheets[at],z[None])
    for sheet in sheets:
        # Holes take the nearest front in their own row, then the whole is eased so that a flat plate does not dip.
        for row in sheet:
            ok = np.flatnonzero(row > -.5)
            if len(ok):
                row[:] = np.interp(np.arange(len(row)),ok,row[ok])
        good = sheet[:,0] > -.5
        for i in np.flatnonzero(~good):
            sheet[i] = sheet[np.flatnonzero(good)[np.abs(np.flatnonzero(good)-i).argmin()]]
        wide = np.pad(sheet,2,mode="edge")
        ring = [wide[2+a:2+a+len(ys),2+b:2+b+len(xs)] for a in (-2,-1,0,1,2) for b in (-2,-1,0,1,2)]
        top = np.pad(np.max(ring,0),2,mode="edge")
        sheet[:] = np.mean([top[2+a:2+a+len(ys),2+b:2+b+len(xs)] for a in (-2,0,2) for b in (-2,0,2)],0)
    return xs,ys,sheets


def read_front(front, k, x, y):
    xs,ys,sheets = front
    i = np.clip((x-xs[0])/(xs[1]-xs[0]),0,len(xs)-1.001)
    j = np.clip((y-ys[0])/(ys[1]-ys[0]),0,len(ys)-1.001)
    a,b = i.astype(int),j.astype(int)
    u,v,s = i-a,j-b,sheets[k]
    return (s[b,a]*(1-u)+s[b,a+1]*u)*(1-v)+(s[b+1,a]*(1-u)+s[b+1,a+1]*u)*v


def finer(v, normals, tris, size=.05):
    """Cut long triangles on the chest so that they can follow it. Positions and normals are shared along each cut."""
    v,normals,tris = [list(map(tuple,np.asarray(q,float))) for q in (v,normals)] + [[tuple(map(int,t)) for t in np.asarray(tris).reshape(-1,3)]]
    out = []
    while tris:
        t = tris.pop()
        p = [np.array(v[i]) for i in t]
        edge = [np.linalg.norm((p[i]-p[(i+1)%3])[:2]) for i in range(3)]
        i = int(np.argmax(edge))
        if edge[i] <= size or max(q[1] for q in p) < 1.09 or max(q[2] for q in p) < .02:
            out.append(t)
            continue
        a,b,c = t[i],t[(i+1)%3],t[(i+2)%3]
        n = np.array(normals[a])+normals[b]
        v.append(tuple((p[i]+p[(i+1)%3])/2))
        normals.append(tuple(n/max(np.linalg.norm(n),1e-9)))
        m = len(v)-1
        tris += [(a,m,c),(m,b,c)]
    return np.array(v),np.array(normals),np.array(out)


class Gear(Cut):
    """Coordinates in millimetres from the soles, on the common rest skeleton."""
    def __init__(self, width=183, depth=161):
        super().__init__("head_face_base")
        self.part.parts.clear()
        self.part.mats.clear()
        self.width, self.depth = width, depth
        self.over = []  # the clothes a chest piece lies on: save() presses it onto them

    def face(self, ink, *pts, flat=False):
        name = "ember_inlay" if ink == "ember" else "detail_" + ink
        if not any(m["name"] == name for m in self.part.mats):
            self.part.mats.append(material(name, "FF923D" if ink == "ember" else ink))
        super().face(name, *((x,y-1600,z) for x,y,z in pts), flat=flat)

    def save(self, name):
        p = self.part
        joints = [p.g["nodes"][i]["name"] for i in p.g["skins"][0]["joints"]]
        front = chest_front(self.over) if self.over else None
        # The belt stays on the pelvis. Blend into the two upper spine joints
        # through the midriff so the cuirass can follow a parry or a dodge.
        for mat, (points,normals,indices) in self.faces.items():
            v = np.array(points,float)
            if front:
                v,normals,indices = finer(v,normals,indices)
            x,y,z = v.T
            n = len(v)
            press = np.zeros(n)
            if front:
                # Everything on the chest lies on the clothes: 14 mm for the lowest layer, and the layers over it keep
                # their order. Drawn further out it hangs in the air as soon as the figure turns or bends.
                press = np.clip((y-1.09)/.05,0,1)*np.clip((z-.02)/.03,0,1)
                body = read_front(front,0,x,y)
                lift = np.clip(z-body,0,None)
                lift = np.minimum(lift,.014+lift*.2)
                v[:,2] = z = z+(np.minimum(z,body+lift)-z)*press
            spine = np.clip((y-1.025)/.12,0,1)
            chest = np.clip((y-1.145)/.14,0,1)
            weights = np.array([1-spine,spine-chest,chest,np.zeros(n)]).T
            bones = [joints.index(b) for b in ("hips","spine","chest")] + [0]
            attrs = dict(POSITION=p.push(v,5126,"VEC3",True),
                         NORMAL=p.push(normals,5126,"VEC3"),
                         JOINTS_0=p.push([bones]*n,5121,"VEC4"),
                         WEIGHTS_0=p.push(weights,5126,"VEC4"))
            # Match the tunic's six displacement fields. Cap the radial shift
            # outside the cloth so long tools and brooches do not balloon.
            targets = []
            sx = np.clip(x/.164,-1,1)
            sz = np.clip(z/.122,-1,1)
            shifts = [(25,22+chest*10),(-17,-19),(10+22*chest,2*chest),
                      (chest*6,13*chest),(24,22-chest*6),(-14+12*chest,-7+7*chest)]
            for k,(dx,dz) in enumerate(shifts):
                delta = np.column_stack((sx*dx,np.zeros(n),sz*dz))/1000
                if front:
                    own = read_front(front,k+1,x+delta[:,0],y)-read_front(front,0,x,y)
                    delta[:,2] += (own-delta[:,2])*press
                targets.append(dict(POSITION=p.push(delta,5126,"VEC3",True)))
            p.parts.append(dict(attributes=attrs, material=mat, targets=targets,
                                indices=p.push(indices,5123,"SCALAR")))
        p.save(name)

    def box(self, ink, x, y, z, w, h, d=12, trim=None):
        # Chamfer the corners to keep the shape legible from the side.
        u, v = min(w*.25,10), min(h*.25,10)
        outline = [(-w+u,h),(w-u,h),(w,h-v),(w,-h+v),(w-u,-h),(-w+u,-h),
                   (-w,-h+v),(-w,h-v)]
        a = [(x+i,y+j,z) for i,j in outline]
        b = [(x+i,y+j,z-d) for i,j in outline]
        self.face(ink,*a)
        self.face(ink,*b)
        for i in range(8):
            self.face(trim if trim and i==1 else ink,b[i-1],b[i],a[i],a[i-1])

    def band(self, ink, y, height, offset, tilt=0):
        w,d = self.width+offset,self.depth+offset
        def pt(i,h):
            a = math.pi*i/8
            return (w*math.sin(a),y+h+math.sin(a)*tilt,d*math.cos(a)-6)
        for i in range(16):
            self.face(ink,pt(i,0),pt(i+1,0),pt(i+1,height),pt(i,height))

    def belt(self, trim, cloth=HIDE, tilt=0):
        self.band(INK,953,94,0,tilt)
        self.band(cloth,963,78,3,tilt)
        self.band(trim,1024,8,6,tilt)

    def buckle(self, trim, stone=INK):
        z = self.depth+30
        self.box(INK,0,994,z-9,60,51,35)
        self.box(trim,0,994,z,52,42)
        self.box(HIDE,0,994,z+7,38,28)
        self.stone(stone,0,994,z+15,27,28,12)

    def pouch(self, s, leather=HIDE, trim=GILT):
        x,z = s*(self.width-46),self.depth+20
        self.box(INK,x,933,z,61,83,78)
        self.box(leather,x,927,z+9,55,70,59)
        self.box(EDGE,x,976,z+15,58,29,20)
        self.face(EDGE,(x-53,953,z+15),(x+53,953,z+15),(x,918,z+21))
        self.box(INK,x,942,z+23,13,32)
        self.stone(trim,x,944,z+25,10,12)

    def vial(self,x,y,z,colour):
        self.rings(INK,(x,y-47,z,22,22),(x,y-29,z,32,32),
                   (x,y+25,z,32,32),(x,y+47,z,15,15),n=7)
        self.rings(colour,(x,y-38,z,30,30),(x,y-23,z,36,36),
                   (x,y+17,z,36,36),(x,y+32,z,28,28),n=7)
        self.rings(GILT,(x,y+39,z,23,23),(x,y+54,z,23,23),n=7)
        self.rings(EDGE,(x,y+54,z,13,13),(x,y+72,z,14,14),n=6)
        self.stone(BONE,x-11,y+7,z+34,5,16,3)

    def scroll(self,x,z):
        self.rings(BONE,(x,823,z,31,32),(x,1130,z,31,32),n=8)
        for y in (844,947,1020,1094):
            self.rings(HIDE if 900<y<1080 else GILT,(x,y,z,36,36),(x,y+16,z,36,36),n=8)
        self.stone(RED,x,967,z+37,20,25)

    def strap(self, ink, s, depth):
        # Carry the diagonal over the collar then turn under the belt.
        path = [(-161,1009,depth-56),(-99,1128,depth-8),(16,1294,depth),
                (116,1431,depth-8),(157,1512,78),(159,1554,-15)]
        for dx,material_id,w,lift in ((0,INK,31,0),(0,ink,23,5),(15,EDGE,3,8)):
            for a,b in zip(path,path[1:]):
                self.face(material_id,*[(s*(p[0]+dx+i),p[1],p[2]+lift)
                                         for p,i in ((a,-w),(a,w),(b,w),(b,-w))])
        self.stone(GILT,s*39,1330,depth+8,22,28)

    def gorget(self, base, trim, z=182, w=186, y=1390, drop=130):
        # Overlapping folded plates. Back faces are kept for the low camera.
        for s in SIDES:
            def v(x,h,d):
                return (s*x*w/180,y+h,z+d)
            self.fold(base,v(77,-23,2),v(0,3,6),v(178,91,-133),
                      v(155,-31,-78),v(0,-drop,5))
            self.face(trim,v(0,-drop,11),v(155,-31,-73),v(156,-11,-73),v(0,-drop+22,11))
            self.face(trim,v(0,0,11),v(178,89,-130),v(159,59,-89),v(0,-16,11))

    def pendant(self,trim,stone,x,y,z,r):
        self.stone(INK,x,y,z,r+6,r*1.41+6,18)
        self.stone(trim,x,y,z+13,r,r*1.41,16)
        self.stone(stone,x,y,z+26,r*.61,r*.92,12)
        self.stone(BONE,x-r*.11,y+r*.22,z+39,r*.09,r*.19,3)

    def scales(self, metal, trim, count=3):
        for s in SIDES:
            for i in range(count):
                y = 826+i*66
                x = self.width-60
                z = self.depth+20+i*13
                def at(dx,dy,d):
                    return (s*(x+dx),y+dy,z+d)
                self.fold(metal,at(6,1,9),at(-57,55,-1),at(64,55,-61),
                          at(48,-21,-50),at(-13,-73,1),at(-50,-44,1))
                self.face(trim,at(-49,-43,5),at(-13,-74,5),at(48,-22,-45),
                          at(-11,-51,9))
        self.buckle(trim)

    def chain(self,trim,gem,z=174,span=133,y=1282):
        for s in SIDES:
            for i in range(5):
                t = i*.2
                def link(u,offset):
                    return (s*u*span,y+146*u*u+offset,z-u*u*44)
                a,b = 1-t,.8-t
                self.face(trim, link(a,-5),link(a,5),link(b,5),link(b,-5))
                self.stone(trim,*link(a,0),15,19)
        self.pendant(trim,gem,0,y-26,z,45)


SOURCES = {'head_foil':'head_heir_hood_open','cloak_foil':'cloak_heir_ragged'}


def piece(src, name, dyes, fit=None):
    SOURCES[name] = src
    p = Part(src)
    if fit:
        p.deform(fit)
    for mat, ink in dyes.items():
        p.mat(mat)
        p.swatch(mat,material(mat,ink))
    p.save(name)
    return name


def visors(wear):
    # Tie the face to the equipped head slot, independent of chest armour.
    # Both cuts retain the original eye surfaces and player-level glow.
    for helm, name, steel in (("duelists_hood","face_foil",False),
                              ("watchers_helm","face_keep",True)):
        c = Cut("head_heir_veil")
        c.part.swatch("veil_thread",material("veil_thread",GILT))
        c.part.swatch("cloth_navy",material("cloth_navy",IRON if steel else "252D30"))
        c.part.mats.extend([material("rim",GILT),material("inset",INK),
                            material("enamel",STEEL if steel else MINT)])
        for s in SIDES:
            def panel(ink,*points):
                c.face(ink,*[(s*x,y,z) for x,y,z in points])
            if steel:
                # Ridged steel cheek guards and a fluted chin. Keep the
                # open visor above the nose bridge clear in profile too.
                c.fold("cloth_navy",(s*45,33,126),(0,72,135),(s*66,57,105),
                       (s*82,56,79),(s*56,-13,95),(0,-42,121),(0,28,145))
                panel("enamel",(0,73,139),(64,59,110),(52,51,119),(0,62,143))
                panel("rim",(0,-42,125),(55,-12,100),(51,-4,109),(0,-31,132))
                panel("cloth_navy",(0,73,139),(0,27,149),(44,33,130))
                panel("cloth_navy",(0,27,149),(0,-38,125),(46,32,130))
                for i in range(3):
                    x = 8+i*14
                    z = 151-i*6
                    panel("inset",(x,46-i*3,z),(x+7,43-i*3,z-2),
                          (x+9,-3+i*4,z-9),(x+3,-13+i*5,z-7))
                # Swept angular vanes echo the plate's chevrons.
            else:
                # An open pair of opposing curved blades, like the cloak.
                panel("rim",(9,8,129),(41,33,117),(69,56,98),(53,32,109),(30,18,124))
                panel("enamel",(22,1,122),(61,24,104),(46,6,112))
                c.stone("rim",s*82,54,77,8,13,4)
        if steel:
            c.stone("rim",0,62,145,9,18,6)
        c.finish(name)
        SOURCES[name] = "head_heir_veil"
        wear["items"][helm]["face"] = [name]


def hero_kits(wear):
    # Use the shared veil even when the Duelist hood replaces the hair.
    hood = Cut("head_heir_hood_open")
    hood.part.swatch("cloth_storm",material("cloth_storm",JADE))
    hood.part.mats.extend([material("edge",GILT),material("fold",MINT)])
    for s in SIDES:
        path = [(0,205,151),(49,194,148),(82,155,138),(94,90,122),(99,12,95)]
        for a,b in zip(path,path[1:]):
            hood.face("edge",*((s*(x+(side if x else 0)),y+(side if x<80 else 0),z+4)
                               for (x,y,z),side in [(a,0),(b,0),(b,8),(a,8)]))
    hood.stone("edge",0,209,163,19,35)
    hood.stone("shadow",0,209,174,8,16)
    for s in SIDES:
        # Two rows of contrasting piping return from the crown to the ears.
        for i in range(2):
            h = 11*i
            hood.face("fold" if i else "edge",(s*13,226+h,149-h),
                      (s*59,214+h,141-h),(s*93,165+h,119-h),
                      (s*61,206+h,145-h),(s*18,220+h,153-h))
        hood.stone("edge",s*100,104,125,8,14,4)
    hood.finish("head_foil")
    wear["items"]["duelists_hood"] = {"head":["head_foil"],"hair":[]}

    def tuck_back(v):
        x,y,z = v.T
        z += .077*np.clip((-z-.095)/.105,0,1)*np.clip((1.565-y)/.125,0,1)
        y += .7*np.clip(1.27-y,0,1)  # the torn ends, drawn up into a hem
    wear["default"]["neck"] = [piece("neck_heir_oxblood","neck_pilgrim",{},tuck_back)]
    def over_plates(v):
        v[:,0] *= 1.09
        v[:,2] *= 1.12
    wear["default"]["skirt"] = [piece("skirt_civ_skirt_bone","skirt_pilgrim",{"cloth_bone":"3A4152"},over_plates)]
    def cut_scarf(v):
        x,y,z = v.T
        hem = np.clip((1.47-y)/.4,0,1)
        y += .185*hem
        z -= .032*hem
        x *= 1-.17*hem
    def cut_mantle(v):
        x,y,z = v.T
        fall = np.clip((1.4-y)/1.1,0,1)
        y += fall*(.41+.34*x)
        x += fall*.074
        z -= .028*fall
    def collar(v):
        x,y,z = v.T
        fold = np.clip((1.52-y)/.45,0,1)
        y += .281*fold
        z -= .051*fold

    from tailor_modular import embroidery
    mantle = Part("cloak_heir_ragged")
    mend(mantle)
    mantle.deform(cut_mantle)
    mantle.swatch("cloth_storm",material("cloth_storm",JADE))
    mantle.swatch("cloth_storm_b",material("cloth_storm_b","164344"))
    blades = []
    for s in SIDES:
        for pts in [[(.014,1.17),(.061,1.07),(.108,.82),(.025,1.01)],
                    [(.072,1.10),(.121,1.07),(.160,.95),(.113,.99)]]:
            blades.append([(s*x,y) for x,y in pts])
    embroidery(mantle,material("foils",GILT),blades)
    mantle.save("cloak_foil")
    wear["items"]["duelists_leathers"] = {
        "neck":[piece("neck_heir_oxblood","neck_foil",{"cloth_oxblood":JADE},cut_scarf)],
        "torso":[piece("torso_heir_harness","torso_foil",{"cloth_navy":"202835",
                 "leather_brown":"86402B","steel":GILT})],
        "cloak":["cloak_foil"],"shoulder_l":[],"shoulder_r":[],
        "arms":["arms_heir_cracks","arms_heir_wraps"],
        "legs":[piece("legs_heir_kneeguards","legs_foil",{"bone_ivory":JADE,
                 "cloth_dusk":"302831","leather":HIDE})],
        "skirt":[piece("skirt_civ_skirt_bone","skirt_foil",{"cloth_bone":JADE},over_plates)],
        "kit":["kit_foil"]}
    plate = {
        "neck":[piece("neck_heir_oxblood","neck_keep",{"cloth_oxblood":"482A2F"},collar)],
        "cloak":[piece("cloak_heir_spire","cloak_keep",{"cloth_navy":"392630",
                  "cloth_storm":"512B32","bone_ivory":GILT})],
        "kit":["kit_keep"]}
    for slot, src in (("torso","torso_plate_cuirass"),("arms","arms_plate_vambraces"),
                      ("shoulder_l","shoulder_l_plate_pauldron"),
                      ("shoulder_r","shoulder_r_plate_pauldron"),
                      ("legs","legs_plate_greaves"),("feet","feet_plate_sabatons")):
        plate[slot] = [piece(src,slot+"_keep",{"steel":"3B4046" if slot!="torso" else "30353B"})]
    plate["arms"].insert(0,"arms_heir_cracks")
    plate["legs"].insert(0,"legs_heir_trousers")
    # The plate covers the chest. Its old harness would show through on turns.
    wear["items"]["wardens_plate"] = plate
    wear["default"]["kit"] = ["kit_pilgrim"]


def kit(role):
    heavy = role in ("keep","warden","maul","regent","king","forge","sworn")
    g = Gear(211,192) if heavy else Gear()
    z = g.depth
    if role == "pilgrim":
        g.belt(EDGE,HIDE,-18)
        g.pouch(-1,HIDE,STEEL)
        g.buckle(STEEL,RED)
        g.pendant(STEEL,"ember",139,1410,147,29)
    elif role == "foil":
        g.belt(GILT,JADE,28)
        g.band(RED,1008,42,8,-21)
        g.pendant(GILT,MINT,0,998,z+19,36)
        for s in SIDES:
            g.box(HIDE,s*119,932,z-8,43,84,50)
            for i in range(2):
                x = s*(98+i*40)
                g.box(INK,x,1042,z,16,90,28)
                g.box(GILT,x,1053,z+6,19,10)
                g.box(GILT,x,1116,z+6,18,12)
                g.stone(MINT,x,1132,z+7,11,15)
        g.strap(HIDE,-1,171)
        g.pendant(GILT,MINT,-129,1388,162,33)
    elif role in ("keep","warden","sworn","forge"):
        trim = STEEL if role=="sworn" else GILT
        metal = IRON if role!="warden" else "402C34"
        g.belt(trim,INK)
        g.scales(metal,trim,2 if role=="forge" else 3)
        g.gorget(metal,trim,196,211,1395,173)
        for s in SIDES:
            for i in range(3):
                y = 1092+i*60
                g.face(metal,(0,y-34,206),(s*178,y+35,104),
                       (s*174,y+97,98),(0,y+48,209))
                g.face(trim,(0,y-34,209),(s*178,y+35,108),
                       (s*168,y+40,119),(0,y-22,213))
        g.pendant(trim,"ember" if role in ("keep","forge") else RED,0,1344,207,52)
        if role in ("keep","forge"):
            for s in SIDES:
                g.face(INK,(0,1386,252),(s*19,1340,251),(0,1300,251))
            g.stone("ember",0,1346,255,8,23,4)
    elif role in ("maul","king","regent","widow","duelist"):
        trim = {"king":MINT,"widow":BONE,"duelist":RED,"regent":GILT,"maul":BONE}[role]
        cloth = VELVET if role in ("widow","regent") else INK
        g.belt(trim,cloth)
        if role in ("maul","king"):
            g.scales(IRON,trim)
        else:
            g.buckle(trim)
        if role=="maul":
            for s in SIDES:
                g.stone(BONE,s*150,1330,214,40,40,14)
                g.stone("ember",s*150,1330,228,20,20)
        elif role=="duelist":
            g.strap(RED,-1,156)
            g.pendant(RED,"ember",-99,1405,165,22)
        else:
            g.chain(trim,"ember" if role!="widow" else RED,234 if heavy else 163)
            for s in SIDES:
                for i in range(4):
                    g.stone(trim,s*(58+i*28),965-17*i,z+15-i*11,15,17)
                g.stone(trim,s*141,821,z-31,22,66)
    return g


def work_kit(role):
    g = Gear(179,158)
    if role=="smith":
        g = Gear(191,193)
        g.belt(STEEL,INK,-9)
        g.buckle(EDGE)
        g.pouch(-1)
        for i in range(3):
            x = 74+i*42
            g.box(HIDE,x,955,210,16,134-i*14,40)
            g.box(STEEL,x,1055-i*13,217,18,31)
            g.box(EDGE,x,961,224,22,28,36)
        g.box(IRON,113,1117,225,79,40,86,STEEL)
        g.box(STEEL,54,1117,229,21,44,94)
    elif role in ("chemist","mire"):
        g.belt(GILT,HIDE,-12)
        g.buckle(GILT,MINT)
        for s in SIDES:
            for i in range(2):
                g.vial(s*(86+68*i),906-i*40,202-31*i,
                       (MINT,RED)[i] if role=="chemist" else (JADE,"91689D")[i])
        if role=="mire":
            g.chain(MINT,"ember",176)
    elif role in ("tally","clerk","priest"):
        g.belt(EDGE,VELVET if role=="clerk" else RED)
        g.scroll(-132,161)
        g.pouch(1,HIDE)
        g.buckle(GILT,RED)
        if role=="priest":
            g.chain(GILT,RED,193)
    elif role in ("trader","woods","hunter","raider","scout"):
        trim = GILT if role=="trader" else STEEL
        g.belt(trim,HIDE,16)
        wrap = {"raider":RED, "hunter":"284039", "scout":JADE}.get(role,HIDE)
        g.pouch(1,wrap,trim)
        g.strap(wrap,1,166)
        g.buckle(trim)
        if role=="trader":
            g.pouch(-1,RED)
        elif role=="scout":
            g.scroll(-134,151)
        else:
            for i in range(3):
                x,z = -74-i*39,176-i*17
                g.box(INK,x,948,z,16,106,40)
                g.box(EDGE,x,1044,z+4,16,40)
                g.stone(BONE,x,1081,z+9,17,25)
    elif role in ("elder","abbess","seer","nan"):
        trim = MINT if role=="abbess" else GILT
        g.belt(trim,VELVET)
        g.pendant(trim,RED if role=="elder" else JADE,0,984,171,38)
        g.chain(trim,MINT if role!="elder" else RED,203)
        if role=="abbess":
            for s in SIDES:
                g.rings(GILT,(s*104,835,171,48,42),(s*104,938,171,22,20),n=7)
                g.stone(MINT,s*104,818,171,17,27)
    elif role=="fisher":
        g.belt(EDGE)
        g.pouch(-1)
        g.buckle(STEEL)
        for i in range(3):
            x = 70+i*43
            g.box(HIDE,x,960,163,4,74)
            g.stone(RED,x,899-i*22,164,18,38)
            g.stone(BONE,x,881-i*22,170,14,24)
    elif role=="pyre":
        g.belt(EDGE,INK)
        g.gorget(INK,EDGE,197,219,1397,123)
        g.pendant(EDGE,"ember",0,1348,200,40)
        for s in SIDES:
            for i in range(3):
                g.box(IRON,s*(41+i*46),974,193-i*14,22,69-i*5,40)
                g.stone("ember",s*(41+i*46),980,196-i*14,8,45-i*7)
    return g


ROLES = {
    "warden":"guardian1", "duelist":"guardian2", "maul":"guardian3",
    "widow":"guardian4", "regent":"guardian5", "king":"king",
    "forge":"gaz npc_gaz_npc", "sworn":"elite1 elite2 elite3 elite4 elite5",
    "smith":"npc_smith", "chemist":"npc_alchemist", "tally":"npc_task",
    "clerk":"npc_dunn keeper", "priest":"precentor", "trader":"npc_store",
    "woods":"bandit", "hunter":"poacher", "scout":"npc_ranger npc_ketch",
    "raider":"raider", "elder":"npc_elder", "abbess":"abbess", "seer":"seer",
    "nan":"npc_nan", "fisher":"npc_fisher", "mire":"hexer", "pyre":"pyre lesser5"
}


def build(check=False):
    manifest, wear = ROOT/"mod_manifest.json", ROOT/"mod_wear.json"
    m,w = [json.loads(f.read_bytes()) for f in (manifest,wear)]
    hero_kits(w)
    visors(w)
    for role in ["pilgrim","foil","keep",*ROLES]:
        g = kit(role)
        if not g.faces:
            g = work_kit(role)
        assert g.faces, role
        g.over = HERO_CHEST.get(role) or sorted({n for who in ROLES[role].split() for n in m["outfits"][who]["pieces"]
                                                 if n.startswith(("torso_","neck_"))})
        g.save("kit_"+role)
        for who in ROLES.get(role,"").split():
            outfit = m["outfits"][who]
            outfit["pieces"] = [n for n in outfit["pieces"] if not n.startswith("kit_")] + ["kit_"+role]
    index = {entry["file"][:-4]:entry for entry in m["pieces"]}
    for f,data in outputs.items():
        dst = f.stem[4:]
        if dst.startswith("kit_"):
            entry = dict(file=dst+".glb",slot="kit",hides_regions=[],hides_slots=[])
        else:
            src = SOURCES[dst]
            entry = dict(index[src],file=dst+".glb")
        if dst not in index:
            m["pieces"].append(entry)
        else:
            assert index[dst] == entry, dst
        publish(f,data,check)
        p = Part(dst)
        for a in p.parts:
            attrs = a["attributes"]
            assert len(a["targets"])==6 and len(p.array(attrs["POSITION"]))>0
            assert np.allclose(p.array(attrs["WEIGHTS_0"]).sum(1),1,atol=.002)
            assert np.isfinite(p.array(attrs["NORMAL"])).all()
            assert p.array(a["indices"]).max()<len(p.array(attrs["POSITION"]))
    for path,obj,indent in ((manifest,m,None),(wear,w,1)):
        if json.loads(path.read_bytes()) != obj:
            data = json.dumps(obj,ensure_ascii=False,indent=indent,separators=None if indent else (",",":"))
            publish(path,(data+"\n").encode(),check)
    print(f"{len(outputs)} pieces {'verified' if check else 'built'}")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true")
    build(parser.parse_args().check)
