#!/usr/bin/env node
// Stage 0 memory and load-time survey (docs/audit/PERF.md). Runs the built page in headless Chromium and reads,
// at each phase the game's survey bot reaches (`--soak=survey` in soak_bot.gd: title, village and six land biomes,
// a wild duel, the tower and a pack duel), every memory figure the page and the machine expose:
//   Godot monitors (textures, buffers, video, static, objects, nodes, draw calls, objects drawn, primitives),
//   wasm memory size and dlmalloc in-use/footprint (as tools/check.js perf-soak), JS heap after gc,
//   WebAudio buffers the engine created (counted at createBuffer: bytes made and bytes still alive after gc),
//   WebGL allocations seen at the GL calls (textures, buffers, renderbuffers, plus the canvas drawing buffer),
//   and Pss of the Chromium renderer, GPU and browser processes from /proc.
//
//   node tools/audit/perf_survey.js survey [--site=DIR] [--sizes=817x645@1,844x390@2] [--quality=full,safe] [--runs=1] [--out=FILE.json]
//   node tools/audit/perf_survey.js load   [--site=DIR] [--runs=3] [--out=FILE.json]      cold load to the title, plain page
//   node tools/audit/perf_survey.js idle   [--site=DIR] [--sizes=...] [--wait=40] [--out=...]   any page (e.g. the empty
//                                          baseline from tools/audit/stage_site.py) left to settle, then one reading
//
// --site defaults to the repo root. A staged site (another engine, or the baselines) is made by tools/audit/stage_site.py.
// Every client gets a local MQTT relay (aedes, from tools/node_modules) so nothing reaches the public brokers.
// Software WebGL (SwiftShader): GPU-side figures are what the browser asked for, not what a phone's driver keeps.
const http = require('http');
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.resolve(__dirname, '..', '..');
const { chromium } = require('playwright');

const argv = process.argv.slice(2);
const mode = argv[0] || 'survey';
const opt = (k, d) => { const a = argv.find((x) => x.startsWith(`--${k}=`)); return a ? a.slice(k.length + 3) : d; };
const SITE = path.resolve(opt('site', ROOT));
const SIZES = opt('sizes', '817x645@1').split(',').map((s) => { const [wh, d] = s.split('@'); const [w, h] = wh.split('x').map(Number); return { w, h, dpr: Number(d || 1) }; });
const QUALITIES = opt('quality', 'full').split(',');
const RUNS = Number(opt('runs', mode === 'load' ? 3 : 1));
const OUT = opt('out', '');
const WAIT = Number(opt('wait', 40));
const EXTRA_ARGS = opt('args', '').split(' ').filter(Boolean);
const TIMEOUT = Number(opt('timeout', 900));
// Size of the engine's wasm (the renderer keeps one copy of the module bytes in a mapping of this size, page-rounded).
const WASM_SIZE = (() => { let n = 0; for (const f of ['part0.wasm', 'part1.wasm', 'part2.wasm', 'index.wasm']) { try { n += fs.statSync(path.join(SITE, f)).size; } catch (e) { /* none */ } } return n; })();

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.pck': 'application/octet-stream' };

