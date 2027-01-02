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
// gate(re): the files whose path matches are counted ({asked}) and refused with a 404 while {refuse} is true. It is done here, where a
// request cannot be missed: the notes of an unsteady lantern-pack (2 Jan 2027) fit a fetch that page.route() and page.on('request') never saw.
function startStatic() {
  const gates = new Map();
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(ROOT, path.normalize(rel));
    let refused = false;
    for (const g of gates.values()) {
      if (g.re.test(rel)) { g.asked++; refused = refused || g.refuse; }
    }
    if (refused || !file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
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
    gate: (re) => { const g = { re, asked: 0, refuse: false }; gates.set(String(re), g); return g; },  // a new one takes the place of the last with the same pattern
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
    this.book = null;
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
    if (this.book) await this.page.addInitScript((t) => { if (!localStorage.getItem('ashgrave_save_v1_book')) localStorage.setItem('ashgrave_save_v1_book', t); }, this.book);  // the Lantern House's ledger beside it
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

const { pvp } = require('./check/multiplayer')({ errorNotes, sleep, waitUntil });
require('./check/load')({ VH, VW, errorNotes, scenario, sleep, solo });
const { expectResult } = require('./check/duels')({ errorNotes, fs, lineOf, makeContext, path, pvp, scenario, sleep, solo, waitUntil });
require('./check/tower')({ lineOf, scenario, solo });
const warKit = require('./check/war')({ crypto, errorNotes, scenario, solo, waitUntil });
require('./check/realm')({ ...warKit, fs, path, scenario });
const { hand } = require('./check/cuts')({ ...warKit, crypto, fs, path, scenario });
require('./check/tables')({ ...warKit, fs, hand, path, scenario });
require('./check/agility')({ errorNotes, scenario, waitUntil });
require('./check/clans')({ ROOT, errorNotes, fs, path, scenario, sleep, waitUntil });
require('./check/land')({ errorNotes, scenario, waitUntil });
require('./check/explore')({ errorNotes, scenario, waitUntil });
require('./check/activities')({ errorNotes, scenario, waitUntil });
const { parseBoss } = require('./check/foes')({ VH, VW, errorNotes, fs, lineOf, opts, path, scenario, sleep });
require('./check/characters')({ errorNotes, fs, lineOf, parseBoss, path, scenario, sleep });
require('./check/making')({ errorNotes, fs, path, scenario, sleep, waitUntil });
require('./check/paths')({ errorNotes, scenario, waitUntil });
require('./check/soak')({ VH, VW, errorNotes, fs, opts, scenario, waitUntil });
require('./check/quality')({ errorNotes, scenario, waitUntil });
require('./check/budget')({ ROOT, errorNotes, fs, path, scenario, waitUntil });
require('./check/halls')({ ROOT, errorNotes, fs, lineOf, opts, path, scenario, sleep, solo, waitUntil });
require('./check/pins')({ ROOT, errorNotes, fs, path, scenario, waitUntil });
require('./check/quests')({ ROOT, errorNotes, expectResult, fs, lineOf, path, scenario, solo, waitUntil });
require('./check/starts')({ ROOT, VH, VW, errorNotes, fs, path, scenario, sleep });
require('./check/players')({ pvp, scenario });
require('./check/rig')({ errorNotes, lineOf, scenario, solo, waitUntil });
require('./check/cutscenes')({ errorNotes, path, scenario, sleep, waitUntil });

// ---------------------------------------------------------------- main

// One scenario's own context: its own clients and relays, closed when it ends.
function makeContext(base, gate) {
  const relays = [];
  const clients = [];
  const ctx = {
    base,
    gate,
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
      const { ctx, cleanup } = makeContext(page.url, page.gate);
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
        const { ctx, cleanup } = makeContext(page.url, page.gate);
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
