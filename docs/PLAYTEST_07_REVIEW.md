# Playtest 07 review • 31 December 2026

Review branch `claude/project-thread-2uflo8`, based on Astra's checkpoint `94f3bb25` and dev `b345e20b`.
Nothing here is on `dev` or `main`. Public Build 32 is unchanged.

## What was verified about the handover

- The nine commits it names exist. `94f3bb25` is one squashed commit on dev `9c288250`, not a merge, so the
  seven draft pull requests will not show as merged by it.
- Merging the eight branches again by hand gives the same `game/` tree as `94f3bb25`, byte for byte.
- Lost in the squash and restored here: `lane/astra-town-cost`'s return to Build 33's limits (64 MB video for
  the duels, 500 draws in the village; `tools/check/budget.js`) and `tools/town_corners.py`. The branches'
  evidence pictures and `docs/BUILD33.md`, `docs/LEDGER.md` are still only on their own branches.
- `build.py --check`, `--stripcheck` and the smoke test pass on `94f3bb25`.
- On the joined review branch: `node tools/check.js --quick` 23 of 23, and `budget` passes at the restored limits
  (core pack 2.72 of 2.75 MB, phone tier 11.86 of 11.90 MB, phone memory peak 115 of 116 MB).

## What the four lanes changed, and how each was challenged

| Lane | Change | Challenge (re-run it) | Result |
| --- | --- | --- | --- |
| Multiplayer and economy | Hold'em scored a sixth and seventh card as kickers; a join code sent as a number seated a stranger; 57 test cases | An oracle of its own: the score of seven cards must equal the best of its 21 five-card hands, 20,000 seeded deals | Old code 14,374 mismatches, new code 0 |
| Combat and progression | Named bands hunted a new hero; Enter on a result also pressed FIGHT | `python3 tools/play_probe.py duels --only=quest: --plan=idle` with the old and the new `hud.gd` | `fighting again=true`, then `false` |
| HUD and accessibility | The gate was built in every land scene (both HUD pins failed); tables by pad and keys; phantom bet on touch; drawn suits; labels off faces | `node tools/check.js --quick` on the merged tree with `tools/pins` untouched | 23 of 23, four pins pass |
| Character and environment art | Seated figures rest both forearms on the table; the room has a key light and readable materials | `python3 tools/lantern/look.py OUT --job=room-start`, pictures in the project folder under `playtest-07/art/` | Hands 0.56 m (hanging) to 0.86 m (on the 0.83 m table); dark share of the picture 50% to 24% |

Found by the integrator replaying the opening with real inputs (`python3 tools/play_probe.py route --tables`):
after the HUD lane's guard against the phantom tap, every click within 0.3 s of a page change was dropped, so
leaving a finished game and choosing the wheel did nothing. Now only the press that opened the page is refused.
The same route then completes: Maren, Brannoc, Wren, 30 garlic, a 20-garlic game and a spin, a lost fight, a won
fight, the next objective.

## Garlic accounting

- A lost fight costs no garlic. The opening cannot be starved: 30 after the first quest, 142 to 144 after the
  first win, about 21 less for a player who lost a game and a spin.
- Chips are conserved over 4,234 seeded hands with side pots and splits; every roulette bet pays the single-zero
  price; reloading in a hand neither dodges a loss nor doubles a win.
- The house writes the purse as a whole number (`_wallet(amount)`), not as a change. Together with the save
  being last-writer-wins, **a second tab undoes any loss**. This is older than the Lantern House, but the tables
  are the first place where it pays.
- **The bots leak garlic**: a fixed strategy wins about +1.08 garlic a hand from 20 staked, without end. Until
  that is tuned, the tables are a faucet for the story's economy.
- Open by design: winnings from a friend's table go into the story save.

## Multiplayer trust: where it stands and what it needs

Today: one invited peer, the public relay, a code that routes but proves nothing, the host deals and sees the
deck, saves are local files. Proven failures (`tools/lantern/qa.js`, report in the project folder under
`playtest-07/mp/REPORT.md`): a forged host message can settle a guest's hand at any figure, a forged "bye" voids
a hand, a guest who walks out makes the host pay, a host who dies leaves a won hand unpaid.

Order of work, cheapest first:

1. **Settle by change, once.** Every round gets an id; the save keeps a small ledger of round id, stake held and
   result. The purse changes by the result when the ledger row closes, and a row closes once. A stake is moved
   out of the purse into the row when the player sits (so a reload finds it and either resumes or refunds). This
   alone fixes the unpaid win, the forfeited spin and the wrong player paying, and needs no server.
2. **The host plays on.** A seat that falls silent is folded after the 30 seconds, and the hand is finished and
   settled from the host's state.
3. **Sign what is sent.** Both sides make a key pair when the invitation is made, the code carries the host's
   public key, and every message is signed and numbered. Forged host messages and forged goodbyes stop here.
   The relay can still read the guest's own cards unless they are sent sealed to the guest's key.
4. **A dealer nobody owns.** Private cards, more than two people, rematches and anything of value between
   strangers need a small trusted table service (the `war_host.gd` pattern: one process, WebSocket, rules alone),
   which holds stakes and deals. Local saves stay editable, so real value needs server-held purses as well. This
   costs money to run and is the owner's decision.

Until steps 1 to 3 are in, the tables are for trusted friends on disposable profiles, as the handover says.

## Still open

- No fight on the road north: with the band fix, a player who follows the trail reaches the tower unfought.
  Suggested: one Field Thrall within 8 units of the trail near z = -58. Left alone because it changes the land.
- The town wall east of the north gate still slides a hero who holds north from x > 4 (no trap found).
- At land distance the Heir's three progression states and the bandit are nearly the same dark shape.
- Phones: split and corner strips on the mat are about 6 px wide at 844x390; much HUD text is 8 to 10 px.
- A pad cannot type a friend's code. `--menutest` fails from the craft screen on, on the base as well.
- The tables are closed everywhere in the shared war (`--start=war`), a side effect of the L-key guard.
- Not done: two real networks, a real gamepad, a real phone, the full release suite.
