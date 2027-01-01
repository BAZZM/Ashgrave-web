# Playtest 11: the game comes into a sealed realm (W01, W03)

The live game now speaks a sealed host's numbered orders, from the clan page of a story save. Private loopback only, for trusted friends.
It is **not** secure competitive play: see "What is still open". Evidence: project files, `playtest-11/realm/`.

## What a player sees

Clan page, LOOK IN ON A HOST. When the host is sealed (`war_host.gd --sealed`) there is a COME IN button. Inside, the page shows SEALED REALM, the clan, its vault and the player's goods as the host reports them, the last three receipts, and FOUND A CLAN, JOIN, RAISE WALLS, MEND, HAMMER and LEAVE. Pressing a thing moves ten of it. Orders that need feet (founding, the vault) walk the player's body there at a run; the host checks every step as before. Leaving the page leaves the realm.

## How it holds

- **What crosses** (U1): a name, the worn helm and armour as `Items.stand_in`, and the clan's mask and cord when founding. No weapon, goods, garlic, skills or clan. Words that claim wealth are refused before they get a number, and by the host too.
- **Orders** (`realm_orders.gd`, rules alone): numbered and written to `user://realm_orders.json` before they are said, one on its way at a time. After a lost line or a restart each is asked about (`q`) and said (`t`) only when the host answers that nothing was done. A receipt whose mark is not ours is not taken for ours. A host back from an older save renumbers what was not done.
- **Identity**: the existing nonce and proof, unchanged. A new key is random per realm, and is on disk before "hi".
- **The story**: `submit`, which the story's camp code calls, is refused inside a realm, because its callers move the story's goods. Sealed orders go through `order` alone.
- The host, `online.gd` and the open-war wire are untouched: no host file changed.

## Checks

| Check | Result |
|---|---|
| `war-orders` (new) | pass, 41 orders: one receipt each, done once; host killed `applied`, `saved`, `told`; line dropped twice; game killed with two unanswered; 60 logs and 12 ore accounted for; story save byte for byte the same |
| in it: rules against `war_ledger.gd` | 600 orders over random losses, restarts and rollbacks, each done once |
| `war-receipts` `war-look` `war-online` `war-line` `war-scar` `clan` `clan-feud` `pin-hud` | 8 of 8 pass |
| `tools/realm_trial.gd`, `tools/sealed_restart_trial.gd` | 125 of 125, 52 of 52 |
| `tools/smoke.js`, `budget` with `BUDGET_ONLY=download` | pass, pass |

Sizes (gzip): core 2.71 of 2.75 MB (+1.3 KB since the last committed pack), desktop add-on 3.78 of 8.00 (+6 KB), east 0.350 of 0.35 (same file as before). The scripts are in the desktop add-on, as LOOK IN's are.

## What is still open

- **No gathering.** A player owns only the starting supplies (60 oak, 12 copper, 6 iron, 4 marigold). That is enough for a clan and 13 of 20 timber stretches, and no more. Proposal, not built: a `gather` order at the nodes `war_world.gd` already makes, with the host checking distance, time and regrowth, paid through `ledger.give`.
- **Only on the page.** No walking about, fighting, robbing or cannon in a sealed realm from the game. The body can be struck while it stands there.
- **Exchange** (`offer_exchange` and so on), building, plans, claims and trust can be sent by `order` but have no buttons. Exchange needs more first: the host tells nobody of an offer. Nor does it send the impact history.
- **Combat rank** is shown on the player's own page and not sent: the wire has no field for it.
- JOIN asks through the system's own text box; where that is missing (some Linux desktops) it does nothing. JOIN and MEND were not tried by the robot.
- Two copies of one profile giving the very same order under the same number would share one receipt.
- New keys still bring new supplies, the line is not encrypted, the host's save is plain JSON with key hashes, and files are not forced to disk (A2, A3). Windows was not tried.
- A person has not tried it.

## Note for Astra: W01/W03 taken in turn 11

Please do not build these again. This lane now owns:

- **Files**: `game/scripts/realm_orders.gd`, `realm_session.gd`, `realm_page.gd`, `realm_orders_bot.gd`, `tools/check/realm.js`, and the `o` role in `war_online_bot.gd`.
- **Protocol, client side**: `who`, `look` then `hi` with a proof on a sealed host; `t`, `q` and `r`; feet (`f`) for the walk; reading `glance`, `in`, `back`, `clans`, `s` and `full`.
- **On disk**: `user://realm_orders.json` (`ashgrave_realm_orders_v1` in a browser), keyed by realm and player.

Left open, and free to take: host-side gathering; an offer notice and the impact history on the wire, then exchange buttons; A2 (salted verifiers, an encrypted line); A3 (forced writes); A4; A5; Windows runs; the sealed realm walked about in, not only from the page.
