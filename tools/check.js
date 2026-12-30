#!/usr/bin/env node
// Run the game's built-in bots as pass/fail scenarios in headless Chromium.
//
//   node tools/check.js                 run every scenario
//   node tools/check.js load pvp        run only the scenarios whose names start with these
//   node tools/check.js --quick         the quick tier (about 5 minutes): what every PR runs; the full run is for releases
//   node tools/check.js --list          list the scenarios
//   node tools/check.js --probe "--autoplay=x --wild=thrall"
//                                       run one client with those game args and print its console
//
// Environment: PIN_UPDATE=1 rewrites tools/pins/*.json from this build (the `pin-` scenarios), BUDGET_PRINT=1 prints the
// `budget` scenario's readings in the shape of its limits table, BUDGET_ONLY=download skips its browser part,
// AG_LOOK=classic runs every client in the look before Build 22 (?look=classic; the default is the cel look since Build 26, AG_LOOK=a plain Cinderlight) and AG_RIG=0
// draws Cinderlight on the old primitive figures (?rig=0), for measuring one against the other,
// AG_QUALITY=safe|full plays every client at that level, SOAK_CYCLES=N lengthens `perf-soak`.
//
// Options: --jobs=N (scenarios run at once, default 1), --verbose (print every game
// console line), --viewport=WxH (default 320x180), --dpr=N (device pixel ratio, default 1), --timeout=SECONDS (probe length), --until=REGEX (end the probe at this line), --shots=DIR (probe).
//
// Needs Playwright with Chromium (as smoke.js) and, for the relay,
// `npm install` in tools/ (aedes and ws). Uses software WebGL, so the game runs
// at a few frames a second; the full run takes 8-9 minutes (--jobs=2 or 3
// is only a little faster: the machine is CPU-bound).
//
// Every client is its own browser with an empty profile (so an empty save), and
// every client is pointed at a local MQTT relay, never the public ones, so a
// check cannot put bots into the live shared world.
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.resolve(__dirname, '..');

let chromium;
let Aedes;
let WebSocketServer;
let createWebSocketStream;
try {
  ({ chromium } = require('playwright'));
} catch (e) {
  console.error('check.js needs Playwright with Chromium (npm i -g playwright && npx playwright install chromium).');
  process.exit(2);
}
// aedes is an ES module, so it is loaded with import() (works on any recent Node).
async function loadRelayPackages() {
  try {
    ({ Aedes } = await import('aedes'));
    ({ WebSocketServer, createWebSocketStream } = require('ws'));
  } catch (e) {
    console.error('check.js needs the relay packages: run `npm install` in tools/ first.');
    process.exit(2);
  }
}

const opts = { dpr: 1, jobs: 1, rig: false, verbose: false, viewport: '320x180', timeout: 300, probe: null, until: null, list: false };
const names = [];
// Required by another tool (tools/dungeon_log.js), the arguments are that tool's.
for (let i = 2; require.main === module && i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a === '--verbose') opts.verbose = true;
  else if (a === '--list') opts.list = true;
  else if (a === '--quick') opts.quick = true;
  else if (a === '--rig') { /* since Build 22 the rig is the default: accepted and ignored */ }
  else if (a === '--probe') opts.probe = process.argv[++i] || '';
  else if (a.startsWith('--jobs=')) opts.jobs = Math.max(1, Number(a.slice(7)));
  else if (a.startsWith('--shots=')) opts.shots = a.slice(8);
  else if (a.startsWith('--viewport=')) opts.viewport = a.slice(11);
  else if (a.startsWith('--timeout=')) opts.timeout = Number(a.slice(10));
  else if (a.startsWith('--until=')) opts.until = new RegExp(a.slice(8));
  else if (a.startsWith('--dpr=')) opts.dpr = Number(a.slice(6));
  else if (a.startsWith('-')) { console.error(`unknown option ${a}`); process.exit(2); }
  else names.push(a);
}
const [VW, VH] = opts.viewport.split('x').map(Number);

// ---------------------------------------------------------------- servers

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.ogg': 'audio/ogg', '.m4a': 'audio/mp4' };

// Serves the repo root. Each `arg=` query parameter on index.html becomes one
// game user arg, written into GODOT_CONFIG by this server (not by the browser,
// so the page stays on a plain local origin and may reach a local relay).
function startStatic() {
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(ROOT, path.normalize(rel));
    if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      res.writeHead(404).end();
      return;
    }
    const type = TYPES[path.extname(file)] || 'application/octet-stream';
    if (path.basename(file) === 'index.html') {
      const args = url.searchParams.getAll('arg');
      let html = fs.readFileSync(file, 'utf8');
      if (args.length) {
        if (!html.includes('"args":[]')) {
          res.writeHead(500).end('index.html no longer has "args":[] in GODOT_CONFIG; update tools/check.js');
          return;
        }
        html = html.replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
      }
      res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-store' }).end(html);
      return;
    }
    res.writeHead(200, { 'Content-Type': type });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve({
    url: `http://127.0.0.1:${server.address().port}`,
    close: () => server.close(),
  })));
}

// An MQTT broker over WebSocket that counts the direct messages ("k" values) passing through.
async function startRelay() {
  const broker = await Aedes.createBroker();
  const counts = {};
  const log = [];
  const t0 = Date.now();
  broker.on('publish', (packet, client) => {
    if (!client || !packet.topic.includes('/c/')) return;
    try {
      const m = JSON.parse(packet.payload.toString());
      const k = m.k;
      counts[k] = (counts[k] || 0) + 1;
      log.push({ t: (Date.now() - t0) / 1000, k, o: m.o, from: String(m.from), mid: m.mid });
    } catch (e) { /* not a game message */ }
  });
  const server = http.createServer();
  const wss = new WebSocketServer({ server, handleProtocols: (p) => (p.has('mqtt') ? 'mqtt' : false) });
  wss.on('connection', (ws) => broker.handle(createWebSocketStream(ws)));
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  return {
    url: `ws://127.0.0.1:${server.address().port}`,
    counts,
    log,
    close: async () => {
      for (const c of wss.clients) c.terminate();
      wss.close();
      server.close();
      await new Promise((r) => broker.close(r));
    },
  };
}

// ---------------------------------------------------------------- clients

const GL = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
// Precise performance.memory and a gc() the soak bot calls before it reads the JS heap (no effect on play).
const MEMFLAGS = ['--enable-precise-memory-info', '--js-flags=--expose-gc'];
// Sound running as on a phone after its first tap. Without it the page's audio context stays suspended, no
// sound ever ends, and the engine keeps a copy of every sound played (a headless artifact, not the game's).
const AUDIO_ON = ['--autoplay-policy=no-user-gesture-required'];

// Finer wasm heap reading than the 16 MB memory size. The engine (part0-2.wasm, stock Godot 4.5.2) allocates with
// emscripten's dlmalloc and exports `malloc`; the first `i32.const X; i32.load` in malloc's body reads
// gm->smallmap, so X is the address of dlmalloc's malloc_state. Found once per run from the wasm file itself (no
// hard-coded address); null if the pattern is not there (another engine build), and the columns then read '-'.
let _gmAddr;
function dlmallocStateAddr() {
  if (_gmAddr !== undefined) return _gmAddr;
  _gmAddr = null;
  try {
    const b = Buffer.concat(['e452-part0.wasm', 'e452-part1.wasm', 'e452-part2.wasm'].map((f) => fs.readFileSync(path.join(ROOT, f))));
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
    if (code < 0) return _gmAddr;
    // Engines that do not export malloc (Godot 4.7's web build): the one function body with dlmalloc's prologue (a stack
    // frame, then `if (bytes <= 244)` reading gm->smallmap) is the same function the export named in 4.4 and 4.5.
    let target = mallocIx >= 0 ? mallocIx - nimp : -1;
    p = code;
    const n = u();
    if (target < 0) {
      const hits = [];
      for (let i = 0; i < n; i++) { const sz = u(); const st = p; if (/^01..7f230041106b22..2400(0240)+200041f4014d0440/.test(b.slice(st, st + 48).toString('hex'))) hits.push(i); p = st + sz; }
      if (hits.length !== 1) return _gmAddr;
      target = hits[0];
      p = code; u();
    }
    for (let i = 0; i < n; i++) {
      const sz = u(); const st = p;
      if (i === target) {
        const nl = u(); for (let j = 0; j < nl; j++) { u(); p++; }
        // Only the opcodes that occur before the first load in dlmalloc's prologue need decoding.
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
  } catch (e) { /* no engine files: columns read '-' */ }
  return _gmAddr;
}
// Page side: window.__agm() walks dlmalloc's chunks as mallinfo() does and returns "mfp=... mused=... mfree=...":
// mfp the bytes malloc has taken from sbrk (the real top of the heap, against the memory size in 16 MB steps), mused the
// bytes in live allocations, mfree the free bytes inside that (top chunk included), mnfree the free chunk count.
// Read-only: it never calls into the engine. Layout: dlmalloc 2.8.6 malloc_state, 32-bit, no locks (emscripten).
function mallinfoInit(gm) {
  let mem = null;
  try {
    const P = WebAssembly.Memory.prototype, d = Object.getOwnPropertyDescriptor(P, 'buffer');
    if (d && d.get) Object.defineProperty(P, 'buffer', { configurable: true, get() { mem = this; return d.get.call(this); } });
  } catch (e) { /* no reading */ }
  // Debug (soak --soak-hist): in-use chunks of the given sizes, e.g. __agmCount([8200, 6152]) -> "8200:12,6152:12".
  window.__agmCount = function (sizes) {
    try {
      if (!mem || !gm) return '';
      const H = new Uint32Array(mem.buffer);
      const at = (a) => H[a >>> 2];
      const top = at(gm + 24);
      const n = {};
      for (const z of sizes) n[z] = 0;
      for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
        const base = at(s), size = at(s + 4);
        if (!base) break;
        let q = base + ((8 - ((base + 8) & 7)) & 7);
        while (q >= base && q < base + size && q !== top) {
          const head = at(q + 4);
          if (head === 7) break;
          const sz = head & ~7;
          if (sz < 16) return '';
          if ((head & 2) && sz in n) n[sz]++;
          q += sz;
        }
      }
      return sizes.map((z) => `${z}:${n[z]}`).join(',');
    } catch (e) { return ''; }
  };
  // Debug: the newest in-use chunk of `size`, its first entries, and what the words in them point at (chunk size, text).
  window.__agmPeek = function (size, stride, n) {
    try {
      const H = new Uint32Array(mem.buffer), B = new Uint8Array(mem.buffer), L = H.length * 4;
      const at = (a) => H[a >>> 2];
      const top = at(gm + 24);
      let last = 0, lastPrev = [];
      const starts = [];
      for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
        const base = at(s), sz0 = at(s + 4);
        if (!base) break;
        let q = base + ((8 - ((base + 8) & 7)) & 7);
        while (q >= base && q < base + sz0 && q !== top) {
          const head = at(q + 4);
          if (head === 7) break;
          const sz = head & ~7;
          if (sz < 16) return 'bad';
          starts.push(q);
          if ((head & 2) && sz === size) last = q;
          q += sz;
        }
      }
      if (!last) return 'none';
      // chunk containing address a: binary search in starts
      const owner = (a) => { let lo = 0, hi = starts.length - 1; while (lo < hi) { const m = (lo + hi + 1) >> 1; if (starts[m] <= a) lo = m; else hi = m - 1; } return starts[lo]; };
      const txt = (a, k) => { let t = ''; for (let i = 0; i < k; i++) { const x = B[a + i]; t += x >= 32 && x < 127 ? String.fromCharCode(x) : '.'; } return t; };
      const out = [`chunk@${last}`];
      for (let e = 0; e < n; e++) {
        const ea = last + 8 + e * stride;
        const words = [];
        for (let w = 0; w < stride / 4; w++) words.push(at(ea + w * 4));
        const desc = words.map((v) => {
          if (v > 65536 && v < L) { const c = owner(v); const csz = at(c + 4) & ~7; return `${v.toString(16)}[in ${csz}B+${v - c - 8}: ${txt(c + 8, 48)} | ${Array.from({ length: 8 }, (_, i) => at(c + 8 + i * 4).toString(16)).join(',')}]`; }
          return v.toString(16);
        });
        out.push(`e${e}: ` + desc.join(' ; '));
      }
      return out.join(' || ');
    } catch (e) { return 'err ' + e; }
  };
  window.__agm = function () {
    try {
      if (!mem || !gm) return '';
      const H = new Uint32Array(mem.buffer), L = H.length * 4;
      const at = (a) => H[a >>> 2];
      const topsize = at(gm + 12), least = at(gm + 16), top = at(gm + 24), footprint = at(gm + 432), maxfp = at(gm + 436);
      if (!top || top < least || top >= L || footprint > L) return '';
      let mfree = topsize + 40, nfree = 1; // TOP_FOOT_SIZE is 40 on wasm32
      for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
        const base = at(s), size = at(s + 4);
        if (!base) break;
        let q = base + ((8 - ((base + 8) & 7)) & 7);
        while (q >= base && q < base + size && q !== top) {
          const head = at(q + 4);
          if (head === 7) break; // fencepost
          const sz = head & ~7;
          if (sz < 16) return ''; // not a heap we understand
          if (!(head & 2)) { mfree += sz; nfree++; }
          q += sz;
        }
      }
      if (window.__agmHist) {
        // Debug (soak --soak-hist): in-use chunks by exact size, for finding what grows.
        const h = {};
        for (let s = gm + 448, guard = 0; s && guard < 64; s = at(s + 8), guard++) {
          const base = at(s), size = at(s + 4);
          if (!base) break;
          let q = base + ((8 - ((base + 8) & 7)) & 7);
          while (q >= base && q < base + size && q !== top) {
            const head = at(q + 4);
            if (head === 7) break;
            const sz = head & ~7;
            if (head & 2) h[sz] = (h[sz] || 0) + 1;
            q += sz;
          }
        }
        window.__agmLast = h;
      }
      return `mfp=${footprint} mmax=${maxfp} mused=${footprint - mfree} mfree=${mfree} mnfree=${nfree}`;
    } catch (e) { return ''; }
  };
}

// BUDGET_GL=1 with BUDGET_DUMP: every WebGL buffer and texture alive, by size, at each stop of the survey, with the stop it was made in.
function glMemInit() {
  const live = new Map(), P = WebGL2RenderingContext.prototype;
  let stop = 'start';
  const bound = {}, tex = {};
  let unit = 0;
  const wrap = (k, f) => { const o = P[k]; P[k] = function (...a) { f.call(this, a); return o.apply(this, a); }; };
  wrap('bindBuffer', (a) => { bound[a[0]] = a[1]; });
  for (const k of ['bindBufferBase', 'bindBufferRange']) wrap(k, (a) => { bound[a[0]] = a[2]; });
  const vaoEl = new Map(); let vao = null;
  wrap('bindVertexArray', function (a) { vaoEl.set(vao, bound[34963]); vao = a[0]; bound[34963] = vaoEl.get(vao); });
  wrap('bufferData', (a) => { const b = bound[a[0]]; if (b) live.set(b, { kind: 'buf' + a[0], n: typeof a[1] === 'number' ? a[1] : (a[4] || (a[1] ? a[1].byteLength : 0)), stop }); });
  wrap('deleteBuffer', (a) => live.delete(a[0]));
  wrap('activeTexture', (a) => { unit = a[0]; });
  wrap('bindTexture', (a) => { tex[unit + ':' + a[0]] = a[1]; });
  const T = (a, w, h, bytes, what) => { const t = tex[unit + ':' + (a[0] >= 34069 && a[0] <= 34074 ? 34067 : a[0])]; if (!t) return; const e = live.get(t) || { kind: 'tex', n: 0, stop, what: '' }; if (a[1] === 0) e.n = a[0] >= 34070 && a[0] <= 34074 ? e.n + bytes : bytes; else e.n += bytes; if (a[1] === 0) e.what = `${what} ${w}x${h}`; live.set(t, e); };
  const bpp = (f) => ({ 33321: 1, 33323: 2, 32856: 4, 35907: 4, 6408: 4, 6407: 3, 32849: 3, 32857: 4, 34842: 8, 34843: 6, 33190: 4, 33189: 2, 35056: 4, 36012: 4, 34836: 16, 6410: 2, 6409: 1 }[f] || 4);
  wrap('texImage2D', (a) => { if (a.length >= 9) T(a, a[3], a[4], a[3] * a[4] * bpp(a[2]), 'f' + a[2]); });
  wrap('texStorage2D', (a) => { let n = 0; for (let i = 0; i < a[1]; i++) n += Math.max(1, a[3] >> i) * Math.max(1, a[4] >> i) * bpp(a[2]); T([a[0], 0], a[3], a[4], n, 'st' + a[2]); });
  wrap('compressedTexImage2D', (a) => T(a, a[3], a[4], a[6] && a[6].byteLength ? a[6].byteLength : a[6] || 0, 'c' + a[2]));
  wrap('texImage3D', (a) => T(a, a[3], a[4] + 'x' + a[5], a[3] * a[4] * a[5] * bpp(a[2]), '3d' + a[2]));
  wrap('deleteTexture', (a) => live.delete(a[0]));
  const log = console.log;
  console.log = function (...a) {
    const m = /^SURVEY phase=(\S+)/.exec(String(a[0]));
    if (m) {
      const by = {}; let nb = 0, nt = 0;
      for (const e of live.values()) { const k = e.kind === 'tex' ? `tex ${e.what} ${e.stop}` : `${e.kind} ${e.n} ${e.stop}`; (by[k] = by[k] || [0, 0])[0]++; by[k][1] += e.n; if (e.kind === 'tex') nt += e.n; else nb += e.n; }
      log(`SURVEYDUMP ${m[1]} gl buffers ${nb >> 10}KB textures ${nt >> 10}KB`);
      for (const [k, v] of Object.entries(by).sort((x, y) => y[1][1] - x[1][1]).slice(0, 70)) log(`SURVEYDUMP ${m[1]} gl ${k} x${v[0]} ${v[1] >> 10}KB`);
      stop = m[1];
    }
    return log.apply(this, a);
  };
}

class Client {
  constructor(label, view = null) {
    this.label = label;
    this.view = view || { width: VW, height: VH, dpr: opts.dpr };
    this.lines = [];
    this.errors = [];
    this.t0 = Date.now();
    this.seed = null;
    // Once this pattern is seen the bot is done and quits; errors from the engine
    // shutting down after that are not the build's.
    this.stopRe = null;
    this.done = false;
  }

  async start(base, gameArgs, relays) {
    this.browser = await chromium.launch({ args: [...GL, ...MEMFLAGS, ...(this.view.audio || process.env.SOAK_AUDIO ? AUDIO_ON : [])] });
    // newPage on a fresh browser is a fresh profile: no save, no localStorage.
    this.page = await this.browser.newPage({ viewport: { width: this.view.width, height: this.view.height }, deviceScaleFactor: this.view.dpr });
    this.page.on('pageerror', (e) => { if (!this.done) this.errors.push(String(e).slice(0, 400)); });
    this.page.on('crash', () => { if (!this.done) this.errors.push('page crashed'); });
    this.page.on('console', (m) => {
      let text = m.text();
      if (/^SOAK (cycle|phase)=/.test(text)) {
        const mem = chromeMemory();
        text = `${text} pss_renderer=${mem.renderer || 0} pss_gpu=${mem['gpu-process'] || 0}`;
      }
      this.lines.push(text);
      const wasDone = this.done;
      if (this.stopRe && this.stopRe.test(text)) this.done = true;
      if (opts.verbose && !/^Blocked call to navigator\.vibrate|^The AudioContext/.test(text)) console.log(`  [${this.label} ${((Date.now() - this.t0) / 1000).toFixed(0)}s] ${text.slice(0, /^(SOAK|GROUP)/.test(text) ? 50000 : 200)}`);
      // Noise that is the browser's business: an unreachable relay, and vibration before a tap.
      if (wasDone) return;
      if (/^WebSocket connection to|^Blocked call to navigator\.vibrate/.test(text)) return;
      if (m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(text)) this.errors.push(text.slice(0, 400));
    });
    await this.page.addInitScript(mallinfoInit, dlmallocStateAddr());
    // The tier pick reads navigator.deviceMemory (4 GB or less: phone tier; index.html, run.gd). Pin it to 8 so a scenario
    // that names no quality plays the desktop tier on any runner; a phone-shaped page gets the phone tier from its touch.
    await this.page.addInitScript(() => { try { Object.defineProperty(Navigator.prototype, 'deviceMemory', { configurable: true, get: () => 8 }); } catch (e) {} });
    // A save (JSON text) put in localStorage before the game boots, for scenarios that start from a fixture.
    if (process.env.BUDGET_GL) await this.page.addInitScript(glMemInit);
    if (this.seed) await this.page.addInitScript((t) => { if (!localStorage.getItem('ashgrave_save_v1')) localStorage.setItem('ashgrave_save_v1', t); }, this.seed);
    const q = new URLSearchParams();
    if (relays.length) q.set('relay', relays.join(','));
    // ?quality=safe|full for this session (a client's own .quality, else AG_QUALITY for every client).
    const quality = this.quality || process.env.AG_QUALITY;
    if (quality) q.set('quality', quality);
    // AG_LOOK=classic|b|c runs every client in that look (?look=; docs/ART_BIBLE.md), AG_RIG=0 without the rig, for
    // measuring with `budget`. A client's own .look wins (the `classic` scenario).
    const look = this.look || process.env.AG_LOOK;
    if (look) q.set('look', look);
    if (process.env.AG_RIG) q.set('rig', process.env.AG_RIG);
    for (const a of gameArgs) q.append('arg', a);
    this.t0 = Date.now();
    await this.page.goto(`${base}/index.html?${q}`);
  }

  find(re) { return this.lines.find((l) => re.test(l)); }

  async close() {
    if (!this.browser) return;
    await this.browser.close().catch(() => {});
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Proportional memory (Pss, bytes) of this harness's Chromium processes by type, read from /proc
// (Linux only; {} elsewhere). With software WebGL the GPU process holds what a phone keeps in video memory.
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

// Resolves 'ok' when done() is true, 'error' as soon as any client reports a
// script error, or 'timeout'.
async function waitUntil(clients, done, seconds) {
  const end = Date.now() + seconds * 1000;
  while (Date.now() < end) {
    if (clients.some((c) => c.errors.length)) return 'error';
    if (done()) return 'ok';
    await sleep(250);
  }
  return done() ? 'ok' : 'timeout';
}

// ---------------------------------------------------------------- scenarios

// Each scenario: run(ctx) returns {ok, notes[]}. ctx has base (page server),
// newRelay(), and client(label).
const scenarios = [];
// `--quick`: the checks that catch most breakage in about 5 minutes (load, fights, the pins, download size, two-player,
// the figures and the fallback look). Names given with --quick are run as well.
const QUICK = ['load', 'hall-find', 'duel-win', 'duel-loss', 'duel-deflect', 'duel-lock', 'duel-slam', 'duel-pack', 'duel-group', 'duel-mercy', 'duel-sworn', 'duel-group-heal', 'duel-group-hex', 'pin-content', 'pin-figures',
  'pin-hud', 'pin-scenes', 'budget', 'pvp', 'rig', 'classic', 'hall-test', 'gear'];
function scenario(name, describe, run, slow = false) { scenarios.push({ name, describe, run, slow }); }

function errorNotes(clients) {
  const notes = [];
  for (const c of clients) for (const e of c.errors.slice(0, 3)) notes.push(`${c.label}: script error: ${e}`);
  return notes;
}

// Run one client with the given game args until a line matching `finish`
// appears (or `fail` does, or time runs out). `verify(lines)` may return a
// string describing what is wrong with what it printed.
async function solo(ctx, { args, finish, fail, seconds, verify, heroIsRig }) {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = finish;
  // COMBAT_TICK=1: the same scenario under tick combat (docs/TICK_COMBAT.md).
  if (process.env.COMBAT_TICK && !args.includes('--combat=tick')) args = [...args, '--combat=tick'];
  await c.start(ctx.base, args, [relay.url]);
  const r = await waitUntil([c], () => c.find(finish) || (fail && c.find(fail)), seconds);
  const notes = errorNotes([c]);
  let ok = r === 'ok';
  if (r === 'timeout') notes.push(`no line matching ${finish} within ${seconds}s`);
  if (ok && fail && c.find(fail)) { ok = false; notes.push(`saw: ${c.find(fail)}`); }
  if (ok) {
    const problem = verify && verify(c.lines);
    if (problem) { ok = false; notes.push(problem); }
  }
  if (ok && heroIsRig) {
    // The hero must BE the rig (a pack without the rig assets would quietly show the primitive hero).
    const hl = c.lines.filter((l) => /^(LAND|WORLD) /.test(l));
    const bad = hl.find((l) => !/ hero=rig\b/.test(l));
    if (!hl.length || bad) { ok = false; notes.push(`the hero is not the rig: ${bad || 'no LAND/WORLD line'}`); }
  }
  notes.push(...c.lines.filter((l) => GAME_LINE.test(l)).slice(-3).map((l) => `saw: ${l.slice(0, /^GROUP/.test(l) ? 1200 : 150)}`));
  return { ok, notes };
}

const GAME_LINE = /^(LAND|WORLD|HERO|TOUR|RESULT|GROUP|GATHER|PVP|ACT1|ACT2|QSAVE|WAR|ENDING|SPAREFLAG|A3CHECK|HALL)/;
const lineOf = (lines, re) => lines.find((l) => re.test(l));

// ---- 1. load

scenario('load', 'title screen loads and the world builds (bot idles in it), no script errors', async (ctx) => {
  const relay = await ctx.newRelay();
  const notes = [];
  // Plain page, as a player gets it: boot, tap past the title, picture must not be blank.
  const plain = await ctx.client('plain');
  await plain.start(ctx.base, [], [relay.url]);
  await sleep(16000);
  for (let i = 0; i < 2; i++) {
    await plain.page.mouse.click(VW / 2, VH * 0.6);
    await sleep(3000);
  }
  const shot = await plain.page.screenshot();
  notes.push(...errorNotes([plain]));
  if (plain.errors.length === 0 && shot.length < 3000) notes.push(`screen looks blank (${shot.length} byte screenshot)`);
  await plain.close();
  if (notes.length) return { ok: false, notes };
  // Same page, but the pvp_a bot: the world builds without a title and says so.
  return solo(ctx, { args: ['--autoplay=pvp_a'], finish: /^LAND /, seconds: 60, heroIsRig: true });
});

// ---- 2. solo duels

const expectResult = (re) => (lines) => {
  const l = lineOf(lines, /^RESULT /);
  return re.test(l) ? null : `expected ${re}, got: ${l}`;
};

scenario('duel-win', 'a bot beats a Field Thrall in a standalone duel', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--wild=thrall'], finish: /^RESULT /, seconds: 120,
  verify: expectResult(/^RESULT win Field Thrall .* foes=1$/),
}));

scenario('duel-loss', 'an idle bot loses a standalone duel', (ctx) => solo(ctx, {
  args: ['--autoplay=idle', '--wild=thrall'], finish: /^RESULT /, seconds: 120,
  verify: expectResult(/^RESULT lose Field Thrall .* foes=0$/),
}));

scenario('duel-gear', 'a bot with bow, spell and skills beats a bandit', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--wild=bandit', '--equip=hunters_bow,ember_bolt', '--skills=20'], finish: /^RESULT /, seconds: 150,
  verify: expectResult(/^RESULT win Gibbet Wood Bandit /),
}));

scenario('gear', 'dungeon gear (docs/GEAR_EFFECTS.md): ranks, fusing, spares, a hall\'s drops and its door\'s skills by the rules; then duels where a bot bleeds, burns, mends, takes a blow on a paper double and wards, and where thorns, a mirror, a snare and a keen edge do their work; and Old Sumi\'s set: eleven pieces, each drawn, dropping, fusing and in the hero\'s hand', async (ctx) => {
  const wants = [
    [['--autoplay=gather', '--gear-test'], /^GEARTEST DONE/, (lines) => {
      const bad = lines.filter((l) => /^GEARTEST FAIL/.test(l));
      return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^GEARTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^GEARTEST ok/.test(l)).length > 30 ? null : 'the rules did not all run')
        || (new Set(lines.map((l) => (/^MJ weapon (sumi_\w+) in /.exec(l) || [])[1]).filter(Boolean)).size === 8 ? null : 'not all eight sumi blades came into the hand');
    }],
    [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.9', '--equip=unwritten_pair,heron_kasa,heron_robe,heron_lily', '--fx=bleed,double,frost_ward'], /^GEARFX /,
      (lines) => (lines.some((l) => /^GEARFX mended=(?!0\.0 )\S+ bled=[1-9].* doubles=[1-9].* warded=[1-9]/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
    [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.6', '--fx=thorns,mirror,snare,keen,steady,shock'], /^GEARFX /,
      (lines) => (lines.some((l) => /^GEARFX .* (thorned=(?!0\.0 )\S+ .*|snared=[1-9]\d* .*|keen=[1-9])/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
    [['--autoplay=perfect', '--wild=thirteenth', '--skills=18', '--fx=mirror'], /^GEARFX /,
      (lines) => (lines.some((l) => /^GEARFX .* mirrored=(?!0\.0 )\S+/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
    [['--autoplay=x', '--wild=bandit', '--skills=20', '--equip=reet_big_brush,tall_hat,good_smock,unfinished_scroll'], /^RESULT /, expectResult(/^RESULT win Gibbet Wood Bandit /)],
  ];
  const runs = await Promise.all(wants.map(([args, finish, verify]) => solo(ctx, { args, finish, seconds: 200, verify })));
  return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
});

scenario('arms', 'generated weapons (docs/ARMS.md): the same seed is the same weapon, bounds by level, 2,000 names, the bag and its cap, saves, fusing, the stand-in other players see; then a duel won with one', async (ctx) => {
  const runs = await Promise.all([
    solo(ctx, { args: ['--autoplay=gather', '--arms-test'], finish: /^ARMSTEST DONE/, seconds: 200, verify: (lines) => {
      const bad = lines.filter((l) => /^ARMSTEST FAIL/.test(l));
      return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^ARMSTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^ARMSTEST ok/.test(l)).length > 45 ? null : 'the rules did not all run');
    } }),
    solo(ctx, { args: ['--autoplay=x', '--wild=bandit', '--skills=20', '--forge=7:16:rarity=legend,quirk=oversized,family=greatsword'], finish: /^RESULT /, seconds: 150,
      verify: (lines) => (lines.some((l) => /^FORGED f_00000007 .*"quirk":"oversized"/.test(l)) ? null : 'no FORGED line') || expectResult(/^RESULT win Gibbet Wood Bandit /)(lines) }),
  ]);
  return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
});

const WEAR = ['helm', 'armour', 'shield'].map((slot, i) => `--forge-wear=${i + 1}:16:slot=${slot},school=root_court,rarity=epic,effect=steady,quirk=`);
scenario('wear', 'generated armour (docs/ARMS.md, "Armour"): quiet until its pack is here, the same seed is the same piece, bounds by level, every school\'s bonus with two pieces, three and its blade, the cap, saves, fusing, the stand-ins; then a duel won in three Old Pine pieces, whose thorns are the set\'s alone', async (ctx) => {
  const runs = await Promise.all([
    solo(ctx, { args: ['--autoplay=gather', '--wear-test'], finish: /^WEARTEST DONE/, seconds: 200, verify: (lines) => {
      const bad = lines.filter((l) => /^WEARTEST FAIL/.test(l));
      return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^WEARTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^WEARTEST ok/.test(l)).length > 75 ? null : 'the rules did not all run');
    } }),
    solo(ctx, { args: ['--autoplay=x', '--wild=keeper', '--skills=20', '--botmiss=0.75', '--forge=4:16:school=root_court', ...WEAR], finish: /^GEARFX /, seconds: 150,
      verify: (lines) => (lines.some((l) => /^WEARSET root_court 3\/3 blade=true thorns \+6%/.test(l)) ? null : 'no WEARSET line') || expectResult(/^RESULT win Ruin Keeper /)(lines)
        || (lines.some((l) => /^GEARFX .* thorned=(?!0\.0 )\S+/.test(l)) ? null : 'no thorns: ' + lines.filter((l) => /^GEARFX/.test(l)).join()) }),
  ]);
  return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
});

// The duels count each proc's fires: `PROCS id=n ...`. The perfect robot parries, returns shots and breaks guards every time.
scenario('procs', 'a weapon\'s procs (docs/GEAR_EFFECTS.md, "Procs"): every one of them set off by the rules, with stacks, cooldowns and caps; then duels where they fire: parries, chains, dodges and blows taken, returned shots, and a group\'s kills; none against a player', async (ctx) => {
  const fired = (...ids) => (lines) => {
    const l = lineOf(lines, /^PROCS /) || 'no PROCS line';
    const quiet = ids.filter((id) => !new RegExp(` ${id}=[1-9]`).test(l));
    return quiet.length ? `${quiet.join(', ')} never fired: ${l}` : null;
  };
  const wants = [
    [['--autoplay=gather', '--procs-test'], /^PROCTEST DONE/, (lines) => {
      const bad = lines.filter((l) => /^PROCTEST FAIL/.test(l));
      return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^PROCTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^PROCTEST ok/.test(l)).length >= 30 ? null : 'the rules did not all run');
    }],
    [['--autoplay=perfect', '--wild=thirteenth', '--skills=18', '--procs=answering_steel:3,borrowed_thunder:3,kettle_smoke:3'], /^PROCS /, fired('answering_steel', 'borrowed_thunder', 'kettle_smoke')],
    [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.7', '--procs=third_bell:3,red_bargain:2,shed_skin:1'], /^PROCS /, fired('third_bell', 'red_bargain', 'shed_skin')],
    [['--autoplay=perfect', '--party=bandit,poacher,bandit', '--skills=14', '--procs=tally_cord:3,arrow_tithe:3,merit_beads:3'], /^PROCS /, fired('tally_cord', 'arrow_tithe', 'merit_beads')],
  ];
  const runs = await Promise.all(wants.map(([args, finish, verify]) => solo(ctx, { args, finish, seconds: 200, verify })));
  const versus = await pvp(ctx, 1, ['--procs=third_bell:3,glass_oath:3']);
  if (!versus.lines.some((l) => /^DUELEND /.test(l)) || versus.lines.some((l) => /^PROCS /.test(l))) { versus.ok = false; versus.notes.push('procs were at work against a player, or that duel never ended'); }
  runs.push(versus);
  return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
});
// Every single boss's trick between its blows (docs/BOSS_ACTS.md), answered rightly by the robot, and nine answered wrongly.
// A fight stops at the first line that says how it went; one with no line by its end failed. Two at a time.
scenario('boss-acts', 'the bosses\' own tricks (docs/BOSS_ACTS.md): the toll, the bow, the stuck maul, the bolts, the Regent\'s orders, the tide, the breath, the verse, the grave, the ledger, the rocks, the dance, the stoop, the snore, the lights, the big finish, the three pulls, the ballot and the knocks, each answered; twelve answered wrongly', async (ctx) => {
  const tower = (n) => ['--kind=guardian', `--floor=${n}`, '--skills=25'];
  const wild = (id, lv = 30) => [`--wild=${id}`, `--skills=${lv}`];
  const runs = [
    ['toll', 'right', tower(1)], ['bow', 'right', tower(2)], ['stuck', 'right', [...tower(3), '--skills=14']], ['bolts', 'right', tower(4)], ['says', 'right', tower(5)],
    ['breath', 'right', wild('gaz')], ['ledger', 'right', wild('jamsheed')], ['dance', 'right', wild('dancing_bear')], ['stoop', 'right', wild('peregrine', 40)],
    ['legged', 'right', wild('rombald'), 'perfect'], ['verse', 'right', [...wild('precentor'), '--botmiss=0']], ['grave', 'right', wild('king', 35)],
    ['tide', 'wrong', [...wild('abbess', 45), '--botmiss=0.97']],
    ['snore', 'right', [...tower(1), '--act=snore']], ['lights', 'right', [...tower(1), '--act=lights']], ['flash', 'right', [...tower(1), '--act=flash']],
    ['snore', 'wrong', [...tower(1), '--act=snore']], ['lights', 'wrong', [...tower(1), '--act=lights']], ['flash', 'wrong', [...tower(1), '--act=flash']],
    ['pulls', 'right', wild('foreman')], ['ballot', 'right', wild('mayor_both', 35)], ['knock', 'right', wild('knocker_up')],
    ['pulls', 'wrong', wild('foreman')], ['ballot', 'wrong', wild('mayor_both', 35)], ['knock', 'wrong', wild('knocker_up')],
    ['toll', 'wrong', tower(1)], ['bow', 'wrong', tower(2)], ['bolts', 'wrong', tower(4)], ['says', 'wrong', tower(5)], ['breath', 'wrong', wild('gaz')], ['dance', 'wrong', wild('dancing_bear')],
  ];
  const rows = [];
  let next = 0;
  const worker = async () => {
    while (next < runs.length) {
      const [act, how, args, bot] = runs[next++];
      const want = new RegExp(`^ACT ${act} ${how}\\b`);
      let r;
      for (let go = 0; go < 2; go++) {  // the fight's own dice can end it before the trick comes: once more
        const own = makeContext(ctx.base);  // closed with its fight: two dozen pages left open slow the last ones down
        try { r = await solo(own.ctx, { args: [`--autoplay=${bot || 'x'}`, '--botmiss=0.2', ...args, `--acts=${how}`], finish: new RegExp(`${want.source}|^RESULT `), seconds: 90, verify: (lines) => (lines.some((l) => want.test(l)) ? null : 'no such line') }); } finally { await own.cleanup(); }
        if (r.ok) break;
      }
      rows.push([act, how, r]);
    }
  };
  await Promise.all([worker(), worker()]);
  const bad = rows.filter(([, , r]) => !r.ok);
  return { ok: !bad.length, notes: bad.length ? bad.flatMap(([act, how, r]) => [`${act} ${how}: ${r.notes.join(' | ')}`]) : [`${rows.length} fights, every trick answered as meant`] };
}, true);

scenario('duel-deflect', 'a bot sends an archer\'s arrows back (perfect deflects) and wins', (ctx) => solo(ctx, {
  args: ['--autoplay=perfect', '--wild=poacher', '--skills=20'], finish: /^RESULT /, seconds: 150,
  verify: expectResult(/^RESULT win .* perfect=[1-9]\d* .* hits_taken=0 /),
}));

scenario('duel-lock', 'a guardian\'s heavy blow, parried, binds the blades; the bot drags and overpowers it, and wins', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--kind=guardian', '--floor=3', '--skills=20', '--heavy'], finish: /^RESULT /, seconds: 200,
  verify: (lines) => (lines.some((l) => /^LOCK won/.test(l)) ? null : 'no LOCK won line') || expectResult(/^RESULT win Gravemaul /)(lines),
}));

