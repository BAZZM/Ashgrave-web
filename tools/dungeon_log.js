#!/usr/bin/env node
// The balance log of the dungeon halls (docs/DUNGEONS.md, "Balance logs: how to read them"): the hall robot plays a hall
// as several players, several times each, and what it prints becomes a table with a verdict against the design's targets.
//
//   node tools/dungeon_log.js                                   every hall that has an entrance for players (or --hall)
//   node tools/dungeon_log.js --hall=still_water,paper_keep --models=perfect,average,new --seeds=5
//   node tools/dungeon_log.js --paste run.txt                   a person's COPY RUN LOG, as the same table
//   node tools/dungeon_log.js --paste run.txt --raw logs/halls/2026-12-22-still_water.json     beside a robot matrix
//
// Options (`--x=y` or `--x y`):
//   --hall a,b        hall ids of game/data/dungeons.json
//   --models a,b      perfect, good, average, new (dungeon_bot.gd MODELS); default perfect,average,new
//   --seeds N         runs of each player, seeds 1 to N; default 3
//   --level N         the hero's level; default the hall's own (`level`)
//   --time-scale N    the hall's clock between fights, times real time; default 4. It costs no honesty: the clock runs in
//                     steps of 0.05 s whatever the frame rate. In a fight the robot slows the game to the frame rate.
//   --tick            fights on the tick clock (--combat=tick): quicker, the same for a seed, but not quite the live rules
//   --args "..."      more game arguments
//   --jobs N          runs at once; default 1. More than the machine carries makes long frames (see "slow frames")
//   --timeout S       real seconds before a run is given up; default 1800
//   --out DIR         default logs/halls: <date>-<hall>.json (raw) and <date>-<hall>.md (the tables)
//   --copy DIR        a second place for both files; default /mnt/project-files/dungeons/logs/ when that mount is there, `--copy none` for no copy
//   --raw FILE        do not run: make the tables again from a raw file (with --paste: beside it)
//   --paste FILE      add a person's copied log
//
// Exit 0 when every run came to its end (cleared or failed by the robot's own word), 1 when one did not.
const fs = require('fs');
const path = require('path');

const MODELS = ['perfect', 'good', 'average', 'new'];
const PROJECT = '/mnt/project-files/';
// The design's targets (docs/DUNGEONS.md, "Balance logs (the other kind)"), with the slack a verdict allows.
const TARGET = { room: [60, 180], hall: [900, 1500], taught: [0.7, 0.15], twist: [0.4, 0.15], flasks: 1 };
// Pieces with nothing to fail: no pass rate asked of them.
const FIXTURES = ['lever', 'plate'];
// Data of a piece that is no knob.
const NOT_KNOBS = ['id', 'type', 'room', 'pos', 'y', 'yaw', 'label', 'height', 'role', 'side', 'opens_on', 'hint', 'look'];

// ---------------------------------------------------------------- reading lines

const kv = (text) => Object.fromEntries([...text.matchAll(/(\w+)=(\S+)/g)].map((m) => [m[1], m[2]]));
const num = (v) => (v !== undefined && v !== '' && Number.isFinite(Number(v)) ? Number(v) : undefined);

function parsePieces(text) {
  if (!text || text === '-') return [];
  return text.split(',').map((p) => { const [id, type, fails, ok, t] = p.split('/'); return { id, type, fails: Number(fails), ok: ok === '1', t: Number(t) }; });
}

function parseRow(o) {
  const row = { room: o.room, laws: o.laws && o.laws !== '-' ? o.laws.split(',') : [], pieces: parsePieces(o.pieces) };
  for (const k of ['floor', 't', 'dmg', 'falls', 'tries', 'flasks', 'duels', 'lost', 'hp']) row[k] = num(o[k]) || 0;
  return row;
}

