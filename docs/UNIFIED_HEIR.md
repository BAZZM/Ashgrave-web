# One Heir, three kinds of truth

Architecture for story, Lantern House, clans and the shared war. Playtest 09, 31 December 2026. Written by the lead (Claude Fable 5.2) from
what the code does at the tested commit, not from plans. It extends `docs/FACTIONS_NEXT.md`; where the two differ, this one describes what is built.

## The rule

A player has **one Heir**. What the Heir *is* travels everywhere. What the Heir *owns* never leaves the place that can vouch for it.

| # | Kind of state | Examples | Who is the authority | May cross to another place? |
|---|---|---|---|---|
| U1 | **Identity and earned look** | name, combat level rank (1, 10, 25, 45, 70, 90), worn outfit ids, Hollow keepsakes, crest | the story save (`run.gd`) | Yes, as *appearance only*. A host draws it and gives it no numbers. Generated ids go as `Items.stand_in(id)` |
| U2 | **Story wealth** | garlic (`gold`), bag, forged arms, quest flags, XP at the default 10x | the story save | **No.** Never read by a realm or counted by another player's game |
| U3 | **Table stakes** | garlic held for a round, round receipts | the Lantern ledger (`lantern_book.gd`, save key `lantern`, the book beside the save) | Only back into U2, once per round id |
| U4 | **Local clan** | `Run.data.clan`, `feud`, the scar of the last raid | the story save, through `clan.gd` | No |
| U5 | **Realm membership** | which realm, the key this player is known by there | `user://realms.json`, a reference only | It *is* the crossing: a name and a proof, no goods |
| U6 | **Realm property** | bags, vault, walls, land, power, receipts | the host (`war_host.gd`, `war_ledger.gd`), on its own disk | No. Issued and counted by the server only |

Three consequences follow, and each is enforced in code today:

1. **A realm never asks a game what it has.** A sealed realm (`war_host.gd --sealed`) issues a starter supply per identity and ignores goods, garlic and gear a client claims. Open realms (the default, the legacy test path) still trust the client and are for robots and private loopback only.
2. **The story save holds no server truth.** `realm_session.gd` is the single owner behind the Clan page with four authorities: `local`, `live` (the `--start=war` test save), `look` (a host looked in on, read only) and `sealed` (a sealed realm come into). Looking in writes nothing to the story save; the check `war-look` compares save, position and the raid in progress before and after a host kill and restart.
3. **Garlic is spent in exactly one book at a time.** A stake leaves the purse when committed and comes back through one settlement keyed by round id. A cut-off hand stays out of the purse until the house's rules arrive and settle it once.

## Boundaries a player can feel

| # | Boundary | Rule | State |
|---|---|---|---|
| B1 | Story to Lantern House | Press L in Ballusbag only. The house's pack is fetched then. The equipped Heir sits down (U1) | Built |
| B2 | Story to hosted realm | Clan page, LOOK IN ON A HOST. The story stands still under the page; closing drops the line | Built, read only, this machine only |
| B3 | Realm orders from a story save | COME IN on the same page, sealed realms only. A name and what is worn go (U1); orders are numbered, kept in `user://realm_orders.json` until the host's receipt, and done once | Built in turn 11, this machine only, from the page (`docs/p11/realm.md`). Since turn 13 WALK THERE walks the land and gathers, both decided by the host (`docs/p13/realm.md`, check `war-gather`). No fighting there |
| B4 | Leaving a fight | No menu, realm switch, table or dropped line may end an active PvP encounter in the player's favour | **Designed only** |
| B5 | Friend tables | Trusted friends. The host sees every card; saves are editable; the invite code opens the traffic | Stated in the UI. Not competitive |

## What must exist before any real stake (in order)

1. **A1 Sealed client.** Half done in turn 11: the live game speaks numbered sealed orders from the clan page. Since turn 13 it walks and gathers there by the host's count; fighting, robbing and exchange buttons are left.
2. **A2 Identity that survives a copied host save.** Key hashes in the host's plain JSON let whoever copies it log in as anyone. Salted, per-realm verifiers at least; an encrypted line before any host leaves loopback.
3. **A3 Forced-to-disk receipts.** Files are flushed, not fsynced: a power cut can lose the last order.
4. **A4 An authoritative table host.** Reuse the War host process: the host deals, holds stakes as U6-style server bags and settles; private cards by per-seat keys. Designed in `docs/LANTERN_HOUSE.md`, not built.
5. **A5 One archive of receipts.** The ledger keeps 12 closed rows and rejects the last 128 pruned ids; the realm keeps 64 impact records a player. Neither is a permanent record.

## What stays forbidden

- Importing boosted test gear, `--start=war` supplies, table winnings or story stockpiles into a realm.
- Saving a hosted clan over `Run.data.clan`.
- Publishing a host, a tunnel or a relay for stakes on robot evidence.
- Calling any peer-hosted table secure.
