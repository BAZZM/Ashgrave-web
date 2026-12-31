'use strict';

module.exports = function register({ errorNotes, fs, lineOf, parseBoss, path, scenario, sleep }) {
  // ---- 4b5. Neil the Seal (neil.gd, data/neil.json; neil_bot.gd for his places and his clock, boss_bot.gd for the fight).
  // He lies down by the hero, FIGHT starts his duel, the win lays a piece of NEILSEAL ARMOUR on the ground and he is gone;
  // he stays away while the slot lasts and lies somewhere else in the next. NEIL_SHOTS=DIR takes his pictures.
  scenario('neil', 'Neil the Seal: 144 slots each have him on open ground all over the land; he stands, FIGHT starts his duel, the win drops a piece of his armour; he is away until the next slot and then somewhere else', async (ctx) => {
    const shots = process.env.NEIL_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('neil', shots ? { width: 817, height: 645, dpr: 1 } : undefined);
    if (shots) c.look = 'cel';
    c.stopRe = /^NEILBOT end/;
    const args = ['--start=act3', '--autoplay=gather', '--neil=here', '--neil-bot', '--boss-bot=neil'];
    if (shots) args.push('--boss-hold=5', '--boss-view=5');
    await c.start(ctx.base, args, [relay.url]);
    let taken = 0;
    const end = Date.now() + 240 * 1000;
    while (Date.now() < end && !c.find(/^NEILBOT end/) && !c.errors.length) {
      await sleep(250);
      const due = shots ? c.lines.filter((l) => /^(BOSS (shot|view)|NEILBOT next standing)/.test(l)) : [];
      if (taken < due.length) {
        await sleep(1500);
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `neil-${++taken}.png`) }).catch(() => {});
      }
    }
    const a = parseBoss(c.lines);
    const of = (what) => ((a[what] || {}).neil || [])[0] || {};
    const [me, du, dn] = [of('meet'), of('duel'), of('done')];
    const survey = lineOf(c.lines, /^NEILBOT survey/) || 'no survey';
    const away = lineOf(c.lines, /^NEILBOT away/) || 'no line';
    const next = lineOf(c.lines, /^NEILBOT next/) || 'no line';
    const loot = lineOf(c.lines, /^LOOT .*neilseal_/) || 'no line';
    const rows = [
      ['two days of slots', 'bad=0, 8 regions or more', survey, /bad=0 /.test(survey) && Number((/regions=(\d+)/.exec(survey) || [])[1]) >= 8],
      ['he stands, FIGHT on him', 'near=q_neil_* prompt=FIGHT standing=1', `near=${me.near} prompt=${me.prompt} standing=${me.standing}`, String(me.near).startsWith('q_neil_') && me.prompt === 'FIGHT' && me.standing === '1'],
      ['his own duel', 'Neil_the_Seal guardian slams>=1', `${du.name} ${du.kind} slams=${du.slams} hp=${du.hp}`, du.name === 'Neil_the_Seal' && du.kind === 'guardian' && Number(du.slams) >= 1],
      ['won: gone, a kill', 'left=0 kills=1', `left=${dn.left} kills=${dn.kills}`, dn.left === '0' && dn.kills === '1'],
      ['a piece of NEILSEAL ARMOUR', 'LOOT ... neilseal_*', loot, /neilseal_/.test(loot)],
      ['away for the rest of the slot', 'standing=0', away, /standing=0$/.test(away)],
      ['somewhere else in the next', 'standing=1 moved>=20', next, /standing=1 /.test(next) && Number((/moved=(\d+)/.exec(next) || [])[1]) >= 20],
    ];
    const notes = errorNotes([c]);
    await c.close();
    const ok = notes.length === 0 && rows.every((r) => r[3]);
    for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    return { ok, notes };
  }, true);

  // ---- 4b6. Mac, whom nobody beats (mac.gd, mac_fight.gd, data/mac.json; mac_bot.gd; docs/MAC.md). Each of his five rounds is
  // ended by another way a foe can lose the last of its health; he gets up from all of them, goes home after the fifth, and the
  // fight is a loss. MAC_SHOTS=DIR takes his pictures.
  scenario('mac', 'Mac, the boss nobody beats: he stands by his slate, FIGHT starts his duel, a cut, an execution, the surge, a burn and a bare finisher each only end a round, and after five he goes home and the fight is lost', async (ctx) => {
    const shots = process.env.MAC_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('mac', shots ? { width: 1100, height: 760, dpr: 2 } : undefined);
    if (shots) c.look = 'cel';
    c.stopRe = /^MACBOT end/;
    await c.start(ctx.base, ['--start=act3', '--autoplay=gather', '--mac', `--mac-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
    let taken = 0;
    const end = Date.now() + 240 * 1000;
    while (Date.now() < end && !c.find(/^MACBOT end/) && !c.errors.length) {
      await sleep(200);
      const due = shots ? c.lines.filter((l) => /^(MACBOT (view|round)|MAC home time)/.test(l)) : [];
      if (taken < due.length) {
        if (/view/.test(due[taken])) await sleep(1500);
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `mac-${++taken}.png`) }).catch(() => {});
      }
    }
    const met = lineOf(c.lines, /^MACBOT meet/) || 'no line';
    const after = lineOf(c.lines, /^MACBOT after/) || 'no line';
    const result = lineOf(c.lines, /^RESULT /) || 'no line';
    const cleared = c.lines.filter((l) => /^MAC cleared/.test(l)).length;
    const tried = c.lines.filter((l) => /^MACBOT try/.test(l)).length;
    const rows = [
      ['he stands by his slate, FIGHT on him', 'near=q_mac_0 prompt=FIGHT slate=true', met, /near=q_mac_0 prompt=FIGHT .*slate=true/.test(met)],
      ['five ways to finish him, five rounds', '5 of 5', `${cleared} of ${tried}`, cleared === 5 && tried === 5],
      ['the fight is lost', 'RESULT lose Mac', result.slice(0, 60), result.startsWith('RESULT lose Mac')],
      ['he still stands, nothing counts as a win, the hero is home', 'standing=1 best=5 fell=1 won=0 home=true', after, /standing=1 best=5 fell=1 won=0 .*home=true/.test(after)],
      ['his spare glasses are the hero\'s', 'spares=true', lineOf(c.lines, /^MAC after/) || 'no line', /spares=true/.test(lineOf(c.lines, /^MAC after/) || '')],
    ];
    const notes = errorNotes([c]);
    await c.close();
    const ok = notes.length === 0 && rows.every((r) => r[3]);
    for (const [label, spec, got, good] of rows) notes.push(`${good ? 'ok ' : 'BAD'} ${label}: ${got}  (spec ${spec})`);
    return { ok, notes };
  }, true);

  // ---- 4b7. Harry the tradesman (harry.gd, world_hud_harry.gd, data/harry.json; harry_bot.gd; docs/HARRY.md): his page is
  // pressed as a pointer presses it, and each odd thing is used and read. HARRY_SHOTS=DIR takes his pictures.
  scenario('harry', 'Harry the tradesman: his cart stands on clear ground, his page sells and runs out, and the long weight, elbow grease, steam, skyhook, tartan paint, glass hammer and box of nowt each do their thing', async (ctx) => {
    const shots = process.env.HARRY_SHOTS || '';
    const relay = await ctx.newRelay();
    const c = await ctx.client('harry', shots ? { width: 1100, height: 760, dpr: Number(process.env.HARRY_DPR || 1) } : undefined);
    c.look = 'cel';
    c.stopRe = /^HARRYBOT end/;
    await c.start(ctx.base, ['--start=act2', '--autoplay=gather', `--harry-bot=${shots ? 'show' : 'ways'}`], [relay.url]);
    let taken = 0;
    const end = Date.now() + 240 * 1000;
    while (Date.now() < end && !c.find(/^HARRYBOT end/) && !c.errors.length) {
      await sleep(100);
      const due = shots ? c.lines.filter((l) => /^HARRYBOT view/.test(l)) : [];
      if (taken < due.length) {
        fs.mkdirSync(shots, { recursive: true });
        await c.page.screenshot({ path: path.join(shots, `harry-${due[taken++].split(' ')[2]}.png`) }).catch(() => {});
      }
    }
    const notes = errorNotes([c]);
    const want = ['ground', 'near', 'hello', 'page', 'bought', 'gone', 'wait_begins', 'long_weight', 'elbow_grease', 'tartan_paint', 'box_of_nowt', 'screwdriver', 'trade_price', 'steam_bucket', 'skyhook', 'glass_hammer', 'clear_air', 'in_view'];
    let good = notes.length === 0;
    for (const w of want) {
      const line = c.find(new RegExp(`^HARRYBOT ${w} `)) || 'no line';
      const ok = / ok=true/.test(line);
      good = good && ok;
      notes.push(`${ok ? 'ok ' : 'BAD'} ${line === 'no line' ? w + ': no line' : line.replace('HARRYBOT ', '')}`);
    }
    await c.close();
    return { ok: good, notes };
  }, true);
};