scenario('duel-slam', 'a foe that only leaps and slams (red circle at the feet): the bot dodges every slam and wins', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--wild=thrall', '--slam', '--figures=kaykit'],  // this duel starts at boot: the default figures' first load (one long frame) would fall on the first slam
  finish: /^RESULT /, seconds: 150,
  verify: (lines) => (lines.some((l) => /^SLAM dodged/.test(l)) ? null : 'no SLAM dodged line') || expectResult(/^RESULT win .* hits_taken=0 /)(lines),
}));

// Tick combat (docs/TICK_COMBAT.md; `--combat=tick`, off by default): the duel runs on a fixed clock and the bot's fight
// is decided by its own dice (`--tickseed=`), so the same seed must play the same fight tick for tick. Two runs of one
// seed: both are won, and their "TICK <n> <what>" lines (every attack, parry, dodge, cut, opening and the end, with the
// tick each fell on) are the same.
scenario('duel-tick', 'tick combat (--combat=tick): a bot wins duels on the tick clock, and the same seed twice gives the same tick log', async (ctx) => {
  const notes = [];
  // A short fight that must be won, and a long one against a guardian (feints, heavy blows, blade locks, posture).
  for (const [name, args, want] of [
    ['thrall', ['--autoplay=x', '--wild=thrall', '--tickseed=7'], /^RESULT win Field Thrall .* foes=1$/],
    ['guardian', ['--autoplay=x', '--kind=guardian', '--floor=2', '--skills=20', '--tickseed=11'], /^RESULT \w+ /]]) {
    const logs = [];
    for (const run of [1, 2]) {
      let log = [];
      const res = await solo(ctx, {
        args: [...args, '--combat=tick'], finish: /^RESULT /, seconds: 200,
        verify: (lines) => { log = lines.filter((l) => /^TICK \d+ /.test(l)); return expectResult(want)(lines); },
      });
      if (!res.ok || process.env.TICK_LOG) notes.push(...res.notes.map((x) => `${name} run ${run}: ${x}`));
      if (process.env.TICK_LOG) notes.push(...log);
      if (!res.ok) return { ok: false, notes };
      logs.push(log);
    }
    const [a, b] = logs;
    notes.push(`${name}: ${a.length} tick log lines, the same in both runs; last: ${a[a.length - 1]}`);
    const need = ['atk', 'parry', 'cut', 'open', 'end'].filter((w) => !a.some((l) => new RegExp(`^TICK \\d+ ${w}\\b`).test(l)));
    if (need.length) return { ok: false, notes: [...notes, `${name}: tick log has no ${need.join(', ')} line`] };
    const at = a.findIndex((l, i) => l !== b[i]);
    if (at >= 0 || a.length !== b.length) {
      const i = at >= 0 ? at : Math.min(a.length, b.length);
      notes.pop();
      return { ok: false, notes: [...notes, `${name}: the two runs differ at line ${i + 1} (${a.length} and ${b.length} lines): "${a[i]}" and "${b[i]}"`] };
    }
  }
  return { ok: true, notes };
});

scenario('duel-pack', 'a duel against several foes at once runs to a result', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--wild=thrall', '--pack=2', '--skills=20'], finish: /^RESULT /, seconds: 180,
}));

// A group fight (duel_group.gd, docs/GROUP_FIGHTS.md): every member strikes, the bot answers flanks' blades toward them and
// sends shots back. Tick combat, so that the bot's timing does not hang on the frame rate; then the same on the plain clock,
// with a flank weak enough to die of its own arrow, and four foes held to two by a law. `flank=` counts the flanks' beats alone.
function groupLine(lines) {
  const l = lineOf(lines, /^GROUP /);
  if (!l) return null;
  const pairs = (key) => Object.fromEntries((new RegExp(`(?:^| )${key}=(\\S+)`).exec(l) || ['', ''])[1].split(',').filter((x) => x.includes(':')).map((x) => x.split(':')).map(([k, v]) => [k, Number(v)]));
  const from = /(?: )from=(\S+)/.exec(l)[1].split(',').map((x) => Number(x.split(':')[1]));
  const num = (key) => Number(new RegExp(` ${key}=([\\d.]+)`).exec(l)[1]);
  return { line: l, from, flank: pairs('flank'), num, mend: pairs('mend'), landed: pairs('landed'), cut: pairs('cut'), mire: pairs('mire'), plays: pairs('plays') };
}
// Steps of a group scenario: [name, args, want(g, lines) -> what is wrong or null]; the bot plays each to a result.
async function groupRuns(ctx, runs) {
  const notes = [];
  for (const [name, args, want] of runs) {
    const res = await solo(ctx, { args: [...(args.some((a) => a.startsWith('--autoplay=')) ? [] : ['--autoplay=x']), ...args], finish: /^RESULT /, seconds: 150,
      verify: (lines) => {
        const g = groupLine(lines);
        if (!g) return 'no GROUP line';
        const foes = /foes=(\d+)/.exec(lineOf(lines, /^RESULT /));
        return want(g, lines) || (/ result=win /.test(g.line) && Number(foes[1]) !== g.from.length ? `won, but ${foes[1]} kills banked of ${g.from.length}` : null);
      } });
    notes.push(...res.notes.map((n) => `${name}: ${n}`));
    if (!res.ok) return { ok: false, notes };
  }
  return { ok: true, notes };
}
scenario('duel-group', 'a mixed party fights at once: every member strikes, a flank is parried, a shot is sent back, a flank dies of one, a law caps the party, a fallen foe is revived', async (ctx) => {
  const runs = [
    ['mixed', ['--party=striker:brute,archer:poacher,striker:brute', '--skills=12', '--combat=tick', '--tickseed=5'], (g) =>
      (g.from.length !== 3 || g.from.some((n) => n < 1) ? 'a member of the party never struck' : null)
      || (g.flank.parry + g.flank.perfect < 1 ? 'no flank blade was parried' : null)
      || (g.flank.deflect < 1 ? 'no flank shot was deflected' : null)
      || (g.num('mingap') < 0.5 ? 'two beats landed too close together' : null)],
    ['shot kill', ['--party=keeper,poacher', '--skills=20', '--flankhp=0.02'], (g) => (g.num('shotkills') < 1 ? 'no flank died of its own shot' : null)],
    ['law', ['--party=thrall,thrall,thrall', '--skills=20', '--law=party:2'], (g) => (g.from.length !== 2 ? 'the party law was not kept' : null)],
    ['revive', ['--party=thrall,poacher,thrall', '--skills=12', '--revive=0', '--combat=tick', '--tickseed=5'], (g, lines) => (lines.some((l) => /^REVIVED 0/.test(l)) ? null : 'the first foe to fall never stood up again')],
  ];
  return groupRuns(ctx, runs);
});

// A party that beat the hero gives more room next time (duel_group.gd `mercy`): a defeat is counted, and a win wipes the count.
scenario('duel-mercy', 'a defeat by a party is remembered, eases the next fight against it, and a win wipes it', (ctx) => groupRuns(ctx, [
  ['beaten', ['--party=keeper,seer,keeper', '--skills=1', '--botmiss=1', '--combat=tick', '--tickseed=3'], (g, lines) => (lines.some((l) => /^MERCY after=lose now=0 next=1/.test(l)) ? null : 'the defeat was not counted')],
  ['eased', ['--party=thrall,poacher,thrall', '--skills=12', '--mercy=2', '--combat=tick', '--tickseed=5'], (g, lines) => (g.num('mercy') !== 2 ? 'the ease was not on' : null)
    || (g.num('mingap') < 0.95 ? 'two beats landed closer than the eased gap' : null) || (lines.some((l) => /^MERCY after=win now=2 next=0/.test(l)) ? null : 'the win did not wipe the count')],
]));

// A sworn party (groups.json `parties.sworn`, for heroes of 25 and up; duel_group.gd `sworn`): its captain calls plays of their own,
// and its fall ends them. The same party unsworn has neither.
scenario('duel-sworn', 'a sworn party stands above a level 30 hero, plays its captain\'s plays, and loses heart when the captain falls', (ctx) => groupRuns(ctx, [
  ['sworn', ['--sworn', '--party=pyre,pyre,tender', '--skills=30', '--combat=tick', '--tickseed=5', '--law=play_first:0.5'], (g, lines) =>
    (!/ sworn=lost/.test(g.line) ? 'the captain\'s fall was not felt' : null) || (!/plays=\S*sworn_/.test(g.line) ? 'no play of the captain\'s was seen' : null)
    || (lines.some((l) => /captain down/.test(l)) ? null : 'the party never faltered')],
  ['plain', ['--party=pyre,pyre,tender', '--skills=30', '--combat=tick', '--tickseed=5', '--law=play_first:0.5'], (g) => (/sworn/.test(g.line) ? 'a plain party behaved as a sworn one' : null)],
]));

// The healer (duel_roles.gd): a chant left alone heals; one is broken by the sidearm, which flies at the healer by itself; one by
// turning on the healer and cutting it.
scenario('duel-group-heal', 'a healer mends its ally; the sidearm breaks a chant; so does turning on the healer', (ctx) => {
  const tick = ['--combat=tick', '--tickseed=3', '--law=play_first:0.5'];
  return groupRuns(ctx, [
    ['mended', ['--party=brute,mender', '--skills=8', '--botheal=0', ...tick], (g) => (g.mend.done < 1 || g.mend.healed < 1 ? 'no mend was completed' : null)],
    ['sidearm', ['--party=brute,mender', '--skills=12', '--botheal=1', '--equip=throwing_knives', ...tick], (g) =>
      (g.mend.broken < 1 ? 'no chant was broken' : null) || (g.mend.done > 0 ? 'a mend was completed all the same' : null)],
    ['faced', ['--party=brute,mender', '--skills=12', '--botheal=1', ...tick], (g) =>
      (g.num('switches') < 1 ? 'the bot never turned on the healer' : null) || (g.mend.broken < 1 ? 'no chant was broken' : null)],
  ]);
});

// The hexer: each seal, landed alone (`--seal=`), does what it says, and one is cut by a swipe down.
scenario('duel-group-hex', 'each seal lands and does its work: Bind refuses the sealed parry, Mire stops the dodge refill, Veil hides the guides; a seal is cut', (ctx) => {
  const run = (seal, ...args) => [`--seal=${seal}`, '--party=gaz,hexer', '--skills=30', '--combat=tick', '--tickseed=3', '--law=seal_rest:1', ...args];
  return groupRuns(ctx, [
    ['bind', run('bind', '--botseal=1', '--botforget'), (g) => (g.landed.bind < 1 ? 'Bind never landed' : null) || (g.num('refused') < 1 ? 'the sealed parry was not refused' : null)],
    ['mire', run('mire', '--botseal=1', '--botspend'), (g) => (g.landed.mire < 1 ? 'Mire never landed' : null)
      || (g.mire.short < 1 ? 'the hero was never short of a dodge under Mire' : null) || (g.mire.refill > 0 ? 'dodges refilled under Mire' : null)],
    ['veil', run('veil', '--botseal=1'), (g, lines) => (g.landed.veil < 1 ? 'Veil never landed' : null) || (lines.some((l) => /^VEILED /.test(l)) ? null : 'the guides were not told to hide')],
    ['cut', run('veil'), (g) => (g.cut.veil < 1 ? 'no seal was cut' : null) || (g.landed.veil > 0 ? 'a seal landed on a bot that cuts them all' : null)],
  ]);
});

scenario('duel-tower', 'a tower guardian duel (floor 1) runs to a result', (ctx) => solo(ctx, {
  args: ['--autoplay=x', '--kind=guardian', '--floor=1'], finish: /^RESULT /, seconds: 180,
  verify: expectResult(/^RESULT \w+ The Cinder Warden /),
}));

// The camera fit (duel_fit.gd): every foe stands whole on the screen, its head and headgear under the name panel.
// The first client starts a duel with the Abbess, then faces each foe in turn (`--fit-tour`, duel_bot.gd), at 16:9, and
// is resized to a narrow window on the last; the second is a tall window from the start. FIT_SHOTS=DIR keeps a picture
// of each (FIT_VIEW=WxH sets the first client's window and drops the second, FIT_KEYS=a,b,c its foes, FIT_CLOSE=a,b the
// foes also shot close, FIT_ARGS how the duel is reached in place of --autoplay=idle --wild=, for one in the world).
const FIT_FOES = ('abbess,king,jamsheed,guardian1,guardian2,guardian3,guardian4,guardian5,gaz,precentor,raider,' +
  'brute,keeper,seer,pyre,wight,bandit,hexer,thrall,poacher,mender,herbalist,chanter,bonesetter,sutra,tender,elite1,elite2,elite3,elite4,elite5,' +
  'barguest,dancing_bear,peregrine,heron,wickkeeper,unwritten,thirteenth,shears,thunderhide,glassblower,dashi').split(',');
scenario('duel-fit', 'every tall foe stands whole on the screen in a duel: head under the name panel, feet in view; an ordinary one keeps the normal framing', async (ctx) => {
  const notes = [];
  let ok = true;
  const shots = process.env.FIT_SHOTS;
  const size = (s, d) => { const [width, height] = (s || d).split('x').map(Number); return { width, height, dpr: 1 }; };
  const keys = process.env.FIT_KEYS ? process.env.FIT_KEYS.split(',') : FIT_FOES;
  const close = (process.env.FIT_CLOSE ?? 'abbess,king,jamsheed,guardian4,wight').split(',').filter((k) => keys.includes(k));
  const runs = [['wide', size(process.env.FIT_VIEW, '640x360'), keys, { width: 817, height: 645 }],
    ['narrow', size(null, '390x844'), ['abbess', 'king', 'jamsheed', 'thrall'], null]];
  if (process.env.FIT_VIEW) runs.pop();
  for (const [label, view, foes, then] of runs) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(label, view);
    const how = process.env.FIT_ARGS ? process.env.FIT_ARGS.split(' ') : ['--autoplay=idle', `--wild=${foes[0]}`];
    await c.start(ctx.base, [...how, `--fit-tour=${foes.join(',')}`, ...(label === 'wide' && close.length ? [`--fit-close=${close.join(',')}`] : []), `--fit-hold=${shots ? 6 : 0.3}`], [relay.url]);
    let taken = 0;
    const end = Date.now() + 600 * 1000;
    while (Date.now() < end && !c.find(/^FITTOUR done/) && !c.errors.length) {
      await sleep(250);
      if (!shots) continue;
      const due = c.lines.filter((l) => /^(FITCHECK \S+ shot=home|FITVIEW) /.test(l));
      while (taken < due.length) {
        const [, key, shot] = /foe=(\w+) shot=(\w+)/.exec(due[taken++]);
        await sleep(600);
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `${key}-${view.width}x${view.height}${shot === 'home' ? '' : `-${shot}`}.png`) }).catch(() => {});
      }
    }
    if (then && !c.errors.length) {
      await c.page.setViewportSize(then);
      await waitUntil([c], () => c.find(/^FITTOUR resized/), 90);
    }
    notes.push(...errorNotes([c]));
    const lines = c.lines.filter((l) => /^FITCHECK /.test(l));
    const want = foes.length + (label === 'wide' ? 5 * close.length : 0) + (then ? 1 : 0);
    if (lines.length !== want) { ok = false; notes.push(`${label}: wanted ${want} FITCHECK lines, saw ${lines.length}`); }
    const bad = [];
    lines.forEach((l, i) => {
      const kv = Object.fromEntries(l.split(' ').slice(1).map((p) => p.split('=')));
      // Under the panel (or, in the finisher, the cinematic bar) by most of the margin (3% of the screen; the fit aims at
      // all of it), feet on the screen; and no step back for a foe of ordinary height. A punch only has to clear it.
      const margin = kv.shot === 'punch' ? 0.02 : 0.025;
      const good = Number(kv.height) > 1 && Number(kv.top_px) >= Number(kv.panel_px) + margin * Number(kv.screen_px) &&
        Number(kv.feet_px) <= Number(kv.screen_px) && (kv.foe !== 'wight' || Number(kv.cam_tall) === 0);
      if (!good) { ok = false; bad.push(l); }
      if (kv.shot === 'home') notes.push(`${good ? 'ok ' : 'BAD'} ${label}${then && i === lines.length - 1 ? ' resized' : ''}: ${l.slice(9)}`);
    });
    notes.push(`${label}: ${lines.length - bad.length} of ${lines.length} shots whole${bad.map((l) => `\n        BAD ${l}`).join('')}`);
    await c.close();
  }
  return { ok, notes };
}, true);

// ---- 2b. tower walls (world_bot.gd): the tower opens directly (--shot-when=towermap
// with no --shot only routes the land to the tower) and the bot works in logic steps.

const towerDone = (lines) => lineOf(lines, /^TOWERBOT DONE /) || '';
const towerNum = (l, k) => { const m = new RegExp(`\\b${k}=(\\d+)`).exec(l); return m ? Number(m[1]) : NaN; };

scenario('tower-walls', 'wall bot: walls drawn where blocked, duels stand fighters on floor, stress walks never inside or stuck', (ctx) => solo(ctx, {
  args: ['--shot-when=towermap', '--towerbot=walls'], finish: /^TOWERBOT DONE /, seconds: 900,
  verify: (lines) => {
    const l = towerDone(lines);
    const bad = ['inside', 'stuck', 'clip', 'spawn_bad', 'wall_mismatch', 'duel_inside', 'duel_stuck', 'thin_cross',
      'real_duel_stuck', 'real_mismatch', 'frame_inside', 'frame_stuck', 'frame_unstuck'].filter((k) => towerNum(l, k) !== 0);
    if (bad.length) return `nonzero ${bad.join(', ')}: ${l}`;
    if (!/ real=ok\b/.test(l)) return `the real duel did not run: ${l}`;
    if (!lines.some((x) => /^TOWERBOT frames /.test(x))) return 'the per-frame pass did not run';
    if (lines.some((x) => /^UNSTUCK /.test(x))) return `the safety net fired during the sweep: ${lineOf(lines, /^UNSTUCK /)}`;
    return null;
  },
}));

scenario('tower-unstuck', 'hero put inside walls is freed within 1s (UNSTUCK line), and unstuck() steps back', (ctx) => solo(ctx, {
  args: ['--shot-when=towermap', '--towerbot=net'], finish: /^TOWERBOT DONE /, seconds: 300,
  verify: (lines) => {
    const l = towerDone(lines);
    if (towerNum(l, 'net_bad') !== 0 || !(towerNum(l, 'net_ok') >= 4) || !/ manual=ok\b/.test(l)) return `safety net failed: ${l}`;
    const n = lines.filter((x) => /^UNSTUCK tier=\d+ from=.* why=inside/.test(x)).length;
    return n >= 4 ? null : `expected 4 UNSTUCK lines, saw ${n}`;
  },
}));

// ---- 3. world tour

// On the road north the bot is sometimes caught by a strong foe and loses,
// depending on frame timing; it happens with unchanged code. That says nothing
// about the build, so only that outcome is retried. A script error, a timeout
// or a wrong result still fails on the first attempt.
const TOUR_ATTEMPTS = 3;
scenario('tour', 'tour bot walks to the tower, wins tier 1 and enters tier 2', async (ctx) => {
  const earlier = [];
  for (let attempt = 1; ; attempt++) {
    const res = await solo(ctx, {
      args: ['--autoplay=tour'], finish: /^WORLD tier=2 /, fail: /^TOUR hero fell/, seconds: 240, heroIsRig: true,
      verify: (lines) => {
        if (!lines.some((l) => /^LAND /.test(l)) || !lines.some((l) => /^WORLD tier=1 /.test(l))) return 'did not pass through the land and tier 1';
        const wins = lines.filter((l) => /^RESULT win /.test(l)).length;
        return wins >= 2 ? null : `only ${wins} duel win(s) before tier 2`;
      },
    });
    const fell = !res.ok && res.notes.some((n) => /^saw: TOUR hero fell/.test(n)) && !res.notes.some((n) => /script error/.test(n));
    if (!fell || attempt === TOUR_ATTEMPTS) return { ok: res.ok, notes: [...earlier, ...res.notes] };
    earlier.push(`attempt ${attempt}: the bot lost a fight on the road; retrying`);
  }
}, true);

// ---- 4. gather

