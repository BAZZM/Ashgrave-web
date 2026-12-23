#!/usr/bin/env python3
"""Build the masked heir from the game's existing modular GLBs. Requires NumPy.
Run from any directory. The original swatches, skeleton and six body targets
are the source of truth. No runtime dependency or extra attachment nodes.
"""
import argparse
import json
import struct
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "models"
DT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
DIM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
variants = {}


def publish(path, data, check):
    if check:
        if not path.exists() or path.read_bytes() != data:
            raise SystemExit(f"Out of date: {path.name}")
    else:
        path.write_bytes(data)


def material(name, rgb):
    rgb = np.array(list(bytes.fromhex(rgb))) / 255
    linear = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055)**2.4)
    return dict(name=name, doubleSided=True, pbrMetallicRoughness=dict(
        baseColorFactor=[*linear.tolist(), 1], metallicFactor=0, roughnessFactor=.9))


class Part:
    def __init__(self, name):
        self.name = name
        data = (ROOT / f"mod_{name}.glb").read_bytes()
        length = struct.unpack_from("<I", data, 12)[0]
        self.g = json.loads(data[20:20+length])
        self.data = bytearray(data[28+length:])
        self.mats = self.g['materials']
        self.mesh, = self.g['meshes']
        self.parts = self.mesh['primitives']
        assert len(self.mesh['extras']['targetNames']) == 6

    def array(self, idx):
        a = self.g['accessors'][idx]
        view = self.g['bufferViews'][a['bufferView']]
        assert not view.get("byteStride")
        return np.ndarray((a['count'], DIM[a['type']]), DT[a['componentType']], self.data,
                          view.get("byteOffset", 0) + a.get("byteOffset", 0))

    def deform(self, fn):
        for p in self.parts:
            a = self.g['accessors'][p['attributes']['POSITION']]
            v = self.array(p['attributes']['POSITION'])
            fn(v)
            a.update(min=v.min(0).tolist(), max=v.max(0).tolist())

    def swatch(self, old, new):
        for i, m in enumerate(self.mats):
            if m['name'] == old:
                self.mats[i] = new

    def mat(self, name):
        return next(m for m in self.mats if m["name"] == name)

    def push(self, values, dtype, kind, bounds=False):
        v = np.array(values, dtype=DT[dtype]).reshape(-1, DIM[kind])
        a = dict(componentType=dtype, count=len(v), type=kind)
        if v.any():
            a["bufferView"] = len(self.g["bufferViews"])
            self.g["bufferViews"].append(dict(buffer=0, byteOffset=len(self.data), byteLength=v.nbytes))
            self.data.extend(v.tobytes())
            self.data.extend(bytes(-len(self.data) % 4))
        if bounds:
            a.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        self.g["accessors"].append(a)
        return len(self.g["accessors"]) - 1

    def surface(self, mat, points, normals, indices, joint):
        n = len(points)
        assert n < 65536 and max(indices) < n
        attrs = dict(POSITION=self.push(points,5126,"VEC3",True),
                     NORMAL=self.push(normals,5126,"VEC3"),
                     JOINTS_0=self.push([[joint,0,0,0]]*n,5121,"VEC4"),
                     WEIGHTS_0=self.push([[1,0,0,0]]*n,5126,"VEC4"))
        # The rigid parts follow the head joint. Body morphs must not change eye spacing.
        zero = self.push(np.zeros((n,3)),5126,"VEC3",True)
        self.parts.append(dict(attributes=attrs, material=mat, indices=self.push(indices,5123,"SCALAR"),
                               targets=[dict(POSITION=zero) for _ in range(6)]))

    def save(self, name):
        import tailor_round
        tailor_round.rounded(self)
        variants[self.name] = name
        for node in self.g['nodes']:
            if 'mesh' in node:
                node['name'] = name
        # Repack just the surviving accessors, including sparse blend shapes.
        used, views, data, acc, bv = {}, {}, bytearray(), [], []
        def view(v):
            if v not in views:
                views[v] = len(bv)
                src = self.g["bufferViews"][v]
                start = src.get("byteOffset",0)
                bv.append(dict(src,byteOffset=len(data)))
                data.extend(self.data[start:start+src['byteLength']])
                data.extend(bytes(-len(data)%4))
            return views[v]

        def add(i):
            if i not in used:
                a = self.g["accessors"][i]
                if 'bufferView' in a:
                    a['bufferView'] = view(a['bufferView'])
                if 'sparse' in a:
                    for k in ['indices','values']:
                        v = a['sparse'][k]
                        v['bufferView'] = view(v['bufferView'])
                used[i] = len(acc)
                acc.append(a)
            return used[i]

        assert "animations" not in self.g and "images" not in self.g
        for skin in self.g["skins"]:
            skin["inverseBindMatrices"] = add(skin["inverseBindMatrices"])
        for p in self.parts:
            p['indices'] = add(p['indices'])
            for row in [p['attributes'],*p['targets']]:
                for key in row:
                    row[key] = add(row[key])
        self.g.update(bufferViews=bv, accessors=acc, buffers=[dict(byteLength=len(data))])
        meta = json.dumps(self.g,separators=(',',':')).encode()
        meta += b' ' * (-len(meta)%4)
        result = (struct.pack("<4sIII4s",b"glTF",2,28+len(meta)+len(data),len(meta),b"JSON")
                  + meta + struct.pack("<I4s",len(data),b"BIN\0") + data)
        for p in self.parts:
            a=p['attributes']
            n=acc[a['POSITION']]['count']
            assert all(acc[j]['count']==n for j in a.values())
            assert len(p['targets']) == 6 and all(acc[t['POSITION']]['count']==n for t in p['targets'])
            assert acc[p['indices']]['count'] % 3 == 0
        outputs[ROOT / f'mod_{name}.glb']=result


