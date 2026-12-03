// Shared measuring code for the Stage 0 memory and performance audit (docs/audit/MEMORY.md).
//
//   const { runPage } = require('./lib.js');
//   const r = await runPage({ site: '/path/to/site', args: ['--perflog'], viewport: '817x645', dpr: 1, quality: 'full',
//                             until: (lines) => ..., maxSeconds: 120 });
//
// Not run on its own: memory_matrix.js, load_split.js and stutter.js use it. What it adds to tools/check.js:
//  - serves any site directory (the repo root, or a scratch site made by tools/audit/site.py);
//  - an init script that wraps, before the engine starts, WebGL2 (every buffer, texture and renderbuffer allocation, shader
//    compile and link, draw call), AudioContext (decoded buffers), WebAssembly (compile and instantiate times), console
//    (every line with the page clock) and requestAnimationFrame (the cost of each frame and what GL work it carried);
//  - the dlmalloc reader from tools/check.js (bytes in use in the wasm heap), copied here because check.js runs on require;
//  - Chromium process memory (Pss) from /proc, as check.js does.
// The page-side numbers are the browser's view; the engine's own monitors (Godot's `Performance` counters) come from the
// game's `--perflog` lines (PERFLOG ... tex= vid= buf= heap= draw= obj= prim= nodes=), which this file parses.
const http = require('http');
const fs = require('fs');
const path = require('path');

let chromium;
try { ({ chromium } = require('playwright')); } catch (e) { console.error('needs Playwright with Chromium'); process.exit(2); }

const ROOT = path.resolve(__dirname, '..', '..');
const GL = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
const MEMFLAGS = ['--enable-precise-memory-info', '--js-flags=--expose-gc'];
const AUDIO_ON = ['--autoplay-policy=no-user-gesture-required'];
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };

// ---------------------------------------------------------------- static server

function startStatic(site) {
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(site, path.normalize(rel));
    if (!file.startsWith(site) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
    const type = TYPES[path.extname(file)] || 'application/octet-stream';
    if (path.basename(file) === 'index.html') {
      const args = url.searchParams.getAll('arg');
      let html = fs.readFileSync(file, 'utf8');
      if (args.length) html = html.replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
      res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-store' }).end(html);
      return;
    }
    res.writeHead(200, { 'Content-Type': type });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve({
    url: `http://127.0.0.1:${server.address().port}`, close: () => server.close(),
  })));
}

// ---------------------------------------------------------------- dlmalloc reader (copied from tools/check.js)

let _gmAddr;
function dlmallocStateAddr() {
  if (_gmAddr !== undefined) return _gmAddr;
  _gmAddr = null;
  try {
    const b = Buffer.concat(['part0.wasm', 'part1.wasm', 'part2.wasm'].map((f) => fs.readFileSync(path.join(ROOT, f))));
    let p = 8;
    const u = () => { let r = 0, s = 0, x; do { x = b[p++]; r += (x & 0x7f) * 2 ** s; s += 7; } while (x & 0x80); return r; };
    const sl = () => { let r = 0, s = 0, x; do { x = b[p++]; r |= (x & 0x7f) << s; s += 7; } while (x & 0x80); if (s < 32 && (x & 0x40)) r |= -1 << s; return r; };
    let nimp = 0, mallocIx = -1, code = -1;
    while (p < b.length) {
      const id = b[p++]; const len = u(); const st = p;
      if (id === 2) {
        const n = u();
        for (let i = 0; i < n; i++) {
          for (let t = 0; t < 2; t++) { const l = u(); p += l; }
          const k = b[p++];
          if (k === 0) { u(); nimp++; } else if (k === 1) { p++; const f = u(); u(); if (f & 1) u(); } else if (k === 2) { const f = u(); u(); if (f & 1) u(); } else if (k === 3) p += 2;
        }
      } else if (id === 7) {
        const n = u();
        for (let i = 0; i < n; i++) { const l = u(); const nm = b.toString('latin1', p, p + l); p += l; const k = b[p++]; const ix = u(); if (k === 0 && nm === 'malloc') mallocIx = ix; }
      } else if (id === 10) code = st;
      p = st + len;
    }
    if (mallocIx < 0 || code < 0) return _gmAddr;
    p = code;
    const n = u();
    for (let i = 0; i < n; i++) {
      const sz = u(); const st = p;
      if (i === mallocIx - nimp) {
        const nl = u(); for (let j = 0; j < nl; j++) { u(); p++; }
        for (let k = 0; k < 200 && p < st + sz; k++) {
          const op = b[p++];
          if (op === 0x41) { const v = sl(); if (b[p] === 0x28 && v > 1024) { _gmAddr = v; break; } }
          else if (op >= 0x20 && op <= 0x24) u();
          else if (op >= 0x02 && op <= 0x04) { if (b[p] === 0x40 || b[p] >= 0x7b) p++; else sl(); }
          else if (op === 0x0c || op === 0x0d) u();
          else if (op >= 0x28 && op <= 0x3e) { u(); u(); }
          else if (op >= 0x45 && op <= 0xc4) { /* no immediates */ }
          else break;
        }
        break;
      }
      p = st + sz;
    }
  } catch (e) { /* columns read null */ }
  return _gmAddr;
}

