#!/usr/bin/env node
// Pictures of a group fight's guides (game/scripts/duel_group_show.gd, `--groupshot=`): the duel stops itself at each
// moment asked for and says so; this takes the picture. OUT/<name>-<shot>.png.
//
//   node tools/group_shots.js --out=DIR [--party=striker:brute,archer:poacher,striker:brute] [--shots=phrase,party]
//        [--w=1280 --h=720] [--phone=1] [--name=desk] [--args="--combat=tick --calm"] [--look=classic] [--host=tower:2:lesser1 | --host=land:X,Z,YAW]
// --host stands the fight in the tower (tier, and the end of a foe's id) or on the land (the party's first foe the mark),
// where the camera has walls, columns and trees to keep clear of ("GROUPCAM" says how it stands).
//
// Shots: duel_group_show.gd, SHOTS. Uses the current build (python3 tools/build.py first). DIR must be outside the repo.
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const opt = { w: 1280, h: 720, dpr: 1, name: 'desk', phone: '', look: '', args: '', host: '', shots: 'phrase,party', party: 'striker:brute,archer:poacher,striker:brute' };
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
    const html = fs.readFileSync(file, 'utf8').replace('"args":[]', `"args":${JSON.stringify(['--', ...args])}`);
    res.writeHead(200, { 'Content-Type': 'text/html', 'Cache-Control': 'no-store' }).end(html);
    return;
  }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});

server.listen(0, '127.0.0.1', async () => {
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const phone = opt.phone !== '';
  const ctx = await browser.newContext({ viewport: { width: Number(opt.w), height: Number(opt.h) }, deviceScaleFactor: Number(opt.dpr), hasTouch: phone, isMobile: phone });
  const page = await ctx.newPage();
  const errors = [];
  const due = [];
  let over = false;
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => {
    const t = m.text();
    if (/^(GROUPSHOT|FIT|GROUPSEAT|GROUPCAM)/.test(t)) console.log(t);
    const s = /^GROUPSHOT (\S+)/.exec(t);
    if (s) { if (s[1] === 'done') over = true; else due.push(s[1]); }
    if ((m.type() === 'error' && !/WebSocket|vibrate/.test(t)) || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(t);
  });
  const ids = opt.party.split(',').map((p) => p.split(':').pop());
  const [where, spot, foe] = opt.host.split(':');
  const fight = where === 'tower' ? ['--shot-when=towermap', `--floor=${spot}`, '--towerbot=group', `--foe=${foe}`]
    : where === 'land' ? ['--shot=/tmp/none.png', '--shot-when=pvp', `--at=${spot}`, `--g3duel=${spot.split(',')[2] || 0}`, `--g3foe=${ids[0]}`, `--g3with=${ids.slice(1).join(',')}`]
      : ['--autoplay=x', `--party=${opt.party}`];
  const args = [...fight, '--skills=12', `--groupshot=${opt.shots}`, ...opt.args.split(' ').filter(Boolean)];
  const q = ['relay=ws://127.0.0.1:9', ...(opt.look ? [`look=${opt.look}`] : [])].concat(args.map((a) => 'arg=' + encodeURIComponent(a))).join('&');
  await page.goto(`http://127.0.0.1:${server.address().port}/index.html?${q}`);
  const end = Date.now() + 600000;
  while (Date.now() < end && !(over && !due.length) && !errors.length) {
    await page.waitForTimeout(100);
    if (!due.length) continue;
    const shot = due.shift();
    await page.waitForTimeout(500);
    await page.screenshot({ path: path.join(outdir, `${opt.name}-${shot}.png`) });
  }
  if (errors.length) console.log('FAIL\n  ' + errors.slice(0, 6).join('\n  '));
  await browser.close();
  server.close();
  process.exit(errors.length || !over ? 1 : 0);
});