// Everything one run of the robot printed.
function parseRun(lines) {
  const run = { rows: [], pieces: [], events: [], trail: [], retries: 0, hits: 0, slow: 0, worstFrame: 0, done: false, ok: false, why: '', t: 0 };
  for (const l of lines) {
    let m;
    if ((m = /^HALL room=\S+ /.exec(l))) run.rows.push(parseRow(kv(l)));
    else if (/^HALL piece=/.test(l)) run.pieces.push(kv(l));
    else if (/^HALL BOT /.test(l)) { const o = kv(l); run.level = num(o.level); run.hp = num(o.hp); run.gear = o.gear; }
    else if ((m = /^HALL DONE \S+ t=(\d+) draws=(\d+)/.exec(l))) { run.done = run.ok = true; run.t = Number(m[1]); run.draws = Number(m[2]); }
    else if ((m = /^HALL FAILED (.*)/.exec(l))) { run.done = true; run.why = m[1]; }
    else if ((m = /^HALL TRAIL (.*)/.exec(l))) run.trail.push(m[1]);
    else if (/^HALL RETRY /.test(l)) run.retries += 1;
    else if ((m = /^HALL CLEAR .*seals=(\S*)/.exec(l))) run.seals = m[1];
    else if ((m = /^HURT .*frame_ms=(\d+)/.exec(l))) {
      // How long the frame was that a blow landed in (game time): a long one may have stepped over the parry.
      run.hits += 1; run.worstFrame = Math.max(run.worstFrame, Number(m[1])); if (Number(m[1]) > 160) run.slow += 1;
    }
  }
  if (!run.t) run.t = run.rows.reduce((a, r) => a + r.t, 0);
  return run;
}

// A person's COPY RUN LOG (dungeon_log.gd block()): any number of runs, each a head line, the column names and its rows.
function parsePaste(text) {
  const runs = [];
  let cur = null; let cols = null;
  for (const raw of text.split(/\r?\n/)) {
    const l = raw.replace(/^[\s>`]+|[\s`]+$/g, '');
    const m = /^HALL LOG (\S+) (.*)/.exec(l);
    if (m) {
      const o = kv(m[2]);
      cur = { hall: m[1], model: 'human', seed: runs.length + 1, rows: [], pieces: [], done: true, ok: o.cleared === '1', why: o.cleared === '1' ? '' : 'not cleared yet', t: num(o.t) || 0, level: num(o.level), hp: num(o.hp), day: o.day, build: o.build };
      runs.push(cur); cols = null;
    } else if (cur && /^floor\s+room\s/.test(l)) cols = l.split(/\s+/);
    else if (cur && cols && l) {
      const cells = l.split(/\s+/);
      if (!/^\d+$/.test(cells[0]) || cells.length < 7) { cols = null; continue; }
      const o = Object.fromEntries(cols.map((c, i) => [c, cells[i]]));
      o.hp = cur.hp;
      cur.rows.push(parseRow(o));
    }
  }
  return runs;
}

// ---------------------------------------------------------------- the hall as its data has it

function hallInfo(id) {
  const root = path.resolve(__dirname, '..');
  const halls = JSON.parse(fs.readFileSync(path.join(root, 'game', 'data', 'dungeons.json'), 'utf8')).halls;
  const hall = halls[id];
  if (!hall) return null;
  const info = { id, name: hall.name, level: hall.level || 1, rooms: {}, order: [], pieces: {} };
  const byType = {};
  hall.floors.forEach((f, n) => {
    for (const r of f.rooms) { info.rooms[`${n + 1}:${r.id}`] = { floor: n + 1, room: r.id, y: r.y || 0, foes: [], pieces: [], data: r }; info.order.push(`${n + 1}:${r.id}`); }
    for (const e of f.ents || []) { const r = info.rooms[`${n + 1}:${e.room}`]; if (r && e.type === 'foe') r.foes.push(e); }
    for (const p of f.pieces || []) {
      const r = info.rooms[`${n + 1}:${p.room}`];
      if (r) r.pieces.push(p);
      info.pieces[p.id] = { ...p, floor: n + 1 };
      if (!FIXTURES.includes(p.type)) (byType[p.type] = byType[p.type] || []).push(p.id);
    }
  });
  // The part a piece plays: its own `role` ("taught", "twist", "test", "free") or its place among the pieces of its type:
  // the first is the taught one, the last the twist, any between are tests. A lone one is taught.
  for (const p of Object.values(info.pieces)) {
    const same = byType[p.type] || [];
    p.part = p.role || (FIXTURES.includes(p.type) ? 'free' : same.indexOf(p.id) === 0 ? 'taught' : same.indexOf(p.id) === same.length - 1 ? 'twist' : 'test');
  }
  info.free = hall;
  return info;
}

