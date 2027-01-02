# F4: the pins that move, old to new

Read off `pin-content` and `pin-hud` on 839f4794. Nothing was recorded. 135 rows in `content.json`.

## Foes: which habits each strong foe notices, and its line when it does (F4-5)

22 rows.

```
tables.land.FOES.barguest.reads: (none) -> ["dodge", "block"]
tables.land.FOES.bellman.reads: (none) -> ["parry", "dodge"]
tables.land.FOES.bellman.seen: (none) -> Same note. Every time.
tables.land.FOES.boggart.reads: (none) -> ["block", "dodge"]
tables.land.FOES.cragrat.reads: (none) -> ["block", "cut"]
tables.land.FOES.crowlad.reads: (none) -> ["dodge", "parry"]
tables.land.FOES.crowlad.seen: (none) -> Go on. Hop again.
tables.land.FOES.drumlad.reads: (none) -> ["parry", "block"]
tables.land.FOES.drumlad.seen: (none) -> I can count to three.
tables.land.FOES.gryker.reads: (none) -> ["parry", "dodge", "cut"]
tables.land.FOES.gryker.seen: (none) -> Ready, are you.
tables.land.FOES.gytrash.reads: (none) -> ["dodge", "cut"]
tables.land.FOES.keeper.reads: (none) -> ["block", "cut"]
tables.land.FOES.keeper.seen: (none) -> Same again, is it.
tables.land.FOES.pyre.reads: (none) -> ["block", "parry"]
tables.land.FOES.pyre.seen: (none) -> Noted. In triplicate.
tables.land.FOES.rustler.reads: (none) -> ["parry", "cut"]
tables.land.FOES.rustler.seen: (none) -> Sheep do that.
tables.land.FOES.seer.reads: (none) -> ["parry", "dodge", "cut"]
tables.land.FOES.seer.seen: (none) -> I saw that on Tuesday.
tables.land.FOES.sohei.reads: (none) -> ["dodge", "cut"]
tables.land.FOES.sohei.seen: (none) -> You lean before you leap.
```

## Weapons: families made level (F4-7); Gritstone Club nearer its tier (F4-9); `describe` is the scythe's 1.5x said as 2x

38 rows.

```
items.censer_chain.info.break_mult: 1.25 -> 0.95
items.crossing_out.describe: Reaps: every third cut of an opening hits 1.5x, 168% damage, Bleed I: cuts bleed for 10... -> Reaps: every third cut of an opening hits 2x, 168% damage, Bleed I: cuts bleed for 10% ...
items.crossing_out.info.break_mult: 1.25 -> 1.45
items.crow_moon.describe: Reaps: every third cut of an opening hits 1.5x, 155% damage, Grave -> Reaps: every third cut of an opening hits 2x, 155% damage, Grave
items.crow_moon.info.break_mult: 1.2 -> 1.4
items.eel_line.info.break_mult: 1.2 -> 0.9
items.glass_thread.info.break_mult: 1.4 -> 1.0
items.grit_club.info.break_mult: 1.3 -> 1.1
items.hay_reaper.describe: Reaps: every third cut of an opening hits 1.5x, 120% damage -> Reaps: every third cut of an opening hits 2x, 120% damage
items.hay_reaper.info.break_mult: 1.1 -> 1.3
items.hook_and_chain.info.break_mult: 1.2 -> 0.9
items.ivy_snare.info.break_mult: 1.2 -> 0.9
items.kingfisher_leash.info.break_mult: 1.25 -> 0.95
items.plumb_line.info.break_mult: 1.6 -> 1.2
items.rattle_chain.info.break_mult: 1.3 -> 0.95
items.red_margin.info.break_mult: 1.0 -> 1.15
items.red_ribbon.info.break_mult: 1.4 -> 1.0
items.run_on_sentence.info.break_mult: 1.45 -> 1.05
items.shadow_tether.info.break_mult: 1.4 -> 1.0
tables.combat_tune.FAMILY_TIPS.scythe: SCYTHE: REAP. Every third cut of an opening hits 1.5x. -> SCYTHE: REAP. Every third cut of an opening hits 2x.
tables.combat_tune.WEAPON.chain.chain: 0.05 -> 0.03
tables.combat_tune.WEAPON.scythe.reap: 1.5 -> 2.0
tables.items.WEAPONS.censer_chain.break_mult: 1.25 -> 0.95
tables.items.WEAPONS.crossing_out.break_mult: 1.25 -> 1.45
tables.items.WEAPONS.crow_moon.break_mult: 1.2 -> 1.4
tables.items.WEAPONS.eel_line.break_mult: 1.2 -> 0.9
tables.items.WEAPONS.glass_thread.break_mult: 1.4 -> 1.0
tables.items.WEAPONS.grit_club.break_mult: 1.3 -> 1.1
tables.items.WEAPONS.hay_reaper.break_mult: 1.1 -> 1.3
tables.items.WEAPONS.hook_and_chain.break_mult: 1.2 -> 0.9
tables.items.WEAPONS.ivy_snare.break_mult: 1.2 -> 0.9
tables.items.WEAPONS.kingfisher_leash.break_mult: 1.25 -> 0.95
tables.items.WEAPONS.plumb_line.break_mult: 1.6 -> 1.2
tables.items.WEAPONS.rattle_chain.break_mult: 1.3 -> 0.95
tables.items.WEAPONS.red_margin.break_mult: 1.0 -> 1.15
tables.items.WEAPONS.red_ribbon.break_mult: 1.4 -> 1.0
tables.items.WEAPONS.run_on_sentence.break_mult: 1.45 -> 1.05
tables.items.WEAPONS.shadow_tether.break_mult: 1.4 -> 1.0
```

