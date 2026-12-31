"""Blender 5.1, run with blender -b --factory-startup -P build.py."""
import bpy, json, gzip, math
from pathlib import Path
from mathutils import Vector
from math import cos, sin, pi
out=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
palette=['#191923','#343442','#555663','#77767A','#A19B91','#C1B7A3','#952735','#E04431','#FF9126','#FFCD63','#FF7142','#A87543']
mats=[]
for i,h in enumerate(palette):
    c=tuple(((v/255+.055)/1.055)**2.4 for v in bytes.fromhex(h[1:]))+(1,)
    m=bpy.data.materials.new(h); m.use_nodes=True
    m.diffuse_color=c
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=c
    bs.inputs['Roughness'].default_value=.94
    bs.inputs['Specular IOR Level'].default_value=.12
    if i in [8,9]:
        bs.inputs['Emission Color'].default_value=c
        bs.inputs['Emission Strength'].default_value=2.2
    mats.append(m)
verts=[]; polys=[]; ids=[]; cache={}
def idx(v):
    k=tuple(round(x,4) for x in v)
    if k not in cache:
        cache[k]=len(verts); verts.append(k)
    return cache[k]
def face(v,m):
    polys.append([idx(p) for p in v]); ids.append(m)
def rect(x,y,b=0):
    if b:
        return [(-x+b,-y),(x-b,-y),(x,-y+b),(x,y-b),(x-b,y),(-x+b,y),(-x,y-b),(-x,-y+b)]
    return [(-x,-y),(x,-y),(x,y),(-x,y)]
def stack(levels, colors, base=1, top=3):
    face(levels[0][::-1],base);face(levels[-1],top)
    for a,b,p in zip(levels,levels[1:],colors):
        for j in range(len(a)):
            i=(j+1)%len(a)
            face([a[j],a[i],b[i],b[j]],p if isinstance(p,int) else p[j%len(p)])
def block(levels,colors,base=1,top=3,cx=0,cy=0):
    stack([[(x+cx,y+cy,z) for x,y in rect(*dims)] for z,*dims in levels],colors,base,top)
def badge(pts,d,m,side=0):
    # CCW front decoration
    a=side*pi/2
    face([(x*cos(a)+d*sin(a),x*sin(a)-d*cos(a),z) for x,z in pts],m)
# Stone plinth
block([(0,.352,.319,.108),(.169,.336,.312,.102),(.235,.286,.262,.083)],[[3,2,3,4,3,3,2,4],[4,3,4,5,4,4,3,5]],1,4)
block([(.221,.24,.226,.068),(.287,.226,.21,.054),(.34,.196,.178,.04)],[2,[4,3,3,3]],1,3)
# Hand-hewn shaft, chipped corners
levels=[]
for z,hw,hd,ch in [(.30,.174,.159,.048),(.44,.174,.159,.036),(.52,.174,.159,.042),(.84,.174,.159,.042),(.928,.174,.159,.043),(1.367,.174,.159,.054)]:
    r=rect(hw,hd,ch)
    if z==.44:r[0]=(-.061,-hd);r[-1]=(-hw,-.098)
    if z==.84:r[1]=(.086,-hd);r[2]=(hw,-.063)
    levels.append([(x,y,z) for x,y in r])
stack(levels,[[4,3,3,4,4,3,3,5],[4,3,3,4,4,3,3,3],[4,4,3,4,4,3,3,5],[4,2,3,4,4,3,3,5],[4,3,3,4,4,3,3,5]])
for s in range(4):
    d=(.162,.177)[s%2]
    badge([(-.083,.533),(0,.42),(.083,.533),(.083,.846),(0,.94),(-.083,.846)],d,2,s)
    badge([(-.064,.702),(0,.775),(.064,.702),(0,.869)],d+.003,7,s)
    badge([(-.042,.635),(0,.504),(.042,.635),(0,.72)],d+.003,5,s)
    badge([(-.114,.597),(-.093,.544),(-.103,.731)],d,3,s)
    badge([(.09,.475),(.116,.44),(.116,.585)],d,3,s)
# Vermilion binding, angled overlap
def wrap(h,t,s,r,col):
    stack([[(x,y,z+s*x) for x,y in rect(.174+r,.159+r,.051)] for z in [h,h+t]], [col],6,7)
wrap(1.031,.164,.083,.009,[6,7])
wrap(1.082,.089,-.21,.014,[7,6])
wrap(1.137,.022,-.21,.016,10)
wrap(1.011,.059,.181,.019,[7,6])
# Tied ribbon tails, two-sided folded cloth
tails=set()
def ribbon(lines):
    rows=[[(x-w,y,z+k),(x,y-.016,z),(x+w,y,z-k)] for x,y,z,w,k in lines]
    for u,v in zip(rows,rows[1:]):
        for j in [0,1]:
            p=[u[j],v[j],v[j+1],u[j+1]]
            tails.add(len(polys));face(p,[7,6][j])
