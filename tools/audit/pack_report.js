#!/usr/bin/env node
// What the page downloads, and what is in the game pack. Usage:
//   node tools/audit/pack_report.js [--csv=docs/audit/memory_download.csv] [--pack=game_xxx.wasm]
// Reads the files the page fetches (index.html, index.js, index.png, the three engine parts, the two audio worklets, the pack)
// from the repo root, and compresses each as a host might serve it: gzip level 6 (the usual server default) and 9, brotli
// quality 5 (a typical on-the-fly setting) and 11 (best, as a static pre-compressed file). Then it opens the pack (the format
// tools/build.py writes) and breaks it down by what the files are, compressing each file on its own and the pack as one stream.
// Nothing is fetched from the host: whether it compresses, and with what, could not be checked from this machine.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.resolve(__dirname, '..', '..');
const args = Object.fromEntries(process.argv.slice(2).map((a) => { const m = /^--([a-z]+)=(.*)$/.exec(a); return m ? [m[1], m[2]] : [a, true]; }));

const gz = (b, level) => zlib.gzipSync(b, { level }).length;
const br = (b, q) => zlib.brotliCompressSync(b, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: q, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: b.length, [zlib.constants.BROTLI_PARAM_LGWIN]: 24 } }).length;
const mb = (n) => (n / 1048576).toFixed(2);

function sizes(b) { return { raw: b.length, gz6: gz(b, 6), gz9: gz(b, 9), br5: br(b, 5), br11: br(b, 11) }; }

// ---- the files the page fetches
const packName = args.pack || fs.readdirSync(ROOT).find((f) => /^game_[0-9a-f]{10}\.wasm$/.test(f));
const files = ['index.html', 'index.js', 'index.png', 'part0.wasm', 'part1.wasm', 'part2.wasm', 'index.audio.worklet.js', 'index.audio.position.worklet.js', packName];
const rows = [];
let engine = Buffer.alloc(0);
for (const f of files) {
  const b = fs.readFileSync(path.join(ROOT, f));
  if (/^part\d\.wasm$/.test(f)) engine = Buffer.concat([engine, b]);
  rows.push({ group: 'download', name: f, files: 1, ...sizes(b) });
  console.log(`${f.padEnd(34)} raw ${mb(b.length).padStart(7)} MB   gzip6 ${mb(rows[rows.length - 1].gz6).padStart(7)}   gzip9 ${mb(rows[rows.length - 1].gz9).padStart(7)}   br5 ${mb(rows[rows.length - 1].br5).padStart(7)}   br11 ${mb(rows[rows.length - 1].br11).padStart(7)}`);
}
rows.push({ group: 'download', name: 'engine as one stream (part0+1+2)', files: 1, ...sizes(engine) });
const tot = (key) => rows.filter((r) => r.group === 'download' && !r.name.startsWith('engine as one')).reduce((a, r) => a + r[key], 0);
rows.push({ group: 'download', name: 'TOTAL fetched (parts as served)', files: files.length, raw: tot('raw'), gz6: tot('gz6'), gz9: tot('gz9'), br5: tot('br5'), br11: tot('br11') });
const t = rows[rows.length - 1];
console.log(`TOTAL                              raw ${mb(t.raw).padStart(7)} MB   gzip6 ${mb(t.gz6).padStart(7)}   gzip9 ${mb(t.gz9).padStart(7)}   br5 ${mb(t.br5).padStart(7)}   br11 ${mb(t.br11).padStart(7)}`);

