#!/usr/bin/env node
// The phone tier's lighter clothes: every models/mod_*.glb with about half its triangles, as models/low/mod_*.glb, and
// models/low/index.json, which names them (mj_figure.gd asks for the light one on phones only). A piece that would not
// get much lighter gets none. Run it after a piece is added or changed: `node tools/low_figures.mjs` (a few seconds;
// needs `cd tools && npm ci`). `--check` changes nothing and exits 1 when a light copy is missing or older than its piece.
// docs/PERF_BUDGET.md, "Lighter clothes on phones".
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const DIR = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'models');
const LOW = path.join(DIR, 'low');
const KEEP = Number(process.env.LOW_KEEP) || 0.45;  // the share of the triangles to aim for
const ERROR = Number(process.env.LOW_ERROR) || 0.03;  // how far a surface may move, as a share of the piece's size
const WORTH = 0.85;  // a light copy with more than this share of the vertices is not kept
const SIZE = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };
const ARRAY = { 5120: Int8Array, 5121: Uint8Array, 5122: Int16Array, 5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array };

const files = fs.readdirSync(DIR).filter((f) => /^mod_.*\.glb$/.test(f)).sort();
const hash = (b) => crypto.createHash('sha1').update(b).update(`${KEEP} ${ERROR}`).digest('hex').slice(0, 10);

function readGlb(b) {
  const n = b.readUInt32LE(12);
  const bin = 20 + n + 8;
  return { json: JSON.parse(b.toString('utf8', 20, 20 + n)), bin: b.subarray(bin, bin + b.readUInt32LE(20 + n)) };
}

/// An accessor's numbers, tightly packed; a sparse one (Blender writes some shapes so) is filled in.
function read(g, i) {
  const a = g.json.accessors[i];
  const T = ARRAY[a.componentType];
  const w = SIZE[a.type];
  const out = new T(a.count * w);
  const pick = (view, off, count, width, C) => {
    const v = g.json.bufferViews[view];
    const step = v.byteStride || width * C.BYTES_PER_ELEMENT;
    const got = new C(count * width);
    for (let k = 0; k < count; k++) {
      const at = (v.byteOffset || 0) + (off || 0) + k * step;
      got.set(new C(g.bin.buffer.slice(g.bin.byteOffset + at, g.bin.byteOffset + at + width * C.BYTES_PER_ELEMENT)), k * width);
    }
    return got;
  };
  if (a.bufferView !== undefined) out.set(pick(a.bufferView, a.byteOffset, a.count, w, T));
  if (a.sparse) {
    const ix = pick(a.sparse.indices.bufferView, a.sparse.indices.byteOffset, a.sparse.count, 1, ARRAY[a.sparse.indices.componentType]);
    const vs = pick(a.sparse.values.bufferView, a.sparse.values.byteOffset, a.sparse.count, w, T);
    ix.forEach((to, k) => out.set(vs.subarray(k * w, k * w + w), to * w));
  }
  return out;
}

