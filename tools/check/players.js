'use strict';

module.exports = function register({ pvp, scenario }) {
  scenario('pvp', 'two players duel through one relay', (ctx) => pvp(ctx, 1), true);
  // Tick combat between two players (docs/TICK_COMBAT.md, "Player against player"): the ordinary two-player checks, and
  // every attack carries the tick it lands on, the defender shows at least 3 ticks of it and decides it at that tick.
  scenario('pvp-tick', 'two players duel under tick combat: attacks carry their landing tick and the defender decides them on it', async (ctx) => {
    const res = await pvp(ctx, 1, ['--combat=tick']);
    if (!res.ok) return res;
    const notes = res.notes;
    const lines = res.lines.filter((l) => /^PVPTICK /.test(l));
    const num = (l, k) => Number((new RegExp(`\\b${k}=(-?\\d+)`).exec(l) || [])[1]);
    const defs = lines.filter((l) => /^PVPTICK def /.test(l));
    const atks = lines.filter((l) => /^PVPTICK atk /.test(l));
    const outs = lines.filter((l) => /^PVPTICK res (hit|blocked|dodged) /.test(l));
    const late = outs.map((l) => num(l, 'at') - num(l, 'lands')).sort((x, y) => x - y);
    notes.push(`${atks.length} attacks sent with a landing tick, ${defs.length} defended on it; shown ticks ${defs.map((l) => num(l, 'left')).join(',')}; decided (ticks after the landing tick) ${late.join(',')}`);
    const wrong = [];
    if (!atks.length || !defs.length) wrong.push('no attack carried a tick');
    const sent = new Set(atks.map((l) => num(l, 'lands')));
    if (defs.some((l) => !sent.has(num(l, 'lands')))) wrong.push('a defender used a landing tick no attacker sent');
    if (defs.some((l) => num(l, 'left') < 3 || num(l, 'left') > num(l, 'of') || num(l, 'of') < 6)) wrong.push('a windup shown outside 3 ticks to its whole, or shorter than 6 ticks');
    const mid = late.length ? late[Math.floor(late.length / 2)] : 0;
    if (Math.abs(mid) > 2) wrong.push(`blows are decided ${mid} ticks from their landing tick (median), wanted within 2`);
    if (wrong.length) return { ok: false, notes: [...notes, ...wrong] };
    return { ok: true, notes };
  }, true);
  // A tick player against one without ticks (or on an older build): the extra keys are ignored and the duel is played by the old rule.
  scenario('pvp-mixed', 'a player under tick combat duels one without it: the ordinary two-player checks pass', (ctx) => pvp(ctx, 1, ['--combat=tick'], ['--combat=off']));
  // The clash (docs/COMBAT_UNIFY.md): overheads only and perfect parries (--clash), so the blades bind; both mash, the
  // defender decides, and both games agree on who won each clash.
  scenario('pvp-clash', 'two players clash blades (a perfect parry of an overhead): both mash, the defender decides, both agree on every result', async (ctx) => {
    const res = await pvp(ctx, 1, ['--clash']);
    if (!res.ok) return res;
    const notes = res.notes;
    const pick = (re) => res.lines.filter((l) => re.test(l));
    const begins = pick(/^PVP clash begin/);
    const ends = pick(/^PVP clash (won|lost|drawn)/);
    const won = ends.filter((l) => / won /.test(l)).length, lost = ends.filter((l) => / lost /.test(l)).length, drawn = ends.filter((l) => / drawn /.test(l)).length;
    notes.push(`${begins.length} clash starts, ends: ${won} won, ${lost} lost, ${drawn} drawn`);
    const wrong = [];
    if (begins.length < 2) wrong.push('no clash between the two players');
    if (won !== lost) wrong.push('the two games disagree on a clash (wins and losses do not pair up)');
    if (wrong.length) return { ok: false, notes: [...notes, ...wrong] };
    return { ok: true, notes };
  });
  scenario('pvp-2relay', 'two players duel through the same two relays, duplicates dropped', (ctx) => pvp(ctx, 2), true);
};
