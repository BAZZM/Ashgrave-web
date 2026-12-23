#!/usr/bin/env node
// Balance runs of group fights (docs/GROUP_FIGHTS.md): a matrix of parties, hero levels and bot misses, each fight played
// to its end by duel_bot.gd under tick combat with a fixed seed, and the RESULT, GROUP and TICK lines read into a table.
//
//   node tools/group_sim.js [--godot=PATH] [--cells=REGEX] [--seeds=3] [--jobs=N] [--law=gap_min:0.5,...] [--args="..."]
//        [--json=FILE] [--list] [--solo] [--by=REGEX]
//
// --godot=PATH plays the fights in the native engine with no window (tools/get_godot.sh DIR downloads it): about four
//   seconds a fight on one core, so the whole matrix takes some minutes. Without it every fight is a browser client of
//   `check.js --probe`, the build as players get it, at some 25 seconds a fight: pick cells with --cells.
// --solo adds, for each party, its members fought one at a time by the same hero (the sum, as the old queue was).
// Rates are per 10 seconds of the fight's clock. "lost" is the damage taken as a share of the hero's full health: over
// 100% is possible, the bot drinks its flask. Uses the current build (python3 tools/build.py first).
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const opt = { godot: process.env.GODOT || '', cells: '', seeds: 3, jobs: os.cpus().length, law: '', args: '', json: '', list: false, solo: false };
for (const a of process.argv.slice(2)) {
  const m = /^--(\w+)(?:=(.*))?$/s.exec(a);
  if (!m || !(m[1] in opt)) { console.error(`unknown option ${a}`); process.exit(2); }
  opt[m[1]] = m[2] === undefined ? true : m[2];
}

// ---------------------------------------------------------------- the matrix

// What a hero of about that level wears (the ladder of items.json: a tier opens at levels 1, 4, 8, 12, 16).
const kit = (lv) => (lv < 6 ? [] : lv < 14 ? ['wardens_brand', 'watchers_helm'] : ['oathkeeper', 'watchers_helm', 'wardens_plate', 'tower_shield']);
// stage, name, party, its mean level. "archer:keeper" is a keeper with a bow's part, as the tower's lessers take one.
const PARTIES = [
  ['early', 'SS', 'thrall,thrall', 2], ['early', 'SA', 'bandit,poacher', 5], ['early', 'SH', 'thrall,mender', 3],
  ['early', 'SAH', 'bandit,poacher,herbalist', 5], ['early', 'SAA', 'bandit,poacher,poacher', 5], ['early', 'SSH', 'thrall,thrall,mender', 3],
  ['mid', 'SS', 'wight,wight', 8], ['mid', 'SX', 'wight,hexer', 9], ['mid', 'SH', 'brute,bonesetter', 12],
  ['mid', 'SAH', 'wight,poacher,chanter', 8], ['mid', 'SXA', 'wight,hexer,poacher', 8], ['mid', 'SHX', 'wight,chanter,hexer', 9], ['mid', 'SSH', 'brute,brute,bonesetter', 12],
  ['late', 'SS', 'keeper,keeper', 16], ['late', 'SA', 'keeper,archer:keeper', 16], ['late', 'SX', 'keeper,seer', 17], ['late', 'SH', 'keeper,sutra', 16],
  ['late', 'SAH', 'keeper,archer:keeper,sutra', 16], ['late', 'SXA', 'keeper,seer,archer:keeper', 17], ['late', 'SHX', 'keeper,sutra,seer', 17], ['late', 'SSH', 'pyre,pyre,tender', 22],
  ['late', 'four', 'keeper,keeper,seer,sutra', 17],
];
// hero level against the party's, bot misses, healers gone for (`--botheal`): each cell is a party in one of these.
const BOTS = [
  ['level', 0, 0, 0.6], ['level', 0, 0.25, 0.6], ['level', 0, 0.5, 0.6],
  ['under', -5, 0.25, 0.6], ['over', 7, 0.25, 0.6],
];
const cells = [];
for (const [stage, name, party, lv] of PARTIES) {
  for (const [who, by, miss, heal] of BOTS) {
    if (who === 'under' && lv + by < 1) continue;
    cells.push({ stage, name, party, level: lv + by, who, miss, heal });
  }
  if (/H/.test(name) || name === 'four') {
    // The order of killing: never touch the healer until last, or go for it at every chant.
    for (const miss of [0, 0.25, 0.5]) for (const heal of [0, 1]) cells.push({ stage, name, party, level: lv, who: 'level', miss, heal, tag: heal ? 'healer first' : 'healer last' });
  }
}
const idOf = (c) => `${c.stage}-${c.name}-${c.who}-m${Math.round(c.miss * 100)}${c.tag ? `-${c.tag.replace(' ', '-')}` : ''}`;
const chosen = cells.filter((c) => new RegExp(opt.cells).test(idOf(c)));
if (opt.list) { for (const c of chosen) console.log(idOf(c), c.party, `hero ${c.level}`); process.exit(0); }

