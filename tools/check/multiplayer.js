'use strict';

module.exports = function register({ errorNotes, sleep, waitUntil }) {
  // ---- 5 and 6. two players

  // Two clients, one browser each, on `relayCount` shared local relays. Passes
  // when both print "PVP done" and every relay saw exactly one challenge, one
  // accept, one dead and as many res as atk.
  async function pvp(ctx, relayCount, extra = [], extraB = null) {
    if (process.env.COMBAT_TICK && !extra.length) extra = ['--combat=tick'];
    const relays = [];
    for (let i = 0; i < relayCount; i++) relays.push(await ctx.newRelay());
    const urls = relays.map((r) => r.url);
    const a = await ctx.client('A');
    const b = await ctx.client('B');
    a.stopRe = /^PVP done/;
    b.stopRe = /^PVP done/;
    await Promise.all([a.start(ctx.base, ['--autoplay=pvp_a', ...extra], urls), b.start(ctx.base, ['--autoplay=pvp_b', ...(extraB || extra)], urls)]);
    const r = await waitUntil([a, b], () => a.find(/^PVP done/) && b.find(/^PVP done/), 420);
    await sleep(1500);
    const notes = errorNotes([a, b]);
    let ok = r === 'ok';
    if (r === 'timeout') notes.push(`PVP done missing: A ${a.find(/^PVP done/) ? 'done' : 'not done'}, B ${b.find(/^PVP done/) ? 'done' : 'not done'}`);
    if (ok) {
      const wa = /won=(true|false)/.exec(a.find(/^PVP done/))[1];
      const wb = /won=(true|false)/.exec(b.find(/^PVP done/))[1];
      if (wa === wb) { ok = false; notes.push(`both players report won=${wa}`); }
    }
    relays.forEach((relay, i) => {
      const k = relay.counts;
      const n = (x) => k[x] || 0;
      const tag = relays.length > 1 ? `relay ${i + 1}: ` : '';
      notes.push(`${tag}saw ${JSON.stringify(k)}`);
      const wrong = [];
      if (n('atk') < 1) wrong.push('no atk');
      // Every attack is owed one result from the other player, with one exception. A player who dies
      // sends "dead" and the winner's duel ends the moment it arrives (duel_pvp.gd, "dead": the foe's
      // state goes DEAD, which drops a swing still in windup or waiting in the queue). So the dying
      // player's last attack, if it was sent after the winner's last result and before "dead", was
      // still in flight when the duel ended and is owed nothing: nobody sees it (the dying player has
      // already lost, the winner has already won). Only that one attack is forgiven; every other
      // attack must have its result, and the winner's attacks always do.
      const sent = relay.log.filter((l) => l.k === 'atk' || l.k === 'res' || l.k === 'dead');
      const dead = sent.find((l) => l.k === 'dead');
      const per = (k, from) => sent.filter((l) => l.k === k && (from === undefined ? true : l.from === from)).length;
      let inFlight = 0;
      if (dead) {
        const lastRes = sent.filter((l) => l.k === 'res' && l.from !== dead.from).pop();
        const lastAtk = sent.filter((l) => l.k === 'atk' && l.from === dead.from).pop();
        if (lastAtk && lastAtk.t <= dead.t && (!lastRes || lastRes.t < lastAtk.t)) inFlight = 1;
      }
      if (n('res') + inFlight !== n('atk')) {
        wrong.push(`res ${n('res')} != atk ${n('atk')}`);
        // Name the missing message: the end of the relay's traffic, oldest first.
        notes.push(`${tag}last messages: ${sent.slice(-12).map((l) => `${l.t.toFixed(2)}s ${l.k}${l.o ? ':' + l.o : ''} ${l.from.slice(-3)} ${l.mid}`).join(' | ')}`);
      } else if (inFlight) {
        notes.push(`${tag}last attack of the player who died was in flight when the duel ended: no result owed`);
      }
      if (dead) {
        const ids = [...new Set(sent.filter((l) => l.k !== 'dead').map((l) => l.from))];
        for (const id of ids) {
          const other = ids.find((x) => x !== id);
          const owedBack = per('atk', id) - (id === dead.from ? inFlight : 0);
          if (other && per('res', other) !== owedBack) wrong.push(`${other.slice(-3)} answered ${per('res', other)} of the ${owedBack} attacks owed by ${id.slice(-3)}`);
        }
      }
      for (const x of ['challenge', 'accept', 'dead']) if (n(x) !== 1) wrong.push(`${x} x${n(x)}, wanted 1`);
      if (wrong.length) { ok = false; notes.push(`${tag}${wrong.join('; ')}`); }
    });
    return { ok, notes, lines: [...a.lines, ...b.lines] };
  }
  return { pvp };
};
