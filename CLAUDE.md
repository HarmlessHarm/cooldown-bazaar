# Cooldown Bazaar

Cooldown Bazaar is a World of Warcraft: Forever addon for selling and booking profession cooldowns (transmutes, mooncloth, salt and the like) between players on the same region, ruleset and faction. Sellers publish standing offers and a slot calendar; buyers book one slot or a series; delivery is by cash-on-delivery mail, so the two never have to meet. **It works standalone**: no app, other addon, server or website (Harm, 2026-12-23). It can later become the first Uplink plugin (github.com/HarmlessHarm/uplink). The game is Blizzard's official Classic+, so Blizzard's addon rules apply.

**Read [docs/architecture.md](docs/architecture.md) before changing the wire protocol, saved data or the Uplink contract**, [docs/protocol.md](docs/protocol.md) for the message format and [docs/development.md](docs/development.md) for tooling.

## Current state

- Standalone version 0.2.0 (2026-12-24): market, standing offers with a slot calendar, bookings with a saved outbox, and the window (`/cdb`). Tested with simulated players in `addon/tests`, **not yet in the game**.
- `uplink/manifest.json` and `UplinkBridge.lua`: drafts for later. The bridge is not in the `.toc`.
- `server/`: placeholder. The marketplace's server-side logic lives on the shared Uplink backend; see `server/README.md`.
- The **internal gossip/round-trip test addon** (`UplinkTest`) lives in the Uplink repo, not here, and is never shipped to players. Don't mix the two.

## Rules

- **No automation that breaks Blizzard's rules.** The addon never buys, posts, crafts, sends or accepts mail, or posts to chat by itself. Posting an offer to trade chat is always a button press. Messages only go out in response to the player or to another addon's message, paced under the addon message limits.
- **Transport:** presence = membership of one hidden custom channel; data = addon whispers. Never send addon messages on the custom channel (they arrive, but are throttled hard). Only `Comm.lua` touches chat APIs.
- **Permissive:** no checks that a seller knows a recipe. Support every profession cooldown in `Cooldowns.lua`.
- **Trust:** owner > Uplink > relayed. A relayed listing never overwrites a stronger copy, expires fast and only counts witnesses. Nothing is booked on a listing's price, only on the seller's own `OFFER`.
- **Works without Uplink.** Everything Uplink-related goes through `UplinkBridge.lua`, and must be a no-op without the hub once it is loaded.
- **Wire format and cooldown ids are a contract.** Append fields, never reorder or rename; a breaking change bumps `PROTOCOL_VERSION`.
- **Never commit** real SavedVariables, account folder names, character names, BattleTags or secrets.
- **One current version of every file** in git (no `-vN` copies); git holds the history.
- Avoid Blizzard-coined words in names and copy. Same conventions as Uplink and Emporion; mirror them unless there's a reason not to.

## Commands

```
busted                     # addon specs (Lua 5.1, see docs/development.md)
luacheck addon             # lint
stylua --check addon       # format check
npm run addon:deploy       # Windows: copy addon/CooldownBazaar into the WoW install, then /reload
npm run addon:link         # Windows: junction instead of copy
```