// ---- the pack
const pack = fs.readFileSync(path.join(ROOT, packName));
let p = 4;
const u32 = () => { const v = pack.readUInt32LE(p); p += 4; return v; };
const u64 = () => { const v = Number(pack.readBigUInt64LE(p)); p += 8; return v; };
p = 4; u32(); u32(); u32(); u32(); u32(); const base = u64(); p += 64;
const n = u32();
const entries = [];
for (let i = 0; i < n; i++) {
  const len = u32();
  const name = pack.toString('utf8', p, p + len).replace(/\0+$/, '');
  p += len;
  const off = u64(), size = u64();
  p += 16 + 4;
  entries.push({ name, off: base + off, size });
}
function kind(name) {
  if (name.startsWith('scripts/') && name.endsWith('.gd')) return 'scripts (.gd source)';
  if (name.startsWith('.godot/imported/') && name.endsWith('.ctex')) return 'textures (imported .ctex)';
  if (/\.(sample|oggvorbisstr|mp3str|wav|ogg)$/.test(name) || (name.startsWith('.godot/imported/') && /\.(sample|oggvorbisstr|mp3str)$/.test(name))) return 'audio';
  if (name.startsWith('.godot/imported/') && /\.fontdata$/.test(name)) return 'font';
  if (name.startsWith('.godot/exported/')) return 'scenes (packed .scn)';
  if (name.endsWith('.tscn.remap') || name.endsWith('.tscn')) return 'scenes (remap / text)';
  if (name.endsWith('.import') || name.endsWith('.remap')) return 'import remaps';
  if (name.startsWith('assets/')) return 'assets (other)';
  if (name === 'project.godot' || name.startsWith('.godot/')) return 'project and engine caches';
  return 'other';
}
const groups = {};
for (const e of entries) {
  const k = kind(e.name);
  const data = pack.subarray(e.off, e.off + e.size);
  const g = groups[k] || (groups[k] = { files: 0, raw: 0, gz6: 0, gz9: 0, br5: 0, br11: 0, list: [] });
  g.files++; g.raw += e.size; g.gz6 += gz(data, 6); g.gz9 += gz(data, 9); g.br5 += br(data, 5); g.br11 += br(data, 11); g.list.push([e.name, e.size]);
}
const overhead = pack.length - entries.reduce((a, e) => a + e.size, 0);
console.log(`\nPACK ${packName}: ${pack.length} bytes, ${entries.length} files, header/directory/alignment ${overhead} bytes`);
const order = Object.entries(groups).sort((a, b) => b[1].raw - a[1].raw);
for (const [k, g] of order) {
  rows.push({ group: 'pack', name: k, files: g.files, raw: g.raw, gz6: g.gz6, gz9: g.gz9, br5: g.br5, br11: g.br11 });
  console.log(`  ${k.padEnd(30)} ${String(g.files).padStart(3)} files  raw ${mb(g.raw).padStart(6)} MB  gzip9 ${mb(g.gz9).padStart(6)}  br11 ${mb(g.br11).padStart(6)}`);
}
rows.push({ group: 'pack', name: 'header, directory, 16-byte alignment', files: 0, raw: overhead, gz6: '', gz9: '', br5: '', br11: '' });
// individual big files
console.log('\nlargest files in the pack:');
for (const e of [...entries].sort((a, b) => b.size - a.size).slice(0, 14)) console.log(`  ${String(e.size).padStart(9)}  ${e.name}`);
const tex = entries.filter((e) => kind(e.name).startsWith('textures'));
for (const e of tex) rows.push({ group: 'pack_file', name: e.name, files: 1, raw: e.size, gz6: gz(pack.subarray(e.off, e.off + e.size), 6), gz9: '', br5: '', br11: '' });
const scr = entries.filter((e) => kind(e.name).startsWith('scripts')).sort((a, b) => b.size - a.size).slice(0, 6);
for (const e of scr) rows.push({ group: 'pack_file', name: e.name, files: 1, raw: e.size, gz6: gz(pack.subarray(e.off, e.off + e.size), 6), gz9: '', br5: '', br11: '' });
rows.push({ group: 'pack', name: 'whole pack as one stream', files: entries.length, ...sizes(pack) });
const w = rows[rows.length - 1];
console.log(`\nwhole pack as one stream: raw ${mb(w.raw)} MB  gzip6 ${mb(w.gz6)}  gzip9 ${mb(w.gz9)}  br5 ${mb(w.br5)}  br11 ${mb(w.br11)}`);
console.log('(texture files are already compressed lossless/ctex: see their gzip ratio in the csv)');

const out = args.csv || path.join(ROOT, 'docs/audit/memory_download.csv');
fs.writeFileSync(out, 'group,name,files,raw_bytes,gzip6_bytes,gzip9_bytes,brotli5_bytes,brotli11_bytes\n' + rows.map((r) => [r.group, JSON.stringify(r.name), r.files, r.raw, r.gz6, r.gz9, r.br5, r.br11].join(',')).join('\n') + '\n');
console.log('wrote ' + out);
