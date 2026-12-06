#!/usr/bin/env node
// Pictures of the loot lane in the cel look at 817x645, device scale 1: a ground drop of each rarity, the pick-up pop-up,
// and weapons in hand by rarity. Uses the game's `--questbot=loot-shot-<name>` set-ups (overworld_bot.gd _lt_shot).
//   node tools/loot_shots.js OUTDIR [name ...]        names: ground popup uncommon rare legendary
// Extra game arguments for every shot: LOOT_ARGS="--loot-at=10,-20".
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const ROOT = path.resolve(__dirname, '..');
const OUT = process.argv[2] || '/tmp/loot-shots';
const names = process.argv.slice(3).length ? process.argv.slice(3) : ['ground', 'popup', 'rare', 'legendary'];
const extra = (process.env.LOOT_ARGS || '').split(' ').filter(Boolean);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let rel = decodeURIComponent(url.pathname);
    if (rel === '/') rel = '/index.html';
    const file = path.join(ROOT, path.normalize(rel));
    if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404).end(); return; }
    let body = fs.readFileSync(file);
    if (path.basename(file) === 'index.html') {
      const args = url.searchParams.getAll('arg');
      body = body.toString().replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
    }
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' }).end(body);
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  for (const name of names) {
    const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
    const page = await browser.newPage({ viewport: { width: 817, height: 645 }, deviceScaleFactor: 1 });
    let ready = false;
    page.on('console', (m) => { const t = m.text(); if (t === `SHOT ready ${name}`) ready = true; if (/error|LOOT/i.test(t)) console.log('  ' + t.slice(0, 200)); });
    const args = ['--autoplay=gather', `--questbot=loot-shot-${name}`, '--look=cel', ...extra];
    await page.goto(`${base}/index.html?relay=ws://127.0.0.1:9&${args.map((a) => 'arg=' + encodeURIComponent(a)).join('&')}`);
    for (let i = 0; i < 240 && !ready; i++) await new Promise((r) => setTimeout(r, 500));
    if (name !== 'popup') await new Promise((r) => setTimeout(r, 1500));
    await page.screenshot({ path: path.join(OUT, `loot-${name}.png`) });
    console.log(ready ? 'shot' : 'NOT READY', name);
    await browser.close();
  }
  server.close();
})();