class Head:
    def __init__(self):
        self.part = Part("head_heir_face_d")
        self.head = next(j for j,i in enumerate(self.part.g["skins"][0]["joints"])
                         if self.part.g["nodes"][i]["name"] == "head")
        self.part.parts[:] = [p for p in self.part.parts if p['material'] in [2,3,4,8]]
        self.faces = {}
        self.part.swatch('eye_iris',material('eye_iris','B9F2FF'))
        self.part.swatch('eye_white', Part('torso_heir_harness').mat('bone_ivory'))
        self.part.swatch('ember_eye', Part('neck_heir_shawl').mat('ember'))
        self.part.mats.append(Part('torso_heir_harness').mat('cloth_navy'))
        self.part.mats.append(Part('cloak_heir_ragged').mat('cloth_storm'))

    def poly(self, mat, coords, lit=False):
        # Coordinates in mm relative to the jaw. Maintain outward winding on both cheeks.
        pts = np.array(coords,dtype=float)/1000 + (0,1.6,0)
        normal = np.cross(pts[1]-pts[0],pts[2]-pts[0])
        mag = np.linalg.norm(normal)
        assert mag > 1e-10
        normal /= mag
        if normal[2] < 0:
            pts = pts[::-1]
            normal *= -1
        if lit:
            normal = (0,0,1)
        v,n,t = self.faces.setdefault(mat,([],[],[]))
        for i in range(1,len(pts)-1):
            t.extend([len(v),len(v)+i,len(v)+i+1])
        v.extend(pts)
        n.extend([normal]*len(pts))

    def eyes(self, s):
        def paint(mat, points, dz):
            # Follow the curve from the bridge to the temples.
            self.poly(mat, [(x*s,y,108-.0053*x*x+dz) for x,y in points], True)
        paint(1, [(5,106),(30,122),(59,128),(74,122),(52,121),(25,111)],0)
        paint(0, [(8,96),(24,105),(49,112),(69,111),(57,99),(41,89),(23,87)],1)
        paint(5, [(13,96),(29,104),(58,107),(50,99),(38,91),(24,89)],3)
        paint(0, [(24,103),(48,106),(47,97),(42,91),(34,89),(27,91)],5)
        paint(7 if s>0 else 6, [(27,103),(45,105),(44,97),(41,92),(34,90),(29,92)],6)
        paint(0, [(32,102),(39,103),(38,96),(36,93),(33,96)],7)
        paint(5, [(38,101),(41,104),(44,101),(41,99)],8)
        paint(0, [(9,97),(27,107),(59,113),(72,116),(60,107),(29,102)],9)
        paint(0, [(46,90),(62,97),(51,90)],1)

    def mask(self,s):
        # Folded indigo cloth with a peaked bridge, a bound top edge and a narrow chin.
        rows=[
         [(0,85,118),(26,78,109),(52,69,101),(76,74,74),(94,92,34),(98,96,-5)],
         [(0,80,122),(26,73,114),(52,64,105),(76,69,77),(95,87,34),(98,90,-5)],
         [(0,60,133),(26,55,119),(52,46,103),(77,52,76),(94,69,34),(98,79,-5)],
         [(0,48,125),(26,39,114),(52,34,101),(76,46,76),(93,65,34),(97,74,-5)],
         [(0,32,125),(26,27,118),(52,22,99),(74,32,78),(92,54,34),(95,56,-5)],
         [(0,21,120),(26,16,113),(52,11,96),(72,28,72),(88,48,32),(94,51,-5)],
         [(0,5,125),(26,1,117),(48,-3,98),(68,15,74),(83,34,39),(92,41,-4)],
         [(0,-28,119),(21,-26,111),(40,-18,99),(59,-3,77),(77,17,40),(89,36,-4)],
         [(0,-44,87),(20,-41,85),(38,-31,77),(52,-19,56),(65,-6,29),(78,22,-6)]]
        def put(mat,points):
            self.poly(mat,[(s*x,y,z) for x,y,z in points])
        for r,(u,v) in enumerate(zip(rows,rows[1:])):
            for j in range(len(u)-1):
                shade=[0,9,0,9,0,9,9,0][r]
                if j>=3 and r in [1,6]:
                    shade=0
                put(shade,[u[j],v[j],v[j+1],u[j+1]])
        # Copper lacing sits below the eye line on the outer seam. The
        # equipment variants reuse this cut and change the thread colour.
        if s == -1:
            self.part.mats.append(material("veil_thread","C08052"))
        thread = len(self.part.mats)-1
        put(thread,[(73,67,88),(78,72,82),(86,66,64),(78,58,81)])
        put(thread,[(73,28,78),(58,4,98),(38,-14,108),(57,-8,99)])
        # Three short diagonal stitch marks follow the cheek seam.
        for i in range(3):
            y=40-i*10
            put(thread,[(55,y,105),(60,y+3,101),(68,y+11,92),(65,y+6,96)])
        put(10,[(0,80,123),(0,58,134),(6,56,131)])
        put(10,[(70,68,88),(77,75,78),(82,68,69),(76,62,80)])

    def build(self):
        for s in [-1,1]:
            self.eyes(s)
            self.mask(s)
        for mat,geometry in self.faces.items():
            self.part.surface(mat,*geometry,self.head)
        self.part.save("head_heir_veil")


