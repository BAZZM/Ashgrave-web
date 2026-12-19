#!/usr/bin/env node
// Measures how the middle and the end of the game play, with the game's own test bots, on the test-start saves
// (`--start=act2|act3`, `--start-level=N`; game/scripts/test_start.gd).
//
//   node tools/midgame.js duels [--runs=4] [--jobs=3] [--only=substring] [--bots=stock,miss] [--timeout=300] [--out=file.md]
//   node tools/midgame.js quest [--jobs=2] [--only=substring] [--timeout=1800]
//   node tools/midgame.js --list
//
// `duels`: each row of MATRIX is a standalone duel (hero from a test start, no health changes), played by the stock duel
// bot (`--autoplay=x`) and by the same bot missing 40% of the foe's wind-ups (`--botmiss=0.4`, duel_bot.gd). Time is in GAME
// seconds (`stats.time`, which the result line prints; the bots run the engine at 4x, so real time is about a quarter).
// Output: a markdown table of wins/runs, median game seconds, hero health left as a share of max, and notes.
// `quest`: the quest bots on the test saves; prints the final ACT line, every `ACT1 FAIL`, the `QB GRANT` totals, the
// duels fought and the seconds.
//
// Needs Playwright with Chromium and `npm ci` in tools/ (aedes, ws), as tools/check.js. Never touches the public relays.

const http = require('http');
const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------- the matrix (edit here)
// [foe label, hero start, [levels], foe args]. A level of 0 is the start's own (Act 2: 25, Act 3: 35).
const LV2 = [12, 18, 0];
const LV3 = [20, 28, 0];
const G = (n) => `--kind=guardian --floor=${n}`;
const MATRIX = [
  // Act 2 hero against what Act 2 asks of a player
  ...[['guardian f2', G(2)], ['guardian f3', G(3)], ['guardian f4', G(4)], ['brute', '--wild=brute'], ['hexer', '--wild=hexer'],
    ['keeper', '--wild=keeper'], ['abbess', '--wild=abbess'], ['jamsheed', '--wild=jamsheed']].map(([n, a]) => [n, 'act2', LV2, a]),
  ['guardian f5 (too early?)', 'act2', [0], G(5)],
  ['elite f3', 'act2', [0], '--kind=elite --floor=3'],
  ['lesser f3', 'act2', [0], '--kind=lesser --floor=3'],
  ['elite f5 (too early?)', 'act2', [0], '--kind=elite --floor=5'],
  ['lesser f5 (too early?)', 'act2', [0], '--kind=lesser --floor=5'],
  // Act 3 hero
  ...[['guardian f4', G(4)], ['guardian f5', G(5)], ['seer', '--wild=seer'], ['pyre', '--wild=pyre'], ['raider', '--wild=raider'],
    ['gaz', '--wild=gaz'], ['precentor', '--wild=precentor'], ['king', '--wild=king'], ['jamsheed_last', '--wild=jamsheed_last']].map(([n, a]) => [n, 'act3', LV3, a]),
  ['elite f3', 'act3', [0], '--kind=elite --floor=3'],
  ['lesser f3', 'act3', [0], '--kind=lesser --floor=3'],
  ['elite f5', 'act3', [0], '--kind=elite --floor=5'],
  ['lesser f5', 'act3', [0], '--kind=lesser --floor=5'],
];
const BOTS = { stock: '', miss: '--botmiss=0.4' };
const QUEST = [
  ['act2 pick0', '--autoplay=gather --questbot=act2 --seed=a2 --pick=0 --start=act2', /^ACT2 (DONE|FAILED)/],
  ['act3 pick0', '--autoplay=gather --questbot=act3 --pick=0 --start=act3', /^ACT3 (DONE|FAILED)/],
  ['act3 pick1', '--autoplay=gather --questbot=act3 --pick=1 --start=act3', /^ACT3 (DONE|FAILED)/],
  ['act3 pick2', '--autoplay=gather --questbot=act3 --pick=2 --start=act3', /^ACT3 (DONE|FAILED)/],
];

// ---------------------------------------------------------------- options
const opts = { runs: 4, jobs: 3, timeout: 300, only: '', bots: 'stock,miss', out: '', mode: '' };
for (const a of process.argv.slice(2)) {
  if (a === 'duels' || a === 'quest') opts.mode = a;
  else if (a === '--list') opts.mode = 'list';
  else if (a.startsWith('--runs=')) opts.runs = Number(a.slice(7));
  else if (a.startsWith('--jobs=')) opts.jobs = Number(a.slice(7));
  else if (a.startsWith('--timeout=')) opts.timeout = Number(a.slice(10));
  else if (a.startsWith('--only=')) opts.only = a.slice(7);
  else if (a.startsWith('--bots=')) opts.bots = a.slice(7);
  else if (a.startsWith('--out=')) opts.out = a.slice(6);
  else { console.error(`unknown argument ${a}; see the head of tools/midgame.js`); process.exit(2); }
}
if (!opts.mode) { console.error('say `duels`, `quest` or --list'); process.exit(2); }
if (opts.mode === 'quest' && opts.timeout === 300) opts.timeout = 1800;
if (opts.mode === 'quest' && opts.jobs === 3) opts.jobs = 2;