scenario('gather', 'gather bot mines, crafts and takes the task', (ctx) => solo(ctx, {
  args: ['--autoplay=gather'], finish: /^GATHER /, seconds: 120, heroIsRig: true,
  verify: (lines) => {
    const l = lineOf(lines, /^GATHER /);
    if (/mats=\{\s*\}/.test(l)) return `nothing gathered: ${l}`;
    if (!/mats=\{[^}]*: [1-9]/.test(l)) return `no material count above zero: ${l}`;
    if (!/made=\["/.test(l)) return `nothing made: ${l}`;
    if (!/task=\w+/.test(l)) return `no task taken: ${l}`;
    return null;
  },
}));

// ---- 4a2. War mode, phase 1: `--autoplay=war` (game/scripts/war.gd) puts three bot players (war_bot.gd) into the
// rules layer (war_sim.gd) for 600 ticks, 60 s of game time. They must bank materials, and a second run with the same
// seed must print the same hash of the tick log.
scenario('war-boot', 'War: three bots gather and bank for 60 s of ticks; two runs with one seed give the same tick log', async (ctx) => {
  const notes = [];
  const done = [];
  for (const run of [1, 2]) {
    const res = await solo(ctx, { args: ['--autoplay=war', '--war-seed=44'], finish: /^WAR done /, seconds: 180 });
    const line = res.notes.map((n) => n.replace(/^saw: /, '')).find((l) => /^WAR done /.test(l)) || '';
    notes.push(...res.notes.filter((n) => !/^saw: /.test(n)), `run ${run}: ${line || 'no WAR done line'}`);
    if (!res.ok) return { ok: false, notes };
    done.push(line);
  }
  const field = (l, k) => (l.match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
  let ok = true;
  const banks = JSON.parse(field(done[0], 'banks') || '{}');
  if (field(done[0], 'ticks') !== '600') { ok = false; notes.push(`ran ${field(done[0], 'ticks')} ticks, not 600`); }
  if (Object.keys(banks).length !== 3) { ok = false; notes.push('not three bots'); }
  if (!(Number(field(done[0], 'banked')) > 0) || !Object.values(banks).some((n) => n > 0)) { ok = false; notes.push('no bot banked anything'); }
  if (!/^[0-9a-f]{64}$/.test(field(done[0], 'hash')) || done[0] !== done[1]) { ok = false; notes.push('the two runs differ'); }
  return { ok, notes };
});

// ---- 4a3. War mode, phase 3: `--autoplay=war --war-fort` (war_fort_bot.gd) has a bot clan of three found itself,
// plant its banner and build a timber fort with a store, a tower and a workshop that makes arrows; a fourth bot, of no
// clan, walks up and is shot (one arrow from the clan store a shot); the clan stops paying, so the walls decay over the
// war days (`--war-day=600` makes a day one minute of ticks; `--war-speed=10` runs ten ticks a frame); the raider
// hacks the gate and the banner down, the fort falls and its store is looted. Two runs must print the same lines.
// `WAR save ok` says the state came back whole from JSON mid-fight and that a phase 1 state still loads.
scenario('war-fort', 'War: a bot clan builds a fort, its tower shoots a raider with the store\'s arrows, unpaid upkeep decays the walls, the banner breaks and the fort falls; two runs with one seed give the same tick log', async (ctx) => {
  const notes = [];
  const done = [];
  let saves = true;
  for (const run of [1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`bot${run}`);
    c.stopRe = /^WAR done /;
    await c.start(ctx.base, ['--autoplay=war', '--war-fort', '--war-seed=44', '--war-day=600', '--war-speed=10'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^WAR done /), 280);
    const fort = c.find(/^WAR fort /) || '';
    const line = c.find(/^WAR done /) || '';
    if (c.find(/^WAR save /) !== 'WAR save ok') notes.push(`run ${run}: ${c.find(/^WAR save /) || 'no WAR save line'}`), (saves = false);
    notes.push(...errorNotes([c]), `run ${run}: ${fort || 'no WAR fort line'}`, `run ${run}: ${line || 'no WAR done line'}`);
    if (r !== 'ok') return { ok: false, notes };
    done.push(`${fort}\n${line}`);
  }
  const field = (k) => (done[0].match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
  const num = (k) => Number(field(k));
  let ok = true;
  const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
  const built = JSON.parse(field('built') || '{}');
  need(built.store >= 1 && built.tower >= 1 && built.workshop >= 1 && built.gate >= 1 && built.wall >= 8, `the fort is not whole: built ${JSON.stringify(built)}`);
  need(num('shots') > 0 && num('made') > 0, 'the tower never shot the raider');
  need(num('made') - num('shots') === num('arrows_left'), `arrows: ${field('made')} made, ${field('shots')} shot, ${field('arrows_left')} left in the store`);
  need(num('unpaid') >= 1 && num('wall_low') < 100, `no decay: ${field('unpaid')} unpaid days, lowest wall at ${field('wall_low')} percent`);
  need(field('fell') === 'broken' && num('forts') === 0, `the fort did not fall with its banner (fell=${field('fell')})`);
  need(num('deflected') > 0, 'the raider never deflected a tower\'s arrow');
  need(saves, 'the state does not survive a save, or an older save does not load');
  need(/^[0-9a-f]{64}$/.test(field('hash')) && done[0] === done[1], 'the two runs differ');
  return { ok, notes };
});

// ---- 4a5. War mode, phase 4: `--autoplay=war --war-raid` (war_raid_bot.gd) sets two forts down ready (the Magpies'
// with timber walls, a stone wall behind the south one, an iron gate, a tower and a full store; the Jackdaws' with a
// store of raw materials and a workshop), then the Jackdaws play by commands alone: gather the carriage's logs, forge
// bars, make shot and powder, load the parts, assemble a light cannon (`--war-assemble=300`: 30 s of ticks, not ten
// minutes), load it, push it to the Magpies' fort, break the timber wall and the stone wall behind it, try the iron
// gate, break the store open under the tower's arrows, walk in and loot it. The game prints `WARS <tick> <event>
// key=value...` for the siege's events. Every shot must take one powder and one shot, the timber wall must go before
// the stone one, the iron gate must stand unhurt, the store must be looted, `WAR rules ok` must say the rules the raid
// does not show hold (a mortar breaks iron, splash, a broken workshop's parts, capture, smashing, the keg, an older
// save), and a second run with the same seed must print the same lines.
scenario('war-raid', 'War: a bot clan makes powder, shot and a light cannon, pushes it to a fort, breaches a timber wall then a stone wall, cannot hurt iron, and loots the store; two runs with one seed give the same tick log', async (ctx) => {
  const notes = [];
  const runs = [];
  for (const run of [1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`bot${run}`);
    c.stopRe = /^WAR done /;
    await c.start(ctx.base, ['--autoplay=war', '--war-raid', '--war-seed=44', '--war-speed=10', '--war-assemble=300'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
    const raid = c.find(/^WAR raid /) || '';
    const line = c.find(/^WAR done /) || '';
    notes.push(...errorNotes([c]), `run ${run}: ${c.find(/^WAR rules /) || 'no WAR rules line'}`, `run ${run}: ${c.find(/^WAR stage /) || 'no WAR stage line'}`,
      `run ${run}: ${raid || 'no WAR raid line'}`, `run ${run}: ${line || 'no WAR done line'}`);
    if (r !== 'ok') return { ok: false, notes };
    runs.push({ log: c.lines.filter((l) => /^WARS /.test(l)), end: `${raid}\n${line}`, rules: c.find(/^WAR rules /) || '' });
  }
  let ok = true;
  const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
  const ev = runs[0].log.map((l) => {
    const p = l.split(' ');
    const o = { t: Number(p[1]), e: p[2] };
    for (const kv of p.slice(3)) { const i = kv.indexOf('='); o[kv.slice(0, i)] = kv.slice(i + 1); }
    return o;
  });
  const of = (e) => ev.filter((x) => x.e === e);
  const field = (k) => (runs[0].end.match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
  const count = (list, k) => list.reduce((n, x) => n + Number((JSON.parse(x.items || '{}'))[k] || 0), 0);
  const made = of('made');
  const loaded = of('cannon_loaded');
  const fired = of('cannon_fired');
  const hits = of('ball_hit');
  const gone = of('piece_gone');
  need(runs[0].rules === 'WAR rules ok', `the rules check: ${runs[0].rules || 'no line'}`);
  need(of('gathered').some((x) => /_log$/.test(x.mat)) && of('deposited').length > 0, 'no logs were gathered and stored for the carriage');
  need(count(made, 'iron_bar') >= 4 && count(made, 'carriage') >= 1 && count(made, 'stone_shot') > 0 && count(made, 'powder') > 0,
    `made ${count(made, 'iron_bar')} bars, ${count(made, 'carriage')} carriages, ${count(made, 'stone_shot')} shot, ${count(made, 'powder')} powder`);
  const begun = of('assemble_begun')[0];
  const cannon = of('cannon_made')[0];
  need(of('parts_loaded').length > 0 && begun && cannon && cannon.k === 'light' && cannon.t - begun.t >= Number(begun.ticks) - 1,
    `assembly: begun ${begun ? begun.t : 'never'}, made ${cannon ? cannon.t : 'never'}`);
  need(of('cannon_grip').some((x) => x.on === 'true') && of('cannon_grip').some((x) => x.on === 'false'), 'the cannon was not pushed and let go');
  // One powder and one shot a shot: what the cannon and the firer hold after each is one less than before it.
  let powder = count(loaded, 'powder') + 2;
  let shot = count(loaded, 'stone_shot') + 2;
  const bad = [];
  for (const f of fired) {
    powder--; shot--;
    if (Number(f.powder) !== powder || Number(f.shots) !== shot) bad.push(`shot ${f.id} at tick ${f.t}: ${f.powder} powder and ${f.shots} shot left, expected ${powder} and ${shot}`);
    const h = hits.find((x) => x.id === f.id);
    if (!h || h.t !== Number(f.lands)) bad.push(`shot ${f.id} did not land on tick ${f.lands}`);
  }
  notes.push(...bad.slice(0, 5));
  need(fired.length >= 4 && bad.length === 0, `${fired.length} shots, ${bad.length} of them off`);
  need(fired.some((f) => f.from === 'load') && fired.some((f) => f.from === 'bag'), 'powder was not taken from the cannon and then from the bag');
  const wall = (tier) => hits.find((x) => x.k === 'wall' && x.tier === tier);
  const broke = (tier) => gone.find((g) => g.why === 'broken' && hits.some((h) => h.slot === g.n && h.tier === tier && h.k === 'wall'));
  need(broke('timber') && broke('stone') && broke('timber').t < broke('stone').t && wall('stone') && wall('stone').t > broke('timber').t,
    `breaches: timber ${broke('timber') ? broke('timber').t : 'never'}, stone ${broke('stone') ? broke('stone').t : 'never'}`);
  const iron = hits.filter((x) => x.tier === 'iron');
  need(iron.length > 0 && iron.every((x) => x.dmg === '0') && !gone.some((g) => iron.some((x) => x.slot === g.n)), `iron: ${iron.length} hits, damage ${iron.map((x) => x.dmg).join(',')}`);
  const store = gone.find((g) => g.k === 'store');
  need(store && of('sack').some((x) => x.t === store.t) && of('looted').length > 0 && Number(field('looted')) > 0 && of('looted').every((x) => x.t > broke('stone').t),
    `the store: broken ${store ? store.t : 'never'}, looted ${field('looted')}`);
  need(Number(field('tower_shots')) > 0 && of('shot').every((x) => x.clan === 'c1') && of('downed').length === 0, `the tower shot ${field('tower_shots')} times, ${of('downed').length} downed`);
  need(Number(field('pyre')) > 0 && field('astray') === '0', `pyre salt: ${field('pyre')} spots, ${field('astray')} outside the deadly regions`);
  need(/^[0-9a-f]{64}$/.test(field('hash')) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
  return { ok, notes };
});

// ---- 4a4. War mode, phase 2: `--autoplay=war --war-fight` puts three hunter bots (war_bot.gd: a greatsword, a bow, a
// longsword) and the hero, played by a fourth bot through the hero's own commands, outside the town to fight for 2400
// ticks. The game prints `WARF <tick> <event> key=value...` for every swing, parry, dodge, shot, deflect and downing
// (war_fight.gd). A parry must fall on the tick its swing said it lands on, and a deflect on its shot's, each inside
// its window and perfect only on the landing tick itself; a slam must be dodged, the hero must take part, somebody
// must go down, the hero's keys and gestures must all be taken by the fight (`WAR input`: the hand sends a key or a
// touch of each kind through the HUD's way in once), and a second run with the same seed must print the same lines.
scenario('war-fight', 'War: bots and a bot-played hero fight in the world; parries and deflects land on the ticks their blows named, a slam is dodged, someone is downed; two runs with one seed give the same tick log', async (ctx) => {
  const notes = [];
  const runs = [];
  for (const run of [1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`bot${run}`);
    c.stopRe = /^WAR done /;
    await c.start(ctx.base, ['--autoplay=war', '--war-fight', '--war-seed=44', '--war-speed=10'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
    const fight = c.find(/^WAR fight /) || '';
    const line = c.find(/^WAR done /) || '';
    notes.push(...errorNotes([c]), `run ${run}: ${fight || 'no WAR fight line'}`, `run ${run}: ${line || 'no WAR done line'}`);
    if (r !== 'ok') return { ok: false, notes };
    runs.push({ log: c.lines.filter((l) => /^WARF /.test(l)), end: `${fight}\n${line}`, keys: c.find(/^WAR input /) || '' });
  }
  let ok = true;
  const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
  const ev = runs[0].log.map((l) => {
    const p = l.split(' ');
    const o = { t: Number(p[1]), e: p[2] };
    for (const kv of p.slice(3)) { const i = kv.indexOf('='); o[kv.slice(0, i)] = kv.slice(i + 1); }
    return o;
  });
  const of = (e) => ev.filter((x) => x.e === e);
  const swings = of('swing');
  const shots = of('shot');
  const bad = [];
  let perfect = 0;
  for (const x of of('parried')) {
    const s = swings.find((w) => w.p === x.by && w.at === x.p && Number(w.lands) === x.t);
    const left = Number(x.left);
    if (!s) bad.push(`parry at tick ${x.t} (${x.p} against ${x.by}) has no swing landing on that tick`);
    else if (Number(s.w) !== x.t - s.t || s.k === 'slam') bad.push(`parry at tick ${x.t}: the swing was a ${s.k} begun on ${s.t} with windup ${s.w}`);
    if (!(left >= 1 && left <= Number(x.win)) || (x.perfect === 'true') !== (left === 1)) bad.push(`parry at tick ${x.t}: left=${x.left} win=${x.win} perfect=${x.perfect}`);
    if (x.perfect === 'true') perfect++;
  }
  for (const x of of('deflected')) {
    const s = shots.find((w) => w.id === x.id && w.p === x.p && Number(w.lands) === x.t);
    const left = Number(x.left);
    if (!s) bad.push(`deflect at tick ${x.t} (${x.p}, shot ${x.id}) has no shot landing on that tick`);
    else if (Number(s.fly) !== x.t - s.t) bad.push(`deflect at tick ${x.t}: shot ${x.id} left on ${s.t} to fly ${s.fly}`);
    if (!(left >= 1 && left <= Number(x.win)) || (x.perfect === 'true') !== (left === 1)) bad.push(`deflect at tick ${x.t}: left=${x.left} win=${x.win} perfect=${x.perfect}`);
  }
  notes.push(...bad.slice(0, 6));
  const hero = (x) => x.p === 'me' || x.by === 'me';
  need(bad.length === 0, `${bad.length} parries or deflects off their tick`);
  need(of('parried').length > 0 && perfect > 0, `parries: ${of('parried').length}, perfect: ${perfect}`);
  need(of('deflected').length > 0, 'no arrow was deflected');
  need(of('dodged').some((x) => x.k === 'slam'), 'no slam was dodged');
  need(!ev.some((x) => x.e === 'parried' && swings.some((w) => w.k === 'slam' && w.p === x.by && Number(w.lands) === x.t && w.at === x.p)), 'a slam was parried');
  need(of('downed').length > 0, 'nobody was downed');
  need(of('parried').some(hero) && swings.some((w) => w.p === 'me') && swings.some((w) => w.at === 'me'), 'the hero took no part in the fight');
  need(swings.some((w) => w.p !== 'me' && w.at !== 'me'), 'no bot fought a bot');
  need(runs[0].keys === 'WAR input taken=8 of 8', `the hero's keys and gestures: ${runs[0].keys || 'no WAR input line'}`);
  const hash = (runs[0].end.match(/ hash=(\S+)/) || [])[1] || '';
  need(/^[0-9a-f]{64}$/.test(hash) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
  notes.push(`tick log: ${runs[0].log.length} lines, sha256 ${crypto.createHash('sha256').update(runs[0].log.join('\n')).digest('hex').slice(0, 16)}`);
  return { ok, notes };
});

// ---- 4a6. War mode, phase 5: `--autoplay=war --war-death` (war_death_bot.gd). First the death zones' rules are played
// on a sim of their own and printed as `WARD rule <name> key=value...` lines, ending in `WAR rules ok`: the zone of
// every region, nothing hurt or lost in the town, a bag drop (gear kept) and its sack looted, a full loot (gear
// dropped) with the respawn at the clan's banner, spawn protection, the Wanted mark and its bounty, a mark running out,
// a save, and a grave sack going when its time is up. Then five bots play by commands alone: a griefer with a greatsword
// downs gatherers with the starting kit outside Ballusbag until it is Wanted, and a bounty hunter downs it and is paid
// (`WARD <tick> <event> key=value...`). A second run with the same seed must print the same lines.
scenario('war-death', 'War: nothing is lost in town, a bag drop keeps the gear, full loot takes it, a grave sack is looted and expires, respawn at banner or town with protection, a griefer becomes Wanted and a bounty hunter is paid; two runs with one seed give the same tick log', async (ctx) => {
  const notes = [];
  const runs = [];
  for (const run of [1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`bot${run}`);
    c.stopRe = /^WAR done /;
    await c.start(ctx.base, ['--autoplay=war', '--war-death', '--war-seed=44', '--war-speed=10'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
    const death = c.find(/^WAR death /) || '';
    const line = c.find(/^WAR done /) || '';
    notes.push(...errorNotes([c]), `run ${run}: ${c.find(/^WAR rules /) || 'no WAR rules line'}`, `run ${run}: ${death || 'no WAR death line'}`, `run ${run}: ${line || 'no WAR done line'}`);
    if (r !== 'ok') return { ok: false, notes };
    runs.push({ log: c.lines.filter((l) => /^WARD /.test(l)), end: `${death}\n${line}`, rules: c.find(/^WAR rules /) || '' });
  }
  let ok = true;
  const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
  const kv = (parts) => { const o = {}; for (const p of parts) { const i = p.indexOf('='); o[p.slice(0, i)] = p.slice(i + 1); } return o; };
  const rule = {};
  const ev = [];
  for (const l of runs[0].log) {
    const p = l.split(' ');
    if (p[1] === 'rule') rule[p[2]] = Object.assign(kv(p.slice(3)), { line: l });
    else ev.push(Object.assign(kv(p.slice(3)), { t: Number(p[1]), e: p[2] }));
  }
  const R = (name) => rule[name] || { line: `no WARD rule ${name} line` };
  const of = (e) => ev.filter((x) => x.e === e);
  need(runs[0].rules === 'WAR rules ok', `the rules check: ${runs[0].rules || 'no line'}`);
  let r = R('zones');
  need(r.town === 'safe' && r.meadow === 'bag' && r.forest === 'bag' && r.quarry === 'bag' && r.ashlands === 'full' && r.ruins === 'full' && r.marsh === 'full', `zones: ${r.line}`);
  r = R('town');
  need(r.refused === 'true' && r.hp === '100' && r.bag === '3' && r.garlic === '100' && r.sacks === '0', `the town: ${r.line}`);
  r = R('bag');
  need(r.zone === 'bag' && r.to === 'town' && r.w === 'wardens_brand' && r.r === 'hunters_bow' && r.bag === '0' && r.purse === '0' && r.oak_log === '3' && r.garlic === '100'
    && r.wardens_brand === undefined, `bag drop: ${r.line}`);
  r = R('loot');
  need(r.bag === '3' && r.garlic === '200' && r.sacks === '0', `looting the grave sack: ${r.line}`);
  r = R('full');
  need(r.zone === 'full' && r.to === 'banner' && r.w === 'iron_longsword' && r.r === '' && r.wardens_brand === '1' && r.hunters_bow === '1' && r.pine_log === '2'
    && r.garlic === '40' && Number(r.from_banner) <= 500, `full loot: ${r.line}`);
  r = R('protection');
  need(r.held === 'true' && Number(r.first_hit) >= Number(r.until) && r.ends_on_attack === 'true', `spawn protection: ${r.line}`);
  r = R('wanted');
  need(r.marked_after === '3' && r.bounty === '50' && r.garlic === '0' && r.stash === '20', `the Wanted mark: ${r.line}`);
  r = R('bounty');
  need(r.paid === '50' && r.hunter_garlic === '150' && r.wanted === '0' && r.claimed === 'true', `the bounty: ${r.line}`);
  r = R('more');
  need(r.expired === 'true' && r.equipped === 'stormcleaver' && r.stays_out === 'true' && r.goes_bare === 'true', `expiry of a mark, equipping, bots and zones: ${r.line}`);
  r = R('expiry');
  need(r.there_before === 'true' && r.gone === 'true', `a grave sack's time: ${r.line}`);
  // The bots: the griefer's third far weaker kill marks it, and the bounty hunter is paid what the mark said.
  const downed = of('downed');
  const mark = of('wanted')[0];
  const marks = of('wanted');
  const paid = of('bounty')[0];
  const weak = downed.filter((x) => x.by === 'bot0' && x.weak === 'true');
  need(mark && mark.p === 'bot0' && weak.filter((x) => x.t <= mark.t).length === 3 && weak[2].t === mark.t, `the griefer: ${weak.length} far weaker kills, Wanted at ${mark ? mark.t : 'never'}`);
  need(downed.length > 0 && downed.every((x) => x.zone === 'bag' || x.zone === 'full') && downed.every((x) => x.to === 'town'), 'a bot went down in the town, or stood up somewhere other than Ballusbag');
  need(paid && paid.p === 'bot4' && paid.of === 'bot0' && paid.garlic === marks[marks.length - 1].bounty && Number(paid.garlic) >= 50
    && downed.some((x) => x.t === paid.t && x.p === 'bot0' && x.by === 'bot4' && x.weak === 'false')
    && of('wanted_end').some((x) => x.t === paid.t && x.p === 'bot0' && x.why === 'claimed'), `the bounty: ${paid ? `${paid.garlic} garlic to ${paid.p} at ${paid.t}` : 'never paid'}`);
  need(of('sack').length > 0 && of('sack').every((x) => downed.some((d) => d.sack === x.n)), 'a sack that is nobody\'s grave sack');
  const hash = (runs[0].end.match(/ hash=(\S+)/) || [])[1] || '';
  need(/^[0-9a-f]{64}$/.test(hash) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
  notes.push(`tick log: ${runs[0].log.length} lines, sha256 ${crypto.createHash('sha256').update(runs[0].log.join('\n')).digest('hex').slice(0, 16)}`);
  return { ok, notes };
});

// ---- 4b. world agility (docs/COMBAT_RULES.md section 6, acceptance in section 9)

// `--autoplay=gather --agility`: the hero moves by the real movement code on a cleared lane,
// fed a scripted stick; the game prints AGILITY lines measured in game time (see
// overworld_bot.gd). Each check below quotes the spec number beside the measured one.
function parseAgility(lines) {
  const out = {};
  for (const l of lines) {
    const m = /^AGILITY (\w+) (.*)$/.exec(l);
    if (!m) continue;
    const kv = {};
    for (const part of m[2].split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1);
    }
    (out[m[1]] = out[m[1]] || []).push(kv);
  }
  return out;
}

scenario('agility', 'world movement: run, sprint, turns, dash and its limits match COMBAT_RULES section 6', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^AGILITY (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--agility'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^AGILITY (done|fail)/), 420);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no AGILITY done within 420s (${r})`); return { ok: false, notes }; }
  if (c.find(/^AGILITY fail/)) return { ok: false, notes: [...notes, c.find(/^AGILITY fail/)] };
  const a = parseAgility(c.lines);
  const g = (name, key = null, i = 0) => {
    const row = a[name] && a[name][i];
    if (!row) return NaN;
    return key === null ? row : (row[key] === undefined ? NaN : (isNaN(Number(row[key])) ? row[key] : Number(row[key])));
  };
  const rows = [];
  // [label, spec, measured, ok]
  const num = (label, spec, name, key, lo, hi, i = 0) => {
    const v = g(name, key, i);
    rows.push([label, spec, Number.isFinite(v) ? v.toFixed(3) : 'missing', Number.isFinite(v) && v >= lo && v <= hi]);
  };
  const flag = (label, spec, name, key, want) => {
    const v = g(name, key);
    rows.push([label, spec, String(v), String(v) === String(want)]);
  };
  num('sprint: 100 u at full stick, flat off-road (s)', '<= 9.0', 'sprint', 't100', 0, 9.0);
  num('run speed reached by (s)', '0.25', 'sprint', 'run_t', 0.15, 0.35);
  num('sprint starts after (s)', '1.0', 'sprint', 'sprint_t', 0.95, 1.15);
  num('sprint top speed reached by (s)', '1.0 + 0.4', 'sprint', 'top_t', 1.3, 1.6);
  num('sprint top speed (u/s)', '12.5', 'sprint', 'top', 12.4, 12.6);
  num('stopping from sprint: time (s)', '12.5/60 = 0.21', 'stop', 'time', 0.15, 0.3);
  num('walk at stick 0.7 (u/s)', '0.7 x 5.5 = 3.85', 'walk', 'speed', 3.75, 3.95);
  num('camera look-ahead at sprint (u)', 'max 2.5', 'sprint', 'look_max', 2.3, 2.5001);
  num('camera look-ahead at walk 0.7 (u)', '3.85 x 0.25 = 0.96', 'walk', 'look_max', 0.8, 1.1);
  num('camera FOV at sprint (deg)', '66', 'sprint', 'fov_max', 65.5, 66.1);
  num('turn 90 deg at run (s)', '90/540 = 0.167', 'turn_run', 't_yaw', 0.12, 0.21);
  num('turn 90 deg at walk (s)', '90/720 = 0.125', 'turn_walk', 't_yaw', 0.09, 0.17);
  num('turn 60 deg at sprint (s)', '60/300 = 0.2', 'turn_sprint60', 't_yaw', 0.15, 0.26);
  flag('sprint kept through a 60 deg turn', 'kept', 'turn_sprint60', 'sprint_after', true);
  flag('sprint lost on a 120 deg turn', 'lost', 'turn_sprint120', 'sprint_after', false);
  num('  ... how fast it is lost (s)', '< 0.25', 'turn_sprint120', 't_lost', 0, 0.1);
  flag('sprint lost when stick drops to 0.7', 'lost', 'sprint_slow', 'sprint_after', false);
  flag('sprint lost when blocked', 'lost', 'sprint_block', 'sprint_after', false);
  num('  ... speed after hitting the wall (u/s)', '~0', 'sprint_block', 'speed_after', 0, 0.5);
  num('dash distance (u)', '4.5 +/- 0.3', 'dash', 'dist', 4.2, 4.8);
  num('dash duration (s)', '<= 0.25', 'dash', 'dur', 0.18, 0.25);
  const pb = g('dash', 'pips_before'), pa = g('dash', 'pips_after'), du = g('dash', 'dur');
  const cost = pb - (pa - 0.6 * du);
  rows.push(['dash cost (pips; refill over the dash removed)', '1', Number.isFinite(cost) ? cost.toFixed(3) : 'missing', Math.abs(cost - 1) < 0.05]);
  flag('dash tries at 0 .1 .3 .4 .8 1.2 1.6 1.85 s (T accepted)', 'TFFTTFFT (lockout 0.35, 3 pips)', 'dash', 'tries', 'TFFTTFFT');
  num('i-frames: last sampled on at (s)', '< 0.18', 'dash', 'iframe_last', 0.14, 0.1801);
  num('i-frames: first sampled off at (s)', '>= 0.18', 'dash', 'iframe_off', 0.18, 0.22);
  num('camera FOV peak in a dash (deg)', '70', 'dash', 'fov_max', 69.5, 70.1);
  for (let i = 0; i < 4; i++) num(`dash ${i + 1} distance (u)`, '4.5 +/- 0.3', 'dash_each', 'dist', 4.2, 4.8, i);
  flag('dash into a wall 2 u ahead stops', 'stops', 'dash_wall', 'stopped', true);
  num('  ... distance covered (u)', '< 2.0', 'dash_wall', 'dist', 0.1, 2.0);
  flag('  ... hero not left inside it', 'false', 'dash_wall', 'hero_blocked', false);
  flag('dash toward water 2 u ahead stops', 'stops', 'dash_water', 'stopped', true);
  num('  ... distance covered (u; the shore is found in 0.5 u steps, so up to 2.5)', '<= 2.5', 'dash_water', 'dist', 0.1, 2.5);
  flag('  ... hero not left in water', 'false', 'dash_water', 'in_water', false);
  num('road run (u/s)', '11.4', 'road', 'run', 11.3, 11.5);
  num('road sprint (u/s)', '15.0', 'road', 'sprint', 14.8, 15.3);
  const kinds = Object.keys(relay.counts);
  rows.push(['relay message kinds seen', 'none new (none)', kinds.length ? kinds.join(',') : 'none', kinds.length === 0]);
  let ok = true;
  for (const [label, spec, got, good] of rows) {
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  }
  return { ok: ok && c.errors.length === 0, notes };
}, true);

// ---- 4b1. the hero stands straight after a win: `--autoplay=gather --facing-test=WEAPON` (game/scripts/facing_bot.gd).
// The spinning killing blows (twin blades, greatsword) turn the skeleton's root bone; cut short by the next clip, the
// turn stayed on the hero for good.
scenario('duel-facing', 'after each weapon family\'s killing blow the hero stands, and then walks, facing straight ahead', async (ctx) => {
  const one = async ([weapon, family]) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client(family);
    c.stopRe = /^FACING (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', `--facing-test=${weapon}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^FACING (done|fail)/), 180);
    const notes = errorNotes([c]);
    if (r !== 'ok') notes.push(`${family}: no FACING done within 180s (${r})`);
    const fail = c.find(/^FACING fail/);
    if (fail) notes.push(fail);
    const m = c.lines.map((l) => /^FACING \w+ family=(\w+) cut=(\d+) stood=(\d+) walked=(\d+) swept=(\d+)/.exec(l)).find(Boolean);
    if (m) notes.push(`${m[1]}: turned ${m[2]} deg as the duel ends, ${m[3]} after standing, ${m[4]} after walking, ${m[5]} at worst after a blow cut short (at most 2 wanted from standing on)`);
    return { ok: r === 'ok' && !fail && !!m && m[1] === family && [3, 4, 5].every((i) => Number(m[i]) <= 2), notes };
  };
  const all = await Promise.all([['iron_longsword', 'longsword'], ['twin_fangs', 'twin'], ['pyre_greatsword', 'greatsword'], ['hay_reaper', 'scythe']].map(one));
  return { ok: all.every((a) => a.ok), notes: all.flatMap((a) => a.notes) };
});

// ---- 4b2. the running jump: `--autoplay=gather --jump-test` (game/scripts/jump_bot.gd). The land
// keeps its obstacles; the movement code is stepped by hand, so the numbers are game time.
scenario('build', 'home building: a one-cell house goes up by the rules (costs, refusals), blocks, lets the hero in by its door, survives a save and comes down for its materials', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^BUILD (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--build-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^BUILD (done|fail)/), 300);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no BUILD done within 300s (${r})`); return { ok: false, notes }; }
  if (c.find(/^BUILD fail/)) return { ok: false, notes: [...notes, c.find(/^BUILD fail/)] };
  let ok = !notes.length;
  for (const l of c.lines) {
    if (!/^BUILD \w+ ok=/.test(l)) continue;
    notes.push(l);
    if (/ ok=false/.test(l)) ok = false;
  }
  return { ok, notes };
});

scenario('clan', 'a clan: its rules, claiming a square of land, the free camp (fence, gate, vault), goods in and out of the vault, a save round trip, the walls raised to timber, stone and iron, broken and mended, the keep up, down and mended, a plan kept, stamped and raised, buildings shot at, broken and mended, watchtowers, and giving the land up', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^CLAN (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--clan-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^CLAN (done|fail)/), 300);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no CLAN done within 300s (${r})`); return { ok: false, notes }; }
  if (c.find(/^CLAN fail/)) return { ok: false, notes: [...notes, c.find(/^CLAN fail/)] };
  let ok = !notes.length;
  for (const l of c.lines) {
    if (!/^CLAN \w+ ok=/.test(l)) continue;
    notes.push(l);
    if (/ ok=false/.test(l)) ok = false;
  }
  return { ok, notes };
});

scenario('raid', 'raids on a clan camp: with nobody home the wall falls, the vault is emptied and the banner goes; a spiked cannon sends them off; the hero fights them on foot; a clan short of power loses an outer square to a stake and takes it back; the rival\'s own camp keeps the hero out until their cannon opens it, and can be robbed and brought down', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^RAID (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--start=raid', '--raid-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^RAID (done|fail)/), 180);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no RAID done within 180s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^RAID \w+ ok=/.test(l));
  notes.push(...rows, ...c.lines.filter((l) => /^RAID text/.test(l)));
  return { ok: rows.length === 16 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('clan-feud', 'the clan war in the story\'s own save: no raids without a clan or for an empty vault, a first raid that spares the banner, the band\'s camp found, grown and brought down, a cannon won and one cast, the banners taken from the bands, lost and won back, the next band, two bands at once, Dunn\'s five quests, a raid cut off by leaving, and an old save', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^FEUD (done|fail)/;
  // FEUD_SHOT=file.png holds the clan's page open at the end for a picture; with FEUD_YARD=1 the prizes at the gate, with FEUD_GUARDS=1 the hired guards.
  if (process.env.FEUD_SHOT) c.stopRe = /^FEUD (fail|shot)/;
  await c.start(ctx.base, ['--autoplay=gather', '--feud', '--feud-test', ...(process.env.FEUD_SHOT ? ['--feud-show'] : []), ...(process.env.FEUD_YARD ? ['--feud-yard'] : []), ...(process.env.FEUD_GUARDS ? ['--feud-yard', '--feud-guards'] : [])], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^FEUD (done|fail|shown)/), 240);
  if (process.env.FEUD_SHOT) {
    await c.page.setViewportSize({ width: 1280, height: 720 });
    await new Promise((ok) => setTimeout(ok, 4000));
    await c.page.screenshot({ path: process.env.FEUD_SHOT });
  }
  const notes = errorNotes([c]);
  if (r !== 'ok') notes.push(`no FEUD done within 240s (${r})`);
  const rows = c.lines.filter((l) => /^FEUD \w+ ok=/.test(l));
  notes.push(...rows, ...c.lines.filter((l) => /^FEUD (text|fail)/.test(l)));
  return { ok: r === 'ok' && rows.length === 28 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// The shared war (war_host.gd, war_online.gd): its server and three players as native processes on the web build's own pack, with
// 60 ms of made-up delay each way, and a browser that opens the page the server hands out. The Linux export template is all it
// needs: `python3 tools/desktop.py --linux` fetches it, or GODOT_BIN names one. Without it a scenario says so and passes.
async function sharedWar(play) {
  const { spawn } = require('child_process');
  const os = require('os');
  const bin = process.env.GODOT_BIN || path.join(os.homedir(), '.cache/bonsai-desktop/4.5.2/linux_release.x86_64');
  if (!fs.existsSync(bin)) return { ok: true, notes: ['NOT RUN: no Godot binary (python3 tools/desktop.py --linux fetches one, or set GODOT_BIN)'] };
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'war-online-'));
  const exe = path.join(dir, 'godot');
  fs.copyFileSync(bin, exe);
  fs.chmodSync(exe, 0o755);
  const pack = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^game_\w+\.wasm$/.test(f)));
  const robots = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^robots_\w+\.wasm$/.test(f)));  // (perf.gd _mount_robots)
  const port = 20000 + Math.floor(Math.random() * 20000);
  const all = [];
  const run = (label, args) => {
    const home = path.join(dir, label);
    fs.mkdirSync(home);
    const p = spawn(exe, ['--headless', '--main-pack', pack, ...args], { env: { ...process.env, AG_ROBOTS: robots, HOME: home, XDG_DATA_HOME: home, XDG_CONFIG_HOME: home, XDG_CACHE_HOME: home } });
    p.text = '';
    p.over = new Promise((done) => p.on('exit', done));
    for (const s of [p.stdout, p.stderr]) s.on('data', (d) => { p.text += d; });
    all.push(p);
    return p;
  };
  const host = (more, label = 'host') => run(label, ['-s', 'res://scripts/war_host.gd', '--', '--offline', `--port=${port}`, `--save=${path.join(dir, 'war.json')}`, '--lag=60', ...(label === 'host' ? ['--fresh'] : []), ...more]);
  const bot = (role, more = []) => run(role, ['--', '--autoplay=gather', '--start=war', '--start-fresh', '--offline', `--war-at=127.0.0.1:${port}`, `--war-bot=${role}`, ...more]);
  // What each bot must have said: so many rows, all of them ok.
  const judge = (bots, want, notes) => {
    let ok = true;
    bots.forEach((b, i) => {
      const rows = b.text.split('\n').filter((l) => /^WARO \w \w+ ok=/.test(l));
      notes.push(...rows.map((l) => l.slice(0, 220)));
      if (rows.length !== want[i] || rows.some((l) => !/ ok=true/.test(l))) { ok = false; notes.push(`player ${i + 1}: ${rows.length} rows, ${want[i]} wanted, all ok`); }
    });
    for (const p of all) for (const l of p.text.split('\n')) if (/SCRIPT ERROR|Parse Error/.test(l)) { ok = false; notes.push(l.slice(0, 200)); }
    return ok;
  };
  try {
    return await play({ dir, port, host, bot, judge });
  } finally {
    all.forEach((p) => p.kill('SIGKILL'));
    await Promise.all(all.map((p) => p.over));
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

scenario('war-raiders', 'the shared war: the game\'s own clan raids a camp: the horn, the raiders and their cannon seen, spiking begun, and with nobody in the way the wall, the vault and the banner go', async () => sharedWar(async ({ host, bot, judge }) => {
  host(['--raid-in=8']);
  const e = bot('e');
  await Promise.race([e.over, sleep(220000)]);
  const notes = [];
  return { ok: judge([e], [9], notes), notes };
}), true);

scenario('war-line', 'the shared war on a bad line: the line dropped again and again in the middle of orders, then the server killed and started again: no goods made or lost', async () => sharedWar(async ({ host, bot, judge }) => {
  const first = host([]);
  const f = bot('f');
  await Promise.race([f.over, new Promise((done) => { const t = setInterval(() => { if (/^WARO f kill/m.test(f.text)) { clearInterval(t); done(); } }, 200); })]);
  first.kill('SIGKILL');
  await first.over;
  await sleep(3000);
  if (f.exitCode === null) host([], 'host2');
  await Promise.race([f.over, sleep(120000)]);
  const notes = [];
  return { ok: judge([f], [5], notes), notes };
}), true);

scenario('war-online', 'the shared war: a server and three players through it: two in one clan by its code, a fight with parries, a cannon, a breach, a robbery carried home, a lost line, a banner pulled down; and a browser joins from the server\'s own page', async (ctx) => sharedWar(async ({ dir, port, host, bot, judge }) => {
  const notes = [];
  const c = await ctx.client('browser');
  // The site as the server hands it out, its page starting the bot that only looks in.
  const site = path.join(dir, 'site');
  fs.mkdirSync(site);
  for (const f of fs.readdirSync(ROOT)) if (/\.(wasm|js|png)$|^(loading|audio|models|art)$/.test(f)) fs.symlinkSync(path.join(ROOT, f), path.join(site, f));
  fs.writeFileSync(path.join(site, 'index.html'), fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8').replace('"args":[]', '"args":["--","--start=war","--autoplay=gather","--war-bot=d"]'));
  const server = host([`--site=${site}`, '--code=AAAAA']);
  const bots = ['a', 'b', 'c'].map((r) => bot(r, ['--war-code=AAAAA']));
  await Promise.race([Promise.all(bots.map((p) => p.over)), sleep(200000)]);
  let ok = judge(bots, [11, 9, 14], notes);
  // The page a friend opens, from the server itself.
  c.stopRe = /^WARO d done/;
  await c.start(`http://127.0.0.1:${port}`, [], []);
  const r = await waitUntil([c], () => c.find(/^WARO d done/), 60);
  const told = c.find(/^WARO d told/) || '';
  notes.push(`browser: ${told || r}`, ...errorNotes([c]));
  ok = ok && / ok=true/.test(told) && c.errors.length === 0 && server.exitCode === null;
  return { ok, notes };
}), true);

scenario('delf', 'the Delf: every ledge is reached by its own jump, the walkway holds, the cache opens once, a drop from a ledge opens a fight with the foe off balance', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^DELF done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^DELF done/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no DELF done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^DELF \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// The cities' two notice boards (board_bot.gd, docs/CITIES.md), on the Act 2 test save.
scenario('board', 'the notice boards of Toffley and Saltcote: each is walked to and read, every city quest on offer is on it with its giver and town, a tap or the keyboard sends the ember trail to the one picked, and the story takes it back', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^BOARD done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--board-test', '--start=act2'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 240);
  const notes = errorNotes([c]);
  notes.push(...c.lines.filter((l) => /^BOARD /.test(l)));
  if (r !== 'ok') notes.push(`no BOARD done within 240s (${r})`);
  return { ok: !!c.find(/^BOARD done: 19 ok, 0 FAIL$/) && c.errors.length === 0, notes };
});

// The high places after the Delf: [check, what it is, its moves, where the camera is asked from (view_bot.gd: x0,z0,x1,z1,step,top)].
for (const [id, what, moves, at] of [
  ['canopy', 'the lookout in Gibbet Wood', 12, '-172,-80,-114,-34,2,18'],
  ['crown', "the King's keep in Kingsrubble", 11, '156,-242,206,-192,2,21'],
  ['mire', 'the drowned hamlet in Mirefen', 13, '-208,118,-152,160,2,18'],
  ['cinder', 'the Cinder Stair in the Ashlands', 13, '20,-228,76,-176,2,18'],
  ['prove', 'the Proving Ground in the Pale Acres', 13, '2,-84,50,-40,1,15'],
  ['brim', 'the rock towers of Brimstone Rocks (the Crow Road, the rope bridge, the Needle, roads and places)', 49, '500,-44,584,36,3,20'],
  ['cove', "Malhollow (Gordle Scar's ledges, the cliff that cannot be walked up, the stair, roads and places)", 26, '420,-186,480,-126,1.5,26'],
]) {
  scenario(id, `${what}: every ledge is reached by its own jump, the ways across hold, the cache opens once, a drop opens a fight, and the camera sees the hero up there`, async (ctx) => {
    const word = id.toUpperCase();
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = new RegExp(`^${word} done`);
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--${id}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 120);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => new RegExp(`^${word} \\w+ ok=`).test(l));
    notes.push(...(r === 'ok' ? rows : [`no ${word} done within 120s (${r})`]));
    const v = await ctx.client('view');
    v.stopRe = /^VIEW done/;
    await v.start(ctx.base, ['--autoplay=gather', '--quality=full', `--view-test=${at}`], [relay.url]);
    const s = await waitUntil([v], () => v.find(/^VIEW done/), 120);
    const m = /views=(\d+) hid=(\d+) lens=(\d+)/.exec(v.find(/^VIEW done/) || '');
    notes.push(...errorNotes([v]), m ? m[0] : `no VIEW done (${s})`);
    const seen = !!m && +m[1] > 500 && +m[2] <= m[1] * 0.02 && +m[3] === 0;
    return { ok: rows.length === moves && rows.every((l) => / ok=true/.test(l)) && seen && c.errors.length + v.errors.length === 0, notes };
  });
}

// Who lives at the top of each climb (overworld_high.gd, high_bot.gd): six to find, seven quests, two feats.
scenario('high', 'the nine who live at the top of the climbs (six in the old land; a cow, a goat and a snail in the east) are drawn and in reach up there, and their eleven quests play: a fall from the nest counts only to the grass, three jumps turn the weathercock, each takes what it asked for, and the tea party needs all six; townsfolk tell a rumour of each once, and it is listed for the scroll until the creature is met', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^HIGH done/;
  await c.start(ctx.base, ['--autoplay=gather', '--quality=full', '--delf-test', '--high'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 260);
  const rows = c.lines.filter((l) => /^HIGH \w+ ok=/.test(l));
  const notes = [...errorNotes([c]), ...(r === 'ok' ? rows : [`no HIGH done within 260s (${r})`, ...rows])];
  return { ok: rows.length === 25 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// Howarth Edge has no climb: its test is the lanterns, the mist and the ghost's walk home (edge_bot.gd, docs/HOWARTH.md).
scenario('edge', 'Howarth Edge: every lantern lights and stays lit, the lit way is unbroken and the mist lies off it, Cath waits, follows, is lost in the dark, found again and seen to the window, and the roads and places are reached', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^EDGE done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--edge-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 240);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^EDGE \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [`no EDGE done within 240s (${r})`]));
  return { ok: r === 'ok' && rows.length === 36 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// The lamp trees of the country roads (elflamp_bot.gd, docs/ELFLAMPS.md).
scenario('elflamps', 'the elflamps: every tree by the twelve roads can be stood at with its road clear, a sign is drawn with keys, swipes and the stick, a wrong stroke begins it again, a lit one is saved, pays Sorcery and keeps foes off, a whole road pays once and all of them pay for the lot', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^ELF done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--elf-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 240);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^ELF \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [`no ELF done within 240s (${r})`]));
  return { ok: r === 'ok' && rows.length === 14 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// Height in a clan's camp (walk_bot.gd): stone walls first, then iron-bound ones, which stand higher and have a third stair.
scenario('walk', "a clan camp's height: the stairs, the fighting step behind timber, stone and iron-bound walls, the wall's top and the watchtower's steps are climbed, the step is walked under, a sword does not reach up it, and it falls with its wall", async (ctx) => {
  const relay = await ctx.newRelay();
  const notes = [];
  let ok = true;
  for (const [wall, moves] of [['palisade', 12], ['rampart', 13], ['bastion', 14]]) {
    const c = await ctx.client(wall);
    c.stopRe = /^WALK (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--walk', `--walk-wall=${wall}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 120);
    const rows = c.lines.filter((l) => /^WALK \w+ ok=/.test(l));
    notes.push(...errorNotes([c]), ...(r === 'ok' ? rows.map((l) => `${wall}: ${l}`) : [`${wall}: no WALK done within 120s (${r})`]), ...c.lines.filter((l) => /^WALK fail/.test(l)));
    ok = ok && r === 'ok' && rows.length === moves && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
  }
  return { ok, notes };
});

// The Three Nabs have no climb either: the test is the fell race (nab_bot.gd, docs/NABS.md).
scenario('nab', 'the Three Nabs: every hill is walked up, a bog slows a runner, a cairn out of turn and a stopped clock count for nothing, the round is run mark by mark and won against Dot with the best time kept and Agility paid, the Long Round is started at its post, stopped by an early clock and run by the road with its seven marks in any order, and the road and places are reached', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^NAB done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--nab-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 480);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^NAB \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [`no NAB done within 480s (${r})`]));
  return { ok: r === 'ok' && rows.length === 34 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

const SEA_ROWS = { a: 17, b: 14, c: 23, d: 15, e: 9, f: 14 };  // the rows each part must say
async function seaParts(ctx, parts) {  // two robots at once, each playing its part (sea_bot.gd, docs/NINJA_CRUISER.md)
  const notes = [];
  let ok = true;
  await Promise.all(parts.map(async (part) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client(part);
    c.stopRe = /^SEAT done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--sea-test=${part}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 240);
    const rows = c.lines.filter((l) => /^SEAT \w+ ok=/.test(l));
    notes.push(...errorNotes([c]), ...rows.map((l) => `${part}: ${l}`), ...(r === 'ok' ? [] : [`${part}: no SEAT done within 240s (${r})`]));
    ok = ok && r === 'ok' && rows.length === SEA_ROWS[part] && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
  }));
  return { ok, notes };
}
// One More Hour.
scenario('sea', 'the ninja cruiser Midnight: Peg\'s boat waits for her word and rows both ways, the stair and deck are walked, a fall overboard ends back aboard, two notes blow away and the third is read, no griffin moves before the Captain\'s order, all seven go over the side inside the hour and fly back when it runs out, the kite is missed and then caught, the hat takes its garlic, the family goes ashore, and the ship is let go of far away and stands again', (ctx) => seaParts(ctx, ['a', 'b']));
// Something for Derek and The Long Way Down; In Broad Daylight.
scenario('sea-wings', 'the griffins forgive and the rival comes: a line pulled too soon or too late catches nothing, seven herring feed seven griffins with Derek last, he is ridden through the nine hoops, the castle, the water and the edge of his air turn him, he lands on the deck and on the quay and comes to a whistle; the Illumination\'s rockets send him home at the third hit, herring silences all four racks, her deck is ground to land and fight on, her captain is beaten, the lamps go out when asked, and Little Alan comes home', (ctx) => seaParts(ctx, ['c', 'd']));
// The King of Nowt; Eight Sleeves; the hoops' board.
scenario('sea-wool', 'the king who tells the sea to stop and the kraken who is knitting: no wave comes before he asks, pressing at air or too soon does nothing, three wet feet begin it again, seven waves sent back leave the ball of wool and its thread over the water; a stranger\'s hoop time comes over the relay onto the ship\'s board in its place and one no griffin could fly is left off; Derek lands on the wool barge, a wrong colour only begins the row again, eight sleeves are knitted, the jumper gets its badge, the ship\'s dragon its hat, and Derek flies home', (ctx) => seaParts(ctx, ['e', 'f']));

// The fell races' times board between players who never meet: one leaves times with the relay (a retained message) and
// closes the game; the next opens it afterwards and must find them chalked up from the relay alone.
scenario('nab-board', 'the fell races\' times board: one player leaves their best times with the relay and goes, a second arrives later and finds them on the board in the right places beside their own and the inn\'s runners, a time no one could run is left off, the heard times are kept in the save, and the board\'s other page lists this week\'s times alone', async (ctx) => {
  const relay = await ctx.newRelay();
  const notes = [];
  const rows = [];
  for (const who of ['a', 'b']) {
    const c = await ctx.client(who);
    c.stopRe = /^NAB done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--nab-board=${who}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 150);
    notes.push(...errorNotes([c]));
    const got = c.lines.filter((l) => /^NAB \w+ ok=/.test(l));
    rows.push(...got);
    notes.push(...(r === 'ok' ? got : [`${who}: no NAB done within 150s (${r})`]));
    if (c.errors.length) rows.push('error');
    await c.close();
  }
  return { ok: rows.length === 10 && rows.every((l) => / ok=true/.test(l)), notes };
});

// The wayside oddities of the four far areas (docs/WAYSIDE.md), desktop tier.
scenario('way', 'the wayside oddities: each of the twelve sites stands on reachable ground and is offered at E, every run of talk goes to its end and pays, the kettle boils only once the hero has walked off, the letter is carried from the postman to the letterbox and back, the cheese is let go and caught, the ninth stone falls for a fidget and stands for stillness, the hopscotch sends a wrong square back to one, the crow takes only the right stone, and the tally of eleven pays once', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('full');
  c.quality = 'full';
  c.stopRe = /^WAY done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 200);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^WAY \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [`no WAY done within 320s (${r})`]));
  return { ok: r === 'ok' && rows.length === 33 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('way-by', 'the byways (the older east\'s oddities): each site stands on reachable ground, the hat is lost to a sprint and carried home at a run, the ducks take a casting vote only from a side, the bush is found three times in three places, the queue is lost by stepping out and won by waiting, the well pays back and shuts, the fingerpost is stopped wrong and then right, and the sums paid are right; then the old land\'s six: a snail bet lost and won, the badger behind the hero three times, the frogs\' hymn trodden wrong and right, the candle lost to the wind and kept, the door walked through shut and open, the cloud herded into its fold', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('full');
  c.quality = 'full';
  c.stopRe = /^BY done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-by-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 330);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^BY \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [`no BY done within 330s (${r})`]));
  return { ok: r === 'ok' && rows.length === 45 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('way-folk', 'the people at the regions\' own buildings: all eighteen stand on reachable ground, the ten talkers talk, and each of the eight odd jobs is played wrong and then right (crows crept up on and run at, pots pulled raw, late and ripe, the eel followed, the pose fidgeted and held, the wedges found, tea to the wrong guest and the right ones, the sword\'s edge gone cold and whetted, the lantern miscounted and answered), and the sums paid are right; and one leaves when a home takes the ground', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('full');
  c.quality = 'full';
  c.stopRe = /^FOLK done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--way-folk-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 330);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^FOLK \w+ ok=/.test(l));
  notes.push(...(r === 'ok' ? rows : [...rows.slice(-6), `no FOLK done within 330s (${r})`]));
  return { ok: r === 'ok' && rows.length === 63 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// The land's playthings (game/land/play.gd, docs/PLAYTHINGS.md): each has a robot game/scripts/play_<name>_bot.gd that prints
// "PLAY <check> ok=true|false ..." for each check, "PLAY done: N" at the end (N: how many checks it made).
for (const [name, what] of [
  ['feet', 'the feel of the feet: a jump just off an edge and one pressed just before landing are made, a tapped Space makes the whole jump and the whole second jump, a ledge just out of reach is pulled up onto and one too high is not, a heavy landing at a run rolls, and the second jump is learnt from its scroll'],
  ['loose', 'things that move when touched: kicked, rolled, bounced off walls, floated, broken by a dash and put back'],
  ['ropes', 'the ropes down from the high places: taken hold of, slid down to the end, let go of half way, and none can be ridden up'],
  ['drums', 'the bouncing drums: thrown up by a landing, higher on the beat, and their course is run'],
  ['stones', 'the Slippy Stones: stones that sink and slip underfoot, crossed by keeping moving, a dunking for standing still'],
]) scenario(`play-${name}`, what, async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('full');
  c.quality = 'full';
  c.stopRe = /^PLAY done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--play=${name}`], [relay.url]);
  const r = await waitUntil([c], () => c.find(c.stopRe), 240);
  const notes = errorNotes([c]);
  const rows = c.lines.filter((l) => /^PLAY \w+ ok=/.test(l));
  const m = /^PLAY done: (\d+)/.exec(c.find(c.stopRe) || '');
  notes.push(...rows, ...(r === 'ok' ? [] : [`no PLAY done within 240s (${r})`]));
  return { ok: r === 'ok' && !!m && rows.length > 0 && rows.length === Number(m[1]) && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

// Places where the camera once stood in a wall, a stall, a gate post or a crag. A single rock may still pass before the hero.
scenario('view', 'the land camera against what is really drawn: at the Cow and Calf, Toffley\'s gate, Ballusbag and a rival clan\'s camp nothing close fills the screen, and the hero is hidden in under 2% of views', async (ctx) => {
  const spots = { crag: '374,134,398,158,3', gate: '286,48,310,72,3', town: '-48,-6,48,42,4', camp: '17,137,43,165,2.5' };
  const notes = [];
  let ok = true;
  await Promise.all(Object.entries(spots).map(async ([name, at]) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client(name);
    c.stopRe = /^VIEW done/;
    await c.start(ctx.base, ['--autoplay=gather', `--view-test=${at}`, ...(name === 'camp' ? ['--start=raid', '--raid-camp=0'] : [])], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^VIEW done/), 150);
    notes.push(...errorNotes([c]));
    const m = /views=(\d+) hid=(\d+) lens=(\d+) under=(\d+) steep=(\d+)/.exec(c.find(/^VIEW done/) || '');
    const good = r === 'ok' && !!m && +m[1] > 200 && +m[2] <= m[1] * 0.02 && +m[3] === 0 && +m[4] === 0 && +m[5] === 0 && c.errors.length === 0;
    notes.push(`${good ? 'ok ' : 'BAD'} ${name}: ${m ? m[0] : `no VIEW done (${r})`}`);
    if (!good) notes.push(...c.lines.filter((l) => /^VIEW (hid|lens|under|steep)/.test(l)).slice(0, 12));
    ok = ok && good;
  }));
  return { ok, notes };
});

scenario('map', 'the maps: the picture agrees with the land, strangers and foes show only near, a hidden camp stays hidden, and the flag, zoom, drag and corner map sizes work', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^MAP done/;
  await c.start(ctx.base, ['--autoplay=gather', '--map-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^MAP done/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no MAP done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^MAP \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('survey', "Nance's posts: each of the fifteen can be stood at and read, what is written is saved, shown on the map, paid once and can be changed, her drawings open their slip, and the last one brings the X and the tin", async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^SURVEY done/;
  await c.start(ctx.base, ['--autoplay=gather', '--map-test', '--survey-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^SURVEY done/), 150);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no SURVEY done within 150s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^SURVEY \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 7 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('hints', 'one-time hints on the land: each comes when it is of use and goes for good once the thing is done; free land is pointed out; one put aside stays away, one ignored comes twice, and the switch turns all off and starts them over', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^HINT done/;
  await c.start(ctx.base, ['--autoplay=gather', '--hints-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^HINT done/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no HINT done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^HINT \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('tally', 'the scroll: kills, makes and garlic are counted where they happen, every foe and recipe in the data has its row, every page draws, and the quest page puts open quests first and FOLLOW leads the trail and lets it go; the page of lands has a leaf and goals for each, and a finished land is settled; FAMOUS draws every thing and every weapon, stamps what is seen and leads to what comes first; HALL FOLK shows who has been met', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^TALLY done/;
  await c.start(ctx.base, ['--autoplay=gather', '--tally-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^TALLY done/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no TALLY done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^TALLY \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 18 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('home', 'who comes to live in Ballusbag: nobody in a fresh land, somebody once their land is LESS BOOKY and its banner at the top, each told of once, on free ground and out of the way of the lamps; a talk is their own, another the next time, and gives a gift once', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^HOME done/;
  await c.start(ctx.base, ['--autoplay=gather', '--home-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^HOME done/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no HOME done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^HOME \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 8 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('shots', 'shots on the land: strength grows with the draw and the weapon, arrows stick and are picked up, a trunk stops them; by hand the view comes to the shoulder and turns with the mouse, the arrow goes where the middle of the screen is, a foe is shoved and keeps the arrow until it falls; a wound goes into the duel; slipping out needs the Agility, and they come after; archers and casters shoot back, a ward or a step aside answers; the starter bow is given once, and each bow with a trick does it, on the land and in a duel; another player\'s arrows are seen, hurt nobody and cannot be picked up', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^SHOTS done/;
  await c.start(ctx.base, ['--autoplay=gather', '--shots-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^SHOTS done/), 240);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no SHOTS done within 240s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^SHOTS \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 39 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('butts', 'the archery ground: its people and its line are there and nothing grows on it, each ring pays what it should, a round lends six arrows and takes them back however it ends, prizes are paid once, the aim takes hold of a moving target, and Gerald\'s four quests can be done', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^BUTTS done/;
  await c.start(ctx.base, ['--autoplay=gather', '--shots-test', '--butts'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^BUTTS done/), 300);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no BUTTS done within 300s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^BUTTS \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 13 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('flock', 'Marigold Tupp\'s sheep trial by Hawton\'s Tup Mart: the bell starts it and gives it up, walking off or travelling away ends it clean, standing still loses, Gladys moves only from behind, Mildred vanishes but never into the pen, a flock herded on foot wins, each prize is paid once, and its three quests can be done', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^FLOCKBOT done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--hcity-flock'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^FLOCKBOT done/), 420);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no FLOCKBOT done within 420s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^FLOCKBOT \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 16 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('crossing', 'Olive Plunkett\'s floats over the Wharr: the gong starts it and gives it up, a float goes under when stood on too long and comes up again, a fall goes back to the bank or the bath with nothing lost, land does not count, giving up in midstream, walking off, travelling away and running out of time end it clean, haste gets wet, a newcomer with Agility 1 can finish on foot and jump alone, each prize is paid once, the tuba must stay dry, and the three quests can be done; then the same crossing on the phone tier', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const tier of ['full', 'safe']) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(tier);
    c.stopRe = /^CROSSBOT done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--crossing-test', `--quality=${tier}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^CROSSBOT done/), 300);
    notes.push(...errorNotes([c]));
    if (r !== 'ok') notes.push(`${tier}: no CROSSBOT done within 300s (${r})`);
    const rows = c.lines.filter((l) => /^CROSSBOT \w+ ok=/.test(l));
    notes.push(...rows.map((l) => `${tier}: ${l}`));
    ok = ok && r === 'ok' && rows.length === 18 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
    await c.close();
  }
  return { ok, notes };
});