function lighten(b, simp) {
  const g = readGlb(b);
  const j = g.json;
  const data = j.accessors.map(() => null);
  const verts = [0, 0];
  const done = new Set();
  for (const m of j.meshes || []) {
    for (const p of m.primitives) {
      if (p.indices === undefined || (p.mode !== undefined && p.mode !== 4)) return null;
      const all = [...Object.values(p.attributes), ...(p.targets || []).flatMap((t) => Object.values(t))];
      if ([p.indices, ...all].some((i) => done.has(i))) return null;  // shared between surfaces: left as it is
      const pos = read(g, p.attributes.POSITION);
      const count = pos.length / 3;
      const nor = p.attributes.NORMAL !== undefined ? read(g, p.attributes.NORMAL) : new Float32Array(count * 3);
      const col = p.attributes.COLOR_0 !== undefined ? j.accessors[p.attributes.COLOR_0] : null;
      const colv = col ? read(g, p.attributes.COLOR_0) : null;
      const cw = col ? SIZE[col.type] : 0;
      const full = col ? { 5121: 255, 5123: 65535, 5126: 1 }[col.componentType] : 1;
      const at = new Float32Array(count * 6);
      for (let v = 0; v < count; v++) {
        for (let k = 0; k < 3; k++) {
          at[v * 6 + k] = nor[v * 3 + k];
          at[v * 6 + 3 + k] = colv ? colv[v * cw + k] / full : 0;
        }
      }
      const idx = new Uint32Array(read(g, p.indices));
      const want = Math.max(12, Math.floor(idx.length * KEEP / 3)) * 3;
      const [ix] = simp.simplifyWithAttributes(idx, pos, 3, at, 6, [0.3, 0.3, 0.3, 1, 1, 1], null, Math.min(want, idx.length), ERROR, ['Permissive']);
      const map = new Map();
      const small = ix.map((v) => { if (!map.has(v)) map.set(v, map.size); return map.get(v); });
      verts[0] += count;
      verts[1] += map.size;
      for (const i of all) {
        const w = SIZE[j.accessors[i].type];
        const src = read(g, i);
        const out = new src.constructor(map.size * w);
        for (const [from, to] of map) out.set(src.subarray(from * w, from * w + w), to * w);
        data[i] = out;
        done.add(i);
      }
      data[p.indices] = map.size < 65535 ? new Uint16Array(small) : new Uint32Array(small);
      done.add(p.indices);
    }
  }
  if (verts[1] > verts[0] * WORTH) return null;
  // Written out afresh: one view an accessor (nothing else in these files uses the buffer).
  if ((j.images || []).length) return null;
  const views = [];
  const parts = [];
  let off = 0;
  j.accessors = j.accessors.map((a, i) => {
    const d = data[i] || read(g, i);
    const w = SIZE[a.type];
    const bytes = Buffer.from(d.buffer, d.byteOffset, d.byteLength);
    views.push({ buffer: 0, byteOffset: off, byteLength: bytes.length });
    const pad = Buffer.alloc((4 - (bytes.length % 4)) % 4);
    parts.push(bytes, pad);
    off += bytes.length + pad.length;
    const out = { ...a, bufferView: views.length - 1, count: d.length / w };
    delete out.byteOffset;
    delete out.sparse;
    if (d instanceof Uint16Array && a.type === 'SCALAR') out.componentType = 5123;
    if (a.min) {
      out.min = Array.from({ length: w }, (_, k) => { let x = Infinity; for (let v = k; v < d.length; v += w) x = Math.min(x, d[v]); return x; });
      out.max = Array.from({ length: w }, (_, k) => { let x = -Infinity; for (let v = k; v < d.length; v += w) x = Math.max(x, d[v]); return x; });
    }
    return out;
  });
  j.bufferViews = views;
  j.buffers = [{ byteLength: off }];
  let text = Buffer.from(JSON.stringify(j));
  text = Buffer.concat([text, Buffer.alloc((4 - (text.length % 4)) % 4, 0x20)]);
  const head = Buffer.alloc(20);
  head.write('glTF', 0);
  head.writeUInt32LE(2, 4);
  head.writeUInt32LE(20 + text.length + 8 + off, 8);
  head.writeUInt32LE(text.length, 12);
  head.writeUInt32LE(0x4e4f534a, 16);
  const bh = Buffer.alloc(8);
  bh.writeUInt32LE(off, 0);
  bh.writeUInt32LE(0x004e4942, 4);
  return { glb: Buffer.concat([head, text, bh, ...parts]), verts };
}

const at = path.join(LOW, 'index.json');
const old = fs.existsSync(at) ? JSON.parse(fs.readFileSync(at, 'utf8')) : {};
if (process.argv.includes('--check')) {
  const late = files.filter((f) => !old[f] || old[f].of !== hash(fs.readFileSync(path.join(DIR, f))));
  const gone = Object.keys(old).filter((f) => /^mod_/.test(f) && !files.includes(f));  // the weapons' are tools/low_weapons.py's
  console.log(late.length + gone.length ? `${late.length} pieces need a light copy, ${gone.length} are gone: run node tools/low_figures.mjs (${[...late, ...gone].slice(0, 8).join(', ')})` : `up to date: ${files.length} pieces`);
  process.exit(late.length + gone.length ? 1 : 0);
}
const { MeshoptSimplifier: simp } = await import('meshoptimizer');
await simp.ready;
fs.mkdirSync(LOW, { recursive: true });
const index = {};
for (const f of Object.keys(old)) if (!/^mod_/.test(f)) index[f] = old[f];  // the lighter weapons (tools/low_weapons.py) stay
const sum = [0, 0, 0, 0];
for (const f of files) {
  const b = fs.readFileSync(path.join(DIR, f));
  const got = lighten(b, simp);
  index[f] = { of: hash(b), low: got !== null };
  const to = path.join(LOW, f);
  if (got) fs.writeFileSync(to, got.glb);
  else if (fs.existsSync(to)) fs.unlinkSync(to);
  if (got) { sum[0] += got.verts[0]; sum[1] += got.verts[1]; sum[2]++; } else sum[3]++;
}
for (const f of Object.keys(old)) if (!index[f] && fs.existsSync(path.join(LOW, f))) fs.unlinkSync(path.join(LOW, f));
fs.writeFileSync(at, `${JSON.stringify(index, null, 1)}\n`);
console.log(`${sum[2]} light copies (${sum[0]} vertices to ${sum[1]}), ${sum[3]} pieces kept as they are`);
