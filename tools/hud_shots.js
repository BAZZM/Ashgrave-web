#!/usr/bin/env node
// Matched screenshots of the HUD and the Lantern House at five window sizes, and the input each screen was reached by.
//   node tools/hud_shots.js OUTDIR before|after [--sizes=1920x1080,390x844] [--only=village,duel,recap,last] [--mini=small|large|off]
// Serves this checkout's build (run `python3 tools/build.py` first) with a dead relay and an empty profile, seeded with a new
// save that stands beside Elder Maren with 60 garlic. Sizes under 900 wide are phones (touch, coarse pointer). Writes
// <screen>-<size>-<before|after>.png and exits 1 on a script error. `village` is the walk from the title to both tables in one page.
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const { startStatic, sleep } = require('./check.js');

const flag = (k, d) => (process.argv.find((a) => a.startsWith(`--${k}=`)) || `=${d}`).split('=')[1];
const [OUT, WHEN] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (!OUT || !WHEN) { console.error('usage: node tools/hud_shots.js OUTDIR before|after'); process.exit(2); }
const SIZES = flag('sizes', '1920x1080,1280x720,960x540,844x390,390x844').split(',');
const ONLY = flag('only', 'village,duel,recap,last').split(',');
const MINI = flag('mini', 'small');
const SAVE = { version: 1, gold: 60, ow_x: 3.4, ow_z: 28.2, online: false, sound: false, settings: { mini: MINI } };
const GL = ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
const errors = [];

async function open(base, size, args, save) {
  const [width, height] = size.split('x').map(Number);
  const phone = width < 900;
  const browser = await chromium.launch({ args: GL });
  const page = await (await browser.newContext({ viewport: { width, height }, deviceScaleFactor: phone ? 2 : 1, hasTouch: phone, isMobile: phone })).newPage();
  const lines = [];
  page.on('console', (m) => {
    const t = m.text();
    lines.push(t);
    if (lines.some((l) => /^RESULT /.test(l))) return;       // the engine shutting down after a robot's fight
    if (/^WebSocket|navigator\.vibrate/.test(t)) return;
    if (m.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(t)) errors.push(`${size}: ${t.slice(0, 300)}`);
  });
  page.on('pageerror', (e) => lines.some((l) => /^RESULT /.test(l)) || errors.push(`${size}: ${e}`));
  await page.addInitScript(() => Object.defineProperty(Navigator.prototype, 'deviceMemory', { configurable: true, get: () => 8 }));
  if (save) await page.addInitScript((t) => { if (!localStorage.getItem('ashgrave_save_v1')) localStorage.setItem('ashgrave_save_v1', t); }, JSON.stringify(save));
  const q = new URLSearchParams({ relay: 'ws://127.0.0.1:9' });
  for (const a of args) q.append('arg', a);
  await page.goto(`${base}/index.html?${q}`);
  const k = Math.min(width / 1280, height / 720);          // the engine's canvas_items stretch, aspect expand
  const hud = { w: width / k, h: height / k };
  const api = {
    page, lines, phone, hud,
    // A press at a place in HUD units (1280x720 and what the window adds to it).
    press: (x, y) => (phone ? page.touchscreen.tap(x * k, y * k) : page.mouse.click(x * k, y * k, { delay: 250 })),
    // The same in the Lantern House's own 1280x720 page, which stands in the middle of the window.
    table: (x, y) => api.press((hud.w - 1280) / 2 + x, (hud.h - 720) / 2 + y),
    key: (c) => page.keyboard.press(c, { delay: 250 }),
    shot: async (name) => { const f = path.join(OUT, `${name}-${size}-${WHEN}.png`); await page.screenshot({ path: f, timeout: 120000 }); console.log(f); },
    until: async (re, s) => { for (let i = 0; i < s * 2 && !lines.some((l) => re.test(l)); i++) await sleep(500); return lines.some((l) => re.test(l)); },
    close: () => browser.close(),
  };
  return api;
}