scenario('paper', 'the paper round of Howarth\'s street, played with the stick and the use button: a miss is picked up again, handing back, walking off and a duel leave nothing behind, a window swallows a paper, too few papers or too late is lost, the cat bats a paper back and can be run off, a newcomer\'s round and two at a run win with each prize paid once, number ten joins when asked, and Mrs Inkpen\'s three quests can be done', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^PAPER done/;
  await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--paper-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^PAPER done/), 300);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no PAPER done within 300s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^PAPER \w+ ok=/.test(l));
  notes.push(...rows);
  return { ok: rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('dye-rush', 'Dolly Mordant\'s dye rush on Saltcote\'s wharf, played with the stick and the use button on both tiers: a jacket pulled too soon is pale and one left in is ruined, a wrong colour goes in the river, the crow is run off or takes one, giving up, walking off, a duel and nightfall leave nothing behind, a newcomer and a quick hand both fill the line with each prize paid once, and her three quests can be done', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const quality of ['safe', 'full']) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`bot-${quality}`);
    c.quality = quality;
    c.stopRe = /^DYE done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--dye-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^DYE done/), 900);
    notes.push(...errorNotes([c]));
    if (r !== 'ok') notes.push(`${quality}: no DYE done within 900s (${r})`);
    const rows = c.lines.filter((l) => /^DYE \w+ ok=/.test(l));
    notes.push(...rows.map((l) => `${quality}: ${l}`));
    ok = ok && r === 'ok' && rows.length === 17 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0;
    await c.close();
  }
  return { ok, notes };
});

scenario('butts-board', 'the archery ground\'s best-scores board: one player leaves a score with the relay and goes, a second arrives later and finds it in its place beside their own and the straw folk\'s, a score no one could shoot is left off, and the race times travel along', async (ctx) => {
  const relay = await ctx.newRelay();
  const notes = [];
  const rows = [];
  for (const who of ['a', 'b']) {
    const c = await ctx.client(who);
    c.stopRe = /^BOARD done/;
    await c.start(ctx.base, ['--autoplay=gather', '--shots-test', `--butts-board=${who}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 150);
    notes.push(...errorNotes([c]));
    const got = c.lines.filter((l) => /^BOARD \w+ ok=/.test(l));
    rows.push(...got);
    notes.push(...(r === 'ok' ? got : [`${who}: no BOARD done within 150s (${r})`]));
    if (c.errors.length) rows.push('error');
    await c.close();
  }
  return { ok: rows.length === 7 && rows.every((l) => / ok=true/.test(l)), notes };
});

scenario('south-board', 'the best-times boards of the sheep trial and the paper round: one player leaves both times with the relay and goes, a second arrives later and finds them in their place beside their own and the locals\', times nobody could have are left off, and the archery score travels along', async (ctx) => {
  const relay = await ctx.newRelay();
  const notes = [];
  const rows = [];
  for (const who of ['a', 'b']) {
    const c = await ctx.client(who);
    c.stopRe = /^SBOARD done/;
    await c.start(ctx.base, ['--autoplay=gather', '--delf-test', `--hcity-board=${who}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 150);
    notes.push(...errorNotes([c]));
    const got = c.lines.filter((l) => /^SBOARD \w+ ok=/.test(l));
    rows.push(...got);
    notes.push(...(r === 'ok' ? got : [`${who}: no SBOARD done within 150s (${r})`]));
    if (c.errors.length) rows.push('error');
    await c.close();
  }
  return { ok: rows.length === 10 && rows.every((l) => / ok=true/.test(l)), notes };
});

scenario('roof', 'shots in the tower and the halls: an arrow wounds and never kills, a guardian shrugs it off, a foe that is hit comes and the wounds go into the duel; in a hall no piece, door or count changes whatever is shot at', async (ctx) => {
  const run = async (name, args, want) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client(name);
    c.stopRe = /^ROOF done/;
    await c.start(ctx.base, ['--roof-test', ...args], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^ROOF done/), 150);
    const notes = errorNotes([c]);
    const rows = c.lines.filter((l) => /^ROOF \w+ ok=/.test(l));
    if (r !== 'ok') notes.push(`${name}: no ROOF done within 150s (${r})`);
    notes.push(...rows.map((l) => `${name}: ${l}`));
    return { ok: r === 'ok' && rows.length === want && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  };
  const all = [await run('tower', [], 9), await run('hall', ['--hall=still_water', '--hall-floor=2'], 5)];
  return { ok: all.every((r) => r.ok), notes: all.flatMap((r) => r.notes) };
});

scenario('ward', 'a clan ward: a stranger cannot run or jump over a standing wall, a breach lets them in, going out is free, members pass, and it falls with its post', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^WARD (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--ward-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^WARD (done|fail)/), 120);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no WARD done within 120s (${r})`); return { ok: false, notes }; }
  const rows = c.lines.filter((l) => /^WARD \w+ ok=/.test(l));
  notes.push(...rows, ...c.lines.filter((l) => /^WARD fail/.test(l)));
  return { ok: rows.length === 12 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
});

scenario('cleanse', 'BOOOKINESS: kills, hunts and quests raise a region from WELL BOOKY to FUCKING CHILLINGGGGG (banner, healed ground, Kingsrubble capped); calm foes do not start fights, a FIGHT the player picks still does', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^CLEANSE (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--cleanse-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^CLEANSE (done|fail)/), 300);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no CLEANSE done within 300s (${r})`); return { ok: false, notes }; }
  let ok = !notes.length;
  for (const l of c.lines) {
    if (!/^CLEANSE \w+ ok=/.test(l)) continue;
    notes.push(l);
    if (/ ok=false/.test(l)) ok = false;
  }
  return { ok, notes };
});

scenario('jump', 'world jump: height grows with the run-up, a double jump doubles it, a sprint clears the tallest tree (8.6 u) and the river, the lake puts the hero back on its shore, roofs hold them, foes go round houses, and the rules hold', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^JUMP (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--jump-test'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^JUMP (done|fail)/), 420);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no JUMP done within 420s (${r})`); return { ok: false, notes }; }
  if (c.find(/^JUMP fail/)) return { ok: false, notes: [...notes, c.find(/^JUMP fail/)] };
  const a = {};
  for (const l of c.lines) {
    const m = /^JUMP (\w+) (.*)$/.exec(l);
    if (!m) continue;
    const kv = {};
    for (const part of m[2].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
    (a[m[1]] = a[m[1]] || []).push(kv);
  }
  const rows = [];
  const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
  const n = Number;
  for (const kind of ['stand', 'run', 'sprint']) {
    const [lo, hi] = { stand: [1.0, 1.35], run: [2.7, 3.2], sprint: [10.5, 11.3] }[kind];
    for (const j of a[kind] || []) {
      row(`${kind} jump at ${j.fps} fps: peak (u above the ground)`, `${lo} to ${hi}`, j.peak, j.ok === 'true' && n(j.peak) >= lo && n(j.peak) <= hi);
      row(`  ... landed on free ground at ground height`, 'true', `landed=${j.landed} blocked=${j.blocked} y_ok=${j.y_ok}`, j.landed === 'true' && j.blocked === 'false' && j.y_ok === 'true');
    }
    row(`${kind} rows present`, '2', (a[kind] || []).length, (a[kind] || []).length === 2);
  }
  // The double jump: a second jump at the top of the first rises the first's height again, so the peak is
  // about twice the single jump's; a third jump in the air does not start.
  for (const j of a.double || []) {
    const fp = n(j.first), pk = n(j.peak);
    row(`double ${j.kind} jump at ${j.fps} fps: peak / first peak`, '1.85 to 2.1, third refused', `${pk}/${fp} ok2=${j.ok2} ok3=${j.ok3}`,
      j.ok === 'true' && j.ok2 === 'true' && j.ok3 === 'false' && fp > 0.9 && pk / fp >= 1.85 && pk / fp <= 2.1);
    row(`  ... landed on free ground at ground height`, 'true', `landed=${j.landed} blocked=${j.blocked} y_ok=${j.y_ok}`, j.landed === 'true' && j.blocked === 'false' && j.y_ok === 'true');
  }
  row('double rows present', '6', (a.double || []).length, (a.double || []).length === 6);
  const t = (a.tree || [])[0] || {};
  if (t.missing) row('jump over a tree', 'a tree with a clear run-up exists', 'missing', false);
  else {
    row('sprint jump over a tree: feet above the ground over the trunk (u)', '>= 8.6 (tallest tree)', t.over, n(t.over) >= 8.6);
    row('  ... passed the tree and landed free', 'past > 4, landed, not blocked', `past=${t.past} landed=${t.landed} blocked=${t.blocked}`, n(t.past) > 4 && t.landed === 'true' && t.blocked === 'false' && t.blocked_in_air === 'false');
    const g = (a.tree_ground || [])[0] || {};
    row('the same run without a jump still stops at the trunk', 'stopped', g.stopped_short, g.stopped_short === 'true');
  }
  const w = (a.water || [])[0] || {};
  if (w.missing) row('sprint jump at the lake', 'a shore with a clear run-up exists', 'missing', false);
  else row('sprint jump at the lake: into the water once, then back on the shore', 'in_water=true, dunks=1, landed, not blocked', `in_water=${w.in_water} dunks=${w.dunks} landed=${w.landed} blocked=${w.blocked}`, w.in_water === 'true' && w.dunks === '1' && w.landed === 'true' && w.blocked === 'false');
  const rv = (a.river || [])[0] || {};
  row('sprint jump at the river: across it, dry', 'across=true, dunks=0, landed, not blocked', `across=${rv.across} over_water=${rv.over_water} dunks=${rv.dunks} landed=${rv.landed} blocked=${rv.blocked}`, rv.across === 'true' && rv.over_water === 'true' && rv.dunks === '0' && rv.landed === 'true' && rv.blocked === 'false');
  const rf = (a.roof || [])[0] || {};
  row('a running double jump lands on a house roof, stays there, and walks off it to free ground', 'on, 3 to 6 u up, stays, off, not blocked', `on=${rf.on} up=${rf.up} stays=${rf.stays} off=${rf.off} blocked=${rf.blocked}`, rf.on === 'true' && n(rf.up) >= 3 && n(rf.up) <= 6 && rf.stays === 'true' && rf.off === 'true' && rf.blocked === 'false');
  const ch = (a.chase || [])[0] || {};
  row('a foe behind a house comes round it, not through it', 'through=0, gap under 2.7, went further than the straight line', `through=${ch.through} gap=${ch.gap} went=${ch.went} t=${ch.t}`, ch.through === '0' && n(ch.gap) < 2.7 && n(ch.went) > 8.5);
  const f = (a.foe || [])[0] || {};
  row('sprint jump over a foe: no duel', 'duel=false, high over it', `duel=${f.duel} over=${f.over}`, f.duel === 'false' && n(f.over) >= 2);
  const an = (a.anim || [])[0] || {};
  row('the hero figure takes the air pose on a jump', 'jump', an.action_in_air, an.action_in_air === 'jump');
  const ru = (a.rules || [])[0] || {};
  row('no jump in a dash, one double jump and no third in the air, no dash or prompt in the air', 'dash=true, double=true, others false/empty', `dash=${ru.dash} jump_in_dash=${ru.jump_in_dash} double_in_air=${ru.double_in_air} jump_in_air=${ru.jump_in_air} dash_in_air=${ru.dash_in_air} prompt="${ru.prompt_in_air}"`,
    ru.dash === 'true' && ru.jump_in_dash === 'false' && ru.double_in_air === 'true' && ru.jump_in_air === 'false' && ru.dash_in_air === 'false' && ru.prompt_in_air === '');
  let ok = true;
  for (const [label, spec, got, good] of rows) {
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  }
  return { ok: ok && c.errors.length === 0, notes };
}, true);

// ---- 4b3. Jamsheed, the roaming boss: `--autoplay=gather --jamsheed=now --jam-bot=MODE` (game/scripts/jamsheed.gd,
// jamsheed_bot.gd), in Greywood. Two runs: `dodge-win` runs out of the red circle and wins the duel, `stand-lose` takes the
// slam and loses. Each must: spawn him in a pine, draw the warning at least leap.warn (1.2 s of game time) before the
// impact, start the duel (boss music in the first run, played with --music), and give the land back afterwards (the hero
// walks, the HUD is up, he is gone). JAM_SHOTS=DIR also takes pictures of the first run at 817x645 in the cel look: perched,
// the warning, the impact and the duel (the game all but stops time at each beat, `--jam-hold`).
function parseJam(lines) {
  const out = {};
  for (const l of lines) {
    const m = /^JAM (\w+) ?(.*)$/.exec(l);
    if (!m) continue;
    const kv = {};
    for (const part of m[2].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
    (out[m[1]] = out[m[1]] || []).push(kv);
  }
  return out;
}

scenario('jamsheed', 'Jamsheed: spawns in a pine, red warning circle at least 1.2 s before he lands, the duel starts (his music), the land comes back after a win and after a loss', async (ctx) => {
  const notes = [];
  const rows = [];
  const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
  const shots = process.env.JAM_SHOTS || '';
  for (const mode of ['dodge-win', 'stand-lose']) {
    const relay = await ctx.newRelay();
    const pics = shots && mode === 'dodge-win';
    const c = await ctx.client(mode, pics ? { width: 817, height: 645, dpr: 1, audio: true } : { width: VW, height: VH, dpr: opts.dpr, audio: true });
    if (pics) c.look = 'cel';
    c.stopRe = /^JAM done/;
    const args = ['--autoplay=gather', '--at=-112,40', '--jamsheed=now', `--jam-bot=${mode}`, '--music'];
    // He is level 14 and comes only to a hero of combat 8 or more: the winner fights him at his level, since a foe far
    // above the hero hits much harder (Tune.GAP). The loser stays a new hero.
    if (mode === 'dodge-win') args.push('--skills=14');
    if (pics) args.push('--jam-hold=6');
    await c.start(ctx.base, args, [relay.url]);
    let music = '';
    let taken = 0;
    const end = Date.now() + 300 * 1000;
    while (Date.now() < end && !c.find(/^JAM done/) && !c.errors.length) {
      await sleep(250);
      if (pics) {
        const want = c.lines.filter((l) => /^JAM shot /.test(l));
        while (taken < want.length) {
          const beat = want[taken].slice(9).trim();
          taken++;
          await sleep(beat === 'duel' ? 300 : 1200);
          fs.mkdirSync(shots, { recursive: true });
          await c.page.screenshot({ path: path.join(shots, `jamsheed-${taken}-${beat}.png`) }).catch(() => {});
        }
      }
      // His music from the leap on: the boss_intro stinger, then the "jamsheed" track, through the duel.
      if (music !== 'jamsheed' && c.find(/^JAM warn/) && !c.find(/^RESULT/)) {
        const st = await c.page.evaluate(() => { try { return JSON.parse(window.__mus.state()); } catch (e) { return null; } }).catch(() => null);
        if (st && st.music === 'jamsheed') music = 'jamsheed';
        else if (st && !music && st.v.some((v) => v[0] === 'sting' && /boss_intro$/.test(v[1]) && v[2])) music = 'boss_intro';
      }
    }
    notes.push(...errorNotes([c]));
    const a = parseJam(c.lines);
    const one = (k) => (a[k] || [])[0] || {};
    const n = Number;
    row(`${mode}: he appears in a pine`, 'in_tree=true', one('spawn').in_tree, one('spawn').in_tree === 'true');
    const w = one('warn');
    const im = one('impact');
    row(`${mode}: warning circle, then impact (game s)`, `>= ${w.warn || 1.2} between`, `${(n(im.t) - n(w.t)).toFixed(2)}`, a.warn && a.impact && c.lines.findIndex((l) => /^JAM warn/.test(l)) < c.lines.findIndex((l) => /^JAM impact/.test(l)) && n(im.t) - n(w.t) >= n(w.warn) - 0.05);
    row(`${mode}: the slam`, mode === 'dodge-win' ? 'hit=false (ran clear)' : 'hit=true', `hit=${im.hit} dist=${im.dist}`, im.hit === (mode === 'dodge-win' ? 'false' : 'true'));
    const du = one('duel');
    row(`${mode}: the duel starts`, mode === 'dodge-win' ? 'full health' : 'down a quarter', `hp=${du.hp} of ${du.max}`, a.duel && (mode === 'dodge-win' ? n(du.hp) === n(du.max) : n(du.hp) < n(du.max)));
    const res = lineOf(c.lines, /^RESULT \w+ Jamsheed/) || '';
    row(`${mode}: the duel ends`, mode === 'dodge-win' ? 'win' : 'loss', res.slice(0, 40), res.startsWith(mode === 'dodge-win' ? 'RESULT win' : 'RESULT lose'));
    if (mode === 'dodge-win') row('his music from the leap', 'boss_intro stinger, then jamsheed', music, music === 'jamsheed' || music === 'boss_intro');
    const af = one('after');
    row(`${mode}: after the duel`, 'hud up, no duel', `won=${af.won} state=${af.state} hud=${af.hud} duel=${af.duel}`, af.hud === 'true' && af.duel === 'false');
    const dn = one('done');
    row(`${mode}: the land plays on`, 'hero walks, hud up, Jamsheed gone', `moved=${dn.moved} hud=${dn.hud} jam=${dn.jam}`, n(dn.moved) > 1 && dn.hud === 'true' && dn.jam === 'none');
    if (pics) row('pictures', '4 beats', taken, taken >= 4);
    await c.close();
  }
  let ok = notes.length === 0;
  for (const [label, spec, got, good] of rows) {
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  }
  return { ok, notes };
}, true);

// ---- 4b4. The quest foes (Act 3's bosses; foes.json `quest`, quest_foes.gd, boss_bot.gd):
// `--autoplay=gather --questfoe=KEYS --boss-bot=PLAN`. Two runs. The first meets and beats all six (the raiders three
// times, one after another) and spares Gaz; the second kills Gaz. For each foe: it stands at its place, the prompt on it
// is FIGHT, the duel is its own (name, guardian rules, the moves that tell the bosses apart), a win takes it away, counts
// a kill (Run.on_win's land path, which calls Quests.on_kill) and rolls its loot table, and the land comes back. The King
// stands only after the Precentor falls. `spare_flag` reaches the duel; where the duel has the engine lane's hook
// (Duel._spare_foe) Gaz's flag must read `spare` in the first run and `kill` in the second, and Jamsheed's `kill`.
// BOSS_SHOTS=DIR also takes two pictures of each at 817x645 in the cel look: at its place on the land (`--boss-view`)
// and in its duel (`--boss-hold`).
function parseBoss(lines) {
  const out = {};
  for (const l of lines) {
    const m = /^BOSS (\w+) (\w+) ?(.*)$/.exec(l);
    if (!m) continue;
    const kv = {};
    for (const part of m[3].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
    ((out[m[1]] = out[m[1]] || {})[m[2]] = out[m[1]][m[2]] || []).push(kv);
  }
  return out;
}

scenario('bosses', 'the quest foes of Act 3: each of the six stands at its place, FIGHT starts its own duel, a win takes it away with its kill and loot; the King after the Precentor; Gaz spared once and killed once', async (ctx) => {
  const notes = [];
  const rows = [];
  const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
  const shots = process.env.BOSS_SHOTS || '';
  const n = Number;
  // What tells each apart in the duel: [name, kind, thrower, slams at least, longest combo at least, scale at least].
  const want = {
    abbess: ['The_Drowned_Abbess', 'guardian', 'cast', 0, 3, 1.4],
    raider: ['Ashborn_Raider', 'wild', 'melee', 0, 3, 1.0],
    gaz: ['Big_Gaz_Cindermouth', 'guardian', 'melee', 2, 2, 1.6],
    precentor: ['The_Precentor', 'guardian', 'cast', 0, 5, 1.2],
    king: ['The_Unburied_King', 'guardian', 'melee', 0, 2, 2.0],
    jamsheed_last: ['Jamsheed', 'guardian', 'melee', 1, 2, 1.5],
  };
  const runs = [
    ['all six, Gaz spared', 'all', 'abbess,raider,raider,raider,gaz:spare,precentor,king,jamsheed_last'],
    ['Gaz killed', 'gaz', 'gaz'],
  ];
  for (const [label, force, plan] of runs) {
    const relay = await ctx.newRelay();
    const pics = shots && force === 'all';
    const c = await ctx.client(force, pics ? { width: 817, height: 645, dpr: 1 } : undefined);
    if (pics) c.look = 'cel';
    c.stopRe = /^BOSS end/;
    // At Act 3's level, as a player meets them: a new hero (combat 1) is 19 levels under Big Gaz, whose blows then land
    // three times as hard (250 a slam on 500 health), and the robot lost to him by luck of the frames.
    const args = ['--start=act3', '--autoplay=gather', `--questfoe=${force}`, `--boss-bot=${plan}`];
    if (pics) args.push('--boss-hold=5', '--boss-view=5');
    await c.start(ctx.base, args, [relay.url]);
    let taken = 0;
    const end = Date.now() + 420 * 1000;
    while (Date.now() < end && !c.find(/^BOSS end/) && !c.errors.length) {
      await sleep(250);
      if (pics) {
        const due = c.lines.filter((l) => /^BOSS (shot|view) /.test(l));
        while (taken < due.length) {
          const [, beat, key] = due[taken].trim().split(' ');
          taken++;
          await sleep(1500);
          fs.mkdirSync(shots, { recursive: true });
          await c.page.screenshot({ path: path.join(shots, `boss-${String(taken).padStart(2, '0')}-${key}-${beat === 'view' ? 'land' : 'duel'}.png`) }).catch(() => {});
        }
      }
    }
    notes.push(...errorNotes([c]));
    const a = parseBoss(c.lines);
    const steps = plan.split(',').map((x) => x.split(':'));
    row(`${label}: the bot fought them all`, `BOSS end fought=${steps.length}`, lineOf(c.lines, /^BOSS (end|fail)/) || 'no end', !!c.find(new RegExp(`^BOSS end fought=${steps.length}$`)) && !c.find(/^BOSS fail/));
    const seen = {};
    for (const [key, how] of steps) {
      const i = seen[key] = (seen[key] || 0) + 1;
      const of = (what) => ((a[what] || {})[key] || [])[i - 1] || {};
      const me = of('meet');
      const du = of('duel');
      const dn = of('done');
      const w = want[key];
      const tag = `${label}: ${key}${i > 1 ? ' ' + i : ''}`;
      const total = key === 'raider' ? 3 : 1;
      row(`${tag} stands, FIGHT on it`, `near=q_${key}_* prompt=FIGHT standing=${total - i + 1}`, `near=${me.near} prompt=${me.prompt} standing=${me.standing} ${me.label}`,
        String(me.near).startsWith(`q_${key}_`) && me.prompt === 'FIGHT' && n(me.standing) === total - i + 1);
      row(`${tag} its own duel`, `${w[0]} ${w[1]} ${w[2]} slams>=${w[3]} longest>=${w[4]} scale>=${w[5]}`,
        `${du.name} ${du.kind} ${du.kind_shot} slams=${du.slams} heavies=${du.heavies} longest=${du.longest} enraged=${du.enraged} hp=${du.hp} scale=${du.scale}`,
        du.name === w[0] && du.kind === w[1] && du.kind_shot === w[2] && n(du.slams) >= w[3] && n(du.longest) >= w[4] && n(du.scale) >= w[5] && n(du.enraged) >= 1);
      row(`${tag} won: gone, a kill, its loot, the land back`, `left=${total - i} kills=1 looted=true hud=true`, `left=${dn.left} kills=${dn.kills} looted=${dn.looted} hud=${dn.hud}`,
        n(dn.left) === total - i && dn.kills === '1' && dn.looted === 'true' && dn.hud === 'true');
      const flag = { gaz: 'gaz', jamsheed_last: 'jam' }[key];
      if (flag) {
        let flags = {};
        try { flags = JSON.parse(dn.flags || '{}'); } catch (e) { /* the row below fails */ }
        const wantFlag = how === 'spare' ? 'spare' : 'kill';
        if (du.hook === 'true') {
          row(`${tag} ${wantFlag === 'spare' ? 'spared' : 'killed'}: the duel writes the flag`, `spare_flag=${flag} can_spare=true flags.${flag}=${wantFlag}`,
            `spare_flag=${du.spare_flag} can_spare=${du.can_spare} flags.${flag}=${flags[flag]}`, du.spare_flag === flag && du.can_spare === 'true' && flags[flag] === wantFlag);
        } else {
          // The duel of this build has no spare hook (the engine lane's, ACT3_PLAN.md E8): only what this lane passes on.
          row(`${tag} passes spare_flag to the duel (this build's duel has no spare hook: flag not checked)`, `spare_flag=${flag}`, `spare_flag=${du.spare_flag}`, du.spare_flag === flag);
        }
      }
    }
    if (force === 'all') {
      const order = c.lines.filter((l) => /^(QFOE stand (precentor|king)|QFOE after precentor)/.test(l)).map((l) => l.split(' ').slice(1, 3).join(' '));
      row('the King stands only once the Precentor has fallen', 'stand precentor, after precentor, stand king', order.join(', '),
        order.indexOf('stand king') > order.indexOf('after precentor') && order.indexOf('after precentor') > order.indexOf('stand precentor') && order.indexOf('stand precentor') >= 0);
      const rig = c.lines.filter((l) => /^QFOE stand /.test(l) && !/ foreman /.test(l));  // the Night Foreman is drawn in code (foreman_figure.gd)
      row('every one is a rigged figure', 'rig=true on each', `${rig.filter((l) => /rig=true/.test(l)).length} of ${rig.length}`, rig.length >= 8 && rig.every((l) => /rig=true/.test(l)));
      if (pics) row('pictures', '8 meetings and 8 duels', taken, taken >= 16);
    }
    await c.close();
  }
  let ok = notes.length === 0;
  for (const [label, spec, got, good] of rows) {
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  }
  return { ok, notes };
}, true);

// ---- 4b5. Neil the Seal (neil.gd, data/neil.json; neil_bot.gd for his places and his clock, boss_bot.gd for the fight).
// He lies down by the hero, FIGHT starts his duel, the win lays a piece of NEILSEAL ARMOUR on the ground and he is gone;
// he stays away while the slot lasts and lies somewhere else in the next. NEIL_SHOTS=DIR takes his pictures.
scenario('neil', 'Neil the Seal: 144 slots each have him on open ground all over the land; he stands, FIGHT starts his duel, the win drops a piece of his armour; he is away until the next slot and then somewhere else', async (ctx) => {
  const shots = process.env.NEIL_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('neil', shots ? { width: 817, height: 645, dpr: 1 } : undefined);
  if (shots) c.look = 'cel';
  c.stopRe = /^NEILBOT end/;
  const args = ['--start=act3', '--autoplay=gather', '--neil=here', '--neil-bot', '--boss-bot=neil'];
  if (shots) args.push('--boss-hold=5', '--boss-view=5');
  await c.start(ctx.base, args, [relay.url]);
  let taken = 0;
  const end = Date.now() + 240 * 1000;
  while (Date.now() < end && !c.find(/^NEILBOT end/) && !c.errors.length) {
    await sleep(250);
    const due = shots ? c.lines.filter((l) => /^(BOSS (shot|view)|NEILBOT next standing)/.test(l)) : [];
    if (taken < due.length) {
      await sleep(1500);
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `neil-${++taken}.png`) }).catch(() => {});
    }
  }
  const a = parseBoss(c.lines);
  const of = (what) => ((a[what] || {}).neil || [])[0] || {};
  const [me, du, dn] = [of('meet'), of('duel'), of('done')];
  const survey = lineOf(c.lines, /^NEILBOT survey/) || 'no survey';
  const away = lineOf(c.lines, /^NEILBOT away/) || 'no line';
  const next = lineOf(c.lines, /^NEILBOT next/) || 'no line';
  const loot = lineOf(c.lines, /^LOOT .*neilseal_/) || 'no line';
  const rows = [
    ['two days of slots', 'bad=0, 8 regions or more', survey, /bad=0 /.test(survey) && Number((/regions=(\d+)/.exec(survey) || [])[1]) >= 8],
    ['he stands, FIGHT on him', 'near=q_neil_* prompt=FIGHT standing=1', `near=${me.near} prompt=${me.prompt} standing=${me.standing}`, String(me.near).startsWith('q_neil_') && me.prompt === 'FIGHT' && me.standing === '1'],
    ['his own duel', 'Neil_the_Seal guardian slams>=1', `${du.name} ${du.kind} slams=${du.slams} hp=${du.hp}`, du.name === 'Neil_the_Seal' && du.kind === 'guardian' && Number(du.slams) >= 1],
    ['won: gone, a kill', 'left=0 kills=1', `left=${dn.left} kills=${dn.kills}`, dn.left === '0' && dn.kills === '1'],
    ['a piece of NEILSEAL ARMOUR', 'LOOT ... neilseal_*', loot, /neilseal_/.test(loot)],
    ['away for the rest of the slot', 'standing=0', away, /standing=0$/.test(away)],
    ['somewhere else in the next', 'standing=1 moved>=20', next, /standing=1 /.test(next) && Number((/moved=(\d+)/.exec(next) || [])[1]) >= 20],
  ];
  const notes = errorNotes([c]);
  await c.close();
  const ok = notes.length === 0 && rows.every((r) => r[3]);
  for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  return { ok, notes };
}, true);