function knobs(p) {
  return Object.entries(p || {}).filter(([k, v]) => !NOT_KNOBS.includes(k) && k !== 'part' && k !== 'floor' && k !== 'free' && !['object', 'boolean'].includes(typeof v)).map(([k, v]) => `${k} ${v}`);
}

// ---------------------------------------------------------------- numbers

const median = (a) => { if (!a.length) return NaN; const s = [...a].sort((x, y) => x - y); const m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2; };
const n0 = (x) => (Number.isFinite(x) ? String(Math.round(x * 10) / 10).replace(/\.0$/, '') : '-');
const time = (s) => (Number.isFinite(s) ? `${Math.floor(Math.round(s) / 60)}:${String(Math.round(s) % 60).padStart(2, '0')}` : '-');
const mw = (a, f = n0) => (a.length ? `${f(median(a))} / ${f(Math.max(...a))}` : '-');
const table = (head, rows) => [`| ${head.join(' | ')} |`, `|${head.map(() => '---').join('|')}|`, ...rows.map((r) => `| ${r.join(' | ')} |`)].join('\n');

// The player a verdict is about: people if there are any, else the average robot, else what there is.
function judgeOf(models) { return ['human', 'average', 'good', 'new', 'perfect'].find((m) => models.includes(m)); }

function roomVerdict(info, key, rows) {
  const room = info && info.rooms[key];
  const out = [];
  if (!rows.length) return 'not entered';
  const t = median(rows.map((r) => r.t));
  const foes = room ? room.foes.length : rows.some((r) => r.duels) ? 1 : 0;
  const work = room ? room.pieces.filter((p) => !FIXTURES.includes(p.type)) : rows[0].pieces;
  const what = [...work.map((p) => `${p.id}${room && knobs(p).length ? ` (${knobs(p).join(', ')})` : ''}`), ...(room ? room.foes.map((f) => `${f.id} (${f.kind}, hp ${f.hp || 1}, dmg ${f.dmg || 1})`) : [])];
  const under = room && room.y < 0;
  if (t > TARGET.room[1]) out.push(`LONG (over ${TARGET.room[1] / 60} min): ease or shorten ${what.join('; ') || 'the way through'}`);
  // A way through, an under-floor and a room that was only looked into have no least time.
  else if (t < TARGET.room[0] && (work.length || foes) && !under) out.push(`SHORT (under ${TARGET.room[0] / 60} min): more to do, or harder ${what.join('; ')}`);
  const lost = rows.reduce((a, r) => a + r.lost, 0) / rows.length;
  if (lost >= 1) out.push(`DEADLY (${n0(lost)} fights lost a run): hp or dmg of ${room ? room.foes.map((f) => f.id).join(', ') || 'its foes' : 'its foes'} down${rows[0].laws.length ? `, or the law (${rows[0].laws.join(', ')})` : ''}`);
  const falls = median(rows.map((r) => r.falls));
  if (falls >= 3) out.push(`SLIPPERY (${n0(falls)} falls): ${work.map((p) => p.id).join(', ') || 'gaps and beam widths'}`);
  return out.join('. ') || 'ok';
}

// Pass rate of the first try, over the runs that came to grips with the piece.
function firstTry(recs) { return recs.length ? recs.filter((p) => p.ok && p.fails === 0).length / recs.length : NaN; }

