"""Blender 5.1 --background --factory-startup -noaudio --python tools/nightfall.py
Use after the tailor_* passes. Existing modular shapes are read, never overwritten.
The folded forms are triangulated in Blender and skinned on the existing rig.
"""
from pathlib import Path
from math import tau, cos, sin
import json
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from tailor_modular import ROOT, Part, material, outputs
from mathutils import Vector

path = ROOT / "mod_manifest.json"
manifest = json.loads(path.read_bytes())
rows = {r["file"][:-4]: r for r in manifest["pieces"]}
check = "--check" in sys.argv
inks = dict(ash="202632", soot="141921", brass="daad62", ember="aa442e", rust="73302b",
            cream="d2b884", honey="a17036", pine="164843", sea="419085", bone="d8d2b3",
            wine="6a1a2d", steel="485461", plum="391d31", jade="28584d")
shapes = []


def panel(ink, *vertices):
    shapes.append((ink, list(vertices)))


def ring(ink, bands, count=16, tilt=0):
    last = []
    for x,y,z,w,d in bands:
        pts = [(x+w*sin(tau*i/count), y+w*sin(tau*i/count)*tilt, z+d*cos(tau*i/count)) for i in range(count)]
        if last:
            for j in range(count):
                panel(ink, last[j-1],last[j],pts[j],pts[j-1])
        last = pts


def make(name, source, joint, inherit=False, colors=None):
    p = Part(source)
    if not inherit:
        p.parts.clear()
        p.mats.clear()
    for old, ink in (colors or {}).items():
        p.swatch(old,material(old,inks[ink]))
    bone = next(j for j,i in enumerate(p.g["skins"][0]["joints"]) if p.g["nodes"][i]["name"]==joint)
    verts, faces = [], []
    for _, pts in shapes:
        faces.append(list(range(len(verts), len(verts)+len(pts))))
        verts.extend((x*.001, -z*.001, y*.001) for x,y,z in pts)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    assert not mesh.validate(), name
    mesh.calc_loop_triangles()
    # Author in Y-up millimetres. Flat planes facing out keep the cel bands broad.
    batches = {}
    for tri in mesh.loop_triangles:
        tint = shapes[tri.polygon_index][0]
        vs, normals, indices = batches.setdefault(tint, ([],[],[]))
        xyz = [mesh.vertices[i].co.copy() for i in tri.vertices]
        n = tri.normal.copy()
        mid = sum(xyz,Vector()) / 3
        if n.dot(Vector((mid.x,mid.y,mid.z-(1.74 if joint=='head' else 1.34)))) < 0:
            xyz.reverse()
            n.negate()
        assert n.length > .99
        indices.extend(range(len(vs),len(vs)+3))
        vs.extend((x,z,-y) for x,y,z in xyz)
        normals.extend([(n.x,n.z,-n.y)]*3)
    for ink, arrays in batches.items():
        p.mats.append(material("night_"+ink, inks[ink]))
        p.surface(len(p.mats)-1,*arrays,bone)
    p.save(name)
    bpy.data.meshes.remove(mesh)
    shapes.clear()
    row = dict(rows[source]) if inherit else dict(slot="lineage", hides_slots=[], hides_regions=[])
    row["file"] = name+".glb"
    rows[name] = row


def ribbon(ink, spine):
    for (x,y,z,w),(a,b,c,d) in zip(spine,spine[1:]):
        panel(ink,(x-w,y,z),(x+w,y,z),(a+d,b,c),(a-d,b,c))


# Ashen Blade. Soot-scarred hood, scarf thrown back over one shoulder.
ring("soot",[(0,1446,-25,244,202),(0,1533,-9,184,169),(0,1580,0,151,143)],tilt=.13)
ring("rust",[(0,1502,-6,212,189),(0,1535,-8,189,178),(0,1559,-8,176,156)],tilt=-.20)
ring("ash",[(0,1535,0,189,176),(0,1550,0,177,165),(0,1582,0,158,141)],tilt=.17)
for i in range(5):
    x = -109+i*17
    z = 187-0.0024*x*x
    panel("honey",(x,1520-x*.2,z),(x+4,1519-x*.2,z+3),(x+10,1531-x*.2,z+3),(x+6,1532-x*.2,z))
ribbon("ember",[(-172,1524,-134,44),(-254,1422,-242,68),(-298,1297,-305,50),(-330,1103,-352,36),(-288,1026,-390,31),(-311,946,-418,1)])
ribbon("honey",[(-189,1519,-137,4),(-290,1425,-246,6),(-327,1298,-308,6),(-353,1105,-355,4),(-305,1025,-395,3)])
ribbon("rust",[(-192,1535,-100,42),(-281,1410,-183,43),(-369,1331,-236,29),(-412,1197,-285,1)])
panel("brass",(-228,1451,92),(-158,1435,156),(-153,1421,164),(-235,1439,89))
make("night_ash","head_face_base","chest")