// ---- 4b6. Mac, whom nobody beats (mac.gd, mac_fight.gd, data/mac.json; mac_bot.gd; docs/MAC.md). Each of his five rounds is
// ended by another way a foe can lose the last of its health; he gets up from all of them, goes home after the fifth, and the
// fight is a loss. MAC_SHOTS=DIR takes his pictures.
scenario('mac', 'Mac, the boss nobody beats: he stands by his slate, FIGHT starts his duel, a cut, an execution, the surge, a burn and a bare finisher each only end a round, and after five he goes home and the fight is lost', async (ctx) => {
  const shots = process.env.MAC_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('mac', shots ? { width: 1100, height: 760, dpr: 2 } : undefined);
  if (shots) c.look = 'cel';
  c.stopRe = /^MACBOT end/;
  await c.start(ctx.base, ['--start=act3', '--autoplay=gather', '--mac', `--mac-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
  let taken = 0;
  const end = Date.now() + 240 * 1000;
  while (Date.now() < end && !c.find(/^MACBOT end/) && !c.errors.length) {
    await sleep(200);
    const due = shots ? c.lines.filter((l) => /^(MACBOT (view|round)|MAC home time)/.test(l)) : [];
    if (taken < due.length) {
      if (/view/.test(due[taken])) await sleep(1500);
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `mac-${++taken}.png`) }).catch(() => {});
    }
  }
  const met = lineOf(c.lines, /^MACBOT meet/) || 'no line';
  const after = lineOf(c.lines, /^MACBOT after/) || 'no line';
  const result = lineOf(c.lines, /^RESULT /) || 'no line';
  const cleared = c.lines.filter((l) => /^MAC cleared/.test(l)).length;
  const tried = c.lines.filter((l) => /^MACBOT try/.test(l)).length;
  const rows = [
    ['he stands by his slate, FIGHT on him', 'near=q_mac_0 prompt=FIGHT slate=true', met, /near=q_mac_0 prompt=FIGHT .*slate=true/.test(met)],
    ['five ways to finish him, five rounds', '5 of 5', `${cleared} of ${tried}`, cleared === 5 && tried === 5],
    ['the fight is lost', 'RESULT lose Mac', result.slice(0, 60), result.startsWith('RESULT lose Mac')],
    ['he still stands, nothing counts as a win, the hero is home', 'standing=1 best=5 fell=1 won=0 home=true', after, /standing=1 best=5 fell=1 won=0 .*home=true/.test(after)],
    ['his spare glasses are the hero\'s', 'spares=true', lineOf(c.lines, /^MAC after/) || 'no line', /spares=true/.test(lineOf(c.lines, /^MAC after/) || '')],
  ];
  const notes = errorNotes([c]);
  await c.close();
  const ok = notes.length === 0 && rows.every((r) => r[3]);
  for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  return { ok, notes };
}, true);

// ---- 4b7. Harry the tradesman (harry.gd, world_hud_harry.gd, data/harry.json; harry_bot.gd; docs/HARRY.md): his page is
// pressed as a pointer presses it, and each odd thing is used and read. HARRY_SHOTS=DIR takes his pictures.
scenario('harry', 'Harry the tradesman: his cart stands on clear ground, his page sells and runs out, and the long weight, elbow grease, steam, skyhook, tartan paint, glass hammer and box of nowt each do their thing', async (ctx) => {
  const shots = process.env.HARRY_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('harry', shots ? { width: 1100, height: 760, dpr: Number(process.env.HARRY_DPR || 1) } : undefined);
  c.look = 'cel';
  c.stopRe = /^HARRYBOT end/;
  await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--harry-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
  let taken = 0;
  const end = Date.now() + 240 * 1000;
  while (Date.now() < end && !c.find(/^HARRYBOT end/) && !c.errors.length) {
    await sleep(100);
    const due = shots ? c.lines.filter((l) => /^HARRYBOT view/.test(l)) : [];
    if (taken < due.length) {
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `harry-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
    }
  }
  const notes = errorNotes([c]);
  const want = ['ground', 'near', 'hello', 'page', 'bought', 'gone', 'wait_begins', 'long_weight', 'elbow_grease', 'tartan_paint', 'box_of_nowt', 'screwdriver', 'trade_price', 'steam_bucket', 'skyhook', 'glass_hammer', 'clear_air', 'in_view'];
  let good = notes.length === 0;
  for (const w of want) {
    const line = c.find(new RegExp(`^HARRYBOT ${w} `)) || 'no line';
    const ok = / ok=true/.test(line);
    good = good && ok;
    notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('HARRYBOT ', '')}`);
  }
  await c.close();
  return { ok: good, notes };
}, true);

// ---- 4b8. Old Sumi's rematches (bouts.gd, world_hud_bouts.gd, data/bouts.json; bouts_bot.gd; docs/BOUTS.md): his page is
// pressed as a pointer presses it, a painted boss is fought and beaten and one lost to, and the story is read before and
// after. BOUTS_SHOTS=DIR takes pictures (BOUTS_PAINT=gaz,king names the bosses to paint for them).
scenario('bouts', 'Old Sumi\'s ring: it lies on clear ground, a boss not beaten is a bare sheet, a door too high and a thin purse are refused, the fee is taken, the ink stands up as the boss with its own trick, a win pays and opens the next rank, a loss keeps the rank, and no quest, flag or first-time drop changes', async (ctx) => {
  const shots = process.env.BOUTS_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('bouts', shots ? { width: 1280, height: 760, dpr: 1 } : undefined);
  c.look = 'cel';
  c.stopRe = /^BOUTSBOT end/;
  const args = ['--start=act3', '--autoplay=gather', `--bouts-bot=${shots ? 'show' : 'ways'}`];
  if (shots && process.env.BOUTS_PAINT) args.push(`--bouts-paint=${process.env.BOUTS_PAINT}`);
  await c.start(ctx.base, args, [relay.url]);
  let taken = 0;
  const end = Date.now() + 400 * 1000;
  while (Date.now() < end && !c.find(/^BOUTSBOT end/) && !c.errors.length) {
    await sleep(100);
    const due = shots ? c.lines.filter((l) => /^BOUTSBOT view/.test(l)) : [];
    if (taken < due.length) {
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `bouts-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
    }
  }
  const notes = errorNotes([c]);
  const want = shots ? [] : ['ground', 'near', 'hello', 'page', 'bare', 'door', 'purse', 'one_rank', 'fee', 'stands_up', 'ink', 'won', 'prize', 'story', 'next_rank', 'harder', 'lost', 'all'];
  let good = notes.length === 0;
  for (const w of want) {
    const line = c.find(new RegExp(`^BOUTSBOT ${w} `)) || 'no line';
    const ok = / ok=true/.test(line);
    good = good && ok;
    notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('BOUTSBOT ', '')}`);
  }
  for (const l of c.lines.filter((x) => /^(BOUTS |BOUTSBOT (was|now)|DUELEND)/.test(x))) notes.push(l);
  await c.close();
  return { ok: good, notes };
}, true);

// ---- 4b8. What is made (making.gd, arms.gd "Re-forging"; makers_bot.gd; docs/MAKING.md). MAKERS_SHOTS=DIR takes its pictures.
scenario('makers', 'meals eaten in the bag work for a few fights, one at a time; nine paper charms are made and do what they say; a whetstone is made and one a day bought; a weapon and a helm are forged again and either is kept; a daruma saves the hero once; a reward already owned is a spare', async (ctx) => {
  const shots = process.env.MAKERS_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('makers', shots ? { width: 1100, height: 760 } : undefined);
  c.look = 'cel';
  c.stopRe = /^MAKERS end/;
  await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--makers-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
  let taken = 0;
  const end = Date.now() + 240 * 1000;
  while (Date.now() < end && !c.find(/^MAKERS end/) && !c.errors.length) {
    await sleep(100);
    const due = shots ? c.lines.filter((l) => /^MAKERS view/.test(l)) : [];
    if (taken < due.length) {
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `makers-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
    }
  }
  const notes = errorNotes([c]);
  const want = ['cooked', 'eaten', 'asks_first', 'in_its_place', 'auto_off', 'auto_on', 'charms_made', 'magpie', 'lucky_cat', 'fat_purse', 'a_day', 'stone_made', 'stone_bought', 'one_a_day', 'anvil', 'asked',
    'offered', 'dearer', 'kept_in_the_save', 'old_kept', 'tricks', 'bounded', 'helm', 'helm_quirk', 'rewards', 'no_doubles', 'fight', 'daruma', 'once', 'worn_off'];
  let good = notes.length === 0;
  for (const w of want) {
    const line = c.find(new RegExp(`^MAKERS ${w} `)) || 'no line';
    const ok = / ok=true/.test(line);
    good = good && ok;
    notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('MAKERS ', '')}`);
  }
  await c.close();
  return { ok: good, notes };
}, true);

// ---- 4b8. The Tally Post, the marked, what turns up while gathering, and the skills' marks (hunts.gd, world_hud_hunts.gd,
// finds.gd, skill_marks.gd; hunts_bot.gd; docs/HUNTS.md). HUNTS_SHOTS=DIR takes the pictures.
scenario('hunts', 'the Tally Post: three slips to choose from, a streak, a hunt paid with its prize, an old save\'s hunt; a marked foe with its lantern that only a contract lets you fight, its bounty; finds while gathering; every skill\'s seven marks', async (ctx) => {
  const shots = process.env.HUNTS_SHOTS || '';
  const relay = await ctx.newRelay();
  const c = await ctx.client('hunts', shots ? { width: 1280, height: 720, dpr: Number(process.env.HUNTS_DPR || 1) } : undefined);
  c.look = 'cel';
  c.stopRe = /^HUNTSBOT end/;
  await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--hunts-bot${shots ? '=show' : ''}`], [relay.url]);
  let taken = 0;
  const end = Date.now() + 300 * 1000;
  while (Date.now() < end && !c.find(/^HUNTSBOT end/) && !c.errors.length) {
    await sleep(100);
    const due = shots ? c.lines.filter((l) => /^HUNTSBOT view/.test(l)) : [];
    if (taken < due.length) {
      fs.mkdirSync(shots, { recursive: true });
      await c.page.screenshot({ path: path.join(shots, `hunts-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
    }
  }
  const notes = errorNotes([c]);
  const want = ['days', 'page', 'slips', 'take', 'kept', 'paid', 'streak', 'drop', 'old_save', 'refused', 'stands', 'not_without', 'signed', 'duel', 'won', 'midnight', 'luck', 'finds', 'marks', 'reached', 'cooking', 'guard', 'skill_page', 'skill_back', 'gather'];
  let good = notes.length === 0;
  for (const w of want) {
    const line = c.find(new RegExp(`^HUNTSBOT ${w} `)) || 'no line';
    const ok = / ok=true/.test(line);
    good = good && ok;
    notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('HUNTSBOT ', '')}`);
  }
  await c.close();
  return { ok: good, notes };
}, true);

scenario('mac-rocket', 'SNOT ROCKET, Mac\'s special: he becomes the plane, it bursts on a hero who stands still, goes by one who dodges and leaves him open, an arrow brings it down, and the end of a round breaks it off; each time he is back on his feet and the plane is gone', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('mac-rocket');
  c.stopRe = /^MACBOT end/;
  await c.start(ctx.base, ['--start=act3', '--autoplay=gather', '--mac', '--mac-bot=rocket'], [relay.url]);
  await waitUntil([c], () => c.find(/^MACBOT end/), 240);
  const how = c.lines.filter((l) => /^MAC rocket /.test(l)).map((l) => l.slice(11)).join(', ');
  const ends = c.lines.filter((l) => /^MACBOT flight/.test(l));
  const rows = [
    ['hit, miss, shot down, broken off', 'hit, miss, down', how, /^hit, miss, down/.test(how)],
    ['he stands again and the plane is gone, four times', '4 of 4', `${ends.filter((l) => /his=true plane=false/.test(l)).length} of ${ends.length}`, ends.length === 4 && ends.every((l) => /his=true plane=false/.test(l))],
    ['only the first one hurt', 'hits=1', ends[3] || 'no line', /hits=1 /.test(ends[3] || '')],
    ['a dodge leaves him open for two seconds and more', 'open=2.0 to 2.4', ends[1] || 'no line', /open=2\.[0-4]/.test(ends[1] || '')],
  ];
  const notes = errorNotes([c]);
  await c.close();
  const ok = notes.length === 0 && rows.every((r) => r[3]);
  for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
  return { ok, notes };
}, true);

// ---- 4c. world agility on the real paths: `--autoplay=gather --agility-real`. Nothing is cleared;
// the hero is put in a tree, a rock, a house and the tower base, slid along a house wall, dashed at
// obstacles, run through a duel next to an obstacle, and the manual Unstuck is tried. Slices of
// 1/60, 1/30 and 1/20 s of game time (see overworld_bot.gd, "Real-path movement test").
function parseAgReal(lines) {
  const out = {};
  for (const l of lines) {
    const m = /^AGREAL (\w+) (.*)$/.exec(l);
    if (!m) continue;
    const kv = {};
    for (const part of m[2].split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1);
    }
    (out[m[1]] = out[m[1]] || []).push(kv);
  }
  return out;
}

scenario('agility-real', 'world movement on the real paths: stuck in obstacles, slide, dash at obstacles, duel stand points, i-frames, manual Unstuck', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('bot');
  c.stopRe = /^AGREAL (done|fail)/;
  await c.start(ctx.base, ['--autoplay=gather', '--agility-real'], [relay.url]);
  const r = await waitUntil([c], () => c.find(/^AGREAL (done|fail)/), 900);
  const notes = errorNotes([c]);
  if (r !== 'ok') { notes.push(`no AGREAL done within 900s (${r})`); return { ok: false, notes }; }
  if (c.find(/^AGREAL fail/)) return { ok: false, notes: [...notes, c.find(/^AGREAL fail/)] };
  const a = parseAgReal(c.lines);
  const rows = [];
  const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
  const n = (v) => Number(v);
  for (const t of a.trap || []) {
    const tag = `${t.kind} at ${t.fps} fps`;
    if (t.missing) { row(`stuck in ${tag}`, 'case exists', 'missing', false); continue; }
    row(`stuck in ${tag}: starts blocked, free within 1 s, one UNSTUCK`, 'free, t <= 1.0, 1',
      `blocked=${t.start_blocked} free=${t.free} t=${t.t} unstuck=${t.unstuck}`,
      t.start_blocked === 'true' && t.free === 'true' && n(t.t) <= 1.0 && n(t.unstuck) === 1);
  }
  const unstuckLines = c.lines.filter((l) => /^UNSTUCK land from=/.test(l)).length;
  const expectLines = (a.trap || []).length + (a.duel || []).reduce((s2, d) => s2 + n(d.unstuck || 0), 0) + (a.manual || []).reduce((s2, d) => s2 + n(d.count || 0), 0) + 1;
  row('console UNSTUCK land lines (traps + duel + manual)', `${expectLines - 1} to ${expectLines + 1}`, unstuckLines, unstuckLines >= expectLines - 1 && unstuckLines <= expectLines + 1);
  for (const s2 of a.slide || []) {
    const min = n(s2.deg) === 45 ? 0.6 : 0.4;
    row(`slide along a house wall at ${s2.deg} deg, ${s2.fps} fps: share of open-ground speed`, `>= ${min}`, `${s2.ratio} (wall ${s2.wall}, open ${s2.open})`, n(s2.open) > 2 && n(s2.ratio) >= min);
  }
  row('slide rows present', '6', (a.slide || []).length, (a.slide || []).length === 6);
  for (const d of a.dash_obstacle || []) {
    const L = n(d.dist);
    const tag = `dash at an obstacle ${d.dist} u ahead, ${d.fps} fps`;
    if (d.missing) { row(tag, 'case exists', 'missing', false); continue; }
    const moved = n(d.moved);
    const spent = n(d.pips_before) - n(d.pips_after);
    const refund = L < 0.5;
    row(`${tag}: distance moved`, refund ? '< 0.5' : `${(L - 0.15).toFixed(2)} to ${L.toFixed(2)}`,
      d.moved, refund ? (moved >= 0 && moved < 0.5) : (moved >= L - 0.15 && moved <= L + 0.02));
    row(`${tag}: pip`, refund ? 'refunded' : 'spent (about 1 less regen)',
      `before ${d.pips_before} after ${d.pips_after}`, refund ? spent < 0.3 : (spent > 0.6 && spent < 1.1));
    row(`${tag}: not left inside it`, 'false', d.inside, d.inside === 'false');
  }
  const xp = (a.xp || [])[0] || {};
  const x = (k) => n(xp[k]);
  row('agility XP per second: walk / run / sprint on road / dash-spam (run is the cap, 1.7)', 'sprint, dash <= run <= 1.7',
    `${xp.walk} / ${xp.run} / ${xp.sprint_road} / ${xp.dash_spam}`,
    x('run') > 0 && x('run') <= 1.71 && x('walk') <= x('run') && x('sprint_road') <= x('run') + 0.01 && x('dash_spam') <= x('run') + 0.01 && x('dash_spam') < 0.05);
  for (const d of a.duel || []) {
    if (d.missing) { row(`duel next to a ${d.kind}`, 'case exists', 'missing', false); continue; }
    row(`duel next to a ${d.kind}: hero free afterwards`, 'false', d.hero_blocked, d.hero_blocked === 'false');
    row(`duel next to a ${d.kind}: saved position free`, 'false', d.saved_blocked, d.saved_blocked === 'false');
  }
  const won = (a.duel || []).filter((d) => d.at_start === 'false' && n(d.unstuck) === 1).length;
  row('duels that ended on a blocked stand point and were moved out', '>= 1', won, won >= 1);
  for (const d of a.iframes || []) {
    const at = n(d.duel_at);
    const dt = 1 / n(d.fps);
    row(`dash through a foe at ${d.fps} fps: no duel before 0.18 s, one right after`, `0.18 to ${(0.18 + dt + 0.005).toFixed(3)}`, d.duel_at, d.dash_ok === 'true' && at >= 0.18 - 1e-6 && at <= 0.18 + dt + 0.005);
  }
  const m = (a.manual || [])[0] || {};
  if (m.missing) row('manual Unstuck exists', 'yes', 'missing', false);
  else {
    row('manual Unstuck refused with a challenge pending', 'true', m.refuse_pvp, m.refuse_pvp === 'true');
    row('manual Unstuck refused right after a fight', 'true', m.refuse_fight, m.refuse_fight === 'true');
    row('manual Unstuck refused with a foe close', 'true', m.refuse_foe, m.refuse_foe === 'true');
    row('manual Unstuck moves the hero (u), to a free spot', '>= 2', `${m.moved} free=${m.free}`, m.first_ok === 'true' && n(m.moved) >= 2 && m.free === 'true');
    row('manual Unstuck on cooldown at 0.5 s and 9.5 s', 'refused', `${m.second_ok} / ${m.at_9_5}`, m.second_ok === 'false' && m.at_9_5 === 'false');
    row('manual Unstuck allowed again at 10.1 s and moves (u)', '>= 2', `${m.at_10_1} ${m.moved_again} free=${m.free_again}`, m.at_10_1 === 'true' && n(m.moved_again) >= 2 && m.free_again === 'true');
  }
  const kinds = Object.keys(relay.counts);
  row('relay message kinds seen', 'none', kinds.length ? kinds.join(',') : 'none', kinds.length === 0);
  let ok = true;
  for (const [label, spec, got, good] of rows) {
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (want ${spec})`);
  }
  return { ok: ok && c.errors.length === 0, notes };
}, true);

// ---- 4d. memory soak (soak_bot.gd): `--soak` plays the real journey in cycles (roam five biomes with
// sprint and dash, wild duels won and lost, gathering, every HUD screen, fast travel, the tower: tier 1,
// a pack duel on tier 2, a death on tier 3) for at least 5 cycles and 12 minutes of game time, and prints
// one SOAK cycle line of memory readings per cycle at the same spot (idle at the hearth). Cycle 1 is the
// warm-up; growth is measured from cycle 2 to the last. Thresholds are in docs/PERF_BUDGET.md.
const SOAK_LIMITS = {
  // per cycle, after the warm-up
  heap: 2 * 1048576, mused: 2 * 1048576, mfp: 2 * 1048576, nc: 25, orphan: 0, tex: 256 * 1024, oc: 150, res: 2,
  // JS heap after gc, and the Chromium renderer process (Pss; includes the JS heap and compiled wasm)
  // (with sound running, a playback copy of a sound may be alive at a reading: single readings jump by ~5-18 MB)
  js: 10 * 1048576, pss_renderer: 20 * 1048576,
  // absolute ceilings over the whole run (wasm heap; Godot video memory at the check's 320x180 viewport)
  // 16 Dec 2026: video 30 -> 27.5 by the rule (25.4 read + 2, rounded up to 0.5) once figures share one mesh an outfit.
  // 23 Dec 2026, the owner's choice: video 27.5 -> 57 and heap 128 -> 168 for the town, land and cast redrawn in Blender (54.4 and
  // 165.6 read; flat over 20 standing rounds, so not a leak). The growth limits above are as they were.
  peakHeap: 168 * 1048576, peakVid: 57 * 1048576,
  // the title on an iPhone-shaped page (844x390 CSS pixels at devicePixelRatio 3): Godot video memory
  phoneVid: 48 * 1048576,
};
function parseSoak(lines) {
  const rows = [];
  for (const l of lines) {
    const m = /^SOAK (cycle|phase)=(\S+)(?: cycle=(\d+))? (.*)$/.exec(l);
    if (!m) continue;
    const kv = { kind: m[1], name: m[2] };
    for (const part of m[4].split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
    }
    kv.cycle = m[1] === 'cycle' ? Number(m[2]) : Number(m[3]);
    rows.push(kv);
  }
  return rows;
}
function soakVerdict(lines) {
  const rows = parseSoak(lines);
  const cyc = rows.filter((r) => r.kind === 'cycle');
  const notes = [];
  const mb = (b) => (b / 1048576).toFixed(1);
  const mbm = (b) => (typeof b === 'number' ? mb(b) : '-');
  notes.push('cycle  game_s  heap_MB  mfp_MB  mused_MB  mfree_MB  js_MB  rend_MB  gpu_MB  objects  nodes  orphans  resources  tex_MB  buf_MB  vid_MB  draws  prims  meshkit  results');
  for (const r of cyc) notes.push(`${String(r.cycle).padStart(5)}  ${String(r.gt).padStart(6)}  ${mb(r.heap).padStart(7)}  ${mbm(r.mfp).padStart(6)}  ${mbm(r.mused).padStart(8)}  ${mbm(r.mfree).padStart(8)}  ${mb(r.js).padStart(5)}  ${mb(r.pss_renderer || 0).padStart(7)}  ${mb(r.pss_gpu || 0).padStart(6)}  ${String(r.oc).padStart(7)}  ${String(r.nc).padStart(5)}  ${String(r.orphan).padStart(7)}  ${String(r.res).padStart(9)}  ${mb(r.tex).padStart(6)}  ${mb(r.buf).padStart(6)}  ${mb(r.vid).padStart(6)}  ${String(r.dc).padStart(5)}  ${String(r.prim).padStart(6)}  ${String(r.meshkit).padStart(7)}  ${r.results || ''}`);
  for (const ph of ['title', 'land', 'screens', 'tower', 'duel']) {
    const p = rows.filter((r) => r.kind === 'phase' && r.name === ph);
    if (p.length) notes.push(`phase ${ph.padEnd(7)} heap ${p.map((r) => mb(r.heap)).join(' ')} | mused ${p.map((r) => mbm(r.mused)).join(' ')} | mfp ${p.map((r) => mbm(r.mfp)).join(' ')} | nodes ${p.map((r) => r.nc).join(' ')} | tex ${p.map((r) => mb(r.tex)).join(' ')} | vid ${p.map((r) => mb(r.vid)).join(' ')} | draws ${p.map((r) => r.dc).join(' ')}`);
  }
  const grows = lines.filter((l) => /^SOAKGROW /.test(l));
  notes.push(`heap grew ${grows.length} time(s): ${grows.map((l) => l.slice(9)).join('; ')}`);
  const bad = [];
  if (cyc.length < 5) bad.push(`only ${cyc.length} cycle lines (want 5)`);
  const last = cyc[cyc.length - 1];
  if (last && last.gt < 720) bad.push(`only ${last.gt} s of game time (want 720)`);
  if (cyc.length >= 3) {
    const a = cyc[1];
    const n = cyc.length - 2;
    // The wasm heap gate: bytes in live allocations (mused, read from dlmalloc) when the page can read them. The memory
    // size (heap) only moves in 16 MB steps, so over 5 cycles one step reads as 4-5.3 MB a cycle whatever the real rate
    // (a step lands wherever the in-use figure crosses a boundary); it is then reported, not gated. Without the finer
    // reading (another engine build) the memory size is gated as before. mfp (malloc's top) also counts free space
    // inside the heap (fragmentation), so it is reported only. See docs/PERF_BUDGET.md.
    const fine = 'mused' in a && 'mused' in last;
    for (const k of ['heap', 'mused', 'mfp', 'js', 'pss_renderer', 'nc', 'orphan', 'tex', 'oc', 'res']) {
      if (!(k in a) || !(k in last)) continue;
      const per = (last[k] - a[k]) / n;
      const gated = k === 'mfp' ? false : k === 'heap' ? !fine : true;
      const ok = per <= SOAK_LIMITS[k];
      const bytes = ['heap', 'mused', 'mfp', 'tex', 'js', 'pss_renderer'].includes(k);
      const tag = !gated ? 'info' : ok ? 'ok ' : 'BAD';
      const why = k === 'heap' && !gated ? ', 16 MB steps: not gated, mused is' : k === 'mfp' ? ', includes free space: not gated' : '';
      notes.push(`${tag} growth per cycle ${k}: ${bytes ? mb(per) + ' MB' : per.toFixed(1)} (limit ${bytes ? mb(SOAK_LIMITS[k]) + ' MB' : SOAK_LIMITS[k]}${why})`);
      if (gated && !ok) bad.push(`${k} grows ${per.toFixed(0)} per cycle`);
    }
  }
  const peakHeap = Math.max(...rows.map((r) => r.peak || 0));
  const peakVid = Math.max(...rows.map((r) => r.vid || 0));
  notes.push(`${peakHeap <= SOAK_LIMITS.peakHeap ? 'ok ' : 'BAD'} peak wasm heap ${mb(peakHeap)} MB (ceiling ${mb(SOAK_LIMITS.peakHeap)})`);
  notes.push(`${peakVid <= SOAK_LIMITS.peakVid ? 'ok ' : 'BAD'} peak video memory ${mb(peakVid)} MB (ceiling ${mb(SOAK_LIMITS.peakVid)})`);
  if (peakHeap > SOAK_LIMITS.peakHeap) bad.push('heap over ceiling');
  if (peakVid > SOAK_LIMITS.peakVid) bad.push('video memory over ceiling');
  return { bad, notes };
}

// Playwright has the browser keep the body of every file a page fetches, in the page's own process, up to about 200 MB
// (measured 23 Dec 2026: 1,000 fetches of 300 KB, 257 MB with Playwright and level, 90 MB in the same browser without it).
// No player has that. Filled to its limit before the first reading, it stands still, and pss_renderer shows the game's own growth.
// True once it is filled; false fails the scenario, so that it can never pass by silently again.
async function fillNetworkLog(page) {
  const isPack = "performance.getEntriesByType('resource').map((e) => e.name).find((n) => /\\/game_[0-9a-f]+\\.wasm/.test(n))";
  const pack = await page.waitForFunction(isPack, null, { timeout: 60000 }).then((h) => h.jsonValue()).catch(() => null);
  if (!pack) return false;
  return page.evaluate(async (url) => {
    let got = 0;
    for (let i = 0; i < 70; i++) got += (await (await fetch(url, { cache: 'no-store' })).arrayBuffer()).byteLength;
    return got > 250e6;
  }, pack).catch(() => false);
}

scenario('perf-soak', 'memory soak: 5+ cycles of the real journey; growth per cycle and peaks under the limits in docs/PERF_BUDGET.md', async (ctx) => {
  const relay = await ctx.newRelay();
  // First the title on a phone-shaped page at devicePixelRatio 3: the canvas and full-size buffers.
  const ph = await ctx.client('phone', { width: 844, height: 390, dpr: 3, audio: true });
  ph.stopRe = /^SOAK done/;
  await ph.start(ctx.base, ['--soak=title'], [relay.url]);
  await waitUntil([ph], () => ph.find(/^SOAK done/), 300);
  const phRow = parseSoak(ph.lines).find((r) => r.name === 'title');
  const phoneNotes = errorNotes([ph]);
  let phoneOk = !!phRow && ph.errors.length === 0;
  if (phRow) {
    phoneOk = phoneOk && phRow.vid <= SOAK_LIMITS.phoneVid;
    phoneNotes.push(`${phRow.vid <= SOAK_LIMITS.phoneVid ? 'ok ' : 'BAD'} phone title (844x390 at dpr 3): video ${(phRow.vid / 1048576).toFixed(1)} MB (ceiling ${(SOAK_LIMITS.phoneVid / 1048576).toFixed(0)}), textures ${(phRow.tex / 1048576).toFixed(1)} MB, buffers ${(phRow.buf / 1048576).toFixed(1)} MB, heap ${(phRow.heap / 1048576).toFixed(1)} MB, renderer ${((phRow.pss_renderer || 0) / 1048576).toFixed(0)} MB, gpu process ${((phRow.pss_gpu || 0) / 1048576).toFixed(0)} MB`);
  } else phoneNotes.push('FAIL: no title reading from the phone-shaped page');
  await ph.close();
  const c = await ctx.client('bot', { width: VW, height: VH, dpr: opts.dpr, audio: true });
  c.stopRe = /^SOAK (done|fail)/;
  // SOAK_CYCLES=N plays N cycles (at least 5) for a longer soak; the time limit grows with it.
  const cycles = Math.max(5, Number(process.env.SOAK_CYCLES) || 5);
  const limitS = 3600 * Math.ceil(cycles / 5);
  await c.start(ctx.base, ['--soak', `--soak-cycles=${cycles}`], [relay.url]);
  const filled = await fillNetworkLog(c.page);
  const r = await waitUntil([c], () => c.find(/^SOAK (done|fail)/), limitS);
  const notes = errorNotes([c]);
  if (!filled) notes.push('FAIL: the browser\'s store of fetched files was not filled first (fillNetworkLog)');
  if (r !== 'ok') notes.push(`no SOAK done within ${limitS}s (${r})`);
  if (c.find(/^SOAK fail/)) notes.push(c.find(/^SOAK fail/));
  const v = soakVerdict(c.lines);
  if (process.env.SOAK_LOG) fs.writeFileSync(process.env.SOAK_LOG, c.lines.join('\n'));
  return { ok: phoneOk && filled && r === 'ok' && !c.find(/^SOAK fail/) && v.bad.length === 0 && c.errors.length === 0, notes: [...phoneNotes, ...notes, ...v.notes, ...v.bad.map((b) => `FAIL: ${b}`)] };
}, true);

// ---- 4b'. the desktop add-on (desk_<hash>.wasm; docs/PERF_BUDGET.md, "Two tiers"): on the desktop tier in a look that
// draws grain (look a), the page fetches it and the land holds the ground and tree grain from it (at least 3 textures);
// on the phone tier in the same look the page does not fetch it and nothing is held. Catches an add-on that stops mounting.
scenario('addon', 'desktop add-on: Full in look a fetches it and the land holds its textures; Safe neither fetches nor holds them', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const level of ['full', 'safe']) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(`addon ${level}`);
    c.quality = level;
    c.look = 'a';
    c.stopRe = /^GATHER /;
    await c.start(ctx.base, ['--autoplay=gather', '--perflog'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^GATHER /) || perfRows(c.lines).filter((x) => x.draw > 0).length >= 4, 150);
    const fetched = await c.page.evaluate(() => performance.getEntriesByType('resource').map((e) => e.name.split('/').pop()).filter((n) => /^desk_[0-9a-f]+\.wasm/.test(n))).catch(() => []);
    notes.push(...errorNotes([c]));
    const rows = perfRows(c.lines).filter((x) => x.draw > 0);
    const held = rows.length ? Math.max(...rows.map((x) => x.texheld || 0)) : -1;
    const want = level === 'full';
    const good = r === 'ok' && c.errors.length === 0 && (want ? fetched.length > 0 && held >= 3 : fetched.length === 0 && held === 0);
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${level}: add-on fetched ${fetched.length ? fetched.join(',') : 'no'}, textures held at most ${held} (want ${want ? 'fetched, at least 3' : 'not fetched, 0'})${r === 'ok' ? '' : ` (${r})`}`);
    await c.close();
  }
  return { ok, notes };
});

// ---- 4c. quality levels (game/scripts/quality.gd)

// Plays the land, a tower duel and a standalone duel (and, in safe, the tower itself) at each level with --perflog, which
// prints the levers read back from the engine (q, scale3d, shadowed lights, sky radiance) next to draw calls and
// memory. Safe must run clean with the levers in force; full is the reference for the side-by-side table.
const QUALITY_RUNS = [
  ['land', ['--autoplay=gather'], /^GATHER /, 150],
  ['tower duel', ['--autoplay=x', '--kind=guardian', '--floor=1'], /^RESULT /, 200],
  ['duel', ['--autoplay=x', '--wild=thrall'], /^RESULT /, 150],
  ['tower', ['--autoplay=tour'], /^WORLD tier=2 /, 300],
];
function perfRows(lines) {
  const rows = [];
  for (const l of lines) {
    if (!l.startsWith('PERFLOG ')) continue;
    const kv = {};
    for (const part of l.slice(8).split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
    }
    if ('q' in kv) rows.push(kv);
  }
  return rows;
}
scenario('quality', 'safe mode: land, tower duel, duel and tower play clean with the levers in force; full and safe side by side', async (ctx) => {
  const notes = [];
  let ok = true;
  const table = {};
  for (const level of ['safe', 'full']) {
    for (const [what, args, finish, secs] of QUALITY_RUNS) {
      if (level === 'full' && what === 'tower') continue;
      const relay = await ctx.newRelay();
      const c = await ctx.client(`${level} ${what}`);
      c.quality = level;
      c.stopRe = finish;
      await c.start(ctx.base, [...args, '--perflog'], [relay.url]);
      const r = await waitUntil([c], () => c.find(finish), secs);
      notes.push(...errorNotes([c]));
      if (r !== 'ok') { ok = false; notes.push(`FAIL: ${level} ${what}: no ${finish} within ${secs}s (${r})`); }
      const rows = perfRows(c.lines).filter((x) => x.draw > 0);
      const rest = rows.slice(Math.min(2, rows.length - 1));
      if (!rest.length) { ok = false; notes.push(`FAIL: ${level} ${what}: no PERFLOG lines`); await c.close(); continue; }
      const wrong = rest.filter((x) => x.q !== level || x.textures !== (level === 'full' ? 1 : 0) || x.models !== (level === 'full' ? 1 : 0) || (level === 'safe' && x.texheld !== 0));
      // Full on land holds the ground grain (2 maps) and the tree grain (lane G4a) at least; Safe holds nothing (checked above).
      // The ink-and-cel look (the default since Build 26) draws ground and trees flat, with no grain: only other looks hold them.
      const celLook = ['', 'cel'].includes(process.env.AG_LOOK || '');
      const heldLow = level === 'full' && what === 'land' && !celLook ? rest.filter((x) => x.texheld < 3) : [];
      const scene = rest.filter((x) => x.dirlights > 0);
      const want = 1.0; // safe keeps the full render scale and sky radiance (see docs/PERF_BUDGET.md); its levers are the cap and shadows
      const badScale = rest.filter((x) => Math.abs(x.scale3d - want) > 0.011);
      const badShadow = scene.filter((x) => (level === 'safe' ? x.shadowed !== 0 : x.shadowed < 1));
      const badRad = scene.filter((x) => String(x.radiance).split(',').some((v) => Number(v) !== 3));
      const problems = [];
      if (wrong.length) problems.push(`level or gates wrong in ${wrong.length} lines (${wrong[0].q})`);
      if (heldLow.length) problems.push(`full land holds ${heldLow[0].texheld} textures, wanted at least 3 (ground and trees)`);
      if (badScale.length) problems.push(`3D scale ${badScale[0].scale3d}, wanted ${want}`);
      if (!scene.length) problems.push('no directional light seen');
      if (badShadow.length) problems.push(`shadowed lights ${badShadow[0].shadowed} at ${level}`);
      if (badRad.length) problems.push(`sky radiance ${badRad[0].radiance} at ${level}`);
      if (problems.length) { ok = false; notes.push(`FAIL: ${level} ${what}: ${problems.join('; ')}`); }
      const mean = (k) => rest.reduce((a, x) => a + x[k], 0) / rest.length;
      const mx = (k) => Math.max(...rest.map((x) => x[k]));
      table[`${what}|${level}`] = { draw: mean('draw'), prim: mean('prim'), tex: mx('tex'), vid: mx('vid'), heap: mx('heap'), n: rest.length, scale: rest[0].scale3d, shadowed: mx('shadowed'), radiance: rest[0].radiance };
      await c.close();
    }
  }
  const mb = (b) => (b / 1048576).toFixed(1);
  notes.push('phase        level  draws   prims   tex_MB  vid_MB  heap_MB  scale3d  shadowed  radiance  samples');
  for (const [key, t] of Object.entries(table).sort()) {
    const [what, level] = key.split('|');
    notes.push(`${what.padEnd(12)} ${level.padEnd(5)}  ${t.draw.toFixed(0).padStart(5)}  ${t.prim.toFixed(0).padStart(6)}  ${mb(t.tex).padStart(6)}  ${mb(t.vid).padStart(6)}  ${mb(t.heap).padStart(7)}  ${t.scale.toFixed(2).padStart(7)}  ${String(t.shadowed).padStart(8)}  ${String(t.radiance).padStart(8)}  ${t.n}`);
  }
  return { ok, notes };
}, true);

// ---- 4e. budgets (docs/PERF_BUDGET.md, "Budgets that fail the build"): download size and memory at fixed phases

