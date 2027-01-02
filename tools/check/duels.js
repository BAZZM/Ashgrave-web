'use strict';

module.exports = function register({ errorNotes, fs, lineOf, makeContext, path, pvp, scenario, sleep, solo, waitUntil }) {
  // ---- 2. solo duels

  const expectResult = (re) => (lines) => {
    const l = lineOf(lines, /^RESULT /);
    return re.test(l) ? null : `expected ${re}, got: ${l}`;
  };

  scenario('duel-win', 'a bot beats a Field Thrall in a standalone duel', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--wild=thrall'], finish: /^RESULT /, seconds: 120,
    verify: expectResult(/^RESULT win Field Thrall .* foes=1$/),
  }));

  scenario('duel-loss', 'an idle bot loses a standalone duel', (ctx) => solo(ctx, {
    args: ['--autoplay=idle', '--wild=thrall'], finish: /^RESULT /, seconds: 120,
    verify: expectResult(/^RESULT lose Field Thrall .* foes=0$/),
  }));

  scenario('duel-gear', 'a bot with bow, spell and skills beats a bandit', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--wild=bandit', '--equip=hunters_bow,ember_bolt', '--skills=20'], finish: /^RESULT /, seconds: 150,
    verify: expectResult(/^RESULT win Gibbet Wood Bandit /),
  }));

  scenario('gear', 'dungeon gear (docs/GEAR_EFFECTS.md): ranks, fusing, spares, a hall\'s drops and its door\'s skills by the rules; then duels where a bot bleeds, burns, mends, takes a blow on a paper double and wards, and where thorns, a mirror, a snare and a keen edge do their work; and Old Sumi\'s set: eleven pieces, each drawn, dropping, fusing and in the hero\'s hand; and what every whole set and ring does of its own', async (ctx) => {
    const wants = [
      [['--autoplay=gather', '--gear-test'], /^GEARTEST DONE/, (lines) => {
        const bad = lines.filter((l) => /^GEARTEST FAIL/.test(l));
        return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^GEARTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^GEARTEST ok/.test(l)).length > 30 ? null : 'the rules did not all run')
          || (new Set(lines.map((l) => (/^MJ weapon (sumi_\w+) in /.exec(l) || [])[1]).filter(Boolean)).size === 8 ? null : 'not all eight sumi blades came into the hand');
      }],
      [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.9', '--equip=unwritten_pair,heron_kasa,heron_robe,heron_lily', '--fx=bleed,double,frost_ward'], /^GEARFX /,
        (lines) => (lines.some((l) => /^GEARFX mended=(?!0\.0 )\S+ bled=[1-9].* doubles=[1-9].* warded=[1-9]/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
      [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.6', '--fx=thorns,mirror,snare,keen,steady,shock'], /^GEARFX /,
        (lines) => (lines.some((l) => /^GEARFX .* (thorned=(?!0\.0 )\S+ .*|snared=[1-9]\d* .*|keen=[1-9])/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
      [['--autoplay=perfect', '--wild=thirteenth', '--skills=18', '--fx=mirror'], /^GEARFX /,
        (lines) => (lines.some((l) => /^GEARFX .* mirrored=(?!0\.0 )\S+/.test(l)) ? null : lines.filter((l) => /^GEARFX/.test(l)).join() || 'no GEARFX line')],
      // A whole set and a ring at work (procs.gd WORN): the ring takes garlic for every blow, the set its stones.
      [['--autoplay=x', '--wild=abbess', '--skills=20', '--botmiss=0.7', '--equip=antler_helm,cairn_plate,kerbstone,tight_ring', '--garlic=500'], /^PROCS /,
        (lines) => (lines.some((l) => /^PROCS cairn=[1-9]\d* tight_ring=[1-9]/.test(l)) ? null : lines.filter((l) => /^PROCS/.test(l)).join() || 'no PROCS line')],
      [['--autoplay=x', '--wild=bandit', '--skills=20', '--equip=reet_big_brush,tall_hat,good_smock,unfinished_scroll'], /^RESULT /, expectResult(/^RESULT win Gibbet Wood Bandit /)],
    ];
    const runs = await Promise.all(wants.map(([args, finish, verify]) => solo(ctx, { args, finish, seconds: 200, verify })));
    return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
  });

  scenario('arms', 'generated weapons (docs/ARMS.md): the same seed is the same weapon, bounds by level, 2,000 names, the bag and its cap, saves, fusing, the stand-in other players see; then a duel won with one', async (ctx) => {
    const runs = await Promise.all([
      solo(ctx, { args: ['--autoplay=gather', '--arms-test'], finish: /^ARMSTEST DONE/, seconds: 200, verify: (lines) => {
        const bad = lines.filter((l) => /^ARMSTEST FAIL/.test(l));
        return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^ARMSTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^ARMSTEST ok/.test(l)).length > 45 ? null : 'the rules did not all run');
      } }),
      solo(ctx, { args: ['--autoplay=x', '--wild=bandit', '--skills=20', '--forge=7:16:rarity=legend,quirk=oversized,family=greatsword'], finish: /^RESULT /, seconds: 150,
        verify: (lines) => (lines.some((l) => /^FORGED f_00000007 .*"quirk":"oversized"/.test(l)) ? null : 'no FORGED line') || expectResult(/^RESULT win Gibbet Wood Bandit /)(lines) }),
    ]);
    return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
  });

  const WEAR = ['helm', 'armour', 'shield'].map((slot, i) => `--forge-wear=${i + 1}:16:slot=${slot},school=root_court,rarity=epic,effect=steady,quirk=`);
  scenario('wear', 'generated armour (docs/ARMS.md, "Armour"): quiet until its pack is here, the same seed is the same piece, bounds by level, every school\'s bonus with two pieces, three and its blade, the cap, saves, fusing, the stand-ins; then a duel won in three Old Pine pieces, whose thorns are the set\'s alone', async (ctx) => {
    const runs = await Promise.all([
      solo(ctx, { args: ['--autoplay=gather', '--wear-test'], finish: /^WEARTEST DONE/, seconds: 200, verify: (lines) => {
        const bad = lines.filter((l) => /^WEARTEST FAIL/.test(l));
        return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^WEARTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^WEARTEST ok/.test(l)).length > 75 ? null : 'the rules did not all run');
      } }),
      solo(ctx, { args: ['--autoplay=x', '--wild=keeper', '--skills=20', '--botmiss=0.75', '--forge=4:16:school=root_court', ...WEAR], finish: /^GEARFX /, seconds: 150,
        verify: (lines) => (lines.some((l) => /^WEARSET root_court 3\/3 blade=true thorns \+6%/.test(l)) ? null : 'no WEARSET line') || expectResult(/^RESULT win Ruin Keeper /)(lines)
          || (lines.some((l) => /^GEARFX .* thorned=(?!0\.0 )\S+/.test(l)) ? null : 'no thorns: ' + lines.filter((l) => /^GEARFX/.test(l)).join()) }),
    ]);
    return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
  });

  // The duels count each proc's fires: `PROCS id=n ...`. The perfect robot parries, returns shots and breaks guards every time.
  scenario('procs', 'a weapon\'s procs (docs/GEAR_EFFECTS.md, "Procs"): every one of them set off by the rules, with stacks, cooldowns and caps; then duels where they fire: parries, chains, dodges and blows taken, returned shots, and a group\'s kills; none against a player', async (ctx) => {
    const fired = (...ids) => (lines) => {
      const l = lineOf(lines, /^PROCS /) || 'no PROCS line';
      const quiet = ids.filter((id) => !new RegExp(` ${id}=[1-9]`).test(l));
      return quiet.length ? `${quiet.join(', ')} never fired: ${l}` : null;
    };
    const wants = [
      [['--autoplay=gather', '--procs-test'], /^PROCTEST DONE/, (lines) => {
        const bad = lines.filter((l) => /^PROCTEST FAIL/.test(l));
        return bad.length ? bad.slice(0, 4).join(' | ') : (lines.some((l) => /^PROCTEST DONE fails=0$/.test(l)) && lines.filter((l) => /^PROCTEST ok/.test(l)).length >= 30 ? null : 'the rules did not all run');
      }],
      [['--autoplay=perfect', '--wild=thirteenth', '--skills=18', '--procs=answering_steel:3,borrowed_thunder:3,kettle_smoke:3'], /^PROCS /, fired('answering_steel', 'borrowed_thunder', 'kettle_smoke')],
      [['--autoplay=x', '--wild=abbess', '--skills=14', '--botmiss=0.7', '--procs=third_bell:3,red_bargain:2,shed_skin:1'], /^PROCS /, fired('third_bell', 'red_bargain', 'shed_skin')],
      [['--autoplay=perfect', '--party=bandit,poacher,bandit', '--skills=14', '--procs=tally_cord:3,arrow_tithe:3,merit_beads:3'], /^PROCS /, fired('tally_cord', 'arrow_tithe', 'merit_beads')],
    ];
    const runs = await Promise.all(wants.map(([args, finish, verify]) => solo(ctx, { args, finish, seconds: 200, verify })));
    const versus = await pvp(ctx, 1, ['--procs=third_bell:3,glass_oath:3']);
    if (!versus.lines.some((l) => /^DUELEND /.test(l)) || versus.lines.some((l) => /^PROCS /.test(l))) { versus.ok = false; versus.notes.push('procs were at work against a player, or that duel never ended'); }
    runs.push(versus);
    return { ok: runs.every((r) => r.ok), notes: runs.flatMap((r) => r.notes) };
  });
  // Every single boss's trick between its blows (docs/BOSS_ACTS.md), answered rightly by the robot, and nine answered wrongly.
  // A fight stops at the first line that says how it went; one with no line by its end failed. Two at a time.
  // --surge: the fight begins with the surge full. duel_arts.gd `_log` says what each strike did.
  scenario('surge-arts', 'the surge of each weapon family (docs/WEAPON_FAMILIES.md, "Surge arts"): a sure parry, four cuts, the heavy blow, REACH and the dodges, the long hold, the kettle and a whole opening reaped; the twin blades\' on ticks and the scythe\'s against three', async (ctx) => {
    const num = (l, k) => Number((new RegExp(`${k}=([\\d.]+)`).exec(l) || [0, NaN])[1]);
    const ARTS = [
      ['longsword', 'iron_longsword', (a) => a.sure.length || 'no sure parry'],
      ['twin', 'twin_fangs', (a) => (a.cut.length >= 3 && num(a.last[0], 'chain') === 3) || 'not four cuts in the chain'],
      ['greatsword', 'prize_leek', (a) => num(a.last[0], 'posture') - num(a.begin[0], 'posture') > 60 || 'no heavy blow to the posture'],
      ['polearm', 'watch_glaive', (a) => (a.own.length && num(a.begin[0], 'dodges') >= 3) || 'no REACH or no dodges'],
      ['chain', 'hook_and_chain', (a) => num(a.begin[0], 'open') > 3.5 || 'not held long'],
      ['staff', 'charm_staff', (a) => a.begin.some((l) => num(l, 'healed') > 0) || 'nothing healed', ['--wild=king', '--botmiss=0.6', '--train=dmg=0.3']],
      ['scythe', 'hay_reaper', (a) => a.own.length >= 3 || 'not every cut reaped'],
      ['twin', 'twin_fangs', (a) => a.cut.length >= 3 || 'not four cuts on ticks', ['--wild=brute', '--combat=tick', '--tickseed=3']],
      ['scythe', 'hay_reaper', () => true, ['--party=bandit,thrall,thrall']],
    ];
    const notes = [];
    let ok = true;
    for (let i = 0; i < ARTS.length; i += 3) {
      const runs = await Promise.all(ARTS.slice(i, i + 3).map(([family, weapon, want, foe]) => solo(ctx, {
        args: ['--autoplay=x', ...(foe || ['--wild=brute']), '--skills=16', `--equip=${weapon}`, '--surge'], finish: /^RESULT /, seconds: 200,
        verify: (lines) => {
          const a = { begin: [], cut: [], last: [], own: [], sure: [] };
          for (const l of lines) { const m = /^SURGE (\w+) (\w+) /.exec(l); if (m && m[1] === family && a[m[2]]) a[m[2]].push(l); }
          if (!a.begin.length || !a.last.length) return `${family}: no surge`;
          const said = want(a);
          return (said && typeof said !== 'string') ? expectResult(family === 'staff' ? /^RESULT / : /^RESULT win /)(lines) : `${family}: ${said || 'failed'}`;
        },
      })));
      ok = ok && runs.every((r) => r.ok);
      notes.push(...runs.flatMap((r) => r.notes));
    }
    return { ok, notes };
  });

  scenario('foe-reads', 'strong foes that notice a habit (docs/FOE_READS.md): parrying by rhythm meets a feint, dodging a blow that follows, blocking a heavy one, one cut a guarded side; the plain robot is paid for answering another way; never a weak foe, a group or a switched-off fight', async (ctx) => {
    const wants = [
      ['plain', ['--wild=gryker'], ['right parry', 'round'], []],
      ['parry', ['--wild=rustler', '--bothabit=parry'], ['notice parry', 'wrong parry'], []],
      ['dodge', ['--wild=crowlad', '--bothabit=dodge'], ['notice dodge', 'wrong dodge'], ['right dodge']],
      ['block', ['--wild=keeper', '--bothabit=block'], ['notice block', 'wrong block'], ['right block']],
      ['cut', ['--kind=elite', '--floor=3', '--bothabit=cut'], ['notice cut', 'turned'], ['round']],
      ['weak', ['--wild=wight', '--bothabit=dodge'], [], ['']],
      ['group', ['--party=gryker,gryker', '--bothabit=dodge'], [], ['']],
      ['off', ['--wild=crowlad', '--bothabit=dodge', '--noreads'], [], ['']],
    ];
    const notes = [];
    let ok = true;
    for (let i = 0; i < wants.length; i += 4) {
      const runs = await Promise.all(wants.slice(i, i + 4).map(([name, args, need, never]) => solo(ctx, {
        args: ['--autoplay=x', '--skills=16', '--train=dmg=0.3', '--botpace=0.4', ...args], finish: /^RESULT /, seconds: 200,
        verify: (lines) => {
          const said = lines.filter((l) => l.startsWith('READS ')).map((l) => l.slice(6));
          const gone = need.filter((w) => !said.some((l) => l.startsWith(w)));
          const odd = never.filter((w) => said.some((l) => l.startsWith(w)));
          return gone.length || odd.length ? `${name}: missing [${gone}], unwanted [${odd}] in [${said}]` : null;
        },
      })));
      ok = ok && runs.every((r) => r.ok);
      notes.push(...runs.flatMap((r) => r.notes));
    }
    return { ok, notes };
  });

  scenario('boss-acts', 'the bosses\' own tricks (docs/BOSS_ACTS.md): the toll, the bow, the stuck maul, the bolts, the Regent\'s orders, the tide, the breath, the verse, the grave, the ledger, the rocks, the dance, the stoop, the snore, the lights, the big finish, the three pulls, the ballot and the knocks, each answered; twelve answered wrongly', async (ctx) => {
    const tower = (n) => ['--kind=guardian', `--floor=${n}`, '--skills=25'];
    const wild = (id, lv = 30) => [`--wild=${id}`, `--skills=${lv}`];
    const runs = [
      ['toll', 'right', tower(1)], ['bow', 'right', tower(2)], ['stuck', 'right', [...tower(3), '--skills=14']], ['bolts', 'right', tower(4)], ['says', 'right', tower(5)],
      ['breath', 'right', wild('gaz')], ['ledger', 'right', wild('jamsheed')], ['dance', 'right', wild('dancing_bear')], ['stoop', 'right', wild('peregrine', 40)],
      ['legged', 'right', wild('rombald'), 'perfect'], ['verse', 'right', [...wild('precentor'), '--botmiss=0']], ['grave', 'right', wild('king', 35)],
      ['tide', 'wrong', [...wild('abbess', 45), '--botmiss=0.97']],
      ['snore', 'right', [...tower(1), '--act=snore']], ['lights', 'right', [...tower(1), '--act=lights']], ['flash', 'right', [...tower(1), '--act=flash']],
      ['snore', 'wrong', [...tower(1), '--act=snore']], ['lights', 'wrong', [...tower(1), '--act=lights']], ['flash', 'wrong', [...tower(1), '--act=flash']],
      ['pulls', 'right', wild('foreman')], ['ballot', 'right', wild('mayor_both', 35)], ['knock', 'right', wild('knocker_up')],
      ['pulls', 'wrong', wild('foreman')], ['ballot', 'wrong', wild('mayor_both', 35)], ['knock', 'wrong', wild('knocker_up')],
      ['toll', 'wrong', tower(1)], ['bow', 'wrong', tower(2)], ['bolts', 'wrong', tower(4)], ['says', 'wrong', tower(5)], ['breath', 'wrong', wild('gaz')], ['dance', 'wrong', wild('dancing_bear')],
    ];
    const rows = [];
    let next = 0;
    const worker = async () => {
      while (next < runs.length) {
        const [act, how, args, bot] = runs[next++];
        const want = new RegExp(`^ACT ${act} ${how}\\b`);
        let r;
        for (let go = 0; go < 2; go++) {  // the fight's own dice can end it before the trick comes: once more
          const own = makeContext(ctx.base);  // closed with its fight: two dozen pages left open slow the last ones down
          try { r = await solo(own.ctx, { args: [`--autoplay=${bot || 'x'}`, '--botmiss=0.2', ...args, `--acts=${how}`], finish: new RegExp(`${want.source}|^RESULT `), seconds: 90, verify: (lines) => (lines.some((l) => want.test(l)) ? null : 'no such line') }); } finally { await own.cleanup(); }
          if (r.ok) break;
        }
        rows.push([act, how, r]);
      }
    };
    await Promise.all([worker(), worker()]);
    const bad = rows.filter(([, , r]) => !r.ok);
    return { ok: !bad.length, notes: bad.length ? bad.flatMap(([act, how, r]) => [`${act} ${how}: ${r.notes.join(' | ')}`]) : [`${rows.length} fights, every trick answered as meant`] };
  }, true);

  scenario('duel-deflect', 'a bot sends an archer\'s arrows back (perfect deflects) and wins', (ctx) => solo(ctx, {
    args: ['--autoplay=perfect', '--wild=poacher', '--skills=20'], finish: /^RESULT /, seconds: 150,
    verify: expectResult(/^RESULT win .* perfect=[1-9]\d* .* hits_taken=0 /),
  }));

  scenario('duel-lock', 'a guardian\'s heavy blow, parried, binds the blades; the bot drags and overpowers it, and wins', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--kind=guardian', '--floor=3', '--skills=20', '--heavy'], finish: /^RESULT /, seconds: 200,
    verify: (lines) => (lines.some((l) => /^LOCK won/.test(l)) ? null : 'no LOCK won line') || expectResult(/^RESULT win Gravemaul /)(lines),
  }));

  scenario('duel-slam', 'a foe that only leaps and slams (red circle at the feet): the bot dodges every slam and wins', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--wild=thrall', '--slam', '--figures=kaykit'],  // this duel starts at boot: the default figures' first load (one long frame) would fall on the first slam
    finish: /^RESULT /, seconds: 150,
    verify: (lines) => (lines.some((l) => /^SLAM dodged/.test(l)) ? null : 'no SLAM dodged line') || expectResult(/^RESULT win .* hits_taken=0 /)(lines),
  }));

  // Tick combat (docs/TICK_COMBAT.md; `--combat=tick`, off by default): the duel runs on a fixed clock and the bot's fight
  // is decided by its own dice (`--tickseed=`), so the same seed must play the same fight tick for tick. Two runs of one
  // seed: both are won, and their "TICK <n> <what>" lines (every attack, parry, dodge, cut, opening and the end, with the
  // tick each fell on) are the same.
  scenario('duel-tick', 'tick combat (--combat=tick): a bot wins duels on the tick clock, and the same seed twice gives the same tick log', async (ctx) => {
    const notes = [];
    // A short fight that must be won, and a long one against a guardian (feints, heavy blows, blade locks, posture).
    for (const [name, args, want] of [
      ['thrall', ['--autoplay=x', '--wild=thrall', '--tickseed=7'], /^RESULT win Field Thrall .* foes=1$/],
      ['guardian', ['--autoplay=x', '--kind=guardian', '--floor=2', '--skills=20', '--tickseed=11'], /^RESULT \w+ /]]) {
      const logs = [];
      for (const run of [1, 2]) {
        let log = [];
        const res = await solo(ctx, {
          args: [...args, '--combat=tick'], finish: /^RESULT /, seconds: 200,
          verify: (lines) => { log = lines.filter((l) => /^TICK \d+ /.test(l)); return expectResult(want)(lines); },
        });
        if (!res.ok || process.env.TICK_LOG) notes.push(...res.notes.map((x) => `${name} run ${run}: ${x}`));
        if (process.env.TICK_LOG) notes.push(...log);
        if (!res.ok) return { ok: false, notes };
        logs.push(log);
      }
      const [a, b] = logs;
      notes.push(`${name}: ${a.length} tick log lines, the same in both runs; last: ${a[a.length - 1]}`);
      const need = ['atk', 'parry', 'cut', 'open', 'end'].filter((w) => !a.some((l) => new RegExp(`^TICK \\d+ ${w}\\b`).test(l)));
      if (need.length) return { ok: false, notes: [...notes, `${name}: tick log has no ${need.join(', ')} line`] };
      const at = a.findIndex((l, i) => l !== b[i]);
      if (at >= 0 || a.length !== b.length) {
        const i = at >= 0 ? at : Math.min(a.length, b.length);
        notes.pop();
        return { ok: false, notes: [...notes, `${name}: the two runs differ at line ${i + 1} (${a.length} and ${b.length} lines): "${a[i]}" and "${b[i]}"`] };
      }
    }
    return { ok: true, notes };
  });

  scenario('duel-pack', 'a duel against several foes at once runs to a result', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--wild=thrall', '--pack=2', '--skills=20'], finish: /^RESULT /, seconds: 180,
  }));

  // A group fight (duel_group.gd, docs/GROUP_FIGHTS.md): every member strikes, the bot answers flanks' blades toward them and
  // sends shots back. Tick combat, so that the bot's timing does not hang on the frame rate; then the same on the plain clock,
  // with a flank weak enough to die of its own arrow, and four foes held to two by a law. `flank=` counts the flanks' beats alone.
  function groupLine(lines) {
    const l = lineOf(lines, /^GROUP /);
    if (!l) return null;
    const pairs = (key) => Object.fromEntries((new RegExp(`(?:^| )${key}=(\\S+)`).exec(l) || ['', ''])[1].split(',').filter((x) => x.includes(':')).map((x) => x.split(':')).map(([k, v]) => [k, Number(v)]));
    const from = /(?: )from=(\S+)/.exec(l)[1].split(',').map((x) => Number(x.split(':')[1]));
    const num = (key) => Number(new RegExp(` ${key}=([\\d.]+)`).exec(l)[1]);
    return { line: l, from, flank: pairs('flank'), num, mend: pairs('mend'), landed: pairs('landed'), cut: pairs('cut'), mire: pairs('mire'), plays: pairs('plays') };
  }
  // Steps of a group scenario: [name, args, want(g, lines) -> what is wrong or null]; the bot plays each to a result.
  async function groupRuns(ctx, runs) {
    const notes = [];
    for (const [name, args, want] of runs) {
      const res = await solo(ctx, { args: [...(args.some((a) => a.startsWith('--autoplay=')) ? [] : ['--autoplay=x']), ...args], finish: /^RESULT /, seconds: 150,
        verify: (lines) => {
          const g = groupLine(lines);
          if (!g) return 'no GROUP line';
          const foes = /foes=(\d+)/.exec(lineOf(lines, /^RESULT /));
          return want(g, lines) || (/ result=win /.test(g.line) && Number(foes[1]) !== g.from.length ? `won, but ${foes[1]} kills banked of ${g.from.length}` : null);
        } });
      notes.push(...res.notes.map((n) => `${name}: ${n}`));
      if (!res.ok) return { ok: false, notes };
    }
    return { ok: true, notes };
  }
  scenario('duel-group', 'a mixed party fights at once: every member strikes, a flank is parried, a shot is sent back, a flank dies of one, a law caps the party, a fallen foe is revived', async (ctx) => {
    const runs = [
      ['mixed', ['--party=striker:brute,archer:poacher,striker:brute', '--skills=12', '--combat=tick', '--tickseed=5'], (g) =>
        (g.from.length !== 3 || g.from.some((n) => n < 1) ? 'a member of the party never struck' : null)
        || (g.flank.parry + g.flank.perfect < 1 ? 'no flank blade was parried' : null)
        || (g.flank.deflect < 1 ? 'no flank shot was deflected' : null)
        || (g.num('mingap') < 0.5 ? 'two beats landed too close together' : null)],
      ['shot kill', ['--party=keeper,poacher', '--skills=20', '--flankhp=0.02'], (g) => (g.num('shotkills') < 1 ? 'no flank died of its own shot' : null)],
      ['law', ['--party=thrall,thrall,thrall', '--skills=20', '--law=party:2'], (g) => (g.from.length !== 2 ? 'the party law was not kept' : null)],
      ['revive', ['--party=thrall,poacher,thrall', '--skills=12', '--revive=0', '--combat=tick', '--tickseed=5'], (g, lines) => (lines.some((l) => /^REVIVED 0/.test(l)) ? null : 'the first foe to fall never stood up again')],
    ];
    return groupRuns(ctx, runs);
  });

  // A party that beat the hero gives more room next time (duel_group.gd `mercy`): a defeat is counted, and a win wipes the count.
  scenario('duel-mercy', 'a defeat by a party is remembered, eases the next fight against it, and a win wipes it', (ctx) => groupRuns(ctx, [
    ['beaten', ['--party=keeper,seer,keeper', '--skills=1', '--botmiss=1', '--combat=tick', '--tickseed=3'], (g, lines) => (lines.some((l) => /^MERCY after=lose now=0 next=1/.test(l)) ? null : 'the defeat was not counted')],
    ['eased', ['--party=thrall,poacher,thrall', '--skills=12', '--mercy=2', '--combat=tick', '--tickseed=5'], (g, lines) => (g.num('mercy') !== 2 ? 'the ease was not on' : null)
      || (g.num('mingap') < 0.95 ? 'two beats landed closer than the eased gap' : null) || (lines.some((l) => /^MERCY after=win now=2 next=0/.test(l)) ? null : 'the win did not wipe the count')],
  ]));

  // A sworn party (groups.json `parties.sworn`, for heroes of 25 and up; duel_group.gd `sworn`): its captain calls plays of their own,
  // and its fall ends them. The same party unsworn has neither.
  scenario('duel-sworn', 'a sworn party stands above a level 30 hero, plays its captain\'s plays, and loses heart when the captain falls', (ctx) => groupRuns(ctx, [
    ['sworn', ['--sworn', '--party=pyre,pyre,tender', '--skills=30', '--combat=tick', '--tickseed=5', '--law=play_first:0.5'], (g, lines) =>
      (!/ sworn=lost/.test(g.line) ? 'the captain\'s fall was not felt' : null) || (!/plays=\S*sworn_/.test(g.line) ? 'no play of the captain\'s was seen' : null)
      || (lines.some((l) => /captain down/.test(l)) ? null : 'the party never faltered')],
    ['plain', ['--party=pyre,pyre,tender', '--skills=30', '--combat=tick', '--tickseed=5', '--law=play_first:0.5'], (g) => (/sworn/.test(g.line) ? 'a plain party behaved as a sworn one' : null)],
  ]));

  // The healer (duel_roles.gd): a chant left alone heals; one is broken by the sidearm, which flies at the healer by itself; one by
  // turning on the healer and cutting it.
  scenario('duel-group-heal', 'a healer mends its ally; the sidearm breaks a chant; so does turning on the healer', (ctx) => {
    const tick = ['--combat=tick', '--tickseed=3', '--law=play_first:0.5'];
    return groupRuns(ctx, [
      ['mended', ['--party=brute,mender', '--skills=8', '--botheal=0', ...tick], (g) => (g.mend.done < 1 || g.mend.healed < 1 ? 'no mend was completed' : null)],
      ['sidearm', ['--party=brute,mender', '--skills=12', '--botheal=1', '--equip=throwing_knives', ...tick], (g) =>
        (g.mend.broken < 1 ? 'no chant was broken' : null) || (g.mend.done > 0 ? 'a mend was completed all the same' : null)],
      ['faced', ['--party=brute,mender', '--skills=12', '--botheal=1', ...tick], (g) =>
        (g.num('switches') < 1 ? 'the bot never turned on the healer' : null) || (g.mend.broken < 1 ? 'no chant was broken' : null)],
    ]);
  });

  // The hexer: each seal, landed alone (`--seal=`), does what it says, and one is cut by a swipe down.
  scenario('duel-group-hex', 'each seal lands and does its work: Bind refuses the sealed parry, Mire stops the dodge refill, Veil hides the guides; a seal is cut', (ctx) => {
    const run = (seal, ...args) => [`--seal=${seal}`, '--party=gaz,hexer', '--skills=30', '--combat=tick', '--tickseed=3', '--law=seal_rest:1', ...args];
    return groupRuns(ctx, [
      ['bind', run('bind', '--botseal=1', '--botforget'), (g) => (g.landed.bind < 1 ? 'Bind never landed' : null) || (g.num('refused') < 1 ? 'the sealed parry was not refused' : null)],
      ['mire', run('mire', '--botseal=1', '--botspend'), (g) => (g.landed.mire < 1 ? 'Mire never landed' : null)
        || (g.mire.short < 1 ? 'the hero was never short of a dodge under Mire' : null) || (g.mire.refill > 0 ? 'dodges refilled under Mire' : null)],
      ['veil', run('veil', '--botseal=1'), (g, lines) => (g.landed.veil < 1 ? 'Veil never landed' : null) || (lines.some((l) => /^VEILED /.test(l)) ? null : 'the guides were not told to hide')],
      ['cut', run('veil'), (g) => (g.cut.veil < 1 ? 'no seal was cut' : null) || (g.landed.veil > 0 ? 'a seal landed on a bot that cuts them all' : null)],
    ]);
  });

  scenario('duel-tower', 'a tower guardian duel (floor 1) runs to a result', (ctx) => solo(ctx, {
    args: ['--autoplay=x', '--kind=guardian', '--floor=1'], finish: /^RESULT /, seconds: 180,
    verify: expectResult(/^RESULT \w+ The Cinder Warden /),
  }));

  // The camera fit (duel_fit.gd): every foe stands whole on the screen, its head and headgear under the name panel.
  // The first client starts a duel with the Abbess, then faces each foe in turn (`--fit-tour`, duel_bot.gd), at 16:9, and
  // is resized to a narrow window on the last; the second is a tall window from the start. FIT_SHOTS=DIR keeps a picture
  // of each (FIT_VIEW=WxH sets the first client's window and drops the second, FIT_KEYS=a,b,c its foes, FIT_CLOSE=a,b the
  // foes also shot close, FIT_ARGS how the duel is reached in place of --autoplay=idle --wild=, for one in the world).
  const FIT_FOES = ('abbess,king,jamsheed,guardian1,guardian2,guardian3,guardian4,guardian5,gaz,precentor,raider,' +
    'brute,keeper,seer,pyre,wight,bandit,hexer,thrall,poacher,mender,herbalist,chanter,bonesetter,sutra,tender,elite1,elite2,elite3,elite4,elite5,' +
    'barguest,dancing_bear,peregrine,heron,wickkeeper,unwritten,thirteenth,shears,thunderhide,glassblower,dashi').split(',');
  scenario('duel-fit', 'every tall foe stands whole on the screen in a duel: head under the name panel, feet in view; an ordinary one keeps the normal framing', async (ctx) => {
    const notes = [];
    let ok = true;
    const shots = process.env.FIT_SHOTS;
    const size = (s, d) => { const [width, height] = (s || d).split('x').map(Number); return { width, height, dpr: 1 }; };
    const keys = process.env.FIT_KEYS ? process.env.FIT_KEYS.split(',') : FIT_FOES;
    const close = (process.env.FIT_CLOSE ?? 'abbess,king,jamsheed,guardian4,wight').split(',').filter((k) => keys.includes(k));
    const runs = [['wide', size(process.env.FIT_VIEW, '640x360'), keys, { width: 817, height: 645 }],
      ['narrow', size(null, '390x844'), ['abbess', 'king', 'jamsheed', 'thrall'], null]];
    if (process.env.FIT_VIEW) runs.pop();
    for (const [label, view, foes, then] of runs) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(label, view);
      const how = process.env.FIT_ARGS ? process.env.FIT_ARGS.split(' ') : ['--autoplay=idle', `--wild=${foes[0]}`];
      await c.start(ctx.base, [...how, `--fit-tour=${foes.join(',')}`, ...(label === 'wide' && close.length ? [`--fit-close=${close.join(',')}`] : []), `--fit-hold=${shots ? 6 : 0.3}`], [relay.url]);
      let taken = 0;
      const end = Date.now() + 600 * 1000;
      while (Date.now() < end && !c.find(/^FITTOUR done/) && !c.errors.length) {
        await sleep(250);
        if (!shots) continue;
        const due = c.lines.filter((l) => /^(FITCHECK \S+ shot=home|FITVIEW) /.test(l));
        while (taken < due.length) {
          const [, key, shot] = /foe=(\w+) shot=(\w+)/.exec(due[taken++]);
          await sleep(600);
          fs.mkdirSync(shots, { recursive: true });
          await c.page.screenshot({ path: path.join(shots, `${key}-${view.width}x${view.height}${shot === 'home' ? '' : `-${shot}`}.png`) }).catch(() => {});
        }
      }
      if (then && !c.errors.length) {
        await c.page.setViewportSize(then);
        await waitUntil([c], () => c.find(/^FITTOUR resized/), 90);
      }
      notes.push(...errorNotes([c]));
      const lines = c.lines.filter((l) => /^FITCHECK /.test(l));
      const want = foes.length + (label === 'wide' ? 5 * close.length : 0) + (then ? 1 : 0);
      if (lines.length !== want) { ok = false; notes.push(`${label}: wanted ${want} FITCHECK lines, saw ${lines.length}`); }
      const bad = [];
      lines.forEach((l, i) => {
        const kv = Object.fromEntries(l.split(' ').slice(1).map((p) => p.split('=')));
        // Under the panel (or, in the finisher, the cinematic bar) by most of the margin (3% of the screen; the fit aims at
        // all of it), feet on the screen; and no step back for a foe of ordinary height. A punch only has to clear it.
        const margin = kv.shot === 'punch' ? 0.02 : 0.025;
        const good = Number(kv.height) > 1 && Number(kv.top_px) >= Number(kv.panel_px) + margin * Number(kv.screen_px) &&
          Number(kv.feet_px) <= Number(kv.screen_px) && (kv.foe !== 'wight' || Number(kv.cam_tall) === 0);
        if (!good) { ok = false; bad.push(l); }
        if (kv.shot === 'home') notes.push(`${good ? 'ok ' : 'BAD'} ${label}${then && i === lines.length - 1 ? ' resized' : ''}: ${l.slice(9)}`);
      });
      notes.push(`${label}: ${lines.length - bad.length} of ${lines.length} shots whole${bad.map((l) => `\n        BAD ${l}`).join('')}`);
      await c.close();
    }
    return { ok, notes };
  }, true);
  return { expectResult };
};
