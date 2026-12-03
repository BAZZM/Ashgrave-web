#!/usr/bin/env node
// Where the load time goes. Usage:
//   node tools/audit/load_split.js --sites=DIR [--runs=3] [--variants=empty,tuned,scripts,game,bot] [--viewport=817x645] [--out=docs/audit/perf_load.csv] [--append]
// Each run: a fresh Chromium, the page loaded, every timestamp taken on the page's own clock (performance.now() since navigation):
//   fetch_end        last byte of the engine parts and the pack (Resource Timing; local server, so this is ~0: see the derived fetch table)
//   wasm_ms          WebAssembly.instantiateStreaming (parse, validate, baseline-compile 43.7 MB of engine)
//   banner           the engine's first console line ("Godot Engine v4.4.1"): the engine's own start-up begins
//   gl               its renderer line: the display and GL context are up
//   perf_ready       the game's first line (GPUTEX, printed by the Perf autoload's _ready): project settings read, the two autoload
//                    scripts compiled, the renderer working
//   first_perflog    the first PERFLOG line: the main scene (overworld) loaded, its scripts compiled, its _ready run (the world
//                    built, 25 chunks in one go) and one frame processed
//   title_stable     the chunk count has stopped changing: the title picture is steady
//   terrain_frame    the game's own Perf.mark of that first all-at-once build (ms of script time)
// For the `scripts` variant (every release script compiled by one loader scene, nothing built) the engine's own tick clock gives
// the compile time: AUDIT scripts_loaded ms=. Times are from software-rendered headless Chromium on a shared machine: use the
// splits (shares of the total), not the seconds. The title is the land (the village is built before the title shows): tapping
// start only sets a flag and saves, which the `tap` columns measure (page frames for 3 s after two taps).
const fs = require('fs');
const path = require('path');
const { runPage, ROOT, sleep } = require('./lib.js');

const o = { sites: '', runs: '3', variants: 'empty,tuned,scripts,game,bot', viewport: '817x645', out: path.join(ROOT, 'docs/audit/perf_load.csv'), append: false };
for (const a of process.argv.slice(2)) {
  const m = /^--([a-z]+)(?:=(.*))?$/s.exec(a);
  if (!m) { console.error('bad arg ' + a); process.exit(2); }
  o[m[1]] = m[2] === undefined ? true : m[2];
}
if (!o.sites) { console.error('--sites=DIR required'); process.exit(2); }
const f1 = (v) => (v == null ? '' : Number(v).toFixed(0));

async function one(variant, run) {
  const game = variant === 'game' || variant === 'bot';
  const args = variant === 'empty' || variant === 'tuned' ? [] : ['--perflog'];
  const readyFn = game
    ? (lines, rows) => rows.length >= 4 && rows.slice(-3).every((r) => r.chunks === rows[rows.length - 1].chunks && r.chunks > 0)
    : variant === 'scripts' ? (lines) => lines.some((l) => /^AUDIT scripts_loaded/.test(l)) : (lines) => lines.some((l) => /^Godot Engine/.test(l));
  let tapT = null;
  const r = await runPage({
    site: path.join(o.sites, variant), args, viewport: o.viewport, dpr: 1, quality: 'full', until: readyFn, settleS: game ? 3 : 6, maxSeconds: 240, frameLog: true, longMs: 1e9, gapMs: 1e9,
    onReady: async (page) => {
      if (!game) return;
      tapT = await page.evaluate(() => performance.now());
      const [w, h] = o.viewport.split('x').map(Number);
      for (let i = 0; i < 2; i++) { await page.mouse.click(w / 2, h * 0.6); await sleep(1500); }
      await sleep(2000);
    },
  });
  const clog = r.clog || [];
  const at = (re) => { const e = clog.find((x) => re.test(x[2])); return e ? e[0] : null; };
  const res = (name) => (r.nav.res.find((x) => x[0].startsWith(name)) || []);
  const fetchEnd = Math.max(...r.nav.res.filter((x) => /^(part\d|game_)/.test(x[0])).map((x) => x[2]));
  const fetchStart = Math.min(...r.nav.res.filter((x) => /^(part\d|game_)/.test(x[0])).map((x) => x[1]));
  const wasm = (r.wasm || []).find((w) => /instantiate|compile/.test(w[0]));
  const rows = r.rows;
  const firstPerf = at(/^PERFLOG /);
  // the game's all-at-once build: the Perf.mark("terrain frame") printed during the very first frames
  const tf = clog.find((x) => /^MARK terrain frame /.test(x[2]));
  const sc = r.lines.find((l) => /^AUDIT scripts_loaded/.test(l));
  // when the chunk count first stopped changing
  let stableAt = null;
  const perfLines = clog.filter((x) => x[2].startsWith('PERFLOG '));
  for (let i = 2; i < perfLines.length; i++) {
    const c = (l) => { const m = /chunks=(\d+)/.exec(l[2]); return m ? m[1] : '0'; };
    if (c(perfLines[i]) === c(perfLines[i - 1]) && c(perfLines[i - 1]) === c(perfLines[i - 2]) && Number(c(perfLines[i])) > 0) { stableAt = perfLines[i][0]; break; }
  }
  // tap: frames after the first tap
  const afterTap = (r.frames.all || []).filter((f) => tapT != null && f[0] >= tapT);
  const d = afterTap.map((f) => f[2]);
  const marksAfter = clog.filter((x) => tapT != null && x[0] >= tapT && /^MARK /.test(x[2])).map((x) => x[2]);
  return {
    variant, run, ok: r.ok && r.errors.length === 0 ? 1 : 0,
    fetch_start: f1(fetchStart), fetch_end: f1(fetchEnd), wasm_start: wasm ? f1(wasm[1]) : '', wasm_end: wasm ? f1(wasm[2]) : '', wasm_ms: wasm ? f1(wasm[2] - wasm[1]) : '',
    banner: f1(at(/^Godot Engine v/)), gl: f1(at(/^OpenGL API/)), perf_ready: f1(at(/^GPUTEX/)), first_perflog: f1(firstPerf), title_stable: f1(stableAt),
    terrain_frame_ms: tf ? /([\d.]+) ms$/.exec(tf[2])[1] : '',
    scripts_n: sc ? /n=(\d+)/.exec(sc)[1] : '', scripts_compile_ms: sc ? /ms=(\d+)/.exec(sc)[1] : '', scripts_tick_end: sc ? /ticks=(\d+)/.exec(sc)[1] : '',
    tap_frames: afterTap.length, tap_dur_max: d.length ? Math.max(...d).toFixed(0) : '', tap_marks: marksAfter.slice(0, 3).join(' | ').replace(/,/g, ';'),
    heap_end_mb: r.reading && r.reading.heap ? (r.reading.heap / 1048576).toFixed(1) : '',
  };
}

(async () => {
  const rows = [];
  for (const v of o.variants.split(',')) {
    for (let i = 1; i <= Number(o.runs); i++) {
      let row;
      try { row = await one(v, i); } catch (e) { console.log(`FAIL ${v} #${i}: ${e.message}`); continue; }
      rows.push(row);
      console.log(Object.entries(row).map(([k, x]) => `${k}=${x}`).join(' '));
    }
  }
  if (!rows.length) return;
  const cols = Object.keys(rows[0]);
  if (!o.append || !fs.existsSync(o.out)) fs.writeFileSync(o.out, cols.join(',') + '\n');
  fs.appendFileSync(o.out, rows.map((r) => cols.map((c) => r[c]).join(',')).join('\n') + '\n');
})();