const ROOT = path.resolve(__dirname, '..');
let chromium; let Aedes; let WebSocketServer; let createWebSocketStream;
try { ({ chromium } = require('playwright')); } catch (e) { console.error('needs Playwright with Chromium'); process.exit(2); }
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------------------------------------------------------------- servers (the minimum from tools/check.js)
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.ogg': 'audio/ogg', '.m4a': 'audio/mp4' };
function startStatic() {
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(ROOT, path.normalize(rel));
    if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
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
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve({ url: `http://127.0.0.1:${server.address().port}`, close: () => server.close() })));
}
async function startRelay() {
  const broker = await Aedes.createBroker();
  const server = http.createServer();
  const wss = new WebSocketServer({ server, handleProtocols: (p) => (p.has('mqtt') ? 'mqtt' : false) });
  wss.on('connection', (ws) => broker.handle(createWebSocketStream(ws)));
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  return {
    url: `ws://127.0.0.1:${server.address().port}`,
    close: async () => { for (const c of wss.clients) c.terminate(); wss.close(); server.close(); await new Promise((r) => broker.close(r)); },
  };
}
const GL = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];

// One client: a fresh browser, the game args, until a line matches `finish` or the real-time cap passes.
// Errors before the finish line are collected, not fatal; those after it (the engine shutting down) are dropped.
async function runClient(base, gameArgs, finish, seconds) {
  const relay = await startRelay();
  const browser = await chromium.launch({ args: GL });
  const lines = []; const errors = [];
  const t0 = Date.now();
  let done = false;
  try {
    const page = await browser.newPage({ viewport: { width: 320, height: 180 }, deviceScaleFactor: 1 });
    page.on('pageerror', (e) => { if (!done) errors.push(String(e).slice(0, 300)); });
    page.on('crash', () => { if (!done) errors.push('page crashed'); });
    page.on('console', (m) => {
      const text = m.text();
      lines.push(text);
      if (finish.test(text)) done = true;
      if (done || /^WebSocket connection to|^Blocked call to navigator\.vibrate/.test(text)) return;
      if (m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(text)) errors.push(text.slice(0, 300));
    });
    await page.addInitScript(() => { try { Object.defineProperty(Navigator.prototype, 'deviceMemory', { configurable: true, get: () => 8 }); } catch (e) {} });
    const q = new URLSearchParams();
    q.set('relay', relay.url);
    for (const a of gameArgs) q.append('arg', a);
    await page.goto(`${base}/index.html?${q}`);
    while (!done && Date.now() - t0 < seconds * 1000 && !errors.some((e) => /crashed/.test(e))) await sleep(250);
    if (done) await sleep(300);
  } finally {
    await browser.close().catch(() => {});
    await relay.close().catch(() => {});
  }
  return { lines, errors, done, wall: (Date.now() - t0) / 1000 };
}

async function pool(jobs, n, fn) {
  let next = 0;
  await Promise.all(Array.from({ length: Math.min(n, jobs.length) }, async () => { while (next < jobs.length) { const j = jobs[next++]; await fn(j); } }));
}
const median = (a) => { if (!a.length) return NaN; const s = [...a].sort((x, y) => x - y); const m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2; };
const fmt = (x, d = 1) => (Number.isFinite(x) ? x.toFixed(d) : '-');

// ---------------------------------------------------------------- duels
function duelJobs() {
  const jobs = [];
  for (const [foe, start, levels, foeArgs] of MATRIX) {
    for (const lv of levels) {
      for (const bot of opts.bots.split(',')) {
        const level = lv || (start === 'act2' ? 25 : 35);
        const label = `${start} L${level} | ${foe} | ${bot}`;
        if (opts.only && !label.includes(opts.only)) continue;
        const args = ['--autoplay=x', `--start=${start}`, ...(lv ? [`--start-level=${lv}`] : []), ...foeArgs.split(' '), ...(BOTS[bot] ? [BOTS[bot]] : [])];
        jobs.push({ label, start, lv: level, foe, bot, args, results: [] });
      }
    }
  }
  return jobs;
}

