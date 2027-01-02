'use strict';

module.exports = function register({ ROOT, errorNotes, expectResult, fs, lineOf, path, scenario, solo, waitUntil }) {
  // ---- 3b. Act 1 quest bot (docs/story/ACT1.md) and old-save compatibility

  // Plays Act 1 from a fresh save through the real talk, kill, find and win hooks (game/scripts/overworld_bot.gd,
  // world_bot.gd). Two runs, so that every choice is taken once: --pick=0 then --pick=1.
  scenario('act1', 'quest bot plays Act 1 start to finish: every quest started and completed in order, text fits its boxes', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1]) {
      const res = await solo(ctx, {
        args: ['--autoplay=gather', '--questbot=act1', `--pick=${pick}`], finish: /^ACT1 (DONE|FAILED)/, seconds: 1500,
        verify: (lines) => {
          const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
          if (bad.length) return bad.slice(0, 3).join(' | ');
          if (!lines.some((l) => /^ACT1 DONE quests=12\/12 /.test(l))) return 'did not finish 12 of 12 Act 1 quests';
          const started = lines.filter((l) => /^QUEST start /.test(l)).length;
          const done = lines.filter((l) => /^QUEST done /.test(l)).length;
          if (started !== 12 || done !== 12) return `quest log: ${started} started, ${done} done`;
          const order = lines.filter((l) => /^QUEST done /.test(l)).map((l) => l.split(' ')[2]);
          if (order.indexOf('a1_hand') < order.indexOf('oath') || order.indexOf('a1_hand') < order.indexOf('a1_thirty_first')) return 'a1_hand completed before its requirements';
          if (order.indexOf('a1_stair') < order.indexOf('a1_hand')) return 'a1_stair completed before a1_hand';
          if (order.indexOf('a1_bone') < order.indexOf('forge')) return 'a1_bone completed before forge';
          return null;
        },
      });
      ok = ok && res.ok;
      notes.push(`pick ${pick}: ${res.ok ? 'ok' : 'FAILED'}`);
      notes.push(...res.notes);
      if (!res.ok) break;
    }
    return { ok, notes };
  }, true);

  // The Assizes (docs/ASSIZES.md, game/scripts/assize_bot.gd): the strand's five quests once for each of five pasts, through
  // the real prompts and talk boxes, then the same save on the phone tier, which has none of these quests.
  scenario('assize', 'the Assizes: five pasts are tried for what they really chose, to all four verdicts and every end of the small matter; each verdict has its own perk and no other, the save reads back in the middle of the hearing, nine choice quests bring no summons, and a phone keeps the save and the perk without knowing the quests', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [quality, arg, rowsWanted, seconds] of [['full', '--assize', 8, 900], ['safe', '--assize=phone', 4, 150]]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(quality);
      c.quality = quality;
      c.stopRe = /^ASSIZE done/;
      await c.start(ctx.base, ['--autoplay=gather', '--delf-test', '--start=act3', arg], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
      const rows = c.lines.filter((l) => /^ASSIZE \w+ ok=/.test(l));
      const bad = c.lines.filter((l) => /^(ACT1 FAIL|ASSIZE fault)/.test(l));
      const good = r === 'ok' && rows.length === rowsWanted && rows.every((l) => / ok=true/.test(l)) && !bad.length && c.errors.length === 0;
      ok = ok && good;
      notes.push(`${quality}: ${good ? 'ok' : 'FAILED'}${r === 'ok' ? '' : ` (no ASSIZE done line within ${seconds}s: ${r})`}`, ...errorNotes([c]), ...rows, ...bad.slice(0, 6));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Toffley's five quests on the Act 2 test save (game/scripts/toffq_bot.gd): walked, talked and fought for real, the
  // bring materials granted. Twice: the desktop tier with the first choices, the phone tier (?quality=safe, the east
  // land in boxes) with the second.
  scenario('toff-quests', 'quest bot plays Toffley\'s five quests on a mid-game save, on both tiers: real walks and duels, rewards paid, Rombald stands on open ground only while wanted', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [pick, quality, crag] of [[0, 'full', 'models'], [1, 'safe', 'boxes']]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client(quality);
      c.quality = quality;
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=toff', '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 600);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=5\/5 fails=0$/) && !!c.find(new RegExp(`^TOFFQ rombald .* crag=${crag}$`));
      ok = ok && good;
      notes.push(`${quality}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|rombald|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // The same bot on the Strid Woods' four, Saltcote's, Brimstone Rocks' and Malhollow's (toffq_bot.gd `SETS`), with their gate quests marked done.
  // `road` is the walked-out strand through the east, eight long walks, so it gets longer.
  for (const [set, what, count = 4, seconds = 600] of [['strid', 'the Strid Woods\' four side quests, the White Doe fought'], ['salt', 'Saltcote\'s four side quests'], ['city', 'the nine city lines of Toffley and Saltcote', 9, 1500], ['brim', 'Brimstone Rocks\' four side quests, the Dancing Bear fought'], ['cove', 'Malhollow\'s four side quests, the Peregrine fought'], ['edge', 'three of Howarth Edge\'s side quests (the lanterns and the ghost are the `edge` check\'s)', 3], ['nab', 'three of the Three Nabs\' side quests (the races are the `nab` check\'s)', 3], ['odd', 'the three one-off weapons\' quests (the rolling pin, the leek, the stick of rock)', 3], ['road', 'the walked-out, the eight story quests through the east, Shep\'s climb skipped', 8, 1800], ['neil', 'Neil the Seal\'s story, four quests: he is marked, listened to, woken and fought, and his rope settled', 4, 420], ['elf', 'the elflamps\' two quests: two roads and Nora\'s lamp lit', 2, 900], ['union', 'the second half of Neil the Seal\'s story, three quests: the notice, his union, and the Night Foreman fought with Neil\'s help', 3, 420], ['harry', 'Harry the tradesman\'s errand for a left-handed screwdriver, out to Saltcote and back to his cart', 1, 600]]) {
    scenario(`${set}-quests`, `quest bot plays ${what} on a mid-game save: real walks and turn-ins, rewards paid, both choices`, async (ctx) => {
      const notes = [];
      let ok = true;
      for (const pick of set === 'harry' ? [0] : [0, 1]) {  // his has nothing to choose
        const relay = await ctx.newRelay();
        const c = await ctx.client('full');
        c.quality = 'full';
        c.stopRe = /^TOFFQ DONE /;
        await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`, ...(['neil', 'union'].includes(set) ? ['--neil=40,60'] : [])], [relay.url]);
        const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
        const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
        const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`));
        ok = ok && good;
        notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
        notes.push(...errorNotes([c]), ...bad.slice(0, 6));
        notes.push(...c.lines.filter((l) => /^(TOFFQ (start|quest|duel|neil|walked|DONE)|NEILHELP|NEIL foreman)/.test(l)));
        await c.close();
        if (!good) break;
      }
      return { ok, notes };
    }, true);
  }

  // The seven homecomings of the two cities (quests_city.json), each older east line marked done, with both choices;
  // then the Charter's third choice alone, on a save with the eight other city lines done.
  scenario('home-quests', 'quest bot walks the two cities\' seven homecomings on a mid-game save, both choices, and takes the Charter\'s third', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [set, pick, count, seconds] of [['home', 0, 7, 1500], ['home', 1, 7, 1500], ['charter', 2, 1, 600]]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`)) &&
        (set !== 'charter' || !!c.find(/^TOFFQ choice city_charter torn$/));
      ok = ok && good;
      notes.push(`${set}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|climb|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Round three of the cities (quests_city.json): Hawton's Tup Mart and Howarth's Inkpen Yard, both choices; then the pirate
  // edition's third choice alone, on a save with the two quests it waits on done.
  scenario('towns-quests', 'quest bot walks the six quests of Hawton\'s Tup Mart and Howarth\'s Inkpen Yard on a mid-game save, both choices, and takes the edition\'s third', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const [set, pick, count, seconds] of [['towns', 0, 6, 1500], ['towns', 1, 6, 1500], ['sign', 2, 1, 600]]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', `--questbot=${set}`, '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), seconds);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(new RegExp(`^TOFFQ DONE quests=${count}/${count} fails=0$`)) &&
        (set !== 'sign' || !!c.find(/^TOFFQ choice city_how_edition sign$/));
      ok = ok && good;
      notes.push(`${set}, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ` (no TOFFQ DONE line within ${seconds}s)` : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Round six of the cities (quests_city.json): the Feud, round all four towns, once for each of the Treaty's three choices
  // (the first quest's two go with picks 0 and 1).
  scenario('feud-quests', 'quest bot walks the Feud\'s three quests between Toffley, Saltcote, Hawton and Howarth on a mid-game save, all three choices', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=feud', '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 1500);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/) &&
        !!c.find(new RegExp(`^TOFFQ choice city_feud_peace ${['treaty', 'insult', 'both'][pick]}$`));
      ok = ok && good;
      notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 1500s)' : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Round five of the cities (quests_city.json): Saltcote's Dye Wharf, both choices.
  scenario('wharf-quests', 'quest bot walks the three quests of Saltcote\'s Dye Wharf on a mid-game save, both choices', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=wharf', '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 600);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/) &&
        !!c.find(new RegExp(`^TOFFQ choice city_wharf_stripes ${pick ? 'charge' : 'move'}$`));
      ok = ok && good;
      notes.push(`pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Round five of the cities (quests_city.json): Toffley's Lido Bank, both choices.
  scenario('lido-quests', 'quest bot walks the three quests of Toffley\'s Lido Bank on a mid-game save, both choices', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=lido', '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 600);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/);
      ok = ok && good;
      notes.push(`lido, pick ${pick}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // The three fights of the two cities (quests_city.json): the Bath-chair Bandits, the Knocker-Up and the Mayor of Both, fought for
  // real, each standing at its place only while its quest asks; with both choices, and with the Charter given each of its three ways.
  scenario('city-fights', 'quest bot plays the two cities\' three fights on a mid-game save: real walks and duels, rewards paid, each foe at its place only while wanted, the Charter given each of its three ways', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1, 2]) {
      const relay = await ctx.newRelay();
      const c = await ctx.client('full');
      c.quality = pick === 1 ? 'safe' : 'full';
      c.stopRe = /^TOFFQ DONE /;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=fights', '--start=act2', `--pick=${pick}`], [relay.url]);
      const r = await waitUntil([c], () => c.find(c.stopRe), 600);
      const bad = c.lines.filter((l) => /^ACT1 FAIL /.test(l));
      const good = r === 'ok' && !bad.length && !!c.find(/^TOFFQ DONE quests=3\/3 fails=0$/);
      ok = ok && good;
      notes.push(`pick ${pick}, ${c.quality}: ${good ? 'ok' : 'FAILED'}${r === 'timeout' ? ' (no TOFFQ DONE line within 600s)' : ''}`);
      notes.push(...errorNotes([c]), ...bad.slice(0, 6));
      notes.push(...c.lines.filter((l) => /^TOFFQ (start|quest|choice|duel|mayor_both|chair_bandit|knocker_up|walked|DONE)/.test(l)));
      await c.close();
      if (!good) break;
    }
    return { ok, notes };
  }, true);

  // Act 2, part one, from Act 1 finished (game/scripts/overworld_bot.gd, `--questbot=act2`). The main line and the
  // nine side quests are played through the real talk, kill, reach and bring hooks; the tower's relics and Wardens are
  // set by hand. Text fit is audited, quest starts and finishes are logged in order, and each choice must show its
  // consequence where the story reads it. Three runs take every choice: a2 --pick=0 (kind road: tell, read, post,
  // burn), a2 --pick=1 (give, hold, bury, silent) and a2keep --pick=2 (keep, keep, the other Act 1 flags, bloodline 2).
  function act2Verify(want) {
    return (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      const fin = lines.find((l) => /^ACT2 (DONE|FAILED) /.test(l));
      if (!fin || !fin.startsWith(`ACT2 DONE quests=${want}/15 `)) return `finished with: ${fin}`;
      const started = lines.filter((l) => /^QUEST start (a2_|side_)/.test(l)).map((l) => l.split(' ')[2]);
      const done = lines.filter((l) => /^QUEST done (a2_|side_)/.test(l)).map((l) => l.split(' ')[2]);
      if (started.length !== want || done.length !== want) return `quest log: ${started.length} started, ${done.length} done`;
      const order = (a, b) => done.indexOf(a) < done.indexOf(b);
      if (!order('a2_ending', 'a2_rune')) return 'a2_rune finished before a2_ending';
      if (!order('side_thralls', 'side_marigold')) return 'side_marigold finished before side_thralls';
      if (!order('a2_rune', 'side_lie')) return 'side_lie finished before a2_rune';
      // The new cast (quests_cast.json, docs/story/CAST.md): all six, after Act 2's.
      const cast = lines.filter((l) => /^QUEST done cast_/.test(l)).map((l) => l.split(' ')[2]);
      if (cast.length !== 6) return `cast quests done: ${cast.join(', ') || 'none'} (want 6)`;
      return null;
    };
  }
  scenario('act2', 'quest bot plays Act 2, part one, from Act 1 finished: 15 quests in order (the Drowned Bell with the Abbess fought), choices show their consequence; the six of the new cast before the letter', async (ctx) => {
    const notes = [];
    let ok = true;
    for (const pick of [0, 1]) {
      const res = await solo(ctx, {
        args: ['--autoplay=gather', '--questbot=act2', '--seed=a2', `--pick=${pick}`], finish: /^ACT2 (DONE|FAILED)/, seconds: 1500,
        verify: act2Verify(15),
      });
      ok = ok && res.ok;
      notes.push(`pick ${pick}: ${res.ok ? 'ok' : 'FAILED'}`);
      notes.push(...res.notes);
      if (!res.ok) break;
    }
    return { ok, notes };
  }, true);

  // Act 1 ended the other way (Warden's words kept, bribe taken, oath ended, a second heir): the Trader never opens,
  // and every line that reads those flags must pick its other branch.
  scenario('act2-keep', 'Act 2, part one after the other Act 1 ending (keep, bribe, end, bloodline 2): 14 quests, keep branches', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--questbot=act2', '--seed=a2keep', '--pick=2'], finish: /^ACT2 (DONE|FAILED)/, seconds: 1500,
    verify: act2Verify(14),
  }), true);

  // Act 3 (docs/story/ACT3.md): from a seeded save with Act 2 done (the pick's choices set as flags), the quest bot plays
  // the eight quests in order through the real talk, reach and kill hooks, the quest foes fought for real (boss_bot.gd's
  // way: stood at their place, the duel started from the entity, the foe cut to a third); the last duel's ending is
  // written as the duel writes it. Pick 0: gaz and Jamsheed spared, Maren's hand, the flood. Pick 1: both killed, the
  // heir's hand, the throne. Pick 2 (Act 1's other ending, a2_letter=keep): Maren's hand is not offered, no hand, spared.
  function act3Verify(want) {
    return (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      const fin = lines.find((l) => /^ACT3 (DONE|FAILED) /.test(l));
      if (!fin || !fin.startsWith('ACT3 DONE quests=8/8 ')) return `finished with: ${fin}`;
      const done = lines.filter((l) => /^QUEST done a3_/.test(l)).map((l) => l.split(' ')[2]);
      const order = ['a3_taken', 'a3_raid', 'a3_glass', 'a3_rite', 'a3_ledger', 'a3_sluice', 'a3_court', 'a3_after'];
      for (const [a, b] of [[0, 1], [1, 2], [2, 3], [3, 4], [3, 5], [4, 6], [5, 6], [6, 7]]) {
        if (done.indexOf(order[a]) < 0 || done.indexOf(order[a]) > done.indexOf(order[b])) return `${order[b]} finished before ${order[a]}`;
      }
      if (done.length !== 8) return `quests done: ${done.join(', ')}`;
      const fights = lines.filter((l) => /^QFOE after /.test(l) && /won=true/.test(l)).map((l) => l.split(' ')[2]);
      if (fights.join(',') !== 'raider,raider,raider,gaz,precentor,king,jamsheed_last') return `quest foes fought: ${fights.join(',')}`;
      const flags = lineOf(lines, /^ACT3 FLAGS /) || '';
      for (const [k, v] of Object.entries(want)) {
        if (!flags.includes(`"${k}":${v}`)) return `flags ${k} wanted ${v}: ${flags}`;
      }
      return null;
    };
  }
  scenario('act3', 'quest bot plays Act 3 (a3_taken to a3_after) through the real hooks, quest foes fought, spare/kill, the sluice choice, Kayleigh hidden and back, the three lore entries', async (ctx) => {
    const notes = [];
    let ok = true;
    const runs = [
      ['a2', 0, { gaz: '"spare"', jam: '"spare"', a3_sluice: '"maren"', ending: '"flood"', flooded: '"maren"' }],
      ['a2', 1, { gaz: '"kill"', jam: '"kill"', a3_sluice: '"self"', ending: '"throne"' }],
      ['a2keep', 2, { gaz: '"spare"', jam: '"kill"', a3_sluice: '"none"', ending: '"spare"' }],
    ];
    for (const [seed, pick, want] of runs) {
      const res = await solo(ctx, {
        args: ['--autoplay=gather', '--questbot=act3', `--seed=${seed}`, `--pick=${pick}`], finish: /^ACT3 (DONE|FAILED)/, seconds: 900,
        verify: act3Verify(want),
      });
      ok = ok && res.ok;
      notes.push(`pick ${pick} (${seed}): ${res.ok ? 'ok' : 'FAILED'}`);
      notes.push(...res.notes);
      if (!res.ok) break;
    }
    return { ok, notes };
  }, true);

  // Act 3's engine (docs/story/ACT3_PLAN.md section 4, E). The last duel taken to each of its endings by the duel's
  // test arguments (duel.gd: --ending=, --relics=, --flag=): what Run.data.flags.ending says, whether a new heir takes
  // up the sword (throne; flood with the heir's own hand on the sluice), who holds the throne next, and that the
  // sluice is offered only with a hand promised to it. Then a foe met with spare_flag, spared and killed, and the
  // quest engine's own additions (quest3_bot.gd: conditional choices, cinders, owned item rewards, npc_show).
  scenario('endings', 'the Regent duel to each of the four endings (flags.ending, new bloodline on throne and on flood by the heir\'s own hand), spare_flag, and the Act 3 quest engine self-check', async (ctx) => {
    const last = ['--autoplay=x', '--kind=guardian', '--floor=5'];
    // Every one of them asks for its own film (cutscene.gd `event` says so under a test argument); some also prove it was queued.
    const ending = (re, film) => (lines) => {
      const l = lineOf(lines, /^ENDING /);
      if (!l || !re.test(l)) return `expected ${re}, got: ${l}`;
      const how = l.split(' ')[1];
      const said = lineOf(lines, /^CUTSCENE event ending:/);
      if (!(said && new RegExp(`^CUTSCENE event ending:${how} plays=end_${how} shots=[1-9]\\d* end=1$`).test(said))) return `no film with an end card for the ending ${how}: ${said}`;
      if (!film) return null;
      const queued = lineOf(lines, /^ENDING_FILM /);
      return queued === `ENDING_FILM queued=${film}` ? null : `expected film ${film}, got: ${queued}`;
    };
    const line = (start, re) => (lines) => {
      const l = lineOf(lines, start);
      return l && re.test(l) ? null : `expected ${re}, got: ${l}`;
    };
    const runs = [
      ['finish', [...last, '--ending=finish'], ending(/^ENDING finish bloodline=1 loop=1 in_tower=true flags=\{"ending":"finish"\} next=The Hollow Regent$/)],
      ['finish with four relics queues the film', [...last, '--relics=4', '--ending=finish'], ending(/^ENDING finish bloodline=1 loop=1 in_tower=true flags=\{"ending":"finish"\} next=The Hollow Regent$/, 'end_finish')],
      ['spare with four relics is a finish', [...last, '--relics=4', '--ending=spare'], ending(/^ENDING finish bloodline=1 /, 'end_finish')],
      ['spare', [...last, '--relics=5', '--ending=spare'], ending(/^ENDING spare bloodline=1 loop=1 in_tower=true flags=\{"ending":"spare"\} /, 'end_spare')],
      ['finish with all five relics', [...last, '--relics=5', '--ending=finish'], ending(/^ENDING finish bloodline=1 loop=1 in_tower=true /)],
      ['spare without the relics is a finish', [...last, '--ending=spare'], ending(/^ENDING finish bloodline=1 /)],
      ['throne', [...last, '--ending=throne'], ending(/^ENDING throne bloodline=2 loop=1 in_tower=false flags=.*"throne":true.* next=The Usurper King$/)],
      ['the Usurper finished', [...last, '--flag=throne:1', '--ending=finish'], ending(/^ENDING finish bloodline=1 .* next=The Usurper King$/)],
      ['flood, the heir\'s hand', [...last, '--flag=a3_sluice:self', '--ending=flood'], ending(/^ENDING flood bloodline=2 loop=1 in_tower=false flags=.*"flooded":"self"/)],
      ['flood, Maren\'s hand', [...last, '--flag=a3_sluice:maren', '--ending=flood'], ending(/^ENDING flood bloodline=1 loop=1 in_tower=true flags=.*"flooded":"maren"/)],
      ['no flood without a hand on the sluice', [...last, '--flag=a3_sluice:none', '--ending=flood'], ending(/^ENDING finish bloodline=1 /)],
      ['no second flood', [...last, '--flag=a3_sluice:maren,flooded:maren', '--ending=flood'], ending(/^ENDING finish bloodline=1 /)],
      ['spare_flag, spared', ['--autoplay=x', '--wild=thrall', '--spare-flag=gaz', '--ending=spare', '--a3check'], (lines) =>
        line(/^SPAREFLAG /, /^SPAREFLAG gaz=spare kills=1$/)(lines) || line(/^A3CHECK /, /^A3CHECK ok /)(lines)],
      ['spare_flag, killed', ['--autoplay=x', '--wild=thrall', '--spare-flag=gaz', '--ending=finish'], line(/^SPAREFLAG /, /^SPAREFLAG gaz=kill kills=1$/)],
    ];
    const notes = [];
    let ok = true;
    for (const [name, args, verify] of runs) {
      const res = await solo(ctx, { args, finish: /^RESULT /, seconds: 120, verify: (lines) => verify(lines) || expectResult(/^RESULT win /)(lines) });
      ok = ok && res.ok;
      notes.push(`${name}: ${res.ok ? 'ok' : 'FAILED'}`);
      if (!res.ok) notes.push(...res.notes);
    }
    return { ok, notes };
  }, true);

  // The same act with the page reloaded three times on the way (after a talk step, in the middle of a kill count,
  // after the tablet is found in the tower), the game continuing from what it saved. With WRITE_FIXTURES=1 the saves
  // it printed before each reload are kept as tools/fixtures/played-*.json.
  scenario('act1-reload', 'Act 1 with saving on and three page reloads mid-act, continuing from the save', async (ctx) => {
    const res = await solo(ctx, {
      args: ['--autoplay=gather', '--questbot=act1', '--reload'], finish: /^ACT1 (DONE|FAILED)/, seconds: 2400,
      verify: (lines) => {
        const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
        if (bad.length) return bad.slice(0, 3).join(' | ');
        const fin = lines.find((l) => /^ACT1 DONE quests=12\/12 /.test(l));
        if (!fin) return 'did not finish 12 of 12 Act 1 quests';
        const m = fin.match(/reloads=(\d+)/);
        if (!m || Number(m[1]) < 3) return `only ${m && m[1]} reloads`;
        const dumps = lines.filter((l) => /^SAVEDUMP /.test(l));
        if (dumps.length < 3) return `only ${dumps.length} saves dumped`;
        if (process.env.WRITE_FIXTURES) {
          for (const d of dumps) { const [, name, json] = d.match(/^SAVEDUMP (\w+) (.*)$/); fs.writeFileSync(path.join(ROOT, 'tools', 'fixtures', `played-${name}.json`), json); }
        }
        return null;
      },
    });
    return res;
  }, true);

  // Dying in the tower with a1_stair open (a weak hero: a new heir starts, nothing is paid, the quest can still be
  // finished and pays once), and the veteran who already holds the tablet and beat the Warden before a1_stair.
  scenario('act1-die', 'a1_stair open, the hero dies in the tower: new heir, quest kept, paid once when finished', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--questbot=act1', '--seed=die'], finish: /^ACT1 (DONE|FAILED)/, seconds: 1500,
    verify: (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      if (!lines.some((l) => /^CHECK ok died in the tower/.test(l))) return 'the hero did not die in the tower';
      return lines.some((l) => /^ACT1 DONE quests=12\/12 .*bloodline=2/.test(l)) ? null : 'did not finish as the second heir';
    },
  }), true);

  scenario('act1-vet', 'relic held and Warden beaten before a1_stair is offered: steps pass at once, one line of dialogue', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--questbot=act1', '--seed=vet'], finish: /^ACT1 (DONE|FAILED)/, seconds: 300,
    verify: (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      return lines.some((l) => /^CHECK ok veteran: the box shows only/.test(l)) ? null : 'veteran checks did not run';
    },
  }));

  // A wild duel starts beside a quest NPC; taps on the duel's dodge buttons and the world act button must not talk.
  scenario('duel-touch', 'taps during a duel next to a quest NPC change no quest state and open no dialogue', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--questbot=touch'], finish: /^TOUCH (DONE|FAILED)/, seconds: 240,
    verify: (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      return bad.length ? bad.slice(0, 3).join(' | ') : (lines.some((l) => /^TOUCH DONE/.test(l)) ? null : 'touch test failed');
    },
  }));

  // Drop tables and ground loot (game/scripts/loot.gd, overworld_loot.gd; docs/CONTENT_DATA.md "Loot"): seeded rolls repeat,
  // the brief's chances hold, boss and Jamsheed tables; then real land fights whose drops lie on the ground in their
  // table's rarity, are picked up by walking onto them, and survive a save and a load.
  scenario('loot', 'kills drop from their tables onto the ground in the right rarity; walking over picks them up into the bag and the save', (ctx) => solo(ctx, {
    args: ['--autoplay=gather', '--questbot=loot', '--loot-seed=7'], finish: /^LOOTBOT (DONE|FAILED)/, seconds: 600,
    verify: (lines) => {
      const bad = lines.filter((l) => /^ACT1 FAIL /.test(l));
      if (bad.length) return bad.slice(0, 3).join(' | ');
      return lines.some((l) => /^LOOTBOT DONE/.test(l)) ? null : 'the loot bot did not finish';
    },
  }));

  // Loads saves from other builds (hand-made then exported from Build 13: tools/fixtures/old-*.json; and played ones
  // from the act1-reload run: played-*.json) and checks that each quest is at the same step with the same text, that
  // the open old quests can be finished by walking, talking and fighting as a player does (with gold and items paid),
  // and that an unknown quest id in the save is ignored and kept.
  scenario('quest-save', 'saves from earlier builds keep their quest progress step for step and play on', async (ctx) => {
    const dir = path.join(ROOT, 'tools', 'fixtures');
    const texts = JSON.parse(fs.readFileSync(path.join(dir, 'old_step_texts.json'), 'utf8'));
    const OLD = ['forge', 'line', 'poach', 'mire', 'oath'];
    const notes = [];
    let ok = true;
    for (const f of fs.readdirSync(dir).filter((n) => /^(old|played)-.*\.json$/.test(n)).sort()) {
      const raw = fs.readFileSync(path.join(dir, f), 'utf8');
      const save = JSON.parse(raw);
      const wantQ = save.quests || {};
      const relay = await ctx.newRelay();
      const c = await ctx.client('save');
      // The fixture's own stamp is old; a recent one makes the game treat the save as a session in progress.
      c.seed = JSON.stringify({ ...save, stamp: Date.now() });
      c.stopRe = /^QSAVE END/;
      await c.start(ctx.base, ['--autoplay=gather', '--questbot=save'], [relay.url]);
      const r = await waitUntil([c], () => c.find(/^QSAVE END/), 400);
      const problems = [...errorNotes([c])];
      if (r !== 'ok') problems.push(`no QSAVE END (${r})`);
      else {
        for (const id of c.lines.filter((l) => /^QSAVE state /.test(l)).map((l) => l.split(' ')[2])) {
          const want = wantQ[id];
          const got = c.lines.find((l) => l.startsWith(`QSAVE state ${id} `));
          if (!want) { if (OLD.includes(id) && !/ none$/.test(got)) problems.push(`${id}: expected no entry, got ${got}`); continue; }
          const m = got.match(/step=(\d+) count=(\d+) done=(\w+) text=(.*)$/);
          if (!m) { problems.push(`${id}: no state line: ${got}`); continue; }
          if (Number(m[1]) !== want.step || Number(m[2]) !== want.count || (m[3] === 'true') !== want.done) problems.push(`${id}: saved step ${want.step}/${want.count}/${want.done}, loaded ${m[1]}/${m[2]}/${m[3]}`);
          if (OLD.includes(id)) {
            const wantText = want.done ? 'Complete' : texts[id][want.step];
            if (m[4] !== wantText) problems.push(`${id}: step text changed: ${m[4].slice(0, 50)}`);
          }
          if ((OLD.includes(id) || /^(a2_|side_)/.test(id)) && !want.done && !save.in_tower) {
            if (!c.lines.some((l) => l.startsWith(`QSAVE finished ${id} done=true paid=true item=true`))) problems.push(`${id}: could not be finished from step ${want.step} (${c.lines.find((l) => l.startsWith(`QSAVE finished ${id} `))})`);
          }
        }
        const gl = c.lines.find((l) => l.startsWith('QSAVE gold='));
        if (!gl || !gl.startsWith(`QSAVE gold=${save.gold} `)) problems.push(`gold changed on load: ${gl}`);
        if (save.in_tower !== undefined && !gl.includes(`in_tower=${!!save.in_tower}`)) problems.push(`in_tower changed on load: ${gl}`);
        if (save.loop !== undefined && !gl.includes(`loop=${save.loop} `)) problems.push(`loop changed on load: ${gl}`);
        if (save.bloodline !== undefined && !gl.includes(`bloodline=${save.bloodline} `)) problems.push(`bloodline changed on load: ${gl}`);
        const after = JSON.parse(await c.page.evaluate(() => localStorage.getItem('ashgrave_save_v1')));
        for (const id of Object.keys(wantQ)) {
          if (OLD.includes(id) || /^(a\d_|side_)/.test(id)) continue;
          if (JSON.stringify(after.quests[id]) !== JSON.stringify(wantQ[id])) problems.push(`unknown quest ${id} was not kept: ${JSON.stringify(after.quests[id])}`);
        }
        if (!Array.isArray(after.lore)) problems.push('lore key missing after save');
      }
      await c.close();
      notes.push(`${f}: ${problems.length ? 'FAILED' : 'ok'}`);
      for (const p of problems) { notes.push(`  ${p}`); ok = false; }
    }
    return { ok, notes };
  }, true);
};