function startStatic(dir) {
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(dir, path.normalize(rel));
    if (!file.startsWith(dir) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
    const type = TYPES[path.extname(file)] || 'application/octet-stream';
    if (path.basename(file) === 'index.html') {
      const args = url.searchParams.getAll('arg');
      let html = fs.readFileSync(file, 'utf8');
      if (args.length) html = html.replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
      res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-store' }).end(html);
      return;
    }
    res.writeHead(200, { 'Content-Type': type, 'Content-Length': fs.statSync(file).size });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((r) => server.listen(0, '127.0.0.1', () => r({ url: `http://127.0.0.1:${server.address().port}`, close: () => server.close() })));
}

async function startRelay() {
  try {
    const { Aedes } = await import(path.join(ROOT, 'tools/node_modules/aedes/aedes.js'));
    const { WebSocketServer, createWebSocketStream } = require(path.join(ROOT, 'tools/node_modules/ws'));
    const broker = await Aedes.createBroker();
    const server = http.createServer();
    const wss = new WebSocketServer({ server, handleProtocols: (p) => (p.has('mqtt') ? 'mqtt' : false) });
    wss.on('connection', (ws) => broker.handle(createWebSocketStream(ws)));
    await new Promise((r) => server.listen(0, '127.0.0.1', r));
    return { url: `ws://127.0.0.1:${server.address().port}`, close: () => { for (const c of wss.clients) c.terminate(); wss.close(); server.close(); broker.close(() => {}); } };
  } catch (e) {
    console.error('no local relay (run npm ci in tools/):', e.message);
    return { url: 'ws://127.0.0.1:9', close: () => {} };
  }
}

// dlmalloc state address in this site's engine (same method as tools/check.js; null if not found).
function dlmallocStateAddr(dir) {
  let b;
  try {
    const parts = ['e452-part0.wasm', 'e452-part1.wasm', 'e452-part2.wasm'].map((f) => path.join(dir, f));
    b = fs.existsSync(parts[0]) ? Buffer.concat(parts.map((f) => fs.readFileSync(f))) : fs.readFileSync(path.join(dir, 'index.wasm'));
  } catch (e) { return null; }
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
  if (code < 0) return null;
  // Newer engines (4.7) do not export malloc; then the one body with dlmalloc's prologue (stack frame, then
  // `if (bytes <= 244) { gm->smallmap ... }`) is taken, the same function the export pointed at in 4.4 and 4.5.
  const PROLOGUE = /^01..7f230041106b22..2400(0240)+200041f4014d0440/;
  let target = mallocIx >= 0 ? mallocIx - nimp : -1;
  p = code;
  const n = u();
  if (target < 0) {
    const hits = [];
    for (let i = 0; i < n; i++) { const sz = u(); const st = p; if (PROLOGUE.test(b.slice(st, st + 48).toString('hex'))) hits.push(i); p = st + sz; }
    if (hits.length !== 1) return null;
    target = hits[0];
    p = code; u();
  }
  for (let i = 0; i < n; i++) {
    const sz = u(); const st = p;
    if (i === target) {
      const nl = u(); for (let j = 0; j < nl; j++) { u(); p++; }
      for (let k = 0; k < 200 && p < st + sz; k++) {
        const op = b[p++];
        if (op === 0x41) { const v = sl(); if (b[p] === 0x28 && v > 1024) return v; }
        else if (op >= 0x20 && op <= 0x24) u();
        else if (op >= 0x02 && op <= 0x04) { if (b[p] === 0x40 || b[p] >= 0x7b) p++; else sl(); }
        else if (op === 0x0c || op === 0x0d) u();
        else if (op >= 0x28 && op <= 0x3e) { u(); u(); }
        else if (op >= 0x45 && op <= 0xc4) { /* no immediates */ }
        else break;
      }
      return null;
    }
    p = st + sz;
  }
  return null;
}

// Page side, added before any page script runs. Read-only hooks: they count and pass every call through unchanged.
function pageHooks(gm) {
  const A = (window.__audit = { t0: performance.now(), ready: -1, gl: null, audio: null, wasm: null });
  // wasm memory, as index.html and check.js find it; and dlmalloc's own figures (check.js mallinfo walk).
  let mem = null;
  try {
    const P = WebAssembly.Memory.prototype, d = Object.getOwnPropertyDescriptor(P, 'buffer');
    if (d && d.get) Object.defineProperty(P, 'buffer', { configurable: true, get() { mem = this; return d.get.call(this); } });
  } catch (e) { /* none */ }
  A.wasm = function () {
    const out = { heap: mem ? mem.buffer.byteLength : -1 };
    try {
      if (!mem || !gm) return out;
      const H = new Uint32Array(mem.buffer), L = H.length * 4;
      const at = (a) => H[a >>> 2];
      const topsize = at(gm + 12), least = at(gm + 16), top = at(gm + 24), footprint = at(gm + 432);
      if (!top || top < least || top >= L || footprint > L) return out;
      let mfree = topsize + 40;
      for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
        const base = at(s), size = at(s + 4);
        if (!base) break;
        let q = base + ((8 - ((base + 8) & 7)) & 7);
        while (q >= base && q < base + size && q !== top) {
          const head = at(q + 4);
          if (head === 7) break;
          const sz = head & ~7;
          if (sz < 16) return out;
          if (!(head & 2)) mfree += sz;
          q += sz;
        }
      }
      out.mfp = footprint; out.mused = footprint - mfree; out.mfree = mfree;
    } catch (e) { /* none */ }
    return out;
  };
  // WebAudio buffers made by the engine (Godot's web samples are decoded into Float32 AudioBuffers).
  const au = (A.audio = { made: 0, madeBytes: 0, live: 0, liveBytes: 0 });
  try {
    const reg = new FinalizationRegistry((bytes) => { au.live--; au.liveBytes -= bytes; });
    const BAC = window.BaseAudioContext || window.AudioContext;
    const ocb = BAC.prototype.createBuffer;
    BAC.prototype.createBuffer = function (ch, len, rate) {
      const b = ocb.apply(this, arguments);
      const bytes = ch * len * 4;
      au.made++; au.madeBytes += bytes; au.live++; au.liveBytes += bytes;
      reg.register(b, bytes);
      return b;
    };
  } catch (e) { /* none */ }
  // AudioWorkletNodes made (Godot 4.4.1 makes a position-reporting worklet per sound played; WebKit never frees one
  // whose process() has returned false, Godot PR 107948, pooled from 4.5) and buffer sources started (sounds played).
  au.worklets = 0; au.plays = 0;
  try {
    const OW = window.AudioWorkletNode;
    if (OW) {
      window.AudioWorkletNode = class extends OW { constructor(...a) { super(...a); au.worklets++; } };
    }
    const BAC2 = window.BaseAudioContext || window.AudioContext;
    const obs = BAC2.prototype.createBufferSource;
    BAC2.prototype.createBufferSource = function () { au.plays++; return obs.apply(this, arguments); };
  } catch (e) { /* none */ }
  // WebGL allocations, by object, as the page asked for them.
  try {
    const W = window.WebGL2RenderingContext;
    const G = (A.gl = { tex: new Map(), buf: new Map(), rb: new Map(), canvas: null, bpp: null });
    const C = W;
    const fmt = {};
    const set = (names, v) => names.forEach((n) => { if (C[n] !== undefined) fmt[C[n]] = v; });
    set(['R8', 'R8I', 'R8UI', 'ALPHA', 'LUMINANCE', 'R8_SNORM', 'STENCIL_INDEX8'], 1);
    set(['RG8', 'RG8I', 'RG8UI', 'R16F', 'R16I', 'R16UI', 'LUMINANCE_ALPHA', 'RGB565', 'RGBA4', 'RGB5_A1', 'DEPTH_COMPONENT16', 'RG8_SNORM'], 2);
    set(['RGB8', 'SRGB8', 'RGB', 'RGB8I', 'RGB8UI', 'RGB8_SNORM'], 3);
    set(['RGBA8', 'SRGB8_ALPHA8', 'RGBA', 'RGBA8I', 'RGBA8UI', 'RGB10_A2', 'RGB10_A2UI', 'R11F_G11F_B10F', 'RGB9_E5', 'RG16F', 'RG16I', 'RG16UI', 'R32F', 'R32I', 'R32UI', 'DEPTH_COMPONENT24', 'DEPTH_COMPONENT32F', 'DEPTH24_STENCIL8', 'DEPTH_STENCIL', 'DEPTH_COMPONENT', 'RGBA8_SNORM'], 4);
    set(['DEPTH32F_STENCIL8'], 5);
    set(['RGB16F', 'RGB16I', 'RGB16UI'], 6);
    set(['RGBA16F', 'RGBA16I', 'RGBA16UI', 'RG32F', 'RG32I', 'RG32UI'], 8);
    set(['RGB32F', 'RGB32I', 'RGB32UI'], 12);
    set(['RGBA32F', 'RGBA32I', 'RGBA32UI'], 16);
    G.bpp = fmt;
    const st = new WeakMap(); // per context: active unit, bound textures, bound buffers, bound renderbuffer
    const S = (gl) => { let s = st.get(gl); if (!s) { s = { unit: 0, tex: {}, buf: {}, rb: null }; st.set(gl, s); } return s; };
    const P = W.prototype;
    const wrap = (name, after) => { const o = P[name]; if (!o) return; P[name] = function () { const r = o.apply(this, arguments); try { after.call(this, arguments, r); } catch (e) { /* never break the page */ } return r; }; };
    const faceTarget = (gl, t) => (t >= C.TEXTURE_CUBE_MAP_POSITIVE_X && t <= C.TEXTURE_CUBE_MAP_NEGATIVE_Z ? C.TEXTURE_CUBE_MAP : t);
    const bound = (gl, t) => S(gl).tex[S(gl).unit + ':' + faceTarget(gl, t)];
    const texEntry = (t) => { let e = G.tex.get(t); if (!e) { e = { levels: {}, storage: 0, w: 0, h: 0 }; G.tex.set(t, e); } return e; };
    wrap('activeTexture', function (a) { S(this).unit = a[0] - C.TEXTURE0; });
    wrap('bindTexture', function (a) { S(this).tex[S(this).unit + ':' + a[0]] = a[1]; });
    wrap('deleteTexture', function (a) { G.tex.delete(a[0]); });
    wrap('texImage2D', function (a) {
      const t = bound(this, a[0]); if (!t) return;
      let w, h, bpp;
      if (a.length >= 9) { w = a[3]; h = a[4]; bpp = fmt[a[2]] || 4; } else { const s = a[5]; w = s.width || s.videoWidth || 0; h = s.height || s.videoHeight || 0; bpp = fmt[a[2]] || 4; }
      const e = texEntry(t); e.levels[a[0] + ':' + a[1]] = w * h * bpp; if (a[1] === 0) { e.w = w; e.h = h; }
    });
    wrap('compressedTexImage2D', function (a) {
      const t = bound(this, a[0]); if (!t) return;
      const data = a[6]; const n = typeof data === 'number' ? data : (a.length >= 9 && a[8] ? a[8] : (data && data.byteLength) || 0);
      const e = texEntry(t); e.levels[a[0] + ':' + a[1]] = n; e.compressed = true; if (a[1] === 0) { e.w = a[3]; e.h = a[4]; }
    });
    wrap('texStorage2D', function (a) {
      const t = bound(this, a[0]); if (!t) return;
      const bpp = fmt[a[2]] || 4; const faces = a[0] === C.TEXTURE_CUBE_MAP ? 6 : 1;
      let n = 0; for (let l = 0; l < a[1]; l++) n += Math.max(1, a[3] >> l) * Math.max(1, a[4] >> l) * bpp * faces;
      const e = texEntry(t); e.storage = n; e.w = a[3]; e.h = a[4];
    });
    wrap('texImage3D', function (a) {
      const t = bound(this, a[0]); if (!t) return;
      const e = texEntry(t); e.levels[a[0] + ':' + a[1]] = a[3] * a[4] * a[5] * (fmt[a[2]] || 4);
    });
    wrap('texStorage3D', function (a) {
      const t = bound(this, a[0]); if (!t) return;
      let n = 0; for (let l = 0; l < a[1]; l++) n += Math.max(1, a[3] >> l) * Math.max(1, a[4] >> l) * a[5] * (fmt[a[2]] || 4);
      texEntry(t).storage = n;
    });
    wrap('bindBuffer', function (a) { S(this).buf[a[0]] = a[1]; });
    wrap('bindBufferBase', function (a) { S(this).buf[a[0]] = a[2]; });
    wrap('bindBufferRange', function (a) { S(this).buf[a[0]] = a[2]; });
    wrap('deleteBuffer', function (a) { G.buf.delete(a[0]); });
    wrap('bufferData', function (a) {
      const b = S(this).buf[a[0]]; if (!b) return;
      let n = typeof a[1] === 'number' ? a[1] : (a[1] ? a[1].byteLength : 0);
      if (a.length >= 5 && a[4]) n = a[4] * (a[1].BYTES_PER_ELEMENT || 1);
      else if (a.length >= 4 && a[3] && a[1] && a[1].BYTES_PER_ELEMENT) n = n - a[3] * a[1].BYTES_PER_ELEMENT;
      G.buf.set(b, n);
    });
    wrap('bindRenderbuffer', function (a) { S(this).rb = a[1]; });
    wrap('deleteRenderbuffer', function (a) { G.rb.delete(a[0]); });
    wrap('renderbufferStorage', function (a) { const r = S(this).rb; if (r) G.rb.set(r, a[2] * a[3] * (fmt[a[1]] || 4)); });
    wrap('renderbufferStorageMultisample', function (a) { const r = S(this).rb; if (r) G.rb.set(r, a[3] * a[4] * (fmt[a[2]] || 4) * Math.max(1, a[1])); });
    const ogc = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (type, attrs) { const c = ogc.apply(this, arguments); if (c && /webgl/.test(type)) G.canvas = { el: this, attrs: attrs || {} }; return c; };
    A.glSummary = function () {
      let tex = 0, texN = 0, big = [];
      for (const [, e] of G.tex) { const n = e.storage || Object.values(e.levels).reduce((x, y) => x + y, 0); tex += n; texN++; big.push([n, `${e.w}x${e.h}${e.compressed ? 'c' : ''}`]); }
      big.sort((x, y) => y[0] - x[0]);
      let buf = 0; for (const [, n] of G.buf) buf += n;
      let rb = 0; for (const [, n] of G.rb) rb += n;
      const cv = G.canvas && G.canvas.el;
      const cw = cv ? cv.width : 0, ch = cv ? cv.height : 0;
      // Default framebuffer: colour 4 B + depth/stencil 4 B a pixel, double-buffered by the compositor (estimate).
      const drawbuf = cw * ch * (4 + (G.canvas && G.canvas.attrs.depth === false ? 0 : 4)) + cw * ch * 4;
      const dims = {};
      for (const [, e] of G.tex) { const k2 = `${e.w}x${e.h}`; dims[k2] = (dims[k2] || 0) + 1; }
      return { dims, tex, texN, buf, bufN: G.buf.size, rb, rbN: G.rb.size, canvas: `${cw}x${ch}`, drawbuf, top: big.slice(0, 6).map((x) => `${x[1]}:${(x[0] / 1048576).toFixed(2)}`).join(' ') };
    };
  } catch (e) { /* none */ }
  // Engine ready: index.html removes #status when startGame resolves (main scene loaded and running).
  const obs = new MutationObserver(() => { if (A.ready < 0 && document.readyState !== 'loading' && !document.getElementById('status')) { A.ready = performance.now(); obs.disconnect(); } });
  document.addEventListener('DOMContentLoaded', () => obs.observe(document.body, { childList: true, subtree: true }));
}