// ---------------------------------------------------------------- one fight

let pack = '';
if (opt.godot) {
  const wasm = fs.readdirSync(ROOT).find((f) => /^game_\w+\.wasm$/.test(f));
  pack = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'groupsim-')), 'game.pck');
  fs.copyFileSync(path.join(ROOT, wasm), pack);
  process.env.AG_ROBOTS = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^robots_\w+\.wasm$/.test(f)));  // (perf.gd _mount_robots)
  process.on('exit', () => fs.rmSync(path.dirname(pack), { recursive: true, force: true }));
}

function play(args) {
  const cmd = opt.godot
    ? [opt.godot, ['--headless', '--main-pack', pack, '--fixed-fps', '30', '--disable-render-loop', '--', '--figures=kaykit', ...args]]
    : ['node', [path.join(ROOT, 'tools/check.js'), '--probe', args.join(' '), '--until=^DUELEND ', '--timeout=150']];
  return new Promise((resolve) => {
    const p = spawn(cmd[0], cmd[1], { stdio: ['ignore', 'pipe', 'pipe'] });
    let text = '';
    p.stdout.on('data', (b) => { text += b; });
    p.stderr.on('data', () => {});
    const kill = setTimeout(() => p.kill('SIGKILL'), opt.godot ? 90000 : 200000);
    p.on('close', () => { clearTimeout(kill); resolve(text.split('\n').map((l) => l.replace(/^\s*\[probe \d+s\] /, ''))); });
  });
}

const num = (l, key) => Number((new RegExp(`(?:^| )${key}=(-?[\\d.]+)`).exec(l) || [0, 0])[1]);
const pairs = (l, key) => Object.fromEntries(((new RegExp(`(?:^| )${key}=(\\S+)`).exec(l) || ['', ''])[1]).split(',').filter((x) => x.includes(':')).map((x) => x.split(':')).map(([k, v]) => [k, Number(v)]));

