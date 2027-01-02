#!/usr/bin/env python3
"""The heir's six ranks, cut again for Playtest 09: from the Ashen Blade to the Hollow Assassin.

    python3 tools/hollow.py            # needs `pip install bpy`; run after tools/nightfall.py
    python3 tools/hollow.py --check    # writes nothing, exits 1 when a piece is not what this file makes
    node tools/low_figures.mjs         # then the phones' lighter copies

Every rank has its own coat, cape, shoulders and hood (heir_lineage.gd says who wears which), so that the outline alone
tells them apart from behind, which is how the land and the duel show the hero. Cloth here is woven as sheets that bend
with the legs, the arms and the cloak's own swinging bones; plates are cut in Blender, with a real thickness and a bevel.
Coordinates are millimetres on the common rest body: arms straight out, y up, z to the front, x to the figure's left."""
import json
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from tailor_modular import ROOT, Part, deltas, embroidery, material, outputs, publish
from tailor_cast import Cut

INK = dict(jade="24443C", mint="5F8476", keepred="4A1F26", verd="3F6B62", grave="7F8086", graved="55575F", oak="4B3628", sack="6B5A41", brick="6E3428", coin="A58644", umber="3A2A24", soot="23262E", ash="363A44", char="191B22", rust="6E2F2A", ember="A8442C", dust="4A4543",
           olive="31392F", moss="424C38", hide="5A3A29", strap="7C5236", tan="98714A",
           reed="1F4744", teal="2F6A66", night="16202C", bone="CDBF9B", old="A3946F",
           steel="4C5563", plate="6C7787", edge="A9B4C0", cord="8C2A2C",
           wine="5C1C2C", plum="341B2C", blood="7E2335", gold="9A7836", brass="B8924A",
           straw="C2A063", ochre="C98F35", lacquer="C23A2C", bright="9FB0C2", sea="2FA39A",
           raven="22212C", crow="343240", shroud="121219", pale="BDB49A")
SIDES = (-1, 1)


def ease(a, b, v):
    t = np.clip((np.asarray(v, float)-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


class Pattern:
    """How the cloth of an existing piece hangs: the bones and body shapes of the points nearest to a new one."""
    def __init__(self, name):
        p = Part(name)
        self.names = [p.g["nodes"][i]["name"] for i in p.g["skins"][0]["joints"]]
        pos, jnt, wts, sh = [], [], [], []
        for a in p.parts:
            pos.append(p.array(a["attributes"]["POSITION"]).astype(float))
            jnt.append(p.array(a["attributes"]["JOINTS_0"]).astype(int))
            wts.append(p.array(a["attributes"]["WEIGHTS_0"]).astype(float))
            sh.append(np.stack([deltas(p, t["POSITION"]) for t in a["targets"]], 1))
        self.pos, self.jnt, self.wts, self.shift = map(np.concatenate, (pos, jnt, wts, sh))

    def near(self, v, axes=(0, 1, 2), n=8):
        d = ((self.pos[:, None, axes]-v[None][:, :, axes])**2).sum(-1).T
        idx = np.argpartition(d, n, 1)[:, :n]
        w = 1/(np.take_along_axis(d, idx, 1)+4e-4)
        return idx, w/w.sum(1, keepdims=True)

    def shape(self, v, axes=(0, 1, 2)):
        idx, w = self.near(v, axes)
        return np.einsum("ij,ijkl->ikl", w, self.shift[idx])

    def bones(self, v, axes=(0, 1, 2)):
        idx, w = self.near(v, axes)
        out = np.zeros((len(v), len(self.names)))
        for k in range(idx.shape[1]):
            for q in range(4):
                np.add.at(out, (np.arange(len(v)), self.jnt[idx[:, k], q]), w[:, k]*self.wts[idx[:, k], q])
        return out

    def depth(self, v):
        idx, w = self.near(v, (0, 1))
        return (w*self.pos[idx, 2]).sum(1)


CLOAK, SKIRT, SHAWL, SLEEVE = (Pattern(n) for n in ("cloak_heir_ragged", "skirt_pilgrim", "neck_pilgrim", "arms_heir_wraps"))


class Garment:
    def __init__(self, source):
        self.p = Part(source)
        self.p.parts.clear()
        self.p.mats.clear()
        self.names = [self.p.g["nodes"][i]["name"] for i in self.p.g["skins"][0]["joints"]]
        self.lots = {}

    def rig(self, **rows):
        """Weights by bone name ('upperleg_l' for upperleg.l), each a number for every point."""
        n = max(np.size(v) for v in rows.values())
        out = np.zeros((n, len(self.names)))
        for k, v in rows.items():
            out[:, self.names.index(k[:-2]+"."+k[-1] if k[-2:] in ("_l", "_r") and not k.startswith("cloth") else k)] += v
        return out

    def add(self, ink, v, nor, tri, bones, shift=None):
        if len(tri):
            self.lots.setdefault(ink, []).append((np.asarray(v, float), np.asarray(nor, float), np.asarray(tri, int), bones,
                                                  np.zeros((len(v), 6, 3)) if shift is None else shift))

    def sheet(self, grid, ink, bones, shift, lining=None, out=None, thick=5):
        """A cloth of rows and columns. ink(r, c) colours a cell (None leaves it out); `lining` is the colour within."""
        g = np.asarray(grid, float)/1000
        rows, cols = g.shape[:2]
        v = g.reshape(-1, 3)
        at = np.arange(len(v)).reshape(rows, cols)
        nor = np.zeros_like(v)
        cells = {}
        for r in range(rows-1):
            for c in range(cols-1):
                shade = ink(r, c) if callable(ink) else ink
                q = (at[r, c], at[r, c+1], at[r+1, c+1], at[r+1, c])
                for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                    n = np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[0]])
                    if np.linalg.norm(n) < 1e-9:
                        continue
                    nor[list(t)] += n
                    if shade:
                        cells.setdefault(shade, []).append(t)
        nor /= np.maximum(np.linalg.norm(nor, axis=1), 1e-9)[:, None]
        flip = float(np.sum(nor*(v-out if out is not None and np.ndim(out) == 2 else v-np.asarray(out if out is not None else (0, 1.0, 0))))) < 0
        if flip:
            nor = -nor
        b, s = bones, shift
        for shade, tris in cells.items():
            tris = np.array(tris)
            self.add(shade, v, nor, tris[:, ::-1] if flip else tris, b, s)
        if lining:
            tris = np.array([t for ts in cells.values() for t in ts])
            self.add(lining, v-nor*thick/1000, -nor, tris if flip else tris[:, ::-1], b, s)

    def solid(self, ink, outline, bones, thick=9, bevel=3, rim=None, bow=0, shift=None, whole=False):
        """A plate cut in Blender from its outline: its own thickness, a bevelled edge (`rim` colours it), bowed outward."""
        o = np.asarray(outline, float)
        mid = o.mean(0)
        ax = np.linalg.svd(o-mid)[2]
        n = ax[2]
        if n @ (mid-np.array([0, 1330 if mid[1] < 1600 else 1740, -20])) < 0:
            n = -n
        bm = bmesh.new()
        ring = [bm.verts.new(q) for q in o]
        inner = [bm.verts.new(q+(mid-q)*.34+n*bow*.72) for q in o]
        top = bm.verts.new(mid+n*bow)
        k = len(o)
        for i in range(k):
            bm.faces.new((ring[i-1], ring[i], inner[i], inner[i-1]))
            bm.faces.new((inner[i-1], inner[i], top))
        me = bpy.data.meshes.new("plate")
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new("plate", me)
        bpy.context.scene.collection.objects.link(ob)
        ob.modifiers.new("s", "SOLIDIFY").thickness = thick
        ob.modifiers["s"].offset = 0
        if bevel:
            m = ob.modifiers.new("b", "BEVEL")
            m.width, m.segments, m.limit_method, m.angle_limit = bevel, 1, "ANGLE", math.radians(50)
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        ev.calc_loop_triangles()
        co = np.array([q.co[:] for q in ev.vertices])
        normals = np.array([q.normal[:] for q in ev.vertices])
        fac = np.array([q.normal[:] for q in ev.polygons])
        groups = {}
        for t in ev.loop_triangles:
            if not whole and fac[t.polygon_index] @ n < -.6:
                continue  # the side that lies on the body
            side = abs(fac[t.polygon_index] @ n) < .6
            groups.setdefault(rim if side and rim else ink, []).append((tuple(t.vertices), fac[t.polygon_index]))
        # Blender's solid may be inside out when the outline runs the other way about.
        vol = sum(np.dot(co[t.vertices[0]], np.cross(co[t.vertices[1]], co[t.vertices[2]])) for t in ev.loop_triangles)
        for shade, ts in groups.items():
            v, nn, tri = [], [], []
            for (a, b, c), f in ts:
                tri.append((len(v), len(v)+1, len(v)+2) if vol > 0 else (len(v), len(v)+2, len(v)+1))
                v += [co[a], co[b], co[c]]
                nn += [f if vol > 0 else -f]*3
            w = bones(np.array(v)) if callable(bones) else np.repeat(bones[:1], len(v), 0)
            self.add(shade, np.array(v)/1000, nn, tri, w, None if shift is None else np.repeat(shift[None], len(v), 0))
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)

    def build(self, name, mats=None, crest=None):
        p = self.p
        for ink, lots in self.lots.items():
            base = np.cumsum([0]+[len(q[0]) for q in lots])
            v, nor, tri, w, sh = (np.concatenate([q[i]+(b if i == 2 else 0) for q, b in zip(lots, base)]) for i in range(5))
            used, back = np.unique(tri.ravel(), return_inverse=True)
            v, nor, w, sh, tri = v[used], nor[used], w[used], sh[used], back.ravel()
            # Corners of one flat side that lie on each other are one point.
            _, first, back = np.unique(np.column_stack([v*1e4, nor*50]).round(), axis=0, return_index=True, return_inverse=True)
            v, nor, w, sh, tri = v[first], nor[first], w[first], sh[first], back.ravel()[tri]
            best = np.argsort(-w, 1)[:, :4]
            ww = np.take_along_axis(w, best, 1)
            ww[ww < .01] = 0
            ww /= ww.sum(1, keepdims=True)
            best[ww == 0] = 0
            p.mats.append(material((mats or {}).get(ink, "hollow_"+ink), INK[ink]))
            p.parts.append(dict(
                attributes=dict(POSITION=p.push(v, 5126, "VEC3", True), NORMAL=p.push(nor, 5126, "VEC3"),
                                JOINTS_0=p.push(best, 5121, "VEC4"), WEIGHTS_0=p.push(ww, 5126, "VEC4")),
                material=len(p.mats)-1, indices=p.push(tri, 5123, "SCALAR"), extras={"round": 1},
                targets=[dict(POSITION=p.push(m, 5126, "VEC3", True)) for m in np.swapaxes(sh, 0, 1)]))
        if crest:
            ink, shapes = crest
            embroidery(p, material("house_thread", INK[ink]), shapes)
        p.save(name)


def teeth(seed, count, deep, spread=.6):
    """A torn hem over u from 0 to 1: long and short points, never even. Gives millimetres up from the longest."""
    rnd = random.Random(seed)
    at = [0]+sorted((i+rnd.uniform(-.28, .28))/count for i in range(1, count))+[1]
    low = [rnd.uniform(0, spread)*deep for _ in at]
    def f(u):
        i = max(j for j in range(len(at)-1) if at[j] <= u+1e-9)
        t = (u-at[i])/(at[i+1]-at[i])
        return (low[i]*(1-t)+low[i+1]*t)+deep*(1-abs(2*((t+.0) % 1)-1))*(.55+.45*low[i]/max(deep, 1))
    return f, at