// Download: every file the page fetches, gzip level 6 each (what the Pages host serves), from the repo files; the pack is
// the one index.html names. Memory: the survey bot (`--soak=survey`, soak_bot.gd; the tool behind docs/audit/PERF.md)
// stops at the title, in Hearthvale and the six biomes, in a wild duel, in the tower (tier 2) and in a pack duel, and
// prints the engine's monitors; this scenario reads, per stop, the bytes malloc has in use (mused, as perf-soak), Godot's
// video memory (textures + buffers) and the draw calls (mean of 8 frames), and the wasm memory size over the whole run.
// Limits: the highest of the PERF.md median and three 3 Dec 2026 runs of this scenario, plus 4 MB (malloc in use, rounded
// up to a whole MB), plus 2 MB (video, rounded up to 0.5) or times 1.25 (draw calls, rounded up to 10); the Old Ruins and
// the Ashlands get 5 and 3 MB (their readings spread more). The doc says how to change them. MB = 1048576.
// Godot 4.5.2 (lane F1, 3 Dec 2026): the engine holds 3-8 MB more in malloc at every stop, so every malloc limit was set again
// by the same rule from three runs on 4.5.2; so were the three video limits whose reading rose (the tower at both sizes, the
// Full pack duel). The other video limits, the draw calls and the 96 MB memory size stay. The engine download limit fell.
// Build 22 (lane J1, 3 Dec 2026): Cinderlight and the rigged characters became the default, so every limit was set again by
// the same rule from three runs of that build (docs/PERF_BUDGET.md, "Build 22"): draw calls fell to between a third and
// two thirds, video rose by 1.3 to 3.4 MB (five skinned bodies), malloc in use by 1 to 3 MB; the pack grew by 1.46 MB.
const BUDGET = {
  // 7 Dec 2026 (owner, card): tower and pack-duel malloc limits +3 MB at both sizes (the art build, PR 11, raised them about 3 MB).
  // 7 Dec 2026 (owner): pack 4.85 -> 5.00 MB and total 13.95 -> 14.10, for the distinct foe bodies and the Build 25 art (docs/DECISIONS.md).
  // 10 Dec 2026 (owner, card: two tiers; docs/PERF_BUDGET.md, "Two tiers"): the pack was split. Every device downloads the
  // core pack (`pack`) and the engine; only the desktop tier (Full) also fetches the add-on (desk_<hash>.wasm: the textures
  // only Full draws). `total` is what a phone downloads; `deskTotal` is that plus the add-on. Before the split: pack 5.12,
  // total 14.27 (5.10 and 14.23 read; the core then read 2.06 and the add-on 3.04).
  // 28 Dec 2026: pack 2.60 -> 2.75, total 11.75 -> 11.90, deskTotal 19.75 -> 19.90, for generated weapons (arms.gd) and procs
  // (procs.gd). ASKED of the owner by card ("Raise the first-download limit so the weapon system fits?"), not yet
  // answered when this was written; if the answer is no, both scripts move to a pack of their own.
  // 28 Dec 2026: the east's pack 0.05 -> 0.07 (the elflamps, elflamps.gd). Fetched in the background, not part of the first download.
  // 27 Dec 2026 (Neil the Seal): the east's pack 0.05 -> 0.07; his scripts, body and armour's icons are in it (0.055 read). Not part of the first download.
  // 28 Dec 2026 (shots on the land, PR 202, joined with the roof folk of PR 203): the east's pack 0.14 -> 0.16 (0.150 read). Fetched in the background, not part of the first download.
  // 28 Dec 2026 (the merge round with Neil's second half and PRs 205/206): the east's pack 0.16 -> 0.18 (0.162 read). Fetched in the background, not part of the first download.
  // 28 Dec 2026 (owner: "Yes for both", docs/DECISIONS.md): `halls` 0.30 -> 0.36 for the eighth hall, the hall residents and the Noodle
  // House's four modelled pieces. The pack is fetched only when a hall is first entered.
  // 28 Dec 2026, owner's yes ("Yes for both", 12:19 UTC): the first download 2.60 -> 2.75 MB (PR 190) and the halls 0.30 -> 0.36 MB (PRs 200 and 201). The east 0.22: the cities thread's raise (DECISIONS.md).
  // 28 Dec 2026 (the merge with PRs 191, 195, 197 and the bands): the east 0.22 -> 0.25 (0.230 read). Claude's pick; background fetch.
  // 28 Dec 2026 (PR 199's wayside oddities modelled in Blender with PR 208's roof creatures): the land pack 1.00 -> 1.25 (1.143 read), desktop total 19.90 -> 20.15. Desktop tier only. Claude's pick.
  // 28 Dec 2026 (Mac): the east 0.25 -> 0.27 (0.250 read). Claude's pick; background fetch.
  // 29 Dec 2026 (the coordinator's decision, not the owner's word, for ten new work threads): land 1.25 -> 1.50, deskTotal 20.15 -> 20.40,
  // east 0.27 -> 0.35 (read: land 1.226, east 0.266).
  download: { pack: 2.75, engine: 9.00, total: 11.90, addon: 8.00, land: 1.50, deskTotal: 20.40, halls: 0.36, east: 0.35, sea: 0.80 },
  // 27 Dec 2026: sea_<hash>.wasm (the ninja cruiser Midnight, its griffins and quay, and since 28 Dec the wool barge and the kraken: 0.80) is fetched on every tier the first time a hero comes
  // near the Nowt Sea, so it is not in `total`. 0.55 for one modelled ship and what stands on it (0.46). docs/PERF_BUDGET.md, "The sea's pack".
  // 28 Dec 2026 (the cities, PR 191): the east's pack 0.07 -> 0.14; the seven east quest files moved into it from the core pack.
  // 23 Dec 2026: halls_<hash>.wasm is fetched on every tier the first time a dungeon hall is entered, so it is not in `total`.
  // 0.25: three times what the first three halls and all their scripts take (0.08); one second of a 2 Mbit/s phone line.
  // 23 Dec 2026, later: 0.30 for seven halls (0.256 with the Old Pine, the Hollow Drum and the Glass Kiln; the three add 0.019). The coordinator's pick, docs/DECISIONS.md.
  // Music and ambience beds (audio/, tools/audio/CONTRACT.md): streamed by the page after start, so not in `total`. A player
  // fetches one format, so the limit is per format: every .ogg together, and every .m4a together (raw MB; they do not gzip).
  audio: { perFormat: 7.0 },
  // Cutscene stills (art/*.webp at the site root, game/scripts/cutscene.gd): fetched only while a cutscene shows them, so
  // not in `total` either. 15 stills at 1280 wide, quality 70, were 1.40 MB (6 Dec 2026).
  // 28 Dec 2026: 2.0 -> 2.4 for the scroll's 32 pictures of famous things (150 KB; world_hud_famous.gd), each fetched when its page is opened.
  stills: 2.4,
  runs: [
    {
      // The desktop tier (10 Dec 2026, owner: "one that can use what's needed"): one roomy ceiling for every stop instead
      // of the reading plus a little, so desktop features stop competing with the phone's limits. What it still catches:
      // a runaway (a leak shows in perf-soak, whose growth gates are the same for both tiers). Before: per-stop limits
      // 61-74 MB malloc, 21-30.5 MB video, 110-360 draws, memory size 96 MB.
      name: 'desktop (full) 817x645', view: { width: 817, height: 645, dpr: 1, audio: true }, quality: 'full', heap: 256,
      // stop: [malloc in use MB, Godot video MB, draw calls]
      phases: Object.fromEntries(['title', 'land-village', 'land-meadow', 'land-forest', 'land-marsh', 'land-quarry', 'land-ruins',
        'land-ashlands', 'duel-solo', 'duel-band', 'tower', 'duel-pack'].map((p) => [p, [128, ['land-quarry', 'duel-solo', 'duel-band'].includes(p) ? 68 : 64, p === 'duel-band' ? 800 : p === 'land-village' ? 560 : 500]])),
      // 30 Dec 2026 (owner, card: "Raise both, this build only"): duel-solo and duel-band video memory 64 -> 68 MB (64.3-66.5 read),
      // land-village draw calls 500 -> 560 (493-512 read, the modelled climbs and region buildings). Desktop only.
      // duel-band (29 Dec 2026, the coordinator's decision): 800 draw calls (531-709 read: three foes, their flags and camp).
      // duel-band: the Brothers' camp moved off Ballusbag's chunks (28 Dec), 63.6 of 64 MB video.
      // duel-band (28 Dec 2026): a named band's fight on the land (game/land/bands.gd), three foes with their flags at their camp. Desktop only.
      // 23 Dec 2026 (owner, card: "Raise it to 68 MB"): the quarry stop's video ceiling is 68 (62.6 to 64.6 read with the Strid Woods beside it).
    },
    {
      // The phone tier keeps its per-stop limits: the reading plus a little, set from three runs (docs/PERF_BUDGET.md).
      // 7 Dec 2026 (owner, card): draw-call limits raised to the cel look's readings plus about 10% (cel is the default from Build 26).
      // 10 Dec 2026 (owner, card): marsh 190 and forest 145 for the gear outline (PR 34, about +12 draws a stop); the Full
      // limits raised on the same card (ruins 150, ashlands 130) are now under the desktop tier's one ceiling.
      // 11 Dec 2026 (owner, card: "Raise limits, phones get them on dev"): the modular figures on the phone tier, worn light
      // (mj_figure.gd). Each stop is read once the figures have settled (soak_bot.gd _survey_line); limits are two runs'
      // readings plus about 2 MB. Raised: malloc title 60 to 66, ruins 70 to 72, duel-solo 71 to 73, tower 58 to 61,
      // duel-pack 65 to 67; video title 17.5 to 24, village 21 to 23, meadow 21 to 24; memory size 96 to 116 (the heap's
      // next step, 115 read: figures being dressed are the peak). A real phone test comes before any release.
      // 17 Dec 2026 (owner, card: "Raise phone limits by 1 MB"): Act 3's quest text, quest foes and endings add 1.0 MB of
      // malloc at every stop (title 65.3 to 66.3 read). Every phone malloc limit is raised by 1.
      // Combined in the merge of PR 90 after PR 92: the rule-based limits below already sit above the +1 MB readings.
      // 17 Dec 2026 (owner: yes to re-setting the phone limits by the written rule; docs/DECISIONS.md): the highest of two
      // runs + 4 MB malloc (whole MB), + 2 MB video (to 0.5), x 1.25 draws (to 10); Ruins and Ashlands + 5 and + 3 MB. A limit
      // the rule would have lowered was left as it was. Before: the 11 Dec limits, about 2 MB over their readings.
      // 19 Dec 2026 (owner, card: "Raise phone title limit to 77 MB"): the combat pass (PR 99) and the anime pass, heir and
      // blades (PRs 102-104) took the phone title to 75.4 MB malloc, 24.9 MB video. Title raised to 77 MB and 26 MB video.
      // 20 Dec 2026 (owner, card: "Raise them to fit"): the ember trail (PR 113) and the tougher fights (PR 110) read ruins
      // 162 and ashlands 151 draws, duel-solo 77.2 and tower 64.3 MB. Draws there +15, those two malloc limits +2 MB; title video 26 to 27 (26.3 read); duel-pack 71 to 73 (71.1 read).
      name: 'phone (safe) 844x390@2', view: { width: 844, height: 390, dpr: 2, audio: true }, quality: 'safe', heap: 116,
      phases: {
        'title': [77, 27, 230], 'land-village': [72, 23.5, 300], 'land-meadow': [71, 24.5, 200], 'land-forest': [68, 20, 180],
        'land-marsh': [70, 20, 220], 'land-quarry': [73, 20, 230], 'land-ruins': [76, 25.5, 165], 'land-ashlands': [74, 25, 155],
        'duel-solo': [78, 25, 320], 'tower': [69, 17, 210], 'duel-pack': [73, 21, 250],
        'land-howarth': [59, 22.5, 190], 'land-hawton': [68, 28, 360],  // 30 Dec 2026: new stops, by the rule; 54.8 and 64.0 MB read (Hawton 64.5 without PR 242, which adds nothing to it)
        'land-toffley': [62, 25.5, 290], 'land-saltcote': [64, 26.5, 330],  // 28 Dec 2026: Brook Street and Tenter Fields; 57.7 and 60.4 read on the joined build once far_mesh.gd kept one copy, + the 19 Dec rule
      },
    },
  ],
  // A run must reach these stops; the others can be lost to a foe catching the bot (as in PERF.md) and are then only noted,
  // but no more than two may be missing.
  required: ['title', 'land-village', 'tower'],
  maxMissing: 2,
};

function downloadSizes() {
  const zlib = require('zlib');
  const html = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
  const files = new Set(['index.html', 'engine452.js', 'index.png', 'engine452.audio.worklet.js', 'engine452.audio.position.worklet.js']);
  for (const m of html.matchAll(/"([\w-]*part\d+\.wasm)"/g)) files.add(m[1]);
  const pack = (/realFetch\("(game_[0-9a-f]+\.wasm)"/.exec(html) || [])[1];
  if (pack) files.add(pack);
  for (const m of html.matchAll(/src="(loading\/[\w.-]+)"/g)) files.add(m[1]);  // the loading splash and logo (tools/build.py), when there are any
  const desk = (/var DESK="(desk_[0-9a-f]+\.wasm)"/.exec(html) || [])[1];
  const land = (/var LAND="(land_[0-9a-f]+\.wasm)"/.exec(html) || [])[1];
  const out = { pack: 0, engine: 0, total: 0, raw: 0, addon: 0, land: 0, halls: 0, packFile: pack || null, deskFile: desk || null, hallsFile: (/var HALLS="(halls_[0-9a-f]+\.wasm)"/.exec(html) || [])[1] || null, missing: [] };
  out.eastFile = (/var EAST="(east_[0-9a-f]+\.wasm)"/.exec(html) || [])[1] || null;
  out.east = 0;
  if (out.eastFile && fs.existsSync(path.join(ROOT, out.eastFile))) out.east = zlib.gzipSync(fs.readFileSync(path.join(ROOT, out.eastFile)), { level: 6 }).length;
  else out.missing.push(out.eastFile || "the east's pack (east_*.wasm)");
  out.seaFile = (/var SEA="(sea_[0-9a-f]+\.wasm)"/.exec(html) || [])[1] || null;
  out.sea = 0;
  if (out.seaFile && fs.existsSync(path.join(ROOT, out.seaFile))) out.sea = zlib.gzipSync(fs.readFileSync(path.join(ROOT, out.seaFile)), { level: 6 }).length;
  else out.missing.push(out.seaFile || "the sea's pack (sea_*.wasm)");
  if (out.hallsFile && fs.existsSync(path.join(ROOT, out.hallsFile))) out.halls = zlib.gzipSync(fs.readFileSync(path.join(ROOT, out.hallsFile)), { level: 6 }).length;
  else out.missing.push(out.hallsFile || 'the halls pack (halls_*.wasm)');
  if (desk) {
    const fp = path.join(ROOT, desk);
    if (fs.existsSync(fp)) out.addon = zlib.gzipSync(fs.readFileSync(fp), { level: 6 }).length;
    else out.missing.push(desk);
  }
  if (land) {
    const fp = path.join(ROOT, land);
    if (fs.existsSync(fp)) out.land = zlib.gzipSync(fs.readFileSync(fp), { level: 6 }).length;
    else out.missing.push(land);
  }
  for (const f of files) {
    const fp = path.join(ROOT, f);
    if (!fs.existsSync(fp)) { out.missing.push(f); continue; }
    const b = fs.readFileSync(fp);
    const gz = zlib.gzipSync(b, { level: 6 }).length;
    out.total += gz;
    out.raw += b.length;
    if (f === pack) out.pack += gz;
    else if (/^[\w-]*part\d+\.wasm$/.test(f)) out.engine += gz;
  }
  return out;
}

// The streamed music and beds under audio/, by format (raw bytes; files fetched only when a track plays).
function audioSizes() {
  const out = { ogg: 0, m4a: 0, files: 0 };
  const walk = (dir) => {
    if (!fs.existsSync(dir)) return;
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const fp = path.join(dir, e.name);
      if (e.isDirectory()) walk(fp);
      else {
        const ext = path.extname(e.name).slice(1);
        if (ext in out) { out[ext] += fs.statSync(fp).size; out.files++; }
      }
    }
  };
  walk(path.join(ROOT, 'audio'));
  return out;
}

function surveyRows(lines) {
  const rows = {};
  for (const l of lines) {
    if (!l.startsWith('SURVEY phase=')) continue;
    const kv = {};
    for (const part of l.slice(7).split(' ')) {
      const e = part.indexOf('=');
      if (e > 0) kv[part.slice(0, e)] = isNaN(Number(part.slice(e + 1))) ? part.slice(e + 1) : Number(part.slice(e + 1));
    }
    rows[kv.phase] = kv;
  }
  return rows;
}

scenario('budget', 'download size (gzip) per tier and, at fixed stops at 817x645 Full (desktop tier) and a phone-shaped Safe page (phone tier), malloc in use, video memory and draw calls under the limits in docs/PERF_BUDGET.md', async (ctx) => {
  const notes = [];
  let ok = true;
  const M = 1048576;
  const line = (good, what, got, limit, unit) => { if (!good) ok = false; notes.push(`${good ? 'ok ' : 'BAD'} ${what}: ${got} ${unit} (limit ${limit})`); };
  const d = downloadSizes();
  if (d.missing.length || !d.packFile) { ok = false; notes.push(`FAIL: download: ${d.packFile ? '' : 'index.html names no pack; '}missing ${d.missing.join(', ') || 'nothing'}`); }
  line(d.pack / M <= BUDGET.download.pack, `download, the core pack ${d.packFile} (gzip)`, (d.pack / M).toFixed(2), BUDGET.download.pack.toFixed(2), 'MB');
  line(d.engine / M <= BUDGET.download.engine, 'download, the engine e452-part*.wasm (gzip)', (d.engine / M).toFixed(2), BUDGET.download.engine.toFixed(2), 'MB');
  line(d.total / M <= BUDGET.download.total, `download, phone tier: every file but the add-on (gzip; ${(d.raw / M).toFixed(1)} MB raw)`, (d.total / M).toFixed(2), BUDGET.download.total.toFixed(2), 'MB');
  line(d.addon / M <= BUDGET.download.addon, `download, desktop add-on ${d.deskFile || '(none)'} (gzip)`, (d.addon / M).toFixed(2), BUDGET.download.addon.toFixed(2), 'MB');
  line(d.land / M <= BUDGET.download.land, 'download, the map pieces only the desktop tier fetches, land_*.wasm (gzip)', (d.land / M).toFixed(2), BUDGET.download.land.toFixed(2), 'MB');
  line((d.total + d.addon + d.land) / M <= BUDGET.download.deskTotal, 'download, desktop tier: every file, the add-on and the map pieces (gzip)', ((d.total + d.addon + d.land) / M).toFixed(2), BUDGET.download.deskTotal.toFixed(2), 'MB');
  line(d.halls / M <= BUDGET.download.halls, `streamed later, the dungeon halls ${d.hallsFile || '(none)'} (gzip)`, (d.halls / M).toFixed(3), BUDGET.download.halls.toFixed(2), 'MB');
  line(d.east / M <= BUDGET.download.east, `fetched in the background, the east land's far places ${d.eastFile || '(none)'} (gzip)`, (d.east / M).toFixed(3), BUDGET.download.east.toFixed(2), 'MB');
  line(d.sea / M <= BUDGET.download.sea, `streamed later, the ninja cruiser ${d.seaFile || '(none)'} (gzip)`, (d.sea / M).toFixed(3), BUDGET.download.sea.toFixed(2), 'MB');
  const au = audioSizes();
  for (const f of ['ogg', 'm4a']) {
    line(au[f] / M <= BUDGET.audio.perFormat, `streamed later, music and beds audio/**/*.${f} (raw)`, (au[f] / M).toFixed(2), BUDGET.audio.perFormat.toFixed(2), 'MB');
  }
  const artDir = path.join(ROOT, 'art');
  const stills = fs.existsSync(artDir) ? fs.readdirSync(artDir).filter((f) => f.endsWith('.webp')).reduce((n, f) => n + fs.statSync(path.join(artDir, f)).size, 0) : 0;
  line(stills / M <= BUDGET.stills, 'streamed later, cutscene stills and portraits art/*.webp (raw)', (stills / M).toFixed(2), BUDGET.stills.toFixed(2), 'MB');
  // BUDGET_ONLY=download stops here (no browser), BUDGET_ONLY=phone reads the phone tier alone, BUDGET_ONLY=desktop the desktop tier; BUDGET_PRINT=1 also prints each run's readings in the shape of BUDGET.
  if (process.env.BUDGET_ONLY === 'download') return { ok, notes };
  for (const run of BUDGET.runs.filter((x) => (process.env.BUDGET_ONLY !== 'phone' || x.quality === 'safe') && (process.env.BUDGET_ONLY !== 'desktop' || x.quality === 'full'))) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(run.name, run.view);
    c.quality = run.quality;
    c.stopRe = /^SOAK (done|fail)/;
    await c.start(ctx.base, process.env.BUDGET_DUMP ? ['--soak=survey', '--survey-dump', ...(process.env.BUDGET_STOPS ? [`--survey-only=${process.env.BUDGET_STOPS}`] : [])] : ['--soak=survey'], [relay.url]);  // BUDGET_DUMP=1: what the meshes at each stop weigh (soak_bot.gd _survey_dump)
    const r = await waitUntil([c], () => c.find(/^SOAK (done|fail)/), 1200);
    notes.push(...errorNotes([c]));
    if (process.env.BUDGET_DUMP) notes.push(...c.lines.filter((l) => /^SURVEYDUMP /.test(l)));
    if (r !== 'ok' || c.find(/^SOAK fail/)) { ok = false; notes.push(`FAIL: ${run.name}: the survey did not finish (${c.find(/^SOAK fail/) || r})`); }
    const rows = surveyRows(c.lines);
    await c.close();
    const missing = Object.keys(run.phases).filter((p) => !rows[p]);
    const lost = missing.filter((p) => BUDGET.required.includes(p));
    if (lost.length || missing.length > BUDGET.maxMissing) { ok = false; notes.push(`FAIL: ${run.name}: no reading at ${missing.join(', ')}`); }
    else if (missing.length) notes.push(`note ${run.name}: no reading at ${missing.join(', ')} (the bot was caught there; allowed)`);
    notes.push(`${run.name}:  stop        in use MB (limit)  video MB (limit)  draws (limit)  nodes  materials`);
    let peak = 0;
    const bad = [];
    for (const [p, lim] of Object.entries(run.phases)) {
      const g = rows[p];
      if (!g) continue;
      peak = Math.max(peak, g.heap || 0);
      const got = [typeof g.mused === 'number' ? g.mused / M : NaN, g.vid / M, g.draw8];
      const over = got.map((v, i) => !(v <= lim[i]));
      ['malloc in use', 'video memory', 'draw calls'].forEach((k, i) => { if (over[i]) bad.push(`${p}: ${k} ${i < 2 ? got[i].toFixed(1) + ' MB' : got[i]}, limit ${lim[i]}`); });
      const cell = (i) => `${(i < 2 ? got[i].toFixed(1) : String(got[i])).padStart(6)} (${String(lim[i]).padStart(4)})${over[i] ? '!' : ' '}`;
      notes.push(`  ${over.some(Boolean) ? 'BAD' : 'ok '} ${p.padEnd(14)} ${cell(0)}     ${cell(1)}    ${cell(2)}  ${String(g.nc).padStart(5)}  ${g.mats === undefined ? '' : String(g.mats).padStart(5)}`);
    }
    if (process.env.BUDGET_PRINT) notes.push(`  readings: ${JSON.stringify(Object.fromEntries(Object.keys(run.phases).filter((p) => rows[p]).map((p) => [p, [Number((rows[p].mused / M).toFixed(1)), Number((rows[p].vid / M).toFixed(1)), rows[p].draw8]])))}`);
    // Not limited, for a lane's before and after: bytes of malloc in use, bytes of video memory, resources alive, and the
    // separate material objects the scene draws with (`mats`, soak_bot.gd).
    if (process.env.BUDGET_PRINT) notes.push(`  detail [malloc bytes, video bytes, resources, materials]: ${JSON.stringify(Object.fromEntries(Object.keys(run.phases).filter((p) => rows[p]).map((p) => [p, [rows[p].mused, rows[p].vid, rows[p].res, rows[p].mats]])))}`);
    if (Object.values(rows).some((g) => typeof g.mused !== 'number')) { ok = false; notes.push(`FAIL: ${run.name}: no malloc reading (other engine files? see dlmallocStateAddr)`); }
    line(peak / M <= run.heap, `${run.name}: wasm memory size, peak`, (peak / M).toFixed(0), run.heap, 'MB');
    if (bad.length) { ok = false; notes.push(`FAIL: ${run.name}: ${bad.length} reading(s) over the limit (marked ! above): ${bad.slice(0, 4).join('; ')}${bad.length > 4 ? '; ...' : ''}`); }
  }
  return { ok, notes };
}, true);

// ---- 4e2. the dungeon halls (docs/DUNGEONS.md, "Technical contract"; game/scripts/dungeon_bot.gd)

// The steepest a hall's camera may look, degrees below level.
const MAX_PITCH = 55;

// One hall from its first floor to its clear by the hall robot. `rooms` must all be in its record, and `lines` printed; `also` is given everything it printed.
function hallRun(ctx, id, { args = [], rooms = [], lines = [], seconds = 420, draws = 200, also = null }) {
  return solo(ctx, {
    args: ['--autoplay=dungeon', `--hall=${id}`, ...args], finish: /^HALL (DONE|FAILED)/, fail: /^HALL FAILED/, seconds,
    verify: (all) => {
      if (also) also(all);
      for (const r of rooms) if (!lineOf(all, new RegExp(`^HALL room=${r} `))) return `no record of room ${r}`;
      for (const re of lines) if (!lineOf(all, re)) return `no line matching ${re}`;
      const stuck = lineOf(all, /^UNSTUCK/);
      if (stuck) return `the hero was in a wall: ${stuck}`;
      // Indoors the hero runs as fast as on the land, and the camera never looks down from the ceiling (docs/DUNGEONS.md, "Movement").
      const [, top, land] = /top=([\d.]+) land=([\d.]+)/.exec(lineOf(all, /^HALL speed /)) || [];
      if (!(Math.abs(top - land) <= 0.1)) return `the hero's top speed in the hall was ${top} m/s, on the land it is ${land}`;
      const cams = all.map((l) => /^HALL cam pitch=(-?\d+) at=(\w+)/.exec(l)).filter(Boolean);
      if (!cams.some((m) => m[2] === 'back_wall')) return 'no camera sample at the start room\'s back wall';
      const steep = cams.find((m) => Number(m[1]) > MAX_PITCH);
      if (steep) return `the camera looks ${steep[1]} degrees down at ${steep[2]}, more than ${MAX_PITCH}`;
      const d = Number((/draws=(\d+)/.exec(lineOf(all, /^HALL DONE/)) || [])[1]);
      return d > draws ? `${d} draw calls in a frame, more than ${draws}` : '';
    },
  });
}

scenario('hall-test', 'the test hall, both floors: lever door, a duel on a beam, the fall and the way back, plate door, a duel with no dodging and no flask, the exit; and a reload goes back to the shrine rested at', async (ctx) => {
  const r = await hallRun(ctx, 'test_hall', {
    args: ['--skills=8'], rooms: ['yard', 'gallery', 'pit', 'landing', 'cell', 'narrow'], seconds: 240,
    lines: [/^HALL room=gallery .*falls=1 /, /^HALL EVENT duel_fall .*foe/, /^HALL IN test_hall floor=2 /, /^HALL CLEAR test_hall .*first=true seals=.*vaults/],
  });
  if (!r.ok) return r;
  // By hand, saving on: floor 2's shrine is rested at with E, then the page is loaded again without arguments.
  const relay = await ctx.newRelay();
  const c = await ctx.client('hall-reload');
  await c.start(ctx.base, ['--hall=test_hall', '--hall-floor=2'], [relay.url]);
  const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
  const saved = () => c.page.evaluate(() => ((JSON.parse(localStorage.getItem('ashgrave_save_v1') || '{}').halls || {}).runs || {}).test_hall || {});
  const notes = [];
  if (!(await until(/^HALL IN test_hall floor=2 .*shrine=- /, 60))) notes.push('--hall --hall-floor=2 did not enter the hall');
  else {
    await sleep(1500);
    for (let i = 0; i < 12 && (await saved()).at !== 'shrine'; i++) {
      await c.page.keyboard.press('e');
      await sleep(700);
    }
    if ((await saved()).at !== 'shrine') notes.push('the shrine was not rested at (it is in reach from the start of the floor)');
    else {
      c.lines.length = 0;
      await c.page.goto(`${ctx.base}/index.html?relay=${encodeURIComponent(relay.url)}`);
      if (!(await until(/^HALL IN test_hall floor=2 .*shrine=shrine /, 60))) notes.push('a reload did not go back to the hall at its shrine');
    }
  }
  notes.push(...errorNotes([c]));
  await c.close();
  return { ok: notes.length === 0, notes: [...r.notes, ...notes, 'a reload goes back to the shrine: ' + (notes.length ? 'NO' : 'yes')] };
});

// The halls' own pack (docs/PERF_BUDGET.md, "The halls' pack"; game/scripts/descent.gd), as a player meets it: from an entrance on the land,
// with the first fetch refused.
scenario('hall-pack', 'the halls\' pack: the land fetches nothing of it; E at an entrance fetches it and enters the hall; a fetch that fails says so, E tries again and ESC goes back to the land', async (ctx) => {
  const relay = await ctx.newRelay();
  const c = await ctx.client('hall-pack');
  c.quality = 'safe';
  c.seed = JSON.stringify({ tutorial_done: true, version: 1, xpc: 1, ow_x: 72, ow_z: 16.5, skills: { blade: 5000, guard: 5000, agility: 5000 } });  // enough for the door
  const notes = [];
  const asked = [];
  let refuse = true;
  const goto = c.start.bind(c);
  const launch = goto(ctx.base, [], [relay.url]);
  while (!c.page) await sleep(50);
  c.page.on('request', (r) => { if (/halls_/.test(r.url())) asked.push(Date.now()); });
  await c.page.route(/halls_[0-9a-f]+\.wasm/, (route) => (refuse ? route.fulfill({ status: 404, body: '' }) : route.continue()));
  await launch;
  const mode = () => c.page.evaluate(() => { for (const k of Object.keys(localStorage)) { try { const o = JSON.parse(localStorage.getItem(k)); if (o && o.mode && o.run) return o.mode; } catch (e) {} } return ''; }).catch(() => '');
  const until = async (done, s, key) => { const end = Date.now() + s * 1000; while (Date.now() < end) { if (await done()) return true; if (key) await c.page.keyboard.press(key); await sleep(700); } return false; };
  const failed = () => c.lines.filter((l) => /^HALL FAILED the halls' files/.test(l)).length;
  if (!(await until(async () => (await mode()) === 'title', 60))) notes.push('the title did not come');
  if (asked.length) notes.push('the pack was fetched at the title');
  await c.page.keyboard.press('Enter');
  if (!(await until(async () => (await mode()) === 'land', 40))) notes.push('the land did not start');
  await sleep(2000);
  if (asked.length) notes.push('the pack was fetched on the land');
  if (!(await until(() => failed() === 1, 40, 'e'))) notes.push('a refused fetch was not told');
  if (opts.shots) await c.page.screenshot({ path: path.join(opts.shots, 'hall-pack-failed.png') });
  await sleep(500);
  await c.page.keyboard.press('Escape');
  if (!(await until(async () => (await mode()) === 'land', 40))) notes.push('ESC did not go back to the land');
  await sleep(1500);
  if (!(await until(() => failed() === 2, 40, 'e'))) notes.push('a second refused fetch was not told');
  refuse = false;
  await sleep(500);
  await c.page.keyboard.press('e');
  if (!(await until(() => c.find(/^HALL IN still_water floor=1 /), 60))) notes.push('E did not fetch it again and enter the hall');
  if (asked.length !== 3) notes.push(`${asked.length} fetches, want 3`);
  notes.push(...errorNotes([{ label: c.label, errors: c.errors.filter((e) => !/404/.test(e)) }]));
  await c.close();
  return { ok: notes.length === 0, notes: notes.length ? notes : ['nothing fetched on the land; refused twice and told; back to the land; then the hall'] };
});

scenario('hall-find', 'a new hero is told of the first hall by Old Hobb, finds its mark on the map, follows the embers to it on foot, is refused at the door for want of skill, and goes down once it has the levels', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--find-bot'], finish: /^(HALL IN still_water|FIND FAILED|HALL FAILED)/, fail: /FAILED/, seconds: 240,
  verify: (all) => {
    for (const re of [/^FIND start known=false mark=! done=false/, /^FIND told quest=Find the red gate .* known=true /, /^FIND refused prompt=NEEDS BLADE 4, AGILITY 3$/, /^FIND door prompt=ENTER label=Hall of Still Water .*level 4.* step=Clear .* map=true/]) {
      if (!lineOf(all, re)) return `no line matching ${re}`;
    }
    return '';
  },
}));

// The movement pieces (docs/DUNGEONS.md, "Movement pieces"). Each crossing is failed on its first try and crossed on its second
// (--answer=miss,perfect), so both ends of every piece are played: the fall, the climb back, and the crossing.
scenario('hall-move', 'the hall of movement pieces, four floors: logs, a swinging weight, paper floors and wind, each fallen from once and then crossed, the skill side ways solved, no level-90 wall opened', async (ctx) => {
  const all = ['log_easy', 'log_hard', 'paper_easy', 'paper_hard', 'wind_easy', 'wind_hard'];
  return hallRun(ctx, 'test_move', {
    args: ['--skills=8', '--answer=miss,perfect'], rooms: ['log', 'broken', 'low1a', 'low1b', 'paper', 'torn', 'low2a', 'low2b', 'gale', 'storm', 'low3a', 'low3b', 'end3'], seconds: 300,
    lines: [...all.map((p) => new RegExp(`^HALL piece=${p} .*result=fell tries=1 `)), ...all.map((p) => new RegExp(`^HALL piece=${p} .*result=crossed tries=2 `)),
      ...['roots', 'sump', 'wall', 'forge'].map((p) => new RegExp(`^HALL piece=${p} .*result=solved`)), /src=weight/, /^HALL CLEAR test_move .*vaults/],
  });
});

scenario('hall-combat', 'the combat pieces and room laws (docs/DUNGEONS.md): every piece solved, every law fought under; then again with wrong answers first, so that each fail path is played and got past', async (ctx) => {
  const solved = ['sign_shown', 'sign_lan', 'sign_stat', 'sign_foe', 'shot_one', 'shot_two', 'line_one', 'line_two', 'gate_one', 'gate_two', 'bells_one', 'bells_two', 'shade']
    .map((id) => new RegExp(`^HALL piece=${id} .*result=solved `));
  const rooms = ['s_yard', 's_lan', 's_stat', 's_guard', 'd_one', 'd_two', 'l_one', 'l_two', 'g_one', 'g_two', 'b_one', 'b_two', 'w_dark', 'w_wind', 'w_seal', 'w_quiet', 'w_near', 'w_ink'];
  const clean = await hallRun(ctx, 'test_combat', { args: ['--skills=12'], rooms, lines: solved, seconds: 420 });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_combat', {
    args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 480,
    lines: [...solved, /^HALL piece=bells_two .*result=rose /, /^HALL piece=sign_lan .*result=ambush /, /^HALL piece=wake_a .*result=woken /, /^HALL piece=shot_two .*result=reset .*why=order/,
      /^HALL piece=shot_one .*missed=1 /, /^HALL piece=line_two .*result=out .*why=order/, /^HALL piece=gate_one .*result=dropped /, /^HALL piece=wake_g .*result=woken /],
  });
  return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
});

scenario('hall-pine', 'the root knot and the law regrow (docs/DUNGEONS.md, "Court of the Old Pine"): a knot, a pair, a kept one and a loud one cut; a foe that mends; then with wrong cuts first, so that a loud root wakes its sleeper', async (ctx) => {
  const rooms = ['tp_a', 'tp_b', 'tp_c', 'tp_d'];
  const solved = ['tp_one', 'tp_left', 'tp_right', 'tp_kept', 'tp_loud'].map((p) => new RegExp(`^HALL EVENT piece_solved .*"${p}"`));
  const clean = await hallRun(ctx, 'test_pine', { args: ['--skills=10'], rooms, lines: [...solved, /^HALL EVENT duel_mend /, /^HALL CLEAR test_pine /], seconds: 300 });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_pine', { args: ['--skills=12', '--hallmiss=3'], rooms, seconds: 420,
    lines: [...solved, /^HALL piece=tp_loud type=knot result=ambush /, /^HALL CLEAR test_pine /] });
  return { ok: missed.ok, notes: [...clean.notes, ...missed.notes.map((n) => 'with wrong cuts first: ' + n)] };
});

scenario('hall-wheel', 'the prayer wheels: a slow one and a quick one that turns about, struck slat by slat, a painted door run through and a note read; then again with wrong throws first: a dart is turned, a sleeper hears the bell', async (ctx) => {
  const solved = ['tl_one', 'tl_two'].map((id) => new RegExp(`^HALL piece=${id} type=wheel result=solved `));
  const rooms = ['tl_easy', 'tl_hard', 'tl_back'];
  const clean = await hallRun(ctx, 'test_wheel', { args: ['--skills=14'], rooms, lines: [...solved, /^HALL piece=tl_one .*veil=true/, /^HALL piece=tl_two .* first=true /, /^HALL piece=tl_paint type=secret result=solved /, /^HALL CLEAR test_wheel /], seconds: 300 });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_wheel', { args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 360,
    lines: [...solved, /^HALL piece=tl_one .*result=miss .*why=plain/, /^HALL piece=tl_two .*result=miss tries=3 /, /^HALL piece=tl_heard .*result=woken /, /^HALL CLEAR test_wheel /] });
  return { ok: missed.ok, notes: [...clean.notes, 'with wrong throws first:', ...missed.notes] };
});

// The war drums and the law of the kept beat (docs/DUNGEONS.md, "The Hollow Drum"; dungeon_piece_drum.gd, duel_laws.gd `tempo`).
scenario('hall-drum', 'the drum test hall: plain drums, quickening drums and call-and-answer drums met beat for beat, a duel under the drum\'s beat; then again with wrong answers first (early, late, wrong side), and the misses wake what was listening', async (ctx) => {
  const solved = ['td_one', 'td_two', 'td_three'].map((id) => new RegExp(`^HALL piece=${id} type=drum result=solved `));
  const rooms = ['td_plain', 'td_echo', 'td_law'];
  const clean = await hallRun(ctx, 'test_drum', { args: ['--skills=14'], rooms, lines: [...solved, /^HALL room=td_law .*laws=tempo /, /^HALL CLEAR test_drum /], seconds: 300 });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_drum', {
    args: ['--skills=20', '--hallmiss=3'], rooms, seconds: 360,
    lines: [...solved, /^HALL piece=td_one .*result=reset .*why=wrong/, /^HALL piece=td_two .*result=reset .*why=early/, /^HALL piece=td_three .*result=reset .*why=late/, /^HALL piece=td_heard .*result=woken /],
  });
  return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
});

// The Glass Kiln's own piece and law (docs/DUNGEONS.md, "The Glass Kiln"), in the small hall test_glass.
scenario('hall-glass', 'the shard gallery and the law brittle: the gallery crossed by dodging through its sheets and a duel fought under the law; then with the first two sheets let through, so that the hero is cut, set back and crosses on a later try', async (ctx) => {
  const rooms = ['tg_yard', 'tg_pipes', 'tg_end'];
  const clean = await hallRun(ctx, 'test_glass', { args: ['--skills=24'], rooms, seconds: 300,
    lines: [/^HALL piece=tg_shards type=shards result=crossed tries=1 first=1 /, /^HALL piece=tg_shards .*grade=(perfect|ok) /, /^HALL room=tg_end .*laws=brittle /, /^HALL CLEAR test_glass /] });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_glass', { args: ['--skills=24', '--hallmiss=2'], rooms, seconds: 300,
    lines: [/^HALL piece=tg_shards .*grade=hit /, /^HALL piece=tg_shards type=shards result=hit /, /^HALL piece=tg_shards type=shards result=crossed tries=3 /, /^HALL CLEAR test_glass /] });
  return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
});

// The Midnight Noodle House's own piece and law (docs/DUNGEONS.md, "The Midnight Noodle House"), in the small hall test_noodle.
scenario('hall-noodle', 'the pour and the law steam: a sliding row, a blind bowl and a plain row ladled to their lines and a duel fought under the steam; then with the first pour of each run over, so that the hero is scalded and pours again', async (ctx) => {
  const rooms = ['tn_yard', 'tn_pass', 'tn_end'];
  const solved = (id, more) => new RegExp(`^HALL piece=${id} type=pour result=solved tries=${more}`);
  const clean = await hallRun(ctx, 'test_noodle', { args: ['--skills=28'], rooms, seconds: 300,
    lines: [solved('tn_slide', '0 first=true .*slide=0\\.5 '), solved('tn_blind', '0 first=true .*blind=true '), solved('tn_plain', '0 first=true '), /^HALL room=tn_end .*laws=steam /, /^HALL CLEAR test_noodle /] });
  if (!clean.ok) return clean;
  const missed = await hallRun(ctx, 'test_noodle', { args: ['--skills=28', '--hallmiss=1'], rooms, seconds: 300,
    lines: [/^HALL piece=tn_plain type=pour result=spilt tries=1 .*why=over /, solved('tn_slide', '1 '), solved('tn_blind', '1 '), solved('tn_plain', '1 '), /^HALL room=tn_pass .*dmg=[1-9]/, /^HALL CLEAR test_noodle /] });
  return { ok: missed.ok, notes: [...clean.notes, ...missed.notes] };
});
// Those who live in the halls (docs/DUNGEONS.md, "Dwellers"; dungeon_piece_dweller.gd), one of each kind of ask, in the small hall test_dweller.
scenario('hall-dweller', 'three dwellers of a test hall: each is talked to, its ask (a fact, a fight won unhurt, a quiet crossing) met and paid for, and one opens a side vault; the hall clears the same with all of them left alone; and by hand, one who has asked still knows it after a reload', async (ctx) => {
  const rooms = ['te_yard', 'te_ring', 'te_hush', 'te_end'];
  const asks = { te_fact: 'fact', te_knight: 'unhurt', te_quiet: 'quiet', te_errand: 'fact' };  // te_errand: an errand, met by te_fact's being paid (`paid:`)
  const talked = Object.entries(asks).flatMap(([id, ask]) => [new RegExp(`^HALL dweller=${id} state=met ask=${ask} `), new RegExp(`^HALL dweller=${id} state=done ask=${ask} .*gift=`)]);
  const clean = await hallRun(ctx, 'test_dweller', { args: ['--skills=12'], rooms: [...rooms, 'te_vault'], seconds: 240,
    lines: [...talked, /^HALL dweller=te_errand state=done .*gift=.*the_Test_Pair/, /^HALL dweller=te_fact state=asked /, /^HALL dweller=te_knight state=asked /, /^HALL CLEAR test_dweller .*vaults/] });
  if (!clean.ok) return clean;
  let spoke = '';
  const alone = await hallRun(ctx, 'test_dweller', { args: ['--skills=12', '--hall-side=0'], rooms, lines: [/^HALL CLEAR test_dweller /], seconds: 240, also: (all) => { spoke = lineOf(all, /^HALL dweller=/); } });
  if (!alone.ok) return alone;
  const notes = spoke ? [`a robot that takes nothing on the side talked to one: ${spoke}`] : [];
  // By hand, saving on: E until the asker at the start has asked, then the page is loaded again without arguments.
  const relay = await ctx.newRelay();
  const c = await ctx.client('hall-dweller-reload');
  await c.start(ctx.base, ['--hall=test_dweller'], [relay.url]);
  const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
  if (!(await until(/^HALL IN test_dweller /, 60))) notes.push('--hall=test_dweller did not enter the hall');
  else {
    await sleep(1500);
    for (let i = 0; i < 25 && !c.find(/^HALL dweller=te_fact state=asked /); i++) {
      await c.page.keyboard.press('e');
      await sleep(700);
    }
    if (!c.find(/^HALL dweller=te_fact state=asked /)) notes.push('E by hand did not talk to the asker (it is in reach from the start)');
    else {
      c.lines.length = 0;
      await c.page.goto(`${ctx.base}/index.html?relay=${encodeURIComponent(relay.url)}`);
      if (!(await until(/^HALL dweller=te_fact state=asked from=save/, 60))) notes.push('after a reload the asker had forgotten');
    }
  }
  notes.push(...errorNotes([c]));
  await c.close();
  return { ok: notes.length === 0, notes: [...clean.notes, ...alone.notes, ...notes, 'a reload keeps what was asked: ' + (notes.length ? 'NO' : 'yes')] };
});

