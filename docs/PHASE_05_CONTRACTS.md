# Phase 05 · Clan and Lantern screen contracts v1

For Fable's integration from `e429c0db6d3ab31f008266045b5c9dec2398ceec`. These are read-only presentation contracts. This first checkpoint defines the interface. Check the latest implementation notes before enabling features. Fable owns scene wiring, visuals and the shared pack build. Astra owns the adapters, command validation, receipts and rules.

## Clan screen

Read `session.screen_state()` on the existing RealmSession. The view is a detached Dictionary. Refresh after a state change. Field types and sample values follow.

```json
{"version":1,"authority":"sealed","state":"in","connected":true,"realm":"realm-id","me":"member-id","clan":{"name":"Herons","claims":[],"vault":{"items":{"oak_log":10}}},"bag":{"oak_log":3},"traders":[],"offers":[],"pending":false,"reason":""}
```

- Authority is `local` (story), `look` (read only), `live` (legacy open War) or `sealed` (keeper). State is the session's current string. Empty clan and bag are valid. Claims, traders and offers retain the existing server view schema. Quantities are whole, nonnegative units keyed by item ID. Never fill missing remote inventory from the story bag.
- Enable sealed actions only while connected and no order is pending. Use existing `session.order(command)` for sealed actions. A submitted command is pending until receipt. Keep the previous confirmed inventory on a disconnect. Do not predict a second payout. Continue using the existing local or open controller for other modes.
- Use `reason` for feedback. Do not store invitation keys, identity proofs or transport packets in UI state. Never send the displayed bag, ownership or clan back as authority.

## Lantern House

Read `house.screen_state()` on the existing LanternHouse. An idle view has an empty round and empty seats. For the new multi-seat table service, `snapshot(seat)` returns the same base fields. Bind seat to the authenticated connection at the host. Never accept another seat number from a client.

```json
{"version":1,"kind":"poker","round":"opaque-id","phase":"playing","seat":0,"actor":1,"seats":[{"seat":0,"name":"You","stack":80,"committed":20}],"board":[],"cards":[],"pot":20,"held":20,"available":80,"payout":0,"pocket":-1,"pending":false,"reason":""}
```

- `kind` is `poker`, `roulette` or empty. Phases are `idle`, `betting`, `playing`, `settling`, `settled`. A seat or actor of −1 means none. Seat numbers start at zero. Board and private cards use the existing Holdem card IDs. Never include the deck, hidden seats' cards, seed or proof material.
- All money is integer garlic. `available` excludes the hold. `held` is already reserved, so never subtract it twice. `payout` includes returned stake. Display final winnings only on a settled receipt. Pocket −1 is unrevealed. Show the existing roulette bet overlay for pending selections.
- Use the existing house actions for the current paired transport. New multi-seat service actions require a round ID, monotonically ordered command number and host-bound seat. Disable duplicate actions while pending. No client sets a pot, result, card or payout. Hosts can see private cards in the trusted-friends model. No public matchmaking or real money.

## Integration boundary

Check for `has_method("screen_state")` until the adapter checkpoint is joined. Do not infer transport support from an example. New multiplayer screens must remain private and gated until their live controller and reconnect flow are covered. Keep stage assets and reference images unchanged on the Astra branch. Fable rebuilds the shared packs once on integration.