function read(lines) {
  const res = lines.find((l) => /^RESULT /.test(l));
  const end = lines.find((l) => /^DUELEND /.test(l));
  if (!res || !end) return null;
  const g = lines.find((l) => /^GROUP /.test(l)) || '';
  const o = { win: /^RESULT win/.test(res), time: num(res, 'time'), hits: num(res, 'hits_taken'), max: num(end, 'max'), taken: 0,
    faced: 0, answered: { parry: 0, perfect: 0, dodge: 0, block: 0, hit: 0, crush: 0 }, kinds: {} };
  const seals = [];
  const hurts = [];
  const dodges = [];
  let last = 0;
  for (const l of lines) {
    const m = /^TICK (\d+) (.*)$/.exec(l);
    if (!m) continue;
    const t = Number(m[1]);
    last = Math.max(last, t);
    let x;
    if ((x = /^hurt ([\d.]+)/.exec(m[2]))) { o.taken += Number(x[1]); hurts.push([t, Number(x[1])]); }
    else if ((x = /^seal (bind|mire|veil)( ends)?/.exec(m[2]))) { if (x[2]) seals[seals.length - 1].to = t; else seals.push({ id: x[1], from: t }); }
    else if (/^dodge /.test(m[2])) dodges.push(t);
  }
  // Time, hits, damage and dodges under each seal, and with none.
  o.under = {};
  for (const id of ['bind', 'mire', 'veil', 'none']) o.under[id] = { n: 0, s: 0, hits: 0, dmg: 0, dodges: 0 };
  for (const s of seals) { const u = o.under[s.id]; u.n++; u.s += ((s.to || last) - s.from) / 10; }
  o.under.none.s = last / 10 - ['bind', 'mire', 'veil'].reduce((a, id) => a + o.under[id].s, 0);
  const at = (t) => (seals.find((s) => t > s.from && t <= (s.to || last)) || { id: 'none' }).id;
  for (const [t, d] of hurts) { o.under[at(t)].hits++; o.under[at(t)].dmg += d; }
  for (const t of dodges) o.under[at(t)].dodges++;
  o.arrows = lines.map((l) => /flank archer hurt ([\d.]+) hp=([\d.]+)/.exec(l)).filter(Boolean).map((x) => [Number(x[1]), Number(x[2])]);
  if (g) {
    for (const k of ['blade', 'thrust', 'slam', 'shot', 'hex']) {
      const p = pairs(g, k);
      if (!p.faced) continue;
      o.kinds[k] = p;
      o.faced += p.faced - (p.broken || 0);
      for (const h of Object.keys(o.answered)) o.answered[h] += p[h] || 0;
    }
    Object.assign(o, { flank: num(g, 'flankbeats'), together: num(g, 'together'), tbeats: pairs(g, 'together').beats || 0, dmg: pairs(g, 'dmg'), mend: pairs(g, 'mend'), landed: pairs(g, 'landed'), cut: pairs(g, 'cut'), plays: pairs(g, 'plays'),
      gap: /mingap=([\d.]+)\/([\d.]+)/.exec(g).slice(1).map(Number), pend: num(g, 'maxpend'), run: /maxrun=(\d+)\/(\d+)/.exec(g).slice(1).map(Number), switches: num(g, 'switches'), shotkills: num(g, 'shotkills') });
  }
  return o;
}

// ---------------------------------------------------------------- the run

const mean = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0);
const base = (c, seed) => ['--autoplay=x', `--skills=${c.level}`, ...(kit(c.level).length ? [`--equip=${kit(c.level).join(',')}`] : []), '--combat=tick', `--tickseed=${seed}`,
  `--botmiss=${c.miss}`, ...opt.args.split(' ').filter(Boolean)];