# --- coats: from the belt down, a panel to each side of each leg ------------------------------------------------------

def coat(g, a0, a1, hem, cols=8, rows=8, ink="soot", lining=None, flare=1.0, top=1012, grow=0, fold=5, trim=None, lift=0, hemmed=20):
    """One panel of a coat between two angles (degrees from the front, + to the left). hem(u): where it ends."""
    grid = np.zeros((rows+1, cols+1, 3))
    us, ks = np.linspace(0, 1, cols+1), np.linspace(0, 1, rows+1)
    if trim:  # the bordered cells are narrow: a braid, not a stripe
        us[[1, -2]] = 13/(3.1*abs(a1-a0)), 1-13/(3.1*abs(a1-a0))
        ks[-2] = 1-hemmed/(top-hem(.5))
    for c in range(cols+1):
        u = us[c]
        a = math.radians(a0+(a1-a0)*u)
        end = hem(u)
        for r in range(rows+1):
            k = ks[r]
            y = top+(end-top)*k
            fall = (top-y)/600
            w = 180+grow+82*flare*fall**.8+fold*fall*1.4*math.sin(c*math.pi/2+a0)
            d = 158+grow+74*flare*fall**.8+fold*fall*1.4*math.sin(c*math.pi/2+a0)
            grid[r, c] = (w*math.sin(a), y+lift*u, d*math.cos(a)-8)
    v = grid.reshape(-1, 3)
    x, y = v[:, 0], v[:, 1]
    left = ease(-70, 70, x)
    thigh = .66*(1-ease(700, 1000, y))
    shin = .5*(1-ease(330, 640, y))
    thigh = thigh*(1-shin)
    hips = 1-thigh-shin*.8
    bones = g.rig(hips=hips, upperleg_l=thigh*left, upperleg_r=thigh*(1-left), lowerleg_l=shin*.8*left, lowerleg_r=shin*.8*(1-left))
    q = v/1000
    q[:, 1] = np.maximum(q[:, 1], .60)
    g.sheet(grid, ink if not trim else (lambda r, c: trim(r, c, rows, cols) or ink), bones, SKIRT.shape(q), lining, out=(0, .8, 0))


def belt(g, ink, y, h, off, shine=None):
    """A broad sash round the hips."""
    grid = np.array([[((183+off)*math.sin(a), y+dy, (161+off)*math.cos(a)-6) for a in np.linspace(-math.pi, math.pi, 21)]
                     for dy in (0, h*.5, h)])
    grid[1, :, [0, 2]] *= 1.03
    v = grid.reshape(-1, 3)
    g.sheet(grid, ink, g.rig(hips=np.ones(len(v))), SKIRT.shape(v/1000), out=(0, 1.0, 0))


def tail(g, ink, spine, lining=None, legs=True):
    """A hanging end of cloth: [x, y, z, half width] from the knot down."""
    grid = np.array([[(x-w, y, z), (x, y, z+(9 if z > 0 else -9)), (x+w, y, z)] for x, y, z, w in spine])
    v = grid.reshape(-1, 3)
    left = ease(-70, 70, v[:, 0])
    k = .6*(1-ease(700, 1000, v[:, 1]))
    g.sheet(grid, ink, g.rig(hips=1-k, upperleg_l=k*left, upperleg_r=k*(1-left)), SKIRT.shape(v/1000), lining or ink, out=(0, .9, 0), thick=4)


def plate_row(g, ink, rim, angles, y0, y1, w, grow=16, count=3, taper=.86, lace=None):
    """Hanging lames (a tasset): `count` overlapping plates one below the other at each angle."""
    for a in angles:
        s = math.radians(a)
        left = float(ease(-70, 70, 250*math.sin(s)))
        step = (y0-y1)/count
        for i in range(count):
            hi, lo = y0-i*step, y0-(i+1)*step-14
            out = grow+i*13
            wide = w*(1+(.12*i))
            def at(dx, y, o=0):
                fall = max(0, (1000-y)/600)
                rx, rz = 182+out+o+66*fall, 160+out+o+60*fall
                return np.array([rx*math.sin(s)+dx*math.cos(s), y, rz*math.cos(s)-8-dx*math.sin(s)])
            t = .16*(i+1)
            b = g.rig(hips=1-t, upperleg_l=t*left, upperleg_r=t*(1-left))
            sh = SKIRT.shape(at(0, (hi+lo)/2)[None]/1000)[0]
            tip = lo-(26 if i == count-1 else 0)
            g.solid(ink, [at(-wide*taper, hi), at(wide*taper, hi), at(wide, lo+16), at(wide*.5, tip+6), at(0, tip), at(-wide*.5, tip+6), at(-wide, lo+16)],
                    b, thick=8, bevel=2.5, rim=rim, bow=7, shift=sh)
            if lace and i:
                for dx in (-wide*.45, wide*.45):
                    g.solid(lace, [at(dx-5, hi+16, 7), at(dx+5, hi+16, 7), at(dx+5, hi-14, 7), at(dx-5, hi-14, 7)], b, thick=5, bevel=0, shift=sh)


# --- capes ------------------------------------------------------------------------------------------------------------

def cape(name, strips, inks, top=1452, wide=(150, 330), sweep=70, crest=None, bow=40, rows=13, extra=None, fold=15, cloak_mats=True):
    """The back's cloth. strips: (u from, u to, hem(u01), columns), u from -1 (the figure's right) to 1; a gap between two is
    a tear up to where they part."""
    g = Garment("cloak_heir_ragged")
    lots = {inks[1]: [], inks[2]: []}
    allv, alln, alls, allb = [], [], [], []
    inside = []
    base = 0
    for u0, u1, hem, cols, part in strips:
        grid = np.zeros((rows+1, cols+1, 3))
        for c in range(cols+1):
            u = c/cols
            end = hem(u)
            for r in range(rows+1):
                k = r/rows
                y = top+(end-top)*k
                full = (top-y)/(top-220)
                close = ease(part+130, part-120, y) if part < top else 1.0
                mid = (u0+u1)/2
                uu = u0+(u1-u0)*u
                uu = mid+(uu-mid)*(1-.13*close)
                x = uu*(wide[0]+(wide[1]-wide[0])*full**.8)+sweep*full**2*-1
                grid[r, c] = (x, y, 0)
        v = grid.reshape(-1, 3)/1000
        z = CLOAK.depth(np.column_stack([v[:, 0]*.92, np.maximum(v[:, 1], .24), v[:, 0]*0]))
        full = (top/1000-v[:, 1])/(top/1000-.22)
        col = np.tile(np.arange(cols+1), rows+1)
        z = z-.066*np.clip(1-abs(v[:, 1]-1.0)/.45, 0, 1)-bow/1000*full**1.3+fold/1000*full*np.sin(col*math.pi/2+u0*3)*1.3
        v[:, 2] = z
        q = np.column_stack([v[:, 0]*.92, np.maximum(v[:, 1], .24), z])
        at = np.arange(len(v)).reshape(rows+1, cols+1)
        n = np.zeros_like(v)
        quads = {inks[1]: [], inks[2]: []}
        for r in range(rows):
            for c in range(cols):
                a, b, e, d = at[r, c], at[r, c+1], at[r+1, c+1], at[r+1, c]
                shade = inks[1+(c//2 % 2)]
                for t in ((a, b, e), (a, e, d)):
                    m = np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[0]])
                    n[list(t)] += m
                    quads[shade].append([i+base for i in t])
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        for k in lots:
            lots[k] += quads[k]
        allv.append(v); alln.append(n); alls.append(CLOAK.shape(q, (0, 1))); allb.append(CLOAK.bones(q, (0, 1)))
        base += len(v)
    v, n, s, b = map(np.concatenate, (allv, alln, alls, allb))
    # The order embroidery() looks for: the lining, then the two cloths.
    g.add(inks[0], v-n*.006, -n, np.array(lots[inks[1]]+lots[inks[2]])[:, ::-1], b, s)
    g.add(inks[1], v, n, lots[inks[1]], b, s)
    g.add(inks[2], v, n, lots[inks[2]], b, s)
    if extra:
        extra(g)
    g.build(name, {inks[0]: "shadow", inks[1]: "cloth_storm", inks[2]: "cloth_storm_b"} if cloak_mats else None, crest)


# --- shoulders --------------------------------------------------------------------------------------------------------

def draped(g):
    """The bones of cloth or feathers lying over the shoulders: the chest near the neck, the arm further out."""
    def f(v):
        x = v[:, 0]
        arm = .42*ease(130, 300, abs(x))
        return g.rig(chest=1-arm, upperarm_l=arm*(x > 0), upperarm_r=arm*(x < 0))
    return f


def hung(g, ink, spine, lining=None):
    """A strip down the back that swings with the cloak's own bones: [x, y, z, half width], z behind the cape there."""
    grid = np.array([[(x-w, y, z), (x, y, z-9), (x+w, y, z)] for x, y, z, w in spine])
    v = grid.reshape(-1, 3)
    q = np.column_stack([v[:, 0]*.9, np.maximum(v[:, 1], 240), v[:, 2]])/1000
    b = CLOAK.bones(q, (0, 1))
    up = ease(1380, 1470, v[:, 1])[:, None]
    b = b*(1-up)+g.rig(chest=np.ones(len(v)))*up
    g.sheet(grid, ink, b, CLOAK.shape(q, (0, 1)), lining or ink, out=(0, 1.1, 0), thick=5)


def behind(x, y, off=26):
    """How far back a thing hung over the cape lies, mm."""
    z = CLOAK.depth(np.array([[x*.92/1000, max(y, 240)/1000, 0]]))[0]*1000
    return z-66*max(0, 1-abs(y-1000)/450)-40*((1452-y)/1232 if y < 1452 else 0)**1.3-off


def sewn(g, x, y):
    """The bones of a thing sewn to the cape there: it goes where the cloth goes, and does not stand off a bent back."""
    q = np.array([[x*.9, max(y, 240), 0]])/1000
    up = float(ease(1400, 1490, y))
    return CLOAK.bones(q, (0, 1))*(1-up)+g.rig(chest=np.ones(1))*up


def collar(g, ink, trim, rows, front=38, back=None):
    """A standing collar open at the throat: [y, half width, depth] rows from the shoulders up, `front` degrees left open."""
    a = np.linspace(math.radians(front), math.radians(360-front), 17)
    grid = np.array([[(w*math.sin(t), y+(rise*(.5-.5*math.cos(t)) if rise else 0), z+d*math.cos(t)) for t in a] for y, w, d, z, rise in rows])
    v = grid.reshape(-1, 3)
    b = g.rig(chest=np.ones(len(v)))
    n = len(rows)
    g.sheet(grid, (lambda r, c: trim if r == n-2 else ink) if trim else ink, b, SHAWL.shape(np.column_stack([v[:, 0], np.minimum(v[:, 1], 1500), v[:, 2]])/1000), back or ink, out=(0, 1.5, -.02), thick=7)


