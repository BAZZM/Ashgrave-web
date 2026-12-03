#!/usr/bin/env node
// The memory and drawing matrix of docs/audit/MEMORY.md: one fresh headless Chromium per cell.
//
//   node tools/audit/memory_matrix.js --sites=DIR [--cells=title,forest,...] [--quality=full,safe] [--windows=phone,small,hd]
//        [--out=docs/audit/memory_matrix.csv] [--raw=DIR] [--append]
//
// DIR holds the scratch sites from `python3 tools/audit/site.py DIR all` (the `bot` site is used for every game cell, the
// others for the engine-only cells). Cells: title village meadow forest marsh quarry ruins ashlands tower duel_land duel_tower
// arena, and the engine floors empty empty3d settings tuned scripts. Windows: phone = 844x390 at device scale 3 (what the
// existing tools use; the page caps the ratio at 2, or 1.5 in Safe), small = 817x645 at 1, hd = 1920x1080 at 1.
// One row per cell: the engine's own monitors (PERFLOG: tex, vid, buf, heap, draw, obj, prim, nodes: the median of the last
// three lines), the page-side readings (WebGL calls, wasm heap size and bytes in use, audio buffers, JS heap), the scene
// census and shadow pass of the bot, and the Chromium processes' Pss. Run only one matrix process at a time per set of cells
// that must not share Pss (Pss sums every Chromium child of the process).
const fs = require('fs');
const path = require('path');
const { runPage, ROOT } = require('./lib.js');

const WINDOWS = { phone: { vp: '844x390', dpr: 3 }, small: { vp: '817x645', dpr: 1 }, hd: { vp: '1920x1080', dpr: 1 } };
const FLAGS = ['--perflog', '--soak=audit'];
const SHOT = ['--shot=/tmp/none.png', '--shot-when=pvp'];
const REGION = {
  village: '0,34', meadow: '45,80', forest: '-120,20', marsh: '-60,120', quarry: '205,30', ruins: '150,-170', ashlands: '0,-165',
};
const SEED_TOWER = () => `localStorage.setItem('ashgrave_save_v1', JSON.stringify({in_tower:true, floor:1, tutorial_done:true, skills_seeded:true, stamp:Date.now()}));`;

// cell -> { site, args, until (regex on a console line), seed (init script) }
function cell(name) {
  if (name === 'title') return { site: 'bot', args: [...FLAGS, '--audit=census'], ready: /^AUDIT ready census/ };
  if (REGION[name]) return { site: 'bot', args: [...FLAGS, ...SHOT, `--at=${REGION[name]}`, '--audit=census'], ready: /^AUDIT ready census/ };
  if (name === 'tower') return { site: 'bot', args: [...FLAGS, '--audit=census'], ready: /^AUDIT ready census/, seed: SEED_TOWER() };
  if (name === 'duel_land') return { site: 'bot', args: [...FLAGS, ...SHOT, `--at=${REGION.forest}`, '--audit=duel_land'], ready: /^AUDIT ready duel_land/ };
  if (name === 'duel_tower') return { site: 'bot', args: [...FLAGS, '--audit=duel_tower'], ready: /^AUDIT ready duel_tower/, seed: SEED_TOWER() };
  if (name === 'arena') return { site: 'bot', args: [...FLAGS, '--golden=duel-hud', '--audit=arena'], ready: /^AUDIT ready arena/ };
  if (['empty', 'empty3d', 'settings', 'tuned'].includes(name)) return { site: name, args: [], ready: /^Godot Engine/, settle: 12 };
  if (name === 'scripts') return { site: 'scripts', args: ['--perflog'], ready: /^AUDIT scripts_loaded/, settle: 10 };
  throw new Error('unknown cell ' + name);
}

const median = (a) => { const s = [...a].sort((x, y) => x - y); return s[Math.floor(s.length / 2)]; };
const kv = (line, re) => { const m = re.exec(line || ''); return m ? m : null; };