function pieceVerdict(def, recs) {
  if (!recs.length) return 'not tried';
  const part = def ? def.part : 'taught';
  const rate = firstTry(recs);
  const turn = def && knobs(def).length ? knobs(def).join(', ') : 'its numbers (none in its data: the defaults in its script)';
  const unsolved = recs.filter((p) => !p.ok).length;
  const out = [];
  if (part !== 'free') {
    const [want, slack] = part === 'twist' ? TARGET.twist : part === 'taught' ? TARGET.taught : [(TARGET.taught[0] + TARGET.twist[0]) / 2, 0.3];
    const few = recs.length < 5 ? ' (few runs: ask for more seeds)' : '';
    if (rate < want - slack) out.push(`TOO HARD for ${part === 'taught' ? 'a taught one' : `a ${part}`} (want ${Math.round(want * 100)}%): ease ${turn}${few}`);
    else if (rate > want + slack) out.push(`TOO EASY for ${part === 'taught' ? 'a taught one' : `a ${part}`} (want ${Math.round(want * 100)}%): tighten ${turn}${few}`);
  }
  if (unsolved) out.push(`left unsolved in ${unsolved} of ${recs.length}`);
  return out.join('. ') || 'ok';
}

// What a piece printed, key by key: "margin -12 [-140..88]" (median, least, most), and "why: late x3, early x1" for the words.
// `try` and `ok` have columns of their own.
function pieceNumbers(lines) {
  const vals = {}; const words = {};
  for (const o of lines) for (const [k, v] of Object.entries(o)) {
    if (['piece', 'type', 'try', 'tries', 'ok', 'first', 'press', 'at', 'n'].includes(k)) continue;
    const list = v.split(',').map((x) => num(x.replace(/^[a-z]+:/, '')));  // "ms=40,-12,85" is three readings, and so is "ms=ok:40,late:-12,ok:85"
    if (list.every((x) => x !== undefined)) (vals[k] = vals[k] || []).push(...list);
    else if (['why', 'result', 'grade', 'src'].includes(k)) { words[k] = words[k] || {}; words[k][v] = (words[k][v] || 0) + 1; }
  }
  const parts = Object.entries(vals).map(([k, a]) => { const lo = Math.min(...a); const hi = Math.max(...a); return lo === hi ? `${k} ${n0(lo)}` : `${k} ${n0(median(a))} [${n0(lo)}..${n0(hi)}]`; });
  for (const [k, c] of Object.entries(words)) parts.push(`${k}: ${Object.entries(c).sort((a, b) => b[1] - a[1]).map(([w, n]) => `${w} x${n}`).join(', ')}`);
  return parts.join('; ') || '-';
}

// ---------------------------------------------------------------- the tables