# Knife Bearer. A half-mantle lacquered with reed-green bands.
for i in range(3):
    x,y=198+i*20,1562-i*66
    for side in (1,-1):
        panel("pine",(104,y,side*123),(x+64,y+36,side*87),(x+151,y-108,side*52),(x+55,y-77,side*132),(123,y-78,side*149))
        panel("sea",(x+55,y-77,side*133),(x+151,y-108,side*53),(x+127,y-91,side*77),(x+47,y-62,side*135))
    panel("brass",(x-50,y-42,150),(x+23,y-43,140),(x+63,y-65,134),(x+11,y-58,145))
    panel("jade",(x+64,y+36,-87),(x+64,y+36,87),(x+151,y-108,52),(x+151,y-108,-52))
ribbon("sea",[(172,1499,-211,54),(231,1312,-291,56),(291,1124,-350,38),(249,886,-401,28),(331,705,-426,1)])
make("night_reed","head_face_base","chest")

# Exiled Noble. Overlapping wine-lacquer scales and a gold-edged high collar.
ring("plum",[(0,1458,-81,237,151),(0,1568,-113,208,109),(0,1660,-136,226,64)])
ring("brass",[(0,1646,-136,226,74),(0,1661,-136,227,66)])
for s in (-1,1):
    for i in range(3 if s==1 else 2):
        x,y = 290+i*26,1574-i*72
        def pt(a,b,c): return (s*(x+a),y+b,c)
        panel("wine",pt(-171,-4,112),pt(-28,7,154),pt(95,27,65),pt(77,-60,88),pt(-41,-96,177),pt(-166,-78,122))
        panel("plum",pt(-171,-4,112),pt(-28,7,154),pt(95,27,65),pt(58,28,-148),pt(-160,6,-212))
        panel("wine",pt(58,28,-148),pt(-160,6,-212),pt(-152,-86,-242),pt(64,-62,-158))
        panel("brass",pt(-41,-96,178),pt(77,-60,89),pt(81,-46,90),pt(-42,-82,180))
        panel("brass",pt(64,-62,-159),pt(-152,-86,-243),pt(-143,-73,-242),pt(66,-49,-159))
        panel("brass",pt(-118,-37,153),pt(-96,-33,153),pt(-93,-42,155),pt(-116,-47,153))
        panel("steel",pt(95,27,65),pt(58,28,-148),pt(64,-62,-158),pt(77,-60,88))
    ribbon("wine",[(s*226,1480,-230,41),(s*288,1290,-310,56),(s*281,964,-382,42),(s*319,761,-414,2)])
make("night_house","head_face_base","chest")

# A lacquered, tilted sedge hat for the villager. The rim clears the brows.
ring("honey",[(0,1796,-8,282,284),(0,1820,-8,292,297),(0,1936,-8,77,68),(0,1945,-8,1,1)],20,-.12)
ring("cream",[(0,1814,-8,294,299),(0,1826,-8,291,298)],20,-.12)
ring("rust",[(0,1910,-8,133,130),(0,1934,-8,88,82)],20,-.12)
make("hair_night_farmer","hair_folk_curly","head")

# The road bandit wears a rust-red wrap knotted high with two uneven tails.
ring("rust",[(0,1788,0,148,148),(0,1854,0,155,156),(0,1887,0,106,98),(0,1892,0,1,1)],tilt=-.08)
ring("ember",[(0,1812,0,158,161),(0,1827,0,159,161)],tilt=.1)
ribbon("rust",[(111,1815,-93,33),(202,1767,-201,44),(238,1658,-255,28),(315,1576,-321,1)])
ribbon("ember",[(132,1801,-103,28),(201,1823,-195,41),(266,1788,-263,4)])
make("head_night_bandit","head_bandit_brow","head",True,{"cloth_navy":"soot","cloth_slate":"ash"})

# Gravemaul. A broken shrine's ropes and split votive strips hang from the tusks.
for s in (-1,1):
    x=s*317
    ring("brass",[(x,1820,-6,38,53),(x,1889,-6,44,64)],10)
    for i in range(3 if s>0 else 2):
        y=1832-i*85
        ribbon("cream" if i==1 else "wine",[(x,y,10,34),(x+17*s,y-56,27,38),(x-9*s,y-101,44,20)])
        panel("brass",(x-20,y-40,33),(x+26,y-40,33),(x+26,y-49,37),(x-20,y-49,37))
for side in (-1,1):
    for i in range(3):
        x = (130+i*41)*side
        panel("rust" if i==1 else "wine",(x,1875,-134),(x+side*36,1920,-159),(x+side*56,2190-i*54,-208),(x-side*19,2030,-221))
ring("wine",[(0,1821,-120,194,131),(0,1901,-130,135,151),(0,1958,-151,50,95)])
make("head_night_boar","head_boss_boar","head",True,{"iron_grey":"steel","cloth_white":"rust"})

for outfit,old,new in [("npc_villager0","hair_folk_curly","hair_night_farmer"),
                       ("bandit","head_bandit_brow","head_night_bandit"),
                       ("guardian3","head_boss_boar","head_night_boar")]:
    arr=manifest["outfits"][outfit]["pieces"]
    if old in arr:
        arr[arr.index(old)] = new
    assert new in arr
manifest["pieces"]=list(rows.values())
for dest, data in outputs.items():
    if check:
        assert dest.read_bytes()==data,dest
    else:
        dest.write_bytes(data)
if check:
    assert json.loads(path.read_bytes())==manifest
else:
    path.write_text(json.dumps(manifest,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf8",newline="\n")
print("NIGHTFALL",len(outputs),"fitted pieces")
