# Cooldown Bazaar: architecture

*Scaffold, 2026-12-02. Based on the research write-up "Cooldown marketplace addon: research and design sketch" and Uplink's `docs/roadmap.md`.*

## Two layers

| | In-game layer | Uplink layer |
|---|---|---|
| Who | everyone with the addon | players who also run the Uplink app |
| Speed | live, while both are online | next login or `/reload` |
| Reach | players online now, plus what their caches remember | every listing and booking published for the market |
| Good for | "I'm online now", quick confirmation, haggling | offline sellers, booked series, the full market at login |

The addon must work with the in-game layer alone, so the market doesn't shrink to Uplink users.

## Market boundary

One market per **region + ruleset + faction** (for example EU RP Alliance). In game this is automatic: addon whispers can't cross factions. On the backend it comes from the character identity Uplink provides.

## Addon modules

| File | Does |
|---|---|
| `Core.lua` | namespace, saved data defaults (`CooldownBazaarDB`), helpers |
| `Cooldowns.lua` | the supported cooldowns: stable id, profession, duration, optional spell id for readiness |
| `Codec.lua` | the wire format ([protocol.md](protocol.md)) |
| `Comm.lua` | presence channel, addon whispers, send pacing. The only file that touches chat APIs |
| `Market.lua` | listing cache with trust levels, our standing offers, bookings, message handlers |
| `UplinkBridge.lua` | optional: register with the Uplink hub, send at logout, merge inbound at login |
| `Init.lua` | events and `/cdb` |

## In-game transport

- **Presence:** every client joins one hidden custom channel (`CDBazaarNet`) and removes it from all chat windows. Joins and leaves on that channel tell us who is online with the addon. No addon messages are sent on it: on Forever those were reported as accepted but never delivered.
- **Data:** addon whispers with prefix `CDBazaar`, at most one per 1.1 s from a queue.
- **Gossip:** after login or a new offer, the client sends `HELLO(cacheHash)` to the players it sees. A peer whose hash differs answers with `LIST` messages. Listings spread beyond the seller's own contacts because every client remembers and passes them on.
- **Unknown until Phase 0:** whether the channel's join/leave notices (or roster) show members reliably, and whether addon whispers arrive between two players on Forever. If not, the fallback is guild and party channels plus Uplink.

## Trust

| Source | Meaning | Expiry |
|---|---|---|
| `owner` | the game says the sender is the listing's owner | the owner's `expires` (default 7 days) |
| `uplink` | delivered from the shared backend | as delivered |
| `relay` | passed on by someone else; counts witnesses | at most 6 hours |

A weaker copy never overwrites a stronger one. The seller's own upload always wins.

## Deals

1. A seller sets a **standing offer** per cooldown: price per slot, optional bundle size, free slots. If the cooldown has a known spell id, the addon reads when it is next ready.
2. A buyer sends `REQ` for one slot or a series.
3. The seller answers `OFFER` (booking id, slots, price, first slot time), the buyer `ACCEPT`s.
4. The buyer mails the mats; the seller crafts when the cooldown is ready and mails the result **COD**, then sends `DELIVERED`.
5. Either side can `CANCEL`. Only the two parties can change a booking.

The addon reminds, it never acts: no auto-crafting, no auto-mail.

## Uplink contract

- Manifest: [`uplink/manifest.json`](../uplink/manifest.json), `mode: both`, pushes outbox kinds `listing` and `booking` to the shared backend, pulls the market at `on-game-exit`.
- Outbound at logout: our own offers; listings we saw from others **only if they carry `share = true`** ("my listings may be shared beyond the game", on by default, explained on first use); bookings we are part of.
- Inbound at login: `{ listings = [...], bookings = {...} }`, merged with source `uplink`.
- Phase 2 has no login: the backend trusts the characters the app sees. Phase 3 switches to Discord accounts.

## Server side

On the shared Uplink backend, not in a server of our own. See [`server/README.md`](../server/README.md).