function report(id, runs, meta = {}) {
  const info = hallInfo(id);
  const models = ['human', ...MODELS].filter((m) => runs.some((r) => r.model === m));
  const of = (m) => runs.filter((r) => r.model === m);
  const judge = judgeOf(models);
  const out = [`# ${info ? info.name : id} (\`${id}\`)`, ''];
  const lv = [...new Set(runs.map((r) => r.level).filter(Boolean))];
  out.push(`${meta.date || new Date().toISOString().slice(0, 10)}${meta.commit ? `, ${meta.commit}` : ''}. ${models.map((m) => `${of(m).length} ${m}`).join(', ')} run(s); hero level ${lv.join(', ') || '?'}, hall level ${info ? info.level : '?'}. Figures are median / worst; the verdict is about the **${judge}** player.`);
  if (judge === 'average') out.push('Robot times are the least a player needs: it knows the way. Read SHORT as "check with a person", LONG as true.');
  out.push('');

  // Totals.
  const totals = models.map((m) => {
    const all = of(m); const ok = all.filter((r) => r.ok);
    const ts = ok.map((r) => r.t);
    const sum = (k) => all.map((r) => r.rows.reduce((a, x) => a + x[k], 0));
    const v = [];
    if (m === judge) {
      if (ts.length && median(ts) < TARGET.hall[0]) v.push('SHORT (want 15 to 25 min)');
      if (ts.length && median(ts) > TARGET.hall[1]) v.push('LONG (want 15 to 25 min)');
    }
    if (ok.length < all.length && m !== 'human') v.push(`${all.length - ok.length} NOT CLEARED`);
    return [m, `${ok.length}/${all.length}`, mw(ts, time), mw(sum('dmg')), mw(sum('falls')), mw(all.map((r) => r.rows.reduce((a, x) => a + Math.max(x.tries - 1, 0), 0))), mw(sum('flasks')), mw(sum('duels')), mw(sum('lost')), v.join('. ') || (m === judge ? 'ok' : '')];
  });
  out.push('## The hall', '', table(['player', 'cleared', 'time', 'damage', 'falls', 'failed tries', 'flasks', 'fights', 'fights lost', 'verdict'], totals), '');

  // Flasks and time by floor.
  const floors = [...new Set(runs.flatMap((r) => r.rows.map((x) => x.floor)))].sort();
  const rowsF = [];
  for (const f of floors) for (const m of models) {
    const all = of(m).map((r) => r.rows.filter((x) => x.floor === f)).filter((a) => a.length);
    if (!all.length) continue;
    const sum = (k) => all.map((a) => a.reduce((s, x) => s + x[k], 0));
    const fl = median(sum('flasks'));
    const foes = info ? info.order.filter((k) => k.startsWith(`${f}:`)).flatMap((k) => info.rooms[k].foes.map((e) => e.id)) : [];
    rowsF.push([f, m, mw(sum('t'), time), mw(sum('dmg')), mw(sum('falls')), mw(sum('flasks')), mw(sum('lost')), m !== judge ? '' : fl > TARGET.flasks ? `THIRSTY (want ${TARGET.flasks} flask at most): dmg of ${foes.join(', ') || 'its foes'} down, or \`fall_hurt\`` : 'ok']);
  }
  out.push('## Floors', '', table(['floor', 'player', 'time', 'damage', 'falls', 'flasks', 'fights lost', 'verdict'], rowsF), '');

  // Rooms.
  const seen = [...new Set(runs.flatMap((r) => r.rows.map((x) => `${x.floor}:${x.room}`)))];
  const keys = info ? [...info.order, ...seen.filter((k) => !info.order.includes(k))] : seen;
  const rowsR = [];
  for (const k of keys) for (const m of models) {
    const rows = of(m).flatMap((r) => r.rows.filter((x) => `${x.floor}:${x.room}` === k));
    if (!rows.length) { if (m === judge) rowsR.push([k.replace(':', ' '), m, '-', '-', '-', '-', '-', '-', '-', 'not entered']); continue; }
    const share = rows[0].hp ? ` (${Math.round((median(rows.map((r) => r.dmg)) / rows[0].hp) * 100)}%)` : '';
    rowsR.push([k.replace(':', ' '), m, mw(rows.map((r) => r.t), time), mw(rows.map((r) => r.dmg)) + share, mw(rows.map((r) => r.falls)), mw(rows.map((r) => r.tries)), mw(rows.map((r) => r.flasks)), mw(rows.map((r) => r.lost)),
      rows[0].laws.join(', ') || '-', m === judge ? roomVerdict(info, k, rows) : '']);
  }
  out.push('## Rooms', '', table(['room', 'player', 'time', 'damage (of health)', 'falls', 'tries', 'flasks', 'fights lost', 'laws', 'verdict'], rowsR), '');

  // Pieces.
  const pids = [...new Set([...(info ? Object.keys(info.pieces) : []), ...runs.flatMap((r) => r.rows.flatMap((x) => x.pieces.map((p) => p.id)))])];
  const rowsP = [];
  for (const pid of pids) for (const m of models) {
    const def = info && info.pieces[pid];
    const recs = of(m).flatMap((r) => r.rows.flatMap((x) => x.pieces.filter((p) => p.id === pid)));
    const lines = of(m).flatMap((r) => (r.pieces || []).filter((o) => o.piece === pid));
    if (!recs.length && !lines.length && m !== judge) continue;
    const type = def ? def.type : (recs[0] || {}).type || (lines[0] || {}).type || '?';
    rowsP.push([pid, type, def ? def.part : '?', m, recs.length, recs.length ? `${Math.round(firstTry(recs) * 100)}%` : '-', mw(recs.map((p) => p.fails)), mw(recs.filter((p) => p.ok && p.t >= 0).map((p) => p.t), time), pieceNumbers(lines), m === judge ? pieceVerdict(def, recs) : '']);
  }
  if (rowsP.length) out.push('## Pieces', '', table(['piece', 'type', 'part', 'player', 'runs', 'first try', 'fails', 'solved after', 'its numbers: median [least..most]', 'verdict'], rowsP), '');

  // What went wrong, and how far to trust the fights.
  const bad = runs.filter((r) => !r.ok && r.model !== 'human');
  if (bad.length) out.push('## Runs that did not clear', '', ...bad.map((r) => `- ${r.model} seed ${r.seed}: ${r.why || 'no last line'}${r.trail && r.trail.length ? `\n  - trail: ${r.trail.slice(-6).map((t) => `\`${t}\``).join(', ')}` : ''}`), '');
  const bots = runs.filter((r) => r.model !== 'human');
  if (bots.length) {
    const hits = bots.reduce((a, r) => a + (r.hits || 0), 0); const slow = bots.reduce((a, r) => a + (r.slow || 0), 0);
    out.push(`Timing: ${hits} blows landed on the robots, ${slow} of them in a frame longer than 0.16 s of the game (it may have stepped over the parry)${slow > hits * 0.1 ? ': **too many, read the damage as too high** and run with fewer jobs' : ''}. Retries for want of progress: ${bots.reduce((a, r) => a + (r.retries || 0), 0)}. Script errors: ${bots.reduce((a, r) => a + (r.errors || []).length, 0)}.`, '');
  }
  return out.join('\n');
}

