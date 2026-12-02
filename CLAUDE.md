# Cooldown Bazaar

Cooldown Bazaar is a World of Warcraft: Forever addon for selling and booking profession cooldowns (transmutes, mooncloth, salt and the like) between players on the same region, ruleset and faction. Sellers publish standing offers and a slot calendar; buyers book one slot or a series; delivery is by cash-on-delivery mail, so the two don't need to be online together. It is the **first Uplink plugin** (github.com/HarmlessHarm/uplink): it uses Uplink like any outside addon would, and its server side runs on the shared Uplink backend on Harm's VPS. The game is Blizzard's official Classic+, so Blizzard's addon rules apply.

**Read [docs/architecture.md](docs/architecture.md) before changing the wire protocol, saved data or the Uplink contract**, [docs/protocol.md](docs/protocol.md) for the message format and [docs/development.md](docs/development.md) for tooling.

## Current state

- Scaffold (2026-12-02). `addon/CooldownBazaar` loads, joins the presence channel, has the codec, the listing cache with trust levels, bookings state and a `/cdb` slash command. No UI frames yet. busted specs in `addon/tests`.
- `uplink/manifest.json`: the plugin manifest (Uplink's manifest-v1 draft). The hub addon and app don't exist yet, so the bridge is untested.
- `server/`: placeholder. The marketplace's server-side logic lives on the shared Uplink backend; see `server/README.md`.
- Roadmap: Uplink's `docs/roadmap.md`. This addon starts for real in Phase 2; Phase 0 (gossip test) decides the transport and the cooldown list.
- The **internal gossip/round-trip test addon** (`UplinkTest`) lives in the Uplink repo, not here, and is never shipped to players. Don't mix the two.

## Rules

- **No automation that breaks Blizzard's rules.** The addon never buys, posts, crafts, sends or accepts mail, or posts to chat by itself. Posting an offer to trade chat is always a button press. Messages only go out in response to the player or to another addon's message, paced under the addon message limits.
- **Transport:** presence = membership of one hidden custom channel; data = addon whispers. Never send addon messages on the custom channel (reported as accepted but not delivered on Forever). Only `Comm.lua` touches chat APIs.
- **Permissive:** no checks that a seller knows a recipe. Support every profession cooldown in `Cooldowns.lua`.
- **Trust:** owner > Uplink > relayed. A relayed listing never overwrites a stronger copy, expires fast and only counts witnesses. Only listings with `share = true` are uploaded by relayers.
- **Works without Uplink.** Everything Uplink-related goes through `UplinkBridge.lua` and must be a no-op when the hub isn't installed.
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