(async () => {
  const jobs = [];
  for (const c of chosen) {
    c.runs = [];
    c.solo = [];
    for (let s = 1; s <= Number(opt.seeds); s++) {
      jobs.push(async () => { c.runs.push(read(await play([...base(c, s), `--party=${c.party}`, `--botheal=${c.heal}`, ...(opt.law ? [`--law=${opt.law}`] : [])]))); });
      if (opt.solo && !c.tag) {
        jobs.push(async () => {
          const sum = { win: true, time: 0, taken: 0, longest: 0, max: 0 };
          for (const m of c.party.split(',')) {
            const r = read(await play([...base(c, s), `--wild=${m.split(':').pop()}`]));
            if (!r) return;
            sum.win = sum.win && r.win;
            sum.time += r.time;
            sum.longest = Math.max(sum.longest, r.time);
            sum.taken += r.taken / r.max;
          }
          c.solo.push(sum);
        });
      }
    }
  }
  const total = jobs.length;
  const t0 = Date.now();
  await Promise.all(Array.from({ length: Number(opt.jobs) }, async () => { while (jobs.length) await jobs.shift()(); }));
  const pct = (x) => `${Math.round(100 * x)}%`;
  const f1 = (x) => x.toFixed(1);
  const rows = [];
  for (const c of chosen) {
    const r = c.runs.filter(Boolean);
    const per = (f) => mean(r.map((x) => (10 * f(x)) / x.time));
    const share = (h) => { const all = r.reduce((a, x) => a + x.faced, 0); return all ? r.reduce((a, x) => a + (Array.isArray(h) ? h : [h]).reduce((b, k) => b + x.answered[k], 0), 0) / all : 0; };
    const roles = {};
    for (const x of r) for (const k of Object.keys(x.dmg || {})) roles[k] = (roles[k] || 0) + x.dmg[k] / r.length;
    const sum = (f) => r.reduce((a, x) => a + f(x), 0);
    c.out = {
      cell: `${c.stage} ${c.name}`, party: c.party.replace(/,/g, ' '), hero: `${c.level} (${c.tag || c.who})`, miss: pct(c.miss), win: `${r.filter((x) => x.win).length}/${c.runs.length}`,
      time: f1(mean(r.map((x) => x.time))), hits: f1(mean(r.map((x) => x.hits))), lost: pct(mean(r.map((x) => x.taken / x.max))),
      'dmg by role': Object.entries(roles).map(([k, v]) => `${k} ${Math.round(v)}`).join(', ') || '-', 'beats/10s': f1(per((x) => x.faced)), 'flank/10s': f1(per((x) => x.flank)),
      'while 2+ stand: s, beats/10s, flank/10s': `${f1(mean(r.map((x) => x.together)))}, ${f1(mean(r.map((x) => 10 * x.tbeats / Math.max(x.together, 1))))}, ${f1(mean(r.map((x) => 10 * x.flank / Math.max(x.together, 1))))}`,
      'parry/dodge/hit': `${pct(share(['parry', 'perfect']))}/${pct(share('dodge'))}/${pct(share(['hit', 'crush']))}`,
      'mends done/broken': r.some((x) => x.mend) ? `${f1(mean(r.map((x) => x.mend.done)))}/${f1(mean(r.map((x) => x.mend.broken)))} (${Math.round(mean(r.map((x) => x.mend.healed)))} hp)` : '-',
      'seals landed/cut': `${f1(mean(r.map((x) => (x.landed ? x.landed.bind + x.landed.mire + x.landed.veil : 0))))}/${f1(mean(r.map((x) => (x.cut ? x.cut.bind + x.cut.mire + x.cut.veil : 0))))}`,
      plays: f1(mean(r.map((x) => Object.values(x.plays || {}).reduce((a, b) => a + b, 0)))),
      'min gap': r.length ? `${Math.min(...r.map((x) => x.gap[0])).toFixed(2)}/${r[0].gap[1].toFixed(2)}` : '-', pend: Math.max(0, ...r.map((x) => x.pend)), run: r.length ? `${Math.max(...r.map((x) => x.run[0]))}/${r[0].run[1]}` : '-',
    };
    if (opt.solo && c.solo.length) c.out['one by one: win, sum s, longest s, lost'] = `${c.solo.filter((x) => x.win).length}/${c.solo.length}, ${f1(mean(c.solo.map((x) => x.time)))}, ${f1(mean(c.solo.map((x) => x.longest)))}, ${pct(mean(c.solo.map((x) => x.taken)))}`;
    c.under = {};
    for (const id of ['bind', 'mire', 'veil', 'none']) { c.under[id] = {}; for (const k of ['n', 's', 'hits', 'dmg', 'dodges']) c.under[id][k] = sum((x) => x.under[id][k]); }
    rows.push(c.out);
  }
  if (rows.length) {
    const keys = [...new Set(rows.flatMap((r) => Object.keys(r)))];
    console.log(`| ${keys.join(' | ')} |\n|${keys.map(() => '---').join('|')}|`);
    for (const r of rows) console.log(`| ${keys.map((k) => (r[k] === undefined ? '' : r[k])).join(' | ')} |`);
  }
  // What the seals did, over every cell that saw one.
  const u = {};
  for (const c of chosen.filter((x) => /X|four/.test(x.name))) for (const id of Object.keys(c.under)) { u[id] = u[id] || { n: 0, s: 0, hits: 0, dmg: 0, dodges: 0 }; for (const k of Object.keys(u[id])) u[id][k] += c.under[id][k]; }
  for (const id of Object.keys(u)) if (u[id].s > 0) console.log(`SEAL ${id}: landed ${u[id].n}, ${u[id].s.toFixed(0)} s, hits/10s ${(10 * u[id].hits / u[id].s).toFixed(2)}, dodges/10s ${(10 * u[id].dodges / u[id].s).toFixed(2)}${u[id].n ? `, dodges per seal ${(u[id].dodges / u[id].n).toFixed(2)}` : ''}`);
  const lost = chosen.reduce((a, c) => a + c.runs.filter((x) => !x).length, 0);
  console.log(`${total} jobs in ${((Date.now() - t0) / 1000).toFixed(0)} s${lost ? `; ${lost} fights never ended` : ''}`);
  if (opt.json) fs.writeFileSync(opt.json, JSON.stringify(chosen, null, 1));
})();
