'use strict';

module.exports = function register({ VH, VW, errorNotes, fs, lineOf, opts, path, scenario, sleep }) {
  // ---- 4b3. Jamsheed, the roaming boss: `--autoplay=gather --jamsheed=now --jam-bot=MODE` (game/scripts/jamsheed.gd,
  // jamsheed_bot.gd), in Greywood. Two runs: `dodge-win` runs out of the red circle and wins the duel, `stand-lose` takes the
  // slam and loses. Each must: spawn him in a pine, draw the warning at least leap.warn (1.2 s of game time) before the
  // impact, start the duel (boss music in the first run, played with --music), and give the land back afterwards (the hero
  // walks, the HUD is up, he is gone). JAM_SHOTS=DIR also takes pictures of the first run at 817x645 in the cel look: perched,
  // the warning, the impact and the duel (the game all but stops time at each beat, `--jam-hold`).
  function parseJam(lines) {
    const out = {};
    for (const l of lines) {
      const m = /^JAM (\w+) ?(.*)$/.exec(l);
      if (!m) continue;
      const kv = {};
      for (const part of m[2].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
      (out[m[1]] = out[m[1]] || []).push(kv);
    }
    return out;
  }

  scenario('jamsheed', 'Jamsheed: spawns in a pine, red warning circle at least 1.2 s before he lands, the duel starts (his music), the land comes back after a win and after a loss', async (ctx) => {
    const notes = [];
    const rows = [];
    const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
    const shots = process.env.JAM_SHOTS || '';
    for (const mode of ['dodge-win', 'stand-lose']) {
      const relay = await ctx.newRelay();
      const pics = shots && mode === 'dodge-win';
      const c = await ctx.client(mode, pics ? { width: 817, height: 645, dpr: 1, audio: true } : { width: VW, height: VH, dpr: opts.dpr, audio: true });
      if (pics) c.look = 'cel';
      c.stopRe = /^JAM done/;
      const args = ['--autoplay=gather', '--at=-112,40', '--jamsheed=now', `--jam-bot=${mode}`, '--music'];
      // He is level 14 and comes only to a hero of combat 8 or more: the winner fights him at his level, since a foe far
      // above the hero hits much harder (Tune.GAP). The loser stays a new hero.
      if (mode === 'dodge-win') args.push('--skills=14');
      if (pics) args.push('--jam-hold=6');
      await c.start(ctx.base, args, [relay.url]);
      let music = '';
      let taken = 0;
      const end = Date.now() + 300 * 1000;
      while (Date.now() < end && !c.find(/^JAM done/) && !c.errors.length) {
        await sleep(250);
        if (pics) {
          const want = c.lines.filter((l) => /^JAM shot /.test(l));
          while (taken < want.length) {
            const beat = want[taken].slice(9).trim();
            taken++;
            await sleep(beat === 'duel' ? 300 : 1200);
            fs.mkdirSync(shots, { recursive: true });
            await c.page.screenshot({ path: path.join(shots, `jamsheed-${taken}-${beat}.png`) }).catch(() => {});
          }
        }
        // His music from the leap on: the boss_intro stinger, then the "jamsheed" track, through the duel.
        if (music !== 'jamsheed' && c.find(/^JAM warn/) && !c.find(/^RESULT/)) {
          const st = await c.page.evaluate(() => { try { return JSON.parse(window.__mus.state()); } catch (e) { return null; } }).catch(() => null);
          if (st && st.music === 'jamsheed') music = 'jamsheed';
          else if (st && !music && st.v.some((v) => v[0] === 'sting' && /boss_intro$/.test(v[1]) && v[2])) music = 'boss_intro';
        }
      }
      notes.push(...errorNotes([c]));
      const a = parseJam(c.lines);
      const one = (k) => (a[k] || [])[0] || {};
      const n = Number;
      row(`${mode}: he appears in a pine`, 'in_tree=true', one('spawn').in_tree, one('spawn').in_tree === 'true');
      const w = one('warn');
      const im = one('impact');
      row(`${mode}: warning circle, then impact (game s)`, `>= ${w.warn || 1.2} between`, `${(n(im.t) - n(w.t)).toFixed(2)}`, a.warn && a.impact && c.lines.findIndex((l) => /^JAM warn/.test(l)) < c.lines.findIndex((l) => /^JAM impact/.test(l)) && n(im.t) - n(w.t) >= n(w.warn) - 0.05);
      row(`${mode}: the slam`, mode === 'dodge-win' ? 'hit=false (ran clear)' : 'hit=true', `hit=${im.hit} dist=${im.dist}`, im.hit === (mode === 'dodge-win' ? 'false' : 'true'));
      const du = one('duel');
      row(`${mode}: the duel starts`, mode === 'dodge-win' ? 'full health' : 'down a quarter', `hp=${du.hp} of ${du.max}`, a.duel && (mode === 'dodge-win' ? n(du.hp) === n(du.max) : n(du.hp) < n(du.max)));
      const res = lineOf(c.lines, /^RESULT \w+ Jamsheed/) || '';
      row(`${mode}: the duel ends`, mode === 'dodge-win' ? 'win' : 'loss', res.slice(0, 40), res.startsWith(mode === 'dodge-win' ? 'RESULT win' : 'RESULT lose'));
      if (mode === 'dodge-win') row('his music from the leap', 'boss_intro stinger, then jamsheed', music, music === 'jamsheed' || music === 'boss_intro');
      const af = one('after');
      row(`${mode}: after the duel`, 'hud up, no duel', `won=${af.won} state=${af.state} hud=${af.hud} duel=${af.duel}`, af.hud === 'true' && af.duel === 'false');
      const dn = one('done');
      row(`${mode}: the land plays on`, 'hero walks, hud up, Jamsheed gone', `moved=${dn.moved} hud=${dn.hud} jam=${dn.jam}`, n(dn.moved) > 1 && dn.hud === 'true' && dn.jam === 'none');
      if (pics) row('pictures', '4 beats', taken, taken >= 4);
      await c.close();
    }
    let ok = notes.length === 0;
    for (const [label, spec, got, good] of rows) {
      if (!good) ok = false;
      notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    }
    return { ok, notes };
  }, true);

  // ---- 4b4. The quest foes (Act 3's bosses; foes.json `quest`, quest_foes.gd, boss_bot.gd):
  // `--autoplay=gather --questfoe=KEYS --boss-bot=PLAN`. Two runs. The first meets and beats all six (the raiders three
  // times, one after another) and spares Gaz; the second kills Gaz. For each foe: it stands at its place, the prompt on it
  // is FIGHT, the duel is its own (name, guardian rules, the moves that tell the bosses apart), a win takes it away, counts
  // a kill (Run.on_win's land path, which calls Quests.on_kill) and rolls its loot table, and the land comes back. The King
  // stands only after the Precentor falls. `spare_flag` reaches the duel; where the duel has the engine lane's hook
  // (Duel._spare_foe) Gaz's flag must read `spare` in the first run and `kill` in the second, and Jamsheed's `kill`.
  // BOSS_SHOTS=DIR also takes two pictures of each at 817x645 in the cel look: at its place on the land (`--boss-view`)
  // and in its duel (`--boss-hold`).
  function parseBoss(lines) {
    const out = {};
    for (const l of lines) {
      const m = /^BOSS (\w+) (\w+) ?(.*)$/.exec(l);
      if (!m) continue;
      const kv = {};
      for (const part of m[3].split(' ')) { const e = part.indexOf('='); if (e > 0) kv[part.slice(0, e)] = part.slice(e + 1); }
      ((out[m[1]] = out[m[1]] || {})[m[2]] = out[m[1]][m[2]] || []).push(kv);
    }
    return out;
  }

  scenario('bosses', 'the quest foes of Act 3: each of the six stands at its place, FIGHT starts its own duel, a win takes it away with its kill and loot; the King after the Precentor; Gaz spared once and killed once', async (ctx) => {
    const notes = [];
    const rows = [];
    const row = (label, spec, got, good) => rows.push([label, spec, String(got), !!good]);
    const shots = process.env.BOSS_SHOTS || '';
    const n = Number;
    // What tells each apart in the duel: [name, kind, thrower, slams at least, longest combo at least, scale at least].
    const want = {
      abbess: ['The_Drowned_Abbess', 'guardian', 'cast', 0, 3, 1.4],
      raider: ['Ashborn_Raider', 'wild', 'melee', 0, 3, 1.0],
      gaz: ['Big_Gaz_Cindermouth', 'guardian', 'melee', 2, 2, 1.6],
      precentor: ['The_Precentor', 'guardian', 'cast', 0, 5, 1.2],
      king: ['The_Unburied_King', 'guardian', 'melee', 0, 2, 2.0],
      jamsheed_last: ['Jamsheed', 'guardian', 'melee', 1, 2, 1.5],
    };
    const runs = [
      ['all six, Gaz spared', 'all', 'abbess,raider,raider,raider,gaz:spare,precentor,king,jamsheed_last'],
      ['Gaz killed', 'gaz', 'gaz'],
    ];
    for (const [label, force, plan] of runs) {
      const relay = await ctx.newRelay();
      const pics = shots && force === 'all';
      const c = await ctx.client(force, pics ? { width: 817, height: 645, dpr: 1 } : undefined);
      if (pics) c.look = 'cel';
      c.stopRe = /^BOSS end/;
      // At Act 3's level, as a player meets them: a new hero (combat 1) is 19 levels under Big Gaz, whose blows then land
      // three times as hard (250 a slam on 500 health), and the robot lost to him by luck of the frames.
      const args = ['--start=act3', '--autoplay=gather', `--questfoe=${force}`, `--boss-bot=${plan}`];
      if (pics) args.push('--boss-hold=5', '--boss-view=5');
      await c.start(ctx.base, args, [relay.url]);
      let taken = 0;
      const end = Date.now() + 420 * 1000;
      while (Date.now() < end && !c.find(/^BOSS end/) && !c.errors.length) {
        await sleep(250);
        if (pics) {
          const due = c.lines.filter((l) => /^BOSS (shot|view) /.test(l));
          while (taken < due.length) {
            const [, beat, key] = due[taken].trim().split(' ');
            taken++;
            await sleep(1500);
            fs.mkdirSync(shots, { recursive: true });
            await c.page.screenshot({ path: path.join(shots, `boss-${String(taken).padStart(2, '0')}-${key}-${beat === 'view' ? 'land' : 'duel'}.png`) }).catch(() => {});
          }
        }
      }
      notes.push(...errorNotes([c]));
      const a = parseBoss(c.lines);
      const steps = plan.split(',').map((x) => x.split(':'));
      row(`${label}: the bot fought them all`, `BOSS end fought=${steps.length}`, lineOf(c.lines, /^BOSS (end|fail)/) || 'no end', !!c.find(new RegExp(`^BOSS end fought=${steps.length}$`)) && !c.find(/^BOSS fail/));
      const seen = {};
      for (const [key, how] of steps) {
        const i = seen[key] = (seen[key] || 0) + 1;
        const of = (what) => ((a[what] || {})[key] || [])[i - 1] || {};
        const me = of('meet');
        const du = of('duel');
        const dn = of('done');
        const w = want[key];
        const tag = `${label}: ${key}${i > 1 ? ' ' + i : ''}`;
        const total = key === 'raider' ? 3 : 1;
        row(`${tag} stands, FIGHT on it`, `near=q_${key}_* prompt=FIGHT standing=${total - i + 1}`, `near=${me.near} prompt=${me.prompt} standing=${me.standing} ${me.label}`,
          String(me.near).startsWith(`q_${key}_`) && me.prompt === 'FIGHT' && n(me.standing) === total - i + 1);
        row(`${tag} its own duel`, `${w[0]} ${w[1]} ${w[2]} slams>=${w[3]} longest>=${w[4]} scale>=${w[5]}`,
          `${du.name} ${du.kind} ${du.kind_shot} slams=${du.slams} heavies=${du.heavies} longest=${du.longest} enraged=${du.enraged} hp=${du.hp} scale=${du.scale}`,
          du.name === w[0] && du.kind === w[1] && du.kind_shot === w[2] && n(du.slams) >= w[3] && n(du.longest) >= w[4] && n(du.scale) >= w[5] && n(du.enraged) >= 1);
        row(`${tag} won: gone, a kill, its loot, the land back`, `left=${total - i} kills=1 looted=true hud=true`, `left=${dn.left} kills=${dn.kills} looted=${dn.looted} hud=${dn.hud}`,
          n(dn.left) === total - i && dn.kills === '1' && dn.looted === 'true' && dn.hud === 'true');
        const flag = { gaz: 'gaz', jamsheed_last: 'jam' }[key];
        if (flag) {
          let flags = {};
          try { flags = JSON.parse(dn.flags || '{}'); } catch (e) { /* the row below fails */ }
          const wantFlag = how === 'spare' ? 'spare' : 'kill';
          if (du.hook === 'true') {
            row(`${tag} ${wantFlag === 'spare' ? 'spared' : 'killed'}: the duel writes the flag`, `spare_flag=${flag} can_spare=true flags.${flag}=${wantFlag}`,
              `spare_flag=${du.spare_flag} can_spare=${du.can_spare} flags.${flag}=${flags[flag]}`, du.spare_flag === flag && du.can_spare === 'true' && flags[flag] === wantFlag);
          } else {
            // The duel of this build has no spare hook (the engine lane's, ACT3_PLAN.md E8): only what this lane passes on.
            row(`${tag} passes spare_flag to the duel (this build's duel has no spare hook: flag not checked)`, `spare_flag=${flag}`, `spare_flag=${du.spare_flag}`, du.spare_flag === flag);
          }
        }
      }
      if (force === 'all') {
        const order = c.lines.filter((l) => /^(QFOE stand (precentor|king)|QFOE after precentor)/.test(l)).map((l) => l.split(' ').slice(1, 3).join(' '));
        row('the King stands only once the Precentor has fallen', 'stand precentor, after precentor, stand king', order.join(', '),
          order.indexOf('stand king') > order.indexOf('after precentor') && order.indexOf('after precentor') > order.indexOf('stand precentor') && order.indexOf('stand precentor') >= 0);
        const rig = c.lines.filter((l) => /^QFOE stand /.test(l) && !/ foreman /.test(l));  // the Night Foreman is drawn in code (foreman_figure.gd)
        row('every one is a rigged figure', 'rig=true on each', `${rig.filter((l) => /rig=true/.test(l)).length} of ${rig.length}`, rig.length >= 8 && rig.every((l) => /rig=true/.test(l)));
        if (pics) row('pictures', '8 meetings and 8 duels', taken, taken >= 16);
      }
      await c.close();
    }
    let ok = notes.length === 0;
    for (const [label, spec, got, good] of rows) {
      if (!good) ok = false;
      notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    }
    return { ok, notes };
  }, true);
  return { parseBoss };
};