def feathers(g, inks, row, seed, length, width, front=128, back=-212, sides=SIDES, reach=(118, 300), lift=0, rim=None, droop=.34):
    """One row of long quills (or torn strips) from the breast over the shoulder to the back, lying outward and down."""
    rnd = random.Random(seed)
    for s in sides:
        n = row
        for i in range(n):
            t = i/(n-1)
            a = math.radians(12+156*t)  # 0 the front, 180 the back
            rx = reach[0]+(reach[1]-reach[0])*math.sin(a)**1.2
            zc = (front+back)/2
            rz = (front-back)/2
            x, z = rx*math.sin(a)**.8+34, zc+rz*math.cos(a)
            y = 1522+lift-34*math.sin(a)-14*abs(math.cos(a))
            L = length*rnd.uniform(.78, 1.16)*(1+.25*math.sin(a))
            w = width*rnd.uniform(.85, 1.15)
            dx, dz = math.sin(a), math.cos(a)*.62
            drop = droop+.75*abs(math.cos(a))
            d = np.array([dx, -drop, dz])
            d /= np.linalg.norm(d)
            side = np.array([math.cos(a), 0, -math.sin(a)])
            root = np.array([x, y, z])
            up = np.cross(side, d)
            up *= 1 if up[1] > 0 else -1
            pts = [root-side*w*.55, root+side*w*.55, root+d*L*.55+side*w, root+d*L*.55+up*8, root+d*L*.55-side*w, root+d*L]
            pts = [np.array([s*p[0], p[1], p[2]]) for p in pts]
            v = np.array(pts)
            b = np.repeat(draped(g)(np.array([[s*(x+L*.3*dx), y, z]])), 6, 0)
            sh = np.repeat(SLEEVE.shape(np.array([[s*min(x, 330), min(y, 1500), z]])/1000), 6, 0)
            ink = inks[(i+(s > 0)) % len(inks)]
            up2 = np.array([s*up[0], up[1], up[2]])
            tri = [(0, 1, 3), (1, 2, 3), (4, 0, 3), (2, 5, 3), (5, 4, 3)]
            nrm = np.repeat(up2[None], 6, 0)
            nrm[[2]] += np.array([s*side[0], 0, side[2]])*.5
            nrm[[4]] -= np.array([s*side[0], 0, side[2]])*.5
            nrm /= np.linalg.norm(nrm, axis=1)[:, None]
            good = [t if np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[0]]) @ up2 > 0 else t[::-1] for t in tri]
            g.add(ink, v/1000, nrm, good, b, sh)
            g.add(inks[-1], (v-up2*7)/1000, -nrm, [t[::-1] for t in good], b, sh)
            if rim and i % 2 == 0:
                q = np.array([v[5]-(v[5]-v[4])*.42, v[5], v[5]-(v[5]-v[2])*.42])+up2*2.5
                t = (0, 1, 2) if np.cross(q[1]-q[0], q[2]-q[0]) @ up2 > 0 else (0, 2, 1)
                g.add(rim, q/1000, np.repeat(up2[None], 3, 0), [t], b[:3], sh[:3])


def banner(g, s, deg, L, w):
    """The torn crest on a stiff flap of the old coat, over the quills of the sword shoulder: a duel's camera looks at that
    shoulder from behind, and the back below it is under the sword and the buttons. Lies as the quills there do."""
    a = math.radians(deg)
    root = np.array([(96+120*math.sin(a))*math.sin(a)**.8+20, 1566-34*math.sin(a), -42+170*math.cos(a)])
    d = np.array([math.sin(a), -.62, math.cos(a)*.8])
    d /= np.linalg.norm(d)
    side = np.array([math.cos(a), 0, -math.sin(a)])
    up = np.cross(side, d)
    up *= 1 if up[1] > 0 else -1
    b = draped(g)(np.array([[s*(root[0]+L*.3*d[0]), root[1], root[2]]]))
    sh = SLEEVE.shape(np.array([[s*min(root[0], 330), 1500, root[2]]])/1000)
    def at(u, v, o=0):  # mm along the flap, across it, above it
        q = root+d*u+side*v+up*(16+o-.0011*v*v)
        return (s*q[0], q[1], q[2])
    def cloth(ink, rows, lining=None):
        grid = np.array(rows)
        n = grid.shape[0]*grid.shape[1]
        out = (root-up*400)*[s, 1, 1]/1000
        g.sheet(grid, ink, np.repeat(b, n, 0), np.repeat(sh, n, 0), lining or ink, out=out, thick=6)
    hem = [L*.86, L*1.02, L*.9, L*1.08, L*.84, L*.97, L*.8]
    vs = np.linspace(-1, 1, 7)
    cloth("char", [[at(k*h, v*w*(.72+.28*k)) for h, v in zip(hem, vs)] for k in (0, .35, .7, 1)], "crow")
    cloth("pale", [[at(h-o, v*w*(1-.02*(o > 0)), 3) for h, v in zip(hem, vs)] for o in (9, 0)])
    for half, drop, gone in ((-1, 0, None), (1, 20, 2)):
        c = L*.47+drop
        for i in range(4):
            if i == gone:
                continue
            arc = np.radians(np.linspace(-76+i*40, -44+i*40, 3))
            cloth("bone", [[at(c-r*math.sin(t), half*(r*math.cos(t)+5), 5) for t in arc] for r in (78, 59)])
        cloth("bone", [[at(c-54, half*9, 5), at(c-54, half*13, 5)], [at(c-8, half*10, 5), at(c-8, half*36, 5)], [at(c+52, half*9, 5), at(c+52, half*13, 5)]])


def pauldron(g, ink, rim, s, lames=4, r0=86, grow=9, spread=(-92, 104), start=150, step=44, peak=0, lace=None):
    """Bowed plates one over the other down the upper arm; the first rides the collar bone."""
    for i in range(lames):
        x0, x1 = start+i*step, start+(i+1)*step+20
        r = r0+grow*(lames-i)*.5
        n = 7
        rows = []
        for j, (x, rr) in enumerate(((x0, r+7), ((x0+x1)/2, r+9), (x1, r+15+(peak if i == 0 else 0)*.5))):
            row = []
            for q in range(n):
                a = math.radians(spread[0]+(spread[1]-spread[0])*q/(n-1))
                up = 1+(.0 if i else (peak/100)*max(0, math.cos(a))**4*(j/2))
                row.append((s*x, 1431+rr*up*math.cos(a), -58+(rr+8)*math.sin(-a)))
            rows.append(row)
        grid = np.array(rows)
        v = grid.reshape(-1, 3)
        arm = [.45, .8, 1, 1, 1][i]
        b = g.rig(chest=np.full(len(v), 1-arm), **{"upperarm_l" if s > 0 else "upperarm_r": np.full(len(v), arm)})
        q = v.copy()
        sh = np.repeat(SLEEVE.shape(np.array([[s*min((x0+x1)/2, 420), 1470, -60]])/1000), len(v), 0)
        g.sheet(grid, ink, b, sh, "char", out=np.repeat([[s*(x0+x1)/2000, 1.40, -.058]], len(v), 0), thick=9)
        # the turned edge
        lip = np.array([grid[2], grid[2]+np.column_stack([np.full(n, s*7), np.zeros(n), np.zeros(n)])+(grid[2]-[s*x1, 1431, -58])*.05,
                        grid[2]+(grid[2]-[s*x1, 1431, -58])*-.10])
        w = lip.reshape(-1, 3)
        g.sheet(lip, rim, b[:len(w)], sh[:len(w)], out=np.repeat([[s*(x0-40)/1000, 1.431, -.058]], len(w), 0))
        if lace and i:
            for q_ in (2, 4):
                a = math.radians(spread[0]+(spread[1]-spread[0])*q_/(n-1))
                def at(x, da, o=14):
                    return (s*x, 1431+(r+o)*math.cos(a+da), -58+(r+o+6)*math.sin(-a-da))
                g.solid(lace, [at(x0-8, -.05), at(x0+22, -.05), at(x0+22, .05), at(x0-8, .05)], b, thick=5, bevel=0, shift=sh[0])


def knife(g, x, y, z, turn, size, hilt, b, sh, blade="plate", front=False):
    """A throwing knife in its loop: a ring, a wrapped grip, the shoulder of the blade."""
    c, s = math.cos(turn), math.sin(turn)
    f = 1 if front else -1
    def at(u, v, o=0):
        return (x+(u*c-v*s)*size, y+(u*s+v*c)*size, z+f*o)
    ring = [at(17*math.cos(a), 74+17*math.sin(a), 9) for a in np.linspace(0, math.tau, 8, False)]
    g.solid(blade, ring, b, thick=9, bevel=0, shift=sh)
    g.solid(hilt, [at(-9, 0, 9), at(9, 0, 9), at(8, 62, 9), at(-8, 62, 9)], b, thick=15, bevel=3, shift=sh)
    g.solid(blade, [at(-13, 2, 7), at(13, 2, 7), at(11, -52, 7), at(0, -84, 7), at(-11, -52, 7)], b, thick=7, bevel=0, bow=4, shift=sh)


def strap(g, ink, path, w, b=None, lift=0):
    """A leather strap along points on the body, w to each side."""
    p = np.array(path, float)
    t = np.gradient(p, axis=0)
    out = p*[1, 0, 1]+[0, 0, 40]
    n = out/np.linalg.norm(out, axis=1)[:, None]
    side = np.cross(t, n)
    side /= np.linalg.norm(side, axis=1)[:, None]
    grid = np.stack([p-side*w, p+n*(4+lift), p+side*w], 1)
    v = grid.reshape(-1, 3)
    y = v[:, 1]
    chest = ease(1150, 1290, y)
    spine = ease(1030, 1140, y)*(1-chest)
    q = np.column_stack([v[:, 0], np.clip(y, 1215, 1500), v[:, 2]])/1000
    g.sheet(grid, ink, g.rig(chest=chest, spine=spine, hips=1-chest-spine), SHAWL.shape(q), "char", out=(0, 1.25, -.04), thick=5)


# --- the six ------------------------------------------------------------------------------------------------------------

def ashen_blade():
    # A burnt travelling coat, one side torn away; the cape is what the fire left.
    g = Garment("skirt_pilgrim")
    f1, _ = teeth(3, 4, 90)
    f2, _ = teeth(8, 3, 120)
    f3, _ = teeth(5, 5, 100)
    singed = lambda r, c, R, C: "dust" if r >= R-1 else ("char" if r == R-2 else None)
    coat(g, 6, 84, lambda u: 470+f1(u)+40*u, 9, 8, "soot", "rust", trim=singed, hemmed=46)
    coat(g, -88, -14, lambda u: 640+f2(u), 8, 7, "soot", "rust", trim=singed, hemmed=46)
    coat(g, 80, 180, lambda u: 520+f3(u), 9, 7, "ash", "rust", .92, trim=singed, hemmed=46)
    coat(g, 180, 274, lambda u: 560+f1(u), 9, 7, "ash", "rust", .92, trim=singed, hemmed=46)
    belt(g, "rust", 966, 62, 7)
    tail(g, "rust", [(118, 985, 168, 24), (138, 860, 205, 34), (150, 740, 232, 30), (133, 640, 246, 8)], "ember")
    g.build("skirt_ash_1")
    a, _ = teeth(11, 6, 190)
    b, _ = teeth(21, 4, 220)
    def more(g):
        # The scarf's end thrown back, long enough to stream.
        hung(g, "rust", [(-92, 1500, -170, 34), (-140, 1430, behind(-140, 1430), 46), (-168, 1330, behind(-168, 1330), 36), (-152, 1220, behind(-152, 1220), 44),
                         (-188, 1100, behind(-188, 1100), 30), (-170, 990, behind(-170, 990), 36), (-212, 880, behind(-212, 880), 20), (-204, 800, behind(-204, 800), 3)], "ember")
        hung(g, "ember", [(-70, 1500, -176, 18), (-96, 1400, behind(-96, 1400, 34), 24), (-84, 1280, behind(-84, 1280, 34), 18), (-116, 1170, behind(-116, 1170, 34), 20), (-104, 1090, behind(-104, 1090, 34), 2)], "rust")
    cape("mantle_ash_r1", [(-1, .12, lambda u: 700+a(u)-120*u, 11, 1100), (.18, .92, lambda u: 620+b(u)+140*u, 8, 1100)],
         ("char", "soot", "ash"), wide=(150, 300), extra=more, sweep=55)