// Pss (bytes) of Chromium processes started by this node process, by type.
function chromeMemory(heapBytes = -1) {
  const out = {};
  try {
    const kids = {};
    for (const d of fs.readdirSync('/proc')) {
      if (!/^\d+$/.test(d)) continue;
      try { const s = fs.readFileSync(`/proc/${d}/stat`, 'utf8'); const ppid = Number(s.slice(s.lastIndexOf(')') + 2).split(' ')[1]); (kids[ppid] = kids[ppid] || []).push(Number(d)); } catch (e) { /* gone */ }
    }
    const stack = [process.pid];
    while (stack.length) {
      const p = stack.pop();
      for (const k of kids[p] || []) {
        stack.push(k);
        try {
          const cmd = fs.readFileSync(`/proc/${k}/cmdline`, 'utf8');
          if (!/chrom/i.test(cmd)) continue;
          const m = /--type=([\w-]+)/.exec(cmd); const type = m ? (m[1] === 'utility' ? 'utility' : m[1]) : 'browser';
          const pss = /^Pss:\s+(\d+) kB/m.exec(fs.readFileSync(`/proc/${k}/smaps_rollup`, 'utf8'));
          if (pss) out[type] = (out[type] || 0) + Number(pss[1]) * 1024;
          if (type === 'renderer' && pss) { out.renderers = (out.renderers || 0) + 1; out.renderer_main = Math.max(out.renderer_main || 0, Number(pss[1]) * 1024); }
          if (type === 'renderer' && pss && Number(pss[1]) * 1024 >= (out.renderer_main || 0)) {
            // (the page's own renderer: the largest one; Playwright keeps a spare)
            for (const kk of ['r_wasm_mem', 'r_wasm_bytes', 'r_code', 'r_anon', 'r_file']) delete out[kk];
            // Renderer split by mapping (Pss): the wasm memory (the read-write mapping exactly the size of the wasm heap), executable
            // anonymous mappings (V8's compiled code, wasm included), other anonymous memory, and files (libraries, fonts).
            const sm = fs.readFileSync(`/proc/${k}/smaps`, 'utf8').split('\n');
            if (process.env.DUMP_SMAPS) {
              // Debug: the renderer's largest mappings by Pss.
              const rows = []; let c2 = null;
              for (const line of sm) { const h = /^([0-9a-f]+)-([0-9a-f]+) (\S+) \S+ \S+ \d+\s*(.*)$/.exec(line); if (h) { c2 = [0, (parseInt(h[2], 16) - parseInt(h[1], 16)) / 1048576, h[3], h[4]]; rows.push(c2); continue; } const m2 = /^Pss:\s+(\d+)/.exec(line); if (m2 && c2) c2[0] = Number(m2[1]) / 1024; }
              rows.sort((x, y) => y[0] - x[0]);
              process.stderr.write(rows.slice(0, 15).map((r) => `   smaps ${r[0].toFixed(1)} of ${r[1].toFixed(1)} MB ${r[2]} ${r[3]}`).join('\n') + '\n');
            }
            let cur = null;
            const add = (key, v) => { out[key] = (out[key] || 0) + v; };
            for (const line of sm) {
              const hm = /^([0-9a-f]+)-([0-9a-f]+) (\S+) \S+ \S+ \d+\s*(.*)$/.exec(line);
              if (hm) {
                const size = parseInt(hm[2], 16) - parseInt(hm[1], 16);
                const pathn = hm[4];
                cur = size >= 4 * 2 ** 30 || (size === heapBytes && hm[3].startsWith('rw')) ? 'r_wasm_mem' : !pathn && hm[3].startsWith('rw') && size === Math.ceil(WASM_SIZE / 4096) * 4096 ? 'r_wasm_bytes' : (!pathn || pathn.startsWith('[anon')) && hm[3].includes('x') ? 'r_code' : (!pathn || pathn.startsWith('[')) ? 'r_anon' : 'r_file';
                continue;
              }
              const pm = /^Pss:\s+(\d+) kB/.exec(line);
              if (pm && cur) add(cur, Number(pm[1]) * 1024);
            }
          }
        } catch (e) { /* gone */ }
      }
    }
  } catch (e) { /* not Linux */ }
  return out;
}

