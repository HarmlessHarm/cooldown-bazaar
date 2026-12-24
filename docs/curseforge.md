# CurseForge upload: Cooldown Bazaar

Copy each field into the matching box. CurseForge's rules were checked on 2026-12-24. The dropdown labels on the upload pages can differ a little, since they need a login to see.

## Before you upload

1. Test the zip in the game, with a second player for one booking from request to COD sent. Version 0.2.0 has only been tested with simulated players.
2. Take one to three real screenshots with `/cdb` open. They are optional for addons, but help. Hide other players' names, and don't use the drawn preview images.

## 1. Create the project

Start at https://authors.curseforge.com/#/projects/create/choose-game and choose **World of Warcraft**.

| Field | Fill in |
|---|---|
| Name | `Cooldown Bazaar` |
| Summary | `Sell and book profession cooldowns like transmutes and mooncloth with other players, paid by COD mail.` |
| Class | Addons |
| Main category | Professions |
| Additional categories | Auction & Economy, Alchemy, Tailoring, Leatherworking |
| Logo | `cooldown-bazaar-logo-400.png` (CurseForge wants 400 x 400) |
| License | MIT License |
| Source code (optional) | `https://github.com/HarmlessHarm/cooldown-bazaar` |
| Issues (optional) | `https://github.com/HarmlessHarm/cooldown-bazaar/issues` |

The addon is offered under MIT or Apache-2.0, so choosing MIT is fine. A search for the name on CurseForge found no other project. The code is still on the branch `claude/standalone-addon`: merge it to `main` before adding the source link, or visitors find only a readme.

## 2. Description

Copy everything between the lines.

---

**Sell your transmute. Book someone else's.**

Cooldown Bazaar is a market for profession cooldowns in World of Warcraft: Forever. Crafters list what they can make and for how much. Buyers pick a slot, mail the mats, and get the result back by cash-on-delivery mail.

### For sellers

- Set a price per slot for each cooldown, and a cheaper price for a bundle if you like.
- See your next slots on a calendar. Booked slots fill in by themselves.
- Answer requests with one click. The addon works out the price and the first free slot.
- Post your offers to Trade chat as one line, only when you press the button.

### For buyers

- Browse by cooldown or search by name, cheapest first.
- See when each seller has a slot free and who is online.
- Request one slot or several, with a note.
- Follow each booking: Requested, Offered, Booked, Mats sent, COD sent.

### Supported cooldowns

- **Alchemy:** Arcanite, elemental transmutes, Legionite, Mithril to Truesilver, Iron to Gold
- **Tailoring:** Mooncloth
- **Leatherworking:** Refined Deeprock Salt, Cured Rugged Hide

### How to use it

1. Type `/cdb` or click the minimap button.
2. To sell, open **My stall** and press **New offer**.
3. To buy, open **Market**, pick a cooldown and a seller, and press **Request booking**.
4. Follow your deals under **Bookings**. The number on the minimap button is how many wait for you.

`/cdb minimap` hides the minimap button. `/cdb who` lists the other players online with the addon.

### Good to know

- You only see offers from players who also have the addon, on your realm and faction. The more people run it, the fuller the market.
- There is no server. Offers and bookings travel between players who are online, so a step can wait until you and the other player are both on.
- The addon never crafts, mails, buys or accepts anything for you. You do those things yourself.
- It can't check that a seller knows a recipe, or protect mats you mail. Deal with people you trust, or start with one slot.
- This is an early version. Some cooldown lengths are not confirmed yet; please report what is wrong.

---

## 3. Upload the file

| Field | Fill in |
|---|---|
| File | `CooldownBazaar-0.2.0.zip` |
| Display name | `Cooldown Bazaar 0.2.0` |
| Release type | **Beta** until it has been tested in the game, then **Release** |
| Flavor and game version | Forever, 1.60.1 |
| Related projects | None. It needs no other addon |

The CurseForge app only offers a project to everyone once it has at least one **Release** file. A beta reaches people who chose to get betas or download it from the page.

**Changelog**

```
First public version.
- Market: browse and search cooldowns for sale, with prices, bundles and the next free slot.
- My stall: set your own standing offers and see your slots.
- Bookings: request, offer, accept, mats sent, COD sent. Steps wait until both players are online.
- Minimap button with a count of bookings that wait for you.
```

After the upload the project is "Under Review" by a moderator. If they ask for changes, edit the same project; don't delete it and start again.

## Next versions

1. Raise `## Version` in `addon/CooldownBazaar/CooldownBazaar.toc` and add the version to `CHANGELOG.md`.
2. Run `npm run addon:zip`. The zip lands in `dist/`.
3. Upload it with a changelog. CurseForge doesn't allow re-uploads without real changes.

Sources: [creating a project](https://support.curseforge.com/en/support/solutions/articles/9000197241-creating-and-submitting-a-project), [moderation policies](https://support.curseforge.com/en/support/solutions/articles/9000197279).
