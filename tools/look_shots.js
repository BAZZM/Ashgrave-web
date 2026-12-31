#!/usr/bin/env node
// Generic screenshot runner for the visual audit and the art-direction looks (lane B1).
//
//   node tools/look_shots.js --jobs=FILE.json --out=DIR [--conc=2] [--only=prefix,prefix] [--timeout=420] [--root=SITE_COPY] [--verbose=1]
//
// FILE.json is a list of jobs: { "name": "x", "w": 817, "h": 645, "dpr": 1, "args": ["--golden=road-wide"],
//   "query": "quality=full", "wait": "GOLDEN ready" (a console regex) or a number of seconds, "after": 1.5 (seconds
//   after the wait), "steps": [{"key": "m"}, {"click": [x, y]}, {"sleep": 1}, {"until": "a console regex"}, {"shot": "suffix"}], "perf": true }
// Each job loads the current build in headless Chromium against a dead relay with a fresh profile, waits, saves
// DIR/<name>.png and (with "perf": true, which adds --perflog) the last PERFLOG line into DIR/results.json.
// Uses the current build (run `python3 tools/build.py` first). DIR must be outside the repo.
const http = require('http');
const fs = require('fs');
const path = require('path');

let ROOT = path.resolve(__dirname, '..');
const REPO = ROOT;
const opt = { conc: 2, timeout: 420, only: null };
for (const a of process.argv.slice(2)) {
  const m = /^--(\w+)=(.*)$/.exec(a);
  if (!m) { console.error(`unknown option ${a}`); process.exit(2); }
  opt[m[1]] = m[2];
}
if (!opt.jobs || !opt.out) { console.error('need --jobs=FILE.json --out=DIR'); process.exit(2); }
const outdir = path.resolve(opt.out);
if (opt.root) ROOT = path.resolve(opt.root);  // a copy of the built site (so the repo can be rebuilt while a run goes on)
if (outdir === REPO || outdir.startsWith(REPO + path.sep)) { console.error('out must be outside the repo'); process.exit(2); }
fs.mkdirSync(outdir, { recursive: true });
let jobs = JSON.parse(fs.readFileSync(opt.jobs, 'utf8'));
if (opt.only) jobs = jobs.filter((j) => opt.only.split(',').some((p) => j.name.startsWith(p)));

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

const results = {};
async function run(browser, base, job) {
  const errors = [];
  const ctx = await browser.newContext({ viewport: { width: job.w || 844, height: job.h || 390 }, deviceScaleFactor: job.dpr || 1, hasTouch: !!job.touch });
  const page = await ctx.newPage();
  let perf = '';
  const lines = [];
  const said = [];  // for a step's `until`
  let hit = null;
  const waitRe = typeof job.wait === 'string' ? new RegExp(job.wait) : null;
  const hitP = new Promise((r) => { hit = r; });
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => {
    const t = m.text();
    said.push(t);
    if (t.startsWith('PERFLOG')) perf = t;
    else if (opt.verbose) console.log(`  [${job.name}] ${t.slice(0, 400)}`);
    if (waitRe && waitRe.test(t)) hit(true);
    if (t.startsWith('WebSocket connection to')) return;
    if (job.echo && new RegExp(job.echo).test(t)) lines.push(t);
    if (m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(t);
  });
  const t0 = Date.now();
  const args = (job.args || []).concat(job.perf ? ['--perflog'] : []);
  const q = ['relay=ws://127.0.0.1:9'].concat(job.query ? [job.query] : [], args.map((a) => 'arg=' + encodeURIComponent(a))).join('&');
  await page.goto(`${base}/index.html?${q}`);
  await page.addStyleTag({ content: '#rotate{display:none !important}' }).catch(() => {});
  let ok = true;
  if (waitRe) ok = await Promise.race([hitP, new Promise((r) => setTimeout(() => r(false), opt.timeout * 1000))]);
  else await page.waitForTimeout((job.wait || 20) * 1000);
  await page.waitForTimeout((job.after === undefined ? 1.5 : job.after) * 1000);
  for (const s of job.steps || []) {
    if (s.key) await page.keyboard.press(s.key, { delay: s.hold || 0 });
    if (s.down) await page.keyboard.down(s.down);
    if (s.up) await page.keyboard.up(s.up);
    if (s.click) await page.mouse.click(s.click[0], s.click[1]);
    if (s.until) for (let i = 0; i < opt.timeout * 10 && !said.some((l) => new RegExp(s.until).test(l)); i++) await page.waitForTimeout(100);
    if (s.sleep) await page.waitForTimeout(s.sleep * 1000);
    if (s.shot) await page.screenshot({ path: path.join(outdir, `${job.name}-${s.shot}.png`) });
  }
  if (job.perf) {
    // The game logs a PERFLOG line every 3 s of real time; take one printed after the scene settled.
    perf = '';
    const t1 = Date.now();
    while (!perf && Date.now() - t1 < 20000) await page.waitForTimeout(500);
  }
  await page.screenshot({ path: path.join(outdir, `${job.name}.png`) });
  await ctx.close();
  results[job.name] = { ok: ok && !errors.length, perf, lines, errors: errors.map((e) => e.slice(0, 300)) };
  console.log(`${ok && !errors.length ? 'ok  ' : 'FAIL'} ${job.name} (${((Date.now() - t0) / 1000).toFixed(0)}s)${ok ? '' : ' timed out'}${errors.length ? '\n  ' + errors.slice(0, 4).map((e) => e.slice(0, 300)).join('\n  ') : ''}`);
}

server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  const base = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const queue = jobs.slice();
  await Promise.all(Array.from({ length: Number(opt.conc) }, async () => {
    while (queue.length) await run(browser, base, queue.shift()).catch((e) => console.log(`FAIL ${e}`));
  }));
  const rf = path.join(outdir, 'results.json');
  const prev = fs.existsSync(rf) ? JSON.parse(fs.readFileSync(rf, 'utf8')) : {};
  fs.writeFileSync(rf, JSON.stringify(Object.assign(prev, results), null, 1));
  await browser.close();
  server.close();
  process.exit(Object.values(results).every((r) => r.ok) ? 0 : 1);
});
