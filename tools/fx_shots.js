#!/usr/bin/env node
// Strips of the cel look's effects (game/scripts/fx.gd): for each effect, plays it again and again in a held duel
// (`--fxshow=<fx>`, duel_bot.gd), each time stopping time a little later, and saves OUT/<fx>-<n>.png at every stop.
//
//   node tools/fx_shots.js --out=DIR [--fx=cut,heavy,...] [--frames=8] [--conc=2] [--w=817 --h=645]
//
// Uses the current build (python3 tools/build.py first). DIR must be outside the repo.
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const opt = { conc: 2, frames: 8, w: 817, h: 645, fx: 'cut,heavy,hurt,parry,perfect,break,slam,death,bolt,frost,ward,hush,loot', look: 'cel' };
for (const a of process.argv.slice(2)) {
  const m = /^--(\w+)=(.*)$/.exec(a);
  if (!m) { console.error(`unknown option ${a}`); process.exit(2); }
  opt[m[1]] = m[2];
}
if (!opt.out) { console.error('need --out=DIR'); process.exit(2); }
const outdir = path.resolve(opt.out);
if (outdir.startsWith(ROOT + path.sep)) { console.error('out must be outside the repo'); process.exit(2); }
fs.mkdirSync(outdir, { recursive: true });

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  let rel = decodeURIComponent(url.pathname);
  if (rel === '/') rel = '/index.html';
  const file = path.join(ROOT, path.normalize(rel));
  if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
  if (path.basename(file) === 'index.html') {
    const args = url.searchParams.getAll('arg');
    let html = fs.readFileSync(file, 'utf8');
    if (args.length) html = html.replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
    res.writeHead(200, { 'Content-Type': 'text/html', 'Cache-Control': 'no-store' }).end(html);
    return;
  }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});

let failed = false;
async function run(browser, base, fx) {
  const ctx = await browser.newContext({ viewport: { width: Number(opt.w), height: Number(opt.h) }, deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  const errors = [];
  const waiters = {};
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => {
    const t = m.text();
    const h = /^FXSHOW hold (\d+)/.exec(t);
    if (h && waiters[h[1]]) waiters[h[1]]();
    if (m.type() === 'error' && !t.startsWith('WebSocket') || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(t);
  });
  const args = ['--autoplay=idle', '--fxshow=' + fx, '--look=' + opt.look, '--wild=thrall'];
  const q = ['relay=ws://127.0.0.1:9'].concat(args.map((a) => 'arg=' + encodeURIComponent(a))).join('&');
  const held = (n) => new Promise((r) => { waiters[n] = r; setTimeout(() => r(false), 180000); });
  const first = held('1');
  await page.goto(`${base}/index.html?${q}`);
  for (let n = 1; n <= Number(opt.frames); n++) {
    const p = n === 1 ? first : held(String(n));
    if ((await p) === false) { errors.push(`no hold ${n}`); break; }
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(outdir, `${fx}-${n}.png`) });
  }
  await ctx.close();
  if (errors.length) failed = true;
  console.log(`${errors.length ? 'FAIL' : 'ok  '} ${fx}${errors.length ? '\n  ' + errors.slice(0, 4).join('\n  ') : ''}`);
}

server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  const base = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const queue = opt.fx.split(',');
  await Promise.all(Array.from({ length: Number(opt.conc) }, async () => {
    while (queue.length) await run(browser, base, queue.shift()).catch((e) => { failed = true; console.log(`FAIL ${e}`); });
  }));
  await browser.close();
  server.close();
  process.exit(failed ? 1 : 0);
});