// ---------------------------------------------------------------- running

function readOptions(argv) {
  const o = { hall: '', models: 'perfect,average,new', seeds: 3, level: 0, timeScale: 4, tick: false, args: '', jobs: 1, timeout: 1800, out: path.join(path.resolve(__dirname, '..'), 'logs', 'halls'), copy: '', raw: '', paste: '' };
  const names = { '--hall': 'hall', '--models': 'models', '--seeds': 'seeds', '--level': 'level', '--time-scale': 'timeScale', '--args': 'args', '--jobs': 'jobs', '--timeout': 'timeout', '--out': 'out', '--copy': 'copy', '--raw': 'raw', '--paste': 'paste' };
  for (let i = 0; i < argv.length; i++) {
    const eq = argv[i].indexOf('=');
    const name = eq > 0 ? argv[i].slice(0, eq) : argv[i];
    if (name === '--tick') { o.tick = true; continue; }
    if (!names[name]) throw new Error(`unknown option ${argv[i]}; see the head of tools/dungeon_log.js`);
    const v = eq > 0 ? argv[i].slice(eq + 1) : argv[++i];
    if (v === undefined) throw new Error(`${name} wants a value`);
    o[names[name]] = typeof o[names[name]] === 'number' ? Number(v) : v;
  }
  for (const m of o.models.split(',')) if (!MODELS.includes(m)) throw new Error(`no player called ${m}: ${MODELS.join(', ')}`);
  return o;
}

async function oneRun(K, base, id, model, seed, o) {
  const relay = await K.startRelay();
  const c = new K.Client(`${id} ${model} ${seed}`);
  c.stopRe = /^HALL (DONE|FAILED)/;
  const t0 = Date.now();
  const args = ['--autoplay=dungeon', `--hall=${id}`, `--hall-level=${o.level || 'own'}`, `--hall-bot=${model}`, `--seed=${seed}`, `--hall-time=${o.timeScale}`,
    ...(o.tick ? ['--combat=tick', `--tickseed=${seed}`] : []), ...o.args.split(/\s+/).filter(Boolean)];
  try {
    await c.start(base, args, [relay.url]);
    // A script error does not end the run: it is counted, and the hall may still be cleared.
    while (!c.done && Date.now() - t0 < o.timeout * 1000 && !c.errors.some((e) => /crashed/.test(e))) await K.sleep(250);
    if (c.done) await K.sleep(200);
  } finally {
    await c.close();
    await relay.close().catch(() => {});
  }
  const run = { hall: id, model, seed, args, wall: Math.round((Date.now() - t0) / 1000), errors: c.errors.slice(0, 10), ...parseRun(c.lines) };
  if (!run.done) {
    run.why = `no HALL DONE or FAILED within ${run.wall}s; last: ${c.lines.filter((l) => /^HALL|^RESULT|^HURT/.test(l)).slice(-1)[0] || 'nothing'}`;
    run.trail = c.lines.filter((l) => /^HALL/.test(l)).slice(-10);
  }
  return run;
}

