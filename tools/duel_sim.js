#!/usr/bin/env node
// Balance runs of one-on-one fights: what each weapon family, armour set and boss is like, played to the end by
// duel_bot.gd in the native engine with no window (tools/get_godot.sh DIR), some four seconds a fight on one core.
//
//   node tools/duel_sim.js --godot=PATH families|armour|bosses|foes|groups|reads [--only=REGEX] [--seeds=4] [--jobs=4] [--miss=0.25] [--pace=0.2] [--by=0]
//        [--args="..."] [--json=FILE]
//
// families: each family's weapon of a tier against the plain foes of that stage (same hero, same armour).
// armour: each armour set, same weapon. bosses: every foe that is fought alone, by a hero of its own level (--by=N: N levels off).
// groups: groups for a high-level hero in the best sets (the plain neighbours of the far regions, and the sworn parties of groups.json).
// reads: foes that notice a habit (docs/FOE_READS.md) against the plain robot and four with one trick, each with the noticing off and on.
// foes: the land's foes, the same way. "lost" is the damage taken as a share of full health: over 100% is possible, the bot
// drinks its flasks. --pace: the least seconds between two of the hero's cuts: a hand manages about five a second, a robot
// more, and without it the fast blades look far better than they play. The clock is the game's own (no ticks). Boss acts are not in it (the east's pack is not mounted). Uses the
// current build (python3 tools/build.py first).
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const opt = { godot: process.env.GODOT || '', only: '', seeds: 4, jobs: os.cpus().length, miss: 0.25, by: 0, pace: 0.2, args: '', json: '' };
let mode = '';
for (const a of process.argv.slice(2)) {
  const m = /^--(\w+)=(.*)$/s.exec(a);
  if (m && m[1] in opt) opt[m[1]] = m[2];
  else if (/^(families|armour|bosses|foes|groups|reads)$/.test(a)) mode = a;
  else { console.error(`unknown option ${a}`); process.exit(2); }
}
if (!mode || !opt.godot) { console.error('say --godot=PATH and one of families, armour, bosses, foes, groups, reads'); process.exit(2); }

const items = JSON.parse(fs.readFileSync(path.join(ROOT, 'game/data/items.json')));
const foes = JSON.parse(fs.readFileSync(path.join(ROOT, 'game/data/foes.json')));
const GEAR = (lv) => (lv < 4 ? [] : lv < 12 ? ['watchers_helm'] : ['watchers_helm', 'wardens_plate', 'tower_shield']);
const SWORD = (lv) => (lv < 4 ? 'iron_longsword' : lv < 12 ? 'wardens_brand' : lv < 20 ? 'oathkeeper' : 'red_margin');
const cells = [];
if (mode === 'families') {
  // One plain weapon of each family at each stage: no trait, no hall's effect where there is one without.
  const T = {
    early: [['iron_longsword', 'twin_fangs', 'prize_leek', 'watch_glaive', 'hook_and_chain', 'charm_staff', 'hay_reaper'], 5, ['bandit', 'thrall']],
    middle: [['nans_pin', 'frostbite_pair', 'stormcleaver', 'moon_reaper', 'kingfisher_leash', 'bell_staff', 'hay_reaper'], 12, ['brute', 'hexer']],
    late: [['red_margin', 'unwritten_pair', 'last_word', 'ruling_pen', 'red_ribbon', 'brush_staff', 'crow_moon'], 22, ['pyre', 'king']],
  };
  for (const [stage, [weapons, lv, against]] of Object.entries(T)) for (const w of weapons) for (const f of against) cells.push({ name: `${stage} ${items.weapons[w].family} ${w}`, foe: f, level: lv, equip: [w, ...GEAR(lv)] });
} else if (mode === 'armour') {
  const sets = {};
  for (const [id, a] of Object.entries(items.armour)) if (a.set) (sets[a.set] = sets[a.set] || []).push(id);
  for (const [s, ids] of Object.entries(sets)) for (const [f, lv] of [['keeper', 16], ['king', 22]]) cells.push({ name: s, foe: f, level: lv, equip: [SWORD(lv), ...ids] });
  for (const [f, lv] of [['keeper', 16], ['king', 22]]) cells.push({ name: 'none', foe: f, level: lv, equip: [SWORD(lv)] });
} else if (mode === 'groups') {
  const best = ['red_margin', 'shogun_kabuto', 'shogun_plate', 'shogun_tate'];
  const plain = ['pyre,pyre,tender', 'rustler,rustler,boggart', 'drumlad,drumlad,gryker', 'gytrash,gytrash,barguest'];
  for (const level of [25, 30, 40]) for (const p of plain) cells.push({ name: 'plain', foe: p, level, equip: best });
  const sworn = ['pyre,pyre,tender', 'cragrat,crowlad,bonesetter', 'rustler,rustler,slinger', 'drumlad,drumlad,chanter', 'gytrash,barguest,hexer'];
  for (const level of [25, 30, 40, 50]) for (const p of sworn) cells.push({ name: 'sworn', foe: p, level, equip: best, more: ['--sworn'] });
} else if (mode === 'reads') {
  const against = [['keeper', 16], ['sohei', 18], ['pyre', 22], ['gryker', 30], ['elite4', 18], ['elite5', 44]];
  for (const habit of ['', 'parry', 'dodge', 'block', 'cut']) for (const on of [false, true]) for (const [f, level] of against) {
    const t = /^elite(\d)$/.exec(f);
    cells.push({ name: `${habit || 'mixed'} ${on ? 'on' : 'off'}`, foe: f, level, equip: [SWORD(level), ...GEAR(level)], tower: t && [`--kind=elite`, `--floor=${t[1]}`], more: [...(habit ? [`--bothabit=${habit}`] : []), ...(on ? [] : ['--noreads'])] });
  }
} else {
  const rows = mode === 'foes' ? foes.wild : { ...foes.quest, jamsheed: foes.roaming.jamsheed };
  for (const [id, f] of Object.entries(rows)) if (typeof f === 'object' && f.level && !(mode === 'bosses' && f.kind === 'wild')) cells.push({ name: `${mode} ${f.level}`, foe: id, level: Math.max(f.level + Number(opt.by), 1), equip: [SWORD(f.level), ...GEAR(f.level)] });
}
const chosen = cells.filter((c) => new RegExp(opt.only).test(`${c.name} ${c.foe}`));

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'duelsim-'));
fs.copyFileSync(path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^game_\w+\.wasm$/.test(f))), path.join(dir, 'game.pck'));
process.env.AG_ROBOTS = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^robots_\w+\.wasm$/.test(f)));  // (perf.gd _mount_robots)
process.on('exit', () => fs.rmSync(dir, { recursive: true, force: true }));