// A place on the roulette mat: on a phone it is drawn larger since this branch (lantern_house.gd _play).
const mat = (g, x, y) => (g.phone && WHEN !== 'before' ? g.table(566 + x * 1.14, 80 + y * 1.14) : g.table(636 + x, 114 + y));

async function village(base, size) {
  const g = await open(base, size, [], SAVE);
  const slow = size === '1920x1080' ? 2 : 1;
  await sleep(26000 * slow);
  await g.shot('title');
  if (size === '390x844') { await g.close(); return; }    // a phone upright shows only the page's own "turn the phone" card
  await g.press(g.hud.w / 2, 330);
  await sleep(9000 * slow);
  if (g.phone) await g.press(g.hud.w - 75, 30); else await g.key('Escape');  // the opening's SKIP
  await sleep(9000 * slow);
  await g.shot('hints');
  if (g.phone) await g.press(g.hud.w - 145, g.hud.h - 135); else await g.key('KeyE');
  await sleep(4000 * slow);
  await g.shot('maren');
  for (let i = 0; i < 9; i++) {                            // through her words; the first answer is given once
    if (g.phone) await g.press(g.hud.w - 340, g.hud.h - 250); else await g.key('KeyE');
    await sleep(1300 * slow);
  }
  if (!g.phone) await g.key('Escape');
  await sleep(4000 * slow);
  await g.shot('village');
  if (g.phone) await g.press(g.hud.w - 117, WHEN === 'before' ? 361 : 320); else await g.key('KeyL');
  await sleep(7000 * slow);
  await g.shot('lobby');
  await g.table(1000, 303);                                // Roulette
  await sleep(4000 * slow);
  await mat(g, 195 + 78, 392);                // the chip of 5
  await sleep(700 * slow);
  for (const [x, y] of [[83, 239], [303, 145], [263, 216], [183, 324]]) { await mat(g, x, y); await sleep(700 * slow); }
  await sleep(1500 * slow);
  await g.shot('roulette');
  if (g.phone) await g.table(1186, 36); else await g.key('Escape');
  await sleep(3000 * slow);
  await g.table(1000, 247);                                // Hold'em
  await sleep(9000 * slow);
  await g.shot('holdem');
  await g.close();
}

async function duel(base, size) {
  const g = await open(base, size, ['--golden=duel-hud']);
  if (!await g.until(/^GOLDEN ready/, 200)) errors.push(`${size}: the duel was not ready`);
  await g.shot('duel');
  await g.close();
}

async function recap(base, size) {
  // Played by keys (or swipes): a robot's fight closes the game as it ends, before the recap has been drawn.
  const g = await open(base, size, ['--wild=thrall', '--shot-when=result', '--start=act2', '--start-fresh', '--start-level=40']);
  await sleep(14000);
  await g.press(g.hud.w / 2, g.hud.h / 2);
  const cuts = ['ArrowRight', 'ArrowLeft', 'ArrowUp', 'ArrowDown'];
  const until = Date.now() + 80000;
  for (let i = 0; Date.now() < until; i++) await g.page.keyboard.press(cuts[i % 4], { delay: 60 });
  await sleep(3000);
  await g.shot('recap');
  await g.close();
}

async function last(base, size) {
  const g = await open(base, size, ['--autoplay=x', '--wild=thrall']);
  if (!await g.until(/^RESULT /, 200)) errors.push(`${size}: no result`);
  await sleep(1500);
  await g.shot('lastwords');                               // the frame the robot's game stops on
  await g.close();
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const server = await startStatic();
  for (const size of SIZES) {
    for (const [name, run] of [['village', village], ['duel', duel], ['recap', recap], ['last', last]]) {
      if (!ONLY.includes(name) || (size === '390x844' && name !== 'village')) continue;
      try { await run(server.url, size); } catch (e) { errors.push(`${size} ${name}: ${e.message.slice(0, 300)}`); }
    }
  }
  server.close();
  for (const e of errors) console.log('ERROR', e);
  process.exit(errors.length ? 1 : 0);
})();
