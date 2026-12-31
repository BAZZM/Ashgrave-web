'use strict';

module.exports = function register({ ROOT, errorNotes, fs, path, scenario, sleep, waitUntil }) {
  scenario('build', 'home building: a one-cell house goes up by the rules (costs, refusals), blocks, lets the hero in by its door, survives a save and comes down for its materials', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^BUILD (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--build-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^BUILD (done|fail)/), 300);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no BUILD done within 300s (${r})`); return { ok: false, notes }; }
    if (c.find(/^BUILD fail/)) return { ok: false, notes: [...notes, c.find(/^BUILD fail/)] };
    let ok = !notes.length;
    for (const l of c.lines) {
      if (!/^BUILD \w+ ok=/.test(l)) continue;
      notes.push(l);
      if (/ ok=false/.test(l)) ok = false;
    }
    return { ok, notes };
  });

  scenario('clan', 'a clan: its rules, claiming a square of land, the free camp (fence, gate, vault), goods in and out of the vault, a save round trip, the walls raised to timber, stone and iron, broken and mended, the keep up, down and mended, a plan kept, stamped and raised, buildings shot at, broken and mended, watchtowers, and giving the land up', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^CLAN (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--clan-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^CLAN (done|fail)/), 300);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no CLAN done within 300s (${r})`); return { ok: false, notes }; }
    if (c.find(/^CLAN fail/)) return { ok: false, notes: [...notes, c.find(/^CLAN fail/)] };
    let ok = !notes.length;
    for (const l of c.lines) {
      if (!/^CLAN \w+ ok=/.test(l)) continue;
      notes.push(l);
      if (/ ok=false/.test(l)) ok = false;
    }
    return { ok, notes };
  });

  scenario('raid', 'raids on a clan camp: with nobody home the wall falls, the vault is emptied and the banner goes; a spiked cannon sends them off; the hero fights them on foot; a clan short of power loses an outer square to a stake and takes it back; the rival\'s own camp keeps the hero out until their cannon opens it, and can be robbed and brought down', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^RAID (done|fail)/;
    await c.start(ctx.base, ['--autoplay=gather', '--start=raid', '--raid-test'], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^RAID (done|fail)/), 180);
    const notes = errorNotes([c]);
    if (r !== 'ok') { notes.push(`no RAID done within 180s (${r})`); return { ok: false, notes }; }
    const rows = c.lines.filter((l) => /^RAID \w+ ok=/.test(l));
    notes.push(...rows, ...c.lines.filter((l) => /^RAID text/.test(l)));
    return { ok: rows.length === 16 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  scenario('clan-feud', 'the clan war in the story\'s own save: no raids without a clan or for an empty vault, a first raid that spares the banner, the band\'s camp found, grown and brought down, a cannon won and one cast, the banners taken from the bands, lost and won back, the next band, two bands at once, Dunn\'s five quests, a raid cut off by leaving, and an old save', async (ctx) => {
    const relay = await ctx.newRelay();
    const c = await ctx.client('bot');
    c.stopRe = /^FEUD (done|fail)/;
    // FEUD_SHOT=file.png holds the clan's page open at the end for a picture; with FEUD_YARD=1 the prizes at the gate, with FEUD_GUARDS=1 the hired guards.
    if (process.env.FEUD_SHOT) c.stopRe = /^FEUD (fail|shot)/;
    await c.start(ctx.base, ['--autoplay=gather', '--feud', '--feud-test', ...(process.env.FEUD_SHOT ? ['--feud-show'] : []), ...(process.env.FEUD_YARD ? ['--feud-yard'] : []), ...(process.env.FEUD_GUARDS ? ['--feud-yard', '--feud-guards'] : [])], [relay.url]);
    const r = await waitUntil([c], () => c.find(/^FEUD (done|fail|shown)/), 240);
    if (process.env.FEUD_SHOT) {
      await c.page.setViewportSize({ width: 1280, height: 720 });
      await new Promise((ok) => setTimeout(ok, 4000));
      await c.page.screenshot({ path: process.env.FEUD_SHOT });
    }
    const notes = errorNotes([c]);
    if (r !== 'ok') notes.push(`no FEUD done within 240s (${r})`);
    const rows = c.lines.filter((l) => /^FEUD \w+ ok=/.test(l));
    notes.push(...rows, ...c.lines.filter((l) => /^FEUD (text|fail)/.test(l)));
    return { ok: r === 'ok' && rows.length === 28 && rows.every((l) => / ok=true/.test(l)) && c.errors.length === 0, notes };
  });

  // The shared war (war_host.gd, war_online.gd): its server and three players as native processes on the web build's own pack, with
  // 60 ms of made-up delay each way, and a browser that opens the page the server hands out. The Linux export template is all it
  // needs: `python3 tools/desktop.py --linux` fetches it, or GODOT_BIN names one. Without it a scenario says so and passes.
  async function sharedWar(play) {
    const { spawn } = require('child_process');
    const os = require('os');
    const bin = process.env.GODOT_BIN || path.join(os.homedir(), '.cache/bonsai-desktop/4.5.2/linux_release.x86_64');
    if (!fs.existsSync(bin)) return { ok: true, notes: ['NOT RUN: no Godot binary (python3 tools/desktop.py --linux fetches one, or set GODOT_BIN)'] };
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'war-online-'));
    const exe = path.join(dir, 'godot');
    fs.copyFileSync(bin, exe);
    fs.chmodSync(exe, 0o755);
    const pack = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^game_\w+\.wasm$/.test(f)));
    const robots = path.join(ROOT, fs.readdirSync(ROOT).find((f) => /^robots_\w+\.wasm$/.test(f)));  // (perf.gd _mount_robots)
    const port = 20000 + Math.floor(Math.random() * 20000);
    const all = [];
    const run = (label, args) => {
      const home = path.join(dir, label);
      fs.mkdirSync(home);
      const p = spawn(exe, ['--headless', '--main-pack', pack, ...args], { env: { ...process.env, AG_ROBOTS: robots, HOME: home, XDG_DATA_HOME: home, XDG_CONFIG_HOME: home, XDG_CACHE_HOME: home } });
      p.text = '';
      p.over = new Promise((done) => p.on('exit', done));
      for (const s of [p.stdout, p.stderr]) s.on('data', (d) => { p.text += d; });
      all.push(p);
      return p;
    };
    const host = (more, label = 'host') => run(label, ['-s', 'res://scripts/war_host.gd', '--', '--offline', `--port=${port}`, `--save=${path.join(dir, 'war.json')}`, '--lag=60', ...(label === 'host' ? ['--fresh'] : []), ...more]);
    const bot = (role, more = []) => run(role, ['--', '--autoplay=gather', '--start=war', '--start-fresh', '--offline', `--war-at=127.0.0.1:${port}`, `--war-bot=${role}`, ...more]);
    // What each bot must have said: so many rows, all of them ok.
    const judge = (bots, want, notes) => {
      let ok = true;
      bots.forEach((b, i) => {
        const rows = b.text.split('\n').filter((l) => /^WARO \w \w+ ok=/.test(l));
        notes.push(...rows.map((l) => l.slice(0, 220)));
        if (rows.length !== want[i] || rows.some((l) => !/ ok=true/.test(l))) { ok = false; notes.push(`player ${i + 1}: ${rows.length} rows, ${want[i]} wanted, all ok`); }
      });
      for (const p of all) for (const l of p.text.split('\n')) if (/SCRIPT ERROR|Parse Error/.test(l)) { ok = false; notes.push(l.slice(0, 200)); }
      return ok;
    };
    try {
      return await play({ dir, port, host, bot, judge });
    } finally {
      all.forEach((p) => p.kill('SIGKILL'));
      await Promise.all(all.map((p) => p.over));
      fs.rmSync(dir, { recursive: true, force: true });
    }
  }

  scenario('war-raiders', 'the shared war: the game\'s own clan raids a camp: the horn, the raiders and their cannon seen, spiking begun, and with nobody in the way the wall, the vault and the banner go', async () => sharedWar(async ({ host, bot, judge }) => {
    host(['--raid-in=8']);
    const e = bot('e');
    await Promise.race([e.over, sleep(220000)]);
    const notes = [];
    return { ok: judge([e], [9], notes), notes };
  }), true);

  scenario('war-line', 'the shared war on a bad line: the line dropped again and again in the middle of orders, then the server killed and started again: no goods made or lost', async () => sharedWar(async ({ host, bot, judge }) => {
    const first = host([]);
    const f = bot('f');
    await Promise.race([f.over, new Promise((done) => { const t = setInterval(() => { if (/^WARO f kill/m.test(f.text)) { clearInterval(t); done(); } }, 200); })]);
    first.kill('SIGKILL');
    await first.over;
    await sleep(3000);
    if (f.exitCode === null) host([], 'host2');
    await Promise.race([f.over, sleep(120000)]);
    const notes = [];
    return { ok: judge([f], [5], notes), notes };
  }), true);

  scenario('war-online', 'the shared war: a server and three players through it: two in one clan by its code, a fight with parries, a cannon, a breach, a robbery carried home, a lost line, a banner pulled down; and a browser joins from the server\'s own page', async (ctx) => sharedWar(async ({ dir, port, host, bot, judge }) => {
    const notes = [];
    const c = await ctx.client('browser');
    // The site as the server hands it out, its page starting the bot that only looks in.
    const site = path.join(dir, 'site');
    fs.mkdirSync(site);
    for (const f of fs.readdirSync(ROOT)) if (/\.(wasm|js|png)$|^(loading|audio|models|art)$/.test(f)) fs.symlinkSync(path.join(ROOT, f), path.join(site, f));
    fs.writeFileSync(path.join(site, 'index.html'), fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8').replace('"args":[]', '"args":["--","--start=war","--autoplay=gather","--war-bot=d"]'));
    const server = host([`--site=${site}`, '--code=AAAAA']);
    const bots = ['a', 'b', 'c'].map((r) => bot(r, ['--war-code=AAAAA']));
    await Promise.race([Promise.all(bots.map((p) => p.over)), sleep(200000)]);
    let ok = judge(bots, [11, 9, 14], notes);
    // The page a friend opens, from the server itself.
    c.stopRe = /^WARO d done/;
    await c.start(`http://127.0.0.1:${port}`, [], []);
    const r = await waitUntil([c], () => c.find(/^WARO d done/), 60);
    const told = c.find(/^WARO d told/) || '';
    notes.push(`browser: ${told || r}`, ...errorNotes([c]));
    ok = ok && / ok=true/.test(told) && c.errors.length === 0 && server.exitCode === null;
    return { ok, notes };
  }), true);
};