def veiled_scout():
    # Leather and moss: a short split coat for running, and a cape in two swallow's tails.
    g = Garment("skirt_pilgrim")
    edge = lambda r, c, R, C: "strap" if r == R-1 or c in (0, C-1) else None
    coat(g, 10, 66, lambda u: 700+70*u, 7, 6, "olive", "hide", .9, trim=edge)
    coat(g, -66, -10, lambda u: 770-70*u, 7, 6, "olive", "hide", .9, trim=edge)
    coat(g, 60, 178, lambda u: 740-90*u, 9, 6, "moss", "hide", .85)
    coat(g, 182, 300, lambda u: 650+90*u, 9, 6, "moss", "hide", .85)
    belt(g, "hide", 972, 52, 7)
    belt(g, "tan", 990, 9, 11)
    # a long knife's sheath flat on the thigh
    for s in (-1,):
        g.solid("hide", [(s*214, 890, 74), (s*222, 890, 20), (s*240, 640, 34), (s*238, 618, 56), (s*232, 640, 78)],
                g.rig(hips=np.array([.35]), upperleg_r=np.array([.65])), thick=22, bevel=5, rim="strap")
    g.build("skirt_ash_2")
    def more(g):
        # A short leather yoke over the shoulder blades keeps the tails.
        n = 11
        grid = np.array([[(x, y+(26*math.cos(x/90) if r == 2 else 0)-(18 if r == 2 and abs(x) < 40 else 0), behind(x*.9, y, 14+4*r))
                          for x in np.linspace(-w, w, n)] for r, (y, w) in enumerate(((1478, 128), (1400, 178), (1296, 172)))])
        v = grid.reshape(-1, 3)
        g.sheet(grid, lambda r, c: "strap" if r == 1 and c in (0, n-2) else "hide", g.rig(chest=np.ones(len(v))), CLOAK.shape(v/1000, (0, 1)), "char", out=(0, 1.3, 0), thick=6)
    cape("mantle_ash_r2", [(-1, -.05, lambda u: 470+330*(1-u) if u < .72 else 470+92+(u-.72)*900, 8, 1180),
                           (.05, 1, lambda u: 470+330*u if u > .28 else 470+92+(.28-u)*900, 8, 1180)],
         ("char", "olive", "moss"), wide=(150, 335), extra=more, sweep=20, crest=("tan", [
             [(s*x/1000, y/1000) for x, y in ((60, 1250), (84, 1214), (60, 1100), (46, 1206))] for s in SIDES]))


def knife_bearer():
    # One arm under a half cape of reed scales, the other bare for the draw; knives across the back.
    g = Garment("skirt_pilgrim")
    lap = lambda r, c, R, C: "teal" if r == R-1 else None
    coat(g, -2, 92, lambda u: 440+60*u, 9, 9, "night", "reed", trim=lap)
    coat(g, 88, 180, lambda u: 500+90*u, 8, 8, "night", "reed", .95, trim=lap)
    coat(g, -84, -26, lambda u: 800-70*u, 6, 5, "night", "reed", .8, trim=lap)
    coat(g, 180, 278, lambda u: 590+160*u, 8, 7, "night", "reed", .95, trim=lap)
    belt(g, "reed", 962, 74, 7)
    tail(g, "teal", [(-40, 990, 178, 26), (-60, 880, 208, 32), (-52, 770, 228, 30), (-70, 690, 236, 4)], "reed")
    # knives strapped round the bare thigh
    leg = g.rig(hips=np.array([.12]), upperleg_r=np.array([.88]))
    for i, a in enumerate((-58, -82, -106)):
        x, z = -89+116*math.sin(math.radians(a)), 122*math.cos(math.radians(a))
        g.solid("bone", [(x-9, 806, z), (x+9, 806, z), (x+8, 742, z), (x-8, 742, z)], leg, thick=16, bevel=3)
        g.solid("hide", [(x-14, 744, z+2), (x+14, 744, z+2), (x+10, 650, z+2), (x-10, 650, z+2)], leg, thick=22, bevel=4)
    g.build("skirt_ash_3")
    def more(g):
        path = [(-172, 1062, -112), (-120, 1160, behind(-110, 1160, 16)), (0, 1300, behind(0, 1300, 16)), (110, 1420, behind(100, 1420, 16)), (146, 1500, -120)]
        strap(g, "hide", path, 34)
        for i in range(4):
            t = .16+i*.2
            x, y = -120+t*240, 1160+t*265
            knife(g, x, y, behind(x*.9, y, 26), .82, 1.25, "bone", sewn(g, x, y), None)
    a, _ = teeth(9, 5, 60)
    cape("mantle_ash_r3", [(-.46, 1.0, lambda u: 520-160*u+a(u)*.6, 13, 1452)], ("char", "night", "reed"), wide=(150, 345), extra=more, sweep=10,
         crest=("teal", [[(x/1000, y/1000) for x, y in q] for q in (
             [(128+30*math.cos(t)*1.5, 760+42*math.sin(t)*2.2) for t in np.linspace(0, math.tau, 12, False)][:7]+[(128, 760)],)]))


def blacksteel():
    # No long cloth: a black plate back, lamed tassets, a short cape that clears the knees.
    g = Garment("skirt_pilgrim")
    coat(g, 8, 178, lambda u: 700-60*math.sin(u*3), 14, 6, "char", "char", .8)
    coat(g, 182, 352, lambda u: 700-60*math.sin(u*3), 14, 6, "char", "char", .8)
    belt(g, "steel", 958, 78, 7)
    belt(g, "cord", 1000, 12, 13)
    plate_row(g, "steel", "edge", (34, -34), 972, 690, 62, lace="cord")
    plate_row(g, "steel", "plate", (92, -92), 972, 640, 78, grow=18, lace="cord")
    plate_row(g, "steel", "plate", (150, -150), 960, 700, 66, grow=14, lace="cord")
    g.build("skirt_ash_4")
    def more(g):
        # The spine: five plates down the middle of the back.
        for i in range(5):
            y = 1448-i*82
            w = 104-i*9
            b = sewn(g, 0, y)
            o = [(-w*.62, y+40), (w*.62, y+40), (w, y+8), (w*.5, y-34), (0, y-58), (-w*.5, y-34), (-w, y+8)]
            g.solid("plate", [(x, yy, behind(x*.8, yy, 30+i*2)) for x, yy in o], b, thick=10, bevel=3, rim="edge", bow=16)
    cape("mantle_ash_r4", [(-1, -.06, lambda u: 700+60*(1-u)-40*math.sin(u*3.1), 7, 1000), (.06, 1, lambda u: 700+60*u-40*math.sin(u*3.1), 7, 1000)],
         ("shroud", "night", "char"), wide=(150, 280), extra=more, sweep=0, cloak_mats=False)


def exiled_noble():
    # The coat of the house, floor length and once fine: wine and old gold, one corner burnt away.
    g = Garment("skirt_pilgrim")
    def gilt(r, c, R, C):
        return "gold" if r == R-1 else None
    def front(side):
        return lambda r, c, R, C: "gold" if r == R-1 or c == (0 if side > 0 else C-1) else None
    coat(g, 12, 96, lambda u: 330-30*u, 9, 10, "wine", "plum", 1.05, trim=front(1))
    coat(g, -96, -12, lambda u: 300+30*u, 9, 10, "wine", "plum", 1.05, trim=front(-1))
    coat(g, 90, 179, lambda u: 300, 8, 9, "plum", "blood", trim=gilt)
    coat(g, 181, 270, lambda u: 300, 8, 9, "plum", "blood", trim=gilt)
    belt(g, "char", 958, 80, 7)
    belt(g, "gold", 1022, 10, 12)
    belt(g, "gold", 966, 7, 12)
    tail(g, "plum", [(30, 975, 180, 30), (34, 840, 216, 36), (28, 700, 242, 38), (32, 560, 262, 38)], "blood")
    tail(g, "gold", [(32, 590, 264, 38), (32, 566, 268, 38)], "gold")
    g.build("skirt_ash_5")
    b, _ = teeth(31, 3, 170)
    ring = []
    for i in range(12):
        lo, hi = [math.radians(-66+i*21), math.radians(-46+i*21)]
        ring.append([(q*math.cos(t), 1.010+q*math.sin(t)) for t, q in ((lo, .172), (hi, .172), (hi, .154), (lo, .154))])
    for s in SIDES:
        ring += [[(s*x/1000, y/1000) for x, y in q] for q in (
            ((20, 1214), (54, 1110), (54, 950), (22, 780)), ((76, 1090), (106, 1034), (102, 944), (76, 900)),
            ((96, 560), (250, 470), (262, 440), (96, 524)), ((96, 486), (262, 402), (270, 384), (96, 462)))]
    cape("mantle_ash_r5", [(-1, 1, lambda u: 262+(b(min(1, max(0, (.34-u)/.34)))+90*(.34-u)/.34 if u < .34 else 0), 18, 1452)],
         ("char", "wine", "plum"), wide=(150, 385), sweep=90, crest=("brass", ring))


def hollow_assassin():
    # What the house became: a shroud cut to ribbons, bone within, and a crow's shoulders.
    g = Garment("skirt_pilgrim")
    cuts = [(6, 40, 300), (42, 78, 470), (80, 116, 250), (118, 150, 420), (152, 182, 240), (184, 214, 400), (216, 250, 240),
            (252, 284, 450), (286, 318, 280), (320, 354, 420)]
    for i, (a, b, low) in enumerate(cuts):
        f, _ = teeth(40+i, 2, 80)
        coat(g, a, b, lambda u, low=low, f=f: low+f(u)*.8+90*abs(u-.5), 4, 9, "raven" if i % 2 else "crow", "pale" if i % 3 == 0 else "char", 1.02, grow=2+3*(i % 2),
             trim=lambda r, c, R, C, i=i: "old" if i % 3 == 0 and c == 0 and r > 2 else None)
    belt(g, "char", 952, 90, 8)
    belt(g, "gold", 1032, 7, 13)
    tail(g, "blood", [(-52, 980, 178, 20), (-66, 850, 214, 26), (-58, 700, 240, 24), (-78, 560, 252, 3)], "wine")
    g.build("skirt_ash_6")
    strips = []
    for i, (a, b, low, part) in enumerate(((-1, -.62, 380, 1130), (-.60, -.22, 215, 830), (-.20, .16, 330, 800), (.18, .58, 205, 830), (.60, 1, 420, 1130))):
        f, _ = teeth(60+i, 3, 110)
        strips.append((a, b, lambda u, low=low, f=f: low+f(u)*.8+150*abs(u-.5)**1.4, 6, part))
    # The house's crest again (exiled_noble), torn down the middle: one half has slipped and lost a piece. Broad strokes in
    # bone, below the quills and above the tears, where the duel's camera sees the back.
    eye = []
    for half, drop, gone in ((-1, 0, ()), (1, -.052, (1,))):
        cy = 1.000+drop
        for i in range(4):
            if i in gone:
                continue
            lo, hi = math.radians(-74+i*40), math.radians(-42+i*40)
            eye.append([(half*(q*math.cos(t)+.008), cy+q*math.sin(t)) for t, q in ((lo, .178), ((lo+hi)/2, .184), (hi, .178), (hi, .146), ((lo+hi)/2, .150), (lo, .146))])
        eye += [[(half*x/1000, cy-1.0+y/1000) for x, y in q] for q in (
            ((14, 1128), (50, 1060), (54, 960), (18, 850)), ((76, 1076), (106, 1030), (102, 950), (74, 906)))]
    cape("mantle_ash_r6", strips, ("sack", "raven", "crow"), wide=(150, 390), sweep=60, crest=("old", eye))