async function one(sitesDir, name, quality, win) {
  const c = cell(name);
  const w = WINDOWS[win];
  const r = await runPage({
    site: path.join(sitesDir, c.site), args: c.args, viewport: w.vp, dpr: w.dpr, quality,
    until: (lines) => lines.some((l) => c.ready.test(l)), settleS: c.settle || 5, maxSeconds: 600, init: c.seed,
  });
  const rows = r.rows.slice(-3);
  const m = (k) => (rows.length ? median(rows.map((x) => x[k])) : null);
  const rd = r.reading || {};
  const g = rd.gl || {};
  const bufs = g.buffers || {};
  const census = r.lines.find((l) => l.startsWith('AUDIT census'));
  const shadows = r.lines.find((l) => l.startsWith('AUDIT shadows'));
  const sh = kv(shadows, /draw_on=(\d+) draw_off=(\d+) obj_on=(\d+) obj_off=(\d+) prim_on=(\d+) prim_off=(\d+)/);
  const cs = kv(census, /nodes=(\d+) .*meshinst=(\d+) multimesh=(\d+) mm_instances=(\d+) unique_meshes=(\d+) verts=(\d+) indices=(\d+) materials=(\d+) \((.*?)\) lights=(\d+) omni=(\d+) shadow_casters=(\d+) resources=(\d+)/);
  const scr = kv(r.lines.find((l) => l.startsWith('AUDIT scripts_loaded')), /n=(\d+) ms=(\d+) ticks=(\d+)/);
  const row = {
    cell: name, quality, window: win, viewport: `${w.vp}@${w.dpr}`, ok: r.ok && r.errors.length === 0 ? 1 : 0, secs: Math.round(r.secs), errors: r.errors.length,
    godot_tex: m('tex'), godot_vid: m('vid'), godot_buf: m('buf'), draw: m('draw'), obj: m('obj'), prim: m('prim'), nodes: m('nodes'),
    wasm_heap: rd.heap, wasm_used: rd.malloc && rd.malloc.mused, wasm_mfp: rd.malloc && rd.malloc.mfp,
    gl_tex_calls: g.textures, gl_tex_count: g.texture_count, gl_renderbuf: g.renderbuffers,
    gl_vertex_static: bufs.vertex_static || 0, gl_vertex_dynamic: bufs.vertex_dynamic || 0, gl_index: bufs.index || 0, gl_uniform: bufs.uniform || 0, gl_other_buf: bufs.other || 0, gl_buf_count: g.buffer_count,
    programs: g.programs, link_wait_ms: Math.round(g.paramMs || 0),
    audio_bytes: rd.audio && rd.audio.bytes, audio_live_bytes: rd.audio && rd.audio.live_bytes, audio_live_n: rd.audio && rd.audio.live_n, audio_created_n: rd.audio && rd.audio.n, js_heap: rd.js && rd.js[0], canvas: rd.canvas && rd.canvas.join('x'), dpr_seen: rd.dpr,
    pss_renderer: r.pss.renderer, pss_gpu: r.pss['gpu-process'], pss_browser: r.pss.browser, pss_utility: r.pss.utility,
    shadow_draw_on: sh && Number(sh[1]), shadow_draw_off: sh && Number(sh[2]), shadow_obj_on: sh && Number(sh[3]), shadow_obj_off: sh && Number(sh[4]), shadow_prim_on: sh && Number(sh[5]), shadow_prim_off: sh && Number(sh[6]),
    census_nodes: cs && Number(cs[1]), meshinst: cs && Number(cs[2]), multimesh: cs && Number(cs[3]), mm_instances: cs && Number(cs[4]), unique_meshes: cs && Number(cs[5]),
    mesh_verts: cs && Number(cs[6]), mesh_indices: cs && Number(cs[7]), materials: cs && Number(cs[8]), lights: cs && Number(cs[10]), shadow_casters: cs && Number(cs[12]), resources: cs && Number(cs[13]),
    scripts_n: scr && Number(scr[1]), scripts_ms: scr && Number(scr[2]), scripts_ticks: scr && Number(scr[3]),
    note: r.errors[0] ? r.errors[0].replace(/[,\n]/g, ' ').slice(0, 100) : '',
  };
  return { row, raw: { name, quality, win, lines: r.lines.filter((l) => !l.startsWith('PERFLOG') || true).slice(-400), reading: rd, pss: r.pss, wasm: r.wasm, nav: r.nav, census, shadows } };
}

(async () => {
  const o = { sites: '', cells: 'title,village,meadow,forest,marsh,quarry,ruins,ashlands,tower,duel_land,duel_tower,arena', quality: 'full,safe', windows: 'phone,small,hd', out: path.join(ROOT, 'docs/audit/memory_matrix.csv'), raw: '', append: false };
  for (const a of process.argv.slice(2)) {
    const m = /^--([a-z]+)(?:=(.*))?$/s.exec(a);
    if (!m) { console.error('bad arg ' + a); process.exit(2); }
    o[m[1]] = m[2] === undefined ? true : m[2];
  }
  if (!o.sites) { console.error('--sites=DIR required'); process.exit(2); }
  if (o.raw) fs.mkdirSync(o.raw, { recursive: true });
  let header = null;
  const exists = fs.existsSync(o.out);
  for (const win of o.windows.split(',')) {
    for (const q of o.quality.split(',')) {
      for (const name of o.cells.split(',')) {
        // engine floors have no quality level and ignore the page's caps in the same way; run them once at Full
        if (q === 'safe' && ['empty', 'empty3d', 'settings', 'tuned', 'scripts'].includes(name)) continue;
        const t0 = Date.now();
        let res;
        try { res = await one(o.sites, name, q, win); } catch (e) { console.log(`FAIL ${name} ${q} ${win}: ${e.message}`); continue; }
        const { row, raw } = res;
        const cols = Object.keys(row);
        if (!header) {
          header = cols;
          if (!exists || !o.append) fs.writeFileSync(o.out, cols.join(',') + '\n');
        }
        fs.appendFileSync(o.out, cols.map((k) => (row[k] === null || row[k] === undefined ? '' : String(row[k]))).join(',') + '\n');
        if (o.raw) fs.writeFileSync(path.join(o.raw, `${name}.${q}.${win}.json`), JSON.stringify(raw));
        const mb = (b) => (b == null ? '-' : (b / 1048576).toFixed(1));
        console.log(`${row.ok ? 'ok  ' : 'FAIL'} ${name.padEnd(10)} ${q.padEnd(4)} ${win.padEnd(5)} ${((Date.now() - t0) / 1000).toFixed(0).padStart(4)}s  tex ${mb(row.godot_tex)} vid ${mb(row.godot_vid)} buf ${mb(row.godot_buf)} heap ${mb(row.wasm_heap)}/${mb(row.wasm_used)} draw ${row.draw} prim ${row.prim} nodes ${row.nodes}  ${row.note}`);
      }
    }
  }
})();