// ---------------------------------------------------------------- init script (runs in the page before anything else)

function instrument(gmAddr) {
  const A = window.__audit = { frames: [], all: [], grows: [], log: [], wasm: [], audio: { bytes: 0, n: 0, buffers: [], refs: [] }, fr: { n: 0, sum: 0, max: 0, bins: {} }, dur: { n: 0, sum: 0, max: 0, bins: {} } };
  const now = () => performance.now();
  // ---- console: every line with the page clock
  for (const k of ['log', 'info', 'warn', 'error']) {
    const o = console[k];
    console[k] = function () {
      try { if (A.log.length < 60000) A.log.push([now(), k, Array.prototype.map.call(arguments, String).join(' ').slice(0, 400)]); } catch (e) { /* ignore */ }
      return o.apply(this, arguments);
    };
  }
  // ---- WebAssembly compile / instantiate times, and the memory object (for the heap size and dlmalloc)
  let mem = null;
  try {
    const P = WebAssembly.Memory.prototype, d = Object.getOwnPropertyDescriptor(P, 'buffer');
    if (d && d.get) Object.defineProperty(P, 'buffer', { configurable: true, get() { mem = this; return d.get.call(this); } });
    const og = P.grow; P.grow = function () { mem = this; const t0 = now(); const before = d && d.get ? d.get.call(this).byteLength : 0; const r = og.apply(this, arguments); A.grows.push([t0, now() - t0, before, d && d.get ? d.get.call(this).byteLength : 0]); return r; };
  } catch (e) { /* ignore */ }
  for (const name of ['compile', 'instantiate', 'compileStreaming', 'instantiateStreaming']) {
    const o = WebAssembly[name];
    if (!o) continue;
    WebAssembly[name] = function () {
      const t = now();
      const r = o.apply(this, arguments);
      return Promise.resolve(r).then((v) => { A.wasm.push([name, t, now()]); return v; });
    };
  }
  // ---- audio
  try {
    const B = window.BaseAudioContext && window.BaseAudioContext.prototype;
    if (B) {
      const dec = B.decodeAudioData;
      B.decodeAudioData = function () {
        const r = dec.apply(this, arguments);
        if (r && r.then) r.then((b) => { A.audio.n++; const by = b.length * b.numberOfChannels * 4; A.audio.bytes += by; A.audio.buffers.push([b.duration, b.numberOfChannels, b.sampleRate, by]); A.audio.refs.push([new WeakRef(b), by, b.duration, b.sampleRate]); }).catch(() => {});
        return r;
      };
      const cb = B.createBuffer;
      B.createBuffer = function (ch, len) { const b = cb.apply(this, arguments); A.audio.n++; A.audio.bytes += ch * len * 4; A.audio.buffers.push([len / (arguments[2] || 44100), ch, arguments[2], ch * len * 4]); A.audio.refs.push([new WeakRef(b), ch * len * 4, len / (arguments[2] || 44100), arguments[2]]); return b; };
    }
  } catch (e) { /* ignore */ }
  // ---- WebGL2
  const G = A.gl = { buf: new Map(), tex: new Map(), rbo: new Map(), progs: new Set(), links: 0, linkMs: 0, compileMs: 0, shaders: 0, paramMs: 0, useMs: 0,
    draws: 0, bufBytes: 0, texBytes: 0, texMs: 0, bufMs: 0, ctxs: 0, drawFrame: 0 };
  const BPP = { 32856: 4, 32849: 3, 33321: 1, 33323: 2, 6408: 4, 6407: 3, 6409: 1, 6410: 2, 6406: 1, 35907: 4, 35905: 3, 34842: 8, 34843: 6, 33327: 4, 33325: 2,
    34836: 16, 34837: 12, 33328: 8, 33326: 4, 35898: 4, 32857: 4, 36194: 2, 32854: 2, 32855: 2, 33189: 2, 33190: 4, 36012: 4, 35056: 4, 36013: 8, 36168: 1, 35901: 4,
    33322: 2, 33324: 4, 33334: 1, 36220: 4, 36232: 4, 36238: 4 };
  // compressed: bytes per 4x4 block
  const BLOCK = { 33776: 8, 33777: 8, 33778: 16, 33779: 16, 35916: 8, 35917: 8, 35918: 16, 35919: 16, 37492: 8, 37493: 8, 37494: 16, 37495: 16, 37496: 16, 37497: 16, 36283: 8, 36284: 8, 36285: 16, 36286: 16, 36492: 16, 36493: 16, 36494: 16, 36495: 16 };
  const bytesFor = (ifmt, w, h) => {
    if (BLOCK[ifmt]) return Math.ceil(w / 4) * Math.ceil(h / 4) * BLOCK[ifmt];
    return w * h * (BPP[ifmt] || 4);
  };
  const GLC = { ARRAY: 34962, ELEMENT: 34963, UNIFORM: 35345 };
  const bound = {};
  let boundEl0 = null, curVao = null, unit = 0;
  const vaoEl = new Map();
  const boundTex = []; // unit -> {target: tex}
  let boundRbo = null;
  const wrap = (proto, name, fn) => { const o = proto[name]; if (typeof o !== 'function') return; proto[name] = function () { return fn.call(this, o, arguments); }; };
  const hook = (P) => {
    wrap(P, 'getContext', null);
  };
  void hook;
  const P = window.WebGL2RenderingContext && window.WebGL2RenderingContext.prototype;
  if (P) {
    wrap(P, 'createBuffer', function (o, a) { const b = o.apply(this, a); G.buf.set(b, { t: 0, u: 0, size: 0 }); return b; });
    wrap(P, 'deleteBuffer', function (o, a) { G.buf.delete(a[0]); return o.apply(this, a); });
    wrap(P, 'bindBuffer', function (o, a) {
      if (a[0] === GLC.ELEMENT) { if (curVao) vaoEl.set(curVao, a[1]); else boundEl0 = a[1]; } else bound[a[0]] = a[1];
      return o.apply(this, a);
    });
    wrap(P, 'bindVertexArray', function (o, a) { curVao = a[0]; return o.apply(this, a); });
    wrap(P, 'deleteVertexArray', function (o, a) { vaoEl.delete(a[0]); return o.apply(this, a); });
    wrap(P, 'bufferData', function (o, a) {
      const t0 = now();
      const r = o.apply(this, a);
      G.bufMs += now() - t0;
      const target = a[0];
      const b = target === GLC.ELEMENT ? (curVao ? vaoEl.get(curVao) : boundEl0) : bound[target];
      let size = 0;
      const d = a[1];
      if (typeof d === 'number') size = d;
      else if (d && d.byteLength !== undefined) {
        const bpe = d.BYTES_PER_ELEMENT || 1;
        size = a.length >= 5 ? (a[4] ? a[4] * bpe : d.byteLength - (a[3] || 0) * bpe) : d.byteLength;
      }
      G.bufBytes += size;
      const rec = b && G.buf.get(b);
      if (rec) { rec.t = target; rec.u = a[2]; rec.size = size; }
      return r;
    });
    wrap(P, 'createTexture', function (o, a) { const t = o.apply(this, a); G.tex.set(t, { target: 0, lv: new Map(), fmt: 0, w: 0, h: 0 }); return t; });
    wrap(P, 'deleteTexture', function (o, a) { G.tex.delete(a[0]); return o.apply(this, a); });
    wrap(P, 'activeTexture', function (o, a) { unit = a[0] - 33984; return o.apply(this, a); });
    wrap(P, 'bindTexture', function (o, a) { (boundTex[unit] = boundTex[unit] || {})[a[0]] = a[1]; return o.apply(this, a); });
    const curTex = (target) => { const u = boundTex[unit]; const t = u && u[target]; return t ? G.tex.get(t) : null; };
    const cubeFace = (t) => t >= 34069 && t <= 34074;
    wrap(P, 'texStorage2D', function (o, a) {
      const t0 = now(); const r = o.apply(this, a); G.texMs += now() - t0;
      const rec = curTex(a[0] === 34067 ? 34067 : a[0]);
      if (rec) {
        rec.target = a[0]; rec.fmt = a[2]; rec.w = a[3]; rec.h = a[4]; rec.lv.clear();
        let w = a[3], h = a[4], total = 0;
        for (let l = 0; l < a[1]; l++) { total += bytesFor(a[2], Math.max(1, w), Math.max(1, h)); w >>= 1; h >>= 1; }
        rec.lv.set(0, total * (a[0] === 34067 ? 6 : 1)); G.texBytes += total;
      }
      return r;
    });
    wrap(P, 'texStorage3D', function (o, a) {
      const r = o.apply(this, a);
      const rec = curTex(a[0]);
      if (rec) { rec.target = a[0]; rec.fmt = a[2]; rec.w = a[3]; rec.h = a[4]; let w = a[3], h = a[4], total = 0; for (let l = 0; l < a[1]; l++) { total += bytesFor(a[2], Math.max(1, w), Math.max(1, h)) * a[5]; w >>= 1; h >>= 1; } rec.lv.set(0, total); }
      return r;
    });
    wrap(P, 'texImage2D', function (o, a) {
      const t0 = now(); const r = o.apply(this, a); const dt = now() - t0; G.texMs += dt;
      const target = a[0];
      const rec = curTex(cubeFace(target) ? 34067 : target);
      if (rec) {
        let w, h, ifmt = a[2];
        if (a.length >= 9) { w = a[3]; h = a[4]; } else { const src = a[5]; w = src && (src.width || src.videoWidth) || 0; h = src && (src.height || src.videoHeight) || 0; }
        rec.target = cubeFace(target) ? 34067 : target;
        if (a[1] === 0) { rec.fmt = ifmt; rec.w = w; rec.h = h; }
        const key = cubeFace(target) ? a[1] * 8 + (target - 34069) : a[1];
        rec.lv.set(key, bytesFor(ifmt, w, h));
        G.texBytes += bytesFor(ifmt, w, h);
      }
      return r;
    });
    wrap(P, 'compressedTexImage2D', function (o, a) {
      const t0 = now(); const r = o.apply(this, a); G.texMs += now() - t0;
      const target = a[0];
      const rec = curTex(cubeFace(target) ? 34067 : target);
      if (rec) {
        const by = typeof a[6] === 'number' && a.length === 7 ? a[6] : (a[6] && a[6].byteLength) || bytesFor(a[2], a[3], a[4]);
        if (a[1] === 0) { rec.fmt = a[2]; rec.w = a[3]; rec.h = a[4]; }
        rec.target = target; rec.lv.set(a[1] * 8 + (cubeFace(target) ? target - 34069 : 0), by); G.texBytes += by;
      }
      return r;
    });
    wrap(P, 'texImage3D', function (o, a) {
      const r = o.apply(this, a);
      const rec = curTex(a[0]);
      if (rec) { rec.target = a[0]; rec.fmt = a[2]; rec.w = a[3]; rec.h = a[4]; rec.lv.set(a[1], bytesFor(a[2], a[3], a[4]) * a[5]); }
      return r;
    });
    wrap(P, 'texSubImage2D', function (o, a) { const t0 = now(); const r = o.apply(this, a); G.texMs += now() - t0; return r; });
    wrap(P, 'generateMipmap', function (o, a) {
      const r = o.apply(this, a);
      const rec = curTex(a[0]);
      if (rec && rec.lv.has(0)) { const base = rec.lv.get(0); let add = 0, w = rec.w, h = rec.h, l = 1; while (w > 1 || h > 1) { w = Math.max(1, w >> 1); h = Math.max(1, h >> 1); add += bytesFor(rec.fmt, w, h); l++; } rec.lv.set(1, add * (a[0] === 34067 ? 6 : 1)); G.texBytes += add; void base; }
      return r;
    });
    wrap(P, 'createRenderbuffer', function (o, a) { const r = o.apply(this, a); G.rbo.set(r, { size: 0, w: 0, h: 0, fmt: 0, s: 0 }); return r; });
    wrap(P, 'deleteRenderbuffer', function (o, a) { G.rbo.delete(a[0]); return o.apply(this, a); });
    wrap(P, 'bindRenderbuffer', function (o, a) { boundRbo = a[1]; return o.apply(this, a); });
    wrap(P, 'renderbufferStorage', function (o, a) { const r = o.apply(this, a); const rec = G.rbo.get(boundRbo); if (rec) { rec.fmt = a[1]; rec.w = a[2]; rec.h = a[3]; rec.s = 1; rec.size = bytesFor(a[1], a[2], a[3]); } return r; });
    wrap(P, 'renderbufferStorageMultisample', function (o, a) { const r = o.apply(this, a); const rec = G.rbo.get(boundRbo); if (rec) { rec.fmt = a[2]; rec.w = a[3]; rec.h = a[4]; rec.s = a[1]; rec.size = bytesFor(a[2], a[3], a[4]) * Math.max(1, a[1]); } return r; });
    wrap(P, 'compileShader', function (o, a) { const t0 = now(); const r = o.apply(this, a); G.compileMs += now() - t0; G.shaders++; return r; });
    wrap(P, 'linkProgram', function (o, a) { const t0 = now(); const r = o.apply(this, a); G.linkMs += now() - t0; G.links++; G.progs.add(a[0]); return r; });
    wrap(P, 'getProgramParameter', function (o, a) { const t0 = now(); const r = o.apply(this, a); G.paramMs += now() - t0; return r; });
    wrap(P, 'getShaderParameter', function (o, a) { const t0 = now(); const r = o.apply(this, a); G.paramMs += now() - t0; return r; });
    wrap(P, 'deleteProgram', function (o, a) { G.progs.delete(a[0]); return o.apply(this, a); });
    for (const n of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) wrap(P, n, function (o, a) { G.draws++; G.drawFrame++; return o.apply(this, a); });
  }
  // ---- frames: the cost of each requestAnimationFrame callback (the engine's whole frame, wasm and GL calls) and the gap between them
  const raf = window.requestAnimationFrame.bind(window);
  let last = 0;
  const snap = () => [G.links, G.linkMs, G.compileMs, G.paramMs, G.bufBytes, G.texBytes, G.texMs, G.bufMs, G.drawFrame];
  const bin = (h, v) => { const k = v < 10 ? '<10' : v < 20 ? '10-20' : v < 33 ? '20-33' : v < 50 ? '33-50' : v < 100 ? '50-100' : v < 200 ? '100-200' : '200+'; h.bins[k] = (h.bins[k] || 0) + 1; h.n++; h.sum += v; if (v > h.max) h.max = v; };
  window.requestAnimationFrame = function (cb) {
    return raf(function (ts) {
      const t0 = now();
      const s0 = snap();
      G.drawFrame = 0;
      try { cb(ts); } finally {
        const t1 = now();
        const s1 = snap();
        const gap = last ? t0 - last : 0;
        last = t0;
        const dur = t1 - t0;
        if (A.counting) { bin(A.fr, gap); bin(A.dur, dur); }
        if (A.recordAll && A.all.length < 200000) A.all.push([t0, gap, dur, s1[0] - s0[0], s1[1] - s0[1] + (s1[3] - s0[3]), s1[5] - s0[5]]);
        if (A.frameLog && (dur > (A.longMs || 30) || gap > (A.gapMs || 80)) && A.frames.length < 4000) {
          A.frames.push({ t: t0, gap, dur, links: s1[0] - s0[0], linkMs: s1[1] - s0[1], compMs: s1[2] - s0[2], paramMs: s1[3] - s0[3], bufB: s1[4] - s0[4], texB: s1[5] - s0[5], texMs: s1[6] - s0[6], bufMs: s1[7] - s0[7], draws: s1[8] });
        }
      }
    });
  };
  // ---- dlmalloc reader (see tools/check.js)
  const gm = gmAddr;
  window.__agm = function () {
    try {
      if (!mem || !gm) return null;
      const H = new Uint32Array(mem.buffer), L = H.length * 4;
      const at = (a) => H[a >>> 2];
      const topsize = at(gm + 12), least = at(gm + 16), top = at(gm + 24), footprint = at(gm + 432);
      if (!top || top < least || top >= L || footprint > L) return null;
      let mfree = topsize + 40;
      for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
        const base = at(s), size = at(s + 4);
        if (!base) break;
        let q = base + ((8 - ((base + 8) & 7)) & 7);
        while (q >= base && q < base + size && q !== top) {
          const head = at(q + 4);
          if (head === 7) break;
          const sz = head & ~7;
          if (sz < 16) return null;
          if (!(head & 2)) mfree += sz;
          q += sz;
        }
      }
      return { mfp: footprint, mused: footprint - mfree, mfree };
    } catch (e) { return null; }
  };
  // ---- the reading
  const CLS = (b) => {
    if (b.t === 34963) return 'index';
    if (b.t === 34962) return b.u === 35044 ? 'vertex_static' : 'vertex_dynamic';
    if (b.t === 35345) return 'uniform';
    return 'other';
  };
  A.read = function () {
    try { if (window.gc) { window.gc(); window.gc(); } } catch (e) { /* ignore */ }
    let liveBy = 0, liveN = 0; const live = [];
    for (const r of A.audio.refs) { if (r[0].deref()) { liveBy += r[1]; liveN++; live.push([+r[2].toFixed(2), r[3], r[1]]); } }
    const out = { heap: mem ? mem.buffer.byteLength : null, gl: {}, audio: { bytes: A.audio.bytes, n: A.audio.n, live_bytes: liveBy, live_n: liveN, live } };
    out.malloc = window.__agm();
    const cls = {};
    let nb = 0;
    for (const b of G.buf.values()) { if (!b.size) continue; const c = CLS(b); cls[c] = (cls[c] || 0) + b.size; nb++; }
    out.gl.buffers = cls; out.gl.buffer_count = nb;
    let texTotal = 0, ntex = 0;
    const tops = [];
    for (const t of G.tex.values()) {
      let by = 0; for (const v of t.lv.values()) by += v;
      if (!by) continue;
      texTotal += by; ntex++;
      tops.push([by, t.target, t.fmt, t.w, t.h]);
    }
    tops.sort((x, y) => y[0] - x[0]);
    out.gl.textures = texTotal; out.gl.texture_count = ntex; out.gl.top_textures = tops.slice(0, 30);
    let rb = 0; for (const r of G.rbo.values()) rb += r.size;
    out.gl.renderbuffers = rb;
    out.gl.programs = G.progs.size; out.gl.links = G.links; out.gl.linkMs = G.linkMs; out.gl.compileMs = G.compileMs; out.gl.paramMs = G.paramMs; out.gl.shaders = G.shaders;
    out.gl.draws_total = G.draws;
    const c = document.getElementById('canvas');
    out.canvas = c ? [c.width, c.height] : null;
    out.dpr = window.__ag && window.__ag.dpr ? window.__ag.dpr() : window.devicePixelRatio;
    try { if (window.gc) window.gc(); const m = performance.memory; out.js = m ? [m.usedJSHeapSize, m.totalJSHeapSize] : null; } catch (e) { out.js = null; }
    return out;
  };
}