def road_hat(g):
    """Rank 10: a straw road hat slung on the back, a pale round that no other rank has, and the two long ends of its cord."""
    cy, z0, n = 1290, behind(0, 1290, 22), 22
    rows = []
    for r, out in ((6, 112), (74, 88), (160, 54), (250, 20), (282, 4), (290, 10)):
        rows.append([(r*math.sin(a), cy+r*math.cos(a), z0-out+.16*r*math.cos(a)) for a in np.linspace(0, math.tau, n+1)])
    grid = np.array(rows)
    v = grid.reshape(-1, 3)
    shape = CLOAK.shape(np.column_stack([v[:, 0]*.4, np.full(len(v), cy), v[:, 2]])/1000, (0, 1))
    g.sheet(grid, lambda r, c: "hide" if r in (0, 4) else ("tan" if r == 2 else "straw"), g.rig(chest=np.ones(len(v))), shape, "hide", out=(0, cy/1000, .2), thick=9)
    for s, low in ((-1, 640), (1, 800)):
        hung(g, "ochre", [(s*70, 1512, -178, 18), (s*128, 1420, behind(s*128, 1420, 40), 22), (s*196, 1250, behind(s*150, 1250, 46), 25), (s*232, 1060, behind(s*170, 1060, 46), 27),
                          (s*258, (1060+low)/2, behind(s*190, (1060+low)/2, 46), 30), (s*288, low, behind(s*200, low, 46), 32)], "hide")


def knife_fan(g):
    """Rank 25: six long throwing knives stand in a fan behind the shoulders, rings up: seen over them from any side."""
    z = behind(0, 1350, 44)
    chest = g.rig(chest=np.ones(1))
    sh = CLOAK.shape(np.array([[0, 1.35, z/1000]]), (0, 1))[0]
    fan = [(0, 1196, z)]+[(q*math.sin(a), 1216+q*math.cos(a), z) for a in np.radians(np.linspace(-82, 82, 9)) for q in (236,)]
    g.solid("hide", fan, chest, thick=26, bevel=5, rim="strap", bow=12, shift=sh)
    for deg in (-76, -46, -16, 16, 46, 76):
        a = math.radians(deg)
        knife(g, 292*math.sin(a), 1216+292*math.cos(a), z, -a, 2.1, "sea", chest, sh, "bright")


def great_sode(g, s):
    """Rank 45: a board of laced plates on each arm, square and wide: with the arms down it stands out past the elbows."""
    b0 = "upperarm_l" if s > 0 else "upperarm_r"
    for i in range(5):
        x0, x1 = 128+i*68, 128+i*68+80
        arm = [.5, .8, 1, 1, 1][i]
        rows = []
        for j, (x, up) in enumerate(((x0, 150+i*5), (x1, 176+i*5), (x1+6, 158+i*5))):
            half = 158+6*i
            rows.append([(s*x, 1431+up-.0046*dz*dz+(30 if i == 0 and j == 0 else 0), -62+dz) for dz in np.linspace(-half, half, 7)])
        grid = np.array(rows)
        v = grid.reshape(-1, 3)
        b = g.rig(chest=np.full(len(v), 1-arm), **{b0: np.full(len(v), arm)})
        sh = np.repeat(SLEEVE.shape(np.array([[s*min((x0+x1)/2, 420), 1470, -60]])/1000), len(v), 0)
        g.sheet(grid, lambda r, c, i=i: "bright" if r == 1 else ("lacquer" if c in (1, 4) and i else "plate"), b, sh, "char", out=np.repeat([[s*(x0+x1)/2000, 1.40, -.06]], len(v), 0), thick=12)


def shoulders():
    """What each rank lays over the shoulders, over any set of gear that keeps the lineage's cape."""
    g = Garment("cloak_heir_ragged")  # Ashen Blade: a scorched shawl, wound once, its fold over the left shoulder
    collar(g, "rust", None, [(1470, 176, 150, -18, 10), (1512, 168, 146, -16, 14), (1552, 146, 132, -10, 12), (1572, 136, 122, -8, 4)], 0, "char")
    collar(g, "soot", None, [(1452, 214, 176, -26, 4), (1500, 196, 162, -20, 12), (1530, 172, 146, -16, 12)], 0, "char")
    feathers(g, ["soot", "rust", "soot", "char"], 7, 2, 120, 40, sides=(1,), reach=(112, 236))
    g.build("night_r1")

    g = Garment("cloak_heir_ragged")  # Veiled Scout: a close cowl and a leather cap on the bow shoulder
    collar(g, "moss", None, [(1452, 198, 164, -24, 6), (1500, 186, 156, -18, 16), (1546, 152, 136, -10, 14), (1566, 138, 122, -8, 6)], 0, "char")
    pauldron(g, "hide", "tan", 1, 2, 82, 6, start=138, step=58)
    pauldron(g, "hide", "tan", -1, 1, 80, 6, start=134, step=60)
    road_hat(g)
    g.build("night_r2")

    g = Garment("cloak_heir_ragged")  # Knife Bearer: scales of lacquered reed down one arm
    collar(g, "night", None, [(1454, 192, 160, -22, 6), (1504, 178, 150, -16, 14), (1550, 148, 132, -10, 12), (1568, 138, 122, -8, 4)], 0, "char")
    feathers(g, ["reed", "night", "reed", "char"], 9, 5, 190, 46, sides=(1,), reach=(120, 330), lift=-22, rim="teal")
    feathers(g, ["night", "reed", "night", "char"], 9, 6, 130, 44, sides=(1,), reach=(112, 238), lift=6, rim="teal")
    knife_fan(g)
    g.build("night_r3")

    g = Garment("cloak_heir_ragged")  # Blacksteel: plates, and a neck guard that stands to the jaw
    for s in SIDES:
        great_sode(g, s)
    collar(g, "steel", "edge", [(1462, 196, 164, -30, 0), (1520, 178, 150, -26, 20), (1572, 168, 142, -26, 34), (1582, 169, 143, -26, 36)], 40, "char")
    g.build("night_r4")

    g = Garment("cloak_heir_ragged")  # Exiled Noble: the high collar of the house, a layered capelet, one gilt shoulder
    collar(g, "wine", "gold", [(1470, 214, 172, -40, 0), (1560, 190, 158, -40, 34), (1660, 196, 158, -46, 74), (1674, 199, 160, -47, 78)], 58, "plum")
    feathers(g, ["wine", "blood", "plum"], 8, 12, 200, 62, reach=(120, 300), lift=-14, rim="gold")
    feathers(g, ["plum", "wine", "plum"], 7, 13, 130, 60, reach=(112, 214), lift=10, rim="gold")
    g.build("night_r5")

    g = Garment("cloak_heir_ragged")  # Hollow Assassin: three rows of black quills, bone at their tips
    feathers(g, ["raven", "crow", "shroud", "char"], 11, 21, 330, 44, reach=(124, 360), lift=-26, rim="pale")
    feathers(g, ["crow", "raven", "shroud", "char"], 10, 22, 230, 44, reach=(116, 284), lift=0)
    feathers(g, ["shroud", "crow", "raven", "char"], 9, 23, 150, 40, reach=(108, 206), lift=26)
    collar(g, "raven", "old", [(1480, 190, 156, -36, 0), (1560, 172, 146, -34, 26), (1622, 176, 146, -40, 60), (1630, 178, 148, -40, 62)], 62, "char")
    banner(g, -1, 128, 300, 118)
    g.build("night_r6")


def hoods():
    """The plain helm's hood, one a rank: only its cloth moves, the eyes and the mask stay as they are."""
    def cowl(src, name, cloth, felt, binding, point, back, brow, more=None):
        c = Cut(src)
        for mat, ink in (("cloth_storm", cloth), ("felt", felt), ("binding", binding)):
            if ink and any(m["name"] == mat for m in c.part.mats):
                c.part.swatch(mat, material(mat, INK[ink]))
        def shape(v):
            x, y, z = v.T
            crown = np.clip((y-1.76)/.15, 0, 1)
            rear = np.clip((.06-z)/.2, 0, 1)
            y += crown**1.6*point/1000*(.35+.65*rear)*np.clip(1-abs(x)/.12, 0, 1)
            z -= crown*rear*back/1000
            front = np.clip((z-.09)/.06, 0, 1)*np.clip((y-1.74)/.05, 0, 1)
            z += front*brow/1000
            y -= front*brow*.16/1000
        c.part.deform(shape)
        if more:
            more(c)
        c.finish(name)
        rows_like[name] = src

    def tie(c):
        c.part.mats += [material("wrap", INK["tan"]), material("wrap_dark", INK["hide"])]
        for i in range(12):
            a, b = math.radians(100+i*13.4), math.radians(100+(i+1)*13.4)
            c.face("wrap" if i % 2 else "wrap_dark", *[(133*math.sin(t), y+14*math.cos(t), 143*math.cos(t)) for t, y in ((a, 150), (b, 150), (b, 176), (a, 176))])

    def brow(c):
        c.part.mats += [material("plate_steel", INK["steel"]), material("plate_edge", INK["edge"]), material("cord", INK["lacquer"]), material("crest", INK["ochre"]), material("crest_back", INK["char"])]
        for s in SIDES:
            def f(ink, *pts):
                c.face(ink, *[(s*x, y, z) for x, y, z in pts])
            # A riveted brow plate, low over the eyes, and cheek plates outside the cloth.
            f("plate_steel", (0, 166, 184), (52, 176, 168), (92, 152, 140), (88, 206, 124), (46, 236, 146), (0, 240, 160))
            f("plate_edge", (0, 158, 187), (52, 168, 171), (96, 142, 141), (92, 154, 141), (52, 178, 170), (0, 168, 186))
            f("plate_edge", (0, 240, 163), (10, 238, 162), (10, 168, 188), (0, 166, 190))
            f("plate_steel", (96, 146, 140), (120, 120, 118), (134, 20, 74), (112, 2, 98), (99, 60, 124))
            f("plate_edge", (134, 20, 74), (112, 2, 98), (108, 12, 104), (130, 30, 80))
            c.stone("plate_edge", s*70, 184, 158, 7, 9, 6)
            # The crest: two flat horns from the brow, wide and plain, and the neck guard's three laced flares.
            horn = [(14, 196, 196), (58, 214, 190), (128, 292, 172), (160, 392, 160), (112, 322, 178), (52, 252, 194), (12, 236, 196)]
            for i in range(1, len(horn)-1):
                f("crest", horn[0], horn[i], horn[i+1])
                f("crest_back", *[(x, y, z-9) for x, y, z in (horn[0], horn[i+1], horn[i])])
        for tier, (r0, r1, y0, y1) in enumerate(((140, 184, 128, 74), (166, 212, 84, 26), (192, 244, 38, -24))):
            for i in range(16):
                a, b = math.radians(74+i*13.25), math.radians(74+(i+1)*13.25)
                up, lo = [(r0*math.sin(t), y0, r0*math.cos(t)*1.02-6) for t in (a, b)], [(r1*math.sin(t), y1, r1*math.cos(t)*1.02-6) for t in (a, b)]
                lip = [(x*1.02, y-9, z*1.02) for x, y, z in lo]
                c.face("plate_steel" if (i+tier) % 4 else "cord", up[0], up[1], lo[1], lo[0])
                c.face("plate_edge", lo[0], lo[1], lip[1], lip[0])
                c.face("crest_back", lip[0], lip[1], up[1], up[0])

    def shards(c):
        c.part.mats += [material("bone_shard", INK["bone"]), material("old_gold", INK["gold"]), material("black_iron", INK["crow"])]
        # What is left of the crown: a thin band and five splinters, none alike. Low, dull, and broken on the left.
        def ringed(a, y, r=0):
            return ((128+r)*math.sin(a), y+16*math.cos(a), (140+r)*math.cos(a)+4)
        for i in range(17):
            a, b = math.radians(-102+i*12), math.radians(-102+(i+1)*12)
            if i in (12,):
                continue
            c.face("old_gold", ringed(a, 186, 7), ringed(b, 186, 7), ringed(b, 200, 6), ringed(a, 200, 6))
        for deg, h, lean, ink in ((-80, 40, -14, "black_iron"), (-52, 58, -10, "old_gold"), (-22, 34, -4, "black_iron"), (0, 66, 3, "old_gold"), (24, 26, 5, "black_iron"), (70, 34, 14, "old_gold")):
            a = math.radians(deg)
            w = .09
            tip = ringed(a+math.radians(lean), 196+h, -h*.55)
            l, r, m = ringed(a-w, 190, 8), ringed(a+w, 190, 8), ringed(a, 194+h*.3, 14)
            c.face(ink, l, m, tip)
            c.face(ink, m, r, tip)
            c.face(ink, l, r, m)
            back = ringed(a, 192, -8)
            c.face("black_iron", l, back, tip)
            c.face("black_iron", back, r, tip)

    cowl("head_lineage_ash", "head_lineage_r1", "soot", "ash", "rust", 16, 14, 4)
    cowl("head_lineage_ash", "head_lineage_r2", "olive", "moss", "strap", 46, 46, 16, tie)
    cowl("head_lineage_ash", "head_lineage_r3", "night", "reed", "teal", 34, 34, 12)
    cowl("head_lineage_ash", "head_lineage_r4", "char", None, "steel", 6, 8, 2, brow)
    cowl("head_lineage_noble", "head_lineage_r5", "plum", "wine", "gold", 30, 30, 8)
    cowl("head_lineage_ash", "head_lineage_r6", "raven", "crow", "old", 52, 60, 22, shards)


