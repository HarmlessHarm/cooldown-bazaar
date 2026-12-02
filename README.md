# Cooldown Bazaar

Sell and book profession cooldowns in World of Warcraft: Forever.

Alchemists, tailors and leatherworkers publish standing offers ("Arcanite transmute, 15g, 10 for 130g"), and their addon knows when each cooldown is next ready. Buyers browse the market, book a slot or a series, mail the mats, and get the result back by cash-on-delivery mail. Nobody has to be online at the same time.

The addon works on its own, with in-game messages between players who run it. With the [Uplink](https://github.com/HarmlessHarm/uplink) app installed, it also sees offers from sellers who are offline, at every login.

Status: early scaffold. Nothing to install yet.

## How it works

- **In game:** every client joins one hidden chat channel to see who else runs the addon, and talks to them with addon whispers. Clients remember listings and pass them on, marked as relayed until the seller confirms.
- **Through Uplink:** at logout your offers and bookings go to the shared backend; at the next login you get the whole market for your region, ruleset and faction.
- **Delivery:** COD mail. The mailbox enforces payment, so the only trust needed is for the mats.

## Repository

| Path | What |
|---|---|
| `addon/CooldownBazaar` | the addon, exactly as it goes into `Interface/AddOns` |
| `addon/tests` | busted specs with a small WoW API mock |
| `uplink/manifest.json` | the Uplink plugin manifest |
| `server/` | the marketplace's logic on the shared Uplink backend (not built yet) |
| `docs/` | architecture, wire protocol, cooldown list, development |
| `scripts/deploy-addon.ps1` | copy or link the addon into your WoW install |

## License

MIT or Apache-2.0, at your option.
