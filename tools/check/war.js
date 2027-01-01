'use strict';

module.exports = function register({ crypto, errorNotes, scenario, solo, waitUntil }) {
  // ---- 4a2. War mode, phase 1: `--autoplay=war` (game/scripts/war.gd) puts three bot players (war_bot.gd) into the
  // rules layer (war_sim.gd) for 600 ticks, 60 s of game time. They must bank materials, and a second run with the same
  // seed must print the same hash of the tick log.
  scenario('war-boot', 'War: three bots gather and bank for 60 s of ticks; two runs with one seed give the same tick log', async (ctx) => {
    const notes = [];
    const done = [];
    for (const run of [1, 2]) {
      const res = await solo(ctx, { args: ['--autoplay=war', '--war-seed=44'], finish: /^WAR done /, seconds: 180 });
      const line = res.notes.map((n) => n.replace(/^saw: /, '')).find((l) => /^WAR done /.test(l)) || '';
      notes.push(...res.notes.filter((n) => !/^saw: /.test(n)), `run ${run}: ${line || 'no WAR done line'}`);
      if (!res.ok) return { ok: false, notes };
      done.push(line);
    }
    const field = (l, k) => (l.match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
    let ok = true;
    const banks = JSON.parse(field(done[0], 'banks') || '{}');
    if (field(done[0], 'ticks') !== '600') { ok = false; notes.push(`ran ${field(done[0], 'ticks')} ticks, not 600`); }
    if (Object.keys(banks).length !== 3) { ok = false; notes.push('not three bots'); }
    if (!(Number(field(done[0], 'banked')) > 0) || !Object.values(banks).some((n) => n > 0)) { ok = false; notes.push('no bot banked anything'); }
    if (!/^[0-9a-f]{64}$/.test(field(done[0], 'hash')) || done[0] !== done[1]) { ok = false; notes.push('the two runs differ'); }
    return { ok, notes };
  });

  // ---- 4a3. War mode, phase 3: `--autoplay=war --war-fort` (war_fort_bot.gd) has a bot clan of three found itself,
  // plant its banner and build a timber fort with a store, a tower and a workshop that makes arrows; a fourth bot, of no
  // clan, walks up and is shot (one arrow from the clan store a shot); the clan stops paying, so the walls decay over the
  // war days (`--war-day=600` makes a day one minute of ticks; `--war-speed=10` runs ten ticks a frame); the raider
  // hacks the gate and the banner down, the fort falls and its store is looted. Two runs must print the same lines.
  // `WAR save ok` says the state came back whole from JSON mid-fight and that a phase 1 state still loads.
  scenario('war-fort', 'War: a bot clan builds a fort, its tower shoots a raider with the store\'s arrows, unpaid upkeep decays the walls, the banner breaks and the fort falls; two runs with one seed give the same tick log', async (ctx) => {
    const notes = [];
    const done = [];
    let saves = true;
    for (const run of [1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`bot${run}`);
      c.stopRe = /^WAR done /;
      await c.start(ctx.base, ['--autoplay=war', '--war-fort', '--war-seed=44', '--war-day=600', '--war-speed=10'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^WAR done /), 280);
      const fort = c.find(/^WAR fort /) || '';
      const line = c.find(/^WAR done /) || '';
      if (c.find(/^WAR save /) !== 'WAR save ok') notes.push(`run ${run}: ${c.find(/^WAR save /) || 'no WAR save line'}`), (saves = false);
      notes.push(...errorNotes([c]), `run ${run}: ${fort || 'no WAR fort line'}`, `run ${run}: ${line || 'no WAR done line'}`);
      if (r !== 'ok') return { ok: false, notes };
      done.push(`${fort}\n${line}`);
    }
    const field = (k) => (done[0].match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
    const num = (k) => Number(field(k));
    let ok = true;
    const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
    const built = JSON.parse(field('built') || '{}');
    need(built.store >= 1 && built.tower >= 1 && built.workshop >= 1 && built.gate >= 1 && built.wall >= 8, `the fort is not whole: built ${JSON.stringify(built)}`);
    need(num('shots') > 0 && num('made') > 0, 'the tower never shot the raider');
    need(num('made') - num('shots') === num('arrows_left'), `arrows: ${field('made')} made, ${field('shots')} shot, ${field('arrows_left')} left in the store`);
    need(num('unpaid') >= 1 && num('wall_low') < 100, `no decay: ${field('unpaid')} unpaid days, lowest wall at ${field('wall_low')} percent`);
    need(field('fell') === 'broken' && num('forts') === 0, `the fort did not fall with its banner (fell=${field('fell')})`);
    need(num('deflected') > 0, 'the raider never deflected a tower\'s arrow');
    need(saves, 'the state does not survive a save, or an older save does not load');
    need(/^[0-9a-f]{64}$/.test(field('hash')) && done[0] === done[1], 'the two runs differ');
    return { ok, notes };
  });

  // ---- 4a5. War mode, phase 4: `--autoplay=war --war-raid` (war_raid_bot.gd) sets two forts down ready (the Magpies'
  // with timber walls, a stone wall behind the south one, an iron gate, a tower and a full store; the Jackdaws' with a
  // store of raw materials and a workshop), then the Jackdaws play by commands alone: gather the carriage's logs, forge
  // bars, make shot and powder, load the parts, assemble a light cannon (`--war-assemble=300`: 30 s of ticks, not ten
  // minutes), load it, push it to the Magpies' fort, break the timber wall and the stone wall behind it, try the iron
  // gate, break the store open under the tower's arrows, walk in and loot it. The game prints `WARS <tick> <event>
  // key=value...` for the siege's events. Every shot must take one powder and one shot, the timber wall must go before
  // the stone one, the iron gate must stand unhurt, the store must be looted, `WAR rules ok` must say the rules the raid
  // does not show hold (a mortar breaks iron, splash, a broken workshop's parts, capture, smashing, the keg, an older
  // save), and a second run with the same seed must print the same lines.
  scenario('war-raid', 'War: a bot clan makes powder, shot and a light cannon, pushes it to a fort, breaches a timber wall then a stone wall, cannot hurt iron, and loots the store; two runs with one seed give the same tick log', async (ctx) => {
    const notes = [];
    const runs = [];
    for (const run of [1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`bot${run}`);
      c.stopRe = /^WAR done /;
      await c.start(ctx.base, ['--autoplay=war', '--war-raid', '--war-seed=44', '--war-speed=10', '--war-assemble=300'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
      const raid = c.find(/^WAR raid /) || '';
      const line = c.find(/^WAR done /) || '';
      notes.push(...errorNotes([c]), `run ${run}: ${c.find(/^WAR rules /) || 'no WAR rules line'}`, `run ${run}: ${c.find(/^WAR stage /) || 'no WAR stage line'}`,
        `run ${run}: ${raid || 'no WAR raid line'}`, `run ${run}: ${line || 'no WAR done line'}`);
      if (r !== 'ok') return { ok: false, notes };
      runs.push({ log: c.lines.filter((l) => /^WARS /.test(l)), end: `${raid}\n${line}`, rules: c.find(/^WAR rules /) || '' });
    }
    let ok = true;
    const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
    const ev = runs[0].log.map((l) => {
      const p = l.split(' ');
      const o = { t: Number(p[1]), e: p[2] };
      for (const kv of p.slice(3)) { const i = kv.indexOf('='); o[kv.slice(0, i)] = kv.slice(i + 1); }
      return o;
    });
    const of = (e) => ev.filter((x) => x.e === e);
    const field = (k) => (runs[0].end.match(new RegExp(` ${k}=(\\S+)`)) || [])[1] || '';
    const count = (list, k) => list.reduce((n, x) => n + Number((JSON.parse(x.items || '{}'))[k] || 0), 0);
    const made = of('made');
    const loaded = of('cannon_loaded');
    const fired = of('cannon_fired');
    const hits = of('ball_hit');
    const gone = of('piece_gone');
    need(runs[0].rules === 'WAR rules ok', `the rules check: ${runs[0].rules || 'no line'}`);
    need(of('gathered').some((x) => /_log$/.test(x.mat)) && of('deposited').length > 0, 'no logs were gathered and stored for the carriage');
    need(count(made, 'iron_bar') >= 4 && count(made, 'carriage') >= 1 && count(made, 'stone_shot') > 0 && count(made, 'powder') > 0,
      `made ${count(made, 'iron_bar')} bars, ${count(made, 'carriage')} carriages, ${count(made, 'stone_shot')} shot, ${count(made, 'powder')} powder`);
    const begun = of('assemble_begun')[0];
    const cannon = of('cannon_made')[0];
    need(of('parts_loaded').length > 0 && begun && cannon && cannon.k === 'light' && cannon.t - begun.t >= Number(begun.ticks) - 1,
      `assembly: begun ${begun ? begun.t : 'never'}, made ${cannon ? cannon.t : 'never'}`);
    need(of('cannon_grip').some((x) => x.on === 'true') && of('cannon_grip').some((x) => x.on === 'false'), 'the cannon was not pushed and let go');
    // One powder and one shot a shot: what the cannon and the firer hold after each is one less than before it.
    let powder = count(loaded, 'powder') + 2;
    let shot = count(loaded, 'stone_shot') + 2;
    const bad = [];
    for (const f of fired) {
      powder--; shot--;
      if (Number(f.powder) !== powder || Number(f.shots) !== shot) bad.push(`shot ${f.id} at tick ${f.t}: ${f.powder} powder and ${f.shots} shot left, expected ${powder} and ${shot}`);
      const h = hits.find((x) => x.id === f.id);
      if (!h || h.t !== Number(f.lands)) bad.push(`shot ${f.id} did not land on tick ${f.lands}`);
    }
    notes.push(...bad.slice(0, 5));
    need(fired.length >= 4 && bad.length === 0, `${fired.length} shots, ${bad.length} of them off`);
    need(fired.some((f) => f.from === 'load') && fired.some((f) => f.from === 'bag'), 'powder was not taken from the cannon and then from the bag');
    const wall = (tier) => hits.find((x) => x.k === 'wall' && x.tier === tier);
    const broke = (tier) => gone.find((g) => g.why === 'broken' && hits.some((h) => h.slot === g.n && h.tier === tier && h.k === 'wall'));
    need(broke('timber') && broke('stone') && broke('timber').t < broke('stone').t && wall('stone') && wall('stone').t > broke('timber').t,
      `breaches: timber ${broke('timber') ? broke('timber').t : 'never'}, stone ${broke('stone') ? broke('stone').t : 'never'}`);
    const iron = hits.filter((x) => x.tier === 'iron');
    need(iron.length > 0 && iron.every((x) => x.dmg === '0') && !gone.some((g) => iron.some((x) => x.slot === g.n)), `iron: ${iron.length} hits, damage ${iron.map((x) => x.dmg).join(',')}`);
    const store = gone.find((g) => g.k === 'store');
    need(store && of('sack').some((x) => x.t === store.t) && of('looted').length > 0 && Number(field('looted')) > 0 && of('looted').every((x) => x.t > broke('stone').t),
      `the store: broken ${store ? store.t : 'never'}, looted ${field('looted')}`);
    need(Number(field('tower_shots')) > 0 && of('shot').every((x) => x.clan === 'c1') && of('downed').length === 0, `the tower shot ${field('tower_shots')} times, ${of('downed').length} downed`);
    need(Number(field('pyre')) > 0 && field('astray') === '0', `pyre salt: ${field('pyre')} spots, ${field('astray')} outside the deadly regions`);
    need(/^[0-9a-f]{64}$/.test(field('hash')) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
    return { ok, notes };
  });

  // ---- 4a4. War mode, phase 2: `--autoplay=war --war-fight` puts three hunter bots (war_bot.gd: a greatsword, a bow, a
  // longsword) and the hero, played by a fourth bot through the hero's own commands, outside the town to fight for 2400
  // ticks. The game prints `WARF <tick> <event> key=value...` for every swing, parry, dodge, shot, deflect and downing
  // (war_fight.gd). A parry must fall on the tick its swing said it lands on, and a deflect on its shot's, each inside
  // its window and perfect only on the landing tick itself; a slam must be dodged, the hero must take part, somebody
  // must go down, the hero's keys and gestures must all be taken by the fight (`WAR input`: the hand sends a key or a
  // touch of each kind through the HUD's way in once), and a second run with the same seed must print the same lines.
  scenario('war-fight', 'War: bots and a bot-played hero fight in the world; parries and deflects land on the ticks their blows named, a slam is dodged, someone is downed; two runs with one seed give the same tick log', async (ctx) => {
    const notes = [];
    const runs = [];
    for (const run of [1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`bot${run}`);
      c.stopRe = /^WAR done /;
      await c.start(ctx.base, ['--autoplay=war', '--war-fight', '--war-seed=44', '--war-speed=10'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
      const fight = c.find(/^WAR fight /) || '';
      const line = c.find(/^WAR done /) || '';
      notes.push(...errorNotes([c]), `run ${run}: ${fight || 'no WAR fight line'}`, `run ${run}: ${line || 'no WAR done line'}`);
      if (r !== 'ok') return { ok: false, notes };
      runs.push({ log: c.lines.filter((l) => /^WARF /.test(l)), end: `${fight}\n${line}`, keys: c.find(/^WAR input /) || '' });
    }
    let ok = true;
    const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
    const ev = runs[0].log.map((l) => {
      const p = l.split(' ');
      const o = { t: Number(p[1]), e: p[2] };
      for (const kv of p.slice(3)) { const i = kv.indexOf('='); o[kv.slice(0, i)] = kv.slice(i + 1); }
      return o;
    });
    const of = (e) => ev.filter((x) => x.e === e);
    const swings = of('swing');
    const shots = of('shot');
    const bad = [];
    let perfect = 0;
    for (const x of of('parried')) {
      const s = swings.find((w) => w.p === x.by && w.at === x.p && Number(w.lands) === x.t);
      const left = Number(x.left);
      if (!s) bad.push(`parry at tick ${x.t} (${x.p} against ${x.by}) has no swing landing on that tick`);
      else if (Number(s.w) !== x.t - s.t || s.k === 'slam') bad.push(`parry at tick ${x.t}: the swing was a ${s.k} begun on ${s.t} with windup ${s.w}`);
      if (!(left >= 1 && left <= Number(x.win)) || (x.perfect === 'true') !== (left === 1)) bad.push(`parry at tick ${x.t}: left=${x.left} win=${x.win} perfect=${x.perfect}`);
      if (x.perfect === 'true') perfect++;
    }
    for (const x of of('deflected')) {
      const s = shots.find((w) => w.id === x.id && w.p === x.p && Number(w.lands) === x.t);
      const left = Number(x.left);
      if (!s) bad.push(`deflect at tick ${x.t} (${x.p}, shot ${x.id}) has no shot landing on that tick`);
      else if (Number(s.fly) !== x.t - s.t) bad.push(`deflect at tick ${x.t}: shot ${x.id} left on ${s.t} to fly ${s.fly}`);
      if (!(left >= 1 && left <= Number(x.win)) || (x.perfect === 'true') !== (left === 1)) bad.push(`deflect at tick ${x.t}: left=${x.left} win=${x.win} perfect=${x.perfect}`);
    }
    notes.push(...bad.slice(0, 6));
    const hero = (x) => x.p === 'me' || x.by === 'me';
    need(bad.length === 0, `${bad.length} parries or deflects off their tick`);
    need(of('parried').length > 0 && perfect > 0, `parries: ${of('parried').length}, perfect: ${perfect}`);
    need(of('deflected').length > 0, 'no arrow was deflected');
    need(of('dodged').some((x) => x.k === 'slam'), 'no slam was dodged');
    need(!ev.some((x) => x.e === 'parried' && swings.some((w) => w.k === 'slam' && w.p === x.by && Number(w.lands) === x.t && w.at === x.p)), 'a slam was parried');
    need(of('downed').length > 0, 'nobody was downed');
    need(of('parried').some(hero) && swings.some((w) => w.p === 'me') && swings.some((w) => w.at === 'me'), 'the hero took no part in the fight');
    need(swings.some((w) => w.p !== 'me' && w.at !== 'me'), 'no bot fought a bot');
    need(runs[0].keys === 'WAR input taken=8 of 8', `the hero's keys and gestures: ${runs[0].keys || 'no WAR input line'}`);
    const hash = (runs[0].end.match(/ hash=(\S+)/) || [])[1] || '';
    need(/^[0-9a-f]{64}$/.test(hash) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
    notes.push(`tick log: ${runs[0].log.length} lines, sha256 ${crypto.createHash('sha256').update(runs[0].log.join('\n')).digest('hex').slice(0, 16)}`);
    return { ok, notes };
  });

  // ---- 4a6. War mode, phase 5: `--autoplay=war --war-death` (war_death_bot.gd). First the death zones' rules are played
  // on a sim of their own and printed as `WARD rule <name> key=value...` lines, ending in `WAR rules ok`: the zone of
  // every region, nothing hurt or lost in the town, a bag drop (gear kept) and its sack looted, a full loot (gear
  // dropped) with the respawn at the clan's banner, spawn protection, the Wanted mark and its bounty, a mark running out,
  // a save, and a grave sack going when its time is up. Then five bots play by commands alone: a griefer with a greatsword
  // downs gatherers with the starting kit outside Ballusbag until it is Wanted, and a bounty hunter downs it and is paid
  // (`WARD <tick> <event> key=value...`). A second run with the same seed must print the same lines.
  scenario('war-death', 'War: nothing is lost in town, a bag drop keeps the gear, full loot takes it, a grave sack is looted and expires, respawn at banner or town with protection, a griefer becomes Wanted and a bounty hunter is paid; two runs with one seed give the same tick log', async (ctx) => {
    const notes = [];
    const runs = [];
    for (const run of [1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(`bot${run}`);
      c.stopRe = /^WAR done /;
      await c.start(ctx.base, ['--autoplay=war', '--war-death', '--war-seed=44', '--war-speed=10'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^WAR done /), 240);
      const death = c.find(/^WAR death /) || '';
      const line = c.find(/^WAR done /) || '';
      notes.push(...errorNotes([c]), `run ${run}: ${c.find(/^WAR rules /) || 'no WAR rules line'}`, `run ${run}: ${death || 'no WAR death line'}`, `run ${run}: ${line || 'no WAR done line'}`);
      if (r !== 'ok') return { ok: false, notes };
      runs.push({ log: c.lines.filter((l) => /^WARD /.test(l)), end: `${death}\n${line}`, rules: c.find(/^WAR rules /) || '' });
    }
    let ok = true;
    const need = (pass, what) => { if (!pass) { ok = false; notes.push(what); } };
    const kv = (parts) => { const o = {}; for (const p of parts) { const i = p.indexOf('='); o[p.slice(0, i)] = p.slice(i + 1); } return o; };
    const rule = {};
    const ev = [];
    for (const l of runs[0].log) {
      const p = l.split(' ');
      if (p[1] === 'rule') rule[p[2]] = Object.assign(kv(p.slice(3)), { line: l });
      else ev.push(Object.assign(kv(p.slice(3)), { t: Number(p[1]), e: p[2] }));
    }
    const R = (name) => rule[name] || { line: `no WARD rule ${name} line` };
    const of = (e) => ev.filter((x) => x.e === e);
    need(runs[0].rules === 'WAR rules ok', `the rules check: ${runs[0].rules || 'no line'}`);
    let r = R('zones');
    need(r.town === 'safe' && r.meadow === 'bag' && r.forest === 'bag' && r.quarry === 'bag' && r.ashlands === 'full' && r.ruins === 'full' && r.marsh === 'full', `zones: ${r.line}`);
    r = R('town');
    need(r.refused === 'true' && r.hp === '100' && r.bag === '3' && r.garlic === '100' && r.sacks === '0', `the town: ${r.line}`);
    r = R('bag');
    need(r.zone === 'bag' && r.to === 'town' && r.w === 'wardens_brand' && r.r === 'hunters_bow' && r.bag === '0' && r.purse === '0' && r.oak_log === '3' && r.garlic === '100'
      && r.wardens_brand === undefined, `bag drop: ${r.line}`);
    r = R('loot');
    need(r.bag === '3' && r.garlic === '200' && r.sacks === '0', `looting the grave sack: ${r.line}`);
    r = R('full');
    need(r.zone === 'full' && r.to === 'banner' && r.w === 'iron_longsword' && r.r === '' && r.wardens_brand === '1' && r.hunters_bow === '1' && r.pine_log === '2'
      && r.garlic === '40' && Number(r.from_banner) <= 500, `full loot: ${r.line}`);
    r = R('protection');
    need(r.held === 'true' && Number(r.first_hit) >= Number(r.until) && r.ends_on_attack === 'true', `spawn protection: ${r.line}`);
    r = R('wanted');
    need(r.marked_after === '3' && r.bounty === '50' && r.garlic === '0' && r.stash === '20', `the Wanted mark: ${r.line}`);
    r = R('bounty');
    need(r.paid === '50' && r.hunter_garlic === '150' && r.wanted === '0' && r.claimed === 'true', `the bounty: ${r.line}`);
    r = R('more');
    need(r.expired === 'true' && r.equipped === 'stormcleaver' && r.stays_out === 'true' && r.goes_bare === 'true', `expiry of a mark, equipping, bots and zones: ${r.line}`);
    r = R('expiry');
    need(r.there_before === 'true' && r.gone === 'true', `a grave sack's time: ${r.line}`);
    // The bots: the griefer's third far weaker kill marks it, and the bounty hunter is paid what the mark said.
    const downed = of('downed');
    const mark = of('wanted')[0];
    const marks = of('wanted');
    const paid = of('bounty')[0];
    const weak = downed.filter((x) => x.by === 'bot0' && x.weak === 'true');
    need(mark && mark.p === 'bot0' && weak.filter((x) => x.t <= mark.t).length === 3 && weak[2].t === mark.t, `the griefer: ${weak.length} far weaker kills, Wanted at ${mark ? mark.t : 'never'}`);
    need(downed.length > 0 && downed.every((x) => x.zone === 'bag' || x.zone === 'full') && downed.every((x) => x.to === 'town'), 'a bot went down in the town, or stood up somewhere other than Ballusbag');
    need(paid && paid.p === 'bot4' && paid.of === 'bot0' && paid.garlic === marks[marks.length - 1].bounty && Number(paid.garlic) >= 50
      && downed.some((x) => x.t === paid.t && x.p === 'bot0' && x.by === 'bot4' && x.weak === 'false')
      && of('wanted_end').some((x) => x.t === paid.t && x.p === 'bot0' && x.why === 'claimed'), `the bounty: ${paid ? `${paid.garlic} garlic to ${paid.p} at ${paid.t}` : 'never paid'}`);
    need(of('sack').length > 0 && of('sack').every((x) => downed.some((d) => d.sack === x.n)), 'a sack that is nobody\'s grave sack');
    const hash = (runs[0].end.match(/ hash=(\S+)/) || [])[1] || '';
    need(/^[0-9a-f]{64}$/.test(hash) && runs[0].end === runs[1].end && runs[0].log.join('\n') === runs[1].log.join('\n'), 'the two runs differ');
    notes.push(`tick log: ${runs[0].log.length} lines, sha256 ${crypto.createHash('sha256').update(runs[0].log.join('\n')).digest('hex').slice(0, 16)}`);
    return { ok, notes };
  });

  // ---- 4a8. The war's server and what may be trusted of it (docs/p09/clans.md). Everything is on this machine: the server is
  // a native Godot on one pack of the whole game (tools/realm_pack.py) and listens on 127.0.0.1. GODOT_BIN names the program, else the
  // Linux template that `python3 tools/desktop.py --linux` fetches; without either a scenario says so and passes.
  const fs = require('fs');
  const os = require('os');
  const path = require('path');
  const { spawn, spawnSync } = require('child_process');
  const ROOT = path.resolve(__dirname, '../..');
  const nap = (ms) => new Promise((done) => setTimeout(done, ms));

  async function native(play) {
    const bin = process.env.GODOT_BIN || path.join(os.homedir(), '.cache/bonsai-desktop/4.5.2/linux_release.x86_64');
    if (!fs.existsSync(bin)) return { ok: true, notes: ['NOT RUN: no Godot binary (python3 tools/desktop.py --linux fetches one, or set GODOT_BIN)'] };
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'war-realm-'));
    const pack = path.join(dir, 'game.pck');
    const all = [];
    const notes = [];
    const made = spawnSync('python3', [path.join(ROOT, 'tools/realm_pack.py'), pack], { encoding: 'utf8' });
    if (made.status !== 0) return { ok: false, notes: [`no pack: ${made.stderr.slice(-300)}`] };
    // A program with a home of its own; the same label again is the same player, or the same server, started again.
    const run = (label, args) => {
      const home = path.join(dir, label);
      fs.mkdirSync(home, { recursive: true });
      const p = spawn(bin, ['--headless', '--audio-driver', 'Dummy', '--main-pack', pack, ...args], { env: { ...process.env, HOME: home, XDG_DATA_HOME: home, XDG_CONFIG_HOME: home, XDG_CACHE_HOME: home } });
      p.text = '';
      p.over = new Promise((done) => p.on('exit', done));
      for (const o of [p.stdout, p.stderr]) o.on('data', (d) => { p.text += d; });
      p.says = async (re, ms) => { for (const t = Date.now(); Date.now() - t < ms && !re.test(p.text) && p.exitCode === null && p.signalCode === null;) await nap(50); return re.test(p.text); };
      all.push(p);
      return p;
    };
    const port = 20000 + Math.floor(Math.random() * 20000);
    const host = async (save, more = []) => {
      const p = run('host', ['-s', 'res://scripts/war_host.gd', '--', '--offline', `--port=${port}`, `--save=${path.join(dir, save)}`, ...more]);
      if (!await p.says(/HOST (ready|fail sealed)/, 30000)) notes.push(`server: ${p.text.slice(-400)}`);
      return p;
    };
    let ok = true;
    const need = (what, pass, more = '') => { notes.push(`${pass ? 'ok  ' : 'FAIL'} ${what}${more === '' ? '' : ` ${typeof more === 'string' ? more : JSON.stringify(more)}`}`.slice(0, 300)); ok = ok && !!pass; };
    try {
      await play({ dir, port, host, run, need, notes });
    } finally {
      all.forEach((p) => p.kill('SIGKILL'));
      await Promise.all(all.map((p) => p.over));
      fs.rmSync(dir, { recursive: true, force: true });
    }
    for (const p of all) for (const l of p.text.split('\n')) if (/SCRIPT ERROR|Parse Error/.test(l)) { ok = false; notes.push(l.slice(0, 200)); }
    return { ok, notes };
  }

  // One line to the server, as a game speaks it.
  const { WebSocket } = require('ws');
  const sha = (t) => crypto.createHash('sha256').update(t).digest('hex');
  class Line {
    constructor(port) {
      this.got = [];
      this.open = true;
      this.ws = new WebSocket(`ws://127.0.0.1:${port}`);
      this.ws.on('message', (d) => this.got.push(JSON.parse(d)));
      this.ws.on('close', () => { this.open = false; });
      this.ws.on('error', () => { this.open = false; });
      this.up = new Promise((done) => { this.ws.on('open', done); this.ws.on('error', done); });
    }
    async say(m) { await this.up; if (this.ws.readyState === 1) this.ws.send(JSON.stringify(m)); }
    async hears(test, ms = 8000) {
      for (const t = Date.now(); Date.now() - t < ms;) {
        const m = this.got.find(test);
        if (m) return m;
        if (!this.open) return this.got.find(test);
        await nap(20);
      }
      return undefined;
    }
    close() { this.ws.terminate(); }
  }
  const proof = (seal, said) => crypto.createHmac('sha256', seal).update(said).digest('hex');
  // Say who we are, by proof: how is "hi" to come in or "look" to look in.
  async function known(port, key, how, change = (m) => m) {
    const l = new Line(port);
    await l.say({ k: 'who' });
    const r = await l.hears((m) => m.k === 'realm');
    if (!r) return l;
    const seal = sha(key);
    const id = `p${seal.slice(0, 12)}`;
    l.id = id;
    l.realm = r.realm;
    l.nonce = r.n;
    await l.say(change({ k: how, id, p: proof(seal, `${r.n}|${r.realm}|${id}`), v: seal, name: 'Trial', w: '', r: '', wear: ['', ''] }));
    l.in = await l.hears((m) => ['in', 'full', 'stranger', 'glance'].includes(m.k));
    return l;
  }
  const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

  // What a raid did, as far as anybody of the clan saw it, on a map with one thing to pin (raid_scar_bot.gd).
  scenario('war-scar', 'the scar map: a sack\'s trail stops where somebody of the clan last saw it, the shared war\'s events make the same record as a story raid\'s, it is shown before the written report, one thing is pinned at a time and pays nothing, and it is kept in the save and found again', async () => native(async ({ run, need }) => {
    const p = run('player', ['--', '--autoplay=gather', '--start=raid', '--offline', '--war-bot=s']);
    await p.says(/WARO s done/, 180000);
    const rows = [...p.text.matchAll(/^WARO s (\w+) ok=(\w+)(.*)$/gm)];
    for (const m of rows) need(m[1], m[2] === 'true', m[3].trim());
    need('every step was taken', rows.length === 15 && /WARO s done/.test(p.text), `${rows.length} rows`);
  }));

  // The clan's page of a story save, with a war's server looked in on: nothing of the story moves (realm_look_bot.gd).
  scenario('war-look', 'from a story save with a raid of its own under way, the clan page looks in on a server on this machine and shows the clan founded there, its two people and who is about; orders are refused; the server is killed and started again meanwhile; afterwards the story\'s data, its save on disk, the hero\'s place and the raid are what they were, and the raid ends once', async () => native(async ({ dir, port, host, run, need, notes }) => {
    let h = await host('open.json', ['--fresh', '--code=AAAAA']);
    const game = (role, more) => run('player', ['--', '--autoplay=gather', `--war-at=127.0.0.1:${port}`, `--war-bot=${role}`, ...more]);
    const g = game('g', ['--start=war', '--offline']);
    const got = await g.says(/WARO g code=(\w+)/, 90000);
    need('a clan founded in the shared war', got && /WARO g session ok=true/.test(g.text), got ? '' : g.text.slice(-300));
    const code = (g.text.match(/WARO g code=(\w+)/) || [])[1];
    const friend = new Line(port);
    await friend.say({ k: 'hi', key: crypto.randomBytes(16).toString('hex'), name: 'Friend', w: '', r: '', wear: ['', ''] });
    await friend.hears((m) => m.k === 'in');
    await friend.say({ k: 'o', i: 1, c: { do: 'join', code } });
    await Promise.race([g.over, nap(60000)]);
    const beat = setInterval(() => friend.say({ k: 'p', t: 1 }), 2000);
    try {
      const l = game('l', ['--start=raid', '--offline']);
      need('the page asks for the server to be killed', await l.says(/WARO l kill/, 90000), l.text.slice(-300));
      h.kill('SIGTERM');
      await Promise.race([h.over, nap(5000)]);
      h.kill('SIGKILL');
      await h.over;
      const save = path.join(dir, 'open.json');
      const was = JSON.parse(fs.readFileSync(save, 'utf8'));
      await l.says(/WARO l start/, 40000);
      h = await host('open.json');
      await l.says(/WARO l done/, 120000);
      for (const m of l.text.matchAll(/^WARO l (\w+) ok=(\w+)(.*)$/gm)) need(m[1], m[2] === 'true', m[3].trim());
      const names = [...l.text.matchAll(/^WARO l (\w+) ok=true/gm)].map((m) => m[1]);
      need('every step was taken', names.length === 14 && /WARO l done/.test(l.text), names.join(' '));
      h.kill('SIGTERM');
      await Promise.race([h.over, nap(5000)]);
      const is = JSON.parse(fs.readFileSync(save, 'utf8'));
      const goods = (d) => JSON.stringify([Object.keys(d.folk).sort(), Object.values(d.clans).map((c) => [c.name, c.vault.items, Object.keys(c.members), c.log])]);
      need('the server kept nobody new and changed nothing for having been looked at', goods(was) === goods(is), goods(is).slice(0, 160));
    } finally { clearInterval(beat); friend.close(); }
  }));

  scenario('war-receipts', 'a sealed war: the server issues the goods and keeps every bag; an order is numbered for good and done once, and its receipt is the same when it is asked again on another line, after a clean stop, and after a crash with the order done but not saved, saved but not answered, and answered; nobody comes in by another\'s name, an old proof or an old game\'s key; an open war is not made into a sealed one', async () => native(async ({ dir, port, host, need }) => {
    const key = crypto.randomBytes(16).toString('hex');
    const save = path.join(dir, 'sealed.json');
    const disk = () => JSON.parse(fs.readFileSync(save, 'utf8'));
    let h = await host('sealed.json', ['--sealed', '--fresh', '--code=AAAAA']);
    let l = await known(port, key, 'hi');
    need('in by proof, supplies issued', l.in && l.in.k === 'in' && l.in.seq === 0 && l.in.bag.oak_log === 60, l.in);
    const ask = async (line, seq, c) => {
      const from = line.got.length;
      await line.say({ k: 't', realm: line.realm, seq, c });
      return line.hears((m) => m.k === 'r' && m.seq === seq && line.got.indexOf(m) >= from);
    };
    // To the nearest free square, at a pace feet have.
    const walk = async (line, x, z) => {
      let at = [line.in.x, line.in.z];
      let n = line.in.n;
      for (let i = 0; i < 400 && Math.hypot(x - at[0], z - at[1]) > 1; i++) {
        const back = line.got.filter((m) => m.k === 'back').pop();
        if (back && back.n > n) { n = back.n; at = [back.x, back.z]; }
        const d = Math.hypot(x - at[0], z - at[1]);
        const step = Math.min(d, 100);
        at = [Math.round(at[0] + (x - at[0]) / d * step), Math.round(at[1] + (z - at[1]) / d * step)];
        await line.say({ k: 'f', x: at[0], z: at[1], yaw: 0, up: 0, dx: 0, dz: 0, n, s: 0, b: 0 });
        await nap(75);
      }
      await nap(200);
    };
    await walk(l, 7000, 3000);
    const found = await ask(l, 1, { do: 'found', name: 'Night Herons', mask: 'crow', cord: 'vermilion', square: [3, 1], gate: 0, vault_at: [66, 33] });
    need('a clan is founded, with a receipt', found && found.ok, found);
    const put = { do: 'put', id: 'oak_log', n: 9 };
    const a = await ask(l, 2, put);
    need('on disk by the time it is answered', a && a.ok && disk().ledger[l.id].seq === 2 && disk().ledger[l.id].bag.oak_log === 51, a);
    need('asked twice, done once', same(await ask(l, 2, put), a) && disk().ledger[l.id].bag.oak_log === 51);
    need('more than was issued is refused', (await ask(l, 3, { do: 'put', id: 'oak_log', n: 5000 })).ok === false && disk().ledger[l.id].bag.oak_log === 51);
    await l.say({ k: 'o', i: 1, c: { do: 'put', id: 'oak_log', n: 5 } });
    need('an order of the old kind, from a bag of its own, is refused', !!await l.hears((m) => m.k === 'no') && disk().ledger[l.id].bag.oak_log === 51);
    await l.say({ k: 't', realm: 'another', seq: 4, c: put });
    await nap(500);
    need('an order for another realm is not heard', disk().ledger[l.id].seq === 3);

    // Who is who.
    const b = await known(port, crypto.randomBytes(16).toString('hex'), 'hi', (m) => ({ ...m, id: l.id }));
    need('another key does not come in under this name', b.in && b.in.k === 'full', b.in);
    const c = await known(port, key, 'hi', (m) => ({ ...m, p: proof(sha(key), `${l.nonce}|${l.realm}|${l.id}`) }));
    need('nor does a proof heard before', c.in && c.in.k === 'full' && l.open, c.in);
    const d = new Line(port);
    await d.say({ k: 'hi', key, name: 'Old', w: '', r: '', wear: ['', ''] });
    need('nor an old game that sends its key', !!await d.hears((m) => m.k === 'full'));
    for (const x of [b, c, d]) x.close();

    // The line drops with the answer on its way; the order is asked again on the next.
    await l.say({ k: 't', realm: l.realm, seq: 4, c: put });
    l.close();
    l = await known(port, key, 'hi');
    let r = await ask(l, 4, put);
    need('a dropped line, asked again', r && r.ok && disk().ledger[l.id].bag.oak_log === 42 && disk().ledger[l.id].seq === 4, r);

    // A stop in order, and a crash at each point of an order's way.
    h.kill('SIGTERM');
    await Promise.race([h.over, nap(5000)]);
    h.kill('SIGKILL');
    await h.over;
    let oak = 42;
    let seq = 4;
    for (const at of ['applied', 'saved', 'told']) {
      seq++;
      h = await host('sealed.json', ['--sealed', `--die-at=${at}`, `--die-seq=${seq}`]);
      l = await known(port, key, 'hi');
      need(`${at}: come back to ${oak} logs and order ${seq - 1}`, l.in && l.in.k === 'in' && l.in.seq === seq - 1 && l.in.bag.oak_log === oak, l.in && [l.in.seq, l.in.bag]);
      await l.say({ k: 't', realm: l.realm, seq, c: put });
      const first = await l.hears((m) => m.k === 'r' && m.seq === seq, 5000);
      await Promise.race([h.over, nap(5000)]);
      const kept = disk().ledger[l.id];
      need(`${at}: it died there, ${at === 'told' ? 'answered' : 'with no answer'}`, h.signalCode === 'SIGKILL' && (at === 'told' ? first && first.ok : !first) && kept.seq === (at === 'applied' ? seq - 1 : seq), [h.signalCode, first, kept.seq]);
      h = await host('sealed.json', ['--sealed']);
      l = await known(port, key, 'hi');
      r = await ask(l, seq, put);
      const again = await ask(l, seq, put);
      oak -= 9;
      const clan = Object.values(disk().clans).find((s) => s.name === 'Night Herons');
      need(`${at}: asked again, done once`, r && r.ok && same(r, again) && (at !== 'told' || same(r, first)) && disk().ledger[l.id].bag.oak_log === oak && clan.vault.items.oak_log === 60 - oak, [r, clan && clan.vault.items]);
      h.kill('SIGKILL');
      await h.over;
    }

    // A save that cannot be written brings no receipt, and it comes once it can.
    h = await host('sealed.json', ['--sealed']);
    l = await known(port, key, 'hi');
    seq++;
    fs.mkdirSync(`${save}.new`);
    const shut = await ask(l, seq, put);
    fs.rmdirSync(`${save}.new`);
    const late = await l.hears((m) => m.k === 'r' && m.seq === seq, 8000);
    need('no receipt while the disk refuses, and one when it does not', !shut && late && late.ok && disk().ledger[l.id].seq === seq, [shut, late]);

    // Looking in: nobody is put on the land.
    const look = await known(port, key, 'look');
    need('a look brings the clan and moves nobody', look.in && look.in.k === 'glance' && look.in.clan.name === 'Night Herons' && l.open && !l.got.some((m) => m.k === 'full'), look.in && Object.keys(look.in));
    const who = await known(port, crypto.randomBytes(16).toString('hex'), 'look');
    need('a stranger\'s look brings nothing and leaves nothing', who.in && who.in.k === 'glance' && who.in.known === false && !disk().folk[who.id] && !disk().seals[who.id], who.in);
    const spy = await known(port, crypto.randomBytes(16).toString('hex'), 'look', (m) => ({ ...m, id: l.id }));
    need('a look under another\'s name is refused', spy.in && spy.in.k === 'stranger', spy.in);
    h.kill('SIGKILL');
    await h.over;

    // An open war stays one, and an unreadable save is kept.
    h = await host('open.json', ['--fresh']);
    const old = new Line(port);
    await old.say({ k: 'hi', key, name: 'Old', w: '', r: '', wear: ['', ''] });
    need('an open war still takes the older game', !!await old.hears((m) => m.k === 'in'));
    const oldLook = await known(port, key, 'look');
    need('and can be looked in on by the same key, never sent', oldLook.in && oldLook.in.k === 'glance' && oldLook.in.known === true, oldLook.in);
    await nap(6000);
    h.kill('SIGKILL');
    await h.over;
    const text = fs.readFileSync(path.join(dir, 'open.json'), 'utf8');
    h = await host('open.json', ['--sealed']);
    await Promise.race([h.over, nap(8000)]);
    need('it is not made into a sealed one', /HOST fail sealed/.test(h.text) && fs.readFileSync(path.join(dir, 'open.json'), 'utf8') === text);
    fs.writeFileSync(path.join(dir, 'open.json'), text.slice(0, 200));
    fs.rmSync(path.join(dir, 'open.json.old'), { force: true });
    h = await host('open.json');
    need('a save that cannot be read is kept', fs.existsSync(path.join(dir, 'open.json.bad')));
  }), true);

  return { Line, known, nap, native, same };  // tools/check/realm.js speaks to the same server
};