def deltas(part, idx):
    a = part.g["accessors"][idx]
    out = part.array(idx).copy() if "bufferView" in a else np.zeros((a["count"],3))
    if "sparse" in a:
        sp = a["sparse"]
        def buf(key,dtype,n):
            field = sp[key]
            view = part.g["bufferViews"][field["bufferView"]]
            return np.ndarray((sp["count"],n),dtype,part.data,
                              view.get("byteOffset",0)+field.get("byteOffset",0))
        out[buf("indices",DT[sp["indices"]["componentType"]],1).ravel()] = buf("values","<f4",3)
    return out


def clip(poly):
    # Intersect in barycentric space with each of the cloth triangle's edges.
    for axis in range(3):
        if not len(poly):
            return []
        output = []
        prev = poly[-1]
        for v in poly:
            a,b = prev[axis], v[axis]
            if (a < 0) != (b < 0):
                output.append(prev + a/(a-b)*(v-prev))
            if b >= 0:
                output.append(v)
            prev = v
        poly = output
    return poly


def embroidery(part, swatch, shapes, *, front=None):
    # Preserve the folds of both moving panels. Skin and morph every new
    # stitch with the interpolated weights of its own underlying triangle.
    pts, norms, joints, weights, triangles, morph, keys = [],[],[],[],[],[],{}
    panels = part.parts[1:3] if front is None else [part.parts[front]]
    for p in panels:
        pos,nor,jnt,wts = [part.array(p["attributes"][k]).astype(float)
                          for k in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0")]
        shifts = np.stack([deltas(part,t["POSITION"]) for t in p["targets"]],axis=1)
        for f in part.array(p["indices"]).reshape(-1,3):
            face = pos[f]
            matrix = np.column_stack([face[:,:2],np.ones(3)])
            panel_det = np.linalg.det(matrix)
            if front is None:
                if panel_det > -1e-7:
                    continue
            elif abs(panel_det) < 1e-7 or face[:,2].mean() < .045:
                continue
            inv = np.linalg.inv(matrix)
            def put(bary):
                point = bary @ face
                key=tuple(np.round(point,6))
                if key not in keys:
                    keys[key]=len(pts)
                    pts.append(point-[0,0,.009] if front is None else point+[0,0,.008])
                    n=bary @ nor[f]
                    if front is not None and n[2] < 0:
                        n = -n
                    norms.append(n/np.linalg.norm(n))
                    morph.append(np.tensordot(bary,shifts[f],axes=1))
                    wt=np.bincount(jnt[f].astype(int).ravel(),(wts[f]*bary[:,None]).ravel(),minlength=4)
                    js=np.argsort(-wt)[:4]
                    joints.append(js)
                    weights.append(wt[js]/wt[js].sum())
                return keys[key]
            for poly in shapes:
                verts=clip(np.column_stack([poly,np.ones(len(poly))]) @ inv)
                for i in range(1,len(verts)-1):
                    corner=np.array([verts[0],verts[i],verts[i+1]])
                    det=np.linalg.det(corner)
                    if abs(det)<.0002:
                        continue
                    ids=[put(v) for v in corner]
                    # Skirt panels from different exports have opposite winding.
                    if front is not None and panel_det < 0:
                        ids.reverse()
                    triangles.extend(ids if det>0 else ids[::-1])
    mat=len(part.mats)
    part.mats.append(swatch)
    attrs=dict(POSITION=part.push(pts,5126,"VEC3",True), NORMAL=part.push(norms,5126,"VEC3"),
               JOINTS_0=part.push(joints,5121,"VEC4"), WEIGHTS_0=part.push(weights,5126,"VEC4"))
    targets=[dict(POSITION=part.push(m,5126,"VEC3",True)) for m in np.swapaxes(morph,0,1)]
    part.parts.append(dict(attributes=attrs,material=mat,indices=part.push(triangles,5123,"SCALAR"),targets=targets))


def mend(part, top=1.45, hem=.24, wide=(.15, .33), cols=12, rows=14):
    """Weave the torn cloak whole: one sheet with soft folds and an even hem, on the old one's bones and body shapes.

    Primitives stay as embroidery() expects them: the lining, the cloth, and every other fold in the second cloth."""
    pos, jnt, wts = [np.concatenate([part.array(p["attributes"][k]).astype(float) for p in part.parts])
                     for k in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
    shifts = np.concatenate([np.stack([deltas(part, t["POSITION"]) for t in p["targets"]], axis=1) for p in part.parts])
    names = [part.mats[p["material"]]["name"] for p in part.parts]
    order = [part.parts[names.index(n)]["material"] for n in ("shadow", "cloth_storm", "cloth_storm_b")]
    point, bones, weight, morph = [], [], [], []
    for r in range(rows+1):
        k = r/rows
        y = top+(hem-top)*k
        for c in range(cols+1):
            u = c/cols*2-1
            x = u*(wide[0]+(wide[1]-wide[0])*k**.8)
            near = np.argsort((pos[:, 0]-x)**2+(pos[:, 1]-y)**2)[:8]
            d = 1/((pos[near, 0]-x)**2+(pos[near, 1]-y)**2+4e-4)
            d /= d.sum()
            fold = .016*k*(1 if c % 2 else -1)
            point.append((x, y, d @ pos[near, 2]+fold))
            total = np.bincount(jnt[near].astype(int).ravel(), (wts[near]*d[:, None]).ravel(), minlength=4)
            best = np.argsort(-total)[:4]
            bones.append(best)
            weight.append(total[best]/total[best].sum())
            morph.append(np.tensordot(d, shifts[near], axes=1))
    point, morph = np.array(point), np.array(morph)
    grid = np.arange(len(point)).reshape(rows+1, cols+1)
    normal = np.zeros_like(point)
    quads = [[], []]
    for r in range(rows):
        for c in range(cols):
            a, b, e, d = grid[r, c], grid[r, c+1], grid[r+1, c+1], grid[r+1, c]
            for t in ((a, b, e), (a, e, d)):
                n = np.cross(point[t[1]]-point[t[0]], point[t[2]]-point[t[0]])
                assert n[2] < 0  # facing away from the back
                normal[list(t)] += n
                quads[c//2 % 2].extend(t)
    normal /= np.linalg.norm(normal, axis=1)[:, None]
    part.parts.clear()
    inside = [i for t in np.array(quads[0]+quads[1]).reshape(-1, 3) for i in t[::-1]]
    for mat, index, side in zip(order, (inside, quads[0], quads[1]), (-1, 1, 1)):
        part.parts.append(dict(
            attributes=dict(POSITION=part.push(point-normal*(.006 if side < 0 else 0), 5126, "VEC3", True),
                            NORMAL=part.push(normal*side, 5126, "VEC3"),
                            JOINTS_0=part.push(bones, 5121, "VEC4"), WEIGHTS_0=part.push(weight, 5126, "VEC4")),
            material=mat, indices=part.push(index, 5123, "SCALAR"),
            targets=[dict(POSITION=part.push(m, 5126, "VEC3", True)) for m in np.swapaxes(morph, 0, 1)]))


def cloak():
    cape = Part("cloak_heir_ragged")
    mend(cape)
    def fit(v):
        x,y,z=v.T
        waist=np.clip(1-abs(y-1.0)/.45,0,1)
        z-=waist*.063
        # A wider, windswept trailing edge below the belt.
        tail=np.clip((.85-y)/.63,0,1)
        x-=tail**2*.074
        z-=tail**2*.048
    cape.deform(fit)
    cape.swatch('cloth_storm_b',Part('torso_heir_harness').mat('cloth_navy'))
    # Broken sun with a long point below the two spires, divided at the back seam.
    stitches=[]
    for side in (-1,1):
        for i in range(8):
            lo,hi=np.deg2rad([-66+i*18,-48+i*18])
            stitches.append([(side*r*np.cos(a),1.014+r*np.sin(a))
                             for a,r in [(lo,.184),(hi,.184),(hi,.151),(lo,.151)]])
        stitches.append([(side*x,y) for x,y in [(.026,1.20),(.056,1.09),(.056,.93),(.022,.765)]])
        stitches.append([(side*x,y) for x,y in [(.077,1.08),(.104,1.035),(.097,.94),(.077,.91)]])
    embroidery(cape,Part('torso_heir_harness').mat('bone_ivory'),stitches)
    cape.save("cloak_heir_spire")


class Watcher(Head):
    """A separate open helm for the Watcher. The closed sallet remains available."""
    def __init__(self):
        self.part = Part('head_plate_sallet')
        self.head = next(j for j,i in enumerate(self.part.g["skins"][0]["joints"])
                         if self.part.g["nodes"][i]["name"] == "head")
        self.faces = {}
        self.part.parts[:] = self.part.parts[:1]
        self.part.mats.extend([Part('shoulder_l_heir_bone').mat('steel_dark'),
                               Part('torso_heir_harness').mat('bone_ivory'),
                               Part('neck_heir_shawl').mat('ember')])

    def build(self):
        p=self.part.parts[0]
        points=self.part.array(p["attributes"]["POSITION"]).copy()
        triangles=self.part.array(p["indices"]).reshape(-1,3).copy()
        centres=points[triangles].mean(1)
        # Leave the cheeks on either side and cut through the plate itself.
        hole=(centres[:,2]>.065)&(centres[:,1]<1.7159)
        p["indices"]=self.part.push(triangles[~hole],5123,"SCALAR")
        def open_brow(v):
            x,y,z=v.T
            y+=np.clip((z-.025)/.05,0,1)*np.clip(1-abs(y-1.716)/.04,0,1)*.014
        self.part.deform(open_brow)
        # Three raised ridges, two swept temple fins and a bound lower lip.
        for s in [-1,1]:
            def panel(mat,xyz):
                self.poly(mat, [(s*x,y,z) for x,y,z in xyz])
            rows=[
                    [(0,129,133),(50,130,119),(86,129,84),(105,122,39)],
                    [(0,139,132),(50,140,118),(87,139,84),(106,132,38)],
                    [(0,147,124),(47,149,111),(84,151,78),(105,144,37)]]
            for mat,previous,row in zip([1,2],rows,rows[1:]):
                for a,b,c,d in zip(previous,previous[1:],row,row[1:]):
                    panel(mat,[a,b,d,c])
            panel(2,[(0,129,135),(23,157,126),(0,189,95)])
            panel(3,[(0,135,139),(11,160,132),(0,210,91)])
            panel(4,[(0,146,141),(5,157,137),(0,176,121)])
            # Each high point sweeps back outside the rim with a dark return plane.
            panel(2,[(76,132,101),(92,141,86),(109,149,-49),(113,148,10)])
            panel(3,[(76,132,101),(95,153,81),(109,149,-49)])
            panel(1,[(76,132,101),(112,128,20),(113,148,10)])
            panel(2,[(85,129,86),(108,128,34),(109,35,26),(85,54,85)])
            panel(3,[(85,121,88),(90,104,79),(85,61,88)])
        for mat,geometry in self.faces.items():
            self.part.surface(mat,*geometry,self.head)
        self.part.swatch("steel",material("steel","373D42"))
        self.part.swatch("bone_ivory",material("bone_ivory","88745C"))
        self.part.save('head_plate_watcher')


outputs = {}


def build(check=False):
    Head().build()
    Watcher().build()
    cloak()
    def fringe(v):
        x,y,z = v.T
        front=np.clip((z-.055)/.05,0,1)*np.clip((1.78-y)/.055,0,1)
        lift=front*np.clip((.10-abs(x))/.062,0,1)
        y+=.019*lift
        x-=.015*lift
    hair = Part("hair_heir_wild")
    hair.deform(fringe)
    hair.save("hair_heir_swept")
    scarf = Part("neck_heir_shawl")
    def tuck(v):
        x,y,z=v.T
        x-=np.clip((x-.135)/.14,0,1)*.071
    scarf.deform(tuck)
    scarf.swatch('cloth_storm',material('cloth_oxblood','632D32'))
    scarf.save("neck_heir_oxblood")

    manifest = ROOT / "mod_manifest.json"
    m=json.loads(manifest.read_text())
    by_id = {p["file"][:-4]: p for p in m["pieces"]}
    wear = ROOT / "mod_wear.json"
    table = json.loads(wear.read_text())
    table["items"]["watchers_helm"]["head"] = ["head_plate_watcher"]
    for src,dst in variants.items():
        if dst not in by_id:
            m["pieces"].append(dict(by_id[src],file=dst+'.glb'))
        for slot,pieces in table["default"].items():
            table["default"][slot]=[dst if p==src else p for p in pieces]
    for path,obj,indent in [(wear,table,1),(manifest,m,None)]:
        if json.loads(path.read_bytes()) != obj:
            outputs[path]=(json.dumps(obj,ensure_ascii=False,indent=indent,separators=None if indent else (',',':'))+'\n').encode()
    for path,data in outputs.items():
        publish(path,data,check)
    print(f"{len(variants)} modular pieces {'verified' if check else 'built'}")


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='Verify existing files without writing')
    build(parser.parse_args().check)
