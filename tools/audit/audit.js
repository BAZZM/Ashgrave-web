#!/usr/bin/env node
// Visual-audit capture (docs/audit/SHOTS.md): one fresh browser page per job, game args passed through the
// `arg=` query (as tools/shots.js does), a dead relay (nothing reaches the shared world), and a JPEG of the page
// taken when the job's ready condition is met.
//
//   node tools/audit/audit.js [--out=DIR] [--scale=1.5] [--list] [--burst=N] [--timeout=S] [name...]
//   node tools/audit/audit.js --job "name|--arg1 --arg2|ready|settleMs|quality|keys"   one ad-hoc job
//
// Jobs are the rows of JOBS below (name, args, ready, settle ms, quality, keys). `ready` is one of
//   golden      the game's "GOLDEN ready" line (fixed camera shots, frozen frame)
//   chunks      the terrain chunk count has stayed the same for three PERFLOG lines (adds --perflog)
//   re:REGEX    a console line matching REGEX (e.g. re:DUELHOLD exec)
//   ms:N        N milliseconds after load
// `settle` is waited after ready before the picture; `keys` (space separated, e.g. "KeyI") are pressed after
// ready and before settle. `burst=N` takes N extra pictures 2.5 s apart after the first (name-b1, ...), for
// picking a moment of a running duel by eye. Viewport 844x390 (an iPhone held sideways); picture 844*scale wide.
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
let out = path.join(ROOT, 'docs', 'audit', 'shots');
let scale = 1.5;
let timeout = 420;
let burst = 0;
let gap = 2500;
let list = false;
let prefix = '';
let set = 'jobs';
let adhoc = null;
let vp = [844, 390];
const names = [];
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a.startsWith('--out=')) out = path.resolve(a.slice(6));
  else if (a.startsWith('--scale=')) scale = Number(a.slice(8));
  else if (a.startsWith('--timeout=')) timeout = Number(a.slice(10));
  else if (a.startsWith('--burst=')) burst = Number(a.slice(8));
  else if (a.startsWith('--gap=')) gap = Number(a.slice(6));
  else if (a.startsWith('--vp=')) vp = a.slice(5).split('x').map(Number);
  else if (a.startsWith('--prefix=')) prefix = a.slice(9);
  else if (a.startsWith('--set=')) set = a.slice(6) === 'desktop' ? 'jobs_desktop' : 'jobs';
  else if (a === '--list') list = true;
  else if (a === '--job') adhoc = process.argv[++i];
  else if (a.startsWith('-')) { console.error(`unknown option ${a}`); process.exit(2); }
  else names.push(a);
}

const G = (s) => `--golden=${s}`;
// [name, args, ready, settle ms, quality, keys]
const JOBS = require('./' + set + '.js').JOBS;

if (list) { for (const j of JOBS) console.log(j[0].padEnd(34), j[1]); process.exit(0); }
let jobs = adhoc ? [adhoc.split('|')] : names.length ? JOBS.filter((j) => names.some((n) => j[0] === n || j[0].startsWith(n))) : JOBS;
jobs = jobs.map(([name, args, ready = 'chunks', settle = 2500, quality = '', keys = '']) => ({ name, args: args.split(/\s+/).filter(Boolean), ready, settle: Number(settle), quality, keys: keys.split(/\s+/).filter(Boolean) }));

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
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

async function run(browser, base, job) {
  const ctx = await browser.newContext({ viewport: { width: vp[0], height: vp[1] }, deviceScaleFactor: scale });
  const page = await ctx.newPage();
  const errors = [];
  const counts = [];
  let hit = false;
  const re = job.ready.startsWith('re:') ? new RegExp(job.ready.slice(3)) : null;
  const args = job.args.slice();
  if (job.ready === 'chunks' && !args.includes('--perflog')) args.push('--perflog');
  page.on('pageerror', (e) => { if (!/currentTime/.test(String(e))) errors.push(String(e)); });
  page.on('console', (m) => {
    const t = m.text();
    if (process.env.AUDIT_VERBOSE) console.log('   |', t.slice(0, 200));
    const c = /^PERFLOG .*chunks=(\d+)/.exec(t);
    if (c) counts.push(Number(c[1]));
    if (job.ready === 'golden' && t.startsWith('GOLDEN ready')) hit = true;
    if (re && re.test(t)) hit = true;
    if (t.startsWith('GOLDEN unknown')) errors.push(t);
    if (t.startsWith('WebSocket connection to') || /navigator.vibrate|AudioContext/.test(t)) return;
    if (m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(t.slice(0, 300));
  });
  const t0 = Date.now();
  await page.goto(`${base}/index.html?relay=ws://127.0.0.1:9${job.quality ? '&quality=' + job.quality : ''}&${args.map((a) => 'arg=' + encodeURIComponent(a)).join('&')}`);
  let ok = false;
  const ms = job.ready.startsWith('ms:') ? Number(job.ready.slice(3)) : 0;
  while ((Date.now() - t0) / 1000 < timeout) {
    await page.waitForTimeout(1000);
    const n = counts.length;
    if (job.ready === 'chunks' && n >= 3 && counts[n - 1] > 0 && counts[n - 1] === counts[n - 2] && counts[n - 2] === counts[n - 3]) { ok = true; break; }
    if (ms && Date.now() - t0 >= ms) { ok = true; break; }
    if (hit) { ok = true; break; }
  }
  if (ok) {
    for (const k of job.keys) { await page.keyboard.press(k); await page.waitForTimeout(500); }
    await page.waitForTimeout(job.settle);
    for (let b = 0; b <= burst; b++) {
      const f = path.join(out, `${prefix}${job.name}${b ? '-b' + b : ''}.jpg`);
      await page.screenshot({ path: f, type: 'jpeg', quality: 85 });
      if (b < burst) await page.waitForTimeout(gap);
    }
  }
  await ctx.close();
  const problems = (ok ? [] : ['not ready within the timeout']).concat(errors);
  console.log(`${problems.length ? 'FAIL' : 'ok  '} ${job.name} (${((Date.now() - t0) / 1000).toFixed(0)}s)${problems.length ? '\n  ' + problems.slice(0, 4).join('\n  ') : ''}`);
}

server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  fs.mkdirSync(out, { recursive: true });
  const base = `http://127.0.0.1:${server.address().port}`;
  for (const job of jobs) {
    const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
    try { await run(browser, base, job); } catch (e) { console.log(`FAIL ${job.name}: ${e.message}`); }
    await browser.close();
  }
  server.close();
});