def boots(name, leather, cuff, toe, buckle=None, high=330):
    """Tall soft boots: a folded cuff under the knee, a strap over the instep, no pale toe."""
    p = Part("feet_heir_bonecaps")
    p.swatch("leather", material("boot", INK[leather]))
    p.swatch("bone_ivory", material("boot_toe", INK[toe]))
    p.swatch("shadow", material("boot_seam", INK["shroud"]))
    for q in p.parts:  # these are round already: tailor_round has been over the piece they come from
        q["extras"] = {"round": 1}
    g = Garment("feet_heir_bonecaps")
    g.p = p
    for s in SIDES:
        side = "l" if s > 0 else "r"
        def ring(rows, ink, lining=None):
            grid = np.array([[(s*89+w*math.sin(t), y+lip*math.cos(t), z+d*math.cos(t)) for t in np.linspace(-math.pi, math.pi, 13)] for y, w, d, z, lip in rows])
            v = grid.reshape(-1, 3)
            g.sheet(grid, ink, g.rig(**{"lowerleg_"+side: np.ones(len(v))}), np.zeros((len(v), 6, 3)), lining, out=np.repeat([[s*.089, .3, -.01]], len(v), 0), thick=6)
        ring([(high+34, 77, 80, -12, 10), (high+6, 84, 86, -12, 10), (high-44, 74, 76, -12, 16)], cuff, "char")
        ring([(198, 63, 72, -14, 0), (212, 65, 74, -14, 0), (226, 63, 72, -14, 0)], cuff)
        if buckle:
            g.solid(buckle, [(s*150, 224, -4), (s*150, 224, -26), (s*150, 198, -26), (s*150, 198, -4)], g.rig(**{"lowerleg_"+side: np.ones(1)}), thick=8, bevel=2)
    g.build(name)
    rows_like[name] = "feet_heir_bonecaps"


def sets():
    """The duelist's and the warden's own coats, early and late: long tails open at the thigh, and hung plates."""
    foil = {"jade": "cloth_navy", "char": "robe_charcoal", "mint": "iron_grey", "gold": "iron_grey_b", "hide": "leather"}
    keep = {"keepred": "cloth_navy", "char": "robe_charcoal", "steel": "iron_dark", "edge": "iron_grey", "cord": "blood_dark", "gold": "iron_grey_b"}
    for late in (False, True):
        g = Garment("skirt_pilgrim")
        low = 430 if late else 560
        braid = "gold" if late else "mint"
        edge = lambda r, c, R, C: braid if r == R-1 or c in (0, C-1) else None
        coat(g, 10, 52, lambda u: low+260*u, 6, 9, "jade", "char", trim=edge)
        coat(g, -52, -10, lambda u: low+260*(1-u), 6, 9, "jade", "char", trim=edge)
        coat(g, 128, 176, lambda u: low-60+230*(1-u), 7, 9, "jade", "char", .9, trim=edge)
        coat(g, 184, 232, lambda u: low-60+230*u, 7, 9, "jade", "char", .9, trim=edge)
        if late:
            coat(g, 60, 122, lambda u: 740-60*u, 7, 5, "char", "jade", .8)
            coat(g, 238, 300, lambda u: 680+60*u, 7, 5, "char", "jade", .8)
        belt(g, "char", 958, 80, 7)
        belt(g, "hide", 984, 14, 12)
        g.build("skirt_foil_"+("late" if late else "early"), foil)
        g = Garment("skirt_pilgrim")
        if late:
            coat(g, 8, 172, lambda u: 380, 14, 9, "keepred", "char", .92, trim=lambda r, c, R, C: "gold" if r == R-1 or c == 0 else None)
            coat(g, 188, 352, lambda u: 380, 14, 9, "keepred", "char", .92, trim=lambda r, c, R, C: "gold" if r == R-1 or c == C-1 else None)
        else:
            coat(g, 6, 178, lambda u: 620, 14, 7, "keepred", "char", .88)
            coat(g, 182, 354, lambda u: 620, 14, 7, "keepred", "char", .88)
        belt(g, "char", 956, 84, 8)
        plate_row(g, "steel", "edge", (42, -42, 98, -98), 972, 700 if late else 740, 70, grow=22, count=3 if late else 2, lace="cord")
        g.build("skirt_keep_"+("late" if late else "early"), keep)


def trophies():
    """What a boss left: each big enough to be read across a duel, each hung somewhere of its own."""
    def one(name, bone, make):
        g = Garment("torso_heir_harness")
        make(g, g.rig(**{bone: np.ones(1)}))
        g.build("trophy_"+name)

    def fang(g, b, x, y, z, size, turn=0, core=False):
        c, s = math.cos(turn), math.sin(turn)
        def at(u, v, o=0):
            return (x+(u*c-v*s)*size, y+(u*s+v*c)*size, z+o*size)
        g.solid("bone", [at(-17, 10), at(0, 20), at(17, 10), at(20, -22), at(12, -62), at(-6, -98), at(-3, -58), at(-14, -22)], b, thick=20*size, bevel=6*size, rim="old", bow=9*size)
        g.solid("char", [at(-20, 4, 4), at(20, 4, 4), at(18, 28, 4), at(-18, 28, 4)], b, thick=30*size, bevel=4, rim="gold")
        if core:
            g.solid("ember", [at(-4, -10, 17), at(4, -10, 17), at(2, -52, 14), at(-3, -52, 14)], b, thick=5, bevel=0)

    def cinder(g, b):  # the warden's teeth on a thong across the breast, the great one still hot
        strap(g, "umber", [(-150, 1476, 60), (-120, 1420, 128), (-60, 1376, 166), (0, 1364, 176), (60, 1378, 166), (118, 1424, 128), (150, 1478, 60)], 7, lift=6)
        fang(g, b, 0, 1342, 186, 1.15, .06, True)
        for sd in SIDES:
            fang(g, b, sd*62, 1358, 170, .72, sd*.18)
            fang(g, b, sd*110, 1404, 142, .56, sd*.34)
    one("cinder", "chest", cinder)

    def edge(g, b):  # the widow's broken blade across the small of the back, thrust through the belt
        z = -196
        def at(u, v, o=0):  # along the blade, across it
            return (30+u*.94-v*.34, 1010+u*.34*1+v*.94, z-o-abs(u)*.05)
        g.solid("edge", [at(-330, 0), at(-300, 15), at(60, 17), at(60, -17), at(-262, -15), at(-286, -4)], b, thick=8, bevel=3, rim="plate", bow=5, whole=True)
        g.solid("shroud", [at(60, -44, 4), at(76, -50, 4), at(80, 50, 4), at(62, 46, 4)], b, thick=16, bevel=4, rim="gold", whole=True)
        g.solid("blood", [at(78, -13), at(186, -12), at(190, 12), at(78, 13)], b, thick=24, bevel=7, rim="wine", whole=True)
        g.solid("gold", [at(188, -18), at(208, -12), at(212, 10), at(192, 18)], b, thick=28, bevel=6, whole=True)
        tail(g, "blood", [(206, 1076, -206, 15), (222, 990, -236, 21), (210, 890, -262, 17), (226, 800, -276, 2)], "wine")
    one("edge", "hips", edge)

    def ribs(g, b):  # half a rib cage buckled round the right side
        for i in range(4):
            y, k = 1392-i*56, 1-.05*i
            arcp = np.radians(np.linspace(-168, -26, 9))
            inner, outer = [], []
            for j, a in enumerate(arcp):
                w = 17-abs(j-3)*2.0
                r = 1.0+.02*math.sin(j)
                x, z = 196*k*r*math.sin(a), 172*k*r*math.cos(a)-8
                yy = y+34*math.cos(a+.5)-26*(j/8)
                inner.append((x, yy-w, z))
                outer.append((x, yy+w, z))
            grid = np.array([outer, [(p[0]*1.07, (p[1]+q[1])/2, p[2]*1.07) for p, q in zip(outer, inner)], inner])
            v = grid.reshape(-1, 3)
            g.sheet(grid, lambda r, c: "bone" if r == 0 else "old", np.repeat(b, len(v), 0), SHAWL.shape(np.column_stack([v[:, 0], np.clip(v[:, 1], 1240, 1500), v[:, 2]])/1000), "old", out=(0, 1.3, 0), thick=9)
        spine = [(-34, 1424-i*50) for i in range(5)]
        for x, y in spine:
            g.solid("bone", [(x-22, y+8, behind(x, y, 34)), (x, y+24, behind(x, y, 34)), (x+22, y+8, behind(x, y, 34)), (x+12, y-20, behind(x, y, 34)), (x-12, y-20, behind(x, y, 34))], b, thick=16, bevel=5, rim="old", bow=14)
    one("ribs", "chest", ribs)

    def bell(g, b):  # the drowned bell, green from the water, at the left hip
        x, z = 232, 22
        for i in range(5):
            g.solid("gold", [(x-40+i*9+6*math.cos(t), 984-i*19+11*math.sin(t), z-6) for t in np.linspace(0, math.tau, 8, False)], b, thick=6, bevel=0)
        rows = [(896, 14), (890, 36), (868, 48), (820, 54), (784, 62), (764, 78), (752, 80)]
        grid = np.array([[(x+r*math.sin(t), y, z+r*math.cos(t)) for t in np.linspace(-math.pi, math.pi, 15)] for y, r in rows])
        v = grid.reshape(-1, 3)
        g.sheet(grid, lambda r, c: "gold" if r in (4,) else "verd", np.repeat(b, len(v), 0), np.zeros((len(v), 6, 3)), "shroud", out=np.repeat([[x/1000, .82, z/1000]], len(v), 0), thick=7)
        g.solid("bone", [(x-9, 766, z), (x+9, 766, z), (x+15, 728, z), (x, 712, z), (x-15, 728, z)], b, thick=26, bevel=6, whole=True)
    one("bell", "hips", bell)

    def seal(g, b):  # the regent's mask, split from brow to lip, at the belt
        x, y, z = -118, 886, 190
        def at(u, v, o=0):
            return (x+u, y+v, z+o-u*.35)
        g.solid("bone", [at(-4, 78), at(-46, 66), at(-60, 22), at(-50, -34), at(-22, -76), at(-10, -80), at(-16, -20), at(-2, 14)], b, thick=16, bevel=5, rim="old", bow=16)
        g.solid("bone", [at(8, 72, -5), at(46, 58, -5), at(58, 16, -5), at(46, -36, -5), at(20, -66, -5), at(2, -20, -5), at(12, 18, -5)], b, thick=16, bevel=5, rim="old", bow=14)
        for sd, o in ((-1, 0), (1, -5)):
            g.solid("shroud", [at(sd*12, 16, 17+o), at(sd*40, 26, 13+o), at(sd*44, 14, 13+o), at(sd*22, 6, 17+o)], b, thick=6, bevel=0)
            g.solid("ember", [at(sd*22, 14, 21+o), at(sd*32, 18, 19+o), at(sd*32, 12, 19+o)], b, thick=4, bevel=0)
        g.solid("gold", [at(-50, 58, 4), at(50, 50, 2), at(40, 72, 2), at(0, 92, 6), at(-42, 80, 4)], b, thick=18, bevel=4, rim="brass")
        g.solid("blood", [at(-6, -40, 14), at(-14, -24, 14), at(-26, -30, 12), at(-24, -36, 12)], b, thick=5, bevel=0)
    one("seal", "hips", seal)

    def shard(g, b):  # three points of the Unburied King's crown, riveted behind the left shoulder
        for i, (x, h, lean) in enumerate(((70, 190, .02), (112, 268, .16), (152, 158, .34))):
            y, z = 1486-i*14, -188
            def at(u, v):
                return (x+u+v*lean, y+v, z-v*.10)
            g.solid("shroud", [at(-20, -46), at(20, -46), at(23, 40), at(7, h*.55), at(2, h), at(-9, h*.5), at(-23, 40)], b, thick=14, bevel=4, rim="gold", bow=8, whole=True)
            g.solid("ember", [(p[0], p[1], p[2]-14) for p in (at(-3, 10), at(3, 10), at(1, h*.42))], b, thick=4, bevel=0)
        g.solid("gold", [(44, 1470, -200), (178, 1438, -200), (172, 1412, -200), (40, 1442, -200)], b, thick=16, bevel=4, rim="brass", whole=True)
    one("shard", "chest", shard)


