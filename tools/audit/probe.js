#!/usr/bin/env node
// One page, one reading. Usage:
//   node tools/audit/probe.js --site=DIR [--args="--perflog --at=0,34"] [--viewport=817x645] [--dpr=1] [--quality=full|safe]
//        [--until=stable|line:REGEX|secs:N] [--settle=S] [--max=S] [--json]
// DIR is the repo root (default) or a scratch site from tools/audit/site.py. Prints one summary block; --json prints the whole result.
// "stable" waits for three PERFLOG lines with the same chunk count (the land has stopped building), then `settle` more seconds.
const { runPage, ROOT } = require('./lib.js');

const mb = (b) => (b == null ? '-' : (b / 1048576).toFixed(1));

function untilFn(spec) {
  if (spec === 'stable') return (lines, rows) => rows.length >= 4 && rows.slice(-3).every((r) => r.chunks === rows[rows.length - 1].chunks && r.chunks > 0);
  if (spec.startsWith('line:')) { const re = new RegExp(spec.slice(5)); return (lines) => lines.some((l) => re.test(l)); }
  if (spec.startsWith('secs:')) { const t0 = Date.now(); const s = Number(spec.slice(5)) * 1000; return () => Date.now() - t0 > s; }
  throw new Error('bad --until');
}

function summarize(r) {
  const out = [];
  const last = r.rows.length ? r.rows[r.rows.length - 1] : null;
  const rd = r.reading || {};
  const g = rd.gl || {};
  const bufs = g.buffers || {};
  const bsum = Object.values(bufs).reduce((a, b) => a + b, 0);
  out.push(`ok=${r.ok} secs=${(r.secs || 0).toFixed(0)} errors=${r.errors.length}${r.errors.length ? ' ' + r.errors[0] : ''}`);
  if (last) out.push(`godot: tex ${mb(last.tex)} MB  vid ${mb(last.vid)}  buf ${mb(last.buf)}  heap(js) ${mb(last.heap)}  draw ${last.draw} obj ${last.obj} prim ${last.prim} nodes ${last.nodes}`);
  out.push(`page: heap ${mb(rd.heap)} MB  malloc used ${mb(rd.malloc && rd.malloc.mused)}  textures(by calls) ${mb(g.textures)} (${g.texture_count})  renderbuffers ${mb(g.renderbuffers)}  buffers ${mb(bsum)} (${g.buffer_count}) ${JSON.stringify(Object.fromEntries(Object.entries(bufs).map(([k, v]) => [k, +mb(v)])))}`);
  out.push(`audio: ${mb(rd.audio && rd.audio.bytes)} MB in ${rd.audio && rd.audio.n} buffers   js heap ${rd.js ? mb(rd.js[0]) : '-'} MB   canvas ${JSON.stringify(rd.canvas)} dpr ${rd.dpr}`);
  out.push(`gl: programs ${g.programs}  links ${g.links}  link-wait ${(g.paramMs || 0).toFixed(0)} ms (compile ${(g.compileMs || 0).toFixed(0)}, link ${(g.linkMs || 0).toFixed(0)})`);
  out.push(`pss: ${Object.entries(r.pss || {}).map(([k, v]) => `${k} ${mb(v)}`).join('  ')}`);
  return out.join('\n');
}

(async () => {
  const o = { site: ROOT, args: '', viewport: '817x645', dpr: 1, quality: '', until: 'secs:20', settle: 0, max: 120 };
  let json = false;
  for (const a of process.argv.slice(2)) {
    const m = /^--([a-z]+)=(.*)$/s.exec(a);
    if (a === '--json') json = true;
    else if (m) o[m[1]] = m[2];
    else { console.error('bad arg ' + a); process.exit(2); }
  }
  const r = await runPage({
    site: o.site, args: (o.args || '').split(/\s+/).filter(Boolean), viewport: o.viewport, dpr: Number(o.dpr), quality: o.quality,
    until: untilFn(o.until), settleS: Number(o.settle), maxSeconds: Number(o.max),
  });
  if (json) console.log(JSON.stringify({ ...r, lines: undefined, clog: undefined }, null, 1));
  else console.log(summarize(r));
  if (!r.ok) console.log('LAST LINES:\n' + r.lines.slice(-8).join('\n'));
})().catch((e) => { console.error(e); process.exit(1); });
