# Cooldown Bazaar: architecture

*2026-12-24. The addon stands on its own. Uplink is a later, optional addition.*

## Standalone first

Listing, finding and booking work between players who have only this addon: no app, no other addon, no server, no website. The cost is reach: news travels only between players who are online together, helped by clients that remember listings and pass them on.

## Market boundary

One market per **realm + faction**: addon whispers don't cross either. Saved data is kept per market (realm id from the player's GUID, plus faction). Offers, readiness and unsent messages are kept per character.

## Addon modules, in load order

| File | Does |
|---|---|
| `Core.lua` | namespace, saved data (`CooldownBazaarDB`), names, money and time helpers |
| `Cooldowns.lua` | the supported cooldowns, reading when ours are ready |
| `Codec.lua` | the wire format ([protocol.md](protocol.md)) |
| `Comm.lua` | presence channel, addon whispers, pacing, chat. The only file that touches chat APIs |
| `Market.lua` | listings with trust levels, our standing offers, the slot calendar, gossip |
| `Deals.lua` | bookings from request to payment, and the outbox |
| `UI.lua` | the look: colours and plain widgets |
| `Window.lua` | the window: Market, My stall, Bookings |
| `Minimap.lua` | the minimap button, with a count of bookings that wait for us |
| `Init.lua` | events and `/cdb` |
| `UplinkBridge.lua` | **not loaded**: kept for when Uplink support comes |

## In-game transport

- **Presence:** every client joins one hidden custom channel (`CDBazaarNet`), taken out of all chat windows. Its member list, joins and leaves say who is online with the addon. `GetChannelRosterInfo` doesn't exist on Forever, so the list comes from `ListChannelByName`. No data goes over the channel: addon messages do arrive there, but are throttled hard.
- **Data:** addon whispers with prefix `CDBazaar`. Proven between two players on 2026-12-04 with the Uplink repo's test addon. A whisper needs the full `First Last` name.
- **Gossip:** a client compares notes (`HELLO`) with up to 10 players at a time, and with the same player at most every 10 minutes. Different hashes: both send up to 40 listings, their own first. A changed offer goes straight to up to 40 players online.

## Trust

| Source | Meaning | Lasts |
|---|---|---|
| `owner` | the game says the sender is the seller | up to 7 days |
| `uplink` | from the shared backend (later) | up to 7 days |
| `relay` | passed on by someone else; counts witnesses | up to 6 hours |

A weaker or older copy never overwrites a stronger one. A removed listing is remembered, so an old relayed copy can't bring it back. Someone who was offline when an offer was removed can still see it until it expires.

A relayed price can be wrong or forged, so **nothing is booked on a listing**: the seller's own `OFFER` states the price the buyer accepts, and the window shows when it differs from the listing.

## Bookings

`requested` → `offered` → `accepted` (mats, then results one by one) → `delivered` → `done`, or `cancelled`.

- Both sides keep a copy and apply the same rules (`RULES` in `Deals.lua`), so a message that doesn't fit is ignored.
- Either side can cancel until the first result is mailed; the buyer only until the mats are mailed.
- Requests and offers nobody answers lapse after 7 days. Finished bookings are kept 30 days.
- Every booking message waits in a saved **outbox** until the other addon confirms it. It goes out again when that player comes online, in order. Both players must be online together at some moment for each step to arrive; the window says when something hasn't.
- The slot calendar puts promised bookings on the cooldown's timeline. Cooldowns with a shared timer share a calendar, and when a craft runs late everything after it moves along.

Payment is the game's COD mail. The only trust needed is for the mats, and the slots of a series are settled per mail. The addon reminds, it never crafts, mails or posts by itself.

## Uplink, later

`uplink/manifest.json` and `UplinkBridge.lua` are the draft contract from the scaffold: listings and bookings go out at logout, the market comes in at login. `share` on a listing says whether others may upload it; `shareBeyondGame` is off by default until there is something to share with. See [`server/README.md`](../server/README.md).