## Rings (F4-2) and the Verdict Ring (F4-4): new rows; the shop's and the slot's lists grow by them. No set row moves: set rules are in `procs.gd`, which is not pinned

14 rows.

```
items.clog_ring: (none) -> {"describe": "A much wider parry, but one dodge only, slow to refill", "exists": true, ...
items.eel_ring: (none) -> {"describe": "Perfect dodge: heals 2%, next cut +40%. A narrower parry", "exists": true...
items.lark_ring: (none) -> {"describe": "A fight's first 10s: cuts +25%. After that, -8%", "exists": true, "hero_l...
items.teetotal_ring: (none) -> {"describe": "Cuts +12%, but no flask in a fight", "exists": true, "hero_look": {"accen...
items.tight_ring: (none) -> {"describe": "Blows on you -20%, for 3 garlic a point kept off", "exists": true, "hero_...
items.verdict_ring: (none) -> {"describe": "surge fills faster, parries heal 2", "exists": true, "hero_look": {"accen...
items_by_slot.4.1: ["ember_ring", "oath_ring"] -> ["ember_ring", "oath_ring", "clog_ring", "tight_ring", "teetotal_ring", "eel_ring", "la...
shop.stock: [{"buy": 0, "id": "iron_longsword", "sell": 0, "starting": true, "tab": "weapon"}, {"bu... -> [{"buy": 0, "id": "iron_longsword", "sell": 0, "starting": true, "tab": "weapon"}, {"bu...
tables.items.ARMOUR.clog_ring: (none) -> {"dodge_most": 1, "dodge_regen": 0.7, "name": "Clog Ring", "price": 2600, "pve": true, ...
tables.items.ARMOUR.eel_ring: (none) -> {"drops": "Hexers and chanters, out of the mire", "loot": true, "name": "Eel Ring", "pr...
tables.items.ARMOUR.lark_ring: (none) -> {"drops": "The Knocker-Up, the first time. Crow lads after that", "loot": true, "name":...
tables.items.ARMOUR.teetotal_ring: (none) -> {"damage": 1.12, "drops": "The Night Foreman, the first time. The Sworn Warden in the t...
tables.items.ARMOUR.tight_ring: (none) -> {"name": "Tightwad's Ring", "price": 4200, "pve": true, "set": "", "slot": "ring"}
tables.items.ARMOUR.verdict_ring: (none) -> {"drops": "the Assizes, whatever the verdict", "leech": 2, "loot": true, "name": "Verdi...
```

