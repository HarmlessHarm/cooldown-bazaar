# Supported cooldowns

The market supports every profession cooldown and doesn't check that a seller knows the recipe. This table and `addon/CooldownBazaar/Cooldowns.lua` change together.

| Id | Profession | Cooldown | Duration | Spell or item | Source of the duration |
|---|---|---|---|---|---|
| `transmute_arcanite` | Alchemy | Transmute: Arcanite | 48 h | 17187 | another Forever addon |
| `transmute_elemental` | Alchemy | elemental transmutes (any) | 24 h | 17559 to 17566, 25146 | Classic, unconfirmed |
| `transmute_legionite` | Alchemy | Transmute: Legionite | 24 h | 1317279 | id from another Forever addon, duration a guess |
| `transmute_truesilver` | Alchemy | Mithril to Truesilver | 1 h | 11480 | another Forever addon |
| `transmute_gold` | Alchemy | Iron to Gold | 1 h | 11479 | another Forever addon |
| `mooncloth` | Tailoring | Mooncloth | 96 h | 18560 | another Forever addon |
| `salt_shaker` | Leatherworking | Refined Deeprock Salt | 72 h | item 15846 | Classic, unconfirmed |
| `cured_rugged_hide` | Leatherworking | Cured Rugged Hide | 72 h | 19047 | Classic, unconfirmed |

"Another Forever addon" means the notes in an installed profession addon, facts only. We haven't measured any of these ourselves.

- **Shared timers:** Arcanite, elemental and Legionite share one cooldown. The two one-hour transmutes each have their own.
- **Checking a duration:** craft it, then type `/cdb cooldowns`. It prints how long the game says each running cooldown lasts. Correct the table when it differs.
- **Readiness:** the addon reads a running cooldown from the game. When the game doesn't report one, the seller types the hours in the offer form.
- Ids are a contract (wire format and saved data): add new ones, never rename.