ribbon([(.088,-.213,1.11,.032,0),(.19,-.245,.977,.047,.018),(.247,-.19,.788,.048,.003),(.211,-.172,.652,.035,-.048)])
ribbon([(.10,-.195,1.09,.038,0),(.25,-.214,1.041,.052,.045),(.346,-.14,.916,.044,-.012),(.377,-.082,.875,.031,.027)])
block([(1.01,.048,.033),(1.083,.096,.073),(1.158,.056,.047)],[[6,7,6,6],[7,6,7,7]],6,10,.086,-.211)
block([(1.045,.029,.061),(1.082,.029,.076),(1.148,.027,.054)],[7,10],6,7,.086,-.211)
# Lantern stone shelf
block([(1.28,.182,.173,.042),(1.332,.178,.174,.043),(1.436,.315,.299,.066),(1.501,.315,.299,.066),(1.536,.28,.273,.064)],[2,[3,2,3,3],[4,3,3,4],5],2,4)
block([(1.535,.26,.26),(1.587,.249,.249)],[0],0,1)
# Amber core and heavy vertical posts
block([(1.57,.196,.196),(1.642,.196,.196),(1.954,.196,.196),(2.044,.196,.196)],[8,9,8],8,8)
for x in [-.208,.208]:
    for y in [-.208,.208]:
        block([(1.58,.038,.038),(2.04,.038,.038)],[[0,1,0,1]],0,0,x,y)
# Angular pierced screens framing a diamond of light
for s in range(4):
    for sign in [-1,1]:
        for vert in [-1,1]:
            p=[(sign*x,1.805+vert*z) for x,z in [(.011,.221),(.011,.176),(.171,.012),(.171,.067)]]
            badge(p[::sign*vert],.221,0,s)
    for h in [1.611,1.999]:
        badge([(-.18,h-.011),(.18,h-.011),(.18,h+.011),(-.18,h+.011)],.223,0,s)
block([(2.019,.276,.276),(2.081,.295,.295)],[0],0,1)
# Swept tiled black roof, raised corner eaves
roof=[]
for w,h,l in [(.324,2.066,.058),(.414,2.082,.081),(.416,2.136,.084),(.258,2.21,.029),(.092,2.389,.006)]:
    roof.append([(x*w,y*w,h+(l if x*y else 0)) for x,y in [(-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0)]])
stack(roof,[0,[0,1,0,0],[1,0,1,1],[1,1,0,1]],0,0)
block([(2.365,.116,.116),(2.411,.111,.111),(2.434,.078,.078)],[0,2],0,1)
block([(2.434,.058,.058),(2.473,.058,.058),(2.513,.075,.075),(2.60,.009,.009)],[11,[0,1],[1,2,1,0]],0,1)
mesh=bpy.data.meshes.new('Ashgrave')
mesh.from_pydata(verts,[],polys);mesh.update()
assert not mesh.validate()
obj=bpy.data.objects.new('Ashgrave',mesh);sc.collection.objects.link(obj)
for m in mats:mesh.materials.append(m)
for f,id_ in zip(mesh.polygons,ids): f.material_index=id_
mesh.calc_loop_triangles()
assert all(t.area>1e-7 for t in mesh.loop_triangles)
asset=dict(palette=palette,vertices=[[x,z,-y] for x,y,z in verts],faces=[list(t.vertices)[::-1]+[t.material_index] for t in mesh.loop_triangles])
asset['faces'] += [list(t.vertices)+[6] for t in mesh.loop_triangles if t.polygon_index in tails]
data=json.dumps(asset,separators=(',',':')).encode()
print('Exported',len(verts),'verts',len(asset['faces']),'triangles',len(gzip.compress(data)),'gzip bytes')
(out/'waystone.json').write_bytes(data)
# Proof scene only
sc.render.engine='CYCLES';sc.cycles.samples=12;sc.cycles.use_denoising=True
sc.render.resolution_x=450;sc.render.resolution_y=680;sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Dusk')
sc.world.color=(.33,.37,.53)
bpy.ops.mesh.primitive_plane_add(size=100,location=(0,0,-.001))
bpy.context.object.data.materials.append(mats[2])
def aim(o):
    o.rotation_euler=(Vector((0,0,1.3))-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(2.5,-7,2.99))
sc.camera=bpy.context.object;aim(sc.camera)
sc.camera.data.type='ORTHO';sc.camera.data.ortho_scale=3.07
for pos,power,color in [((-3,-4,6),680,(1,.83,.65)),((2,2,4),520,(.66,.80,1))]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    o=bpy.context.object; aim(o);o.data.energy=power;o.data.size=2.2;o.data.color=color
sc.view_settings.view_transform='Khronos PBR Neutral'
sc.render.filepath=str(out/'proof.png')
bpy.ops.render.render(write_still=True)