// ---------------------------------------------------------------- Chromium process memory (Pss) by type, from /proc (Linux)

function chromeMemory() {
  const out = {};
  try {
    const kids = {};
    for (const d of fs.readdirSync('/proc')) {
      if (!/^\d+$/.test(d)) continue;
      try {
        const st = fs.readFileSync(`/proc/${d}/stat`, 'utf8');
        const ppid = Number(st.slice(st.lastIndexOf(')') + 2).split(' ')[1]);
        (kids[ppid] = kids[ppid] || []).push(Number(d));
      } catch (e) { /* gone */ }
    }
    const stack = [process.pid];
    while (stack.length) {
      const p = stack.pop();
      for (const k of kids[p] || []) {
        stack.push(k);
        try {
          const cmd = fs.readFileSync(`/proc/${k}/cmdline`, 'utf8');
          if (!/chrom/i.test(cmd)) continue;
          const m = /--type=([\w-]+)/.exec(cmd);
          const type = m ? m[1] : 'browser';
          const pss = /^Pss:\s+(\d+) kB/m.exec(fs.readFileSync(`/proc/${k}/smaps_rollup`, 'utf8'));
          if (pss) out[type] = (out[type] || 0) + Number(pss[1]) * 1024;
        } catch (e) { /* gone */ }
      }
    }
  } catch (e) { /* not Linux */ }
  return out;
}