## Loot: eel, lark and teetotal rings join these tables, and the Learned Friend has one of his own. `rolls` are sample throws of a table: a row more shifts the dice of the rest

55 rows.

```
loot.data.tables.chanter.entries: [{"chance": 0.06, "id": "kingfisher_leash", "rarity": "uncommon"}, {"chance": 0.6, "id"... -> [{"chance": 0.06, "id": "kingfisher_leash", "rarity": "uncommon"}, {"chance": 0.6, "id"...
loot.data.tables.crowlad.entries: [{"chance": 0.5, "id": "rook_feather", "rarity": "common"}, {"chance": 0.04, "id": "roo... -> [{"chance": 0.5, "id": "rook_feather", "rarity": "common"}, {"chance": 0.04, "id": "roo...
loot.data.tables.elite4.entries: [{"chance": 0.05, "id": "crow_moon", "rarity": "rare"}, {"chance": 0.08, "id": "pine_sp... -> [{"chance": 0.05, "id": "crow_moon", "rarity": "rare"}, {"chance": 0.08, "id": "pine_sp...
loot.data.tables.foreman.entries: (none) -> [{"first": true, "id": "teetotal_ring", "rarity": "rare"}]
loot.data.tables.hexer.entries: [{"chance": 0.04, "id": "bell_staff", "rarity": "uncommon"}, {"chance": 0.06, "id": "gr... -> [{"chance": 0.04, "id": "bell_staff", "rarity": "uncommon"}, {"chance": 0.06, "id": "gr...
loot.data.tables.knocker_up.entries: [{"chance": 0.5, "id": "warden_bell", "rarity": "uncommon"}] -> [{"chance": 0.5, "id": "warden_bell", "rarity": "uncommon"}, {"first": true, "id": "lar...
loot.data.tables.learned_friend: (none) -> {"gold": 400, "kind": "boss", "pools": ["sworn", "forge"], "signature": [["crown_shard"...
loot.rolls.chanter.1.drops.0.id: bogroot -> frost_bind
loot.rolls.chanter.1.drops.0.rarity: common -> rare
loot.rolls.chanter.1.drops.1.id: kingfisher_leash -> bogroot
loot.rolls.chanter.1.drops.1.rarity: uncommon -> common
loot.rolls.chanter.2.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}] -> [{"id": "bogroot", "n": 2, "rarity": "common"}, {"id": "kingfisher_leash", "n": 1, "rar...
loot.rolls.chanter.3.drops: [{"id": "frost_bind", "n": 1, "rarity": "rare"}, {"id": "bogroot", "n": 1, "rarity": "c... -> [{"id": "bogroot", "n": 1, "rarity": "common"}]
loot.rolls.chanter.4.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}] -> []
loot.rolls.chanter.5.drops.0.n: 1 -> 2
loot.rolls.chanter.6.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}] -> [{"id": "drowned_rosary", "n": 1, "rarity": "uncommon"}, {"id": "bogroot", "n": 1, "rar...
loot.rolls.chanter.7.drops.0.id: bogroot -> bell_bronze
loot.rolls.chanter.7.drops.0.n: 2 -> 1
loot.rolls.chanter.7.drops.0.rarity: common -> uncommon
loot.rolls.chanter.8.drops: [{"id": "drowned_rosary", "n": 1, "rarity": "uncommon"}, {"id": "bogroot", "n": 1, "rar... -> [{"id": "bogroot", "n": 1, "rarity": "common"}]
loot.rolls.chanter.9.drops: [] -> [{"id": "bogroot", "n": 1, "rarity": "common"}]
loot.rolls.crowlad.1.drops: [{"id": "cinder", "n": 1, "rarity": "common"}, {"id": "rook_talons", "n": 1, "rarity": ... -> [{"id": "red_thread", "n": 1, "rarity": "common"}, {"id": "cinder", "n": 1, "rarity": "...
loot.rolls.crowlad.2.drops: [{"id": "choir_fork", "n": 1, "rarity": "uncommon"}, {"id": "broken_blade", "n": 1, "ra... -> [{"id": "broken_blade", "n": 1, "rarity": "common"}]
loot.rolls.crowlad.3.drops.0.n: 1 -> 2
loot.rolls.crowlad.4.drops: [{"id": "red_thread", "n": 1, "rarity": "common"}, {"id": "broken_blade", "n": 1, "rari... -> [{"id": "rook_feather", "n": 1, "rarity": "uncommon"}]
loot.rolls.crowlad.5.drops: [{"id": "choir_fork", "n": 1, "rarity": "uncommon"}, {"id": "cinder", "n": 1, "rarity":... -> [{"id": "cinder", "n": 1, "rarity": "common"}]
loot.rolls.crowlad.6.drops: [{"id": "cinder", "n": 1, "rarity": "common"}] -> [{"id": "choir_fork", "n": 1, "rarity": "uncommon"}, {"id": "rook_feather", "n": 1, "ra...
loot.rolls.crowlad.7.drops.1.rarity: uncommon -> common
loot.rolls.crowlad.8.drops: [] -> [{"id": "red_thread", "n": 1, "rarity": "common"}, {"id": "cinder", "n": 1, "rarity": "...
loot.rolls.crowlad.9.drops: [{"id": "cinder", "n": 1, "rarity": "common"}] -> [{"id": "red_thread", "n": 1, "rarity": "common"}, {"id": "rook_feather", "n": 1, "rari...
loot.rolls.elite4.1.drops: [{"id": "broken_blade", "n": 1, "rarity": "common"}] -> [{"id": "broken_blade", "n": 1, "rarity": "common"}, {"id": "pine_splitter", "n": 1, "r...
loot.rolls.elite4.2.drops.0.id: oath_ring -> rook_feather
loot.rolls.elite4.2.drops.0.rarity: rare -> uncommon
loot.rolls.elite4.2.drops.1.id: crow_moon -> broken_blade
loot.rolls.elite4.2.drops.1.rarity: rare -> common
loot.rolls.elite4.3.drops: [{"id": "rook_feather", "n": 1, "rarity": "uncommon"}, {"id": "cinder", "n": 1, "rarity... -> [{"id": "broken_blade", "n": 1, "rarity": "common"}]
loot.rolls.elite4.4.drops: [{"id": "broken_blade", "n": 1, "rarity": "common"}] -> [{"id": "cinder", "n": 1, "rarity": "common"}, {"id": "broken_blade", "n": 1, "rarity":...
loot.rolls.elite4.5.drops.1.id: broken_blade -> cinder
loot.rolls.elite4.6.drops.0.id: rook_feather -> cinder
loot.rolls.elite4.6.drops.0.rarity: uncommon -> common
loot.rolls.elite4.7.drops: [{"id": "rook_feather", "n": 1, "rarity": "uncommon"}] -> [{"id": "cinder", "n": 1, "rarity": "common"}, {"id": "rook_feather", "n": 1, "rarity":...
loot.rolls.elite4.8.drops: [{"id": "rook_feather", "n": 1, "rarity": "uncommon"}] -> []
loot.rolls.elite4.9.drops: [{"id": "cinder", "n": 1, "rarity": "common"}, {"id": "rook_feather", "n": 1, "rarity":... -> [{"id": "broken_blade", "n": 2, "rarity": "common"}]
loot.rolls.foreman.0.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}, {"id": "iron_ore", "n": 2, "rarity": "c... -> [{"id": "bogroot", "n": 1, "rarity": "common"}, {"id": "iron_ore", "n": 2, "rarity": "c...
loot.rolls.hexer.1.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}, {"id": "bell_staff", "n": 1, "rarity": ... -> [{"id": "frost_bind", "n": 1, "rarity": "rare"}]
loot.rolls.hexer.2.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}] -> [{"id": "bogroot", "n": 1, "rarity": "common"}, {"id": "bell_staff", "n": 1, "rarity": ...
loot.rolls.hexer.3.drops.0.id: frost_bind -> bogroot
loot.rolls.hexer.3.drops.0.rarity: rare -> common
loot.rolls.hexer.4.drops: [{"id": "bogroot", "n": 1, "rarity": "common"}] -> []
loot.rolls.hexer.6.drops: [] -> [{"id": "drowned_rosary", "n": 1, "rarity": "uncommon"}]
loot.rolls.hexer.7.drops.0.id: bogroot -> bell_bronze
loot.rolls.hexer.7.drops.0.rarity: common -> uncommon
loot.rolls.hexer.8.drops: [{"id": "drowned_rosary", "n": 1, "rarity": "uncommon"}] -> []
loot.rolls.knocker_up.0.drops: [{"id": "hide", "n": 1, "rarity": "common"}] -> [{"id": "hide", "n": 1, "rarity": "common"}, {"id": "lark_ring", "n": 1, "rarity": "rar...
loot.rolls.learned_friend: (none) -> [{"drops": [{"id": "broken_blade", "n": 1, "rarity": "common"}, {"id": "iron_ore", "n":...
```

