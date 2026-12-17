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