// ---------------------------------------------------------------- PERFLOG parsing

function perfRows(lines) {
  const rows = [];
  for (const l of lines) {
    if (!l.startsWith('PERFLOG ')) continue;
    const kv = {};
    for (const part of l.slice(8).split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
    }
    rows.push(kv);
  }
  return rows;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------------------------------------------------------------- one page

/**
 * Load a site in a fresh headless Chromium and take readings.
 * opts: site (dir, default the repo root), args (game user args), quality ('full'|'safe'|''), viewport 'WxH', dpr,
 *   until(lines, rows) -> true when the scene is steady, settleS (more seconds after `until`), maxSeconds,
 *   frameLog (bool: log long frames from the start), longMs/gapMs thresholds, onReady(page, ctx) hook after `until`,
 *   audio (bool, default true), relay (default a dead one so nothing reaches the public relays).
 * Returns { lines (console text), clog (page clock), rows (PERFLOG), reading (page-side), pss, errors, secs, frames, nav }.
 */
async function runPage(o) {
  const site = o.site || ROOT;
  const srv = await startStatic(site);
  const [VW, VH] = (o.viewport || '817x645').split('x').map(Number);
  const browser = await chromium.launch({ args: [...GL, ...MEMFLAGS, ...(o.audio === false ? [] : AUDIO_ON), ...(o.chromeArgs || [])] });
  const res = { lines: [], errors: [], rows: [] };
  try {
    const page = await browser.newPage({ viewport: { width: VW, height: VH }, deviceScaleFactor: o.dpr || 1 });
    page.on('pageerror', (e) => res.errors.push(String(e).slice(0, 400)));
    page.on('crash', () => res.errors.push('page crashed'));
    page.on('console', (m) => {
      const text = m.text();
      res.lines.push(text);
      if (/^WebSocket connection to|^Blocked call to navigator\.vibrate|^The AudioContext/.test(text)) return;
      if ((m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(text)) && !/Could not load global script cache|get_global_class_list/.test(text)) res.errors.push(text.slice(0, 400));
    });
    await page.addInitScript(instrument, dlmallocStateAddr());
    if (o.init) await page.addInitScript(typeof o.init === 'string' ? { content: o.init } : o.init);
    const q = new URLSearchParams();
    q.set('relay', o.relay || 'ws://127.0.0.1:9');
    if (o.quality) q.set('quality', o.quality);
    if (o.perf) q.set('perf', '1');
    for (const a of o.args || []) q.append('arg', a);
    const t0 = Date.now();
    if (o.cdp) { const c = await page.context().newCDPSession(page); await o.cdp(c); }
    await page.goto(`${srv.url}/index.html?${q}`);
    if (o.frameLog) await page.evaluate((v) => { const A = window.__audit; A.frameLog = true; A.counting = true; A.recordAll = true; if (v) { A.longMs = v.longMs; A.gapMs = v.gapMs; } }, { longMs: o.longMs, gapMs: o.gapMs });
    const end = t0 + (o.maxSeconds || 120) * 1000;
    let ok = false;
    while (Date.now() < end) {
      await sleep(500);
      if (res.errors.length && !o.keepGoing) break;
      res.rows = perfRows(res.lines);
      if (o.until(res.lines, res.rows)) { ok = true; break; }
    }
    res.ok = ok;
    if (ok && o.settleS) await sleep(o.settleS * 1000);
    if (ok && o.onReady) await o.onReady(page, res);
    res.rows = perfRows(res.lines);
    res.secs = (Date.now() - t0) / 1000;
    res.pss = chromeMemory();
    try {
      res.reading = await page.evaluate(() => window.__audit.read());
      res.clog = await page.evaluate(() => window.__audit.log.map((x) => x.slice()));
      res.frames = await page.evaluate(() => ({ frames: window.__audit.frames, all: window.__audit.all, fr: window.__audit.fr, dur: window.__audit.dur }));
      res.wasm = await page.evaluate(() => window.__audit.wasm);
      res.grows = await page.evaluate(() => window.__audit.grows);
      res.nav = await page.evaluate(() => {
        const n = performance.getEntriesByType('navigation')[0] || {};
        const r = performance.getEntriesByType('resource').map((e) => [e.name.split('/').pop().split('?')[0], Math.round(e.startTime), Math.round(e.responseEnd), e.transferSize, e.encodedBodySize, e.decodedBodySize]);
        return { dcl: n.domContentLoadedEventEnd, load: n.loadEventEnd, res: r };
      });
      res.audio = await page.evaluate(() => window.__audit.audio);
    } catch (e) { res.readError = String(e); }
    return res;
  } finally {
    await browser.close().catch(() => {});
    srv.close();
  }
}

module.exports = { runPage, perfRows, chromeMemory, startStatic, sleep, ROOT, GL, MEMFLAGS, AUDIO_ON };
