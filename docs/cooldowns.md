# Supported cooldowns

The market supports every profession cooldown, and doesn't check that a seller knows the recipe.

**Not verified on WoW Forever yet.** The list and durations below are the Classic values as a starting point. The Phase 0 gossip test (Uplink roadmap) writes down which cooldowns exist in Forever and how long they are; update this table and `addon/CooldownBazaar/Cooldowns.lua` together when it does.

| Id | Profession | Cooldown | Duration (start value) | Spell id (readiness) | Verified |
|---|---|---|---|---|---|
| `transmute_arcanite` | Alchemy | Transmute: Arcanite | 48 h | 17187 | no |
| `transmute_elemental` | Alchemy | elemental transmutes (any) | 24 h | | no |
| `transmute_truesilver` | Alchemy | Transmute: Mithril to Truesilver | 48 h | | no |
| `transmute_gold` | Alchemy | Transmute: Iron to Gold | 48 h | | no |
| `mooncloth` | Tailoring | Mooncloth | 92 h | 18560 | no |
| `salt_shaker` | Leatherworking | Refined Deeprock Salt (Salt Shaker) | 72 h | | no |
| `cured_rugged_hide` | Leatherworking | Cured Rugged Hide | 72 h | | no |

Without a spell id the seller enters readiness by hand. Ids are a contract (wire format and Uplink data): add new ones, never rename.
