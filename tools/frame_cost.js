#!/usr/bin/env node
// What a frame of the web build costs, pass by pass, and what it would cost without one of them.
//
//   node tools/frame_cost.js [spot...]        spots: keep, delf, town, title, or x,z,turn (default: keep delf)
//     --parts              instead: where the game's own time goes, standing in play there (game/scripts/frame_bot.gd)
//     --size=1920x1080     the window (default)
//     --quality=full|safe  (default full)
//     --passes             list the last frame's draws by framebuffer and shader, with the pixels each one shaded
//     --cost               leave each pass out in turn and time the frame again (the difference is what the pass costs)
//     --arg=--x=y          a further game argument (repeat for several)
//     --chrome             the installed Google Chrome in a window, on the machine's own graphics chip (a real laptop)
//     --shot=DIR           a picture of each spot
//     --root=DIR           serve another copy of the site (for before and after)
//
// It works from outside the game: a small script laid over WebGL before the page starts sees every draw. A frame is timed
// from the game's first call to a one-pixel read at its end, which waits for the graphics chip, with the frame cap out of
// the way. On a machine without a graphics chip the milliseconds are the processor's: compare passes, do not quote them.
// The page is given a dead relay, so nothing reaches the shared world.
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const SPOTS = { keep: '180,-196,0', delf: '168,-4,0', town: '0,20,0' };
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.webp': 'image/webp', '.json': 'application/json' };
const o = { size: [1920, 1080], quality: 'full', args: [], root: path.resolve(__dirname, '..'), frames: 12, rounds: 3, wait: 0 };
const spots = [];
for (const a of process.argv.slice(2)) {
  const [k, v] = [a.split('=')[0], a.slice(a.indexOf('=') + 1)];
  if (k === '--size') o.size = v.split('x').map(Number);
  else if (k === '--quality') o.quality = v;
  else if (k === '--arg') o.args.push(v);
  else if (k === '--shot') o.shot = v;
  else if (k === '--root') o.root = path.resolve(v);
  else if (k === '--rounds') o.rounds = Number(v);
  else if (k === '--wait') o.wait = Number(v);
  else if (k === '--frames') o.frames = Number(v);
  else if (['--passes', '--cost', '--chrome', '--log', '--parts'].includes(k)) o[k.slice(2)] = true;
  else if (a.startsWith('--')) { console.error(`unknown option ${a}`); process.exit(2); }
  else spots.push(a);
}

