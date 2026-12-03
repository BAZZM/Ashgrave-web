#!/usr/bin/env node
// Long frames, by what the game was doing. Usage:
//   node tools/audit/stutter.js --sites=DIR --scen=run|duel|screens|tower|travel|micro [--viewport=817x645] [--dpr=1]
//        [--quality=full] [--tag=NAME] [--out=docs/audit/perf_stutter_events.csv] [--frames=docs/audit/perf_stutter_frames.csv] [--append]
// Plays one scripted scenario of tools/audit/audit_bot.gd (the `bot` site of tools/audit/site.py: a scratch pack, not the game's)
// with --perflog, and joins three clocks on the page's own timeline:
//   - the page's requestAnimationFrame wrapper (tools/audit/lib.js): per frame, how long the engine's whole main-loop callback ran
//     (`dur`: wasm, scripts, GL calls made, including a blocking shader link), and the gap since the last callback (`gap`);
//   - the game's own lines: "AUDIT ev NAME" (the bot says what it is doing), "AUDIT slow script=.. draw=.." (the script part and the drawing part of a
//     frame whose script part was 6 ms or more, with what changed that frame: chunks loaded, foe figures spawned, queue) and "MARK label ms" (Perf.mark: terrain frame, chunk build, slow step);
//   - WebGL: how many programs a frame linked and how long that call waited.
// Software GL (SwiftShader) draws only a few frames a second here, so `gap` is mostly the drawing; `dur` is the CPU side, the part
// that is the same kind of cost on a desktop. Compare events with each other, and read milliseconds only against the chunk-build
// numbers from the owner's desktop (docs/audit/owner/README.md), never as desktop frame times.
const fs = require('fs');
const path = require('path');
const { runPage, ROOT } = require('./lib.js');

const o = { sites: '', scen: 'run', viewport: '817x645', dpr: '1', quality: 'full', tag: '', out: path.join(ROOT, 'docs/audit/perf_stutter_events.csv'), frames: path.join(ROOT, 'docs/audit/perf_stutter_frames.csv'), append: false, max: '1500' };
for (const a of process.argv.slice(2)) {
  const m = /^--([a-z]+)(?:=(.*))?$/s.exec(a);
  if (!m) { console.error('bad arg ' + a); process.exit(2); }
  o[m[1]] = m[2] === undefined ? true : m[2];
}
if (!o.sites) { console.error('--sites=DIR required'); process.exit(2); }

const SHOT = ['--shot=/tmp/none.png', '--shot-when=pvp'];
const pct = (a, p) => { if (!a.length) return 0; const s = [...a].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.floor(s.length * p))]; };

