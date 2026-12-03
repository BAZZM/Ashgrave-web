#!/usr/bin/env node
// The engine floor with Godot's own monitors: `tuned` site (tools/audit/site.py) at one window, waits for its AUDIT tuned_monitors line.
//   node tools/audit/floor.js --site=DIR/tuned [--viewport=817x645] [--dpr=1]
// Prints the monitors line and the page-side readings (wasm heap, bytes in use, GL textures and buffers) as one JSON object.
const { runPage } = require('./lib.js');

(async () => {
  const o = { site: '', viewport: '817x645', dpr: '1' };
  for (const a of process.argv.slice(2)) { const m = /^--([a-z]+)=(.*)$/s.exec(a); if (m) o[m[1]] = m[2]; }
  const r = await runPage({
    site: o.site, args: [], viewport: o.viewport, dpr: Number(o.dpr), quality: '',
    until: (lines) => lines.some((l) => /^AUDIT tuned_monitors/.test(l)), settleS: 1, maxSeconds: 240,
  });
  const mon = r.lines.filter((l) => /^AUDIT tuned/.test(l));
  const rd = r.reading || {};
  const g = rd.gl || {};
  console.log(JSON.stringify({ viewport: o.viewport, ok: r.ok, secs: Math.round(r.secs), monitors: mon, wasm_heap: rd.heap, wasm_used: rd.malloc && rd.malloc.mused, gl_textures: g.textures, gl_buffers: g.buffers, pss: r.pss }));
})().catch((e) => { console.error(e); process.exit(1); });