## Quests: the five of the Assizes (F4-4)

6 rows.

```
quest_order: ["a1_thirty_first", "forge", "a1_bone", "line", "a1_tam", "poach", "a1_struck", "a2_flo... -> ["a1_thirty_first", "forge", "a1_bone", "line", "a1_tam", "poach", "a1_struck", "a2_flo...
quests.high_hearing: (none) -> {"accept": "Get on with it.", "act": 2, "decline": "I need a minute.", "finish": ["Clas...
quests.high_matter: (none) -> {"accept": "I'll hear the wolf out.", "act": 2, "decline": "I've had enough court.", "f...
quests.high_summons: (none) -> {"act": 2, "auto": true, "finish": ["Certified. The sum is correct. One of the charges ...
quests.high_verdict: (none) -> {"act": 2, "auto": true, "finish": ["There's a ring goes with it. Every verdict gets th...
quests.high_witness: (none) -> {"accept": "I'll ask round.", "act": 2, "decline": "I was never there.", "finish": ["Th...
```

## `pin-hud`

The default look is identical. The classic look differs in one entry, `tap_legend.47`: the smith's page just after "Bought and equipped.", as the record of the
save behind it, not as a picture. The stand-in hero bought a generated tier I scythe there, and its `break_mult` is 1.6 in place of 1.35. F4-7's scythe numbers are the
only cause.