async function matrix(id, o) {
  const K = require('./check.js');
  await K.loadRelayPackages();
  const page = await K.startStatic();
  const todo = [];
  for (let s = 1; s <= o.seeds; s++) for (const m of o.models.split(',')) todo.push([m, s]);
  const runs = [];
  let next = 0;
  try {
    await Promise.all(Array.from({ length: Math.min(o.jobs, todo.length) }, async () => {
      while (next < todo.length) {
        const [m, s] = todo[next++];
        const r = await oneRun(K, page.url, id, m, s, o);
        runs.push(r);
        console.error(`${id} ${m} seed ${s}: ${r.ok ? `cleared in ${time(r.t)}` : `NOT CLEARED: ${r.why}`} (${r.wall}s real)${r.errors.length ? ` ERROR ${r.errors[0]}` : ''}`);
      }
    }));
  } finally { page.close(); }
  return runs.sort((a, b) => MODELS.indexOf(a.model) - MODELS.indexOf(b.model) || a.seed - b.seed);
}

function commit() {
  try { return require('child_process').execSync('git rev-parse --short HEAD', { cwd: __dirname, stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim(); } catch (e) { return ''; }
}

function write(o, id, raw, md) {
  const places = [o.out];
  if (o.copy !== 'none') {
    if (o.copy) places.push(o.copy);
    else if (fs.existsSync(PROJECT)) places.push(`${PROJECT}dungeons/logs/`);
  }
  places.forEach((dir, i) => {
    try {
      fs.mkdirSync(dir, { recursive: true });
      const stem = path.join(dir, `${raw.date}-${id}`);
      fs.writeFileSync(`${stem}.json`, JSON.stringify(raw, null, 1));
      fs.writeFileSync(`${stem}.md`, `${md}\n`);
      console.error(`wrote ${stem}.json and .md`);
    } catch (e) { if (i === 0) throw e; console.error(`no copy in ${dir}: ${e.message}`); }
  });
}

async function main() {
  const o = readOptions(process.argv.slice(2));
  const date = new Date().toISOString().slice(0, 10);
  const people = o.paste ? parsePaste(fs.readFileSync(o.paste, 'utf8')) : [];
  if (o.paste && !people.length) throw new Error(`${o.paste} holds no run: it should have a line beginning "HALL LOG <hall>"`);
  if (o.raw || o.paste) {
    const raw = o.raw ? JSON.parse(fs.readFileSync(o.raw, 'utf8')) : null;
    const ids = [...new Set([...(raw ? [raw.hall] : []), ...people.map((r) => r.hall)])];
    for (const id of ids) {
      const own = raw && raw.hall === id ? raw : null;
      console.log(report(id, [...people.filter((r) => r.hall === id), ...(own ? own.runs : [])], own || { date }));
    }
    return 0;
  }
  const halls = JSON.parse(fs.readFileSync(path.join(path.resolve(__dirname, '..'), 'game', 'data', 'dungeons.json'), 'utf8')).halls;
  const ids = o.hall ? o.hall.split(',') : Object.keys(halls).filter((h) => !(halls[h].entrance || {}).test);
  if (!ids.length) { console.error('no hall for players in dungeons.json yet; name one with --hall'); return 1; }
  for (const id of ids) if (!halls[id]) throw new Error(`no hall called ${id}; there are ${Object.keys(halls).join(', ')}`);
  let bad = 0;
  for (const id of ids) {
    const runs = await matrix(id, o);
    const raw = { hall: id, date, commit: commit(), options: o, runs };
    const md = report(id, runs, raw);
    write(o, id, raw, md);
    console.log(md);
    bad += runs.filter((r) => !r.done).length;
  }
  return bad ? 1 : 0;
}

module.exports = { parseRun, parsePaste, report, hallInfo };
if (require.main === module) main().then((c) => process.exit(c), (e) => { console.error(e.message || e); process.exit(2); });