(async () => {
  const args = ['--perflog', '--soak=audit', `--audit=stutter,${o.scen}`, ...SHOT];
  if (o.scen === 'run' || o.scen === 'travel') args.push('--at=0,34');
  else if (o.scen === 'duel') args.push('--at=-120,20');
  else if (o.scen === 'cross') args.push('--at=126,-14');
  else args.push('--at=0,34');
  const seeded = o.scen === 'tower';
  const r = await runPage({
    site: path.join(o.sites, 'bot'), args, viewport: o.viewport, dpr: Number(o.dpr), quality: o.quality,
    until: (lines) => lines.some((l) => /^AUDIT ready stutter|^AUDIT fail/.test(l)), settleS: 2, maxSeconds: Number(o.max),
    frameLog: true, longMs: 25, gapMs: 1e9, keepGoing: true,
  });
  console.log(`scenario ${o.scen}: ok=${r.ok} ${r.secs.toFixed(0)}s errors=${r.errors.length} ${r.errors[0] || ''}`);
  const clog = r.clog || [];
  const evs = [];
  const slow = [];
  const marks = [];
  const micro = [];
  for (const [t, , text] of clog) {
    let m;
    if ((m = /^AUDIT ev (.*)$/.exec(text))) evs.push({ t, name: m[1] });
    else if ((m = /^AUDIT slow script=([\d.]+) draw=([\d.]+) real=([\d.]+) ev=(\S+) (.*)$/.exec(text))) slow.push({ t, proc: Number(m[1]), phys: Number(m[2]), real: Number(m[3]), ev: m[4], info: m[5] });
    else if ((m = /^MARK (.*) ([\d.]+) ms$/.exec(text))) marks.push({ t, label: m[1], ms: Number(m[2]) });
    else if ((m = /^AUDIT micro (.*?) (?:#(\d+) )?(\d+) us$/.exec(text))) micro.push({ what: m[1], n: m[2] || '', us: Number(m[3]) });
    else if (/^AUDIT (duel|micro)/.test(text)) console.log(text);
  }
  if (o.dump) for (const [t, , text] of clog) if (/^(AUDIT|MARK)/.test(text) && !(/^MARK/.test(text) && /^MARK .* ([0-9]|[0-4][0-9])\.\d+ ms$/.test(text) && !/terrain frame/.test(text))) console.log(`${((t - (evs[0] ? evs[0].t : 0)) / 1000).toFixed(2)}s ${text}`);
  const all = (r.frames && r.frames.all) || [];
  if (micro.length) {
    console.log('micro timings (us):');
    for (const x of micro) console.log(`  ${x.what} ${x.n}: ${x.us}`);
  }
  const rows = [];
  const frameRows = [];
  for (let i = 0; i < evs.length; i++) {
    const t0 = evs[i].t, t1 = i + 1 < evs.length ? evs[i + 1].t : Infinity;
    const fr = all.filter((f) => f[0] >= t0 && f[0] < t1);
    const durs = fr.map((f) => f[2]);
    const gaps = fr.map((f) => f[1]).filter((g) => g > 0);
    const sl = slow.filter((s) => s.t >= t0 && s.t < t1);
    const mk = marks.filter((s) => s.t >= t0 && s.t < t1);
    const byLabel = {};
    for (const m of mk) { const k = m.label.replace(/ -?\d+,-?\d+$/, '').replace(/\[.*$/, '[]'); (byLabel[k] = byLabel[k] || []).push(m.ms); }
    const links = fr.reduce((a, f) => a + f[3], 0);
    const linkWait = fr.reduce((a, f) => a + f[4], 0);
    rows.push({
      tag: o.tag, scenario: o.scen, event: evs[i].name, viewport: `${o.viewport}@${o.dpr}`, quality: o.quality,
      seconds: ((Math.min(t1, clog.length ? clog[clog.length - 1][0] : t0) - t0) / 1000).toFixed(1), frames: fr.length,
      dur_p50: pct(durs, 0.5).toFixed(1), dur_p95: pct(durs, 0.95).toFixed(1), dur_max: Math.max(0, ...durs).toFixed(1),
      over33: durs.filter((d) => d > 33).length, over50: durs.filter((d) => d > 50).length, over100: durs.filter((d) => d > 100).length,
      gap_p50: pct(gaps, 0.5).toFixed(0), gap_max: Math.max(0, ...gaps).toFixed(0),
      script_slow_frames: sl.length, script_max: Math.max(0, ...sl.map((s) => s.proc)).toFixed(1),
      programs_linked: links, link_wait_ms: linkWait.toFixed(0),
      terrain_frame_max: Math.max(0, ...(byLabel['terrain frame'] || [0])).toFixed(1), terrain_frame_n: (byLabel['terrain frame'] || []).length,
      chunk_build_max: Math.max(0, ...(byLabel['chunk build'] || [0])).toFixed(1), chunk_build_n: (byLabel['chunk build'] || []).length,
      slow_step_max: Math.max(0, ...(byLabel['slow step []'] || [0])).toFixed(1), slow_step_n: (byLabel['slow step []'] || []).length,
    });
    // the worst frames of this event
    for (const f of fr.filter((f) => f[2] > 33).sort((a, b) => b[2] - a[2]).slice(0, 4)) {
      const inFrame = marks.filter((m) => m.t >= f[0] && m.t <= f[0] + f[2] + 1).map((m) => `${m.label} ${m.ms}`).join('; ');
      const sm = slow.filter((s) => s.t >= f[0] - 5 && s.t <= f[0] + f[2] + 300);
      const sp = sm.map((s) => s.proc).join('/');
      const st = sm.length ? sm[0].info : '';
      frameRows.push({ tag: o.tag, scenario: o.scen, event: evs[i].name, at_s: ((f[0] - evs[0].t) / 1000).toFixed(1), dur_ms: f[2].toFixed(1), gap_ms: f[1].toFixed(0), programs_linked: f[3], link_wait_ms: f[4].toFixed(1), game_script_ms: sp, game_state: st, marks_in_frame: inFrame });
    }
  }
  const cols = Object.keys(rows[0] || {});
  const fcols = ['tag', 'scenario', 'event', 'at_s', 'dur_ms', 'gap_ms', 'programs_linked', 'link_wait_ms', 'game_script_ms', 'game_state', 'marks_in_frame'];
  const q = (v) => { const s = String(v); return /[,"\n]/.test(s) ? JSON.stringify(s) : s; };
  const write = (file, cs, rs) => {
    if (!rs.length) return;
    if (!o.append || !fs.existsSync(file)) fs.writeFileSync(file, cs.join(',') + '\n');
    fs.appendFileSync(file, rs.map((r2) => cs.map((c) => q(r2[c])).join(',')).join('\n') + '\n');
  };
  write(o.out, cols, rows);
  write(o.frames, fcols, frameRows);
  console.log('event'.padEnd(26) + 'frames dur50 dur95 durMax >33 >50 >100  scr>6 scrMax  links linkMs  terrain(max,n) chunk(max,n) step(max,n)');
  for (const x of rows) console.log(`${x.event.padEnd(26)}${String(x.frames).padStart(6)} ${String(x.dur_p50).padStart(5)} ${String(x.dur_p95).padStart(5)} ${String(x.dur_max).padStart(6)} ${String(x.over33).padStart(3)} ${String(x.over50).padStart(3)} ${String(x.over100).padStart(4)}  ${String(x.script_slow_frames).padStart(6)} ${String(x.script_max).padStart(7)}  ${String(x.programs_linked).padStart(5)} ${String(x.link_wait_ms).padStart(6)}  ${x.terrain_frame_max}/${x.terrain_frame_n} ${x.chunk_build_max}/${x.chunk_build_n} ${x.slow_step_max}/${x.slow_step_n}`);
  void seeded;
})().catch((e) => { console.error(e); process.exit(1); });