def marks():
    """The rank over a tier IV or V set, which keeps its own shoulders: what would be tied at the nape as the knot on the back
    of an old armour is, hung clear of the thickest of them (MARK, mm behind the spine). Each another outline from behind."""
    MARK = -258

    def tied(g, name):
        for lots in g.lots.values():  # clear of the ribbons down the Fox's back
            for q in lots:
                q[0][:, 2] -= .024
        g.build(name)

    def knot(g, ink, rim, w=34):
        g.solid(ink, [(-w, 1500, -232), (w, 1500, -232), (w*.8, 1462, -250), (-w*.8, 1462, -250)], g.rig(chest=np.ones(1)), thick=26, bevel=6, rim=rim)

    g = Garment("cloak_heir_ragged")  # Ashen Blade: what is left of the scarf
    hung(g, "rust", [(-16, 1490, -240, 26), (-40, 1400, MARK, 44), (-62, 1290, MARK, 34), (-52, 1190, MARK, 42), (-84, 1080, MARK, 26), (-78, 1010, MARK, 3)], "ember")
    hung(g, "ember", [(18, 1490, -238, 22), (34, 1410, MARK+6, 34), (28, 1310, MARK+6, 26), (50, 1210, MARK+6, 2)], "rust")
    knot(g, "rust", "char")
    tied(g, "mark_r1")

    g = Garment("cloak_heir_ragged")  # Veiled Scout: a leather tab and the cape's two tails
    for sd in SIDES:
        hung(g, "moss" if sd > 0 else "olive", [(sd*34, 1470, -244, 34), (sd*52, 1330, MARK, 50), (sd*68, 1180, MARK, 56), (sd*86, 1040, MARK, 40), (sd*104, 930, MARK, 3)], "hide")
    g.solid("hide", [(-96, 1492, -236), (96, 1492, -236), (82, 1412, -268), (0, 1380, -272), (-82, 1412, -268)], g.rig(chest=np.ones(1)), thick=12, bevel=4, rim="tan", bow=8)
    tied(g, "mark_r2")

    g = Garment("cloak_heir_ragged")  # Knife Bearer: the strap and its knives, a reed scale's tail under them
    hung(g, "reed", [(44, 1440, -250, 44), (66, 1290, MARK, 62), (84, 1130, MARK, 56), (96, 1000, MARK, 4)], "night")
    hung(g, "teal", [(86, 1440, -254, 9), (126, 1290, MARK-6, 9), (138, 1130, MARK-6, 9), (100, 990, MARK-6, 3)], "night")
    b = g.rig(chest=np.ones(1))
    g.solid("hide", [(-128, 1216, -262), (-98, 1188, -262), (134, 1462, -250), (104, 1490, -250)], b, thick=12, bevel=3, rim="strap")
    for i in range(3):
        knife(g, -66+i*64, 1254+i*76, -276, .86, 1.5, "bone", b, None)
    tied(g, "mark_r3")

    g = Garment("cloak_heir_ragged")  # Blacksteel: the plated spine on its red cord
    for sd in SIDES:
        hung(g, "cord", [(sd*22, 1200, MARK-4, 9), (sd*30, 1110, MARK-4, 9), (sd*24, 1020, MARK-4, 11), (sd*26, 990, MARK-4, 3)], "cord")
    for i in range(4):
        y, w = 1462-i*80, 92-i*11
        g.solid("steel", [(x, y+dy, z-i*2) for x, dy, z in ((-w*.62, 40, -250), (w*.62, 40, -250), (w, 8, MARK), (w*.5, -36, MARK-6), (0, -62, MARK-8), (-w*.5, -36, MARK-6), (-w, 8, MARK))],
                sewn(g, 0, y), thick=10, bevel=3, rim="edge", bow=16)
    tied(g, "mark_r4")

    g = Garment("cloak_heir_ragged")  # Exiled Noble: the house's pennon, bordered in old gold, with its ring
    spine = [(0, 1480, -244, 62), (0, 1370, MARK, 84), (0, 1200, MARK, 92), (0, 1030, MARK, 98), (0, 900, MARK, 100)]
    hung(g, "wine", spine, "plum")
    hung(g, "gold", [(0, 922, MARK-3, 101), (0, 896, MARK-3, 101)], "gold")
    for sd in SIDES:
        hung(g, "gold", [(x+sd*(w-5), y, z-3, 6) for x, y, z, w in spine], "gold")
    for i in range(7):
        lo, hi = math.radians(-60+i*44), math.radians(-28+i*44)
        g.solid("brass", [(q*math.cos(t), 1200+q*math.sin(t), MARK-16) for t, q in ((lo, 62), (hi, 62), (hi, 46), (lo, 46))], sewn(g, 0, 1200), thick=5, bevel=0)
    g.solid("gold", [(-88, 1498, -240), (88, 1498, -240), (88, 1478, -246), (-88, 1478, -246)], g.rig(chest=np.ones(1)), thick=16, bevel=4, rim="brass")
    tied(g, "mark_r5")

    g = Garment("cloak_heir_ragged")  # Hollow Assassin: crow's quills spread from the nape, three ribbons of the shroud, bone at the knot
    for i, (x, low, ink) in enumerate(((-58, 940, "crow"), (4, 860, "raven"), (62, 980, "crow"))):
        hung(g, ink, [(x*.5, 1470, -246, 28), (x, 1300, MARK, 40), (x*1.3, 1100, MARK, 36), (x*1.5, low, MARK, 3)], "pale")
    for row, (n, size, inks) in enumerate(((9, 300, ("raven", "crow")), (7, 200, ("crow", "shroud")))):
        for i in range(n):
            t = math.radians(-78+156*i/(n-1))
            L = size*(1-.16*abs(math.sin(t)))*(1 if i % 2 else .86)
            dx, dy = math.sin(t), -math.cos(t)*.9+.12
            z = -250-row*12-4*(i % 2)
            at = lambda u, v: (dx*L*u-dy*v, 1482+dy*L*u+dx*v, z-10*math.sin(u*2.4))
            quill = np.array([[at(u, -w), (*at(u, 0)[:2], at(u, 0)[2]-7), at(u, w)] for u, w in ((.06, 9), (.5, 24), (.84, 15), (1, 1))])
            g.sheet(quill, inks[i % 2], g.rig(chest=np.ones(12)), np.zeros((12, 6, 3)), "char", out=(0, 1.2, 0), thick=4)
            if row == 0 and i % 2 == 0:
                tip = np.array([[at(u, -w), (*at(u, 0)[:2], at(u, 0)[2]-11), at(u, w)] for u, w in ((.84, 15), (1.01, 1))])
                tip[..., 2] -= 4
                g.sheet(tip, "pale", g.rig(chest=np.ones(6)), np.zeros((6, 6, 3)), "pale", out=(0, 1.2, 0), thick=4)
    g.solid("bone", [(-30, 1504, -262), (30, 1504, -262), (20, 1452, -276), (0, 1430, -280), (-20, 1452, -276)], g.rig(chest=np.ones(1)), thick=18, bevel=5, rim="old", bow=8)
    tied(g, "mark_r6")