// The halls for players, each from its door to its clear by the perfect robot at the hall's own level. Every hall of the data
// whose entrance is not a test one, and the first three by name, so that one not built yet says so. Long: full run only.
const HALLS_DATA = JSON.parse(fs.readFileSync(path.join(ROOT, 'game', 'data', 'dungeons.json'), 'utf8')).halls;
const PLAYER_HALLS = [...new Set(['still_water', 'lantern_vault', 'paper_keep', ...Object.keys(HALLS_DATA).filter((h) => !(HALLS_DATA[h].entrance || {}).test)])];
for (const id of PLAYER_HALLS) {
  scenario(`hall-${id}`, `the hall ${id}, every floor, played to its clear by the perfect robot at the hall's level`, async (ctx) => {
    const hall = HALLS_DATA[id];
    if (!hall) return { ok: true, skipped: true, notes: [`no hall ${id} in game/data/dungeons.json yet: nothing to play`] };
    let seen = [];
    const r = await hallRun(ctx, id, {
      args: ['--hall-level=own', '--seed=1'], seconds: 2400,
      lines: [new RegExp(`^HALL CLEAR ${id} `), ...hall.floors.map((f, n) => new RegExp(`^HALL SUM floor=${n + 1} `))],
      also: (lines) => { seen = lines; },
    });
    // Under-floors and side rooms need not be entered: a room missed is told, not failed.
    const missed = hall.floors.flatMap((f, n) => f.rooms.filter((q) => !lineOf(seen, new RegExp(`^HALL room=${q.id} .*floor=${n + 1} `))).map((q) => `${n + 1}:${q.id}`));
    if (missed.length) r.notes.push(`rooms not entered: ${missed.join(', ')}`);
    r.notes.push(...seen.filter((l) => /^HALL (SUM|RETRY)/.test(l)));
    // One hall, its last floor, as if cleared once before: it keeps the first law of its data's `return`.
    if (r.ok && id === 'still_water') {
      const law = hall.return[0];
      const again = await hallRun(ctx, id, { args: ['--hall-level=own', '--seed=1', '--hall-floor=3', '--hall-return=1'], seconds: 900,
        lines: [new RegExp(`^HALL CLEAR ${id} .*first=false .*law=${law}$`), new RegExp(`^HALL room=.* laws=\\S*${law}`)] });
      return { ok: again.ok, notes: [...r.notes, 'again, with its law of return:', ...again.notes] };
    }
    return r;
  }, true);
}

// The balance log (tools/dungeon_log.js, dungeon_log.gd): a table comes out of a robot's run, jitter and wrong tries reach it,
// and a person can copy a run: from the map of a hall, and from the words shown on the land after a clear.
scenario('hall-log', 'the balance log: tools/dungeon_log.js makes its tables of the test halls; a person copies the run log from the hall\'s map and after a clear, the last ten are kept, and the copied text goes through the same table', async (ctx) => {
  const notes = [];
  const bad = (t) => notes.push(`FAIL: ${t}`);
  const out = fs.mkdtempSync(path.join(require('os').tmpdir(), 'hall-log-'));
  const tool = (args) => new Promise((resolve) => require('child_process').execFile(process.execPath, [path.join(__dirname, 'dungeon_log.js'), ...args], { maxBuffer: 1 << 26 }, (e, text, err) => resolve({ code: e ? e.code || 1 : 0, text, err })));
  for (const [hall, model, wants] of [
    ['test_hall', 'perfect', [/\| perfect \| 1\/1 \|/, /^\| 1 gallery \| perfect \|.*\| beam \|/m, /^\| lever \| lever \| free \| perfect \| 1 \| 100% \|/m]],
    ['test_log', 'new', [/^\| 1 bench \| new \|/m, /^\| swing \| logfake_swing \| taught \| new \| 1 \| \d+% \|.*margin -?\d+/m, /^\| order \| logfake_order \|/m]]]) {
    const r = await tool(['--hall', hall, '--models', model, '--seeds', '1', '--out', out, '--copy', 'none', '--timeout', '300']);
    if (r.code !== 0) bad(`dungeon_log.js on ${hall} ended with ${r.code}: ${r.err.slice(-300)}`);
    for (const re of wants) if (!re.test(r.text)) bad(`${hall}: no table line like ${re}`);
    if (!fs.readdirSync(out).some((f) => f.endsWith(`-${hall}.json`))) bad(`${hall}: no raw file`);
    notes.push(...r.err.split('\n').filter((l) => /seed 1:/.test(l)));
  }
  // By hand: a save in front of the exit of test_log's last floor, with ten clears kept already.
  const relay = await ctx.newRelay();
  const c = await ctx.client('hall-copy', { width: 1280, height: 720, dpr: 1 });
  const row = (floor, room, more) => ({ floor, room, at: 0, t: 40, dmg: 12, falls: 1, tries: 2, flasks: 1, ...more });
  c.seed = JSON.stringify({ tutorial_done: true, version: 1, xpc: 1, halls: { here: 'test_log', done: {}, log: { test_log: Array.from({ length: 10 }, (_, i) => `HALL LOG test_log t=${100 + i} cleared=1 level=5 hp=130 build=1 day=2026-01-01\nfloor room t dmg falls tries flasks duels lost laws pieces\n1 bench 40 0 0 1 0 0 0 - -`) },
    runs: { test_log: { floor: 2, at: '', t: 95, facts: { 'piece:swing2': true, 'room:last': true }, gone: [], spared: [], pieces: {}, rows: [row(1, 'bench', { duels: 1, lost: 1, laws: 'beam,oath', pieces: { swing: { type: 'logfake_swing', fails: 2, ok: 1, t: 33 } } }), row(1, 'ring')] } } } });
  await c.start(ctx.base, [], [relay.url]);
  const until = async (re, s) => (await waitUntil([c], () => c.find(re), s)) === 'ok';
  const copied = () => c.page.evaluate(() => window.__hallLog || '');
  if (!(await until(/^HALL IN test_log floor=2 /, 90))) bad('the seeded save did not wake in the hall');
  else {
    // Past the title, open the map and press the words (dungeon_hud.gd _log_at).
    for (let i = 0; i < 12 && !(await copied()); i++) {
      await sleep(1500);
      if (i < 2) await c.page.mouse.click(640, 430);
      else {
        await c.page.keyboard.press('m');
        await sleep(1200);
        if (process.env.HALL_SHOTS) await c.page.screenshot({ path: path.join(process.env.HALL_SHOTS, 'hall-log-map.png') });
        await c.page.mouse.click(200, 650);
        await sleep(800);
        if (!(await copied())) await c.page.keyboard.press('Escape');
      }
    }
    const first = await copied();
    if (!/^HALL LOG test_log t=9\d+ cleared=0 /.test(first)) bad(`the map did not copy the run going on: "${first.slice(0, 80)}"`);
    if ((first.match(/^HALL LOG /gm) || []).length !== 11) bad(`the copy from the map holds ${(first.match(/^HALL LOG /gm) || []).length} runs, wanted this one and ten`);
    if (!/^1 +bench +40 +12 +1 +2 +1 +1 +1 +beam,oath +swing\/logfake_swing\/2\/1\/33$/m.test(first)) bad('the copied row is not the row of the save');
    // Out by the exit, which is in reach, and the words on the land.
    await c.page.evaluate(() => { window.__hallLog = ''; });
    await c.page.keyboard.press('m');
    for (let i = 0; i < 12 && !c.find(/^HALL CLEAR /); i++) { await sleep(900); if (i % 2) await c.page.keyboard.press('Escape'); await c.page.keyboard.press('e'); }
    if (!c.find(/^HALL CLEAR test_log /)) bad('E at the exit did not clear the hall');
    await sleep(6000);
    if (process.env.HALL_SHOTS) await c.page.screenshot({ path: path.join(process.env.HALL_SHOTS, 'hall-log-land.png') });
    for (let i = 0; i < 6 && !(await copied()); i++) { await c.page.mouse.click(640, 144); await sleep(900); }
    const text = await copied();
    // Writing is the page's own right after a press; reading it back is only this check's.
    await c.page.context().grantPermissions(['clipboard-read'], { origin: ctx.base });
    const board = await c.page.evaluate(() => navigator.clipboard.readText().catch((e) => String(e)));
    if (board.trim() !== text.trim()) bad(`the clipboard does not hold the log: "${board.slice(0, 80)}"`);
    if (!/^HALL LOG test_log t=\d+ cleared=1 /.test(text)) bad(`the words after the clear did not copy it: "${text.slice(0, 80)}"`);
    if ((text.match(/^HALL LOG /gm) || []).length !== 10) bad('more or fewer than ten clears are kept');
    const file = path.join(out, 'human.txt');
    fs.writeFileSync(file, text || first);
    const raw = fs.readdirSync(out).find((f) => f.endsWith('-test_log.json'));
    const both = await tool(['--paste', file, '--raw', path.join(out, raw || 'none')]);
    if (!/^\| human \| 10\/10 \|/m.test(both.text) || !/^\| new \| [01]\/1 \|/m.test(both.text)) bad(`the pasted log is not beside the robot's: ${both.err.slice(-200)}`);
  }
  notes.push(...errorNotes([c]));
  await c.close();
  fs.rmSync(out, { recursive: true, force: true });
  return { ok: !notes.some((n) => /^FAIL|script error/.test(n)), notes };
}, true);

// ---- 4f. behaviour pins for the Stage 4 refactors (game/scripts/pin_bot.gd, `--pin=`; pinned texts in tools/pins/)

// Each pin is a text the game writes about itself, in two parts. `look` must match the pinned file letter for letter (the
// content tables and every enemy the game can build; every figure's nodes, meshes, materials and poses; a scene's drawn
// surfaces by mesh and material). `cost` (separate material and mesh objects, nodes, draw calls) may fall and must not
// rise. A refactor that is meant to change nothing leaves `look` alone; one that shares materials or meshes lowers `cost`.
//   PIN_UPDATE=1 node tools/check.js pin     rewrite tools/pins/*.json from this build (after reading the differences:
//                                            a changed `look` is a changed game, and belongs in the lane report)
// On a mismatch the new text is left in the system temp folder (ashgrave-pins/NAME.json) to diff against the pinned one.
const PIN_DIR = path.join(ROOT, 'tools', 'pins');
// Share by which a cost may read higher without failing: the per-frame counts move a little with what is in view.
const PIN_COST_SLACK = { draw_calls: 0.05, objects_drawn: 0.05, primitives: 0.05 };

function pinCompose(look, cost) { return `{"cost": ${JSON.stringify(JSON.parse(cost))},\n"look": ${look}\n}\n`; }
function pinSplit(text) {
  const nl = text.indexOf('\n');
  return { cost: JSON.parse(text.slice('{"cost": '.length, nl - 1)), look: text.slice(nl + 1 + '"look": '.length, text.length - 3) };
}
// Up to `max` places where two parsed texts differ, as "path: old -> new".
function pinDiff(a, b, max = 8) {
  const out = [];
  const show = (v) => (v === undefined ? '(absent)' : JSON.stringify(v).slice(0, 90));
  const walk = (x, y, at) => {
    if (out.length >= max) return;
    if (x && y && typeof x === 'object' && typeof y === 'object' && Array.isArray(x) === Array.isArray(y)) {
      for (const k of [...new Set([...Object.keys(x), ...Object.keys(y)])]) walk(x[k], y[k], at ? `${at}.${k}` : k);
    } else if (JSON.stringify(x) !== JSON.stringify(y)) out.push(`${at}: ${show(x)} -> ${show(y)}`);
  };
  walk(a, b, '');
  return out;
}
function pinCheck(name, got, notes) {
  if (!got || typeof got.look !== 'string') { notes.push(`FAIL: ${name}: the game wrote no pin text`); return false; }
  const file = path.join(PIN_DIR, `${name}.json`);
  const text = pinCompose(got.look, got.cost);
  if (process.env.PIN_UPDATE) {
    fs.mkdirSync(PIN_DIR, { recursive: true });
    const same = fs.existsSync(file) && fs.readFileSync(file, 'utf8') === text;
    if (!same) fs.writeFileSync(file, text);
    notes.push(`${name}: ${same ? 'unchanged' : 'written to tools/pins/' + name + '.json'} (${text.length} bytes)`);
    return true;
  }
  if (!fs.existsSync(file)) { notes.push(`FAIL: ${name}: no pinned file tools/pins/${name}.json (PIN_UPDATE=1 writes it)`); return false; }
  const old = pinSplit(fs.readFileSync(file, 'utf8'));
  const cost = JSON.parse(got.cost);
  let ok = true;
  if (old.look !== got.look) {
    ok = false;
    const dir = path.join(require('os').tmpdir(), 'ashgrave-pins');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, `${name}.json`), text);
    let diffs = [];
    try { diffs = pinDiff(JSON.parse(old.look), JSON.parse(got.look)); } catch (e) { diffs = [`not JSON: ${e.message}`]; }
    if (!diffs.length) {
      // Same values to JSON: a whole number became a fraction or the other way (3 against 3.0), which the text keeps apart.
      const a = old.look.split('\n'), b = got.look.split('\n');
      const i = a.findIndex((l, k) => l !== b[k]);
      diffs = [`number type or layout only, first at line ${i + 1}: ${String(a[i]).trim().slice(0, 80)} -> ${String(b[i]).trim().slice(0, 80)}`];
    }
    notes.push(`FAIL: ${name}: look differs from tools/pins/${name}.json (new text: ${path.join(dir, name + '.json')})`, ...diffs.map((d) => `      ${d}`));
  } else notes.push(`ok  ${name}: look identical (${got.look.length} bytes)`);
  for (const [k, was] of Object.entries(old.cost)) {
    const now = cost[k];
    const lim = was * (1 + (PIN_COST_SLACK[k] || 0));
    if (!(now <= lim)) { ok = false; notes.push(`FAIL: ${name}: cost ${k} rose: ${was} -> ${now}`); }
    else if (now < was * (1 - (PIN_COST_SLACK[k] || 0))) notes.push(`note ${name}: cost ${k} fell: ${was} -> ${now} (PIN_UPDATE=1 keeps the gain)`);
    else notes.push(`ok  ${name}: cost ${k} ${now} (pinned ${was})`);
  }
  return ok;
}
// One page with the pin bot; returns what it wrote, by pin name.
async function pinRun(ctx, args, seconds, notes, look) {
  const relay = await ctx.newRelay();
  const c = await ctx.client('pin');
  c.quality = 'full';
  if (look) c.look = look;
  await c.start(ctx.base, args, [relay.url]);
  const r = await waitUntil([c], () => c.find(/^PIN finished/), seconds);
  notes.push(...errorNotes([c]));
  if (r !== 'ok') notes.push(`FAIL: no "PIN finished" within ${seconds}s (${r}) for ${args.join(' ')}`);
  const got = r === 'ok' ? await c.page.evaluate(() => window.__pin || {}).catch(() => ({})) : {};
  const clean = r === 'ok' && c.errors.length === 0;
  await c.close();
  return { got, clean };
}

scenario('pin-content', 'content tables (items, quests, skills, recipes, shop, land, tower, tuning) and every enemy the game builds match tools/pins/content.json', async (ctx) => {
  const notes = [];
  const { got, clean } = await pinRun(ctx, ['--pin=content'], 180, notes);
  const ok = pinCheck('content', got.content, notes);
  return { ok: ok && clean, notes };
});

// Since Build 22 the game's figures are rigs; PlaceholderVisual, which this pin describes, draws only the fallback look
// (?look=classic, kept for one release). The pin runs in that look, so figures.json is the file Build 21 had: it proves
// the fallback's figures are the ones players knew. The rigs are covered by `rig` (the contract) and by `pin-scenes`
// (every drawn surface of three views, villagers and the heir among them).
scenario('pin-figures', 'the fallback look\'s character builder (?look=classic): every figure\'s nodes, meshes, materials and poses match tools/pins/figures.json; material and mesh objects do not rise', async (ctx) => {
  const notes = [];
  const { got, clean } = await pinRun(ctx, ['--pin=figures'], 300, notes, 'classic');
  const ok = pinCheck('figures', got.figures, notes);
  return { ok: ok && clean, notes };
});

// The land's and the tower's HUD (world_hud.gd, lane N2): every screen drawn on a stand-in world, as a hash of its pixels,
// and what taps, keys and the thumb stick do on each, in the default look (hud.json) and in the fallback (hud-classic.json).
scenario('pin-hud', 'the land and tower HUD (world_hud.gd) on a stand-in world: every screen\'s pixels at two sizes, and what taps, keys and the stick do, match tools/pins/hud*.json in both looks', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const [name, look] of [['hud', null], ['hud-classic', 'classic']]) {
    const { got, clean } = await pinRun(ctx, ['--pin=hud'], 240, notes, look);
    ok = pinCheck(name, got.hud, notes) && clean && ok;
  }
  return { ok, notes };
});

const PIN_SCENES = ['g3-hearthvale', 'g3-greywood', 'tower-hall'];
scenario('pin-scenes', 'Hearthvale, Greywood and the tower hall at Full in the default look (the cel look since Build 26, rigs): drawn surfaces by mesh and material match tools/pins/scene-*.json; objects and draw calls do not rise', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const g of PIN_SCENES) {
    const { got, clean } = await pinRun(ctx, [`--golden=${g}`, '--pin=scene', '--figures=kaykit'], 240, notes)  // the modular figures stream in when they arrive: the pin holds the scene with the figures in the pack;
    ok = pinCheck(`scene-${g}`, got[`scene-${g}`], notes) && clean && ok;
  }
  return { ok, notes };
});

// ---- 5 and 6. two players

// Two clients, one browser each, on `relayCount` shared local relays. Passes
// when both print "PVP done" and every relay saw exactly one challenge, one
// accept, one dead and as many res as atk.
async function pvp(ctx, relayCount, extra = [], extraB = null) {
  if (process.env.COMBAT_TICK && !extra.length) extra = ['--combat=tick'];
  const relays = [];
  for (let i = 0; i < relayCount; i++) relays.push(await ctx.newRelay());
  const urls = relays.map((r) => r.url);
  const a = await ctx.client('A');
  const b = await ctx.client('B');
  a.stopRe = /^PVP done/;
  b.stopRe = /^PVP done/;
  await Promise.all([a.start(ctx.base, ['--autoplay=pvp_a', ...extra], urls), b.start(ctx.base, ['--autoplay=pvp_b', ...(extraB || extra)], urls)]);
  const r = await waitUntil([a, b], () => a.find(/^PVP done/) && b.find(/^PVP done/), 420);
  await sleep(1500);
  const notes = errorNotes([a, b]);
  let ok = r === 'ok';
  if (r === 'timeout') notes.push(`PVP done missing: A ${a.find(/^PVP done/) ? 'done' : 'not done'}, B ${b.find(/^PVP done/) ? 'done' : 'not done'}`);
  if (ok) {
    const wa = /won=(true|false)/.exec(a.find(/^PVP done/))[1];
    const wb = /won=(true|false)/.exec(b.find(/^PVP done/))[1];
    if (wa === wb) { ok = false; notes.push(`both players report won=${wa}`); }
  }
  relays.forEach((relay, i) => {
    const k = relay.counts;
    const n = (x) => k[x] || 0;
    const tag = relays.length > 1 ? `relay ${i + 1}: ` : '';
    notes.push(`${tag}saw ${JSON.stringify(k)}`);
    const wrong = [];
    if (n('atk') < 1) wrong.push('no atk');
    // Every attack is owed one result from the other player, with one exception. A player who dies
    // sends "dead" and the winner's duel ends the moment it arrives (duel_pvp.gd, "dead": the foe's
    // state goes DEAD, which drops a swing still in windup or waiting in the queue). So the dying
    // player's last attack, if it was sent after the winner's last result and before "dead", was
    // still in flight when the duel ended and is owed nothing: nobody sees it (the dying player has
    // already lost, the winner has already won). Only that one attack is forgiven; every other
    // attack must have its result, and the winner's attacks always do.
    const sent = relay.log.filter((l) => l.k === 'atk' || l.k === 'res' || l.k === 'dead');
    const dead = sent.find((l) => l.k === 'dead');
    const per = (k, from) => sent.filter((l) => l.k === k && (from === undefined ? true : l.from === from)).length;
    let inFlight = 0;
    if (dead) {
      const lastRes = sent.filter((l) => l.k === 'res' && l.from !== dead.from).pop();
      const lastAtk = sent.filter((l) => l.k === 'atk' && l.from === dead.from).pop();
      if (lastAtk && lastAtk.t <= dead.t && (!lastRes || lastRes.t < lastAtk.t)) inFlight = 1;
    }
    if (n('res') + inFlight !== n('atk')) {
      wrong.push(`res ${n('res')} != atk ${n('atk')}`);
      // Name the missing message: the end of the relay's traffic, oldest first.
      notes.push(`${tag}last messages: ${sent.slice(-12).map((l) => `${l.t.toFixed(2)}s ${l.k}${l.o ? ':' + l.o : ''} ${l.from.slice(-3)} ${l.mid}`).join(' | ')}`);
    } else if (inFlight) {
      notes.push(`${tag}last attack of the player who died was in flight when the duel ended: no result owed`);
    }
    if (dead) {
      const ids = [...new Set(sent.filter((l) => l.k !== 'dead').map((l) => l.from))];
      for (const id of ids) {
        const other = ids.find((x) => x !== id);
        const owedBack = per('atk', id) - (id === dead.from ? inFlight : 0);
        if (other && per('res', other) !== owedBack) wrong.push(`${other.slice(-3)} answered ${per('res', other)} of the ${owedBack} attacks owed by ${id.slice(-3)}`);
      }
    }
    for (const x of ['challenge', 'accept', 'dead']) if (n(x) !== 1) wrong.push(`${x} x${n(x)}, wanted 1`);
    if (wrong.length) { ok = false; notes.push(`${tag}${wrong.join('; ')}`); }
  });
  return { ok, notes, lines: [...a.lines, ...b.lines] };
}

// ---- 3b. Act 1 quest bot (docs/story/ACT1.md) and old-save compatibility

// Plays Act 1 from a fresh save through the real talk, kill, find and win hooks (game/scripts/overworld_bot.gd,
// world_bot.gd). Two runs, so that every choice is taken once: --pick=0 then --pick=1.
scenario('act1', 'quest bot plays Act 1 start to finish: every quest started and completed in order, text fits its boxes', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1]) {
    const res = await solo(ctx, {
      args: ['--autoplay=gather', '--questbot=act1', `--pick=${pick}`], finish: /^ACT1 (DONE|FAILED)/, seconds: 1500,
      verify: (lines) => {
        const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
        if (bad.length) return bad.slice(0, 3).join(' | ');
        if (!lines.some((l) => /^ACT1 DONE quests=12\/12 /.test(l))) return 'did not finish 12 of 12 Act 1 quests';
        const started = lines.filter((l) => /^QUEST start /.test(l)).length;
        const done = lines.filter((l) => /^QUEST done /.test(l)).length;
        if (started !== 12 || done !== 12) return `quest log: ${started} started, ${done} done`;
        const order = lines.filter((l) => /^QUEST done /.test(l)).map((l) => l.split(' ')[2]);
        if (order.indexOf('a1_hand') < order.indexOf('oath') || order.indexOf('a1_hand') < order.indexOf('a1_thirty_first')) return 'a1_hand completed before its requirements';
        if (order.indexOf('a1_stair') < order.indexOf('a1_hand')) return 'a1_stair completed before a1_hand';
        if (order.indexOf('a1_bone') < order.indexOf('forge')) return 'a1_bone completed before forge';
        return null;
      },
    });
    ok = ok && res.ok;
    notes.push(`pick ${pick}: ${res.ok ? 'ok' : 'FAILED'}`);
    notes.push(...res.notes);
    if (!res.ok) break;
  }
  return { ok, notes };
}, true);

