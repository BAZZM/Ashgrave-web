# One combat ruleset (combat pass, Dec 2026)

Plan for the owner: Claude Doc "Combat pass: one ruleset and a tuning plan". Numbers it rests on:
`/mnt/project-files/combat-pass/NUMBERS.md` (project files).

## The rule sets before the pass

| # | Rule set | Where |
|---|---|---|
| 1 | Solo duel | `duel.gd`, `duel_enemy.gd`, `duel_posture.gd`; numbers in `combat_tune.gd` |
| 2 | PvP duel | `duel_pvp.gd` and the `pvp` branches of the duel files |
| 3 | Tick timing | `combat_tick.gd`, behind `?combat=tick` |
| 4 | War fights (draft PRs 62-66) | `war_sim.gd`, `war_rules.gd`: own HP, damage, window |

## Steps

1. **Core, no balance change (this step).** `game/scripts/combat_rules.gd` holds what a hit does: element
   multiplier, chain growth, every counter (`RIPOSTE` and `riposte_mult`), PvP attack damage, deflect, every heal
   (`heal`), and the side-blow floor (`side_hit`). The duel files call it; none keeps its own copy. `fair = true` is
   the PvP (later War) mode: longsword feel for every family. `war_sim.gd` takes its tick from `combat_tick.gd`.
   Side blows (returned shot, storm parry, perk g3, Duelist counter) now go through `Duel._side_hit`, so they can
   enrage a foe like any other hit (before, enrage waited for the next cut).
2. Weapons and armour tuning (after the owner's playtest): leech as a share of damage, chain cap, grave element,
   armour drops by level band, armour ward (owner's choice).
3. Boss numbers (after playtest and a bot timing sweep); quest bosses read their parry window by their own level.
4. Fair mode for PvP (per-family normalised damage, boons off, traits at half, level bracket); then War adopts the core
   (fighter cards from real gear, slowed walk while telegraphed, real arrows).

Tick timing becomes the only timing once a feel test of `?combat=tick` passes; the perfect parry then gets READ
scaling in ticks.

## The clash (owner, 17 Dec: "like a lightsaber clash")

Built on the blade lock (`Tune.READ.lock_*`). Solo: elites, guardians (Act 3 bosses and Jamsheed are guardians) and
land foes from `lock_wild_level` bind blades on a parried heavy blow; a guardian pushes up to `lock_rage` harder as its
health runs out; sparks and shake grow toward either end; a close win (`lock_close`, `lock_close_time`) is slow motion.
Every press mashes: a tap, a click, SPACE or pad A (`Duel.input_lock_push`); a swipe still does.

PvP (combat version 3 on both cards, so older games never see one): a perfect parry of an overhead starts a clash
(`res` outcome `clash`). Both games send their press count (`cm`, every 0.2 s); the defender decides at either end of
the bar or after 3 s and sends `cend` (`w`/`l`/`d` from its side, with its blow). The loser takes the winner's blow
(the PvP riposte) and posture; the winner attacks next; a draw gives the turn to the defender. The other game gives up
waiting 2 s after the time. Scenario `pvp-clash` (bots: overheads only, perfect parries, mashing).