Worth it? Yes: the scythe was the slowest family (+16% of the mean) and its break number is part of what brought it to +6%; how large a part was
not measured apart from Reap's. It can be left out of this round by putting three rows back in `items.json` (hay_reaper, crow_moon, crossing_out); no other piece depends on them.

## `pin-scenes`

Fails on this branch in Hearthvale and Greywood: meshes of the land, its houses and ground (F3's). It passed on F4-1 to F4-4 joined, before F2 and F3 came in,
and no F4 piece since draws anything on the land.

## `pin-figures` (the old look's character builder)

Missed in the first hand-over: it was not run then. Compared entry by entry on join 12 (fbe5c396):

- All 236 figures already there are the same, and so are all 810 legend entries. Nothing is gone.
- Six figures are new, `hero + ` clog, tight, teetotal, eel, lark and verdict `_ring`, and six materials (the check prints only the first two), one glow colour a ring.
- material_objects 2228 to 2294, material_objects_all_figures 939 to 957, mesh_objects 6607 to 6775, nodes 10612 to 10888.

**Does a ring need an entry?** It draws something in the old look: the right fist glows in the ring's colour (`placeholder_visual.gd`, `ring_glow`), by one material in
place of another and no mesh. The 168 mesh objects are the check's own: `pin_bot.gd` builds a whole hero, 28 meshes, for each item in the tables, and these are six more
heroes. No player's hero costs a mesh more. The default look does not read `ring_glow`.

Advice: keep the six entries and record them with the rest if the owner says yes. Ember Ring and Oath Ring have theirs, and leaving rings out of the check would hide a broken one.
