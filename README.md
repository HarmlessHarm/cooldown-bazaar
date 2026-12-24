# Cooldown Bazaar

Sell and book profession cooldowns in World of Warcraft: Forever.

Alchemists, tailors and leatherworkers publish standing offers ("Arcanite transmute, 15g, 10 for 130g"), and their addon knows when each cooldown is next ready. Buyers browse the market, book a slot or a series, mail the mats, and get the result back by cash-on-delivery mail. The two never have to meet; their addons pass the messages on whenever both are online.

The addon works on its own, with in-game messages between players who run it. Support for the [Uplink](https://github.com/HarmlessHarm/uplink) app, which would also bring offers from sellers who are offline, may come later.

Status: first standalone version, not yet tested in the game. Type `/cdb` or click the minimap button to open it.

## How it works

- **In game:** every client joins one hidden chat channel to see who else runs the addon, and talks to them with addon whispers. Clients remember listings and pass them on, marked as relayed until the seller confirms.
- **Booking:** request, offer, accept, mats sent, COD sent. Each step is saved and delivered the next time both players are online.
- **Delivery:** COD mail. The mailbox enforces payment, so the only trust needed is for the mats.

## Repository

| Path | What |
|---|---|
| `addon/CooldownBazaar` | the addon, exactly as it goes into `Interface/AddOns` |
| `addon/tests` | busted specs with a small WoW API mock |
| `icon/` | the logo, and the script that draws it and the addon's `Icon.tga` |
| `uplink/manifest.json` | draft Uplink plugin manifest, for later |
| `server/` | the marketplace's logic on the shared Uplink backend (not built yet) |
| `docs/` | architecture, wire protocol, cooldown list, development |
| `scripts/package-addon.py` | build the zip for release (`npm run addon:zip`), see `docs/curseforge.md` |
| `scripts/deploy-addon.ps1` | copy or link the addon into your WoW install |

## License

MIT or Apache-2.0, at your option.