def foes():
    """A thief's day's takings, and what Gravemaul has walked off with."""
    g = Garment("cloak_heir_ragged")
    f, _ = teeth(77, 4, 90)
    # a stolen blanket, over one shoulder and under the other arm
    collar(g, "brick", None, [(1450, 206, 172, -26, 0), (1500, 190, 160, -20, 14), (1548, 152, 138, -12, 14), (1562, 140, 126, -10, 6)], 0, "umber")
    feathers(g, ["brick", "sack", "brick", "umber"], 8, 78, 210, 62, sides=(1,), reach=(116, 262), lift=-10)
    strap(g, "hide", [(150, 1500, -60), (146, 1470, 60), (90, 1390, 150), (0, 1270, 166), (-90, 1140, 150), (-150, 1040, 90)], 22, lift=5)
    chest = g.rig(chest=np.ones(1))
    for i in range(3):
        x, y = 72-i*52, 1366-i*72
        g.solid("coin", [(x+15*math.cos(t), y+15*math.sin(t), 180) for t in np.linspace(0, math.tau, 8, False)], chest, thick=8, bevel=2)
    # the sack on the back
    rows = [(1300, 20), (1270, 70), (1200, 116), (1120, 122), (1060, 92), (1040, 30)]
    grid = np.array([[(-34+r*math.sin(t)*1.05, y, -232+r*.72*math.cos(t)) for t in np.linspace(-math.pi, math.pi, 13)] for y, r in rows])
    v = grid.reshape(-1, 3)
    g.sheet(grid, lambda r, c: "umber" if r == 0 else "sack", g.rig(chest=np.full(len(v), .7), spine=np.full(len(v), .3)), np.zeros((len(v), 6, 3)), out=np.repeat([[-.034, 1.16, -.232]], len(v), 0))
    g.solid("brick", [(-70, 1190, -322), (-10, 1196, -326), (-6, 1138, -326), (-66, 1130, -322)], chest, thick=8, bevel=2)
    g.build("bandit_takings")

    g = Garment("cloak_heir_ragged")
    b = g.rig(chest=np.ones(1))
    # grave boards and a headstone roped to his back: he is named for them
    for x, lean, h, w, ink, rim in ((-190, -.20, 640, 46, "oak", "umber"), (-96, -.07, 760, 52, "sack", "oak"), (150, .13, 700, 50, "oak", "umber")):
        def at(u, v, o=0):
            return (x+u+v*lean, 1180+v, -330-o-abs(x)*.05)
        g.solid(ink, [at(-w, -190), at(w, -190), at(w, h-60), at(w*.6, h-40), at(w, h-14), at(0, h+44), at(-w, h-14), at(-w*.6, h-40), at(-w, h-60)], b, thick=24, bevel=5, rim=rim, whole=True)
        for i in range(3):  # what was written there, in strokes
            y = h-120-i*92
            for sd in SIDES:
                g.solid("shroud", [at(-w*.5, y, sd*15), at(w*.4, y+16, sd*15), at(w*.4, y, sd*15), at(-w*.5, y-14, sd*15)], b, thick=4, bevel=0, whole=True)
    def stone(u, v, o=0):
        return (36+u-v*.05, 1190+v, -392-o)
    g.solid("grave", [stone(-122, -180), stone(118, -186), stone(126, 250), stone(92, 334), stone(40, 300), stone(4, 362), stone(-70, 372), stone(-120, 270)], b, thick=62, bevel=14, rim="graved", whole=True)
    for y in (1150, 1330):
        grid = np.array([[(300*math.sin(t), y+dy+18*math.sin(t*2), -190+d*math.cos(t)) for t, d in ((math.radians(a), 260 if abs(a-180) < 91 else 150) for a in range(70, 291, 20))] for dy in (-22, 0, 22)])
        v = grid.reshape(-1, 3)
        g.sheet(grid, lambda r, c: "sack" if c % 2 else "old", np.repeat(b, len(v), 0), np.zeros((len(v), 6, 3)), out=(0, 1.3, -.1))
    g.build("boar_graves")

    g = Garment("cloak_heir_ragged")  # the thrall was somebody's: half a neck-stock still bolted on, and the chain it broke
    b = g.rig(chest=np.ones(1))
    Y = 1536
    for sd, ink, far in ((1, "oak", 440), (-1, "sack", 300)):
        ring = [(sd*(8+104*math.sin(t)), 104*math.cos(t)-34) for t in np.linspace(0, math.pi, 7)]
        edge = [(sd*8, -216), (sd*(far-46), -200), (sd*far, -150), (sd*(far-34), 40), (sd*far, 124), (sd*(far-60), 172), (sd*8, 180)]
        pts = ring+edge
        # a board with a bite out of it: cut as a fan of planks, since `solid` wants outlines that see their middle
        for (i0, i1), (o0, o1) in zip(((0, 2), (2, 4), (4, 6)), ((6, 4), (4, 2), (2, 0))):
            out_ = [edge[k] for k in range(o0, o1-1, -1)]
            in_ = [ring[k] for k in range(i1, i0-1, -1)]
            g.solid(ink, [(x, Y-.06*abs(x)+14*(sd > 0), z) for x, z in out_+in_], b, thick=58, bevel=7, rim="umber", whole=True)
    for z in (-166, 122):
        g.solid("graved", [(-66, Y+32, z-20), (70, Y+32, z-20), (70, Y+32, z+20), (-66, Y+32, z+20)], b, thick=12, bevel=3, rim="steel", whole=True)
    for i in range(6):
        y = Y-66-i*62
        flat = i % 2
        ring = [((26 if flat else 8)*math.cos(t), 42*math.sin(t), (8 if flat else 26)*math.cos(t)) for t in np.linspace(0, math.tau, 8, False)]
        g.solid("plate", [(372+x, y+v, 120+z) for x, v, z in ring], b, thick=17, bevel=0, whole=True)
    g.build("thrall_stock")

    g = Garment("cloak_heir_ragged")  # the poacher wears what he took: a shaggy pelt over the shoulders, two hares at the hip
    feathers(g, ["hide", "umber", "strap", "char"], 11, 91, 270, 92, reach=(118, 300), lift=-10, droop=.5)
    feathers(g, ["strap", "hide", "umber", "char"], 9, 92, 170, 84, reach=(108, 226), lift=18, droop=.4)
    collar(g, "hide", None, [(1462, 190, 160, -24, 4), (1512, 172, 148, -18, 12), (1548, 148, 132, -12, 12)], 0, "umber")
    hip = g.rig(hips=np.full(1, .8), upperleg_l=np.full(1, .2))
    belt(g, "strap", 985, 24, 14)
    for x, z, y, k, ink in ((188, 168, 966, 1.1, "tan"), (98, 226, 944, .95, "sack")):
        def at(u, v, o=0):
            return (x+u*k, y+v*k, z+o)
        g.solid(ink, [at(-13, 0), at(13, 0), at(34, -70), at(44, -150), at(34, -226), at(0, -250), at(-34, -226), at(-44, -150), at(-34, -70)], hip, thick=52, bevel=14, bow=10, whole=True)
        g.solid(ink, [at(-24, -236), at(24, -236), at(27, -282), at(0, -318), at(-27, -282)], hip, thick=44, bevel=10, whole=True)
        for sd in SIDES:  # ears, hanging
            g.solid("hide", [at(sd*4, -296), at(sd*22, -288), at(sd*36, -372), at(sd*22, -392), at(sd*9, -350)], hip, thick=10, bevel=0, whole=True)
            g.solid("old", [at(sd*6, 30), at(sd*18, 30), at(sd*22, -44), at(sd*8, -44)], hip, thick=14, bevel=3, whole=True)
    g.build("poacher_catch")


def dyed():
    """Existing pieces in the colours of a rank: the shawl on the breast and the trousers, their knees in leather."""
    for name, src, inks in (("neck_ash_moss", "neck_pilgrim", {"cloth_oxblood": ("cloth_oxblood", "ochre")}),
                            ("neck_ash_night", "neck_pilgrim", {"cloth_oxblood": ("cloth_oxblood", "night")}),
                            ("neck_ash_wine", "neck_pilgrim", {"cloth_oxblood": ("cloth_oxblood", "wine")}),
                            ("legs_ash_soot", "legs_heir_trousers", {"cloth_navy": ("trouser", "char"), "steel": ("knee", "ash")}),
                            ("legs_ash_scout", "legs_heir_trousers", {"cloth_navy": ("trouser", "olive"), "steel": ("knee", "hide")}),
                            ("legs_ash_night", "legs_heir_trousers", {"cloth_navy": ("trouser", "night"), "steel": ("knee", "ash")})):
        p = Part(src)
        for mat, (called, ink) in inks.items():
            p.mat(mat)
            p.swatch(mat, material(called, INK[ink]))
        p.save(name)
        rows_like[name] = src
    for name, ink in (("hands_ash_gloves", "char"),):  # the same gloves on narrower hands: mitts made a dangerous figure look like a toy
        p = Part("hands_heir_gloves")
        def slim(v):
            k = np.clip((abs(v[:, 0])-.752)/.03, 0, 1)*.17
            v[:, 1] -= (v[:, 1]-1.412)*k
            v[:, 2] -= (v[:, 2]+.066)*k
        p.deform(slim)
        p.swatch("leather", material("glove", INK[ink]))
        p.save(name)
        rows_like[name] = "hands_heir_gloves"
    boots("feet_ash_boots", "char", "umber", "soot", "steel")
    boots("feet_ash_scout", "hide", "strap", "hide", "tan", 350)
    boots("feet_ash_noble", "shroud", "raven", "shroud", "gold", 350)


rows_like = {}


def main(check):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    for make in (ashen_blade, veiled_scout, knife_bearer, blacksteel, exiled_noble, hollow_assassin, shoulders, hoods, dyed, sets, trophies, marks, foes):
        make()
    path = ROOT/"mod_manifest.json"
    manifest = json.loads(path.read_bytes())
    rows = {r["file"][:-4]: r for r in manifest["pieces"]}
    total = 0
    for dest, blob in outputs.items():
        publish(dest, blob, check)
        name = dest.stem[4:]
        slot = "skirt" if name.startswith("skirt_") else "cloak" if name.startswith("mantle_") else "lineage"
        row = dict(rows[rows_like[name]]) if name in rows_like else dict(slot=slot, hides_slots=[], hides_regions=[])
        row["file"] = name+".glb"
        rows[name] = row
        total += len(blob)
        p = Part(name)
        tris = sum(p.array(a["indices"]).size for a in p.parts)//3
        for a in p.parts:
            assert np.isfinite(p.array(a["attributes"]["POSITION"])).all() and np.isfinite(p.array(a["attributes"]["NORMAL"])).all(), name
            assert np.allclose(p.array(a["attributes"]["WEIGHTS_0"]).sum(1), 1, atol=.002), name
        print(f"{name:22} {len(blob)//1024:4} KB {tris:5} triangles")
    for outfit, off, on in (("bandit", None, "bandit_takings"), ("guardian3", "back_boss_mane", "boar_graves"),
                            ("thrall", None, "thrall_stock"), ("poacher", None, "poacher_catch")):
        worn = manifest["outfits"][outfit]["pieces"]
        if off in worn:
            worn.remove(off)
        if on not in worn:
            worn.append(on)
    # Out of the arena's blue: a thief in brown and grey is seen against it.
    manifest["outfits"]["bandit"]["dyes"].update({"cloth_navy": "4A4038", "cloth_slate": "5E5548", "cloth_soot": "2C2A2C"})
    manifest["pieces"] = list(rows.values())
    data = (json.dumps(manifest, ensure_ascii=False, separators=(",", ":"))+"\n").encode()
    publish(path, data, check)
    print(f"HOLLOW {len(outputs)} pieces, {total//1024} KB, {'verified' if check else 'made'}")


if __name__ == "__main__":
    main("--check" in sys.argv)
