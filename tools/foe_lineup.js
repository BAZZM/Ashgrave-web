#!/usr/bin/env node
// Foe line-ups: rig.json figures side by side in their game looks and scales (`--looktest=rig-lineup` in
// rig_looktest.gd), one picture per row of keys and turn. For judging the foes' bodies against their art.
//
//   node tools/foe_lineup.js OUTDIR thrall,bandit,wight [brute,keeper ...] [--yaw=0,35] [--pose=slash] [--look=cel] [--scale=1] [--figures=mj]
//
// Writes OUTDIR/<n>-<yaw>.png for each row of keys. Uses the current build (python3 tools/build.py first). Points the
// game at a dead relay. Exit 1 on a script error.
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const pos = [];
let yaws = [0];
let pose = '';
let look = '';
let scale = 1;
let figures = '';
for (const a of process.argv.slice(2)) {
  if (a.startsWith('--yaw=')) yaws = a.slice(6).split(',').map(Number);
  else if (a.startsWith('--pose=')) pose = a.slice(7);
  else if (a.startsWith('--look=')) look = a.slice(7);
  else if (a.startsWith('--scale=')) scale = Number(a.slice(8));
  else if (a.startsWith('--figures=')) figures = a.slice(10);
  else pos.push(a);
}
const outdir = path.resolve(pos.shift() || '/tmp/lineup');
if (outdir === ROOT || outdir.startsWith(ROOT + path.sep)) { console.error('outdir must be outside the repo'); process.exit(2); }
fs.mkdirSync(outdir, { recursive: true });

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

async function shot(browser, base, keys, yaw, name) {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 640 }, deviceScaleFactor: scale });
  const page = await ctx.newPage();
  const errors = [];
  let ready = false;
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => {
    const t = m.text();
    if (t.startsWith('LOOKTEST lineup')) ready = true;
    if (/SCRIPT ERROR|Parse Error|ERROR:|MJ figure|WARNING/.test(t)) errors.push(t);
  });
  const args = ['--looktest=rig-lineup', `--lineup=${keys}`, `--lineup-yaw=${yaw}`].concat(pose ? [`--lineup-pose=${pose}`] : []);
  const q = `relay=ws://127.0.0.1:9${look ? '&look=' + look : ''}${figures ? '&figures=' + figures : ''}&${args.map((a) => 'arg=' + encodeURIComponent(a)).join('&')}`;
  await page.goto(`${base}/index.html?${q}`);
  const t0 = Date.now();
  while (!ready && Date.now() - t0 < 120000) await page.waitForTimeout(250);
  await page.waitForTimeout(pose ? 900 : 2500);
  const file = path.join(outdir, `${name}-${yaw}.png`);
  await page.screenshot({ path: file });
  await ctx.close();
  for (const e of errors) console.log(`  ${e}`);
  console.log(`${ready ? 'ok' : 'NOT READY'} ${file}`);
  return ready && !errors.some((e) => /SCRIPT ERROR|Parse Error/.test(e));
}

server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  const base = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  let ok = true;
  for (let i = 0; i < pos.length; i++) for (const y of yaws) ok = (await shot(browser, base, pos[i], y, String(i + 1).padStart(2, '0'))) && ok;
  await browser.close();
  server.close();
  process.exit(ok ? 0 : 1);
});