async function duels(base) {
  const jobs = duelJobs();
  const todo = [];
  for (let r = 0; r < opts.runs; r++) for (const j of jobs) todo.push({ j, r });
  console.error(`${jobs.length} pairings x ${opts.runs} runs = ${todo.length} duels, ${opts.jobs} at once`);
  await pool(todo, opts.jobs, async ({ j, r }) => {
    const res = await runClient(base, j.args, /^DUELEND /, opts.timeout);
    const end = res.lines.find((l) => /^DUELEND /.test(l));
    const out = { wall: res.wall, errors: res.errors };
    if (end) {
      const m = end.match(/^DUELEND (\w+) hp=(-?[\d.]+) max=([\d.]+) foe_hp=(-?[\d.]+) foe_max=([\d.]+) time=([\d.]+)/);
      out.win = m[1] === 'win'; out.hpShare = Math.max(0, Number(m[2])) / Number(m[3]); out.time = Number(m[6]);
      out.foeMax = Number(m[5]); out.foeLeft = Math.max(0, Number(m[4])) / Number(m[5]);
      const res2 = res.lines.find((l) => /^RESULT /.test(l)) || '';
      out.hits = Number((res2.match(/hits_taken=(\d+)/) || [])[1]);
    } else out.none = true;
    j.results.push(out);
    console.error(`[${j.label} #${r + 1}] ${out.none ? 'NO RESULT' : (out.win ? 'win' : 'LOSS') + ' ' + fmt(out.time) + 's hp ' + fmt(out.hpShare * 100, 0) + '%'}${out.errors.length ? ' ERR ' + out.errors[0] : ''} (${fmt(res.wall, 0)}s wall)`);
  });
  const rows = ['| hero | foe (max HP) | bot | wins/runs | median game s (min-max) | hero HP left % (median, min) | foe HP left % on losses | hits taken (median) | notes |', '|---|---|---|---|---|---|---|---|---|'];
  for (const j of jobs) {
    const fin = j.results.filter((x) => !x.none);
    const wins = fin.filter((x) => x.win).length;
    const errs = [...new Set(j.results.flatMap((x) => x.errors))].slice(0, 2).map((e) => e.slice(0, 120));
    const none = j.results.length - fin.length;
    const losses = fin.filter((x) => !x.win);
    const notes = [none ? `${none} no result` : '', ...errs.map((e) => `error: ${e}`)].filter(Boolean).join('; ');
    const times = fin.map((x) => x.time);
    rows.push(`| ${j.start} L${j.lv} | ${j.foe}${fin.length ? ` (${Math.round(fin[0].foeMax)})` : ''} | ${j.bot} | ${wins}/${j.results.length} | ${fmt(median(times))} (${fmt(Math.min(...times))}-${fmt(Math.max(...times))}) | ${fmt(median(fin.map((x) => x.hpShare * 100)), 0)}, ${fmt(Math.min(...fin.map((x) => x.hpShare * 100)), 0)} | ${losses.length ? fmt(median(losses.map((x) => x.foeLeft * 100)), 0) : '-'} | ${fmt(median(fin.map((x) => x.hits)), 0)} | ${notes} |`);
  }
  return rows.join('\n');
}

// ---------------------------------------------------------------- quest bots
async function quest(base) {
  const jobs = QUEST.filter((q) => !opts.only || q[0].includes(opts.only));
  const out = [];
  await pool(jobs, opts.jobs, async ([name, args, finish]) => {
    const res = await runClient(base, args.split(' '), finish, opts.timeout);
    const final = res.lines.find((l) => finish.test(l)) || '(no final line)';
    const fails = res.lines.filter((l) => /^ACT1 FAIL/.test(l));
    const grants = {};
    for (const l of res.lines) { const m = l.match(/^QB GRANT (\d+) (\S+)/); if (m) grants[m[2]] = (grants[m[2]] || 0) + Number(m[1]); }
    const kills = res.lines.filter((l) => /^KILL /.test(l)).length;
    out.push(`### ${name}\n- final: \`${final}\`${res.done ? '' : ' (timed out or stopped by an error)'}\n- wall seconds: ${fmt(res.wall, 0)}\n- duels (KILL lines): ${kills}\n- ACT1 FAIL lines (${fails.length}): ${fails.slice(0, 20).map((f) => '`' + f + '`').join(' ') || 'none'}\n- QB GRANT totals: ${Object.entries(grants).map(([k, v]) => `${k} ${v}`).join(', ') || 'none'}\n- script errors: ${res.errors.slice(0, 3).join(' | ') || 'none'}`);
    fs.writeFileSync(`/tmp/midgame-quest-${name.replace(/\s/g, '_')}.log`, res.lines.join('\n'));
    console.error(`${name}: ${final}`);
  });
  return out.join('\n\n');
}

async function main() {
  if (opts.mode === 'list') { for (const j of duelJobs()) console.log(j.label, '::', j.args.join(' ')); return; }
  ({ Aedes } = await import('aedes'));
  ({ WebSocketServer, createWebSocketStream } = require('ws'));
  const page = await startStatic();
  try {
    const text = opts.mode === 'duels' ? await duels(page.url) : await quest(page.url);
    if (opts.out) fs.writeFileSync(opts.out, text + '\n');
    console.log(text);
  } finally { page.close(); }
}
main().then(() => process.exit(0), (e) => { console.error(e); process.exit(1); });