// Runs in the page before anything else.
function shim() {
  const G = window.WebGL2RenderingContext.prototype;
  const S = window.__cost = { rec: null, skip: null, times: null, left: 0, info: '' };
  const real = HTMLCanvasElement.prototype.getContext;
  let gl = null;
  HTMLCanvasElement.prototype.getContext = function (t, a) {
    const c = real.call(this, t, a);
    if (t === 'webgl2' && c && !gl) {
      gl = c;
      const d = c.getExtension('WEBGL_debug_renderer_info');
      S.info = `${d ? c.getParameter(d.UNMASKED_RENDERER_WEBGL) : '?'} power=${(c.getContextAttributes() || {}).powerPreference}`;
    }
    return c;
  };
  const raw = {};
  for (const k of ['shaderSource', 'attachShader', 'useProgram', 'bindFramebuffer', 'viewport', 'colorMask', 'drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'blitFramebuffer', 'readPixels', 'enable', 'disable']) raw[k] = G[k];
  let fbo = 0, vp = [0, 0], prog = null, color = true, blend = false, n = 0;
  const ids = new WeakMap();
  // A shader's name: the uniform or word only that shader of ours (game/scripts/mats.gd, ground_ink.gd) or the engine has.
  const MARKS = [['m_road_w', 'ground ink'], ['m_step_l', 'ground bands'], ['m_pano_reps', 'sky'], ['m_edge;', 'ink over the screen'], ['m_radial', 'prop ink line'],
    ['m_far_k', 'figure ink line'], ['m_painted', 'figure'], ['m_rim_c', 'figure (rig)'], ['MODE_CUBEMAP', 'sky light map'], ['CUBEMAP_TO_OCTMAP', 'sky light map'], ['color_correction', 'colour grade'],
    ['ninepatch', '2D'], ['source_mip', 'glow or copy']];
  G.shaderSource = function (s, t) { s.__t = t; return raw.shaderSource.call(this, s, t); };
  G.attachShader = function (p, s) { (p.__t = p.__t || []).push(s.__t || ''); return raw.attachShader.call(this, p, s); };
  const name = (p) => {
    if (!p) return '-';
    if (p.__n) return p.__n;
    const t = (p.__t || []).join('\n');
    const m = MARKS.find((x) => t.includes(x[0]));
    let k = m ? m[1] : (t.includes('uniform MaterialUniforms') ? 'plain material' : 'other');
    if (/#define MODE_RENDER_DEPTH/.test(t)) k += ' (depth)';
    if (/#define USE_ADDITIVE_LIGHTING|#define ADDITIVE_/.test(t)) k += ' (light added)';
    if (/#define USE_INSTANCING/.test(t)) k += ', many';
    return (p.__n = k);
  };
  G.useProgram = function (p) { prog = p; return raw.useProgram.call(this, p); };
  G.bindFramebuffer = function (t, f) {
    if (t !== 0x8CA8) { if (f && !ids.has(f)) ids.set(f, ++n); fbo = f ? ids.get(f) : 0; }
    return raw.bindFramebuffer.call(this, t, f);
  };
  G.viewport = function (x, y, w, h) { vp = [w, h]; return raw.viewport.call(this, x, y, w, h); };
  G.colorMask = function (r, g, b, a) { color = r || g || b || a; return raw.colorMask.call(this, r, g, b, a); };
  G.enable = function (c) { if (c === 3042) blend = true; return raw.enable.call(this, c); };
  G.disable = function (c) { if (c === 3042) blend = false; return raw.disable.call(this, c); };
  const key = () => `${vp[0]}x${vp[1]}|${color ? (blend ? 'blended' : 'colour') : 'depth'}|${name(prog)}`;
  for (const k of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced']) {
    G[k] = function (...a) {
      if (S.rec || S.skip) {
        const id = key();
        if (S.rec) {
          const e = S.rec[id] = S.rec[id] || { draws: 0, tris: 0, px: 0, pc: 0, fbo };
          e.draws++;
          const cnt = k === 'drawArrays' ? a[2] : k === 'drawElements' ? a[1] : k === 'drawArraysInstanced' ? a[2] * a[3] : a[1] * a[4];
          if (a[0] >= 4) e.tris += cnt / 3;
          e.progs = e.progs || new Set(); e.progs.add(prog);
        }
        if (S.skip && S.skip(id)) return undefined;
      }
      return raw[k].apply(this, a);
    };
  }
  const blit = raw.blitFramebuffer;
  G.blitFramebuffer = function (...a) {
    const id = `${a[6] - a[4]}x${Math.abs(a[7] - a[5])}|blit|${a[8] & 16384 ? 'colour' : ''}${a[8] & 256 ? 'depth' : ''}`;
    if (S.rec) { const e = S.rec[id] = S.rec[id] || { draws: 0, tris: 0, fbo }; e.draws++; }
    if (S.skip && S.skip(id)) return undefined;
    return blit.apply(this, a);
  };
  // The game's frame: its requestAnimationFrame callback. While timing, frames are run back to back.
  const raf = window.requestAnimationFrame.bind(window);
  const px = new Uint8Array(4);
  window.requestAnimationFrame = (cb) => raf((t) => {
    if (!gl || !(S.left > 0)) { cb(t); return; }
    raw.bindFramebuffer.call(gl, gl.READ_FRAMEBUFFER, null);
    raw.readPixels.call(gl, 0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
    const t0 = performance.now();
    if (S.want) S.rec = {};
    cb(t);
    const t1 = performance.now();
    raw.bindFramebuffer.call(gl, gl.READ_FRAMEBUFFER, null);
    raw.readPixels.call(gl, 0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
    S.times.push([t1 - t0, performance.now() - t0]);
    if (--S.left === 0) { S.last = S.rec; S.rec = null; S.done(); }
  });
  S.run = (frames, skip, want) => new Promise((res) => {
    S.times = []; S.want = want; S.skip = skip ? (id) => id.includes(skip) : null;
    S.done = () => {
      S.skip = null;
      const mid = (i) => S.times.map((x) => x[i]).sort((a, b) => a - b)[Math.floor(S.times.length / 2)];
      const last = S.last && want ? Object.entries(S.last).map(([k, e]) => ({ k, draws: e.draws, tris: Math.round(e.tris), progs: e.progs ? e.progs.size : 0, fbo: e.fbo })) : null;
      res({ cpu: mid(0), all: mid(1), last });
    };
    S.left = frames;
  });
}

(async () => {
  const server = http.createServer((q, r) => {
    const u = new URL(q.url, 'http://x');
    const f = path.join(o.root, decodeURIComponent(u.pathname));
    fs.readFile(f, (e, b) => { if (e || !f.startsWith(o.root)) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); if (u.pathname === '/index.html') b = b.toString().replace('"args":[]', `"args":${JSON.stringify(['--', ...u.searchParams.getAll('arg')])}`); r.end(b); });
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const gl = o.chrome ? ['--disable-gpu-vsync', '--disable-frame-rate-limit'] : ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--disable-gpu-vsync', '--disable-frame-rate-limit'];
  const browser = await chromium.launch({ args: gl, ...(o.chrome ? { channel: 'chrome', headless: false } : {}) });
  try {
    for (const s of spots.length ? spots : ['keep', 'delf']) {
      const page = await browser.newPage({ viewport: { width: o.size[0], height: o.size[1] }, deviceScaleFactor: 1 });
      if (o.log) page.on('pageerror', (e) => console.log('  !', String(e).slice(0, 400)));
      let ready;
      const settled = new Promise((r) => { ready = r; });
      page.on('console', (m) => { const t = m.text(); if (o.log) console.log('  .', t.slice(0, 200)); if (/GOLDEN ready|FRAMEPART done/.test(t)) ready(true); if (/^FRAMEPART/.test(t)) console.log(`  ${s} ${t}`); if (/SCRIPT ERROR|Parse Error|GOLDEN unknown/.test(t)) console.log('  page:', t.slice(0, 300)); });
      await page.addInitScript(() => { try { Object.defineProperty(Navigator.prototype, 'deviceMemory', { configurable: true, get: () => 8 }); } catch (e) {} });
      await page.addInitScript(shim);
      const q = new URLSearchParams({ quality: o.quality, relay: 'ws://127.0.0.1:1' });
      const at = SPOTS[s] || s;
      if (o.parts) { q.append('arg', '--frame-parts'); q.append('arg', `--at=${at}`); } else if (s !== 'title') q.append('arg', `--golden=at:${at}`);
      for (const a of o.args) q.append('arg', a);
      await page.goto(`${base}/index.html?${q}`);
      if (s === 'title') { setTimeout(() => ready(true), 60000); }
      const ok = await Promise.race([settled, new Promise((r) => setTimeout(() => r(false), 240000))]);
      if (!ok) { console.log(`${s}: never settled`); await page.close(); continue; }
      if (o.parts) { await page.close(); continue; }
      await page.waitForTimeout((o.wait || (o.chrome ? 6 : 25)) * 1000);  // the painted sky's fade, figures dressing
      const run = (skip, want) => page.evaluate(([f, k, w]) => window.__cost.run(f, k, w), [o.frames, skip, want]);
      const all = await run('', true);
      console.log(`${s} ${o.size.join('x')} ${o.quality}: ${all.all.toFixed(1)} ms a frame, ${all.cpu.toFixed(1)} of it in the game's own code; ${await page.evaluate(() => window.__cost.info)}`);
      if (o.shot) { fs.mkdirSync(o.shot, { recursive: true }); await page.screenshot({ path: path.join(o.shot, `${s.replace(/,/g, '_')}.png`) }); }
      if (o.passes) for (const e of all.last) console.log(`  ${e.k.padEnd(58)} draws ${String(e.draws).padStart(4)}  triangles ${String(e.tris).padStart(7)}  programs ${e.progs}`);
      if (o.cost) {
        const rows = [];
        // Each pass against a whole frame timed right beside it: the scene drifts (figures dress, the machine warms).
        for (const e of all.last) {
          const d = [];
          for (let i = 0; i < o.rounds; i++) d.push((await run('')).all - (await run(e.k)).all);
          rows.push([e.k, d.sort((a, b) => a - b)[Math.floor(d.length / 2)], e.draws]);
        }
        const again = (await run('')).all;
        console.log(`  (the whole frame again at the end: ${again.toFixed(1)} ms)`);
        for (const [k, ms, d] of rows.sort((a, b) => b[1] - a[1])) console.log(`  ${ms.toFixed(1).padStart(7)} ms  ${k} (${d} draws)`);
      }
      await page.close();
    }
  } finally { await browser.close(); server.close(); }
})().catch((e) => { console.error(e); process.exit(1); });