const GL = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
const FLAGS = [...GL, '--enable-precise-memory-info', '--js-flags=--expose-gc', '--autoplay-policy=no-user-gesture-required'];
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const kv = (line) => { const o = {}; for (const p of line.split(' ')) { const e = p.indexOf('='); if (e > 0) { const v = p.slice(e + 1); o[p.slice(0, e)] = isNaN(Number(v)) ? v : Number(v); } } return o; };

async function pageFigures(page) {
  return page.evaluate(() => {
    if (window.gc) window.gc();
    const A = window.__audit || {};
    return {
      js: (performance.memory && performance.memory.usedJSHeapSize) || -1,
      jsTotal: (performance.memory && performance.memory.totalJSHeapSize) || -1,
      wasm: A.wasm ? A.wasm() : null,
      audio: A.audio ? { ...A.audio } : null,
      gl: A.glSummary ? A.glSummary() : null,
      ready: A.ready,
    };
  });
}

async function openPage(base, relay, view, quality, args) {
  const browser = await chromium.launch({ args: FLAGS });
  const page = await browser.newPage({ viewport: { width: view.w, height: view.h }, deviceScaleFactor: view.dpr });
  const lines = [], errors = [];
  // Errors after the bot has quit (the engine shutting down) are marked, as check.js ignores them.
  const tag = () => (lines.some((l) => /^SOAK (done|fail)/.test(l)) ? '(after quit) ' : '');
  page.on('pageerror', (e) => errors.push(tag() + String(e).slice(0, 300)));
  page.on('console', (m) => { const t = m.text(); lines.push(t); if ((m.type() === 'error' && !/^WebSocket connection/.test(t)) || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(tag() + t.slice(0, 300)); });
  await page.addInitScript(pageHooks, dlmallocStateAddr(SITE));
  const q = new URLSearchParams();
  q.set('relay', relay);
  if (quality) q.set('quality', quality);
  for (const a of args) q.append('arg', a);
  const t0 = Date.now();
  await page.goto(`${base}/index.html?${q}`);
  return { browser, page, lines, errors, t0 };
}

function row(phase, game, fig, pss) {
  return {
    phase, biome: game.biome, draw: game.draw8, obj: game.obj8, prim: game.prim8, nodes: game.nc, objects: game.oc, resources: game.res,
    tex: game.tex, buf: game.buf, vid: game.vid, static: game.static, fps: game.fps,
    heap: fig.wasm ? fig.wasm.heap : game.heap, mused: fig.wasm ? fig.wasm.mused : undefined, mfp: fig.wasm ? fig.wasm.mfp : undefined,
    js: fig.js, audioLive: fig.audio ? fig.audio.liveBytes : undefined, audioMade: fig.audio ? fig.audio.madeBytes : undefined, audioN: fig.audio ? fig.audio.live : undefined,
    worklets: fig.audio ? fig.audio.worklets : undefined, sources: fig.audio ? fig.audio.plays : undefined,
    glTex: fig.gl ? fig.gl.tex : undefined, glTexN: fig.gl ? fig.gl.texN : undefined, glBuf: fig.gl ? fig.gl.buf : undefined, glRb: fig.gl ? fig.gl.rb : undefined,
    canvas: fig.gl ? fig.gl.canvas : undefined, drawbuf: fig.gl ? fig.gl.drawbuf : undefined, glTop: fig.gl ? fig.gl.top : undefined, glDims: fig.gl ? fig.gl.dims : undefined,
    renderer: pss.renderer, gpu: pss['gpu-process'], browser: pss.browser, utility: pss.utility, renderer_main: pss.renderer_main, renderers: pss.renderers, r_wasm_mem: pss.r_wasm_mem, r_wasm_bytes: pss.r_wasm_bytes, r_code: pss.r_code, r_anon: pss.r_anon, r_file: pss.r_file,
  };
}

async function survey(base, relayUrl, view, quality) {
  const c = await openPage(base, relayUrl, view, quality, ['--soak=survey', ...EXTRA_ARGS]);
  const rows = [];
  let seen = 0;
  const end = Date.now() + TIMEOUT * 1000;
  while (Date.now() < end) {
    while (seen < c.lines.length) {
      const l = c.lines[seen++];
      if (l.startsWith('SURVEY phase=')) {
        const g = kv(l);
        const fig = await pageFigures(c.page).catch(() => ({}));
        await sleep(1200); // let freed ArrayBuffers and the like be released after the gc before reading /proc
        rows.push(row(g.phase, g, fig, chromeMemory(fig.wasm ? fig.wasm.heap : -1)));
        process.stderr.write(`  ${view.w}x${view.h}@${view.dpr} ${quality} ${g.phase} heap=${(g.heap / 1048576).toFixed(0)} vid=${(g.vid / 1048576).toFixed(1)} draw=${g.draw8}\n`);
      } else if (l.startsWith('SURVEY skip')) process.stderr.write(`  ${l}\n`);
    }
    if (c.lines.some((l) => /^SOAK (done|fail)/.test(l)) || c.errors.length > 5) break;
    await sleep(200);
  }
  const warn = [...new Set(c.lines.filter((l) => /WARNING|ERROR|deprecat|USER WARNING/i.test(l) && !/^WebSocket connection/.test(l)).map((l) => l.slice(0, 200)))].slice(0, 40);
  const res = { view, quality, rows, warnings: warn, errors: c.errors.slice(0, 10), done: c.lines.some((l) => /^SOAK done/.test(l)), fail: c.lines.find((l) => /^SOAK fail/.test(l)) || null, ready_ms: (await pageFigures(c.page).catch(() => ({}))).ready };
  await c.browser.close();
  return res;
}

async function idle(base, relayUrl, view, quality) {
  const c = await openPage(base, relayUrl, view, quality, EXTRA_ARGS);
  await sleep(WAIT * 1000);
  const fig = await pageFigures(c.page);
  await sleep(1200);
  // Godot monitors are not readable from the page; the baselines print them (stage_site.py's main.gd prints "BASE ...").
  const g = kv([...c.lines].reverse().find((l) => l.startsWith('BASE ')) || '');
  const r = row('idle', g, fig, chromeMemory(fig.wasm ? fig.wasm.heap : -1));
  await c.browser.close();
  return { view, quality, rows: [r], errors: c.errors.slice(0, 10), lines: c.lines.filter((l) => l.startsWith('BASE ')).slice(-2), ready_ms: fig.ready };
}

// Cold load to the title as a player gets it (fresh profile, empty cache, no args): navigation to the engine's
// "ready" (index.html drops its status overlay once startGame resolves: engine compiled, pack mounted, main scene
// in the tree), and each file's size and fetch timing.
async function load(base, relayUrl, view) {
  const c = await openPage(base, relayUrl, view, '', EXTRA_ARGS);
  let ready = -1;
  const end = Date.now() + 180000;
  while (Date.now() < end) { const f = await c.page.evaluate(() => (window.__audit ? window.__audit.ready : -1)).catch(() => -1); if (f > 0) { ready = f; break; } await sleep(100); }
  // First frames after ready: wait for 3 animation frames to be presented.
  const firstFrames = await c.page.evaluate(() => new Promise((r) => { let n = 0; const f = () => { if (++n >= 3) r(performance.now()); else requestAnimationFrame(f); }; requestAnimationFrame(f); })).catch(() => -1);
  const res = await c.page.evaluate(() => performance.getEntriesByType('resource').map((e) => ({ name: e.name.split('/').pop().split('?')[0], start: e.startTime, end: e.responseEnd, size: e.decodedBodySize || e.encodedBodySize || e.transferSize })));
  const nav = await c.page.evaluate(() => { const n = performance.getEntriesByType('navigation')[0]; return n ? { dcl: n.domContentLoadedEventEnd, load: n.loadEventEnd } : {}; });
  await sleep(3000);
  const fig = await pageFigures(c.page);
  await c.browser.close();
  return { view, ready_ms: ready, frames_ms: firstFrames, nav, resources: res, heap_at_title: fig.wasm, errors: c.errors.slice(0, 5) };
}

// Every file the page fetches, raw and compressed as GitHub Pages serves it (gzip for text, wasm and the pack's
// application/wasm type; Pages does not serve brotli, so brotli is the bound a better host would give).
function downloadSizes(dir) {
  const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8');
  const files = new Set(['index.html', 'engine452.js', 'index.png', 'engine452.audio.worklet.js', 'engine452.audio.position.worklet.js']);
  for (const m of html.matchAll(/"((?:part\d|game_[0-9a-f]+|index)\.(?:wasm|pck))"/g)) files.add(m[1]);
  for (const m of html.matchAll(/realFetch\("([^"]+)"/g)) files.add(m[1]);
  const out = [];
  for (const f of files) {
    const p = path.join(dir, f);
    if (!fs.existsSync(p)) continue;
    const b = fs.readFileSync(p);
    out.push({ file: f, raw: b.length, gzip: zlib.gzipSync(b, { level: 6 }).length, gzip9: zlib.gzipSync(b, { level: 9 }).length, brotli: zlib.brotliCompressSync(b, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: b.length } }).length });
  }
  return out;
}