function play(c, seed) {
  const args = ['--headless', '--main-pack', path.join(dir, 'game.pck'), '--fixed-fps', '120', '--disable-render-loop', '--', '--figures=kaykit', '--autoplay=x',
    `--skills=${c.level}`, `--equip=${c.equip.join(',')}`, `--tickseed=${seed}`, `--botmiss=${opt.miss}`, `--botpace=${opt.pace}`, ...(c.tower || [c.foe.includes(',') ? `--party=${c.foe}` : `--wild=${c.foe}`]), ...(c.more || []), ...opt.args.split(' ').filter(Boolean)];
  return new Promise((resolve) => {
    const p = spawn(opt.godot, args, { stdio: ['ignore', 'pipe', 'ignore'] });
    let text = '';
    p.stdout.on('data', (b) => { text += b; });
    const kill = setTimeout(() => p.kill('SIGKILL'), 60000);
    p.on('close', () => {
      clearTimeout(kill);
      const num = (re) => Number((re.exec(text) || [0, NaN])[1]);
      const hurts = [...text.matchAll(/^HURT .* dmg=([\d.]+)/gm)].map((x) => Number(x[1]));
      const max = num(/^DUELEND .* max=([\d.]+)/m);
      resolve(max ? { win: /^RESULT win/m.test(text), time: num(/^RESULT .* time=([\d.]+)/m), execs: num(/ execs=(\d+)/), hits: hurts.length,
        lost: hurts.reduce((a, b) => a + b, 0) / max, worst: Math.max(0, ...hurts) / max, foe: num(/ foe_max=([\d.]+)/), glance: num(/^GLANCES \d+ chance=([\d.]+)/m) } : null);
    });
  });
}

(async () => {
  const jobs = [];
  for (const c of chosen) { c.runs = []; for (let s = 1; s <= Number(opt.seeds); s++) jobs.push(async () => c.runs.push(await play(c, s))); }
  const t0 = Date.now();
  const total = jobs.length;
  await Promise.all(Array.from({ length: Number(opt.jobs) }, async () => { while (jobs.length) await jobs.shift()(); }));
  const mean = (r, k) => (r.length ? r.reduce((a, x) => a + x[k], 0) / r.length : 0);
  const pct = (x) => `${Math.round(100 * x)}%`;
  console.log('| what | foe | hero | won | time s | hits | lost | worst blow | executions | foe health | glance |\n|---|---|---|---|---|---|---|---|---|---|---|');
  for (const c of chosen) {
    const r = c.runs.filter(Boolean);
    console.log(`| ${c.name} | ${c.foe} | ${c.level} | ${r.filter((x) => x.win).length}/${c.runs.length} | ${mean(r, 'time').toFixed(1)} | ${mean(r, 'hits').toFixed(1)} | ${pct(mean(r, 'lost'))} | ${pct(Math.max(0, ...r.map((x) => x.worst)))} | ${mean(r, 'execs').toFixed(1)} | ${Math.round(mean(r, 'foe'))} | ${mean(r, 'glance').toFixed(2)} |`);
  }
  const bad = chosen.reduce((a, c) => a + c.runs.filter((x) => !x).length, 0);
  console.log(`${total} fights in ${((Date.now() - t0) / 1000).toFixed(0)} s${bad ? `; ${bad} never ended` : ''}`);
  if (opt.json) fs.writeFileSync(opt.json, JSON.stringify(chosen, null, 1));
})();