// Toffley's five quests on the Act 2 test save (game/scripts/toffq_bot.gd): walked, talked and fought for real, the
// bring materials granted. Twice: the desktop tier with the first choices, the phone tier (?quality=safe, the east
// land in boxes) with the second.
scenario('toff-quests', 'quest bot plays Toffley\'s five quests on a mid-game save, on both tiers: real walks and duels, rewards paid, Rombald stands on open ground only while wanted', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const [pick, quality, crag] of [[0, 'full', 'models'], [1, 'safe', 'boxes']]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(quality);
    c.quality = quality;
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=toff', '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 600);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=5\/5 fails=0$/) && !!c.find(new RegExp(`^TOFFQ rombald .* crag=${crag}$`));
    ok = ok && good;
    notes.push(`${quality}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|rombald|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// The same bot on the Strid Woods' four, Saltcote's, Brimstone Rocks' and Malhollow's (toffq_bot.gd `SETS`), with their gate quests marked done.
// `road` is the walked-out strand through the east, eight long walks, so it gets longer.
for (const [set, what, count = 4, seconds = 600] of [['strid', 'the Strid Woods\' four side quests, the White Doe fought'], ['salt', 'Saltcote\'s four side quests'], ['city', 'the nine city lines of Toffley and Saltcote', 9, 1500], ['brim', 'Brimstone Rocks\' four side quests, the Dancing Bear fought'], ['cove', 'Malhollow\'s four side quests, the Peregrine fought'], ['edge', 'three of Howarth Edge\'s side quests (the lanterns and the ghost are the `edge` check\'s)', 3], ['nab', 'three of the Three Nabs\' side quests (the races are the `nab` check\'s)', 3], ['odd', 'the three one-off weapons\' quests (the rolling pin, the leek, the stick of rock)', 3], ['road', 'the walked-out, the eight story quests through the east, Shep\'s climb skipped', 8, 1800], ['neil', 'Neil the Seal\'s story, four quests: he is marked, listened to, woken and fought, and his rope settled', 4, 420], ['elf', 'the elflamps\' two quests: two roads and Nora\'s lamp lit', 2, 900], ['union', 'the second half of Neil the Seal\'s story, three quests: the notice, his union, and the Night Foreman fought with Neil\'s help', 3, 420], ['harry', 'Harry the tradesman\'s errand for a left-handed screwdriver, out to Saltcote and back to his cart', 1, 600]]) {
  scenario(`${set}-quests`, `quest bot plays ${what} on a mid-game save: real walks and turn-ins, rewards paid, both choices`, async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of set === 'harry' ? [0] : [0, 1]) {  // his has nothing to choose
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`, ...(['neil', 'union'].includes(set) ? ['--neil=40,60'] : [])], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`));
      ok = ok && good;
      notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^(TOFFQ (start|quest|duel|neil|walked|DONE)|NEILHELP|NEIL foreman)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);
}

// The seven homecomings of the two cities (quests_city.json), each older east line marked done, with both choices;
// then the Charter's third choice alone, on a save with the eight other city lines done.
scenario('home-quests', 'quest bot walks the two cities\' seven homecomings on a mid-game save, both choices, and takes the Charter\'s third', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const [set, pick, count, seconds] of [['home', 0, 7, 1500], ['home', 1, 7, 1500], ['charter', 2, 1, 600]]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`)) &&
      (set !== 'charter' || !!c.find(/^TOFFQ choice city_charter torn$/));
    ok = ok && good;
    notes.push(`${set}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|climb|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// Round three of the cities (quests_city.json): Hawton's Tup Mart and Howarth's Inkpen Yard, both choices; then the pirate
// edition's third choice alone, on a save with the two quests it waits on done.
scenario('towns-quests', 'quest bot walks the six quests of Hawton\'s Tup Mart and Howarth\'s Inkpen Yard on a mid-game save, both choices, and takes the edition\'s third', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const [set, pick, count, seconds] of [['towns', 0, 6, 1500], ['towns', 1, 6, 1500], ['sign', 2, 1, 600]]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`)) &&
      (set !== 'sign' || !!c.find(/^TOFFQ choice city_how_edition sign$/));
    ok = ok && good;
    notes.push(`${set}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// Round six of the cities (quests_city.json): the Feud, round all four towns, once for each of the Treaty's three choices
// (the first quest's two go with picks 0 and 1).
scenario('feud-quests', 'quest bot walks the Feud\'s three quests between Toffley, Saltcote, Hawton and Howarth on a mid-game save, all three choices', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=feud', '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 1500);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/) &&
      !!c.find(new RegExp(`^TOFFQ choice city_feud_peace ${['treaty', 'insult', 'both'][pick]}$`));
    ok = ok && good;
    notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 1500s)' : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// Round five of the cities (quests_city.json): Saltcote's Dye Wharf, both choices.
scenario('wharf-quests', 'quest bot walks the three quests of Saltcote\'s Dye Wharf on a mid-game save, both choices', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=wharf', '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 600);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/) &&
      !!c.find(new RegExp(`^TOFFQ choice city_wharf_stripes ${pick ? 'charge' : 'move'}$`));
    ok = ok && good;
    notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// Round five of the cities (quests_city.json): Toffley's Lido Bank, both choices.
scenario('lido-quests', 'quest bot walks the three quests of Toffley\'s Lido Bank on a mid-game save, both choices', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=lido', '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 600);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/);
    ok = ok && good;
    notes.push(`lido, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// The three fights of the two cities (quests_city.json): the Bath-chair Bandits, the Knocker-Up and the Mayor of Both, fought for
// real, each standing at its place only while its quest asks; with both choices, and with the Charter given each of its three ways.
scenario('city-fights', 'quest bot plays the two cities\' three fights on a mid-game save: real walks and duels, rewards paid, each foe at its place only while wanted, the Charter given each of its three ways', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1, 2]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client('full');
    c.quality = pick === 1 ? 'safe' : 'full';
    c.stopRe = /^TOFFQ DONE /;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=fights', '--start=act2', `--pick=${pick}`], [relay.url]);
    const r = await waitUntil([c], () => c.find(c.stopRe), 600);
    const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
    const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/);
    ok = ok && good;
    notes.push(`pick ${pick}, ${c.quality}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
    notes.push(...errorNotes([c]), ...bad.slice(0, 6));
    notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|mayor_both|chair_bandit|knocker_up|walked|DONE)/.test(l)));
    await c.close();
    if (!good) break;
  }
  return { ok, notes };
}, true);

// Act 2, part one, from Act 1 finished (game/scripts/overworld_bot.gd, `--questbot=act2`). The main line and the
// nine side quests are played through the real talk, kill, reach and bring hooks; the tower's relics and Wardens are
// set by hand. Text fit is audited, quest starts and finishes are logged in order, and each choice must show its
// consequence where the story reads it. Three runs take every choice: a2 --pick=0 (kind road: tell, read, post,
// burn), a2 --pick=1 (give, hold, bury, silent) and a2keep --pick=2 (keep, keep, the other Act 1 flags, bloodline 2).
function act2Verify(want) {
  return (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    if (bad.length) return bad.slice(0, 3).join(' | ');
    const fin = lines.find((l) => /^ACT2 (DONE|FAILED) /.test(l));
    if (!fin || !fin.startsWith(`ACT2 DONE quests=${want}/15 `)) return `finished with: ${fin}`;
    const started = lines.filter((l) => /^QUEST start (a2_|side_)/.test(l)).map((l) => l.split(' ')[2]);
    const done = lines.filter((l) => /^QUEST done (a2_|side_)/.test(l)).map((l) => l.split(' ')[2]);
    if (started.length !== want || done.length !== want) return `quest log: ${started.length} started, ${done.length} done`;
    const order = (a, b) => done.indexOf(a) < done.indexOf(b);
    if (!order('a2_ending', 'a2_rune')) return 'a2_rune finished before a2_ending';
    if (!order('side_thralls', 'side_marigold')) return 'side_marigold finished before side_thralls';
    if (!order('a2_rune', 'side_lie')) return 'side_lie finished before a2_rune';
    // The new cast (quests_cast.json, docs/story/CAST.md): all six, after Act 2's.
    const cast = lines.filter((l) => /^QUEST done cast_/.test(l)).map((l) => l.split(' ')[2]);
    if (cast.length !== 6) return `cast quests done: ${cast.join(', ') || 'none'} (want 6)`;
    return null;
  };
}
scenario('act2', 'quest bot plays Act 2, part one, from Act 1 finished: 15 quests in order (the Drowned Bell with the Abbess fought), choices show their consequence; the six of the new cast before the letter', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const pick of [0, 1]) {
    const res = await solo(ctx, {
      args: ['--autoplay=gather', '--questbot=act2', '--seed=a2', `--pick=${pick}`], finish: /^ACT2 (DONE|FAILED)/, seconds: 1500,
      verify: act2Verify(15),
    });
    ok = ok && res.ok;
    notes.push(`pick ${pick}: ${res.ok ? 'ok' : 'FAILED'}`);
    notes.push(...res.notes);
    if (!res.ok) break;
  }
  return { ok, notes };
}, true);

// Act 1 ended the other way (Warden's words kept, bribe taken, oath ended, a second heir): the Trader never opens,
// and every line that reads those flags must pick its other branch.
scenario('act2-keep', 'Act 2, part one after the other Act 1 ending (keep, bribe, end, bloodline 2): 14 quests, keep branches', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--questbot=act2', '--seed=a2keep', '--pick=2'], finish: /^ACT2 (DONE|FAILED)/, seconds: 1500,
  verify: act2Verify(14),
}), true);

// Act 3 (docs/story/ACT3.md): from a seeded save with Act 2 done (the pick's choices set as flags), the quest bot plays
// the eight quests in order through the real talk, reach and kill hooks, the quest foes fought for real (boss_bot.gd's
// way: stood at their place, the duel started from the entity, the foe cut to a third); the last duel's ending is
// written as the duel writes it. Pick 0: gaz and Jamsheed spared, Maren's hand, the flood. Pick 1: both killed, the
// heir's hand, the throne. Pick 2 (Act 1's other ending, a2_letter=keep): Maren's hand is not offered, no hand, spared.
function act3Verify(want) {
  return (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    if (bad.length) return bad.slice(0, 3).join(' | ');
    const fin = lines.find((l) => /^ACT3 (DONE|FAILED) /.test(l));
    if (!fin || !fin.startsWith('ACT3 DONE quests=8/8 ')) return `finished with: ${fin}`;
    const done = lines.filter((l) => /^QUEST done a3_/.test(l)).map((l) => l.split(' ')[2]);
    const order = ['a3_taken', 'a3_raid', 'a3_glass', 'a3_rite', 'a3_ledger', 'a3_sluice', 'a3_court', 'a3_after'];
    for (const [a, b] of [[0, 1], [1, 2], [2, 3], [3, 4], [3, 5], [4, 6], [5, 6], [6, 7]]) {
      if (done.indexOf(order[a]) < 0 || done.indexOf(order[a]) > done.indexOf(order[b])) return `${order[b]} finished before ${order[a]}`;
    }
    if (done.length !== 8) return `quests done: ${done.join(', ')}`;
    const fights = lines.filter((l) => /^QFOE after /.test(l) && /won=true/.test(l)).map((l) => l.split(' ')[2]);
    if (fights.join(',') !== 'raider,raider,raider,gaz,precentor,king,jamsheed_last') return `quest foes fought: ${fights.join(',')}`;
    const flags = lineOf(lines, /^ACT3 FLAGS /) || '';
    for (const [k, v] of Object.entries(want)) {
      if (!flags.includes(`"${k}":${v}`)) return `flags ${k} wanted ${v}: ${flags}`;
    }
    return null;
  };
}
scenario('act3', 'quest bot plays Act 3 (a3_taken to a3_after) through the real hooks, quest foes fought, spare/kill, the sluice choice, Kayleigh hidden and back, the three lore entries', async (ctx) => {
  const notes = [];
  let ok = true;
  const runs = [
    ['a2', 0, { gaz: '"spare"', jam: '"spare"', a3_sluice: '"maren"', ending: '"flood"', flooded: '"maren"' }],
    ['a2', 1, { gaz: '"kill"', jam: '"kill"', a3_sluice: '"self"', ending: '"throne"' }],
    ['a2keep', 2, { gaz: '"spare"', jam: '"kill"', a3_sluice: '"none"', ending: '"spare"' }],
  ];
  for (const [seed, pick, want] of runs) {
    const res = await solo(ctx, {
      args: ['--autoplay=gather', '--questbot=act3', `--seed=${seed}`, `--pick=${pick}`], finish: /^ACT3 (DONE|FAILED)/, seconds: 900,
      verify: act3Verify(want),
    });
    ok = ok && res.ok;
    notes.push(`pick ${pick} (${seed}): ${res.ok ? 'ok' : 'FAILED'}`);
    notes.push(...res.notes);
    if (!res.ok) break;
  }
  return { ok, notes };
}, true);

// Act 3's engine (docs/story/ACT3_PLAN.md section 4, E). The last duel taken to each of its endings by the duel's
// test arguments (duel.gd: --ending=, --relics=, --flag=): what Run.data.flags.ending says, whether a new heir takes
// up the sword (throne; flood with the heir's own hand on the sluice), who holds the throne next, and that the
// sluice is offered only with a hand promised to it. Then a foe met with spare_flag, spared and killed, and the
// quest engine's own additions (quest3_bot.gd: conditional choices, cinders, owned item rewards, npc_show).
scenario('endings', 'the Regent duel to each of the four endings (flags.ending, new bloodline on throne and on flood by the heir\'s own hand), spare_flag, and the Act 3 quest engine self-check', async (ctx) => {
  const last = ['--autoplay=x', '--kind=guardian', '--floor=5'];
  const ending = (re) => (lines) => {
    const l = lineOf(lines, /^ENDING /);
    return l && re.test(l) ? null : `expected ${re}, got: ${l}`;
  };
  const line = (start, re) => (lines) => {
    const l = lineOf(lines, start);
    return l && re.test(l) ? null : `expected ${re}, got: ${l}`;
  };
  const runs = [
    ['finish', [...last, '--ending=finish'], ending(/^ENDING finish bloodline=1 loop=1 in_tower=true flags=\{"ending":"finish"\} next=The Hollow Regent$/)],
    ['spare', [...last, '--relics=5', '--ending=spare'], ending(/^ENDING spare bloodline=1 loop=1 in_tower=true flags=\{"ending":"spare"\} /)],
    ['spare without the relics is a finish', [...last, '--ending=spare'], ending(/^ENDING finish bloodline=1 /)],
    ['throne', [...last, '--ending=throne'], ending(/^ENDING throne bloodline=2 loop=1 in_tower=false flags=.*"throne":true.* next=The Usurper King$/)],
    ['the Usurper finished', [...last, '--flag=throne:1', '--ending=finish'], ending(/^ENDING finish bloodline=1 .* next=The Usurper King$/)],
    ['flood, the heir\'s hand', [...last, '--flag=a3_sluice:self', '--ending=flood'], ending(/^ENDING flood bloodline=2 loop=1 in_tower=false flags=.*"flooded":"self"/)],
    ['flood, Maren\'s hand', [...last, '--flag=a3_sluice:maren', '--ending=flood'], ending(/^ENDING flood bloodline=1 loop=1 in_tower=true flags=.*"flooded":"maren"/)],
    ['no flood without a hand on the sluice', [...last, '--flag=a3_sluice:none', '--ending=flood'], ending(/^ENDING finish bloodline=1 /)],
    ['no second flood', [...last, '--flag=a3_sluice:maren,flooded:maren', '--ending=flood'], ending(/^ENDING finish bloodline=1 /)],
    ['spare_flag, spared', ['--autoplay=x', '--wild=thrall', '--spare-flag=gaz', '--ending=spare', '--a3check'], (lines) =>
      line(/^SPAREFLAG /, /^SPAREFLAG gaz=spare kills=1$/)(lines) || line(/^A3CHECK /, /^A3CHECK ok /)(lines)],
    ['spare_flag, killed', ['--autoplay=x', '--wild=thrall', '--spare-flag=gaz', '--ending=finish'], line(/^SPAREFLAG /, /^SPAREFLAG gaz=kill kills=1$/)],
  ];
  const notes = [];
  let ok = true;
  for (const [name, args, verify] of runs) {
    const res = await solo(ctx, { args, finish: /^RESULT /, seconds: 120, verify: (lines) => verify(lines) || expectResult(/^RESULT win /)(lines) });
    ok = ok && res.ok;
    notes.push(`${name}: ${res.ok ? 'ok' : 'FAILED'}`);
    if (!res.ok) notes.push(...res.notes);
  }
  return { ok, notes };
}, true);

// The same act with the page reloaded three times on the way (after a talk step, in the middle of a kill count,
// after the tablet is found in the tower), the game continuing from what it saved. With WRITE_FIXTURES=1 the saves
// it printed before each reload are kept as tools/fixtures/played-*.json.
scenario('act1-reload', 'Act 1 with saving on and three page reloads mid-act, continuing from the save', async (ctx) => {
  const res = await solo(ctx, {
    args: ['--autoplay=gather', '--questbot=act1', '--reload'], finish: /^ACT1 (DONE|FAILED)/, seconds: 2400,
    verify: (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      const fin = lines.find((l) => /^ACT1 DONE quests=12\/12 /.test(l));
      if (!fin) return 'did not finish 12 of 12 Act 1 quests';
      const m = fin.match(/reloads=(\d+)/);
      if (!m || Number(m[1]) < 3) return `only ${m && m[1]} reloads`;
      const dumps = lines.filter((l) => /^SAVEDUMP /.test(l));
      if (dumps.length < 3) return `only ${dumps.length} saves dumped`;
      if (process.env.WRITE_FIXTURES) {
        for (const d of dumps) { const [, name, json] = d.match(/^SAVEDUMP (\w+) (.*)$/); fs.writeFileSync(path.join(ROOT, 'tools', 'fixtures', `played-${name}.json`), json); }
      }
      return null;
    },
  });
  return res;
}, true);

// Dying in the tower with a1_stair open (a weak hero: a new heir starts, nothing is paid, the quest can still be
// finished and pays once), and the veteran who already holds the tablet and beat the Warden before a1_stair.
scenario('act1-die', 'a1_stair open, the hero dies in the tower: new heir, quest kept, paid once when finished', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--questbot=act1', '--seed=die'], finish: /^ACT1 (DONE|FAILED)/, seconds: 1500,
  verify: (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    if (bad.length) return bad.slice(0, 3).join(' | ');
    if (!lines.some((l) => /^CHECK ok died in the tower/.test(l))) return 'the hero did not die in the tower';
    return lines.some((l) => /^ACT1 DONE quests=12\/12 .*bloodline=2/.test(l)) ? null : 'did not finish as the second heir';
  },
}), true);

scenario('act1-vet', 'relic held and Warden beaten before a1_stair is offered: steps pass at once, one line of dialogue', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--questbot=act1', '--seed=vet'], finish: /^ACT1 (DONE|FAILED)/, seconds: 300,
  verify: (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    if (bad.length) return bad.slice(0, 3).join(' | ');
    return lines.some((l) => /^CHECK ok veteran: the box shows only/.test(l)) ? null : 'veteran checks did not run';
  },
}));

// A wild duel starts beside a quest NPC; taps on the duel's dodge buttons and the world act button must not talk.
scenario('duel-touch', 'taps during a duel next to a quest NPC change no quest state and open no dialogue', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--questbot=touch'], finish: /^TOUCH (DONE|FAILED)/, seconds: 240,
  verify: (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    return bad.length ? bad.slice(0, 3).join(' | ') : (lines.some((l) => /^TOUCH DONE/.test(l)) ? null : 'touch test failed');
  },
}));

// Drop tables and ground loot (game/scripts/loot.gd, overworld_loot.gd; docs/CONTENT_DATA.md "Loot"): seeded rolls repeat,
// the brief's chances hold, boss and Jamsheed tables; then real land fights whose drops lie on the ground in their
// table's rarity, are picked up by walking onto them, and survive a save and a load.
scenario('loot', 'kills drop from their tables onto the ground in the right rarity; walking over picks them up into the bag and the save', (ctx) => solo(ctx, {
  args: ['--autoplay=gather', '--questbot=loot', '--loot-seed=7'], finish: /^LOOTBOT (DONE|FAILED)/, seconds: 600,
  verify: (lines) => {
    const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
    if (bad.length) return bad.slice(0, 3).join(' | ');
    return lines.some((l) => /^LOOTBOT DONE/.test(l)) ? null : 'the loot bot did not finish';
  },
}));

// Loads saves from other builds (hand-made then exported from Build 13: tools/fixtures/old-*.json; and played ones
// from the act1-reload run: played-*.json) and checks that each quest is at the same step with the same text, that
// the open old quests can be finished by walking, talking and fighting as a player does (with gold and items paid),
// and that an unknown quest id in the save is ignored and kept.
scenario('quest-save', 'saves from earlier builds keep their quest progress step for step and play on', async (ctx) => {
  const dir = path.join(ROOT, 'tools', 'fixtures');
  const texts = JSON.parse(fs.readFileSync(path.join(dir, 'old_step_texts.json'), 'utf8'));
  const OLD = ['forge', 'line', 'poach', 'mire', 'oath'];
  const notes = [];
  let ok = true;
  for (const f of fs.readdirSync(dir).filter((n) => /^(old|played)-.*\.json$/.test(n)).sort()) {
    const raw = fs.readFileSync(path.join(dir, f), 'utf8');
    const save = JSON.parse(raw);
    const wantQ = save.quests || {};
    const relay = await ctx.newRelay();
    const c = await ctx.client('save');
    // The fixture's own stamp is old; a recent one makes the game treat the save as a session in progress.
    c.seed = JSON.stringify({ ...save, stamp: Date.now() });
    c.stopRe = /^QSAVE END/;
    await c.start(ctx.base, ['--autoplay=gather', '--questbot=save'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^QSAVE END/), 400);
    const problems = [...errorNotes([c])];
    if (r !== 'ok') problems.push(`no QSAVE END (${r})`);
    else {
      for (const id of c.lines.filter((l) => /^QSAVE state /.test(l)).map((l) => l.split(' ')[2])) {
        const want = wantQ[id];
        const got = c.lines.find((l) => l.startsWith(`QSAVE state ${id} `));
        if (!want) { if (OLD.includes(id) && !/ none$/.test(got)) problems.push(`${id}: expected no entry, got ${got}`); continue; }
        const m = got.match(/step=(\d+) count=(\d+) done=(\w+) text=(.*)$/);
        if (!m) { problems.push(`${id}: no state line: ${got}`); continue; }
        if (Number(m[1]) !== want.step || Number(m[2]) !== want.count || (m[3] === 'true') !== want.done) problems.push(`${id}: saved step ${want.step}/${want.count}/${want.done}, loaded ${m[1]}/${m[2]}/${m[3]}`);
        if (OLD.includes(id)) {
          const wantText = want.done ? 'Complete' : texts[id][want.step];
          if (m[4] !== wantText) problems.push(`${id}: step text changed: ${m[4].slice(0, 50)}`);
        }
        if ((OLD.includes(id) || /^(a2_|side_)/.test(id)) && !want.done && !save.in_tower) {
          if (!c.lines.some((l) => l.startsWith(`QSAVE finished ${id} done=true paid=true item=true`))) problems.push(`${id}: could not be finished from step ${want.step} (${c.lines.find((l) => l.startsWith(`QSAVE finished ${id} `))})`);
        }
      }
      const gl = c.lines.find((l) => l.startsWith('QSAVE gold='));
      if (!gl || !gl.startsWith(`QSAVE gold=${save.gold} `)) problems.push(`gold changed on load: ${gl}`);
      if (save.in_tower !== undefined && !gl.includes(`in_tower=${!!save.in_tower}`)) problems.push(`in_tower changed on load: ${gl}`);
      if (save.loop !== undefined && !gl.includes(`loop=${save.loop} `)) problems.push(`loop changed on load: ${gl}`);
      if (save.bloodline !== undefined && !gl.includes(`bloodline=${save.bloodline} `)) problems.push(`bloodline changed on load: ${gl}`);
      const after = JSON.parse(await c.page.evaluate(() => localStorage.getItem('ashgrave_save_v1')));
      for (const id of Object.keys(wantQ)) {
        if (OLD.includes(id) || /^(a\d_|side_)/.test(id)) continue;
        if (JSON.stringify(after.quests[id]) !== JSON.stringify(wantQ[id])) problems.push(`unknown quest ${id} was not kept: ${JSON.stringify(after.quests[id])}`);
      }
      if (!Array.isArray(after.lore)) problems.push('lore key missing after save');
    }
    await c.close();
    notes.push(`${f}: ${problems.length ? 'FAILED' : 'ok'}`);
    for (const p of problems) { notes.push(`  ${p}`); ok = false; }
  }
  return { ok, notes };
}, true);

// ---- test starts (docs/TEST_START.md): --start=act2|act3 plays on a save of its own, made at that point of the story.
scenario('test-start', 'a test start (--start=act2, then act3) makes its own mid-game save, resumes it on a reload with all that the places of the land keep in it (race times, lamps, posts, oddities...), and leaves the player\'s own save byte for byte as it was', async (ctx) => {
  const notes = [];
  const own = fs.readFileSync(path.join(ROOT, 'tools', 'fixtures', fs.readdirSync(path.join(ROOT, 'tools', 'fixtures')).filter((n) => /^(old|played)-.*\.json$/.test(n)).sort()[0]), 'utf8');
  const relay = await ctx.newRelay();
  const c = await ctx.client('test');
  c.seed = own;
  await c.start(ctx.base, ['--start=act2'], [relay.url]);
  const read = () => c.page.evaluate(() => [localStorage.getItem('ashgrave_save_v1'), localStorage.getItem('ashgrave_test_save_v1')]);
  const count = (re) => c.lines.filter((l) => re.test(l)).length;
  const play = async () => {
    await sleep(14000);
    for (let i = 0; i < 2; i++) { await c.page.mouse.click(VW / 2, VH * 0.6); await sleep(3000); }
    await sleep(7000);  // past the land's periodic save
  };
  const stage = async (label, start, how, level, questDone, questOpen) => {
    await play();
    const [mine, test] = await read();
    if (mine !== own) notes.push(`${label}: the player's own save changed`);
    if (!c.find(new RegExp(`^TEST START ${start}:0 ${how} \\(combat ${level}\\)`))) notes.push(`${label}: no "TEST START ${start}:0 ${how} (combat ${level})" line (saw ${c.lines.filter((l) => /^TEST START/.test(l)).join(' / ')})`);
    let t = null;
    try { t = JSON.parse(test); } catch (e) { /* reported below */ }
    if (!t) { notes.push(`${label}: no test save was written`); return; }
    if (t.settings.test_start !== `${start}:0`) notes.push(`${label}: the test save is marked ${t.settings.test_start}`);
    if (!(t.quests[questDone] && t.quests[questDone].done)) notes.push(`${label}: ${questDone} is not done in the test save`);
    if (questOpen && !(t.quests[questOpen] && !t.quests[questOpen].done)) notes.push(`${label}: ${questOpen} has not started in the test save`);
  };
  await stage('act2', 'act2', 'made', 25, 'a1_stair', null);
  // What the places of the land keep of their own is in no table of run.gd's: every such key must come back from a reload
  // and be saved again (28 Dec 2026: eight of them were dropped on every load).
  const kept = { way: { done: ['sauna'], kettle: 2 }, survey: { teeth: 1 }, nab_race: { best: 61.5, beat: ['dot'] }, edge_lamps: [0, 3], feats: ['brenda'],
    elflamps: { tower: [0, 1], told: 1 }, butts: { best: 74, paid: 1 }, war_name: { n: 16, home: 2 } };
  const old = (await read())[1];
  await c.page.addInitScript(([k, was]) => { if (!sessionStorage.kept) { sessionStorage.kept = 1; localStorage.setItem('ashgrave_test_save_v1', JSON.stringify({ ...JSON.parse(was), ...k })); } }, [kept, old]);
  await c.page.reload();
  await stage('act2 again', 'act2', 'resumed', 25, 'a1_stair', null);
  const again = JSON.parse((await read())[1]);
  if (again.stamp === JSON.parse(old).stamp) notes.push('act2 again: nothing was saved after the reload');
  const same = (a, b) => (a && b && typeof a === 'object' ? Object.keys(a).every((k) => same(a[k], b[k])) : a === b);
  for (const k of Object.keys(kept)) if (!same(kept[k], again[k])) notes.push(`act2 again: the save's ${k} is lost by a reload: ${JSON.stringify(again[k])}`);
  if (count(/^TEST START act2:0 made/) !== 1) notes.push('act2 again: the test save was made a second time');
  await c.page.goto(c.page.url().replace('--start%3Dact2', '--start%3Dact3'));
  await stage('act3', 'act3', 'made', 35, 'a2_letter', 'a3_taken');
  notes.push(...errorNotes([c]));
  await c.close();
  return { ok: notes.length === 0, notes };
}, true);

scenario('pvp', 'two players duel through one relay', (ctx) => pvp(ctx, 1), true);
// Tick combat between two players (docs/TICK_COMBAT.md, "Player against player"): the ordinary two-player checks, and
// every attack carries the tick it lands on, the defender shows at least 3 ticks of it and decides it at that tick.
scenario('pvp-tick', 'two players duel under tick combat: attacks carry their landing tick and the defender decides them on it', async (ctx) => {
  const res = await pvp(ctx, 1, ['--combat=tick']);
  if (!res.ok) return res;
  const notes = res.notes;
  const lines = res.lines.filter((l) => /^PVPTICK /.test(l));
  const num = (l, k) => Number((new RegExp(`\\b${k}=(-?\\d+)`).exec(l) || [])[1]);
  const defs = lines.filter((l) => /^PVPTICK def /.test(l));
  const atks = lines.filter((l) => /^PVPTICK atk /.test(l));
  const outs = lines.filter((l) => /^PVPTICK res (hit|blocked|dodged) /.test(l));
  const late = outs.map((l) => num(l, 'at') - num(l, 'lands')).sort((x, y) => x - y);
  notes.push(`${atks.length} attacks sent with a landing tick, ${defs.length} defended on it; shown ticks ${defs.map((l) => num(l, 'left')).join(',')}; decided (ticks after the landing tick) ${late.join(',')}`);
  const wrong = [];
  if (!atks.length || !defs.length) wrong.push('no attack carried a tick');
  const sent = new Set(atks.map((l) => num(l, 'lands')));
  if (defs.some((l) => !sent.has(num(l, 'lands')))) wrong.push('a defender used a landing tick no attacker sent');
  if (defs.some((l) => num(l, 'left') < 3 || num(l, 'left') > num(l, 'of') || num(l, 'of') < 6)) wrong.push('a windup shown outside 3 ticks to its whole, or shorter than 6 ticks');
  const mid = late.length ? late[Math.floor(late.length / 2)] : 0;
  if (Math.abs(mid) > 2) wrong.push(`blows are decided ${mid} ticks from their landing tick (median), wanted within 2`);
  if (wrong.length) return { ok: false, notes: [...notes, ...wrong] };
  return { ok: true, notes };
}, true);
// A tick player against one without ticks (or on an older build): the extra keys are ignored and the duel is played by the old rule.
scenario('pvp-mixed', 'a player under tick combat duels one without it: the ordinary two-player checks pass', (ctx) => pvp(ctx, 1, ['--combat=tick'], ['--combat=off']));
// The clash (docs/COMBAT_UNIFY.md): overheads only and perfect parries (--clash), so the blades bind; both mash, the
// defender decides, and both games agree on who won each clash.
scenario('pvp-clash', 'two players clash blades (a perfect parry of an overhead): both mash, the defender decides, both agree on every result', async (ctx) => {
  const res = await pvp(ctx, 1, ['--clash']);
  if (!res.ok) return res;
  const notes = res.notes;
  const pick = (re) => res.lines.filter((l) => re.test(l));
  const begins = pick(/^PVP clash begin/);
  const ends = pick(/^PVP clash (won|lost|drawn)/);
  const won = ends.filter((l) => / won /.test(l)).length, lost = ends.filter((l) => / lost /.test(l)).length, drawn = ends.filter((l) => / drawn /.test(l)).length;
  notes.push(`${begins.length} clash starts, ends: ${won} won, ${lost} lost, ${drawn} drawn`);
  const wrong = [];
  if (begins.length < 2) wrong.push('no clash between the two players');
  if (won !== lost) wrong.push('the two games disagree on a clash (wins and losses do not pair up)');
  if (wrong.length) return { ok: false, notes: [...notes, ...wrong] };
  return { ok: true, notes };
});
scenario('pvp-2relay', 'two players duel through the same two relays, duplicates dropped', (ctx) => pvp(ctx, 2), true);

// ---- 7. RigVisual contract (docs/RIG_PLAN.md R1, docs/CHAR_PROOF.md): since Build 22 the rig is every figure of the
// default look, so this runs on the release pack. The look test runs the check on its own 240 Hz clock (not frames),
// so the timings below do not depend on how slowly software WebGL draws.
scenario('rig', 'RigVisual, the figures of the default look: every contract action lands its key pose on time (section play, blends, reverse), contact 0.05 s after strike, windup tips on their sides, gear follows the hand, the five bodies agree, caches load once and nothing leaks, walking after an action, texture budget', async (ctx) => {
  let seen = [];
  const res = await solo(ctx, {
    args: ['--looktest=rig-check'], finish: /^LOOKTEST rig-check ok=/, seconds: 180,
    verify: (lines) => {
      seen = lines;
      const rc = lines.filter((l) => /^RIGCHECK /.test(l));
      const actions = rc.filter((l) => /^RIGCHECK action /.test(l));
      const bad = actions.filter((l) => !/ ok$/.test(l));
      if (actions.length < 34) return `only ${actions.length} action lines (want 32 sequence actions + reparent + tween)`;
      if (bad.length) return `late or missed key poses: ${bad.slice(0, 3).join(' | ')}`;
      const fails = rc.filter((l) => /^RIGCHECK FAIL/.test(l));
      if (fails.length) return fails.slice(0, 3).join(' | ');
      if (!lines.some((l) => /^RIGCHECK /.test(l))) return 'no RIGCHECK lines: does this pack hold the rig?';
      const contacts = rc.filter((l) => /^RIGCHECK contact /.test(l));
      if (contacts.length < 4 || contacts.some((l) => !/ ok$/.test(l))) return `strike contact: ${contacts.join(' | ')}`;
      for (const want of [/^RIGCHECK windup_distinct /, /^RIGCHECK windup_side screen LEFT=true .*RIGHT=true .*OVER=true .*THRUST=true/, /^RIGCHECK clash_point /,
        /^RIGCHECK unknown_action ignored=true/, /^RIGCHECK own_blade attached=true/, /^RIGCHECK thrall_blade attached=true/, /^RIGCHECK bases_agree /,
        /^RIGCHECK caches /, /^RIGCHECK budget /, /^RIGCHECK leak_after_rebuilds /, /^RIGCHECK leak_after_release /, /^RIGCHECK natural /, /^RIGCHECK done ok=true/, /^LOOKTEST rig-check ok=true/]) {
        if (!lineOf(lines, want)) return `missing ${want}`;
      }
      const wd = /min_hand_pair=([\d.]+)/.exec(lineOf(lines, /^RIGCHECK windup_distinct /));
      if (!wd || Number(wd[1]) < 0.25) return `windup hand positions too close: ${lineOf(lines, /^RIGCHECK windup_distinct /)}`;
      const wa = rc.filter((l) => /^RIGCHECK walk_after /.test(l));
      if (wa.length < 3 || wa.some((l) => !/ ok$/.test(l))) return `walking after an action: ${wa.join(' | ')}`;
      return null;
    },
  });
  // The figures the plan asked for, so a pass also shows them.
  const shown = [];
  for (const re of [/^LOOKTEST rig-check /, /^RIGCHECK windup_side /, /^RIGCHECK windup_distinct /, /^RIGCHECK own_blade /, /^RIGCHECK thrall_blade /,
    /^RIGCHECK bases_agree /, /^RIGCHECK clash_point /, /^RIGCHECK caches/, /^RIGCHECK budget /, /^RIGCHECK leak_/, /^RIGCHECK natural /, /^RIGCHECK gait speed/, /^RIGCHECK walk_after /, /^RIGCHECK done /]) shown.push(...seen.filter((l) => re.test(l)));
  return { ok: res.ok, notes: [...res.notes, ...shown.map((l) => `saw: ${l.slice(0, 150)}`)] };
});

// ---- 8. The rig in the world: the hero is a RigVisual at Full and at Safe quality (the phone gets the new characters
// too); entering and leaving the land and the tower leaks nothing; and the classic look never loads the rig.
scenario('rig-cycle', 'the hero is the rig at Full and at Safe quality and the primitive one in the classic look (which loads no rig script); eight scene changes between land and tower leak nothing', async (ctx) => {
  const notes = [];
  const run = async (label, args, quality, look) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client(label);
    if (quality) c.quality = quality;
    if (look) c.look = look;
    c.stopRe = /^RIGCYCLE done/;
    await c.start(ctx.base, args, [relay.url]);
    const r = await waitUntil([c], () => c.find(/^RIGCYCLE done/), 360);
    const rows = c.lines.filter((l) => /^RIGCYCLE \d/.test(l)).map((l) => {
      const o = { scene: /^RIGCYCLE \d+ (\w+)/.exec(l)[1], hero: /hero=(\w+)/.exec(l)[1], loaded: /rig_loaded=(\w+)/.exec(l)[1] === 'true' };
      for (const k of ['objects', 'resources', 'nodes', 'orphans', 'tex', 'vid', 'draws']) o[k] = Number(new RegExp(`${k}=(\\d+)`).exec(l)[1]);
      return o;
    });
    const errs = errorNotes([c]);
    await c.close();
    if (r !== 'ok') notes.push(`${label}: no RIGCYCLE done (${r})`);
    notes.push(...errs);
    return rows;
  };
  const on = await run('full', ['--rigcycle=4'], 'full');
  const safe = await run('safe', ['--rigcycle=4'], 'safe');
  const off = await run('classic', ['--rigcycle=2'], 'full', 'classic');
  let ok = notes.length === 0;
  const bad = (m) => { ok = false; notes.push(m); };
  if (off.length !== 4 || on.length !== 8 || safe.length !== 8) bad(`rows: classic ${off.length}, full ${on.length}, safe ${safe.length}`);
  else {
    if (off.some((r) => r.hero !== 'primitive' || r.loaded)) bad('in the classic look the hero is not primitive or the rig script was loaded');
    if (on.some((r) => r.hero !== 'rig' || !r.loaded)) bad('at Full the hero is not the rig in land and tower');
    if (safe.some((r) => r.hero !== 'rig' || !r.loaded)) bad('at Safe the hero is not the rig in land and tower');
    // Video memory flips between two values from visit to visit (43.20 and 43.33 MB in the land), so like is compared with like, two
    // visits apart: land arrivals 3 and 7, tower arrivals 4 and 8, against the first visit that settled (the very first visit makes a few lazy
    // resources): nothing grows, at either level.
    for (const [n, rows] of [['full', on], ['safe', safe]]) for (const [a, b] of [[2, 6], [3, 7]]) {
      const x = rows[a], y = rows[b];
      if (y.resources > x.resources || y.tex > x.tex || y.orphans > x.orphans || y.nodes > x.nodes + 5 || y.objects > x.objects + 40 || y.vid > x.vid + 65536) bad(`${n} run grows between arrival ${a + 1} and ${b + 1}: ${JSON.stringify(x)} -> ${JSON.stringify(y)}`);
    }
  }
  for (const [n, rows] of [['classic', off], ['full', on], ['safe', safe]]) for (const r of rows.slice(0, 2)) notes.push(`saw: ${n} ${r.scene} hero=${r.hero} rig_loaded=${r.loaded} objects=${r.objects} resources=${r.resources} nodes=${r.nodes} tex=${r.tex} vid=${r.vid} draws=${r.draws}`);
  return { ok, notes };
}, true);

// ---- 9. The fallback: `?look=classic` is the game as it looked up to Build 21 (kept for one release). It must load, show
// the primitive hero and fight a duel to a result.
scenario('classic', 'the fallback look (?look=classic, kept for one release): the land loads with the primitive hero and a bot wins a duel in it', async (ctx) => {
  const notes = [];
  let ok = true;
  for (const [label, args, finish, want] of [
    ['land', ['--autoplay=pvp_a'], /^LAND /, / hero=primitive\b/],
    ['duel', ['--autoplay=x', '--wild=thrall'], /^RESULT /, /^RESULT win Field Thrall /]]) {
    const relay = await ctx.newRelay();
    const c = await ctx.client(label);
    c.look = 'classic';
    c.stopRe = finish;
    await c.start(ctx.base, args, [relay.url]);
    const r = await waitUntil([c], () => c.find(finish), 150);
    const line = c.find(finish);
    notes.push(...errorNotes([c]));
    if (r !== 'ok' || !line) { ok = false; notes.push(`${label}: no line matching ${finish} (${r})`); }
    else if (!want.test(line)) { ok = false; notes.push(`${label}: wanted ${want}, saw: ${line}`); }
    else notes.push(`saw: ${line.slice(0, 150)}`);
    if (c.errors.length) ok = false;
    await c.close();
  }
  return { ok, notes };
}, true);

// ---- cutscenes (game/scripts/cutscene.gd, docs/CONTENT_DATA.md "Cutscenes")

// One client plays the prologue's two stills (fetched from art/ at the site root) and a boss card under --cutscene=, and
// each must end on its own and let its pictures go: no cutscene picture cached after, the texture memory back within
// 1.5 MB of where it was after the sequence, and within 4 MB after a card (the last card's letters stay in the text
// server until another card or cutscene draws; measured 1.4-3.7 MB, never adding up), and a second play of the same card
// adds no more than 0.5 MB. A second client is a bot's guardian duel with --cutscene=card: the card shows, ends, and the
// duel still runs to a result. CUT_SHOTS=DIR saves screenshots of both (two stills with captions, a card), at 1280x720.
scenario('cutscene', 'a cutscene sequence and a boss card play under the bot, end by themselves and release their pictures; a guardian duel with its card runs to a result', async (ctx) => {
  const notes = [];
  let ok = true;
  const shots = process.env.CUT_SHOTS;
  const view = shots ? { width: 1280, height: 720, dpr: 1 } : null;
  const relay = await ctx.newRelay();
  const a = await ctx.client('cut', view);
  if (shots) a.look = 'cel';
  a.stopRe = /^CUTSCENE done /;
  await a.start(ctx.base, ['--cutscene=wake,card:regent,card:regent'], [relay.url]);
  const snap = async (c, re, wait, name) => {
    if (!shots) return;
    if (await waitUntil([c], () => c.find(re), 120) !== 'ok') return;
    await sleep(wait);
    await c.page.screenshot({ path: path.join(shots, name) }).catch(() => {});
  };
  await snap(a, /^CUTSCENE shot id=wake n=0 /, 4500, 'cut-wake-1.png');
  await snap(a, /^CUTSCENE shot id=wake n=1 /, 2500, 'cut-wake-2.png');
  await snap(a, /^CUTSCENE card id=regent/, 900, 'card-regent.png');
  const r = await waitUntil([a], () => a.find(/^CUTSCENE done /), 180);
  notes.push(...errorNotes([a]));
  if (r !== 'ok' || a.errors.length) { ok = false; notes.push(`cut: no CUTSCENE done line (${r})`); }
  for (const re of [/^CUTSCENE start id=wake shots=2 /, /^CUTSCENE shot id=wake n=0 image=cut_wake_1 size=1280x717/,
    /^CUTSCENE shot id=wake n=1 image=cut_wake_2 size=1280x717/, /^CUTSCENE end id=wake skipped=false/,
    /^CUTSCENE card id=regent slash=true portrait=true/, /^CUTSCENE end id=card:regent skipped=false/, /^CUTSCENE done cached=0$/]) {
    if (!a.find(re)) { ok = false; notes.push(`cut: no line matching ${re}`); }
  }
  const rel = a.lines.filter((x) => /^CUTSCENE released /.test(x));
  rel.forEach((l, i) => {
    const kv = Object.fromEntries(l.split(' ').slice(2).map((p) => p.split('=')));
    const grew = (Number(kv.tex_after) - Number(kv.tex_before)) / 1048576;
    const limit = i === 0 ? 1.5 : (i === 1 ? 4.0 : 0.5);
    const good = grew <= limit && Number(kv.cut_cached) === 0;
    if (!good) ok = false;
    notes.push(`${good ? 'ok ' : 'BAD'} ${kv.id}: textures ${(Number(kv.tex_before) / 1048576).toFixed(1)} MB before, ${(Number(kv.tex_peak) / 1048576).toFixed(1)} at peak, ${(Number(kv.tex_after) / 1048576).toFixed(1)} after (limit +${limit}); ${kv.cut_cached} pictures cached`);
  });
  if (rel.length !== 3) { ok = false; notes.push(`cut: wanted three CUTSCENE released lines, saw ${rel.length}`); }
  await a.close();
  const b = await ctx.client('card-duel', view);
  if (shots) b.look = 'cel';
  b.stopRe = /^RESULT /;
  await b.start(ctx.base, ['--autoplay=x', '--kind=guardian', '--floor=1', '--cutscene=card'], [relay.url]);
  await snap(b, /^CUTSCENE card id=cinder_warden/, 1200, 'card-duel-warden.png');
  const r2 = await waitUntil([b], () => b.find(/^RESULT /), 180);
  notes.push(...errorNotes([b]));
  for (const re of [/^CUTSCENE card id=cinder_warden slash=true portrait=true/, /^CUTSCENE end id=card:cinder_warden /, /^RESULT /]) {
    if (!b.find(re)) { ok = false; notes.push(`card-duel: no line matching ${re} (${r2})`); }
  }
  if (b.errors.length) ok = false;
  notes.push(...b.lines.filter((l) => /^(CUTSCENE (card|end)|RESULT)/.test(l)).map((l) => `saw: ${l.slice(0, 150)}`));
  await b.close();
  return { ok, notes };
});

// ---------------------------------------------------------------- main

// One scenario's own context: its own clients and relays, closed when it ends.
function makeContext(base) {
  const relays = [];
  const clients = [];
  const ctx = {
    base,
    newRelay: async () => { const r = await startRelay(); relays.push(r); return r; },
    client: async (label, view) => { const c = new Client(label, view); clients.push(c); return c; },
  };
  const cleanup = async () => {
    for (const c of clients.splice(0)) await c.close();
    for (const r of relays.splice(0)) await r.close().catch(() => {});
  };
  return { ctx, cleanup };
}

async function main() {
  await loadRelayPackages();
  const page = await startStatic();
  const live = new Set();
  process.on('SIGINT', async () => {
    for (const cleanup of live) await cleanup();
    process.exit(130);
  });
  let failed = 0;
  try {
    if (opts.probe !== null) {
      opts.verbose = true;
      const { ctx, cleanup } = makeContext(page.url);
      live.add(cleanup);
      const relay = await ctx.newRelay();
      const c = await ctx.client('probe');
      await c.start(page.url, opts.probe.split(/\s+/).filter(Boolean), [relay.url]);
      const end = Date.now() + opts.timeout * 1000;
      for (let n = 0; Date.now() < end; n++) {
        if (opts.until) { if (c.find(opts.until)) break; await sleep(500); continue; }
        await sleep(Number(process.env.PROBE_SHOT_MS) || 20000);  // PROBE_SHOT_MS: picture interval
        // PROBE_KEYS=p,,Escape: a key pressed before each picture in turn (none where empty), for a paused or menu frame;
        // at:X:Y points the mouse there and tap:X:Y clicks.
        const key = (process.env.PROBE_KEYS || '').split(',')[n];
        const [how, mx, my] = (key || '').split(':');
        if (how === 'at' || how === 'tap') { await c.page.mouse[how === 'at' ? 'move' : 'click'](+mx, +my).catch(() => {}); await sleep(1500); }
        else if (key) { await c.page.keyboard.press(key).catch(() => {}); await sleep(1500); }
        if (opts.shots) await c.page.screenshot({ path: path.join(opts.shots, `probe-${String(n).padStart(2, '0')}.png`) }).catch(() => {});
      }
      console.log('relay counts', relay.counts, 'errors', c.errors);
      await cleanup();
      return;
    }
    const unknown = names.filter((n) => !scenarios.some((s) => s.name.startsWith(n)));
    if (unknown.length) { console.error(`no scenario matches ${unknown.join(', ')}; try --list`); failed = 2; return; }
    let chosen = names.length ? scenarios.filter((s) => names.some((n) => s.name.startsWith(n))) : scenarios;
    if (opts.quick) {
      // The quick tier (owner, 9 Dec 2026): every PR runs it; the whole run is for a release to main. Download sizes
      // only in `budget` (memory and draw calls are measured in the full run, or ask for `budget` by name).
      chosen = scenarios.filter((s) => QUICK.includes(s.name) || names.some((n) => s.name.startsWith(n)));
      if (!names.some((n) => 'budget'.startsWith(n))) process.env.BUDGET_ONLY = process.env.BUDGET_ONLY || 'download';
    }
    // With several jobs, start the slow ones first so they overlap the quick ones.
    if (opts.jobs > 1) chosen = [...chosen.filter((s) => s.slow), ...chosen.filter((s) => !s.slow)];
    const t0 = Date.now();
    const results = [];
    let next = 0;
    const worker = async () => {
      while (next < chosen.length) {
        const s = chosen[next++];
        const t = Date.now();
        const { ctx, cleanup } = makeContext(page.url);
        live.add(cleanup);
        let res;
        try { res = await s.run(ctx); } catch (e) { res = { ok: false, notes: [`harness error: ${e.stack || e}`] }; }
        await cleanup();
        live.delete(cleanup);
        const secs = ((Date.now() - t) / 1000).toFixed(0);
        // Printed as each one finishes, so the output is whole lines per scenario.
        console.log([`${res.skipped ? 'SKIP' : res.ok ? 'PASS' : 'FAIL'}  ${s.name.padEnd(11)} ${secs.padStart(4)}s  ${s.describe}`, ...res.notes.map((n) => `        ${n}`)].join('\n'));
        results.push(res);
      }
    };
    await Promise.all(Array.from({ length: Math.min(opts.jobs, chosen.length) }, worker));
    failed = results.filter((r) => !r.ok).length;
    const skipped = results.filter((r) => r.ok && r.skipped).length;
    console.log(`${failed ? 'FAILED' : 'ok'}: ${chosen.length - failed - skipped}/${chosen.length} passed${skipped ? `, ${skipped} skipped` : ''} in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
  } finally {
    page.close();
  }
  process.exitCode = failed ? 1 : 0;
}

if (require.main === module) {
  if (opts.list) { for (const s of scenarios) console.log(`${s.name.padEnd(11)} ${s.describe}`); process.exit(0); }
  main().then(() => process.exit(process.exitCode || 0), (e) => { console.error(e); process.exit(1); });
}

module.exports = { ROOT, loadRelayPackages, startStatic, startRelay, Client, waitUntil, sleep };