(async () => {
  const server = await startStatic(SITE);
  const relay = await startRelay();
  const result = { mode, site: SITE, when: new Date().toISOString(), runs: [] };
  try {
    if (mode === 'sizes') {
      result.files = downloadSizes(SITE);
    } else if (mode === 'load') {
      result.files = downloadSizes(SITE);
      for (let i = 0; i < RUNS; i++) { const r = await load(server.url, relay.url, SIZES[0]); result.runs.push(r); process.stderr.write(`  load ${i + 1}: ready ${r.ready_ms.toFixed(0)} ms, frames ${Number(r.frames_ms).toFixed(0)} ms${r.errors.length ? ' errors: ' + r.errors.join(' | ') : ''}\n`); }
    } else {
      for (let i = 0; i < RUNS; i++) for (const v of SIZES) for (const q of QUALITIES) {
        const r = mode === 'idle' ? await idle(server.url, relay.url, v, q) : await survey(server.url, relay.url, v, q);
        r.run = i + 1;
        result.runs.push(r);
        if (r.errors.length) process.stderr.write(`  errors: ${r.errors.join(' | ')}\n`);
      }
    }
  } finally {
    server.close();
    relay.close();
  }
  const text = JSON.stringify(result, null, 1);
  if (OUT) fs.writeFileSync(OUT, text); else console.log(text);
  process.exit(0);
})();
